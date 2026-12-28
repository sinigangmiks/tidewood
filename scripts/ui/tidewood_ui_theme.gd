class_name TidewoodUITheme
extends RefCounted

## Crafted textured UI Theme & 9-slice StyleBoxTexture factories (v0.4.0).
## Zero generic flat brown StyleBoxFlat panels or buttons: all panels, slots,
## plaques, parchment cards, and buttons pull from extracted UI-00/UI-02/UI-08/M0-11 textures.

const COL_INK: Color = Color("#131824")
const COL_PARCHMENT_INK: Color = Color("#342014")
const COL_WOOD_DARK: Color = Color("#2E1B16")
const COL_WOOD_MID: Color = Color("#593326")
const COL_WOOD_LIGHT: Color = Color("#874E37")
const COL_BRASS: Color = Color("#B5744F")
const COL_CREAM: Color = Color("#F5EFE0")
const COL_GOLD: Color = Color("#FFE394")
const COL_EMBER: Color = Color("#F29F3D")
const COL_CRIMSON: Color = Color("#C94A2A")
const COL_SURF: Color = Color("#89C9CC")
const COL_SEA: Color = Color("#2B7A9E")
const COL_MUTED: Color = Color("#C2B3A1")
const COL_SLATE_DARK: Color = Color("#242A36")

const TEX_BTN_NORMAL: Texture2D = preload("res://assets/art_sliced/ui/kit/btn_wood_normal.png")
const TEX_BTN_HOVER: Texture2D = preload("res://assets/art_sliced/ui/kit/btn_wood_hover.png")
const TEX_BTN_PRESSED: Texture2D = preload("res://assets/art_sliced/ui/kit/btn_wood_pressed.png")
const TEX_BTN_DISABLED: Texture2D = preload("res://assets/art_sliced/ui/kit/btn_wood_disabled.png")
const TEX_STRIP_WOOD: Texture2D = preload("res://assets/art_sliced/ui/kit/strip_wood_brass.png")
const TEX_PANEL_MODAL: Texture2D = preload("res://assets/art_sliced/ui/kit/panel_modal_wood.png")
const TEX_PARCHMENT: Texture2D = preload("res://assets/art_sliced/ui/kit/parchment_card.png")
const TEX_SLOT_NORMAL: Texture2D = preload("res://assets/art_sliced/ui/kit/slot_normal.png")
const TEX_SLOT_SELECTED: Texture2D = preload("res://assets/art_sliced/ui/kit/slot_selected.png")
const TEX_SWATCH_FRAME: Texture2D = preload("res://assets/art_sliced/ui/kit/swatch_frame_wood.png")
const TEX_BTN_X_BRASS: Texture2D = preload("res://assets/art_sliced/ui/ui_13/btn_x_brass.png")
const TEX_BTN_CHECK_BRASS: Texture2D = preload("res://assets/art_sliced/ui/ui_13/btn_check_brass.png")
const TEX_TOAST_BANNER: Texture2D = preload("res://assets/art_sliced/ui/ui_13/toast_banner.png")
const TEX_TOGGLE_OFF: Texture2D = preload("res://assets/art_sliced/ui/ui_13/toggle_off.png")
const TEX_TOGGLE_ON: Texture2D = preload("res://assets/art_sliced/ui/ui_13/toggle_on.png")
const TEX_SLIDER_FRAME: Texture2D = preload("res://assets/art_sliced/ui/ui_13/slider_frame.png")
const TEX_ARROW_LEFT: Texture2D = preload("res://assets/art_sliced/ui/ui_13/arrow_left.png")
const TEX_ARROW_RIGHT: Texture2D = preload("res://assets/art_sliced/ui/ui_13/arrow_right.png")


static func make_toast_style(pad_x: float = 28.0, pad_y: float = 4.0) -> StyleBoxTexture:
	return _make_tex_box(TEX_TOAST_BANNER, 44.0, 8.0, 14.0, 8.0, pad_x, pad_y, Color.WHITE)


