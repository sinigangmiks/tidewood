extends Control

## Illustrated Parchment World Map (v1.1.0) using UI-15 tokens/stamps/pins + UI-17 hero pin.
## Features soft feathered fog-of-war borders (no harsh rectangular chunk boxes!),
## non-overlapping fanned pin offsets, compact right-side Pin Legend, and reliable X close.

signal closed
signal waystone_travel_requested(tile: Vector2i, label: String)

const GRID_MIN_X: int = -2
const GRID_MAX_X: int = 4
const GRID_MIN_Y: int = -3
const GRID_MAX_Y: int = 1
const CELL_PX: int = 24

const BIOME_COLORS: Dictionary = {
	ChunkManager.Biome.OCEAN_DEEP: Color("#3A6B8C"),
	ChunkManager.Biome.OCEAN_SHALLOW: Color("#5A9BB0"),
	ChunkManager.Biome.BEACH: Color("#E2C692"),
	ChunkManager.Biome.COASTAL_MEADOW: Color("#7FA860"),
	ChunkManager.Biome.WILDFLOWER_HIGHLAND: Color("#9AC26C"),
	ChunkManager.Biome.DEEP_REDWOOD: Color("#3E694C"),
	ChunkManager.Biome.MISTY_MARSH: Color("#667C5F"),
	ChunkManager.Biome.SLATE_HIGHLAND: Color("#838D96"),
	ChunkManager.Biome.RUIN_GROVE: Color("#748070"),
}

@onready var header_label: Label = $CenterContainer/Panel/HeaderLabel
@onready var close_btn: TextureButton = $CenterContainer/Panel/CloseBtn
@onready var map_card: PanelContainer = $CenterContainer/Panel/Pad/VBox/Body/MapCard
@onready var map_canvas: Control = $CenterContainer/Panel/Pad/VBox/Body/MapCard/MapCanvas
@onready var info_card: PanelContainer = $CenterContainer/Panel/Pad/VBox/Body/InfoCard
@onready var stats_lbl: Label = $CenterContainer/Panel/Pad/VBox/Body/InfoCard/VBox/StatsLbl
@onready var waystone_vbox: VBoxContainer = $CenterContainer/Panel/Pad/VBox/Body/InfoCard/VBox/WaystonesVBox
@onready var legend_lbl: Label = $CenterContainer/Panel/Pad/VBox/LegendLbl

var _player_tile: Vector2i = ChunkManager.CAMP_HEARTH_TILE
var _companion_positions: Array[Vector2] = []
var _soft_blob_tex: GradientTexture2D = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_card.add_theme_stylebox_override("panel", TidewoodUITheme.make_parchment_style(4.0, 4.0))
	info_card.add_theme_stylebox_override("panel", TidewoodUITheme.make_parchment_style(10.0, 14.0, Color(0.95, 0.90, 0.80, 1.0)))
	TidewoodUITheme.style_label(header_label, 9, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_label(legend_lbl, 5, TidewoodUITheme.COL_CREAM, 1)
	TidewoodUITheme.style_parchment_label(stats_lbl, 5)
	TidewoodUITheme.style_brass_close_btn(close_btn)

	# Prebuild soft radial feathered parchment wash so fog edges blend smoothly without boxes
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.82), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.0)])
	_soft_blob_tex = GradientTexture2D.new()
	_soft_blob_tex.gradient = g
	_soft_blob_tex.fill = GradientTexture2D.FILL_RADIAL
	_soft_blob_tex.fill_from = Vector2(0.5, 0.5)
	_soft_blob_tex.fill_to = Vector2(0.5, 0.0)
	_soft_blob_tex.width = 48
	_soft_blob_tex.height = 48

	close_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_back()
		visible = false
		closed.emit()
	)


func open_map(player_tile: Vector2i, comp_positions: Array[Vector2] = []) -> void:
	_player_tile = player_tile
	_companion_positions = comp_positions
	_rebuild_map()
	visible = true
	AudioManager.play_sfx("ui_parchment", -9.0, false)


