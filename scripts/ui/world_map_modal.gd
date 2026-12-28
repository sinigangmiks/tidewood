extends Control

## Illustrated Parchment World Map using UI-15 tokens/stamps/pins + UI-17 hero brass pin.
## Renders smooth painted biome regions, antique compass rose, sea serpent doodle,
## redwood/marsh ink stamps, active cyan Waystones, and zero ugly '?' squares.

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


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_card.add_theme_stylebox_override("panel", TidewoodUITheme.make_parchment_style(4.0, 4.0))
	info_card.add_theme_stylebox_override("panel", TidewoodUITheme.make_parchment_style(12.0, 10.0, Color(0.95, 0.90, 0.80, 1.0)))
	TidewoodUITheme.style_label(header_label, 9, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_label(legend_lbl, 5, TidewoodUITheme.COL_CREAM, 1)
	TidewoodUITheme.style_parchment_label(stats_lbl, 6)
	TidewoodUITheme.style_brass_close_btn(close_btn)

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
	return Vector2(clampf(gx * float(CELL_PX), 8.0, float((GRID_MAX_X - GRID_MIN_X + 1) * CELL_PX - 8)), clampf(gy * float(CELL_PX), 8.0, float((GRID_MAX_Y - GRID_MIN_Y + 1) * CELL_PX - 8)))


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

	# 1. Soft illustrated ocean & biome parchment washes (zero harsh '?' grid!)
	for cy in range(GRID_MIN_Y, GRID_MAX_Y + 1):
		for cx in range(GRID_MIN_X, GRID_MAX_X + 1):
			var found: bool = SaveManager.is_chunk_discovered(cx, cy)
			var cell_rect := ColorRect.new()
			cell_rect.position = Vector2((cx - GRID_MIN_X) * CELL_PX, (cy - GRID_MIN_Y) * CELL_PX)
			cell_rect.size = Vector2(CELL_PX, CELL_PX)
			var sample_b: int = ChunkManager.get_biome(SaveManager.world_seed, cx * 16 + 8, cy * 16 + 8)
			var col: Color = BIOME_COLORS.get(sample_b, Color("#7FA860")) as Color
			cell_rect.color = Color(col.r, col.g, col.b, 0.78 if found else 0.16)
			map_canvas.add_child(cell_rect)

			if found and cy == -1 and cx >= 0 and cx <= 2:
				var riv := ColorRect.new()
				riv.position = cell_rect.position + Vector2(0, CELL_PX * 0.62)
				riv.size = Vector2(CELL_PX, 3)
				riv.color = Color("#3A82A3")
				map_canvas.add_child(riv)

	# 2. UI-15 Sepia Ink Cartography Stamps (Compass Rose, Sea Serpent, Twin Redwoods, Marsh Reeds)
	_add_stamp("res://assets/art_sliced/ui/ui_15/r1_c0.png", Vector2(total_w - 34, 4), Vector2(30, 30), 0.72)
	_add_stamp("res://assets/art_sliced/ui/ui_15/r1_c1.png", Vector2(18, total_h - 32), Vector2(32, 26), 0.68)
	_add_stamp("res://assets/art_sliced/ui/ui_15/r1_c2.png", Vector2(54, 16), Vector2(24, 24), 0.62)
	_add_stamp("res://assets/art_sliced/ui/ui_15/r1_c3.png", Vector2(total_w - 46, 56), Vector2(22, 22), 0.58)

	# 3. Campfire Hearth Pin (UI-15 r2_c3) & Boss Crossed-Swords Markers (UI-15 r2_c2)
	_add_stamp("res://assets/art_sliced/ui/ui_15/r2_c3.png", _world_tile_to_map_px(ChunkManager.CAMP_HEARTH_TILE) - Vector2(9, 12), Vector2(18, 18), 1.0)
	_add_stamp("res://assets/art_sliced/ui/ui_15/r2_c2.png", _world_tile_to_map_px(Vector2i(26, -14)) - Vector2(8, 8), Vector2(16, 16), 0.90)

	# 4. Waystone Pins + Fast-Travel Buttons (UI-15 r2_c0 dormant / r2_c1 active cyan)
	var ws_list: Array[Dictionary] = SaveManager.get_waystones_list()
	for ws in ws_list:
		var wt: Vector2i = ws["tile"] as Vector2i
		var wname: String = str(ws["name"])
		var lit: bool = bool(ws["lit"])
		var wbtn := TextureButton.new()
		wbtn.texture_normal = load("res://assets/art_sliced/ui/ui_15/r2_c1.png" if lit else "res://assets/art_sliced/ui/ui_15/r2_c0.png") as Texture2D
		wbtn.ignore_texture_size = true
		wbtn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		wbtn.size = Vector2(16, 16)
		wbtn.position = _world_tile_to_map_px(wt) - Vector2(8, 12)
		wbtn.tooltip_text = "Teleport: %s" % wname
		var cap_t: Vector2i = wt
		var cap_n: String = wname
		wbtn.pressed.connect(func() -> void:
			AudioManager.play_map_pin()
			visible = false
			waystone_travel_requested.emit(cap_t, cap_n)
		)
		map_canvas.add_child(wbtn)

		var row_btn := Button.new()
		row_btn.text = wname
		row_btn.custom_minimum_size = Vector2(86, 22)
		row_btn.add_theme_font_size_override("font_size", 5)
		TidewoodUITheme.style_small_button(row_btn, TidewoodUITheme.COL_GOLD if lit else TidewoodUITheme.COL_BRASS, lit, 10.0, 3.0)
		row_btn.pressed.connect(func() -> void:
			AudioManager.play_map_pin()
			visible = false
			waystone_travel_requested.emit(cap_t, cap_n)
		)
		waystone_vbox.add_child(row_btn)

	# 5. Live Companion brass tokens (UI-15 r0_c1..c3) & Active Hero brass pin (UI-17 row 1)
	var pet_tokens: Array[String] = [
		"res://assets/art_sliced/ui/ui_15/r0_c1.png",
		"res://assets/art_sliced/ui/ui_15/r0_c2.png",
		"res://assets/art_sliced/ui/ui_15/r0_c3.png",
	]
	for i in range(mini(3, _companion_positions.size())):
		var cpos: Vector2 = _companion_positions[i]
		var ct := Vector2i(int(floor(cpos.x / 16.0)), int(floor(cpos.y / 16.0)))
		var off := Vector2(-10 + i * 10, 6)
		_add_stamp(pet_tokens[i], _world_tile_to_map_px(ct) + off - Vector2(5, 5), Vector2(9, 9), 0.95)

	_add_stamp(GameConfig.get_hero_pin_path(), _world_tile_to_map_px(_player_tile) - Vector2(7, 13), Vector2(15, 15), 1.0)

	stats_lbl.text = "Explored: %d/%d\nWaystones: %d/%d\nBosses: %d/3" % [
		mini(SaveManager.get_discovered_chunk_count(), cols * rows),
		cols * rows,
		ws_list.size(),
		SaveManager.MAX_WAYSTONES,
		SaveManager.bosses_defeated.size(),
	]
	legend_lbl.text = "Tap any Cyan Waystone Pin to Fast-Travel"
