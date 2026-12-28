class_name WildlifeAgent
extends Node2D

## Ambient animated coastal wildlife (v1.4.0 cohesive rim-lit 6-frame loops):
## sea_otter, seagull, fawn_deer, jellyfish_firefly.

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
	sh.modulate = Color(1, 1, 1, 0.28 if species == "seagull" else (0.18 if species == "jellyfish_firefly" else 0.44))
	sh.scale = Vector2(0.7, 0.7)
	sh.position = Vector2(0, 6 if species == "seagull" else -1)
	sh.z_index = -1
	add_child(sh)

	_sprite = AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	frames.add_animation(&"idle")
	frames.set_animation_loop(&"idle", true)

	var anim_key: String = "seagull"
	match species:
		"seagull":
			anim_key = "seagull"
			_speed = 24.0
			frames.set_animation_speed(&"idle", 8.0)
			_sprite.offset = Vector2(0, -24)
			_sprite.scale = Vector2(0.72, 0.72)
		"deer", "fawn_deer":
			anim_key = "fawn_deer"
			_speed = 11.0
			frames.set_animation_speed(&"idle", 7.0)
			_sprite.offset = Vector2(0, -14)
			_sprite.scale = Vector2(0.68, 0.68)
		"otter", "sea_otter":
			anim_key = "sea_otter"
			_speed = 10.0
			frames.set_animation_speed(&"idle", 7.0)
			_sprite.offset = Vector2(0, -10)
			_sprite.scale = Vector2(0.64, 0.64)
		"jellyfish_firefly", "jellyfish":
			anim_key = "jellyfish_firefly"
			_speed = 8.0
			frames.set_animation_speed(&"idle", 6.5)
			_sprite.offset = Vector2(0, -12)
			_sprite.scale = Vector2(0.58, 0.58)
			var mat := CanvasItemMaterial.new()
			mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
			_sprite.material = mat
		_: # sand_crab -> tide_crab idle or otter fallback
			anim_key = "sea_otter"
			_speed = 13.0
			frames.set_animation_speed(&"idle", 7.0)
			var crab_tex: Texture2D = load("res://assets/art_sliced/v140/anim_melee_enemies/tide_crab_move_0.png") as Texture2D
			var crab_tex2: Texture2D = load("res://assets/art_sliced/v140/anim_melee_enemies/tide_crab_move_2.png") as Texture2D
			if crab_tex != null:
				frames.add_frame(&"idle", crab_tex)
			if crab_tex2 != null:
				frames.add_frame(&"idle", crab_tex2)
			_sprite.offset = Vector2(0, -8)
			_sprite.scale = Vector2(0.52, 0.52)
			_sprite.sprite_frames = frames
			_sprite.play(&"idle")
			add_child(_sprite)
			return

	for f in range(6):
		var fp: String = "res://assets/art_sliced/v140/anim_wildlife/%s_f%d.png" % [anim_key, f]
		if ResourceLoader.exists(fp):
			frames.add_frame(&"idle", load(fp) as Texture2D)

	_sprite.sprite_frames = frames
	_sprite.play(&"idle")
	add_child(_sprite)


func _process(delta: float) -> void:
	_timer += delta
	var show_wildlife: bool = not TimeManager.crimson_tide_active
	if species == "seagull" or species == "deer" or species == "fawn_deer":
		show_wildlife = show_wildlife and TimeManager.current_phase != TimeManager.Phase.NIGHT
	elif species == "jellyfish_firefly" or species == "jellyfish":
		show_wildlife = (TimeManager.current_phase != TimeManager.Phase.DAY)
	visible = show_wildlife
	if not visible:
		return

	var range_x: float = 54.0 if species == "seagull" else (28.0 if (species == "deer" or species == "fawn_deer") else 22.0)
	position.x += _dir * _speed * delta
	if position.x > _home_pos.x + range_x:
		_dir = -1.0
	elif position.x < _home_pos.x - range_x:
		_dir = 1.0

	if species == "seagull":
		position.y = _home_pos.y + sin(_timer * 2.2 + _phase_offset) * 5.0
	elif species == "otter" or species == "sea_otter" or species == "jellyfish_firefly":
		position.y = _home_pos.y + sin(_timer * 3.0 + _phase_offset) * 1.8

	if _sprite != null:
		_sprite.flip_h = (_dir < 0.0)
