extends CharacterBody2D

## Playable hooded survivor (M0-06 + HSV palette swap shader).
## Moves via Input actions (WASD/Arrows and Godot 4.8 VirtualJoystick).

signal action_triggered(action_name: String)

const MOVE_SPEED: float = 78.0

@onready var sprite: AnimatedSprite2D = $Sprite
@onready var lantern_light: PointLight2D = $PlayerLantern

var _facing: StringName = &"down"
var _shader_mat: ShaderMaterial = null
var _hop_tween: Tween = null


func _ready() -> void:
	_build_sprite_frames()
	_setup_shader()
	_setup_lantern_texture()
	GameConfig.customization_changed.connect(_apply_palette)
	_apply_palette()
	_update_lantern_light()


func _exit_tree() -> void:
	if GameConfig.customization_changed.is_connected(_apply_palette):
		GameConfig.customization_changed.disconnect(_apply_palette)


func _physics_process(_delta: float) -> void:
	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = input_vec * MOVE_SPEED
	move_and_slide()

	if input_vec.length_squared() > 0.01:
		if absf(input_vec.x) > absf(input_vec.y):
			if input_vec.x < 0.0:
				_facing = &"left"
				sprite.flip_h = true
				_play_if_needed(&"walk_right")
			else:
				_facing = &"right"
				sprite.flip_h = false
				_play_if_needed(&"walk_right")
		elif input_vec.y < 0.0:
			_facing = &"up"
			sprite.flip_h = false
			_play_if_needed(&"walk_up")
		else:
			_facing = &"down"
			sprite.flip_h = false
			_play_if_needed(&"walk_down")
	else:
		sprite.stop()
		sprite.frame = 0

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
	if sprite.animation != anim or not sprite.is_playing():
		sprite.play(anim)


func _build_sprite_frames() -> void:
	var frames := SpriteFrames.new()
	var defs: Array[Array] = [
		[&"walk_down", 0],
		[&"walk_up", 1],
		[&"walk_right", 2],
	]
	for entry in defs:
		var anim_name: StringName = entry[0] as StringName
		var row_i: int = int(entry[1])
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, 7.5)
		frames.set_animation_loop(anim_name, true)
		for col_i in range(4):
			var tex: Texture2D = load("res://assets/art_sliced/characters/m0_06/r%d_c%d.png" % [row_i, col_i]) as Texture2D
			if tex != null:
				frames.add_frame(anim_name, tex)
	sprite.sprite_frames = frames
	sprite.animation = &"walk_down"
	sprite.frame = 0


func _setup_shader() -> void:
	var shader: Shader = load("res://shaders/survivor_palette_swap.gdshader") as Shader
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = shader
	sprite.material = _shader_mat


func _apply_palette() -> void:
	if _shader_mat != null:
		GameConfig.apply_survivor_shader(_shader_mat)


func _setup_lantern_texture() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.85, 0.55, 1.0),
		Color(0.95, 0.62, 0.28, 0.42),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 96
	tex.height = 96
	lantern_light.texture = tex
	lantern_light.color = Color("#FFCF82")


func _update_lantern_light() -> void:
	var want_energy: float = 0.0
	if TimeManager.crimson_tide_active:
		want_energy = 0.9
	elif TimeManager.current_phase == TimeManager.Phase.NIGHT:
		want_energy = 0.72
	elif TimeManager.current_phase == TimeManager.Phase.DUSK:
		want_energy = lerpf(0.0, 0.65, clampf((TimeManager.current_hour - TimeManager.DUSK_START) / 3.0, 0.0, 1.0))
	lantern_light.energy = want_energy
	lantern_light.visible = want_energy > 0.02
