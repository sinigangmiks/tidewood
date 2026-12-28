extends Control

## Settings modal (v0.4.0) using carved UI-00 wood frame + plaque title,
## warm parchment body card with dark ink text, and UI-02 carved wood-brass buttons.

signal closed
signal main_menu_requested

const TEX_SLIDER_TRACK: Texture2D = preload("res://assets/art_sliced/ui/ui_13/slider_track_clean.png")
const TEX_SLIDER_KNOB: Texture2D = preload("res://assets/art_sliced/ui/ui_13/slider_knob_brass.png")

@onready var title_label: Label = $CenterContainer/Panel/TitleLabel
@onready var tab_audio_btn: Button = $CenterContainer/Panel/Pad/VBox/HeaderTabs/TabAudioButton
@onready var tab_updates_btn: Button = $CenterContainer/Panel/Pad/VBox/HeaderTabs/TabUpdatesButton
@onready var close_btn: TextureButton = $CenterContainer/Panel/CloseButton
@onready var body_card: PanelContainer = $CenterContainer/Panel/Pad/VBox/BodyCard

@onready var audio_section: VBoxContainer = $CenterContainer/Panel/Pad/VBox/BodyCard/AudioSection
@onready var slider_master: HSlider = $CenterContainer/Panel/Pad/VBox/BodyCard/AudioSection/MasterRow/Slider
@onready var slider_music: HSlider = $CenterContainer/Panel/Pad/VBox/BodyCard/AudioSection/MusicRow/Slider
@onready var slider_ambience: HSlider = $CenterContainer/Panel/Pad/VBox/BodyCard/AudioSection/AmbienceRow/Slider
@onready var slider_sfx: HSlider = $CenterContainer/Panel/Pad/VBox/BodyCard/AudioSection/SFXRow/Slider
@onready var debug_bar_toggle: CheckButton = $CenterContainer/Panel/Pad/VBox/BodyCard/AudioSection/DebugBarRow/Toggle
@onready var main_menu_btn: Button = $CenterContainer/Panel/Pad/VBox/BodyCard/AudioSection/MenuRow/MainMenuBtn

@onready var updates_section: VBoxContainer = $CenterContainer/Panel/Pad/VBox/BodyCard/UpdatesSection
@onready var current_ver_label: Label = $CenterContainer/Panel/Pad/VBox/BodyCard/UpdatesSection/VersionsGrid/CurrentVal
@onready var latest_ver_label: Label = $CenterContainer/Panel/Pad/VBox/BodyCard/UpdatesSection/VersionsGrid/LatestVal
@onready var status_label: Label = $CenterContainer/Panel/Pad/VBox/BodyCard/UpdatesSection/StatusLabel
@onready var notes_label: Label = $CenterContainer/Panel/Pad/VBox/BodyCard/UpdatesSection/NotesScroll/NotesLabel
@onready var check_btn: Button = $CenterContainer/Panel/Pad/VBox/BodyCard/UpdatesSection/ButtonsRow/CheckButton
@onready var download_btn: Button = $CenterContainer/Panel/Pad/VBox/BodyCard/UpdatesSection/ButtonsRow/DownloadButton


func _ready() -> void:
	body_card.add_theme_stylebox_override("panel", TidewoodUITheme.make_parchment_style(10.0, 8.0))
	_style_controls()
	_sync_audio_sliders()
	_sync_update_ui()

	tab_audio_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		_show_tab(false)
	)
	tab_updates_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		_show_tab(true)
	)
	close_btn.pressed.connect(_on_close_pressed)

	slider_master.value_changed.connect(func(v: float) -> void:
		GameConfig.set_bus_volume_linear(&"Master", v)
		AudioManager.play_slider_tick()
	)
	slider_music.value_changed.connect(func(v: float) -> void:
		GameConfig.set_bus_volume_linear(&"Music", v)
		AudioManager.play_slider_tick()
	)
	slider_ambience.value_changed.connect(func(v: float) -> void:
		GameConfig.set_bus_volume_linear(&"Ambience", v)
		AudioManager.play_slider_tick()
	)
	slider_sfx.value_changed.connect(func(v: float) -> void:
		GameConfig.set_bus_volume_linear(&"SFX", v)
		AudioManager.play_slider_tick()
	)
	debug_bar_toggle.toggled.connect(func(on: bool) -> void:
		AudioManager.play_toggle(on)
		GameConfig.set_debug_bar_enabled(on)
	)
	main_menu_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		visible = false
		main_menu_requested.emit()
	)

	check_btn.pressed.connect(_on_check_pressed)
	download_btn.pressed.connect(_on_download_pressed)

	UpdateManager.status_changed.connect(_on_update_status_changed)
	_show_tab(false)


func _exit_tree() -> void:
	if UpdateManager.status_changed.is_connected(_on_update_status_changed):
		UpdateManager.status_changed.disconnect(_on_update_status_changed)


func open_audio_tab() -> void:
	main_menu_btn.visible = false
	_sync_audio_sliders()
	_show_tab(false)
	visible = true


func open_pause_menu() -> void:
	main_menu_btn.visible = true
	_sync_audio_sliders()
	_show_tab(false)
	visible = true


func open_updates_tab() -> void:
	_sync_update_ui()
	_show_tab(true)
	visible = true


