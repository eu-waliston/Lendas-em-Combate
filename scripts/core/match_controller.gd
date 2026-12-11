extends Node2D
## Controla a partida: rounds, resolução de acertos, agarrões, hitstop, HUD e ferramentas de treino.
## Tudo roda em _physics_process a 60 ticks/s (lógica determinística, sem delta).

const InputSetup = preload("res://scripts/core/input_setup.gd")
const CharacterDB = preload("res://scripts/characters/character_db.gd")
const Fighter = preload("res://scripts/combat/fighter.gd")
const MoveData = preload("res://scripts/combat/move_data.gd")

enum Phase { INTRO, FIGHT, ROUND_OVER, MATCH_OVER }

const SCREEN_W := 1280.0
const ROUND_SECONDS := 99
const INTRO_FRAMES := 90
const ROUND_OVER_FRAMES := 150
const ROUNDS_TO_WIN := 2
const THROW_BREAK_FRAMES := 18
const DUMMY_NAMES := ["HUMANO", "PARADO", "GUARDA EM PÉ", "GUARDA AGACHADO"]
const LEVEL_NAMES := ["ALTO", "MÉDIO", "BAIXO", "AGARRÃO"]

var fighters: Array = []
var wins: Array = [0, 0]
var round_num: int = 1
var phase: Phase = Phase.INTRO
var phase_timer: int = 0
var round_frames: int = 0
var hitstop: int = 0
var show_boxes: bool = true
var infinite_hp: bool = false
var dummy_mode: int = 0
var banner: String = ""
var banner_timer: int = 0
var last_info: Dictionary = {}
var combo_owner: int = -1
var combo_hits: int = 0
var combo_damage: int = 0
var combo_idle: int = 0
var throw_a = null
var throw_d = null
var throw_timer: int = 0
var sparks: Array = []
var shake: float = 0.0


func _ready() -> void:
	InputSetup.register()
	fighters = [
		Fighter.new(0, CharacterDB.get_character("saci")),
		Fighter.new(1, CharacterDB.get_character("curupira")),
	]
	_start_match()


func _start_match() -> void:
	wins = [0, 0]
	round_num = 1
	last_info = {}
	_begin_round(true)


func _begin_round(with_intro: bool) -> void:
	for f in fighters:
		f.reset_round()
		f.immortal = infinite_hp
	hitstop = 0
	throw_a = null
	throw_d = null
	combo_owner = -1
	combo_hits = 0
	combo_damage = 0
	sparks.clear()
	round_frames = ROUND_SECONDS * 60
	if with_intro:
		phase = Phase.INTRO
		phase_timer = INTRO_FRAMES
		banner = "ROUND %d" % round_num
		banner_timer = INTRO_FRAMES
	else:
		phase = Phase.FIGHT
		banner = ""
		banner_timer = 0


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_F1:
			show_boxes = not show_boxes
		KEY_F2:
			_begin_round(false)
		KEY_F3:
			dummy_mode = (dummy_mode + 1) % DUMMY_NAMES.size()
			fighters[1].dummy_mode = dummy_mode
		KEY_F4:
			infinite_hp = not infinite_hp
			for f in fighters:
				f.immortal = infinite_hp
		KEY_ENTER, KEY_KP_ENTER:
			if phase == Phase.MATCH_OVER:
				_start_match()


# ---------------------------------------------------------------- LOOP

func _physics_process(_delta: float) -> void:
	for f in fighters:
		f.read_input()
	if banner_timer > 0:
		banner_timer -= 1
	_update_sparks()
	match phase:
		Phase.INTRO:
			phase_timer -= 1
			if phase_timer <= 0:
				phase = Phase.FIGHT
				banner = "LUTEM!"
				banner_timer = 50
		Phase.FIGHT:
			_step_fight(true)
		Phase.ROUND_OVER:
			_step_fight(false)
			phase_timer -= 1
			if phase_timer <= 0:
				if wins[0] >= ROUNDS_TO_WIN or wins[1] >= ROUNDS_TO_WIN:
					phase = Phase.MATCH_OVER
					var champ: int = 1 if wins[0] >= wins[1] else 2
					banner = "J%d VENCEU!   (Enter reinicia)" % champ
					banner_timer = 999999
				else:
					round_num += 1
					_begin_round(true)
		Phase.MATCH_OVER:
			_step_fight(false)


