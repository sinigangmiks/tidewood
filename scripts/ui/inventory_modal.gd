extends Control

## Carved UI-00 Inventory Modal (v0.4.0) with plaque title, carved slot frames,
## parchment footer card with dark ink text, and UI-02 carved wood-brass buttons.

signal closed
signal open_crafting_requested
signal action_feedback(msg: String)

@onready var title_label: Label = $CenterContainer/Frame/TitleLabel
@onready var close_btn: TextureButton = $CenterContainer/Frame/CloseButton
@onready var tab_materials_btn: Button = $CenterContainer/Frame/Pad/VBox/TabsRow/TabMaterials
@onready var tab_crafted_btn: Button = $CenterContainer/Frame/Pad/VBox/TabsRow/TabCrafted
@onready var open_craft_btn: Button = $CenterContainer/Frame/Pad/VBox/TabsRow/OpenCraftBtn
@onready var item_grid: GridContainer = $CenterContainer/Frame/Pad/VBox/GridScroll/ItemGrid
@onready var footer_card: PanelContainer = $CenterContainer/Frame/Pad/VBox/FooterCard
@onready var sel_icon: TextureRect = $CenterContainer/Frame/Pad/VBox/FooterCard/Footer/SelIcon
@onready var sel_label: Label = $CenterContainer/Frame/Pad/VBox/FooterCard/Footer/SelLabel
@onready var use_btn: Button = $CenterContainer/Frame/Pad/VBox/FooterCard/Footer/UseButton
@onready var deposit_btn: Button = $CenterContainer/Frame/Pad/VBox/FooterCard/Footer/DepositButton

var _show_crafted: bool = false
var _selected_id: String = "driftwood"
var _center_tile: Vector2i = ChunkManager.CAMP_HEARTH_TILE


func _ready() -> void:
	TidewoodUITheme.style_label(title_label, 9, TidewoodUITheme.COL_GOLD, 2)
	footer_card.add_theme_stylebox_override("panel", TidewoodUITheme.make_parchment_style(8.0, 4.0))
	TidewoodUITheme.style_parchment_label(sel_label, 7, TidewoodUITheme.COL_PARCHMENT_INK)
	TidewoodUITheme.style_small_button(open_craft_btn, TidewoodUITheme.COL_SURF, false, 6.0, 2.0)
	TidewoodUITheme.style_small_button(use_btn, TidewoodUITheme.COL_GOLD, true, 6.0, 2.0)
	TidewoodUITheme.style_small_button(deposit_btn, TidewoodUITheme.COL_BRASS, false, 6.0, 2.0)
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
	TidewoodUITheme.style_small_button(tab_materials_btn, TidewoodUITheme.COL_GOLD if not _show_crafted else TidewoodUITheme.COL_BRASS, not _show_crafted, 6.0, 2.0)
	TidewoodUITheme.style_small_button(tab_crafted_btn, TidewoodUITheme.COL_GOLD if _show_crafted else TidewoodUITheme.COL_BRASS, _show_crafted, 6.0, 2.0)
	tab_materials_btn.add_theme_font_size_override("font_size", 6)
	tab_crafted_btn.add_theme_font_size_override("font_size", 6)

	for ch in item_grid.get_children():
		ch.queue_free()

	var list: Array[String] = RecipeCatalog.CRAFTED_ORDER if _show_crafted else RecipeCatalog.RAW_ORDER
	if not list.has(_selected_id):
		_selected_id = list[0]

	for iid in list:
		var slot := Button.new()
		slot.custom_minimum_size = Vector2(42, 40)
		var bag_cnt: int = SaveManager.get_item_count(iid)
		var tot_cnt: int = SaveManager.get_total_item_count_with_chests(iid, _center_tile)
		var is_sel: bool = (iid == _selected_id)
		TidewoodUITheme.style_slot_button(slot, is_sel, tot_cnt <= 0)

		var icon := TextureRect.new()
		icon.texture = load(RecipeCatalog.get_item_icon(iid)) as Texture2D
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 7
		icon.offset_top = 5
		icon.offset_right = -7
		icon.offset_bottom = -9
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.modulate = Color.WHITE if tot_cnt > 0 else Color(0.65, 0.62, 0.58, 0.52)
		slot.add_child(icon)

		var badge := Label.new()
		badge.text = str(tot_cnt) if tot_cnt == bag_cnt else "%d*" % tot_cnt
		TidewoodUITheme.style_label(badge, 6, TidewoodUITheme.COL_GOLD if tot_cnt > 0 else TidewoodUITheme.COL_MUTED, 2)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		badge.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		badge.offset_top = -11
		badge.offset_right = -4
		badge.offset_bottom = -2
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

	var is_outfit: bool = _selected_id.begins_with("outfit_")
	var can_use: bool = (RecipeCatalog.is_consumable(_selected_id) or is_outfit) and bag_cnt > 0
	use_btn.visible = RecipeCatalog.is_consumable(_selected_id) or is_outfit
	use_btn.text = "Equip" if is_outfit else "Use"
	use_btn.disabled = not can_use

	var chest_tile: Vector2i = _find_nearby_chest()
	deposit_btn.visible = (chest_tile.x > -9000) and not is_outfit
	deposit_btn.disabled = (bag_cnt <= 0)


func _on_use_pressed() -> void:
	if _selected_id.begins_with("outfit_") and RecipeCatalog.ITEM_INFO.has(_selected_id):
		var oi: int = int((RecipeCatalog.ITEM_INFO[_selected_id] as Dictionary).get("outfit_idx", -1))
		if oi >= 0 and SaveManager.get_item_count(_selected_id) > 0:
			GameConfig.unlock_outfit(oi)
			var next_oi: int = -1 if GameConfig.active_outfit_index == oi else oi
			GameConfig.set_outfit(next_oi)
			AudioManager.play_craft_done()
			action_feedback.emit("Equipped %s!" % RecipeCatalog.get_item_name(_selected_id) if next_oi >= 0 else "Switched to custom cloak!")
			_rebuild()
		return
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
