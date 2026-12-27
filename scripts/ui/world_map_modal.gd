extends Control

## Textured UI-00 Parchment World Map modal with 2D biome fog-of-war discovery,
## UI-07 landmark pins, live player & companion markers, and clickable Waystone fast-travel.

signal closed
signal waystone_travel_requested(tile: Vector2i, label: String)

const GRID_MIN_X: int = -2
const GRID_MAX_X: int = 4
const GRID_MIN_Y: int = -3
const GRID_MAX_Y: int = 1
const CELL_PX: int = 24

const BIOME_COLORS: Dictionary = {
	ChunkManager.Biome.OCEAN_DEEP: Color("#1A436B"),
	ChunkManager.Biome.OCEAN_SHALLOW: Color("#2B7A9E"),
	ChunkManager.Biome.BEACH: Color("#D9B685"),
	ChunkManager.Biome.COASTAL_MEADOW: Color("#69A355"),
	ChunkManager.Biome.WILDFLOWER_HIGHLAND: Color("#88BA5C"),
	ChunkManager.Biome.DEEP_REDWOOD: Color("#28533D"),
	ChunkManager.Biome.MISTY_MARSH: Color("#4E6650"),
	ChunkManager.Biome.SLATE_HIGHLAND: Color("#6E7B8B"),
	ChunkManager.Biome.RUIN_GROVE: Color("#5A685B"),
}

const PIN_TEXTURES: Dictionary = {
	"shipwreck": "res://assets/art_sliced/ui/ui_07/r3_c0.png",
	"shrine": "res://assets/art_sliced/ui/ui_07/r3_c1.png",
	"watchtower": "res://assets/art_sliced/ui/ui_07/r3_c2.png",
	"cave": "res://assets/art_sliced/ui/ui_07/r3_c3.png",
}

@onready var header_label: Label = $CenterContainer/Panel/HeaderLabel
@onready var close_btn: Button = $CenterContainer/Panel/CloseBtn
@onready var map_card: PanelContainer = $CenterContainer/Panel/Pad/VBox/Body/MapCard
@onready var map_canvas: Control = $CenterContainer/Panel/Pad/VBox/Body/MapCard/MapCanvas
@onready var info_card: PanelContainer = $CenterContainer/Panel/Pad/VBox/Body/InfoCard
@onready var stats_lbl: Label = $CenterContainer/Panel/Pad/VBox/Body/InfoCard/VBox/StatsLbl
@onready var waystone_vbox: VBoxContainer = $CenterContainer/Panel/Pad/VBox/Body/InfoCard/VBox/WaystonesVBox
@onready var legend_lbl: Label = $CenterContainer/Panel/Pad/VBox/LegendLbl

var _player_tile: Vector2i = ChunkManager.CAMP_HEARTH_TILE
var _companion_positions: Array[Vector2] = []


func _ready() -> void:
	map_card.add_theme_stylebox_override("panel", TidewoodUITheme.make_parchment_style(4.0, 4.0))
	info_card.add_theme_stylebox_override("panel", TidewoodUITheme.make_parchment_style(5.0, 4.0, Color(0.95, 0.90, 0.80, 1.0)))
	TidewoodUITheme.style_label(header_label, 9, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_label(legend_lbl, 5, TidewoodUITheme.COL_CREAM, 1)
	TidewoodUITheme.style_parchment_label(stats_lbl, 6)
	TidewoodUITheme.style_mini_tab(close_btn, false, true)
	close_btn.add_theme_font_size_override("font_size", 6)

	close_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		visible = false
		closed.emit()
	)


func open_map(player_tile: Vector2i, comp_positions: Array[Vector2] = []) -> void:
	_player_tile = player_tile
	_companion_positions = comp_positions
	_rebuild_map()
	visible = true


func _world_tile_to_map_px(tile: Vector2i) -> Vector2:
	var gx: float = (float(tile.x) / float(ChunkManager.CHUNK_TILES)) - float(GRID_MIN_X)
	var gy: float = (float(tile.y) / float(ChunkManager.CHUNK_TILES)) - float(GRID_MIN_Y)
	return Vector2(clampf(gx * float(CELL_PX), 4.0, float((GRID_MAX_X - GRID_MIN_X + 1) * CELL_PX - 4)), clampf(gy * float(CELL_PX), 4.0, float((GRID_MAX_Y - GRID_MIN_Y + 1) * CELL_PX - 4)))


