extends Control

## Settings modal featuring 4-bus Audio sliders and the manual GitHub Releases Updates panel.

signal closed

@onready var panel: PanelContainer = $CenterContainer/Panel
@onready var tab_audio_btn: Button = $CenterContainer/Panel/VBox/Header/TabAudioButton
@onready var tab_updates_btn: Button = $CenterContainer/Panel/VBox/Header/TabUpdatesButton
@onready var close_btn: TextureButton = $CenterContainer/Panel/VBox/Header/CloseButton

@onready var audio_section: VBoxContainer = $CenterContainer/Panel/VBox/Body/AudioSection
@onready var slider_master: HSlider = $CenterContainer/Panel/VBox/Body/AudioSection/MasterRow/Slider
@onready var slider_music: HSlider = $CenterContainer/Panel/VBox/Body/AudioSection/MusicRow/Slider
@onready var slider_ambience: HSlider = $CenterContainer/Panel/VBox/Body/AudioSection/AmbienceRow/Slider
@onready var slider_sfx: HSlider = $CenterContainer/Panel/VBox/Body/AudioSection/SFXRow/Slider
@onready var debug_bar_toggle: CheckButton = $CenterContainer/Panel/VBox/Body/AudioSection/DebugBarRow/Toggle

@onready var updates_section: VBoxContainer = $CenterContainer/Panel/VBox/Body/UpdatesSection
@onready var current_ver_label: Label = $CenterContainer/Panel/VBox/Body/UpdatesSection/VersionsGrid/CurrentVal
@onready var latest_ver_label: Label = $CenterContainer/Panel/VBox/Body/UpdatesSection/VersionsGrid/LatestVal
@onready var status_label: Label = $CenterContainer/Panel/VBox/Body/UpdatesSection/StatusLabel
@onready var notes_label: Label = $CenterContainer/Panel/VBox/Body/UpdatesSection/NotesScroll/NotesLabel
@onready var check_btn: Button = $CenterContainer/Panel/VBox/Body/UpdatesSection/ButtonsRow/CheckButton
@onready var download_btn: Button = $CenterContainer/Panel/VBox/Body/UpdatesSection/ButtonsRow/DownloadButton


func _ready() -> void:
	panel.add_theme_stylebox_override("panel", TidewoodUITheme.make_panel_style())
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

	slider_master.value_changed.connect(func(v: float) -> void: GameConfig.set_bus_volume_linear(&"Master", v))
	slider_music.value_changed.connect(func(v: float) -> void: GameConfig.set_bus_volume_linear(&"Music", v))
	slider_ambience.value_changed.connect(func(v: float) -> void: GameConfig.set_bus_volume_linear(&"Ambience", v))
	slider_sfx.value_changed.connect(func(v: float) -> void: GameConfig.set_bus_volume_linear(&"SFX", v))
	debug_bar_toggle.toggled.connect(func(on: bool) -> void:
		AudioManager.play_ui_tap()
		GameConfig.set_debug_bar_enabled(on)
	)

	check_btn.pressed.connect(_on_check_pressed)
	download_btn.pressed.connect(_on_download_pressed)

	UpdateManager.status_changed.connect(_on_update_status_changed)
	_show_tab(false)


func _exit_tree() -> void:
	if UpdateManager.status_changed.is_connected(_on_update_status_changed):
		UpdateManager.status_changed.disconnect(_on_update_status_changed)


func open_audio_tab() -> void:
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
	TidewoodUITheme.style_small_button(tab_audio_btn, TidewoodUITheme.COL_GOLD if not show_updates else TidewoodUITheme.COL_BRASS, not show_updates)
	TidewoodUITheme.style_small_button(tab_updates_btn, TidewoodUITheme.COL_GOLD if show_updates else TidewoodUITheme.COL_BRASS, show_updates)


func _style_controls() -> void:
	for lbl_node in find_children("*", "Label", true, false):
		var lbl: Label = lbl_node as Label
		if lbl != null:
			TidewoodUITheme.style_label(lbl, 8, TidewoodUITheme.COL_CREAM, 1)
	TidewoodUITheme.style_label(current_ver_label, 8, TidewoodUITheme.COL_GOLD, 1)
	TidewoodUITheme.style_label(latest_ver_label, 8, TidewoodUITheme.COL_SURF, 1)
	TidewoodUITheme.style_label(status_label, 7, TidewoodUITheme.COL_CREAM, 1)
	TidewoodUITheme.style_label(notes_label, 7, Color("#E1D5C0"), 1)
	TidewoodUITheme.style_small_button(check_btn, TidewoodUITheme.COL_SURF)
	TidewoodUITheme.style_small_button(download_btn, TidewoodUITheme.COL_GOLD)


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
		status_label.add_theme_color_override("font_color", TidewoodUITheme.COL_GOLD)
	elif UpdateManager.status == UpdateManager.UpdateStatus.OFFLINE or UpdateManager.status == UpdateManager.UpdateStatus.ERROR or UpdateManager.status == UpdateManager.UpdateStatus.RATE_LIMITED:
		status_label.add_theme_color_override("font_color", Color("#F29F3D"))
	else:
		status_label.add_theme_color_override("font_color", TidewoodUITheme.COL_SURF)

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
	AudioManager.play_ui_tap()
	visible = false
	closed.emit()
