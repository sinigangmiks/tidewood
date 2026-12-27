extends Control

## Carved UI-00 5-Pillar Crafting Modal (v0.4.0) with plaque title, warm parchment
## recipe cards, dark ink text, carved slot frames, and UI-02 wood-brass buttons.

signal closed
signal open_inventory_requested
signal action_feedback(msg: String)

@onready var title_label: Label = $CenterContainer/Frame/TitleLabel
@onready var close_btn: TextureButton = $CenterContainer/Frame/CloseButton
@onready var open_bag_btn: Button = $CenterContainer/Frame/Pad/VBox/TabsRow/OpenBagBtn
@onready var pillar_tabs: HBoxContainer = $CenterContainer/Frame/Pad/VBox/TabsRow/PillarTabs
@onready var recipe_list: VBoxContainer = $CenterContainer/Frame/Pad/VBox/RecipeScroll/RecipeList
@onready var hint_label: Label = $CenterContainer/Frame/Pad/VBox/HintLabel

var _active_pillar: String = "Tools"
var _center_tile: Vector2i = ChunkManager.CAMP_HEARTH_TILE
var _pillar_buttons: Dictionary = {}


func _ready() -> void:
	TidewoodUITheme.style_label(title_label, 9, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_label(hint_label, 6, TidewoodUITheme.COL_CREAM, 1)
	TidewoodUITheme.style_small_button(open_bag_btn, TidewoodUITheme.COL_SURF, false, 5.0, 2.0)
	open_bag_btn.add_theme_font_size_override("font_size", 6)

	for p in RecipeCatalog.PILLARS:
		var btn := Button.new()
		btn.text = p
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 19)
		btn.add_theme_font_size_override("font_size", 6)
		var cap_p: String = p
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_tap()
			_active_pillar = cap_p
			_rebuild()
		)
		pillar_tabs.add_child(btn)
		_pillar_buttons[p] = btn

	open_bag_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		visible = false
		open_inventory_requested.emit()
	)
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		visible = false
		closed.emit()
	)
	SaveManager.inventory_changed.connect(_on_inv_changed)
	_rebuild()


func _exit_tree() -> void:
	if SaveManager.inventory_changed.is_connected(_on_inv_changed):
		SaveManager.inventory_changed.disconnect(_on_inv_changed)


func open_modal(player_tile: Vector2i, pillar: String = "Tools") -> void:
	_center_tile = player_tile
	if RecipeCatalog.PILLARS.has(pillar):
		_active_pillar = pillar
	visible = true
	_rebuild()


func _on_inv_changed() -> void:
	if visible:
		_rebuild()


func _rebuild() -> void:
	for p in RecipeCatalog.PILLARS:
		var b: Button = _pillar_buttons[p] as Button
		var active: bool = (p == _active_pillar)
		TidewoodUITheme.style_small_button(b, TidewoodUITheme.COL_GOLD if active else TidewoodUITheme.COL_BRASS, active, 4.0, 2.0)
		b.add_theme_font_size_override("font_size", 6)

	for ch in recipe_list.get_children():
		ch.queue_free()

	var recipes: Array[Dictionary] = RecipeCatalog.get_recipes_for_pillar(_active_pillar)
	for r in recipes:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", TidewoodUITheme.make_parchment_style(7.0, 5.0))
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		row.add_child(hbox)

		var out_id: String = str(r["out"])
		var slot_wrap := PanelContainer.new()
		slot_wrap.custom_minimum_size = Vector2(26, 26)
		slot_wrap.add_theme_stylebox_override("panel", TidewoodUITheme.make_slot_style(false, 2.0))
		var icon := TextureRect.new()
		icon.texture = load(RecipeCatalog.get_item_icon(out_id)) as Texture2D
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		slot_wrap.add_child(icon)
		hbox.add_child(slot_wrap)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 1)
		hbox.add_child(info_v)

		var has_st: bool = RecipeCatalog.has_station_nearby(str(r["station"]), _center_tile)
		var name_lbl := Label.new()
		name_lbl.text = "%s  [%s]" % [RecipeCatalog.get_item_name(out_id), str(r["station_label"])]
		TidewoodUITheme.style_parchment_label(name_lbl, 7, TidewoodUITheme.COL_PARCHMENT_INK if has_st else Color("#8A2E1E"))
		info_v.add_child(name_lbl)

		var cost_row := HBoxContainer.new()
		cost_row.add_theme_constant_override("separation", 7)
		info_v.add_child(cost_row)

		var cost: Dictionary = r["cost"] as Dictionary
		for iid_var in cost.keys():
			var iid: String = str(iid_var)
			var need: int = int(cost[iid])
			var have: int = SaveManager.get_total_item_count_with_chests(iid, _center_tile)
			var ci := HBoxContainer.new()
			ci.add_theme_constant_override("separation", 2)
			var c_tex := TextureRect.new()
			c_tex.custom_minimum_size = Vector2(11, 11)
			c_tex.texture = load(RecipeCatalog.get_item_icon(iid)) as Texture2D
			c_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			c_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ci.add_child(c_tex)
			var c_lbl := Label.new()
			c_lbl.text = "%d/%d" % [have, need]
			TidewoodUITheme.style_parchment_label(c_lbl, 6, Color("#24602E") if have >= need else Color("#9C2A24"))
			ci.add_child(c_lbl)
			cost_row.add_child(ci)

		var craft_btn := Button.new()
		craft_btn.custom_minimum_size = Vector2(52, 22)
		craft_btn.text = "Craft" if has_st else "Need Stn"
		craft_btn.add_theme_font_size_override("font_size", 6)
		var craftable: bool = RecipeCatalog.can_craft(r, _center_tile, 12, true)
		craft_btn.disabled = not craftable
		TidewoodUITheme.style_small_button(craft_btn, TidewoodUITheme.COL_GOLD if craftable else TidewoodUITheme.COL_BRASS, craftable, 5.0, 2.0)
		craft_btn.add_theme_font_size_override("font_size", 6)
		var rid: String = str(r["id"])
		craft_btn.pressed.connect(func() -> void:
			var res: Dictionary = RecipeCatalog.craft(rid, _center_tile, 12, true)
			if bool(res.get("ok", false)):
				AudioManager.play_craft_done()
				action_feedback.emit("Crafted %s!" % RecipeCatalog.get_item_name(str(res["item"])))
				_rebuild()
			else:
				action_feedback.emit(str(res.get("reason", "Cannot craft.")))
		)
		hbox.add_child(craft_btn)
		recipe_list.add_child(row)
