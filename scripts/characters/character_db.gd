extends RefCounted
## Dados dos lutadores. Os golpes são uma tabela-base compartilhada; cada personagem
## aplica multiplicadores e sobrescritas. Para balancear, mexa AQUI, não na lógica.

const MoveData = preload("res://scripts/combat/move_data.gd")


static func _base_table() -> Array:
	var H: int = MoveData.Level.HIGH
	var M: int = MoveData.Level.MID
	var L: int = MoveData.Level.LOW
	var T: int = MoveData.Level.THROW
	return [
		# --- Strings de soco ---
		{"id": "1", "notation": "1", "level": H, "startup": 10, "active": 2, "recovery": 9,
			"damage": 6, "hitstun": 19, "blockstun": 12, "pushback": 30.0, "reach": 85.0,
			"chain_at": 14, "followups": {"rp": "1_2"}, "limb": "arm"},
		{"id": "1_2", "notation": "1,2", "level": H, "startup": 9, "active": 2, "recovery": 14,
			"damage": 8, "hitstun": 19, "blockstun": 9, "pushback": 40.0, "reach": 90.0,
			"chain_at": 16, "followups": {"lk": "1_2_3", "rk": "1_2_4"}, "limb": "arm"},
		{"id": "1_2_3", "notation": "1,2,3", "level": M, "startup": 10, "active": 3, "recovery": 22,
			"damage": 14, "hitstun": 16, "blockstun": 8, "pushback": 90.0, "reach": 105.0,
			"knockdown": true, "limb": "leg"},
		{"id": "1_2_4", "notation": "1,2,4", "level": L, "startup": 13, "active": 3, "recovery": 20,
			"damage": 12, "hitstun": 16, "blockstun": 10, "pushback": 70.0, "reach": 110.0,
			"limb": "leg"},
		{"id": "2", "notation": "2", "level": H, "startup": 12, "active": 2, "recovery": 14,
			"damage": 9, "hitstun": 18, "blockstun": 9, "pushback": 35.0, "reach": 95.0,
			"chain_at": 17, "followups": {"lk": "2_3"}, "limb": "arm"},
		{"id": "2_3", "notation": "2,3", "level": M, "startup": 11, "active": 3, "recovery": 20,
			"damage": 13, "hitstun": 15, "blockstun": 7, "pushback": 70.0, "reach": 105.0,
			"limb": "leg"},
		# --- Chutes ---
		{"id": "3", "notation": "3", "level": H, "startup": 14, "active": 3, "recovery": 17,
			"damage": 11, "hitstun": 17, "blockstun": 8, "pushback": 50.0, "reach": 105.0,
			"limb": "leg"},
		{"id": "4", "notation": "4", "level": M, "startup": 15, "active": 3, "recovery": 21,
			"damage": 15, "hitstun": 16, "blockstun": 8, "pushback": 80.0, "reach": 120.0,
			"limb": "leg"},
		# --- Direcionais ---
		{"id": "f2", "notation": "f+2", "level": M, "startup": 14, "active": 3, "recovery": 15,
			"damage": 14, "hitstun": 24, "blockstun": 12, "pushback": 60.0, "reach": 105.0,
			"advance": 2.5, "limb": "arm"},
		{"id": "df2", "notation": "d/f+2", "level": M, "startup": 15, "active": 3, "recovery": 24,
			"damage": 14, "hitstun": 12, "blockstun": 6, "pushback": 70.0, "reach": 105.0,
			"launcher": true, "limb": "arm"},
		{"id": "d1", "notation": "d+1", "level": M, "startup": 10, "active": 2, "recovery": 11,
			"damage": 5, "hitstun": 17, "blockstun": 11, "pushback": 25.0, "reach": 80.0,
			"from_crouch": true, "limb": "arm"},
		{"id": "d3", "notation": "d+3", "level": L, "startup": 14, "active": 2, "recovery": 13,
			"damage": 6, "hitstun": 18, "blockstun": 9, "pushback": 35.0, "reach": 95.0,
			"from_crouch": true, "limb": "leg"},
		{"id": "d4", "notation": "d+4", "level": L, "startup": 17, "active": 3, "recovery": 24,
			"damage": 12, "hitstun": 14, "blockstun": 8, "pushback": 70.0, "reach": 120.0,
			"knockdown": true, "from_crouch": true, "limb": "leg"},
		# --- Agarrão (1+3). Quebra: pressionar 1 durante a janela ---
		{"id": "throw", "notation": "1+3", "level": T, "startup": 12, "active": 2, "recovery": 26,
			"damage": 28, "hitstun": 0, "blockstun": 0, "pushback": 0.0, "reach": 65.0,
			"hitstop": 0, "limb": "arm"},
	]




static func _definitions() -> Dictionary:
	return {
		"saci": {
			"name": "SACI", "color": Color(0.13, 0.13, 0.18), "accent": Color(0.88, 0.16, 0.16),
			"hp": 100, "walk": 4.4, "back_walk": 3.4,
			"damage_mult": 0.9, "reach_mult": 0.95, "startup_delta": -1,
			"overrides": {"d3": {"startup": 12}, "f2": {"advance": 3.5}},
		},
		"curupira": {
			"name": "CURUPIRA", "color": Color(0.16, 0.42, 0.22), "accent": Color(0.96, 0.52, 0.1),
			"hp": 100, "walk": 3.4, "back_walk": 2.8,
			"damage_mult": 1.12, "reach_mult": 1.1, "startup_delta": 1,
			"overrides": {"df2": {"damage": 18}, "4": {"pushback": 100.0}},
		},
	}


static func get_character(id: String) -> Dictionary:
	var def: Dictionary = _definitions()[id]
	var moves: Dictionary = {}
	for row in _base_table():
		var d: Dictionary = row.duplicate(true)
		var move_id: String = d["id"]
		var is_followup: bool = move_id.contains("_")
		d["damage"] = int(round(float(d["damage"]) * float(def["damage_mult"])))
		d["reach"] = float(d["reach"]) * float(def["reach_mult"])
		if not is_followup and move_id != "throw":
			d["startup"] = maxi(8, int(d["startup"]) + int(def["startup_delta"]))
		var overrides: Dictionary = def["overrides"]
		if overrides.has(move_id):
			for k in overrides[move_id]:
				d[k] = overrides[move_id][k]
		moves[move_id] = _make(d)
	return {
		"id": id,
		"name": def["name"],
		"color": def["color"],
		"accent": def["accent"],
		"hp": def["hp"],
		"walk": def["walk"],
		"back_walk": def["back_walk"],
		"moves": moves,
	}


static func _make(d: Dictionary) -> MoveData:
	var m: MoveData = MoveData.new()
	for k in d:
		m.set(k, d[k])
	return m
