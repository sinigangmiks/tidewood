extends Control

## Carved UI-00 Inventory Modal showing M2-03 raw materials & M2-04 crafted items,
## live bag + Storage Chest counts, food/tonic consumption, and Deposit-to-Chest.

signal closed
signal open_crafting_requested
signal action_feedback(msg: String)

@onready var title_label: Label = $CenterContainer/Frame/Pad/VBox/Header/TitleLabel
@onready var tab_materials_btn: Button = $CenterContainer/Frame/Pad/VBox/Header/TabMaterials
@onready var tab_crafted_btn: Button = $CenterContainer/Frame/Pad/VBox/Header/TabCrafted
@onready var open_craft_btn: Button = $CenterContainer/Frame/Pad/VBox/Header/OpenCraftBtn
@onready var close_btn: TextureButton = $CenterContainer/Frame/Pad/VBox/Header/CloseButton
@onready var item_grid: GridContainer = $CenterContainer/Frame/Pad/VBox/GridScroll/ItemGrid
@onready var sel_icon: TextureRect = $CenterContainer/Frame/Pad/VBox/Footer/SelIcon
@onready var sel_label: Label = $CenterContainer/Frame/Pad/VBox/Footer/SelLabel
@onready var use_btn: Button = $CenterContainer/Frame/Pad/VBox/Footer/UseButton
@onready var deposit_btn: Button = $CenterContainer/Frame/Pad/VBox/Footer/DepositButton

var _show_crafted: bool = false
var _selected_id: String = "driftwood"
var _center_tile: Vector2i = ChunkManager.CAMP_HEARTH_TILE


func _ready() -> void:
	TidewoodUITheme.style_label(title_label, 9, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_label(sel_label, 7, TidewoodUITheme.COL_CREAM, 1)
	TidewoodUITheme.style_small_button(open_craft_btn, TidewoodUITheme.COL_SURF)
	TidewoodUITheme.style_small_button(use_btn, TidewoodUITheme.COL_GOLD)
	TidewoodUITheme.style_small_button(deposit_btn, TidewoodUITheme.COL_BRASS)
	for b in [tab_materials_btn, tab_crafted_btn, open_craft_btn, use_btn, deposit_btn]:
		b.add_theme_font_size_override("font_size", 6)

	tab_materials_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		_show_crafted = false
		_rebuild()
	)
	tab_crafted_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		_show_crafted = true
		_rebuild()
	)
	open_craft_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		visible = false
		open_crafting_requested.emit()
	)
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		visible = false
		closed.emit()
	)
	use_btn.pressed.connect(_on_use_pressed)
	deposit_btn.pressed.connect(_on_deposit_pressed)
	SaveManager.inventory_changed.connect(_on_inv_changed)
	_rebuild()


func _exit_tree() -> void:
	if SaveManager.inventory_changed.is_connected(_on_inv_changed):
		SaveManager.inventory_changed.disconnect(_on_inv_changed)


func open_modal(player_tile: Vector2i, show_crafted_tab: bool = false) -> void:
	_center_tile = player_tile
	_show_crafted = show_crafted_tab
	visible = true
	_rebuild()


func _on_inv_changed() -> void:
	if visible:
		_rebuild()


func _find_nearby_chest() -> Vector2i:
	var found := Vector2i(-9999, -9999)
	var best_d: float = 12.01
	for k_var in SaveManager.placed_structures.keys():
		var st: Dictionary = SaveManager.placed_structures[k_var] as Dictionary
		if str(st.get("id", "")) == "chest":
			var ct: Vector2i = SaveManager.parse_tile_key(str(k_var))
			var d: float = ct.distance_to(_center_tile)
			if d < best_d:
				best_d = d
				found = ct
	return found


