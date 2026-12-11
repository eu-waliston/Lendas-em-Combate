extends RefCounted
## Lutador: máquina de estados, leitura de input e dados de combate.
## Lógica pura (sem nó de cena): o MatchController desenha e resolve os acertos.

const MoveData = preload("res://scripts/combat/move_data.gd")


const SPRITE_PATH := "res://assets/characters/vesna/sprites/"

const SPRITES := {
	"idle_left": preload("res://assets/characters/vesna/sprites/vesna_idle_left_strip.png"),
	"idle_right": preload("res://assets/characters/vesna/sprites/vesna_idle_right_strip.png"),
	"punch_left": preload("res://assets/characters/vesna/sprites/vesna_punch_left_strip.png"),
	"punch_right": preload("res://assets/characters/vesna/sprites/vesna_punch_right_strip.png"),
	"kick_left": preload("res://assets/characters/vesna/sprites/vesna_kick_left_strip.png"),
	"kick_right": preload("res://assets/characters/vesna/sprites/vesna_kick_right_strip.png"),
	"hit_left": preload("res://assets/characters/vesna/sprites/vesna_hit_left_strip.png"),
	"hit_right": preload("res://assets/characters/vesna/sprites/vesna_hit_right_strip.png"),
}

const SPRITE_FRAME_SIZE := Vector2(64.0, 64.0)
const SPRITE_SCALE := 2.5


enum State {
	IDLE, CROUCH, JUMP, DASH, BACKDASH, ATTACK, HITSTUN, BLOCKSTUN, LOCKED,
	LAUNCHED, KNOCKDOWN, WAKEUP, THROWING, THROWN, KO,
}

const GROUND_Y := 620.0
const STAGE_LEFT := 90.0
const STAGE_RIGHT := 1190.0
const HALF_WIDTH := 28.0
const STAND_HEIGHT := 160.0
const CROUCH_HEIGHT := 100.0
const GRAVITY := 0.9
const PUSH_K := 0.18 # converte "distância de pushback" em velocidade inicial
const PUSH_FRICTION := 0.82
const BUFFER_FRAMES := 8
const DOUBLE_TAP_FRAMES := 12
const BUTTONS := ["lp", "rp", "lk", "rk"]
const DIRECTIONS := ["left", "right", "up", "down"]

var index: int = 0
var prefix: String = "p1"
var display_name: String = ""
var char_data: Dictionary = {}
var moves: Dictionary = {}
var max_hp: int = 100
var hp: int = 100
var walk_speed: float = 4.0
var back_speed: float = 3.0
var immortal: bool = false # treino: nunca chega a 0 de vida
var refill_timer: int = 0
var dummy_mode: int = 0 # 0 humano, 1 parado, 2 guarda em pé, 3 guarda agachado

var pos: Vector2 = Vector2.ZERO
var vel: Vector2 = Vector2.ZERO
var push_vel: float = 0.0
var facing: int = 1
var state: State = State.IDLE
var state_timer: int = 0
var move: MoveData = null
var move_frame: int = 0
var has_hit: bool = false
var queued_follow: String = ""
var juggle_count: int = 0
var tick_count: int = 0

var held: Dictionary = {}
var just_pressed: Dictionary = {}
var buffer: Dictionary = {}
var history: Array = []
var _last_notation: String = ""
var _last_fwd_tap: int = -999
var _last_back_tap: int = -999


func _init(p_index: int, p_char: Dictionary) -> void:
	index = p_index
	prefix = "p%d" % (p_index + 1)
	char_data = p_char
	display_name = p_char["name"]
	moves = p_char["moves"]
	max_hp = p_char["hp"]
	walk_speed = p_char["walk"]
	back_speed = p_char["back_walk"]
	for k in DIRECTIONS:
		held[k] = false
		just_pressed[k] = false
	for b in BUTTONS:
		held[b] = false
		just_pressed[b] = false
		buffer[b] = 0
	reset_round()


