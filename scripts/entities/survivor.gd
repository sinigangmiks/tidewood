extends CharacterBody2D

## Playable hooded survivor (M0-06 + HSV palette swap, M0-18/M0-19 unlockable outfits,
## and redone v2 M1-08 swim / log raft / rowboat / bamboo rod fishing animations).
## Supports instant manual VirtualJoystick / WASD override over AutopilotManager.

signal action_triggered(action_name: String)
signal manual_input_detected

const MOVE_SPEED: float = 82.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var lantern_light: PointLight2D = $PlayerLantern

var _facing: StringName = &"down"
var _shader_mat: ShaderMaterial = null
var _hop_tween: Tween = null
var _water_mode: String = "none" # "none" | "swim" | "raft" | "rowboat" | "fish"
var _fishing_timer: float = 0.0
var _autopilot_vec: Vector2 = Vector2.ZERO
var _default_frames: SpriteFrames = null
var _outfit_frames: Dictionary = {}
var _maritime_frames: SpriteFrames = null
var speed_multiplier: float = 1.0


func _ready() -> void:
	_build_all_frames()
	_setup_shader()
	_setup_lantern_texture()
	GameConfig.customization_changed.connect(_apply_palette)
	GameConfig.outfit_changed.connect(_on_outfit_changed)
	_apply_active_visual_mode()
	_update_lantern_light()


func _exit_tree() -> void:
	if GameConfig.customization_changed.is_connected(_apply_palette):
		GameConfig.customization_changed.disconnect(_apply_palette)
	if GameConfig.outfit_changed.is_connected(_on_outfit_changed):
		GameConfig.outfit_changed.disconnect(_on_outfit_changed)


func set_autopilot_vector(vec: Vector2) -> void:
	_autopilot_vec = vec


func get_water_mode() -> String:
	return _water_mode


func set_water_mode(mode: String) -> void:
	if mode == _water_mode:
		return
	if _water_mode == "fish" and _fishing_timer > 0.0:
		return
	_water_mode = mode
	_apply_active_visual_mode()


func play_fishing_cast(duration: float = 1.1) -> void:
	_water_mode = "fish"
	_fishing_timer = duration
	_apply_active_visual_mode()
	sprite.play(&"fish")


func _physics_process(delta: float) -> void:
	if _fishing_timer > 0.0:
		_fishing_timer -= delta
		velocity = Vector2.ZERO
		move_and_slide()
		if _fishing_timer <= 0.0:
			_water_mode = "none"
			_apply_active_visual_mode()
		_update_lantern_light()
		return

	var manual_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var move_vec: Vector2 = manual_vec
	if manual_vec.length_squared() > 0.02:
		manual_input_detected.emit()
	elif _autopilot_vec.length_squared() > 0.02:
		move_vec = _autopilot_vec

	var terrain_mult: float = 0.68 if _water_mode == "swim" else (1.12 if _water_mode == "rowboat" else (0.94 if _water_mode == "raft" else 1.0))
	velocity = move_vec * (MOVE_SPEED * speed_multiplier * terrain_mult)
	move_and_slide()

	if move_vec.length_squared() > 0.01:
		if _water_mode == "swim":
			sprite.flip_h = move_vec.x < -0.05
			_play_if_needed(&"swim")
		elif _water_mode == "raft":
			sprite.flip_h = move_vec.x < -0.05
			_play_if_needed(&"raft")
		elif _water_mode == "rowboat":
			# Per Pack v3 M1-08 spec: cols 0,1,3 for side rowing, col 2 for north rowing!
			if move_vec.y < -0.35 and absf(move_vec.y) > absf(move_vec.x):
				sprite.flip_h = false
				_play_if_needed(&"rowboat_north")
			else:
				sprite.flip_h = move_vec.x < -0.05
				_play_if_needed(&"rowboat_side")
		else:
			if absf(move_vec.x) > absf(move_vec.y):
				_facing = &"left" if move_vec.x < 0.0 else &"right"
				sprite.flip_h = (move_vec.x < 0.0)
				_play_if_needed(&"walk_right")
			elif move_vec.y < 0.0:
				_facing = &"up"
				sprite.flip_h = false
				_play_if_needed(&"walk_up")
			else:
				_facing = &"down"
				sprite.flip_h = false
				_play_if_needed(&"walk_down")
	else:
		if _water_mode == "none":
			sprite.stop()
			sprite.frame = 0
		elif _water_mode == "swim":
			sprite.pause()
			sprite.frame = 0
		else:
			sprite.pause()

	_update_lantern_light()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("action_attack"):
		trigger_action("attack")
	elif event.is_action_pressed("action_interact"):
		trigger_action("interact")
	elif event.is_action_pressed("action_build"):
		trigger_action("build")
	elif event.is_action_pressed("action_rest"):
		trigger_action("rest")
	elif event.is_action_pressed("toggle_inventory"):
		trigger_action("inventory")
	elif event.is_action_pressed("toggle_map"):
		trigger_action("map")


func trigger_action(action_name: String) -> void:
	if _hop_tween != null and _hop_tween.is_valid():
		_hop_tween.kill()
	_hop_tween = create_tween()
	_hop_tween.tween_property(sprite, "scale", Vector2(1.12, 0.9), 0.07)
	_hop_tween.tween_property(sprite, "scale", Vector2(0.96, 1.08), 0.08)
	_hop_tween.tween_property(sprite, "scale", Vector2.ONE, 0.08)
	action_triggered.emit(action_name)


func get_facing() -> StringName:
	return _facing


func _play_if_needed(anim: StringName) -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim):
		if sprite.animation != anim or not sprite.is_playing():
			sprite.play(anim)


