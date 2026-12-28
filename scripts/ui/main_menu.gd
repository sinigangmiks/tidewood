extends Control

## Main Menu using UI-01 twilight coastal key art, UI-02 carved logo & buttons,
## ADD-01 campfire embers CPUParticles2D, version readout, and non-blocking Update badge.

@onready var logo: TextureRect = $MenuLayer/LogoAnchor/Logo
@onready var new_game_btn: TextureButton = $MenuLayer/ButtonsVBox/NewGameButton
@onready var continue_btn: TextureButton = $MenuLayer/ButtonsVBox/ContinueButton
@onready var settings_btn: TextureButton = $MenuLayer/ButtonsVBox/SettingsButton
@onready var sound_btn: TextureButton = $MenuLayer/TopRightBar/SoundButton
@onready var update_badge: Button = $MenuLayer/TopRightBar/UpdateBadge
@onready var version_label: Label = $MenuLayer/VersionLabel

@onready var character_creator: Control = $CharacterCreatorModal
@onready var settings_modal: Control = $SettingsModal

const TEX_SOUND_ON: Texture2D = preload("res://assets/art_sliced/ui/ui_02/icon_sound_on.png")
const TEX_SOUND_OFF: Texture2D = preload("res://assets/art_sliced/ui/ui_02/icon_sound_off.png")

var _bob_time: float = 0.0
var _logo_base_y: float = 0.0


func _ready() -> void:
	_logo_base_y = logo.position.y
	# Apply notch/punch-hole safe margins on ultra-wide phones.
	var menu_layer: Control = $MenuLayer
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.size_changed.connect(_apply_safe_margins)
		_apply_safe_margins()
	version_label.text = "v%s" % GameConfig.APP_VERSION
	TidewoodUITheme.style_label(version_label, 7, Color("#E1F0EA"), 2)
	TidewoodUITheme.style_small_button(update_badge, TidewoodUITheme.COL_GOLD, true)
	update_badge.add_theme_font_size_override("font_size", 7)

	for lbl in find_children("BtnLabel", "Label", true, false):
		TidewoodUITheme.style_label(lbl as Label, 9, TidewoodUITheme.COL_CREAM, 2)

	var has_save: bool = SaveManager.has_save()
	continue_btn.disabled = not has_save
	var cont_lbl: Label = continue_btn.get_node("BtnLabel") as Label
	if cont_lbl != null:
		cont_lbl.modulate = Color.WHITE if has_save else Color(0.88, 0.83, 0.76, 0.82)

	new_game_btn.pressed.connect(_on_new_game_pressed)
	continue_btn.pressed.connect(_on_continue_pressed)
	settings_btn.pressed.connect(_on_settings_pressed)
	sound_btn.pressed.connect(_on_sound_pressed)
	update_badge.pressed.connect(_on_update_badge_pressed)

	UpdateManager.status_changed.connect(_on_update_status_changed)
	AudioManager.play_bgm("menu")
	_sync_sound_icon()
	_sync_update_badge()


func _exit_tree() -> void:
	var vp: Viewport = get_viewport()
	if vp != null and vp.size_changed.is_connected(_apply_safe_margins):
		vp.size_changed.disconnect(_apply_safe_margins)
	if UpdateManager.status_changed.is_connected(_on_update_status_changed):
		UpdateManager.status_changed.disconnect(_on_update_status_changed)


func _apply_safe_margins() -> void:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var insets: Dictionary = SafeAreaContainer.compute_insets(
		vp_size,
		Vector2(DisplayServer.window_get_size()),
		DisplayServer.get_display_safe_area(),
		8.0, 4.0, 8.0, 4.0
	)
	var menu_layer: Control = $MenuLayer
	menu_layer.offset_left = float(insets["left"]) - 8.0
	menu_layer.offset_top = float(insets["top"]) - 4.0
	menu_layer.offset_right = -(float(insets["right"]) - 8.0)
	menu_layer.offset_bottom = -(float(insets["bottom"]) - 4.0)


func _process(delta: float) -> void:
	_bob_time += delta
	logo.position.y = _logo_base_y + sin(_bob_time * 1.4) * 1.8


func _sync_sound_icon() -> void:
	sound_btn.texture_normal = TEX_SOUND_OFF if GameConfig.muted_all else TEX_SOUND_ON


func _sync_update_badge() -> void:
	update_badge.visible = UpdateManager.has_update_available
	if UpdateManager.has_update_available:
		update_badge.text = "Update v%s" % UpdateManager.latest_version


func _on_update_status_changed(_status: int, _msg: String) -> void:
	_sync_update_badge()


func _on_new_game_pressed() -> void:
	AudioManager.play_ui_tap()
	character_creator.call("open_creator")


func _on_continue_pressed() -> void:
	if SaveManager.has_save():
		AudioManager.play_ui_tap()
		GameConfig.next_scene_path = "res://scenes/world/m0_coastal_slice.tscn"
		get_tree().change_scene_to_file("res://scenes/ui/loading_screen.tscn")


func _on_settings_pressed() -> void:
	AudioManager.play_ui_tap()
	settings_modal.call("open_audio_tab")


func _on_update_badge_pressed() -> void:
	AudioManager.play_ui_tap()
	settings_modal.call("open_updates_tab")


func _on_sound_pressed() -> void:
	GameConfig.toggle_master_mute()
	AudioManager.play_toggle(not GameConfig.muted_all)
	_sync_sound_icon()