func _world_tile_to_map_px(tile: Vector2i) -> Vector2:
	var gx: float = (float(tile.x) / float(ChunkManager.CHUNK_TILES)) - float(GRID_MIN_X)
	var gy: float = (float(tile.y) / float(ChunkManager.CHUNK_TILES)) - float(GRID_MIN_Y)
	return Vector2(
		clampf(gx * float(CELL_PX), 10.0, float((GRID_MAX_X - GRID_MIN_X + 1) * CELL_PX - 10)),
		clampf(gy * float(CELL_PX), 10.0, float((GRID_MAX_Y - GRID_MIN_Y + 1) * CELL_PX - 10))
	)


func _add_stamp(tex_path: String, pos: Vector2, sz: Vector2, alpha: float = 0.88) -> void:
	var tr := TextureRect.new()
	tr.texture = load(tex_path) as Texture2D
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = sz
	tr.modulate = Color(1, 1, 1, alpha)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_canvas.add_child(tr)
	tr.set_position(pos)
	tr.set_size(sz)


func _add_legend_row(icon_path: String, label_text: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 3)
	var ic := TextureRect.new()
	ic.custom_minimum_size = Vector2(9, 9)
	ic.texture = load(icon_path) as Texture2D
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hb.add_child(ic)
	var lb := Label.new()
	lb.text = label_text
	TidewoodUITheme.style_parchment_label(lb, 5)
	hb.add_child(lb)
	waystone_vbox.add_child(hb)


