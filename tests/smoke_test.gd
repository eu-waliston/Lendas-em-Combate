extends SceneTree
## Teste de fumaça headless:
##   godot --headless --path . -s tests/smoke_test.gd
## Simula inputs reais e confere o comportamento básico do combate.

var main: Node2D
var frame: int = 0
var failures: int = 0
var step: int = 0
var step_frame: int = 0


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func check(cond: bool, msg: String) -> void:
	if cond:
		print("  OK   ", msg)
	else:
		print("  FAIL ", msg)
		failures += 1


func press(action: String) -> void:
	Input.action_press(action)


func release_all() -> void:
	for p in ["p1", "p2"]:
		for a in ["left", "right", "up", "down", "lp", "rp", "lk", "rk"]:
			Input.action_release("%s_%s" % [p, a])


func _physics_process(_delta: float) -> bool:
	frame += 1
	step_frame += 1
	var f1 = main.fighters[0]
	var f2 = main.fighters[1]
	match step:
		0:  # espera a intro acabar
			if main.phase == main.Phase.FIGHT:
				check(true, "intro terminou e a luta começou")
				check(f1.character_renderer != null, "Saci inicializou seu renderizador visual")
				check(f2.character_renderer != null, "Curupira inicializou seu renderizador visual")
				_next()
		1:  # P1 anda para frente
			press("p1_right")
			if step_frame == 60:
				release_all()
				check(f1.pos.x > 430.0 + 100.0, "P1 andou para frente (x=%.0f)" % f1.pos.x)
				_next()
		2:  # aproxima até ficar a ~90px e testa o jab (1)
			if f2.pos.x - f1.pos.x > 95.0:
				press("p1_right")
			else:
				release_all()
				f2.dummy_mode = 1
				_next()
		3:
			if step_frame == 10:
				press("p1_lp")
			if step_frame == 11:
				release_all()
			if main.last_info.has("notation") and step_frame > 12:
				check(main.last_info["notation"] == "1", "jab (1) acertou")
				check(main.last_info["result"] == "ACERTOU", "resultado = ACERTOU")
				check(f2.hp < 100, "dano aplicado (hp=%d)" % f2.hp)
				check(main.last_info["adv"] == 8, "vantagem no hit = +8 (veio %d)" % main.last_info["adv"])
				_next()
			elif step_frame > 60:
				check(false, "jab não acertou em 60 frames (dist=%.0f)" % (f2.pos.x - f1.pos.x))
				_next()
		4:  # espera neutro e testa string 1,2
			if step_frame == 60:
				f1.pos.x = f2.pos.x - 85.0
				f1.state = f1.State.IDLE
			if step_frame == 70:
				main.last_info = {}
				press("p1_lp")
			if step_frame == 71:
				release_all()
			if step_frame == 75:
				press("p1_rp")
			if step_frame == 76:
				release_all()
			if step_frame == 120:
				check(main.last_info.has("notation") and main.last_info["notation"] == "1,2", "string 1,2 saiu (última = %s)" % str(main.last_info.get("notation", "?")))
				_next()
		5:  # guarda em pé do dummy: golpe médio deve ser bloqueado
			if step_frame == 1:
				f2.dummy_mode = 2
				f2.hp = 100
				f1.state = f1.State.IDLE
				f1.pos.x = f2.pos.x - 90.0
			if step_frame == 90:
				main.last_info = {}
				press("p1_rk")
			if step_frame == 91:
				release_all()
			if step_frame == 160:
				check(main.last_info.get("result", "") == "BLOQUEADO", "golpe 4 (médio) bloqueado em pé (result=%s)" % str(main.last_info.get("result", "?")))
				check(main.last_info.get("adv", 0) <= -10, "4 é punível no bloqueio (adv=%s)" % str(main.last_info.get("adv", "?")))
				_next()
		6:  # baixo (d+4) contra guarda em pé deve acertar
			if step_frame == 1:
				f1.state = f1.State.IDLE
				f1.pos.x = f2.pos.x - 100.0
				f2.dummy_mode = 2
			if step_frame == 80:
				main.last_info = {}
				press("p1_down")
				press("p1_lk")
			if step_frame == 82:
				release_all()
			if step_frame == 170:
				check(main.last_info.get("notation", "") == "d+3", "d+3 saiu (notação=%s)" % str(main.last_info.get("notation", "?")))
				check(main.last_info.get("result", "") == "ACERTOU", "baixo vence guarda em pé (result=%s)" % str(main.last_info.get("result", "?")))
				_next()
		7:  # launcher d/f+2 no dummy parado
			if step_frame == 1:
				f2.dummy_mode = 1
				f2.hp = 100
				f1.state = f1.State.IDLE
				f1.pos.x = f2.pos.x - 95.0
			if step_frame == 100:
				main.last_info = {}
				press("p1_down")
				press("p1_right")
				press("p1_rp")
			if step_frame == 102:
				release_all()
			if step_frame == 130:
				check(f2.state == f2.State.LAUNCHED, "d/f+2 lançou o oponente (estado=%s)" % f2.state_name())
				check(f2.pos.y < 620.0, "oponente no ar")
				_next()
		8:  # agarrão e quebra
			if step_frame == 120:
				f2.dummy_mode = 1
				f2.hp = 100
				f1.state = f1.State.IDLE
				f1.pos = Vector2(500, 620)
				f2.pos = Vector2(560, 620)
				f2.state = f2.State.IDLE
				f2.vel = Vector2.ZERO
				main.last_info = {}
			if step_frame == 125:
				press("p1_lp")
				press("p1_lk")
			if step_frame == 127:
				release_all()
			if step_frame == 150:
				check(f2.state == f2.State.THROWN or main.last_info.get("result", "") == "AGARRÃO", "agarrão conectou")
				_next()
		9:
			if step_frame == 400:
				print("Estado final: P1 hp=%d P2 hp=%d" % [f1.hp, f2.hp])
				print("RESULTADO: ", "OK" if failures == 0 else "%d FALHA(S)" % failures)
				quit(0 if failures == 0 else 1)
	if frame > 3000:
		print("TIMEOUT no passo ", step)
		quit(2)
	return false


func _next() -> void:
	release_all()
	step += 1
	step_frame = 0
