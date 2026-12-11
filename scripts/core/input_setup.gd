extends RefCounted
## Registra as ações de input por código (p1_left, p1_lp, ...), com teclado e controle.
## Layout Tekken: lp=1 (soco esq.), rp=2 (soco dir.), lk=3 (chute esq.), rk=4 (chute dir.)

const KEYS := {
	"p1": {
		"left": [KEY_A], "right": [KEY_D], "up": [KEY_W], "down": [KEY_S],
		"lp": [KEY_F, KEY_U], "rp": [KEY_G, KEY_I], "lk": [KEY_V, KEY_J], "rk": [KEY_B, KEY_K],
	},
	"p2": {
		"left": [KEY_LEFT], "right": [KEY_RIGHT], "up": [KEY_UP], "down": [KEY_DOWN],
		"lp": [KEY_KP_4, KEY_O], "rp": [KEY_KP_5, KEY_P], "lk": [KEY_KP_1, KEY_L], "rk": [KEY_KP_2, KEY_SEMICOLON],
	},
}

# Controle: quadrado/X=1, triângulo/Y=2, X/A=3, bolinha/B=4 (posições do PlayStation/Xbox)
const PAD_BUTTONS := {
	"lp": JOY_BUTTON_X, "rp": JOY_BUTTON_Y, "lk": JOY_BUTTON_A, "rk": JOY_BUTTON_B,
	"up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN,
	"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT,
}

const PAD_AXES := {
	"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
	"up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0],
}


static func register() -> void:
	for player in KEYS:
		var device: int = 0 if player == "p1" else 1
		for action in KEYS[player]:
			var act: String = "%s_%s" % [player, action]
			if InputMap.has_action(act):
				InputMap.erase_action(act)
			InputMap.add_action(act, 0.5)
			for keycode in KEYS[player][action]:
				var ev := InputEventKey.new()
				ev.physical_keycode = keycode
				InputMap.action_add_event(act, ev)
			var jb := InputEventJoypadButton.new()
			jb.device = device
			jb.button_index = PAD_BUTTONS[action]
			InputMap.action_add_event(act, jb)
			if PAD_AXES.has(action):
				var jm := InputEventJoypadMotion.new()
				jm.device = device
				jm.axis = PAD_AXES[action][0]
				jm.axis_value = PAD_AXES[action][1]
				InputMap.action_add_event(act, jm)