func _process(_delta: float) -> void:
	if shake > 0.2:
		position = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	else:
		position = Vector2.ZERO
	shake *= 0.85
	queue_redraw()


func _step_fight(live: bool) -> void:
	if hitstop > 0:
		hitstop -= 1
		return
	for i in 2:
		fighters[i].tick(fighters[1 - i])
	_separate()
	_process_throw()
	if live:
		_resolve_hits()
		if not infinite_hp:
			round_frames -= 1
		_training_refill()
	_update_combo()
	if live:
		_check_round_end()


func _separate() -> void:
	var a: Fighter = fighters[0]
	var b: Fighter = fighters[1]
	if a.is_airborne() or b.is_airborne():
		return
	if a.state == Fighter.State.THROWN or b.state == Fighter.State.THROWN:
		return
	var min_dist: float = 56.0
	var dx: float = b.pos.x - a.pos.x
	if absf(dx) < min_dist:
		var push: float = (min_dist - absf(dx)) * 0.5
		var s: float = 1.0 if dx >= 0.0 else -1.0
		a.pos.x -= s * push
		b.pos.x += s * push
		a.pos.x = clampf(a.pos.x, Fighter.STAGE_LEFT, Fighter.STAGE_RIGHT)
		b.pos.x = clampf(b.pos.x, Fighter.STAGE_LEFT, Fighter.STAGE_RIGHT)
		# se um estiver na parede, o outro é empurrado de volta
		if absf(b.pos.x - a.pos.x) < min_dist:
			if a.pos.x <= Fighter.STAGE_LEFT + 0.5:
				b.pos.x = a.pos.x + min_dist
			elif b.pos.x >= Fighter.STAGE_RIGHT - 0.5:
				a.pos.x = b.pos.x - min_dist


# ---------------------------------------------------------------- ACERTOS

func _resolve_hits() -> void:
	var strikes: Array = []
	var throws: Array = []
	for i in 2:
		var a: Fighter = fighters[i]
		var d: Fighter = fighters[1 - i]
		if a.state != Fighter.State.ATTACK or a.has_hit or not a.is_active():
			continue
		if not d.is_hittable():
			continue
		var hb: Rect2 = a.hitbox()
		if not hb.has_area() or not hb.intersects(d.hurtbox()):
			continue
		if a.move.level == MoveData.Level.THROW:
			if d.is_throwable():
				throws.append({"a": a, "d": d})
			continue
		strikes.append({
			"a": a, "d": d, "m": a.move, "dir": a.facing,
			"remaining": a.move.total_frames() - a.move_frame,
			"guard": d.can_guard() and d.guard_matches(a.move.level),
			"counter": d.state == Fighter.State.ATTACK,
		})
	for h in strikes:
		_apply_strike(h)
	for t in throws:
		var a: Fighter = t["a"]
		var d: Fighter = t["d"]
		if throw_a == null and a.state == Fighter.State.ATTACK and d.is_throwable():
			_begin_throw(a, d)


func _apply_strike(h: Dictionary) -> void:
	var a: Fighter = h["a"]
	var d: Fighter = h["d"]
	var m: MoveData = h["m"]
	var dir: int = h["dir"]
	a.has_hit = true
	var spark_pos := Vector2(d.pos.x - dir * Fighter.HALF_WIDTH, d.pos.y - (Fighter.band_for(m.level).x + Fighter.band_for(m.level).y) * 0.5)
	var result: String = ""
	var dmg: int = 0
	var adv: int = 0
	var adv_valid: bool = true
	if h["guard"]:
		d.take_block(m, dir)
		a.push_back_attacker(m, dir)
		hitstop = maxi(hitstop, 5)
		result = "BLOQUEADO"
		adv = m.blockstun - int(h["remaining"])
		_add_spark(spark_pos, Color(0.4, 0.7, 1.0), 16.0)
		shake = maxf(shake, 1.5)
	else:
		var was_stunned: bool = d.state in [Fighter.State.HITSTUN, Fighter.State.LAUNCHED]
		var scale: float = 1.0
		if d.state == Fighter.State.LAUNCHED:
			scale = maxf(0.4, 1.0 - 0.15 * d.juggle_count)
		dmg = d.take_hit(m, dir, h["counter"], scale)
		hitstop = maxi(hitstop, m.hitstop)
		result = "COUNTER HIT" if h["counter"] else "ACERTOU"
		if d.state == Fighter.State.LAUNCHED:
			adv_valid = false
		else:
			adv = d.state_timer - int(h["remaining"])
		_add_spark(spark_pos, Color(1.0, 0.85, 0.3), 22.0 if h["counter"] else 18.0)
		shake = maxf(shake, 6.0 if (m.launcher or d.hp <= 0) else 3.0)
		if was_stunned and combo_owner == a.index:
			combo_hits += 1
			combo_damage += dmg
		else:
			combo_owner = a.index
			combo_hits = 1
			combo_damage = dmg
		combo_idle = 0
	last_info = {
		"owner": a.index, "notation": m.notation, "level": m.level, "result": result,
		"damage": dmg, "adv": adv, "adv_valid": adv_valid, "startup": m.startup,
	}