func _rebuild_map() -> void:
	for ch in map_canvas.get_children():
		ch.queue_free()
	for ch in waystone_vbox.get_children():
		ch.queue_free()

	var cols: int = GRID_MAX_X - GRID_MIN_X + 1
	var rows: int = GRID_MAX_Y - GRID_MIN_Y + 1
	var total_w: float = float(cols * CELL_PX)
	var total_h: float = float(rows * CELL_PX)
	map_canvas.custom_minimum_size = Vector2(total_w, total_h)

	# 1. Soft feathered watercolor washes (zero sharp rectangular chunk fog edges!)
	for cy in range(GRID_MIN_Y, GRID_MAX_Y + 1):
		for cx in range(GRID_MIN_X, GRID_MAX_X + 1):
			var found: bool = SaveManager.is_chunk_discovered(cx, cy)
			if not found:
				continue
			var sample_b: int = ChunkManager.get_biome(SaveManager.world_seed, cx * 16 + 8, cy * 16 + 8)
			var col: Color = BIOME_COLORS.get(sample_b, Color("#7FA860")) as Color
			var wash := TextureRect.new()
			wash.texture = _soft_blob_tex
			wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			wash.modulate = Color(col.r, col.g, col.b, 0.90)
			wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
			map_canvas.add_child(wash)
			wash.set_position(Vector2((cx - GRID_MIN_X) * CELL_PX - 10, (cy - GRID_MIN_Y) * CELL_PX - 10))
			wash.set_size(Vector2(CELL_PX + 20, CELL_PX + 20))

			if cy == -1 and cx >= 0 and cx <= 2:
				var riv := ColorRect.new()
				riv.mouse_filter = Control.MOUSE_FILTER_IGNORE
				riv.color = Color(0.23, 0.51, 0.64, 0.72)
				map_canvas.add_child(riv)
				riv.set_position(Vector2((cx - GRID_MIN_X) * CELL_PX, (cy - GRID_MIN_Y) * CELL_PX + CELL_PX * 0.62))
				riv.set_size(Vector2(CELL_PX, 2.5))

	# 2. UI-15 Sepia Ink Cartography Stamps
	_add_stamp("res://assets/art_sliced/ui/ui_15/r1_c0.png", Vector2(total_w - 32, 4), Vector2(28, 28), 0.70)
	_add_stamp("res://assets/art_sliced/ui/ui_15/r1_c1.png", Vector2(14, total_h - 30), Vector2(30, 24), 0.66)
	_add_stamp("res://assets/art_sliced/ui/ui_15/r1_c2.png", Vector2(46, 12), Vector2(22, 22), 0.60)
	_add_stamp("res://assets/art_sliced/ui/ui_15/r1_c3.png", Vector2(total_w - 42, 54), Vector2(20, 20), 0.56)

	# 3. Spaced Non-Overlapping Pins (Hearth, Bosses, Waystones, Hero, Pets)
	var hearth_px: Vector2 = _world_tile_to_map_px(ChunkManager.CAMP_HEARTH_TILE)
	_add_stamp("res://assets/art_sliced/ui/ui_15/r2_c3.png", hearth_px + Vector2(-18, -14), Vector2(14, 14), 1.0)
	# Boss arena markers spread strictly to their true outer regions
	_add_stamp("res://assets/art_sliced/ui/ui_15/r2_c2.png", _world_tile_to_map_px(Vector2i(19, -13)) + Vector2(6, -10), Vector2(13, 13), 0.92)
	_add_stamp("res://assets/art_sliced/ui/ui_15/r2_c2.png", _world_tile_to_map_px(Vector2i(26, -23)) + Vector2(-6, -8), Vector2(13, 13), 0.92)

	var ws_list: Array[Dictionary] = SaveManager.get_waystones_list()
	for i in range(ws_list.size()):
		var ws: Dictionary = ws_list[i]
		var wt: Vector2i = ws["tile"] as Vector2i
		var wname: String = str(ws["name"])
		var lit: bool = bool(ws["lit"])
		var base_pt: Vector2 = _world_tile_to_map_px(wt)
		# Offset Camp Waystone slightly west so it never collides with Hero or Hearth
		if wt.y >= 8:
			base_pt += Vector2(-22, 0)
		var wbtn := TextureButton.new()
		wbtn.texture_normal = load("res://assets/art_sliced/ui/ui_15/r2_c1.png" if lit else "res://assets/art_sliced/ui/ui_15/r2_c0.png") as Texture2D
		wbtn.ignore_texture_size = true
		wbtn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		wbtn.tooltip_text = "Teleport: %s" % wname
		var cap_t: Vector2i = wt
		var cap_n: String = wname
		wbtn.pressed.connect(func() -> void:
			AudioManager.play_map_pin()
			visible = false
			waystone_travel_requested.emit(cap_t, cap_n)
		)
		map_canvas.add_child(wbtn)
		wbtn.set_position(base_pt - Vector2(6, 10))
		wbtn.set_size(Vector2(13, 13))

		var row_btn := Button.new()
		row_btn.text = wname
		row_btn.custom_minimum_size = Vector2(82, 18)
		row_btn.add_theme_font_size_override("font_size", 5)
		TidewoodUITheme.style_small_button(row_btn, TidewoodUITheme.COL_GOLD if lit else TidewoodUITheme.COL_BRASS, lit, 8.0, 2.0)
		row_btn.pressed.connect(func() -> void:
			AudioManager.play_map_pin()
			visible = false
			waystone_travel_requested.emit(cap_t, cap_n)
		)
		waystone_vbox.add_child(row_btn)

	# 4. Compact Pin Legend in right parchment panel
	var sep := HSeparator.new()
	waystone_vbox.add_child(sep)
	_add_legend_row(GameConfig.get_hero_pin_path(), "Hero")
	_add_legend_row("res://assets/art_sliced/ui/ui_15/r0_c1.png", "Pets")
	_add_legend_row("res://assets/art_sliced/ui/ui_15/r2_c1.png", "Waystone")
	_add_legend_row("res://assets/art_sliced/ui/ui_15/r2_c3.png", "Hearth")
	_add_legend_row("res://assets/art_sliced/ui/ui_15/r2_c2.png", "Boss")

	# 5. Live Companion tokens fanned cleanly below hero + Active Hero pin cleanly offset above right
	var pet_tokens: Array[String] = [
		"res://assets/art_sliced/ui/ui_15/r0_c1.png",
		"res://assets/art_sliced/ui/ui_15/r0_c2.png",
		"res://assets/art_sliced/ui/ui_15/r0_c3.png",
	]
	var hero_px: Vector2 = _world_tile_to_map_px(_player_tile) + Vector2(8, -6)
	for i in range(mini(3, _companion_positions.size())):
		var off := Vector2(-12 + i * 11, 13)
		_add_stamp(pet_tokens[i], hero_px + off - Vector2(4, 4), Vector2(8, 8), 0.95)
	_add_stamp(GameConfig.get_hero_pin_path(), hero_px - Vector2(7, 12), Vector2(14, 14), 1.0)

	stats_lbl.text = "Explored: %d/%d · Bosses: %d/3" % [
		mini(SaveManager.get_discovered_chunk_count(), cols * rows),
		cols * rows,
		SaveManager.bosses_defeated.size(),
	]
	legend_lbl.text = "Tap any Cyan Waystone Pin to Fast-Travel"