func reset_round() -> void:
	hp = max_hp
	pos = Vector2(430.0 if index == 0 else 850.0, GROUND_Y)
	vel = Vector2.ZERO
	push_vel = 0.0
	facing = 1 if index == 0 else -1
	state = State.IDLE
	state_timer = 0
	move = null
	move_frame = 0
	has_hit = false
	queued_follow = ""
	juggle_count = 0
	refill_timer = 0
	for b in BUTTONS:
		buffer[b] = 0


# ---------------------------------------------------------------- INPUT

func fwd() -> bool:
	return held["right"] if facing > 0 else held["left"]


func back() -> bool:
	return held["left"] if facing > 0 else held["right"]


func fwd_just() -> bool:
	return just_pressed["right"] if facing > 0 else just_pressed["left"]


func back_just() -> bool:
	return just_pressed["left"] if facing > 0 else just_pressed["right"]


## Lê o input do frame atual (roda TODO frame, inclusive durante hitstop, para o buffer).
func read_input() -> void:
	var prev: Dictionary = held.duplicate()
	if dummy_mode == 0:
		for k in held.keys():
			held[k] = Input.is_action_pressed("%s_%s" % [prefix, k])
	else:
		for k in held.keys():
			held[k] = false
		if dummy_mode >= 2:
			if facing > 0:
				held["left"] = true
			else:
				held["right"] = true
		if dummy_mode == 3:
			held["down"] = true
	for k in held.keys():
		just_pressed[k] = held[k] and not prev[k]
	for b in BUTTONS:
		if just_pressed[b]:
			buffer[b] = BUFFER_FRAMES
		elif buffer[b] > 0:
			buffer[b] -= 1
	_record_history()


func _notation() -> String:
	var v: String = ""
	if held["up"]:
		v = "u"
	elif held["down"]:
		v = "d"
	var h: String = ""
	if fwd():
		h = "f"
	elif back():
		h = "b"
	var s: String = v
	if v != "" and h != "":
		s += "/"
	s += h
	var btns: String = ""
	for i in BUTTONS.size():
		if held[BUTTONS[i]]:
			btns += ("+" if btns != "" else "") + str(i + 1)
	if btns != "":
		s += ("+" if s != "" else "") + btns
	return s


func _record_history() -> void:
	var n: String = _notation()
	if n != "" and n != _last_notation:
		history.push_front(n)
		if history.size() > 12:
			history.pop_back()
	_last_notation = n


# ---------------------------------------------------------------- CAIXAS

static func band_for(level: int) -> Vector2:
	# (altura mínima, altura máxima) acima do chão
	match level:
		MoveData.Level.HIGH:
			return Vector2(105.0, 155.0)
		MoveData.Level.MID:
			return Vector2(55.0, 115.0)
		MoveData.Level.LOW:
			return Vector2(0.0, 40.0)
		_:
			return Vector2(0.0, 120.0)


func current_height() -> float:
	match state:
		State.CROUCH:
			return CROUCH_HEIGHT
		State.ATTACK:
			if move != null and move.from_crouch:
				return CROUCH_HEIGHT
			return STAND_HEIGHT
		State.KNOCKDOWN, State.KO:
			return 30.0
		_:
			return STAND_HEIGHT


func hurtbox() -> Rect2:
	var h: float = current_height()
	return Rect2(pos.x - HALF_WIDTH, pos.y - h, HALF_WIDTH * 2.0, h)


func is_active() -> bool:
	return move != null and move_frame >= move.startup and move_frame < move.startup + move.active


func hitbox() -> Rect2:
	if state != State.ATTACK or not is_active():
		return Rect2()
	var band: Vector2 = band_for(move.level)
	var x1: float = pos.x + facing * move.reach
	return Rect2(minf(pos.x, x1), pos.y - band.y, absf(x1 - pos.x), band.y - band.x)


func is_hittable() -> bool:
	return not (state in [State.KNOCKDOWN, State.KO, State.THROWN, State.THROWING])


func is_throwable() -> bool:
	return state in [State.IDLE, State.BLOCKSTUN, State.DASH, State.BACKDASH] and pos.y >= GROUND_Y - 1.0


func is_airborne() -> bool:
	return pos.y < GROUND_Y - 1.0


func can_guard() -> bool:
	return state in [State.IDLE, State.CROUCH, State.BLOCKSTUN] and back()


