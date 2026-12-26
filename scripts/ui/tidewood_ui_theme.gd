class_name TidewoodUITheme
extends RefCounted

## Shared palette and carved wood/brass StyleBox helpers for Tidewood UI.

const COL_INK: Color = Color("#131824")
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
const COL_MUTED: Color = Color("#A9B3BF")
const COL_SLATE_DARK: Color = Color("#242A36")


static func make_panel_style(bg: Color = Color(0.14, 0.09, 0.07, 0.94), border: Color = COL_BRASS, border_width: int = 2, radius: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	sb.shadow_color = Color(0.05, 0.04, 0.07, 0.55)
	sb.shadow_size = 3
	return sb


static func make_button_style(bg: Color = COL_WOOD_MID, border: Color = COL_BRASS, pad_x: float = 8.0, pad_y: float = 4.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func style_small_button(btn: Button, accent: Color = COL_BRASS, active: bool = false) -> void:
	var normal_bg: Color = Color("#6B3E2B") if active else Color("#3E241C")
	var hover_bg: Color = Color("#874E37")
	var pressed_bg: Color = Color("#2E1B16")
	var disabled_bg: Color = Color("#2A2220")
	btn.add_theme_stylebox_override("normal", make_button_style(normal_bg, accent))
	btn.add_theme_stylebox_override("hover", make_button_style(hover_bg, COL_GOLD))
	btn.add_theme_stylebox_override("pressed", make_button_style(pressed_bg, COL_EMBER))
	btn.add_theme_stylebox_override("focus", make_button_style(hover_bg, COL_GOLD))
	btn.add_theme_stylebox_override("disabled", make_button_style(disabled_bg, Color("#5A504B")))
	btn.add_theme_color_override("font_color", COL_CREAM)
	btn.add_theme_color_override("font_hover_color", COL_GOLD)
	btn.add_theme_color_override("font_pressed_color", COL_EMBER)
	btn.add_theme_color_override("font_disabled_color", Color("#7F7670"))
	btn.add_theme_color_override("font_outline_color", COL_INK)
	btn.add_theme_constant_override("outline_size", 2)


static func style_label(lbl: Label, size: int = 8, color: Color = COL_CREAM, outline: int = 2) -> void:
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", COL_INK)
	lbl.add_theme_constant_override("outline_size", outline)


static func make_swatch_style(swatch_color: Color, selected: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = swatch_color
	sb.border_color = COL_GOLD if selected else COL_WOOD_LIGHT
	sb.set_border_width_all(2 if selected else 1)
	sb.set_corner_radius_all(2)
	return sb
