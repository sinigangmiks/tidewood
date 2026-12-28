extends Control

## Carved UI-00 + UI-11 Almanac & Achievements Modal (Bestiary, Blueprints,
## Pet Whistle, and 8 Brass Achievement Medallions).

signal closed
signal whistle_pets_requested

@onready var header_label: Label = $CenterContainer/Panel/HeaderLabel
@onready var close_btn: TextureButton = $CenterContainer/Panel/CloseBtn
@onready var tab_trophies: Button = $CenterContainer/Panel/Pad/VBox/TabsRow/TabTrophies
@onready var tab_bestiary: Button = $CenterContainer/Panel/Pad/VBox/TabsRow/TabBestiary
@onready var tab_blueprints: Button = $CenterContainer/Panel/Pad/VBox/TabsRow/TabBlueprints
@onready var whistle_btn: Button = $CenterContainer/Panel/Pad/VBox/TabsRow/TabWhistle
@onready var content_card: PanelContainer = $CenterContainer/Panel/Pad/VBox/ContentCard
@onready var grid: GridContainer = $CenterContainer/Panel/Pad/VBox/ContentCard/Grid

var _tab: String = "trophies"


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	TidewoodUITheme.style_label(header_label, 9, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_brass_close_btn(close_btn)
	content_card.add_theme_stylebox_override("panel", TidewoodUITheme.make_parchment_style(6.0, 5.0))

	close_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_back()
		visible = false
		closed.emit()
	)
	tab_trophies.pressed.connect(func() -> void: _switch_tab("trophies"))
	tab_bestiary.pressed.connect(func() -> void: _switch_tab("bestiary"))
	tab_blueprints.pressed.connect(func() -> void: _switch_tab("blueprints"))
	whistle_btn.pressed.connect(func() -> void:
		AudioManager.play_pet_whistle()
		whistle_pets_requested.emit()
		visible = false
	)


func open_almanac(tab: String = "trophies") -> void:
	_tab = tab
	_rebuild()
	visible = true
	AudioManager.play_page_flip()


func _switch_tab(tab: String) -> void:
	AudioManager.play_page_flip()
	_tab = tab
	_rebuild()


func _rebuild() -> void:
	for pair in [["trophies", tab_trophies], ["bestiary", tab_bestiary], ["blueprints", tab_blueprints]]:
		var b: Button = pair[1] as Button
		var act: bool = (_tab == str(pair[0]))
		TidewoodUITheme.style_small_button(b, TidewoodUITheme.COL_GOLD if act else TidewoodUITheme.COL_BRASS, act, 8.0, 2.0)
		b.add_theme_font_size_override("font_size", 5)
	TidewoodUITheme.style_small_button(whistle_btn, TidewoodUITheme.COL_SURF, false, 8.0, 2.0)
	whistle_btn.add_theme_font_size_override("font_size", 5)

	for ch in grid.get_children():
		ch.queue_free()

	if _tab == "trophies":
		grid.columns = 4
		for d in SaveManager.ACHIEVEMENT_DEFS:
			var aid: String = str(d["id"])
			var unlocked: bool = bool(SaveManager.achievements.get(aid, false))
			var box := VBoxContainer.new()
			box.alignment = BoxContainer.ALIGNMENT_CENTER
			box.add_theme_constant_override("separation", 1)
			var ic := TextureRect.new()
			ic.custom_minimum_size = Vector2(36, 36)
			ic.texture = load(str(d["icon"])) as Texture2D
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.modulate = Color.WHITE if unlocked else Color(0.45, 0.40, 0.36, 0.58)
			box.add_child(ic)
			var nm := Label.new()
			nm.text = str(d["name"])
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			TidewoodUITheme.style_parchment_label(nm, 5, TidewoodUITheme.COL_PARCHMENT_INK if unlocked else Color(0.32, 0.23, 0.16, 0.92))
			box.add_child(nm)
			grid.add_child(box)
	elif _tab == "bestiary":
		grid.columns = 3
		for entry in [
			["crimson_leviathan", "Reef Leviathan", "res://assets/art_sliced/base/m2_13/r2_c0.png"],
			["elder_treant", "Elder Treant", "res://assets/art_sliced/base/m2_13/r2_c1.png"],
			["abyssal_monarch", "Crystal Monarch", "res://assets/art_sliced/base/m2_13/r2_c2.png"],
			["shore_stalker", "Shore Stalker", "res://assets/art_sliced/enemies/m3_01/r0_c0.png"],
			["shadow_wolf", "Shadow-Wolf", "res://assets/art_sliced/enemies/m3_01/r0_c1.png"],
			["horned_brute", "Horned Brute", "res://assets/art_sliced/enemies/m3_01/r0_c2.png"],
		]:
			var box := VBoxContainer.new()
			box.alignment = BoxContainer.ALIGNMENT_CENTER
			var seen: bool = bool(SaveManager.bosses_defeated.get(str(entry[0]), false)) or bool(SaveManager.bestiary_seen.get(str(entry[0]), false))
			var ic := TextureRect.new()
			ic.custom_minimum_size = Vector2(38, 38)
			ic.texture = load(str(entry[2])) as Texture2D
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.modulate = Color.WHITE if seen else Color(0.35, 0.30, 0.28, 0.75)
			box.add_child(ic)
			var lb := Label.new()
			lb.text = str(entry[1])
			lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			TidewoodUITheme.style_parchment_label(lb, 5)
			box.add_child(lb)
			grid.add_child(box)
	else:
		grid.columns = 4
		for i in range(4):
			var tex_p: String = "res://assets/art_sliced/items/m5_06/r1_c%d.png" % i
			var box := VBoxContainer.new()
			box.alignment = BoxContainer.ALIGNMENT_CENTER
			var ic := TextureRect.new()
			ic.custom_minimum_size = Vector2(30, 30)
			ic.texture = load(tex_p) as Texture2D
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			box.add_child(ic)
			var lb := Label.new()
			lb.text = ["Coral Sword", "Emerald Staff", "Crystal Lance", "Storm Lantern"][i]
			lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			TidewoodUITheme.style_parchment_label(lb, 5)
			box.add_child(lb)
			grid.add_child(box)