static func style_brass_close_btn(btn: TextureButton) -> void:
	# Preserve full >=36x36 invisible touch hitbox while rendering a crisp dainty 20x20 brass X centered inside!
	btn.texture_normal = null
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.custom_minimum_size = Vector2(36, 36)
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	var existing: TextureRect = btn.get_node_or_null("VisualX") as TextureRect
	if existing == null:
		existing = TextureRect.new()
		existing.name = "VisualX"
		existing.texture = TEX_BTN_X_BRASS
		existing.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		existing.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		existing.mouse_filter = Control.MOUSE_FILTER_IGNORE
		existing.set_anchors_preset(Control.PRESET_CENTER)
		existing.offset_left = -10.0
		existing.offset_top = -10.0
		existing.offset_right = 10.0
		existing.offset_bottom = 10.0
		btn.add_child(existing)


static func style_brass_toggle(btn: CheckButton) -> void:
	btn.add_theme_icon_override("checked", TEX_TOGGLE_ON)
	btn.add_theme_icon_override("unchecked", TEX_TOGGLE_OFF)
	btn.add_theme_icon_override("checked_disabled", TEX_TOGGLE_ON)
	btn.add_theme_icon_override("unchecked_disabled", TEX_TOGGLE_OFF)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


static func _make_tex_box(tex: Texture2D, tex_l: float, tex_t: float, tex_r: float, tex_b: float, pad_x: float = 6.0, pad_y: float = 3.0, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = tex_l
	sb.texture_margin_top = tex_t
	sb.texture_margin_right = tex_r
	sb.texture_margin_bottom = tex_b
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.modulate_color = tint
	return sb


static func make_panel_style(pad_x: float = 8.0, pad_y: float = 6.0, tint: Color = Color.WHITE) -> StyleBoxTexture:
	return _make_tex_box(TEX_PANEL_MODAL, 24.0, 32.0, 24.0, 20.0, pad_x, pad_y, tint)


static func make_strip_style(pad_x: float = 6.0, pad_y: float = 2.0, tint: Color = Color.WHITE) -> StyleBoxTexture:
	return _make_tex_box(TEX_STRIP_WOOD, 14.0, 6.0, 14.0, 6.0, pad_x, pad_y, tint)


static func make_parchment_style(pad_x: float = 8.0, pad_y: float = 6.0, tint: Color = Color.WHITE) -> StyleBoxTexture:
	return _make_tex_box(TEX_PARCHMENT, 16.0, 16.0, 16.0, 16.0, pad_x, pad_y, tint)


static func make_slot_style(selected: bool = false, pad: float = 2.0, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var tex: Texture2D = TEX_SLOT_SELECTED if selected else TEX_SLOT_NORMAL
	return _make_tex_box(tex, 7.0, 7.0, 7.0, 7.0, pad, pad, tint)


static func make_button_style(state: String = "normal", pad_x: float = 12.0, pad_y: float = 4.0, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var tex: Texture2D = TEX_BTN_NORMAL
	match state:
		"hover":
			tex = TEX_BTN_HOVER
		"pressed":
			tex = TEX_BTN_PRESSED
		"disabled":
			tex = TEX_BTN_DISABLED
	return _make_tex_box(tex, 18.0, 9.0, 18.0, 9.0, pad_x, pad_y, tint)


static func style_small_button(btn: Button, accent: Color = COL_BRASS, active: bool = false, pad_x: float = 10.0, pad_y: float = 3.0) -> void:
	var norm_tex: Texture2D = TEX_BTN_HOVER if active else TEX_BTN_NORMAL
	var norm_tint: Color = Color(1.06, 1.0, 0.90, 1.0) if active else Color.WHITE
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_stylebox_override("normal", _make_tex_box(norm_tex, 18.0, 7.0, 18.0, 7.0, pad_x, pad_y, norm_tint))
	btn.add_theme_stylebox_override("hover", _make_tex_box(TEX_BTN_HOVER, 18.0, 7.0, 18.0, 7.0, pad_x, pad_y))
	btn.add_theme_stylebox_override("pressed", _make_tex_box(TEX_BTN_PRESSED, 18.0, 7.0, 18.0, 7.0, pad_x, pad_y))
	btn.add_theme_stylebox_override("focus", _make_tex_box(TEX_BTN_HOVER, 18.0, 7.0, 18.0, 7.0, pad_x, pad_y))
	btn.add_theme_stylebox_override("disabled", _make_tex_box(TEX_BTN_DISABLED, 18.0, 7.0, 18.0, 7.0, pad_x, pad_y))
	btn.add_theme_color_override("font_color", COL_GOLD if active else COL_CREAM)
	btn.add_theme_color_override("font_hover_color", COL_GOLD)
	btn.add_theme_color_override("font_pressed_color", COL_EMBER)
	btn.add_theme_color_override("font_disabled_color", Color("#9E948C"))
	btn.add_theme_color_override("font_outline_color", COL_INK)
	btn.add_theme_constant_override("outline_size", 3 if active else 2)
	btn.add_theme_color_override("icon_normal_color", Color.WHITE)
	if accent == COL_CRIMSON or accent == Color("#F58A7E"):
		btn.add_theme_stylebox_override("normal", _make_tex_box(norm_tex, 18.0, 7.0, 18.0, 7.0, pad_x, pad_y, Color(1.12, 0.72, 0.68, 1.0)))


static func style_mini_tab(btn: Button, active: bool = false, danger: bool = false) -> void:
	var tint_n: Color = Color(1.15, 0.68, 0.64, 1.0) if danger else Color.WHITE
	btn.add_theme_stylebox_override("normal", make_slot_style(active, 2.0, tint_n))
	btn.add_theme_stylebox_override("hover", make_slot_style(true, 2.0, tint_n))
	btn.add_theme_stylebox_override("pressed", make_slot_style(true, 2.0, Color(0.9, 0.82, 0.72, 1.0)))
	btn.add_theme_stylebox_override("focus", make_slot_style(true, 2.0, tint_n))
	btn.add_theme_color_override("font_color", COL_GOLD if active else (Color("#FFB2A8") if danger else COL_CREAM))
	btn.add_theme_color_override("font_hover_color", COL_GOLD)
	btn.add_theme_color_override("font_pressed_color", COL_EMBER)
	btn.add_theme_color_override("font_outline_color", COL_INK)
	btn.add_theme_constant_override("outline_size", 2)


static func style_slot_button(btn: Button, selected: bool = false, dimmed: bool = false) -> void:
	var tint_norm: Color = Color(0.75, 0.72, 0.70, 0.85) if (dimmed and not selected) else Color.WHITE
	btn.add_theme_stylebox_override("normal", make_slot_style(selected, 2.0, tint_norm))
	btn.add_theme_stylebox_override("hover", make_slot_style(true, 2.0))
	btn.add_theme_stylebox_override("pressed", make_slot_style(true, 2.0, Color(0.9, 0.85, 0.78, 1.0)))
	btn.add_theme_stylebox_override("focus", make_slot_style(true, 2.0))


static func style_label(lbl: Label, size: int = 8, color: Color = COL_CREAM, outline: int = 2) -> void:
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", COL_INK)
	lbl.add_theme_constant_override("outline_size", outline)


static func style_parchment_label(lbl: Label, size: int = 7, color: Color = COL_PARCHMENT_INK) -> void:
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("outline_size", 0)


static func make_swatch_style(swatch_color: Color, selected: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = swatch_color
	sb.border_color = COL_GOLD if selected else Color(0, 0, 0, 0)
	sb.set_border_width_all(2 if selected else 0)
	sb.set_corner_radius_all(2)
	return sb
