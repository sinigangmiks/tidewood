class_name WildlifeAgent
extends Node2D

## Ambient daytime coastal wildlife (M1-07): seagulls, deer, sea otters, sand crabs.

var species: String = "seagull"
var _home_pos: Vector2 = Vector2.ZERO
var _dir: float = 1.0
var _speed: float = 16.0
var _timer: float = 0.0
var _phase_offset: float = 0.0
var _sprite: AnimatedSprite2D = null


func setup(spec: String, start_pos: Vector2, seed_offset: float = 0.0) -> void:
	species = spec
	position = start_pos
	_home_pos = start_pos
	_phase_offset = seed_offset

	var sh := Sprite2D.new()
	sh.texture = load("res://assets/art_sliced/vfx/m0_07/shadow_sm.png") as Texture2D
	sh.modulate = Color(1, 1, 1, 0.36 if species == "seagull" else 0.50)
	sh.scale = Vector2(0.7, 0.7)
	sh.position = Vector2(0, 6 if species == "seagull" else -1)
	sh.z_index = -1
	add_child(sh)

	_sprite = AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	frames.add_animation(&"idle")
	frames.set_animation_loop(&"idle", true)

	match species:
		"seagull":
			_speed = 24.0
			frames.set_animation_speed(&"idle", 5.5)
			for c in [2, 3]:
				frames.add_frame(&"idle", load("res://assets/art_sliced/entities/m1_07/r0_c%d.png" % c) as Texture2D)
			_sprite.offset = Vector2(0, -24)
		"deer":
			_speed = 11.0
			frames.set_animation_speed(&"idle", 3.5)
			for c in [0, 1, 2, 1]:
				frames.add_frame(&"idle", load("res://assets/art_sliced/entities/m1_07/r1_c%d.png" % c) as Texture2D)
			_sprite.offset = Vector2(0, -14)
		"otter":
			_speed = 10.0
			frames.set_animation_speed(&"idle", 2.8)
			for c in [0, 1]:
				frames.add_frame(&"idle", load("res://assets/art_sliced/entities/m1_07/r2_c%d.png" % c) as Texture2D)
			_sprite.offset = Vector2(0, -10)
		_: # sand_crab
			_speed = 14.0
			frames.set_animation_speed(&"idle", 6.0)
			for c in [0, 1]:
				frames.add_frame(&"idle", load("res://assets/art_sliced/entities/m1_07/r3_c%d.png" % c) as Texture2D)
			_sprite.offset = Vector2(0, -8)
			_sprite.scale = Vector2(0.75, 0.75)

	_sprite.sprite_frames = frames
	_sprite.play(&"idle")
	add_child(_sprite)


func _process(delta: float) -> void:
	_timer += delta
	# Ambient wildlife rests peacefully during heavy storms or deep night (except otters/crabs subtly).
	var show_wildlife: bool = not TimeManager.crimson_tide_active
	if species == "seagull" or species == "deer":
		show_wildlife = show_wildlife and TimeManager.current_phase != TimeManager.Phase.NIGHT
	visible = show_wildlife
	if not visible:
		return

	var range_x: float = 52.0 if species == "seagull" else (28.0 if species == "deer" else 22.0)
	position.x += _dir * _speed * delta
	if position.x > _home_pos.x + range_x:
		_dir = -1.0
	elif position.x < _home_pos.x - range_x:
		_dir = 1.0

	if species == "seagull":
		position.y = _home_pos.y + sin(_timer * 2.2 + _phase_offset) * 5.0
	elif species == "otter":
		position.y = _home_pos.y + sin(_timer * 3.0 + _phase_offset) * 1.5

	if _sprite != null:
		_sprite.flip_h = (_dir < 0.0)