func _on_outfit_changed(_idx: int) -> void:
	_apply_active_visual_mode()


func _apply_active_visual_mode() -> void:
	if _water_mode != "none" and _maritime_frames != null:
		sprite.sprite_frames = _maritime_frames
		sprite.material = null
		sprite.offset = Vector2(0, -18)
		match _water_mode:
			"swim":
				_play_if_needed(&"swim")
			"raft":
				_play_if_needed(&"raft")
			"rowboat":
				_play_if_needed(&"rowboat_side")
			"fish":
				_play_if_needed(&"fish")
		return

	sprite.offset = Vector2(0, -16)
	var oi: int = GameConfig.active_outfit_index
	if oi >= 0 and _outfit_frames.has(oi):
		sprite.sprite_frames = _outfit_frames[oi] as SpriteFrames
		sprite.material = null
		_play_if_needed(&"walk_down")
		sprite.stop()
		sprite.frame = 0
	else:
		sprite.sprite_frames = _default_frames
		sprite.material = _shader_mat
		_apply_palette()
		_play_if_needed(&"walk_down")
		sprite.stop()
		sprite.frame = 0


func _build_all_frames() -> void:
	# 1. Default customizable M0-06 (palette-swapped)
	_default_frames = SpriteFrames.new()
	for entry in [[&"walk_down", 0], [&"walk_up", 1], [&"walk_right", 2]]:
		var aname: StringName = entry[0] as StringName
		var ri: int = int(entry[1])
		_default_frames.add_animation(aname)
		_default_frames.set_animation_speed(aname, 7.5)
		_default_frames.set_animation_loop(aname, true)
		for ci in range(4):
			var tex: Texture2D = load("res://assets/art_sliced/characters/m0_06/r%d_c%d.png" % [ri, ci]) as Texture2D
			if tex != null:
				_default_frames.add_frame(aname, tex)

	# 2. Unlockable M0-18 + M0-19 Outfits (0..3)
	for oi in range(4):
		var f := SpriteFrames.new()
		f.add_animation(&"walk_down")
		f.set_animation_speed(&"walk_down", 6.5)
		f.set_animation_loop(&"walk_down", true)
		f.add_frame(&"walk_down", load("res://assets/art_sliced/characters/m0_18/r%d_c0.png" % oi) as Texture2D)
		f.add_frame(&"walk_down", load("res://assets/art_sliced/characters/m0_19/r%d_c0.png" % oi) as Texture2D)
		f.add_frame(&"walk_down", load("res://assets/art_sliced/characters/m0_18/r%d_c0.png" % oi) as Texture2D)
		f.add_frame(&"walk_down", load("res://assets/art_sliced/characters/m0_19/r%d_c1.png" % oi) as Texture2D)

		f.add_animation(&"walk_up")
		f.set_animation_speed(&"walk_up", 5.5)
		f.set_animation_loop(&"walk_up", true)
		f.add_frame(&"walk_up", load("res://assets/art_sliced/characters/m0_18/r%d_c1.png" % oi) as Texture2D)

		f.add_animation(&"walk_right")
		f.set_animation_speed(&"walk_right", 6.5)
		f.set_animation_loop(&"walk_right", true)
		f.add_frame(&"walk_right", load("res://assets/art_sliced/characters/m0_19/r%d_c2.png" % oi) as Texture2D)
		f.add_frame(&"walk_right", load("res://assets/art_sliced/characters/m0_18/r%d_c3.png" % oi) as Texture2D)
		f.add_frame(&"walk_right", load("res://assets/art_sliced/characters/m0_19/r%d_c3.png" % oi) as Texture2D)
		_outfit_frames[oi] = f

	# 3. Maritime & Fishing (redone v2 M1-08)
	_maritime_frames = SpriteFrames.new()
	for entry in [[&"swim", 0, [0, 1, 2, 3], 6.0], [&"raft", 1, [0, 1, 2, 3], 5.5], [&"rowboat_side", 2, [0, 1, 3], 5.5], [&"rowboat_north", 2, [2], 3.0], [&"fish", 3, [0, 1, 2, 3], 4.0]]:
		var aname: StringName = entry[0] as StringName
		var ri: int = int(entry[1])
		var cols: Array = entry[2] as Array
		_maritime_frames.add_animation(aname)
		_maritime_frames.set_animation_speed(aname, float(entry[3]))
		_maritime_frames.set_animation_loop(aname, aname != &"fish")
		for ci in cols:
			var t: Texture2D = load("res://assets/art_sliced/characters/m1_08/r%d_c%d.png" % [ri, int(ci)]) as Texture2D
			if t != null:
				_maritime_frames.add_frame(aname, t)


func _setup_shader() -> void:
	var shader: Shader = load("res://shaders/survivor_palette_swap.gdshader") as Shader
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = shader


func _apply_palette() -> void:
	if _shader_mat != null:
		GameConfig.apply_survivor_shader(_shader_mat)


func _setup_lantern_texture() -> void:
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	var steps: int = 8
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var inv: float = 1.0 - t
		var falloff: float = inv * inv * inv
		offsets.append(t)
		var col: Color = Color(1.0, 0.92, 0.78).lerp(Color(0.88, 0.64, 0.42), t)
		colors.append(Color(col.r, col.g, col.b, falloff))
	var grad := Gradient.new()
	grad.offsets = offsets
	grad.colors = colors
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 160
	tex.height = 160
	lantern_light.texture = tex
	lantern_light.color = Color("#FFE0B5")


func _update_lantern_light() -> void:
	var want_energy: float = TimeManager.get_player_lantern_energy()
	lantern_light.energy = want_energy
	lantern_light.visible = want_energy > 0.01
