extends Control

## Character Creator modal with live HSV palette-swap preview (M0-06 + shader)
## and 4 Starter Charms (M0-11).

signal cancelled
signal confirmed

@onready var panel: PanelContainer = $CenterContainer/Panel
@onready var preview_sprite: AnimatedSprite2D = $CenterContainer/Panel/VBox/Body/PreviewColumn/PreviewFrame/CenterAnchor/SurvivorPreview
@onready var turn_btn: Button = $CenterContainer/Panel/VBox/Body/PreviewColumn/TurnButton
@onready var charm_name_label: Label = $CenterContainer/Panel/VBox/Body/PreviewColumn/CharmNameLabel
@onready var charm_desc_label: Label = $CenterContainer/Panel/VBox/Body/PreviewColumn/CharmDescLabel

@onready var skin_row: HBoxContainer = $CenterContainer/Panel/VBox/Body/OptionsColumn/SkinRow
@onready var hair_row: HBoxContainer = $CenterContainer/Panel/VBox/Body/OptionsColumn/HairRow
@onready var cloak_row: HBoxContainer = $CenterContainer/Panel/VBox/Body/OptionsColumn/CloakRow
@onready var charm_row: HBoxContainer = $CenterContainer/Panel/VBox/Body/OptionsColumn/CharmRow

@onready var back_btn: Button = $CenterContainer/Panel/VBox/Footer/BackButton
@onready var start_btn: Button = $CenterContainer/Panel/VBox/Footer/StartButton

var _skin_idx: int = 0
var _hair_idx: int = 0
var _cloak_idx: int = 0
var _charm_idx: int = 0
var _facing_idx: int = 0

var _skin_buttons: Array[Button] = []
var _hair_buttons: Array[Button] = []
var _cloak_buttons: Array[Button] = []
var _charm_buttons: Array[TextureButton] = []
var _shader_mat: ShaderMaterial = null

const FACING_ANIMS: Array[StringName] = [&"walk_down", &"walk_right", &"walk_up", &"walk_left"]
const FACING_LABELS: Array[String] = ["Front", "Side", "Back", "Left"]


func _ready() -> void:
	panel.add_theme_stylebox_override("panel", TidewoodUITheme.make_panel_style())
	var frame: PanelContainer = $CenterContainer/Panel/VBox/Body/PreviewColumn/PreviewFrame
	frame.add_theme_stylebox_override("panel", TidewoodUITheme.make_panel_style(Color(0.11, 0.17, 0.22, 0.92), TidewoodUITheme.COL_BRASS, 2, 4))

	_setup_preview_sprite()
	_build_swatches()
	_style_labels()

	_skin_idx = GameConfig.skin_index
	_hair_idx = GameConfig.hair_index
	_cloak_idx = GameConfig.cloak_index
	_charm_idx = GameConfig.starter_charm_index

	turn_btn.pressed.connect(_on_turn_pressed)
	back_btn.pressed.connect(_on_back_pressed)
	start_btn.pressed.connect(_on_start_pressed)
	_refresh_selection()


func open_creator() -> void:
	_skin_idx = GameConfig.skin_index
	_hair_idx = GameConfig.hair_index
	_cloak_idx = GameConfig.cloak_index
	_charm_idx = GameConfig.starter_charm_index
	_refresh_selection()
	visible = true


func _setup_preview_sprite() -> void:
	var frames := SpriteFrames.new()
	var dirs: Array[Array] = [
		[&"walk_down", 0],
		[&"walk_up", 1],
		[&"walk_right", 2],
	]
	for entry in dirs:
		var anim_name: StringName = entry[0] as StringName
		var row_i: int = int(entry[1])
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, 5.5)
		frames.set_animation_loop(anim_name, true)
		for col_i in range(4):
			var tex_path: String = "res://assets/art_sliced/characters/m0_06/r%d_c%d.png" % [row_i, col_i]
			var tex: Texture2D = load(tex_path) as Texture2D
			if tex != null:
				frames.add_frame(anim_name, tex)

	preview_sprite.sprite_frames = frames
	preview_sprite.play(&"walk_down")

	var shader: Shader = load("res://shaders/survivor_palette_swap.gdshader") as Shader
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = shader
	preview_sprite.material = _shader_mat


func _build_swatches() -> void:
	for i in range(GameConfig.SKIN_PRESETS.size()):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(24, 18)
		btn.tooltip_text = str(GameConfig.SKIN_PRESETS[i]["name"])
		btn.pressed.connect(func() -> void:
			_skin_idx = i
			_refresh_selection()
		)
		skin_row.add_child(btn)
		_skin_buttons.append(btn)

	for i in range(GameConfig.HAIR_PRESETS.size()):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(24, 18)
		btn.tooltip_text = str(GameConfig.HAIR_PRESETS[i]["name"])
		btn.pressed.connect(func() -> void:
			_hair_idx = i
			_refresh_selection()
		)
		hair_row.add_child(btn)
		_hair_buttons.append(btn)

	for i in range(GameConfig.CLOAK_PRESETS.size()):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(24, 18)
		btn.tooltip_text = str(GameConfig.CLOAK_PRESETS[i]["name"])
		btn.pressed.connect(func() -> void:
			_cloak_idx = i
			_refresh_selection()
		)
		cloak_row.add_child(btn)
		_cloak_buttons.append(btn)

	for i in range(GameConfig.STARTER_CHARMS.size()):
		var charm: Dictionary = GameConfig.STARTER_CHARMS[i]
		var tbtn := TextureButton.new()
		tbtn.custom_minimum_size = Vector2(28, 28)
		tbtn.ignore_texture_size = true
		tbtn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		tbtn.tooltip_text = str(charm["name"])
		var icon_tex: Texture2D = load(str(charm["icon"])) as Texture2D
		tbtn.texture_normal = icon_tex
		var ring := Panel.new()
		ring.name = "SelectRing"
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.set_anchors_preset(Control.PRESET_FULL_RECT)
		ring.add_theme_stylebox_override("panel", TidewoodUITheme.make_button_style(Color(0, 0, 0, 0), TidewoodUITheme.COL_GOLD, 0.0, 0.0))
		ring.visible = false
		tbtn.add_child(ring)
		tbtn.pressed.connect(func() -> void:
			_charm_idx = i
			_refresh_selection()
		)
		charm_row.add_child(tbtn)
		_charm_buttons.append(tbtn)


