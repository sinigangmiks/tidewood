extends StaticBody2D

## Starter Stone Campfire Hearth (M0-08).
## Uses 4-frame crackling fire, exact-aligned unshaded _emit mask,
## and 1 soft cubic-falloff PointLight2D (energy 0.65, ±3% organic flicker).

@onready var base_sprite: AnimatedSprite2D = $BaseSprite
@onready var emit_sprite: AnimatedSprite2D = $EmitSprite
@onready var hearth_light: PointLight2D = $HearthLight
@onready var embers: CPUParticles2D = $Embers

var _flicker_time: float = 0.0


func _ready() -> void:
	_build_frames()
	_build_light_texture()
	base_sprite.frame_changed.connect(_sync_emit_frame)
	base_sprite.play(&"burn")
	emit_sprite.play(&"burn")


func _sync_emit_frame() -> void:
	emit_sprite.frame = base_sprite.frame


func _process(delta: float) -> void:
	_flicker_time += delta
	var target_energy: float = TimeManager.get_hearth_light_energy()
	# Subtle 3% organic flicker — never clips skin or cloak highlights.
	var organic: float = sin(_flicker_time * 5.2) * 0.02 + sin(_flicker_time * 11.7) * 0.01
	hearth_light.energy = maxf(0.08, target_energy * (1.0 + organic))
	hearth_light.texture_scale = 1.0 + organic * 0.5
	emit_sprite.modulate.a = clampf(0.84 + organic * 1.4, 0.76, 0.94)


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
	# Wide soft cubic falloff: alpha(t) = (1.0 - t)^3 so glow lifts darkness gracefully.
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	var steps: int = 8
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var inv: float = 1.0 - t
		var falloff: float = inv * inv * inv
		offsets.append(t)
		var col: Color = Color(1.0, 0.89, 0.70).lerp(Color(0.92, 0.56, 0.34), t)
		colors.append(Color(col.r, col.g, col.b, falloff))
	var grad := Gradient.new()
	grad.offsets = offsets
	grad.colors = colors
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 256
	tex.height = 256
	hearth_light.texture = tex
	hearth_light.color = Color("#FFCF96")