func _show_tab(show_updates: bool) -> void:
	audio_section.visible = not show_updates
	updates_section.visible = show_updates
	TidewoodUITheme.style_small_button(tab_audio_btn, TidewoodUITheme.COL_GOLD if not show_updates else TidewoodUITheme.COL_BRASS, not show_updates, 6.0, 2.0)
	TidewoodUITheme.style_small_button(tab_updates_btn, TidewoodUITheme.COL_GOLD if show_updates else TidewoodUITheme.COL_BRASS, show_updates, 6.0, 2.0)


func _style_controls() -> void:
	TidewoodUITheme.style_label(title_label, 9, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_brass_close_btn(close_btn)
	TidewoodUITheme.style_brass_toggle(debug_bar_toggle)
	TidewoodUITheme.style_small_button(main_menu_btn, TidewoodUITheme.COL_CRIMSON, false, 10.0, 2.0)
	main_menu_btn.add_theme_font_size_override("font_size", 6)
	var slider_bg := StyleBoxTexture.new()
	slider_bg.texture = TEX_SLIDER_TRACK
	slider_bg.texture_margin_left = 14.0
	slider_bg.texture_margin_right = 14.0
	slider_bg.texture_margin_top = 4.0
	slider_bg.texture_margin_bottom = 4.0
	slider_bg.content_margin_left = 14.0
	slider_bg.content_margin_right = 14.0
	slider_bg.content_margin_top = 5.0
	slider_bg.content_margin_bottom = 5.0
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color("#DFA248")
	fill_sb.border_color = Color("#7A4A18")
	fill_sb.border_width_top = 1
	fill_sb.border_width_bottom = 1
	fill_sb.set_corner_radius_all(1)
	fill_sb.content_margin_left = 0.0
	fill_sb.content_margin_right = 0.0
	fill_sb.content_margin_top = 0.0
	fill_sb.content_margin_bottom = 0.0
	fill_sb.expand_margin_left = -13.0
	fill_sb.expand_margin_right = -2.0
	fill_sb.expand_margin_top = -6.0
	fill_sb.expand_margin_bottom = -6.0
	for sl in [slider_master, slider_music, slider_ambience, slider_sfx]:
		sl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sl.custom_minimum_size = Vector2(0, 17)
		sl.add_theme_stylebox_override("slider", slider_bg)
		sl.add_theme_stylebox_override("grabber_area", fill_sb)
		sl.add_theme_stylebox_override("grabber_area_highlight", fill_sb)
		sl.add_theme_icon_override("grabber", TEX_SLIDER_KNOB)
		sl.add_theme_icon_override("grabber_highlight", TEX_SLIDER_KNOB)
	for lbl_node in body_card.find_children("*", "Label", true, false):
		var lbl: Label = lbl_node as Label
		if lbl != null:
			TidewoodUITheme.style_parchment_label(lbl, 7, TidewoodUITheme.COL_PARCHMENT_INK)
	TidewoodUITheme.style_parchment_label(current_ver_label, 7, Color("#7A3E18"))
	TidewoodUITheme.style_parchment_label(latest_ver_label, 7, Color("#1F5D6B"))
	TidewoodUITheme.style_parchment_label(notes_label, 6, Color("#4A3222"))
	TidewoodUITheme.style_small_button(check_btn, TidewoodUITheme.COL_SURF, false, 10.0, 2.0)
	TidewoodUITheme.style_small_button(download_btn, TidewoodUITheme.COL_GOLD, true, 10.0, 2.0)


func _sync_audio_sliders() -> void:
	slider_master.set_value_no_signal(GameConfig.get_bus_volume_linear(&"Master"))
	slider_music.set_value_no_signal(GameConfig.get_bus_volume_linear(&"Music"))
	slider_ambience.set_value_no_signal(GameConfig.get_bus_volume_linear(&"Ambience"))
	slider_sfx.set_value_no_signal(GameConfig.get_bus_volume_linear(&"SFX"))
	debug_bar_toggle.set_pressed_no_signal(GameConfig.show_debug_bar)


func _sync_update_ui() -> void:
	current_ver_label.text = "v%s" % UpdateManager.current_version
	latest_ver_label.text = "v%s" % UpdateManager.latest_version if not UpdateManager.latest_version.is_empty() else "—"
	status_label.text = UpdateManager.status_message
	if UpdateManager.status == UpdateManager.UpdateStatus.UPDATE_AVAILABLE:
		status_label.add_theme_color_override("font_color", Color("#7A3E18"))
	elif UpdateManager.status == UpdateManager.UpdateStatus.OFFLINE or UpdateManager.status == UpdateManager.UpdateStatus.ERROR or UpdateManager.status == UpdateManager.UpdateStatus.RATE_LIMITED:
		status_label.add_theme_color_override("font_color", Color("#9C2A24"))
	else:
		status_label.add_theme_color_override("font_color", Color("#1F5D6B"))

	var notes: String = UpdateManager.release_notes
	if notes.is_empty():
		notes_label.text = "Release notes appear here after a successful check."
	else:
		notes_label.text = notes.substr(0, 320) + ("..." if notes.length() > 320 else "")

	check_btn.disabled = (UpdateManager.status == UpdateManager.UpdateStatus.CHECKING)
	download_btn.disabled = not UpdateManager.has_update_available or UpdateManager.get_download_url().is_empty()


func _on_update_status_changed(_status: int, _msg: String) -> void:
	_sync_update_ui()


func _on_check_pressed() -> void:
	UpdateManager.check_for_updates()


func _on_download_pressed() -> void:
	var err: Error = UpdateManager.open_download()
	if err != OK:
		status_label.text = "Could not open download link."


func _on_close_pressed() -> void:
	AudioManager.play_ui_back()
	visible = false
	closed.emit()
