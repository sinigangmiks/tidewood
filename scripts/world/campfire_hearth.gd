extends StaticBody2D

## Starter Stone Campfire Hearth (M0-08).
## Uses 4-frame crackling fire, exact-aligned unshaded _emit mask, and 1 PointLight2D.

@onready var base_sprite: AnimatedSprite2D = $BaseSprite
@onready var emit_sprite: AnimatedSprite2D = $EmitSprite
@onready var hearth_light: PointLight2D = $HearthLight
@onready var embers: CPUParticles2D = $Embers

var _flicker_time: float = 0.0


func _ready() -> void:
	_build_frames()
	_build_light_texture()
	base_sprite.frame_changed.connect(func() -> void:
		emit_sprite.frame = base_sprite.frame
	)
	base_sprite.play(&"burn")
	emit_sprite.play(&"burn")


func _process(delta: float) -> void:
	_flicker_time += delta
	var target_energy: float = TimeManager.get_hearth_light_energy()
	var flicker: float = sin(_flicker_time * 9.5) * 0.06 + sin(_flicker_time * 17.3) * 0.035
	hearth_light.energy = maxf(0.15, target_energy + flicker)
	hearth_light.texture_scale = 1.0 + flicker * 0.08
	emit_sprite.modulate.a = clampf(0.88 + flicker * 0.6, 0.72, 1.0)


func _build_frames() -> void:
	var base_frames := SpriteFrames.new()
	base_frames.add_animation(&"burn")
	base_frames.set_animation_speed(&"burn", 7.0)
	base_frames.set_animation_loop(&"burn", true)

	var emit_frames := SpriteFrames.new()
	emit_frames.add_animation(&"burn")
	emit_frames.set_animation_speed(&"burn", 7.0)
	emit_frames.set_animation_loop(&"burn", true)

	for i in range(4):
		var b_tex: Texture2D = load("res://assets/art_sliced/lighting/m0_08_aligned/hearth_%d.png" % i) as Texture2D
		var e_tex: Texture2D = load("res://assets/art_sliced/lighting/m0_08_aligned/hearth_emit_%d.png" % i) as Texture2D
		if b_tex != null:
			base_frames.add_frame(&"burn", b_tex)
		if e_tex != null:
			emit_frames.add_frame(&"burn", e_tex)

	base_sprite.sprite_frames = base_frames
	emit_sprite.sprite_frames = emit_frames


func _build_light_texture() -> void:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.88, 0.58, 1.0),
		Color(0.98, 0.58, 0.24, 0.68),
		Color(0.75, 0.28, 0.14, 0.22),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 160
	tex.height = 160
	hearth_light.texture = tex
	hearth_light.color = Color("#FFAE57")
