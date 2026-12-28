extends Control

## 3-Card Relic Upgrade Level-Up Modal (v0.4.0) using extracted UI-08
## Common, Rare, and Boss Relic carved parchment card frames with dark ink text.

signal relic_chosen(relic_id: String)

@onready var header_label: Label = $CenterContainer/VBox/HeaderLabel
@onready var cards_row: HBoxContainer = $CenterContainer/VBox/CardsRow

var _choices: Array[Dictionary] = []


func _ready() -> void:
	TidewoodUITheme.style_label(header_label, 10, TidewoodUITheme.COL_GOLD, 2)


func open_choices(choices: Array[Dictionary], level_num: int) -> void:
	_choices = choices
	header_label.text = "LEVEL %d — CHOOSE A RELIC" % level_num
	_rebuild_cards()
	visible = true


func _rebuild_cards() -> void:
	for ch in cards_row.get_children():
		ch.queue_free()

	for c_dict in _choices:
		var rid: String = str(c_dict["id"])
		var rarity: String = str(c_dict.get("rarity", "common"))
		var card_tex: Texture2D = load(RelicCatalog.get_card_texture_path(rarity)) as Texture2D

		var card_btn := Button.new()
		card_btn.custom_minimum_size = Vector2(124, 168)
		var norm_sb := StyleBoxTexture.new()
		norm_sb.texture = card_tex
		var hov_sb := StyleBoxTexture.new()
		hov_sb.texture = card_tex
		hov_sb.modulate_color = Color(1.12, 1.08, 0.96, 1.0)
		card_btn.add_theme_stylebox_override("normal", norm_sb)
		card_btn.add_theme_stylebox_override("hover", hov_sb)
		card_btn.add_theme_stylebox_override("pressed", hov_sb)
		card_btn.add_theme_stylebox_override("focus", hov_sb)

		var vbox := VBoxContainer.new()
		vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
		vbox.offset_left = 22
		vbox.offset_top = 26
		vbox.offset_right = -22
		vbox.offset_bottom = -24
		vbox.add_theme_constant_override("separation", 3)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_btn.add_child(vbox)

		var tag_lbl := Label.new()
		var fam: String = str(c_dict.get("family", rarity.to_upper()))
		tag_lbl.text = "%s · RK %d" % [fam, int(c_dict.get("rank", int(c_dict.get("next_level", 1))))]
		TidewoodUITheme.style_parchment_label(tag_lbl, 5, Color("#7A2B1D") if rarity == "boss" else (Color("#1D5F6E") if rarity == "rare" else Color("#5A422D")))
		tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(tag_lbl)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(34, 34)
		var ipath: String = str(c_dict.get("icon", ""))
		if ResourceLoader.exists(ipath):
			icon.texture = load(ipath) as Texture2D
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(icon)

		var name_lbl := Label.new()
		name_lbl.text = str(c_dict["name"])
		TidewoodUITheme.style_parchment_label(name_lbl, 6, TidewoodUITheme.COL_PARCHMENT_INK)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(c_dict.get("blurb", c_dict.get("desc", "")))
		TidewoodUITheme.style_parchment_label(desc_lbl, 5, Color("#4D3423"))
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(desc_lbl)

		var res_prev: String = str(c_dict.get("resonance_preview", ""))
		var pick_lbl := Label.new()
		pick_lbl.text = ("+ %s" % res_prev) if not res_prev.is_empty() else "TAP TO EQUIP"
		TidewoodUITheme.style_parchment_label(pick_lbl, 5, Color("#156B70") if not res_prev.is_empty() else Color("#7A3E18"))
		pick_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pick_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(pick_lbl)

		var cap_id: String = rid
		card_btn.pressed.connect(func() -> void:
			AudioManager.play_craft_done()
			visible = false
			relic_chosen.emit(cap_id)
		)
		cards_row.add_child(card_btn)
