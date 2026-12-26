extends StaticBody2D

## Coastal Lantern Post (M0-09).
## Auto-ignites at 17:30 Dusk using unshaded _emit mask + additive halo (zero extra PointLight2D).

const TEX_UNLIT: Texture2D = preload("res://assets/art_sliced/lighting/m0_09_aligned/lantern_unlit.png")
const TEX_LIT: Texture2D = preload("res://assets/art_sliced/lighting/m0_09_aligned/lantern_lit.png")
const TEX_EMIT: Texture2D = preload("res://assets/art_sliced/lighting/m0_09_aligned/lantern_emit.png")

@onready var post_sprite: Sprite2D = $PostSprite
@onready var emit_sprite: Sprite2D = $EmitSprite
@onready var halo_sprite: Sprite2D = $HaloSprite

var _pulse_time: float = 0.0
var _is_lit: bool = false


func _ready() -> void:
	post_sprite.texture = TEX_UNLIT
	emit_sprite.texture = TEX_EMIT
	halo_sprite.texture = _build_soft_halo()
	TimeManager.lanterns_should_ignite_changed.connect(_set_lit)
	_set_lit(TimeManager.lanterns_lit)


func _exit_tree() -> void:
	if TimeManager.lanterns_should_ignite_changed.is_connected(_set_lit):
		TimeManager.lanterns_should_ignite_changed.disconnect(_set_lit)


func _process(delta: float) -> void:
	if not _is_lit:
		return
	_pulse_time += delta
	var pulse: float = sin(_pulse_time * 4.5) * 0.08
	emit_sprite.modulate.a = clampf(0.92 + pulse, 0.78, 1.0)
	halo_sprite.modulate.a = clampf(0.32 + pulse * 0.6, 0.2, 0.44)
	halo_sprite.scale = Vector2.ONE * (1.0 + pulse * 0.35)


func _set_lit(lit: bool) -> void:
	_is_lit = lit
	post_sprite.texture = TEX_LIT if lit else TEX_UNLIT
	emit_sprite.visible = lit
	halo_sprite.visible = lit


func _build_soft_halo() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.85, 0.48, 0.75),
		Color(0.95, 0.56, 0.22, 0.25),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 56
	tex.height = 56
	return tex