# ---------------------------------------------------------------- AGARRÃO

func _begin_throw(a: Fighter, d: Fighter) -> void:
	a.has_hit = true
	throw_a = a
	throw_d = d
	throw_timer = THROW_BREAK_FRAMES
	a.state = Fighter.State.THROWING
	d.state = Fighter.State.THROWN
	d.move = null
	d.queued_follow = ""
	d.push_vel = 0.0
	a.push_vel = 0.0
	d.pos.x = a.pos.x + a.facing * 46.0
	_add_spark(Vector2(d.pos.x, d.pos.y - 80.0), Color(0.9, 0.9, 0.9), 14.0)


func _process_throw() -> void:
	if throw_a == null:
		return
	var a: Fighter = throw_a
	var d: Fighter = throw_d
	throw_timer -= 1
	if d.just_pressed["lp"]:
		# quebra de agarrão: ambos recuam sem dano
		a.state = Fighter.State.LOCKED
		a.state_timer = 18
		a.push_vel = -a.facing * 9.0
		d.state = Fighter.State.LOCKED
		d.state_timer = 18
		d.push_vel = a.facing * 9.0
		last_info = {"owner": a.index, "notation": "1+3", "level": MoveData.Level.THROW,
				"result": "AGARRÃO QUEBRADO", "damage": 0, "adv": 0, "adv_valid": false, "startup": 12}
		banner = "QUEBRA!"
		banner_timer = 40
		_add_spark(Vector2((a.pos.x + d.pos.x) * 0.5, a.pos.y - 90.0), Color(0.5, 1.0, 0.6), 20.0)
		throw_a = null
		throw_d = null
	elif throw_timer <= 0:
		var m: MoveData = a.move
		var dmg: int = d.take_throw(m, a.facing)
		a.state = Fighter.State.LOCKED
		a.state_timer = 22
		hitstop = 8
		shake = 6.0
		combo_owner = a.index
		combo_hits = 1
		combo_damage = dmg
		combo_idle = 0
		last_info = {"owner": a.index, "notation": "1+3", "level": MoveData.Level.THROW,
				"result": "AGARRÃO", "damage": dmg, "adv": 0, "adv_valid": false, "startup": 12}
		_add_spark(Vector2(d.pos.x, d.pos.y - 80.0), Color(1.0, 0.6, 0.2), 24.0)
		throw_a = null
		throw_d = null


# ---------------------------------------------------------------- COMBO / ROUND

func _update_combo() -> void:
	if combo_owner < 0:
		return
	var victim: Fighter = fighters[1 - combo_owner]
	if victim.state in [Fighter.State.HITSTUN, Fighter.State.LAUNCHED, Fighter.State.THROWN]:
		combo_idle = 0
	else:
		combo_idle += 1
		if combo_idle > 90:
			combo_owner = -1
			combo_hits = 0
			combo_damage = 0


func _training_refill() -> void:
	if not infinite_hp:
		return
	for f in fighters:
		if f.hp < f.max_hp and f.state in [Fighter.State.IDLE, Fighter.State.CROUCH]:
			f.refill_timer += 1
			if f.refill_timer > 90:
				f.hp = f.max_hp
		else:
			f.refill_timer = 0


