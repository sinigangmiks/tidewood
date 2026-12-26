class_name SafeAreaContainer
extends MarginContainer

## Adaptive safe-area inset container for notched/punch-hole Android phones
## across 16:9, 19.5:9, and 20:9 landscape aspect ratios.

@export var extra_padding_left: float = 6.0
@export var extra_padding_top: float = 4.0
@export var extra_padding_right: float = 6.0
@export var extra_padding_bottom: float = 4.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_safe_area()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(apply_safe_area):
		vp.size_changed.connect(apply_safe_area)


func _exit_tree() -> void:
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(apply_safe_area):
		vp.size_changed.disconnect(apply_safe_area)


func apply_safe_area() -> void:
	var vp: Viewport = get_viewport()
	var vp_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(480.0, 270.0)
	var win_size: Vector2 = Vector2(DisplayServer.window_get_size())
	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	var insets: Dictionary = compute_insets(
		vp_size,
		win_size,
		safe_rect,
		extra_padding_left,
		extra_padding_top,
		extra_padding_right,
		extra_padding_bottom
	)
	add_theme_constant_override("margin_left", int(round(float(insets["left"]))))
	add_theme_constant_override("margin_top", int(round(float(insets["top"]))))
	add_theme_constant_override("margin_right", int(round(float(insets["right"]))))
	add_theme_constant_override("margin_bottom", int(round(float(insets["bottom"]))))


static func compute_insets(
	viewport_size: Vector2,
	screen_size: Vector2,
	safe_rect: Rect2i,
	pad_left: float = 6.0,
	pad_top: float = 4.0,
	pad_right: float = 6.0,
	pad_bottom: float = 4.0
) -> Dictionary:
	var left: float = pad_left
	var top: float = pad_top
	var right: float = pad_right
	var bottom: float = pad_bottom

	if screen_size.x > 1.0 and screen_size.y > 1.0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
		var sx: float = viewport_size.x / screen_size.x
		var sy: float = viewport_size.y / screen_size.y
		var raw_l: float = maxf(0.0, float(safe_rect.position.x)) * sx
		var raw_t: float = maxf(0.0, float(safe_rect.position.y)) * sy
		var raw_r: float = maxf(0.0, screen_size.x - float(safe_rect.end.x)) * sx
		var raw_b: float = maxf(0.0, screen_size.y - float(safe_rect.end.y)) * sy

		# Guard against extreme OS rects while honoring real camera cutouts / gesture bars.
		var max_x: float = viewport_size.x * 0.14
		var max_y: float = viewport_size.y * 0.14
		left = maxf(pad_left, minf(raw_l, max_x))
		top = maxf(pad_top, minf(raw_t, max_y))
		right = maxf(pad_right, minf(raw_r, max_x))
		bottom = maxf(pad_bottom, minf(raw_b, max_y))

	return {
		"left": left,
		"top": top,
		"right": right,
		"bottom": bottom,
	}