## Altos e médios exigem guarda em pé; baixos exigem guarda agachada.
func guard_matches(level: int) -> bool:
	if level == MoveData.Level.LOW:
		return held["down"]
	return not held["down"]


# ---------------------------------------------------------------- TICK

func tick(opp) -> void:
	tick_count += 1
	if state in [State.IDLE, State.CROUCH, State.DASH, State.BACKDASH, State.WAKEUP]:
		var dx: float = opp.pos.x - pos.x
		if absf(dx) > 2.0:
			facing = 1 if dx > 0.0 else -1
	match state:
		State.IDLE, State.CROUCH:
			_tick_neutral()
		State.JUMP:
			_tick_jump()
		State.DASH, State.BACKDASH:
			_tick_dash()
		State.ATTACK:
			_tick_attack()
		State.HITSTUN, State.BLOCKSTUN, State.LOCKED, State.WAKEUP:
			_tick_timed()
		State.LAUNCHED:
			_tick_launched()
		State.KNOCKDOWN:
			_tick_knockdown()
		_:
			pass
	_apply_push()
	pos.x = clampf(pos.x, STAGE_LEFT, STAGE_RIGHT)


func _to_neutral() -> void:
	state = State.CROUCH if held["down"] else State.IDLE
	move = null
	queued_follow = ""


func _tick_neutral() -> void:
	if _try_attack():
		return
	if just_pressed["up"]:
		_start_jump()
		return
	if fwd_just():
		if tick_count - _last_fwd_tap <= DOUBLE_TAP_FRAMES:
			_start_dash(true)
			return
		_last_fwd_tap = tick_count
	if back_just():
		if tick_count - _last_back_tap <= DOUBLE_TAP_FRAMES:
			_start_dash(false)
			return
		_last_back_tap = tick_count
	if held["down"]:
		state = State.CROUCH
		return
	state = State.IDLE
	if dummy_mode != 0:
		return # boneco de treino fica parado mesmo segurando "trás"
	if fwd():
		pos.x += facing * walk_speed
	elif back():
		pos.x -= facing * back_speed


func _start_jump() -> void:
	state = State.JUMP
	var vx: float = 0.0
	if fwd():
		vx = facing * 4.5
	elif back():
		vx = - facing * 3.5
	vel = Vector2(vx, -17.0)


func _tick_jump() -> void:
	vel.y += GRAVITY
	pos += vel
	if pos.y >= GROUND_Y:
		pos.y = GROUND_Y
		vel = Vector2.ZERO
		_to_neutral()


func _start_dash(forward: bool) -> void:
	state = State.DASH if forward else State.BACKDASH
	state_timer = 16 if forward else 20
	_last_fwd_tap = -999
	_last_back_tap = -999


func _tick_dash() -> void:
	state_timer -= 1
	var speed: float = 9.0 if state == State.DASH else -7.0
	pos.x += facing * speed
	if state == State.DASH and state_timer < 6 and _try_attack():
		return
	if state_timer <= 0:
		_to_neutral()


func _tick_timed() -> void:
	state_timer -= 1
	if state_timer <= 0:
		_to_neutral()


func _tick_knockdown() -> void:
	state_timer -= 1
	if state_timer <= 0:
		state = State.WAKEUP
		state_timer = 8


func _tick_launched() -> void:
	vel.y += GRAVITY
	pos += vel
	if pos.y >= GROUND_Y:
		pos.y = GROUND_Y
		vel = Vector2.ZERO
		if hp <= 0:
			state = State.KO
		else:
			state = State.KNOCKDOWN
			state_timer = 50


func _apply_push() -> void:
	if absf(push_vel) < 0.1:
		push_vel = 0.0
		return
	pos.x += push_vel
	push_vel *= PUSH_FRICTION


# ---------------------------------------------------------------- ATAQUES

func _try_attack() -> bool:
	var id: String = _select_move()
	if id == "":
		return false
	_start_move(id, true)
	return true


