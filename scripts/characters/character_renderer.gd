extends RefCounted
## Responsável exclusivamente pela apresentação visual do lutador.
## Não altera estado, colisões, movimentação ou regras de combate.

const FRAME_SIZE := Vector2(64.0, 64.0)
const DEFAULT_SCALE := 2.5

const SPRITE_PROFILES := {
	"vesna": {
		"idle_left": preload("res://assets/characters/vesna/sprites/vesna_idle_left_strip.png"),
		"idle_right": preload("res://assets/characters/vesna/sprites/vesna_idle_right_strip.png"),
		"punch_left": preload("res://assets/characters/vesna/sprites/vesna_punch_left_strip.png"),
		"punch_right": preload("res://assets/characters/vesna/sprites/vesna_punch_right_strip.png"),
		"kick_left": preload("res://assets/characters/vesna/sprites/vesna_kick_left_strip.png"),
		"kick_right": preload("res://assets/characters/vesna/sprites/vesna_kick_right_strip.png"),
		"hit_left": preload("res://assets/characters/vesna/sprites/vesna_hit_left_strip.png"),
		"hit_right": preload("res://assets/characters/vesna/sprites/vesna_hit_right_strip.png"),
	}
}

var sprite_profile: String = "vesna"
var sprite_scale: float = DEFAULT_SCALE


func _init(character_data: Dictionary = {}) -> void:
	sprite_profile = str(character_data.get("sprite_profile", "vesna"))
	sprite_scale = float(character_data.get("sprite_scale", DEFAULT_SCALE))


func draw(
	c: CanvasItem,
	pos: Vector2,
	ground_y: float,
	facing: int,
	state_name: String,
	move_limb: String,
	move_frame: int,
	move_total_frames: int,
	tick_count: int
) -> void:
	# Sombra visual, independente das caixas de colisão.
	c.draw_rect(
		Rect2(pos.x - 34.0, ground_y - 4.0, 68.0, 8.0),
		Color(0, 0, 0, 0.35)
	)

	var animation := _get_animation(state_name, move_limb)
	var direction := "right" if facing > 0 else "left"
	var profile: Dictionary = SPRITE_PROFILES.get(
		sprite_profile,
		SPRITE_PROFILES["vesna"]
	)
	var texture := profile.get(animation + "_" + direction) as Texture2D

	if texture == null:
		return

	var frame_count := _get_frame_count(animation)
	var available_frames := maxi(1, int(texture.get_width() / FRAME_SIZE.x))
	frame_count = mini(frame_count, available_frames)

	var frame := clampi(
		_get_frame(animation, move_frame, move_total_frames, tick_count),
		0,
		frame_count - 1
	)

	var source := Rect2(
		Vector2(frame * FRAME_SIZE.x, 0.0),
		FRAME_SIZE
	)

	var destination_size := FRAME_SIZE * sprite_scale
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


func _get_animation(state_name: String, move_limb: String) -> String:
	if state_name in ["HITSTUN", "BLOCKSTUN", "LAUNCHED", "KNOCKDOWN", "KO"]:
		return "hit"

	if state_name == "ATTACK":
		return "kick" if move_limb == "leg" else "punch"

	return "idle"


func _get_frame_count(animation: String) -> int:
	match animation:
		"punch":
			return 11
		"kick":
			return 14
		"hit":
			return 7
		_:
			return 10


func _get_frame(
	animation: String,
	move_frame: int,
	move_total_frames: int,
	tick_count: int
) -> int:
	match animation:
		"idle":
			return int(tick_count / 8.0) % 10
		"punch":
			return mini(
				int(float(move_frame) / maxf(1.0, float(move_total_frames)) * 11.0),
				10
			)
		"kick":
			return mini(
				int(float(move_frame) / maxf(1.0, float(move_total_frames)) * 14.0),
				13
			)
		"hit":
			return int(tick_count / 4.0) % 7
		_:
			return 0
