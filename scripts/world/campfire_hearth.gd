extends StaticBody2D

## Modular 2.5D Campfire Hearth (v1.4.0 Rule Compliant):
##   - Static Layer 2 unlit stone ring base (`hearth_unlit_base_L2.png`)
##   - Lightweight looping flame overlay (`flame_0..3.png`) + drifting smoke (`smoke_0..1.png`)
##   - Single soft cubic-falloff PointLight2D (strict 2-light cap preserved!)

@onready var base_sprite: AnimatedSprite2D = $BaseSprite
@onready var emit_sprite: AnimatedSprite2D = $EmitSprite
@onready var hearth_light: PointLight2D = $HearthLight
@onready var embers: CPUParticles2D = $Embers

var _flicker_time: float = 0.0
var _smoke_spr: Sprite2D = null
var _smoke_tex: Array[Texture2D] = []


func _ready() -> void:
	_build_modular_hearth()
	_build_light_texture()
	emit_sprite.play(&"burn")


func _process(delta: float) -> void:
	_flicker_time += delta
	var target_energy: float = TimeManager.get_hearth_light_energy()
	var organic: float = sin(_flicker_time * 5.2) * 0.02 + sin(_flicker_time * 11.7) * 0.01
	hearth_light.energy = maxf(0.10, target_energy * (1.0 + organic))
	hearth_light.texture_scale = 1.38 + organic * 0.65
	emit_sprite.modulate.a = clampf(0.90 + organic * 1.4, 0.80, 0.98)
	if _smoke_spr != null and _smoke_tex.size() >= 2:
		var idx: int = int(floor(_flicker_time * 2.2)) % 2
		_smoke_spr.texture = _smoke_tex[idx]
		_smoke_spr.position.y = -24.0 - fmod(_flicker_time * 8.0, 10.0)
		_smoke_spr.modulate.a = clampf(0.42 - fmod(_flicker_time * 0.4, 0.32), 0.08, 0.42)


func _build_modular_hearth() -> void:
	# 1. Static unlit stone-ring tripod base (ZERO static geometry duplicated in anim frames!)
	var base_frames := SpriteFrames.new()
	base_frames.add_animation(&"static")
	var base_tex: Texture2D = load("res://assets/art_sliced/v140/modular_buildings_25d/hearth_unlit_base_L2.png") as Texture2D
	if base_tex != null:
		base_frames.add_frame(&"static", base_tex)
	base_sprite.sprite_frames = base_frames
	base_sprite.scale = Vector2(0.62, 0.62)
	base_sprite.offset = Vector2(0, -18)
	base_sprite.play(&"static")

	# 2. Tiny isolated animated flame overlay
	var emit_frames := SpriteFrames.new()
	emit_frames.add_animation(&"burn")
	emit_frames.set_animation_speed(&"burn", 8.5)
	emit_frames.set_animation_loop(&"burn", true)
	for i in range(4):
		var ft: Texture2D = load("res://assets/art_sliced/v140/building_fx_overlays/flame_%d.png" % i) as Texture2D
		if ft != null:
			emit_frames.add_frame(&"burn", ft)
	emit_sprite.sprite_frames = emit_frames
	emit_sprite.scale = Vector2(0.32, 0.32)
	emit_sprite.position = Vector2(0, -5)
	emit_sprite.offset = Vector2(0, -12)

	# 3. Subtle rising smoke overlay (smoke_0..1)
	_smoke_tex.clear()
	for s in range(2):
		var st: Texture2D = load("res://assets/art_sliced/v140/building_fx_overlays/smoke_%d.png" % s) as Texture2D
		if st != null:
			_smoke_tex.append(st)
	if not _smoke_tex.is_empty():
		_smoke_spr = Sprite2D.new()
		_smoke_spr.name = "SmokeOverlay"
		_smoke_spr.texture = _smoke_tex[0]
		_smoke_spr.scale = Vector2(0.34, 0.34)
		_smoke_spr.position = Vector2(0, -24)
		_smoke_spr.modulate = Color(0.92, 0.92, 0.95, 0.36)
		add_child(_smoke_spr)


func _build_light_texture() -> void:
	var soft_path: String = "res://assets/runtime/textures/pointlight_cubic_soft.png"
	if ResourceLoader.exists(soft_path):
		hearth_light.texture = load(soft_path) as Texture2D
		hearth_light.color = Color("#FFCC84")
		hearth_light.texture_scale = 1.38
		return
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.89, 0.70, 1.0), Color(0.96, 0.72, 0.48, 0.2), Color(0.92, 0.56, 0.34, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 256
	tex.height = 256
	hearth_light.texture = tex
	hearth_light.color = Color("#FFCF96")
