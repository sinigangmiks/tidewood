extends Control

## 4 Playable Starter Heroes Select Screen (UI-17 + UI-18) for Tidewood v1.0.0.
## Offers Coastal Survivor (palette-swap), Starlight Witch (H0-01), White Fox Spy (H0-02),
## and Red Panda Shinobi (H0-03) with animated live previews and quick cloak swatches.

signal cancelled
signal confirmed

const CARD_NEUTRAL: Texture2D = preload("res://assets/art_sliced/ui/ui_18/card_neutral.png")
const CARD_ACTIVE: Texture2D = preload("res://assets/art_sliced/ui/ui_18/card_active.png")

@onready var header_label: Label = $CenterContainer/Panel/HeaderLabel
@onready var cards_row: HBoxContainer = $CenterContainer/Panel/Pad/VBox/CardsRow
@onready var detail_card: PanelContainer = $CenterContainer/Panel/Pad/VBox/DetailCard
@onready var hero_title: Label = $CenterContainer/Panel/Pad/VBox/DetailCard/HBox/InfoVBox/HeroTitle
@onready var hero_desc: Label = $CenterContainer/Panel/Pad/VBox/DetailCard/HBox/InfoVBox/HeroDesc
@onready var preview_spr: AnimatedSprite2D = $CenterContainer/Panel/Pad/VBox/DetailCard/HBox/PreviewWrap/PreviewSpr
@onready var swatch_row: HBoxContainer = $CenterContainer/Panel/Pad/VBox/DetailCard/HBox/InfoVBox/SwatchRow
@onready var back_btn: Button = $CenterContainer/Panel/Pad/VBox/Footer/BackButton
@onready var start_btn: Button = $CenterContainer/Panel/Pad/VBox/Footer/StartButton

var _selected_hero: int = 0
var _card_wraps: Array[TextureButton] = []
var _hero_frames: Array[SpriteFrames] = []
var _shader_mat: ShaderMaterial = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	detail_card.add_theme_stylebox_override("panel", TidewoodUITheme.make_parchment_style(8.0, 4.0))
	TidewoodUITheme.style_label(header_label, 9, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_parchment_label(hero_title, 7, Color("#4A2610"))
	TidewoodUITheme.style_parchment_label(hero_desc, 5)
	TidewoodUITheme.style_small_button(back_btn, TidewoodUITheme.COL_BRASS, false, 12.0, 2.0)
	TidewoodUITheme.style_small_button(start_btn, TidewoodUITheme.COL_GOLD, true, 12.0, 2.0)
	back_btn.add_theme_font_size_override("font_size", 6)
	start_btn.add_theme_font_size_override("font_size", 6)

	var shader: Shader = load("res://shaders/survivor_palette_swap.gdshader") as Shader
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = shader

	_build_preview_frames()
	_build_hero_cards()
	_build_cloak_swatches()

	back_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_back()
		visible = false
		cancelled.emit()
	)
	start_btn.pressed.connect(_on_start_pressed)

	_selected_hero = GameConfig.active_hero_index
	_refresh_selection()


func open_creator() -> void:
	_selected_hero = GameConfig.active_hero_index
	_refresh_selection()
	visible = true


func _build_preview_frames() -> void:
	_hero_frames.clear()
	# 0: Coastal Survivor (M0-06)
	var f0 := SpriteFrames.new()
	f0.add_animation(&"idle")
	f0.set_animation_speed(&"idle", 8.0)
	for c in range(4):
		f0.add_frame(&"idle", load("res://assets/art_sliced/characters/m0_06/r0_c%d.png" % c) as Texture2D)
	_hero_frames.append(f0)
	# 1: Starlight Witch (H0-01 row 0 hover, 10 FPS)
	var f1 := SpriteFrames.new()
	f1.add_animation(&"idle")
	f1.set_animation_speed(&"idle", 10.0)
	for c in range(6):
		f1.add_frame(&"idle", load("res://assets/art_sliced/characters/h0_01/r0_c%d.png" % c) as Texture2D)
	_hero_frames.append(f1)
	# 2: White Fox Spy (H0-02 row 0 idle/gun spin, 10 FPS)
	var f2 := SpriteFrames.new()
	f2.add_animation(&"idle")
	f2.set_animation_speed(&"idle", 10.0)
	for c in range(6):
		f2.add_frame(&"idle", load("res://assets/art_sliced/characters/h0_02/r0_c%d.png" % c) as Texture2D)
	_hero_frames.append(f2)
	# 3: Red Panda Shinobi (H0-03 row 0 dagger twirl, 11 FPS)
	var f3 := SpriteFrames.new()
	f3.add_animation(&"idle")
	f3.set_animation_speed(&"idle", 11.0)
	for c in range(6):
		f3.add_frame(&"idle", load("res://assets/art_sliced/characters/h0_03/r0_c%d.png" % c) as Texture2D)
	_hero_frames.append(f3)