func _style_labels() -> void:
	for lbl_node in find_children("*", "Label", true, false):
		var lbl: Label = lbl_node as Label
		if lbl != null:
			TidewoodUITheme.style_label(lbl, 8, TidewoodUITheme.COL_CREAM, 1)
	TidewoodUITheme.style_label(charm_name_label, 8, TidewoodUITheme.COL_GOLD, 1)
	TidewoodUITheme.style_label(charm_desc_label, 6, TidewoodUITheme.COL_SURF, 1)
	TidewoodUITheme.style_small_button(turn_btn, TidewoodUITheme.COL_BRASS)
	TidewoodUITheme.style_small_button(back_btn, TidewoodUITheme.COL_BRASS)
	TidewoodUITheme.style_small_button(start_btn, TidewoodUITheme.COL_GOLD, true)


func _refresh_selection() -> void:
	for i in range(_skin_buttons.size()):
		var c: Color = GameConfig.SKIN_PRESETS[i]["color"] as Color
		var sb: StyleBoxFlat = TidewoodUITheme.make_swatch_style(c, i == _skin_idx)
		_skin_buttons[i].add_theme_stylebox_override("normal", sb)
		_skin_buttons[i].add_theme_stylebox_override("hover", sb)
		_skin_buttons[i].add_theme_stylebox_override("pressed", sb)
		_skin_buttons[i].add_theme_stylebox_override("focus", sb)

	for i in range(_hair_buttons.size()):
		var c: Color = GameConfig.HAIR_PRESETS[i]["color"] as Color
		var sb: StyleBoxFlat = TidewoodUITheme.make_swatch_style(c, i == _hair_idx)
		_hair_buttons[i].add_theme_stylebox_override("normal", sb)
		_hair_buttons[i].add_theme_stylebox_override("hover", sb)
		_hair_buttons[i].add_theme_stylebox_override("pressed", sb)
		_hair_buttons[i].add_theme_stylebox_override("focus", sb)

	for i in range(_cloak_buttons.size()):
		var c: Color = GameConfig.CLOAK_PRESETS[i]["color"] as Color
		var sb: StyleBoxFlat = TidewoodUITheme.make_swatch_style(c, i == _cloak_idx)
		_cloak_buttons[i].add_theme_stylebox_override("normal", sb)
		_cloak_buttons[i].add_theme_stylebox_override("hover", sb)
		_cloak_buttons[i].add_theme_stylebox_override("pressed", sb)
		_cloak_buttons[i].add_theme_stylebox_override("focus", sb)

	for i in range(_charm_buttons.size()):
		var ring: Panel = _charm_buttons[i].get_node("SelectRing") as Panel
		ring.visible = (i == _charm_idx)
		_charm_buttons[i].modulate = Color.WHITE if i == _charm_idx else Color(0.76, 0.76, 0.76, 0.9)

	var active_charm: Dictionary = GameConfig.STARTER_CHARMS[_charm_idx]
	charm_name_label.text = str(active_charm["name"])
	charm_desc_label.text = str(active_charm["desc"])

	if _shader_mat != null:
		_shader_mat.set_shader_parameter("skin_target_color", GameConfig.SKIN_PRESETS[_skin_idx]["color"])
		_shader_mat.set_shader_parameter("hair_target_color", GameConfig.HAIR_PRESETS[_hair_idx]["color"])
		_shader_mat.set_shader_parameter("cloak_target_color", GameConfig.CLOAK_PRESETS[_cloak_idx]["color"])


func _on_turn_pressed() -> void:
	_facing_idx = (_facing_idx + 1) % FACING_ANIMS.size()
	var anim: StringName = FACING_ANIMS[_facing_idx]
	if anim == &"walk_left":
		preview_sprite.flip_h = true
		preview_sprite.play(&"walk_right")
	else:
		preview_sprite.flip_h = false
		preview_sprite.play(anim)
	turn_btn.text = "Turn (%s)" % FACING_LABELS[_facing_idx]


func _on_back_pressed() -> void:
	visible = false
	cancelled.emit()


func _on_start_pressed() -> void:
	GameConfig.set_appearance(_skin_idx, _hair_idx, _cloak_idx, _charm_idx)
	GameConfig.next_scene_path = "res://scenes/world/m0_coastal_slice.tscn"
	visible = false
	confirmed.emit()
	get_tree().change_scene_to_file("res://scenes/ui/loading_screen.tscn")