func _rebuild_map() -> void:
	for ch in map_canvas.get_children():
		ch.queue_free()
	for ch in waystone_vbox.get_children():
		ch.queue_free()

	var cols: int = GRID_MAX_X - GRID_MIN_X + 1
	var rows: int = GRID_MAX_Y - GRID_MIN_Y + 1
	map_canvas.custom_minimum_size = Vector2(cols * CELL_PX, rows * CELL_PX)

	# 1. Draw 2D biome grid with warm fog-of-war shroud on undiscovered chunks
	for cy in range(GRID_MIN_Y, GRID_MAX_Y + 1):
		for cx in range(GRID_MIN_X, GRID_MAX_X + 1):
			var found: bool = SaveManager.is_chunk_discovered(cx, cy)
			var cell_rect := ColorRect.new()
			cell_rect.position = Vector2((cx - GRID_MIN_X) * CELL_PX, (cy - GRID_MIN_Y) * CELL_PX)
			cell_rect.size = Vector2(CELL_PX - 1, CELL_PX - 1)
			if found:
				var sample_b: int = ChunkManager.get_biome(SaveManager.world_seed, cx * 16 + 8, cy * 16 + 8)
				cell_rect.color = BIOME_COLORS.get(sample_b, Color("#69A355")) as Color
			else:
				cell_rect.color = Color(0.56, 0.47, 0.35, 0.42) # Parchment fog-of-war
			map_canvas.add_child(cell_rect)

			# Subtle compass label for unexplored chunks
			if not found:
				var q_lbl := Label.new()
				q_lbl.text = "?"
				q_lbl.position = cell_rect.position + Vector2(8, 5)
				TidewoodUITheme.style_parchment_label(q_lbl, 6, Color(0.32, 0.24, 0.16, 0.55))
				map_canvas.add_child(q_lbl)
			elif cy == -1 and cx >= 0 and cx <= 2:
				# River stroke indicator across northern discovered chunks
				var riv := ColorRect.new()
				riv.position = cell_rect.position + Vector2(0, CELL_PX * 0.65)
				riv.size = Vector2(CELL_PX - 1, 3)
				riv.color = Color("#2B7A9E")
				map_canvas.add_child(riv)

	# 2. Hearth Home Pin (UI-05)
	var home_pin := TextureRect.new()
	home_pin.texture = load("res://assets/art_sliced/ui/ui_05/pin_home.png") as Texture2D
	home_pin.size = Vector2(14, 14)
	home_pin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	home_pin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	home_pin.position = _world_tile_to_map_px(ChunkManager.CAMP_HEARTH_TILE) - Vector2(7, 10)
	map_canvas.add_child(home_pin)

	# 3. Landmarks (UI-07 pins — always show silhouette hints if discovered!)
	for lm in ChunkManager.LANDMARK_PLACEMENTS:
		var lid: String = str(lm["id"])
		var lt := Vector2i(int(lm["cx"]) * 16 + (lm["local"] as Vector2i).x, int(lm["cy"]) * 16 + (lm["local"] as Vector2i).y)
		var is_found: bool = SaveManager.landmarks_found.has(lid) or SaveManager.is_chunk_discovered(int(lm["cx"]), int(lm["cy"]))
		var pin := TextureRect.new()
		pin.texture = load(str(PIN_TEXTURES.get(str(lm["type"]), PIN_TEXTURES["shrine"]))) as Texture2D
		pin.size = Vector2(14, 14)
		pin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pin.position = _world_tile_to_map_px(lt) - Vector2(7, 10)
		pin.modulate = Color.WHITE if is_found else Color(0.28, 0.22, 0.16, 0.45)
		pin.tooltip_text = str(lm["name"])
		map_canvas.add_child(pin)

	# 4. Waystone Pins + Fast-Travel Buttons (capped at 5)
	var ws_list: Array[Dictionary] = SaveManager.get_waystones_list()
	for ws in ws_list:
		var wt: Vector2i = ws["tile"] as Vector2i
		var wname: String = str(ws["name"])
		var lit: bool = bool(ws["lit"])
		var wbtn := TextureButton.new()
		wbtn.texture_normal = load("res://assets/art_sliced/vfx/m4_09/r0_c3.png" if lit else "res://assets/art_sliced/vfx/m4_09/r0_c0.png") as Texture2D
		wbtn.ignore_texture_size = true
		wbtn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		wbtn.size = Vector2(14, 16)
		wbtn.position = _world_tile_to_map_px(wt) - Vector2(7, 12)
		wbtn.tooltip_text = "Teleport: %s" % wname
		var cap_t: Vector2i = wt
		var cap_n: String = wname
		wbtn.pressed.connect(func() -> void:
			AudioManager.play_ui_tap()
			visible = false
			waystone_travel_requested.emit(cap_t, cap_n)
		)
		map_canvas.add_child(wbtn)

		var row_btn := Button.new()
		row_btn.text = wname
		row_btn.custom_minimum_size = Vector2(92, 18)
		row_btn.add_theme_font_size_override("font_size", 5)
		TidewoodUITheme.style_small_button(row_btn, TidewoodUITheme.COL_GOLD if lit else TidewoodUITheme.COL_BRASS, lit, 4.0, 1.0)
		row_btn.pressed.connect(func() -> void:
			AudioManager.play_ui_tap()
			visible = false
			waystone_travel_requested.emit(cap_t, cap_n)
		)
		waystone_vbox.add_child(row_btn)

	# 5. Live Companion dots + Survivor marker
	for cpos in _companion_positions:
		var ct := Vector2i(int(floor(cpos.x / 16.0)), int(floor(cpos.y / 16.0)))
		var dot := ColorRect.new()
		dot.size = Vector2(4, 4)
		dot.color = Color("#BCE2DE")
		dot.position = _world_tile_to_map_px(ct) - Vector2(2, 2)
		map_canvas.add_child(dot)

	var p_dot := ColorRect.new()
	p_dot.size = Vector2(6, 6)
	p_dot.color = Color("#FFE394")
	p_dot.position = _world_tile_to_map_px(_player_tile) - Vector2(3, 3)
	map_canvas.add_child(p_dot)

	stats_lbl.text = "Chunks: %d/%d\nWaystones: %d/%d\nLandmarks: %d/4" % [
		mini(SaveManager.get_discovered_chunk_count(), cols * rows),
		cols * rows,
		ws_list.size(),
		SaveManager.MAX_WAYSTONES,
		SaveManager.landmarks_found.size(),
	]
	legend_lbl.text = "Gold Dot: You   Cyan Dots: Pets   Tap a Waystone to Fast-Travel"