func _select_move() -> String:
	if moves.has("throw") and buffer["lp"] > 0 and buffer["lk"] > 0 \
			and (just_pressed["lp"] or just_pressed["lk"]):
		return "throw"
	var btn: String = ""
	var best: int = 0
	for b in BUTTONS:
		if buffer[b] > best:
			best = buffer[b]
			btn = b
	if btn == "":
		return ""
	var down: bool = held["down"]
	var fw: bool = fwd()
	var candidates: Array = []
	match btn:
		"lp":
			candidates = ["d1", "1"] if down else ["1"]
		"rp":
			if down and fw:
				candidates = ["df2", "2"]
			elif fw:
				candidates = ["f2", "2"]
			else:
				candidates = ["2"]
		"lk":
			candidates = ["d3", "3"] if down else ["3"]
		"rk":
			candidates = ["d4", "4"] if down else ["4"]
	for c in candidates:
		if moves.has(c):
			return c
	return ""


func _start_move(id: String, clear_all: bool) -> void:
	move = moves[id]
	state = State.ATTACK
	move_frame = 0
	has_hit = false
	queued_follow = ""
	if clear_all:
		for b in BUTTONS:
			buffer[b] = 0


func _tick_attack() -> void:
	move_frame += 1
	# Leniência de agarrão: 1 e 3 quase juntos viram throw
	if move_frame <= 3 and move.id in ["1", "d1", "3", "d3"] and moves.has("throw") \
			and held["lp"] and held["lk"] and (just_pressed["lp"] or just_pressed["lk"]):
		_start_move("throw", true)
		return
	if move.advance > 0.0 and move_frame < move.startup:
		pos.x += facing * move.advance
	# Follow-up de string: botão pressionado (bufferizado) durante o golpe
	if queued_follow == "" and not move.followups.is_empty():
		for b in BUTTONS:
			if buffer[b] > 0 and move.followups.has(b):
				queued_follow = move.followups[b]
				buffer[b] = 0
				break
	if queued_follow != "" and move_frame >= move.chain_at:
		_start_move(queued_follow, false)
		return
	if move_frame >= move.total_frames():
		_to_neutral()


# ---------------------------------------------------------------- DANO

func take_block(m: MoveData, dir: int) -> void:
	move = null
	queued_follow = ""
	state = State.BLOCKSTUN
	state_timer = m.blockstun
	push_vel = dir * m.pushback * PUSH_K * 0.7


func push_back_attacker(m: MoveData, dir: int) -> void:
	push_vel = - dir * m.pushback * PUSH_K * 0.4


## Retorna o dano aplicado.
func take_hit(m: MoveData, dir: int, counter: bool, scale: float) -> int:
	var dmg: int = int(round(float(m.damage) * scale * (1.2 if counter else 1.0)))
	var floor_hp: int = 1 if immortal else 0
	hp = maxi(floor_hp, hp - dmg)
	var was_air: bool = state == State.LAUNCHED
	move = null
	queued_follow = ""
	if m.launcher or m.knockdown or was_air or hp <= 0:
		_launch(m, dir, was_air)
	else:
		state = State.HITSTUN
		state_timer = m.hitstun + (4 if counter else 0)
		push_vel = dir * m.pushback * PUSH_K
	return dmg


func _launch(m: MoveData, dir: int, was_air: bool) -> void:
	state = State.LAUNCHED
	push_vel = 0.0
	if was_air:
		juggle_count += 1
		if juggle_count <= 3:
			vel = Vector2(dir * 2.5, -11.0 + 2.0 * juggle_count)
		else:
			vel = Vector2(dir * 2.5, -2.0)
	elif m.launcher:
		juggle_count = 0
		vel = Vector2(dir * 2.0, -19.0)
	elif hp <= 0:
		juggle_count = 9
		vel = Vector2(dir * 5.0, -12.0)
	else:
		juggle_count = 9
		vel = Vector2(dir * 4.5, -9.0)
	pos.y -= 1.0


func take_throw(m: MoveData, dir: int) -> int:
	var floor_hp: int = 1 if immortal else 0
	hp = maxi(floor_hp, hp - m.damage)
	move = null
	queued_follow = ""
	state = State.LAUNCHED
	juggle_count = 9
	vel = Vector2(dir * 5.0, -12.0 if hp <= 0 else -8.0)
	pos.y -= 1.0
	return m.damage