func _rebuild() -> void:
	TidewoodUITheme.style_small_button(tab_materials_btn, TidewoodUITheme.COL_GOLD if not _show_crafted else TidewoodUITheme.COL_BRASS, not _show_crafted)
	TidewoodUITheme.style_small_button(tab_crafted_btn, TidewoodUITheme.COL_GOLD if _show_crafted else TidewoodUITheme.COL_BRASS, _show_crafted)
	tab_materials_btn.add_theme_font_size_override("font_size", 6)
	tab_crafted_btn.add_theme_font_size_override("font_size", 6)

	for ch in item_grid.get_children():
		ch.queue_free()

	var list: Array[String] = RecipeCatalog.CRAFTED_ORDER if _show_crafted else RecipeCatalog.RAW_ORDER
	if not list.has(_selected_id):
		_selected_id = list[0]

	for iid in list:
		var slot := Button.new()
		slot.custom_minimum_size = Vector2(42, 42)
		var bag_cnt: int = SaveManager.get_item_count(iid)
		var tot_cnt: int = SaveManager.get_total_item_count_with_chests(iid, _center_tile)
		var is_sel: bool = (iid == _selected_id)
		var bg: Color = Color("#5A3424") if is_sel else Color(0.18, 0.11, 0.08, 0.90)
		var border: Color = TidewoodUITheme.COL_GOLD if is_sel else (TidewoodUITheme.COL_BRASS if tot_cnt > 0 else Color("#4E3C35"))
		slot.add_theme_stylebox_override("normal", TidewoodUITheme.make_button_style(bg, border, 2.0, 2.0))
		slot.add_theme_stylebox_override("hover", TidewoodUITheme.make_button_style(Color("#6B3F2D"), TidewoodUITheme.COL_GOLD, 2.0, 2.0))
		slot.add_theme_stylebox_override("pressed", TidewoodUITheme.make_button_style(Color("#382119"), TidewoodUITheme.COL_EMBER, 2.0, 2.0))

		var icon := TextureRect.new()
		icon.texture = load(RecipeCatalog.get_item_icon(iid)) as Texture2D
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 5
		icon.offset_top = 3
		icon.offset_right = -5
		icon.offset_bottom = -9
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.modulate = Color.WHITE if tot_cnt > 0 else Color(0.6, 0.6, 0.6, 0.55)
		slot.add_child(icon)

		var badge := Label.new()
		badge.text = str(tot_cnt) if tot_cnt == bag_cnt else "%d*" % tot_cnt
		TidewoodUITheme.style_label(badge, 6, TidewoodUITheme.COL_GOLD if tot_cnt > 0 else TidewoodUITheme.COL_MUTED, 2)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		badge.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		badge.offset_top = -11
		badge.offset_right = -3
		badge.offset_bottom = -1
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(badge)

		var captured_id: String = iid
		slot.pressed.connect(func() -> void:
			AudioManager.play_ui_tap()
			_selected_id = captured_id
			_rebuild()
		)
		item_grid.add_child(slot)

	_update_footer()


func _update_footer() -> void:
	sel_icon.texture = load(RecipeCatalog.get_item_icon(_selected_id)) as Texture2D
	var bag_cnt: int = SaveManager.get_item_count(_selected_id)
	var tot_cnt: int = SaveManager.get_total_item_count_with_chests(_selected_id, _center_tile)
	var chest_cnt: int = tot_cnt - bag_cnt
	var nm: String = RecipeCatalog.get_item_name(_selected_id)
	sel_label.text = ("%s  Bag:%d Chest:%d" % [nm, bag_cnt, chest_cnt]) if chest_cnt > 0 else ("%s  x%d" % [nm, bag_cnt])

	var can_use: bool = RecipeCatalog.is_consumable(_selected_id) and bag_cnt > 0
	use_btn.visible = RecipeCatalog.is_consumable(_selected_id)
	use_btn.disabled = not can_use

	var chest_tile: Vector2i = _find_nearby_chest()
	deposit_btn.visible = (chest_tile.x > -9000)
	deposit_btn.disabled = (bag_cnt <= 0)


func _on_use_pressed() -> void:
	var res: Dictionary = RecipeCatalog.use_consumable(_selected_id)
	if bool(res.get("ok", false)):
		AudioManager.play_craft_done()
		action_feedback.emit("Used %s (+%d HP, +%d Stam)" % [RecipeCatalog.get_item_name(_selected_id), int(res["hp"]), int(res["stamina"])])
		_rebuild()


func _on_deposit_pressed() -> void:
	var chest_tile: Vector2i = _find_nearby_chest()
	if chest_tile.x <= -9000:
		return
	var qty: int = SaveManager.get_item_count(_selected_id)
	if qty <= 0:
		return
	if SaveManager.consume_item(_selected_id, qty):
		SaveManager.add_item_to_chest(chest_tile, _selected_id, qty)
		AudioManager.play_build_snap()
		action_feedback.emit("Stored %d %s in Chest" % [qty, RecipeCatalog.get_item_name(_selected_id)])
		_rebuild()