func _check_round_end() -> void:
	if phase != Phase.FIGHT:
		return
	var ko0: bool = fighters[0].state == Fighter.State.KO
	var ko1: bool = fighters[1].state == Fighter.State.KO
	if ko0 and ko1:
		wins[0] += 1
		wins[1] += 1
		_end_round("DOUBLE K.O.")
	elif ko0:
		wins[1] += 1
		_end_round("K.O.!")
	elif ko1:
		wins[0] += 1
		_end_round("K.O.!")
	elif round_frames <= 0:
		var h0: int = fighters[0].hp
		var h1: int = fighters[1].hp
		if h0 > h1:
			wins[0] += 1
			_end_round("TEMPO!")
		elif h1 > h0:
			wins[1] += 1
			_end_round("TEMPO!")
		else:
			_end_round("EMPATE")


func _end_round(text: String) -> void:
	phase = Phase.ROUND_OVER
	phase_timer = ROUND_OVER_FRAMES
	banner = text
	banner_timer = ROUND_OVER_FRAMES


# ---------------------------------------------------------------- EFEITOS

func _add_spark(p: Vector2, col: Color, size: float) -> void:
	sparks.append({"pos": p, "ttl": 14, "max": 14, "col": col, "size": size})


func _update_sparks() -> void:
	for s in sparks:
		s["ttl"] -= 1
	sparks = sparks.filter(func(s): return s["ttl"] > 0)


# ---------------------------------------------------------------- DESENHO

func _text(s: String, p: Vector2, size: int, col: Color = Color.WHITE,
		align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(ThemeDB.fallback_font, p, s, align, width, size, col)


func _draw() -> void:
	_draw_stage()
	for f in fighters:
		f.draw(self, show_boxes)
	for s in sparks:
		var t: float = 1.0 - float(s["ttl"]) / float(s["max"])
		var c: Color = s["col"]
		c.a = 1.0 - t
		draw_circle(s["pos"], float(s["size"]) * (0.4 + t), c)
		draw_arc(s["pos"], float(s["size"]) * (0.8 + 1.2 * t), 0.0, TAU, 20, Color(1, 1, 1, 1.0 - t), 2.0)
	_draw_hud()


func _draw_stage() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.06, 0.10, 0.15))
	draw_circle(Vector2(1000, 150), 62.0, Color(0.85, 0.88, 0.72, 0.9))
	for i in 14:
		var tx: float = 40.0 + i * 100.0
		var th: float = 220.0 + float((i * 37) % 90)
		draw_colored_polygon(PackedVector2Array([
			Vector2(tx - 48.0, Fighter.GROUND_Y), Vector2(tx, Fighter.GROUND_Y - th), Vector2(tx + 48.0, Fighter.GROUND_Y),
		]), Color(0.05, 0.17, 0.12))
	draw_rect(Rect2(0, Fighter.GROUND_Y, 1280, 100), Color(0.20, 0.14, 0.09))
	draw_line(Vector2(0, Fighter.GROUND_Y), Vector2(1280, Fighter.GROUND_Y), Color(0.45, 0.33, 0.16), 3.0)