# ---------------------------------------------------------------- DESENHO

func state_name() -> String:
	return State.keys()[state]


func _get_visual_animation() -> String:
	if state in [State.HITSTUN, State.BLOCKSTUN, State.LAUNCHED,
			State.KNOCKDOWN, State.KO]:
		return "hit"

	if state == State.ATTACK and move != null:
		return "kick" if move.limb == "leg" else "punch"

	return "idle"


func _get_visual_frame(animation: String) -> int:
	match animation:
		"idle":
			return int(tick_count / 8.0) % 10
		"punch":
			return mini(int(float(move_frame) / maxf(1.0, float(move.total_frames())) * 11.0), 10)
		"kick":
			return mini(int(float(move_frame) / maxf(1.0, float(move.total_frames())) * 14.0), 13)
		"hit":
			return int(tick_count / 4.0) % 7

	return 0


func _draw_sprite(c: CanvasItem) -> void:
	var animation := _get_visual_animation()
	var direction := "right" if facing > 0 else "left"
	var texture: Texture2D = SPRITES[animation + "_" + direction]

	var frame_count := 10
	match animation:
		"punch":
			frame_count = 11
		"kick":
			frame_count = 14
		"hit":
			frame_count = 7

	var frame := clampi(_get_visual_frame(animation), 0, frame_count - 1)

	var source := Rect2(
		Vector2(frame * SPRITE_FRAME_SIZE.x, 0),
		SPRITE_FRAME_SIZE
	)

	var destination_size := SPRITE_FRAME_SIZE * SPRITE_SCALE
	var destination := Rect2(
		Vector2(pos.x - destination_size.x / 2.0, pos.y - destination_size.y),
		destination_size
	)

	c.draw_texture_rect_region(
		texture,
		destination,
		source,
		Color.WHITE
	)



func draw(c: CanvasItem, show_boxes: bool) -> void:
	# Sombra do lutador
	c.draw_rect(
		Rect2(pos.x - 34.0, GROUND_Y - 4.0, 68.0, 8.0),
		Color(0, 0, 0, 0.35)
	)

	# Seleciona a animação conforme o estado de combate
	var animation := _get_visual_animation()
	var direction := "right" if facing > 0 else "left"

	var texture: Texture2D = SPRITES[animation + "_" + direction]

	# Quantidade de frames de cada animação
	var frame_count := 10

	match animation:
		"punch":
			frame_count = 11
		"kick":
			frame_count = 14
		"hit":
			frame_count = 7

	# Frame atual
	var frame := clampi(
		_get_visual_frame(animation),
		0,
		frame_count - 1
	)

	# Região do sprite na spritesheet
	var source := Rect2(
		Vector2(frame * SPRITE_FRAME_SIZE.x, 0),
		SPRITE_FRAME_SIZE
	)

	# Dimensões e posicionamento do personagem
	var destination_size := SPRITE_FRAME_SIZE * SPRITE_SCALE

	var destination := Rect2(
		Vector2(
			pos.x - destination_size.x / 2.0,
			pos.y - destination_size.y
		),
		destination_size
	)

	# Desenha o personagem
	c.draw_texture_rect_region(
		texture,
		destination,
		source,
		Color.WHITE
	)

	# Debug de combate: preservado
	if show_boxes:
		c.draw_rect(
			hurtbox(),
			Color(0.2, 0.8, 1.0, 0.9),
			false,
			2.0
		)

		var hb: Rect2 = hitbox()

		if hb.has_area():
			c.draw_rect(
				hb,
				Color(1.0, 0.15, 0.15, 0.45),
				true
			)

			c.draw_rect(
				hb,
				Color(1.0, 0.3, 0.3, 1.0),
				false,
				2.0
			)

		c.draw_string(
			ThemeDB.fallback_font,
			Vector2(pos.x - 60.0, pos.y - current_height() - 14.0),
			state_name(),
			HORIZONTAL_ALIGNMENT_CENTER,
			120.0,
			13,
			Color(1, 1, 1, 0.8)
		)