func _build_hero_cards() -> void:
	_card_wraps.clear()
	for ch in cards_row.get_children():
		ch.queue_free()

	for i in range(GameConfig.HERO_DEFS.size()):
		var hd: Dictionary = GameConfig.HERO_DEFS[i]
		var btn := TextureButton.new()
		btn.custom_minimum_size = Vector2(82, 92)
		btn.ignore_texture_size = true
		btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		btn.texture_normal = CARD_NEUTRAL

		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 4
		vb.offset_top = 8
		vb.offset_right = -4
		vb.offset_bottom = -8
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 2)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(vb)

		var port := TextureRect.new()
		port.custom_minimum_size = Vector2(44, 44)
		port.texture = load(str(hd["portrait"])) as Texture2D
		port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		port.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(port)

		var nm := Label.new()
		var raw_nm: String = str(hd["name"])
		nm.text = "Survivor" if raw_nm.contains("Survivor") else ("Witch" if raw_nm.contains("Witch") else ("Fox Spy" if raw_nm.contains("Fox") else "Red Panda"))
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		TidewoodUITheme.style_parchment_label(nm, 5, TidewoodUITheme.COL_PARCHMENT_INK)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(nm)

		var emb := TextureRect.new()
		emb.custom_minimum_size = Vector2(18, 18)
		emb.texture = load(str(hd["emblem"])) as Texture2D
		emb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(emb)

		var cap_i: int = i
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_tap()
			_selected_hero = cap_i
			_refresh_selection()
		)
		cards_row.add_child(btn)
		_card_wraps.append(btn)


func _build_cloak_swatches() -> void:
	for ch in swatch_row.get_children():
		ch.queue_free()
	var lbl := Label.new()
	lbl.text = "Cloak:"
	TidewoodUITheme.style_parchment_label(lbl, 5)
	swatch_row.add_child(lbl)
	for i in range(GameConfig.CLOAK_PRESETS.size()):
		var sb := TidewoodUITheme.make_swatch_style(GameConfig.CLOAK_PRESETS[i]["color"] as Color, false)
		var b := Button.new()
		b.custom_minimum_size = Vector2(16, 12)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		var ci: int = i
		b.pressed.connect(func() -> void:
			AudioManager.play_ui_tap()
			GameConfig.set_appearance(GameConfig.skin_index, GameConfig.hair_index, ci, GameConfig.starter_charm_index)
			GameConfig.apply_survivor_shader(_shader_mat)
		)
		swatch_row.add_child(b)


func _refresh_selection() -> void:
	for i in range(_card_wraps.size()):
		_card_wraps[i].texture_normal = CARD_ACTIVE if i == _selected_hero else CARD_NEUTRAL
		_card_wraps[i].modulate = Color.WHITE if i == _selected_hero else Color(0.88, 0.85, 0.82, 0.92)

	var hd: Dictionary = GameConfig.HERO_DEFS[_selected_hero]
	hero_title.text = "%s  ·  %s" % [str(hd["name"]), str(hd["role"])]
	hero_desc.text = str(hd["desc"])
	swatch_row.visible = (_selected_hero == 0)

	preview_spr.sprite_frames = _hero_frames[_selected_hero]
	preview_spr.material = _shader_mat if _selected_hero == 0 else null
	if _selected_hero == 0:
		GameConfig.apply_survivor_shader(_shader_mat)
	preview_spr.play(&"idle")


func _on_start_pressed() -> void:
	AudioManager.play_sfx("ui_toast", -9.0, false)
	GameConfig.set_hero(_selected_hero)
	GameConfig.set_outfit(-1)
	GameConfig.next_scene_path = "res://scenes/world/m0_coastal_slice.tscn"
	visible = false
	confirmed.emit()
	get_tree().change_scene_to_file("res://scenes/ui/loading_screen.tscn")