func _draw_hud() -> void:
	for i in 2:
		var f: Fighter = fighters[i]
		var w: float = 500.0
		var x: float = 60.0 if i == 0 else 1220.0 - w
		var ratio: float = clampf(float(f.hp) / float(f.max_hp), 0.0, 1.0)
		var fill: float = w * ratio
		var fx: float = x if i == 0 else x + w - fill
		draw_rect(Rect2(x, 36, w, 26), Color(0.15, 0.15, 0.2))
		draw_rect(Rect2(fx, 36, fill, 26), Color(0.95, 0.78, 0.2) if ratio > 0.3 else Color(0.9, 0.25, 0.2))
		draw_rect(Rect2(x, 36, w, 26), Color.WHITE, false, 2.0)
		_text("J%d  %s" % [i + 1, f.display_name], Vector2(x, 28), 20, Color.WHITE,
				HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, w)
		for r in ROUNDS_TO_WIN:
			var cx: float = x + 14.0 + r * 24.0 if i == 0 else x + w - 14.0 - r * 24.0
			draw_circle(Vector2(cx, 80), 8.0, Color(0.2, 0.2, 0.25))
			if r < int(wins[i]):
				draw_circle(Vector2(cx, 80), 8.0, Color(1.0, 0.85, 0.2))
			draw_arc(Vector2(cx, 80), 8.0, 0.0, TAU, 16, Color.WHITE, 1.5)
	var secs: int = int(ceil(float(round_frames) / 60.0))
	_text("--" if infinite_hp else str(secs), Vector2(0, 66), 38, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W)

	_draw_last_hit_panel()
	_draw_combo()
	for i in 2:
		var f: Fighter = fighters[i]
		var hx: float = 60.0 if i == 0 else 1220.0
		var al: int = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		var hw: float = 200.0
		var px: float = hx if i == 0 else hx - hw
		_text("INPUTS J%d" % [i + 1], Vector2(px, 300), 13, Color(0.65, 0.65, 0.75), al, hw)
		for k in f.history.size():
			var col: Color = Color(1, 1, 1, maxf(0.25, 1.0 - k * 0.08))
			_text(f.history[k], Vector2(px, 320 + k * 17), 14, col, al, hw)

	if banner_timer > 0:
		_text(banner, Vector2(3, 343), 72, Color(0, 0, 0, 0.7), HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W)
		_text(banner, Vector2(0, 340), 72, Color(1.0, 0.92, 0.5), HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W)

	_text("J1: WASD + F G V B (ou U I J K)   •   J2: setas + Numpad 4 5 1 2 (ou O P L ;)   •   Controle: D-pad/analógico + □ △ ✕ ○",
			Vector2(0, 654), 14, Color(0.8, 0.8, 0.85), HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W)
	_text("1 = soco E   2 = soco D   3 = chute E   4 = chute D   •   1+3 = agarrão (quebra apertando 1)   •   f,f = dash   b,b = recuo   •   trás = guarda (baixo+trás = guarda agachada)",
			Vector2(0, 674), 14, Color(0.8, 0.8, 0.85), HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W)
	_text("F1 hitboxes: %s     F2 reset     F3 J2: %s     F4 HP infinito: %s     Enter: reiniciar (fim de partida)" % [
			"ON" if show_boxes else "OFF", DUMMY_NAMES[dummy_mode], "ON" if infinite_hp else "OFF"],
			Vector2(0, 700), 14, Color(1.0, 0.92, 0.5), HORIZONTAL_ALIGNMENT_CENTER, SCREEN_W)


func _draw_last_hit_panel() -> void:
	_text("ÚLTIMO GOLPE", Vector2(60, 120), 13, Color(0.65, 0.65, 0.75))
	if last_info.is_empty():
		_text("—", Vector2(60, 140), 16)
		return
	var lvl: String = LEVEL_NAMES[int(last_info["level"])]
	_text("J%d  %s  (%s, i%d)" % [int(last_info["owner"]) + 1, last_info["notation"], lvl, int(last_info["startup"])],
			Vector2(60, 140), 16)
	var line2: String = String(last_info["result"])
	if int(last_info["damage"]) > 0:
		line2 += "   dano %d" % int(last_info["damage"])
	_text(line2, Vector2(60, 160), 16, Color(1.0, 0.92, 0.5))
	if bool(last_info["adv_valid"]):
		var adv: int = int(last_info["adv"])
		var tag: String = ""
		if last_info["result"] == "BLOQUEADO" and adv <= -10:
			tag = "   PUNÍVEL"
		_text("vantagem: %+d%s" % [adv, tag], Vector2(60, 180), 16,
				Color(0.5, 1.0, 0.6) if adv >= 0 else Color(1.0, 0.5, 0.45))
	else:
		_text("vantagem: —", Vector2(60, 180), 16, Color(0.7, 0.7, 0.75))


func _draw_combo() -> void:
	if combo_owner < 0 or combo_hits < 2:
		return
	var x: float = 60.0 if combo_owner == 0 else 1220.0
	var al: int = HORIZONTAL_ALIGNMENT_LEFT if combo_owner == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	var px: float = x if combo_owner == 0 else x - 300.0
	_text("%d HITS" % combo_hits, Vector2(px, 240), 40, Color(1.0, 0.7, 0.2), al, 300.0)
	_text("%d de dano" % combo_damage, Vector2(px, 266), 16, Color.WHITE, al, 300.0)
