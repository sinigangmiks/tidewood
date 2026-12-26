extends CanvasLayer

## Dedicated untinted HUD CanvasLayer for Tidewood v0.2.0 (Milestone 1).
## Wrapped in SafeAreaContainer for notched 16:9 / 19.5:9 / 20:9 phones.
## Includes compact M0-10 Clock, carved UI-05 bars, UI-07 status buff strip,
## resource counter chip, Compass Strip, built-in VirtualJoystick, touch buttons,
## and collapsible debug bar (1x, 20x, Rain, Dusk, Night, Crimson).

const TIDE_ICONS: Array[Texture2D] = [
	preload("res://assets/art_sliced/ui/m0_10/tide_0.png"),
	preload("res://assets/art_sliced/ui/m0_10/tide_1.png"),
	preload("res://assets/art_sliced/ui/m0_10/tide_2.png"),
	preload("res://assets/art_sliced/ui/m0_10/tide_3.png"),
]
const WEATHER_ICONS: Array[Texture2D] = [
	preload("res://assets/art_sliced/ui/m0_10/weather_0.png"),
	preload("res://assets/art_sliced/ui/m0_10/weather_1.png"),
	preload("res://assets/art_sliced/ui/m0_10/weather_2.png"),
	preload("res://assets/art_sliced/ui/m0_10/weather_3.png"),
]
const TEX_GEM: Texture2D = preload("res://assets/art_sliced/ui/m0_10/crimson_gem.png")
const TEX_JOY_RING: Texture2D = preload("res://assets/art_sliced/ui/m0_11/joystick_ring.png")
const TEX_JOY_KNOB: Texture2D = preload("res://assets/art_sliced/ui/m0_11/joystick_knob.png")

@onready var clock_panel: PanelContainer = $SafeArea/Root/TopLeftCluster/ClockCluster
@onready var clock_hand: Line2D = $SafeArea/Root/TopLeftCluster/ClockCluster/HBox/DialWrap/ClockHand
@onready var time_label: Label = $SafeArea/Root/TopLeftCluster/ClockCluster/HBox/InfoVBox/TimeLabel
@onready var day_label: Label = $SafeArea/Root/TopLeftCluster/ClockCluster/HBox/InfoVBox/DayLabel
@onready var tide_icon: TextureRect = $SafeArea/Root/TopLeftCluster/ClockCluster/HBox/InfoVBox/IconsRow/TideIcon
@onready var weather_icon: TextureRect = $SafeArea/Root/TopLeftCluster/ClockCluster/HBox/InfoVBox/IconsRow/WeatherIcon
@onready var pips_row: HBoxContainer = $SafeArea/Root/TopLeftCluster/ClockCluster/HBox/InfoVBox/PipsFrame/PipsRow

@onready var hp_bar: TextureProgressBar = $SafeArea/Root/TopLeftCluster/BarsColumn/HPWrap/Bar
@onready var stamina_bar: TextureProgressBar = $SafeArea/Root/TopLeftCluster/BarsColumn/StaminaWrap/Bar
@onready var comfort_bar: TextureProgressBar = $SafeArea/Root/TopLeftCluster/BarsColumn/ComfortWrap/Bar

@onready var wet_badge: TextureRect = $SafeArea/Root/TopLeftCluster/StatusBuffsRow/WetBadge
@onready var warmth_badge: TextureRect = $SafeArea/Root/TopLeftCluster/StatusBuffsRow/WarmthBadge
@onready var crimson_badge: TextureRect = $SafeArea/Root/TopLeftCluster/StatusBuffsRow/CrimsonBadge

@onready var compass_pin: TextureRect = $SafeArea/Root/CompassWrap/HomePin
@onready var compass_dir_lbl: Label = $SafeArea/Root/CompassWrap/DirLabel
@onready var resource_chip: Label = $SafeArea/Root/TopRight/Row/ResourceChip

@onready var menu_btn: TextureButton = $SafeArea/Root/TopRight/Row/MenuButton
@onready var dbg_toggle_btn: Button = $SafeArea/Root/TopRight/Row/DebugToggle
@onready var dbg_bar: HBoxContainer = $SafeArea/Root/TopRight/DebugBar
@onready var btn_1x: Button = $SafeArea/Root/TopRight/DebugBar/Btn1x
@onready var btn_20x: Button = $SafeArea/Root/TopRight/DebugBar/Btn20x
@onready var btn_rain: Button = $SafeArea/Root/TopRight/DebugBar/BtnRain
@onready var btn_dusk: Button = $SafeArea/Root/TopRight/DebugBar/BtnDusk
@onready var btn_night: Button = $SafeArea/Root/TopRight/DebugBar/BtnNight
@onready var btn_crimson: Button = $SafeArea/Root/TopRight/DebugBar/BtnCrimson

@onready var joystick: VirtualJoystick = $SafeArea/Root/VirtualJoystick
@onready var btn_attack: TextureButton = $SafeArea/Root/ActionCluster/AttackButton
@onready var btn_interact: TextureButton = $SafeArea/Root/ActionCluster/InteractButton
@onready var btn_build: TextureButton = $SafeArea/Root/ActionCluster/BuildButton
@onready var btn_rest: TextureButton = $SafeArea/Root/ActionCluster/RestButton
@onready var btn_bag: TextureButton = $SafeArea/Root/ActionCluster/BagButton
@onready var btn_map: TextureButton = $SafeArea/Root/ActionCluster/MapButton

@onready var toast_label: Label = $SafeArea/Root/ToastLabel

var _survivor: Node2D = null
var _hearth: Node2D = null
var _pip_rects: Array[TextureRect] = []
var _toast_timer: float = 0.0


func _ready() -> void:
	_style_hud()
	_setup_joystick_theme()
	_build_crimson_pips()

	menu_btn.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	)
	dbg_toggle_btn.pressed.connect(func() -> void:
		dbg_bar.visible = not dbg_bar.visible
	)

	btn_1x.pressed.connect(func() -> void:
		TimeManager.time_scale = 1.0
		_highlight_debug_buttons()
		show_toast("Clock speed: 1x (10 min/day)")
	)
	btn_20x.pressed.connect(func() -> void:
		TimeManager.time_scale = 20.0
		_highlight_debug_buttons()
		show_toast("Clock speed: 20x (30s/day)")
	)
	btn_rain.pressed.connect(func() -> void:
		var next_rain: bool = TimeManager.current_weather != TimeManager.WeatherState.RAIN
		TimeManager.set_weather(TimeManager.WeatherState.RAIN if next_rain else TimeManager.WeatherState.CLEAR)
		show_toast("Weather: Rain" if next_rain else "Weather: Clear")
	)
	btn_dusk.pressed.connect(func() -> void:
		TimeManager.jump_to(TimeManager.day, 17.75, false)
		show_toast("Jumped to 17:45 Dusk — lanterns lit!")
	)
	btn_night.pressed.connect(func() -> void:
		TimeManager.jump_to(TimeManager.day, 22.0, false)
		show_toast("Jumped to 22:00 Night")
	)
	btn_crimson.pressed.connect(func() -> void:
		var next_force: bool = not TimeManager.crimson_tide_active
		if next_force:
			TimeManager.jump_to(5, 22.0, true)
			show_toast("Crimson Tide storm active (Day 5 Night)")
		else:
			TimeManager.jump_to(1, 10.5, false)
			show_toast("Returned to Day 1 Morning")
	)

	btn_attack.pressed.connect(func() -> void: _forward_action("attack"))
	btn_interact.pressed.connect(func() -> void: _forward_action("interact"))
	btn_build.pressed.connect(func() -> void: _forward_action("build"))
	btn_rest.pressed.connect(func() -> void: _forward_action("rest"))
	btn_bag.pressed.connect(func() -> void: _forward_action("inventory"))
	btn_map.pressed.connect(func() -> void: _forward_action("map"))

	TimeManager.minute_changed.connect(_on_time_event_2)
	TimeManager.day_changed.connect(_on_time_event_1)
	TimeManager.tide_changed.connect(_on_time_event_1)
	TimeManager.weather_changed.connect(_on_time_event_1)
	TimeManager.crimson_tide_started.connect(_on_time_event_1)
	TimeManager.crimson_tide_ended.connect(_on_time_event_1)
	SaveManager.inventory_changed.connect(_refresh_inventory_chip)

	_refresh_clock()
	_refresh_inventory_chip()
	_highlight_debug_buttons()


func _exit_tree() -> void:
	if TimeManager.minute_changed.is_connected(_on_time_event_2):
		TimeManager.minute_changed.disconnect(_on_time_event_2)
	if TimeManager.day_changed.is_connected(_on_time_event_1):
		TimeManager.day_changed.disconnect(_on_time_event_1)
	if TimeManager.tide_changed.is_connected(_on_time_event_1):
		TimeManager.tide_changed.disconnect(_on_time_event_1)
	if TimeManager.weather_changed.is_connected(_on_time_event_1):
		TimeManager.weather_changed.disconnect(_on_time_event_1)
	if TimeManager.crimson_tide_started.is_connected(_on_time_event_1):
		TimeManager.crimson_tide_started.disconnect(_on_time_event_1)
	if TimeManager.crimson_tide_ended.is_connected(_on_time_event_1):
		TimeManager.crimson_tide_ended.disconnect(_on_time_event_1)
	if SaveManager.inventory_changed.is_connected(_refresh_inventory_chip):
		SaveManager.inventory_changed.disconnect(_refresh_inventory_chip)


func _on_time_event_1(_v: int) -> void:
	_refresh_clock()


func _on_time_event_2(_h: int, _m: int) -> void:
	_refresh_clock()


func bind_world(survivor_node: Node2D, hearth_node: Node2D) -> void:
	_survivor = survivor_node
	_hearth = hearth_node


func show_toast(msg: String) -> void:
	toast_label.text = msg
	toast_label.visible = true
	toast_label.modulate.a = 1.0
	_toast_timer = 2.6


func _process(delta: float) -> void:
	_refresh_clock()
	_update_compass()
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.6:
			toast_label.modulate.a = maxf(0.0, _toast_timer / 0.6)
		if _toast_timer <= 0.0:
			toast_label.visible = false


func _style_hud() -> void:
	var cp_sb: StyleBoxFlat = TidewoodUITheme.make_panel_style(Color(0.14, 0.09, 0.07, 0.88), TidewoodUITheme.COL_BRASS, 1, 4)
	cp_sb.content_margin_left = 4.0
	cp_sb.content_margin_right = 4.0
	cp_sb.content_margin_top = 3.0
	cp_sb.content_margin_bottom = 3.0
	clock_panel.add_theme_stylebox_override("panel", cp_sb)

	TidewoodUITheme.style_label(time_label, 8, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_label(day_label, 6, TidewoodUITheme.COL_CREAM, 2)
	TidewoodUITheme.style_label(compass_dir_lbl, 6, TidewoodUITheme.COL_GOLD, 2)
	var dir_bg := StyleBoxFlat.new()
	dir_bg.bg_color = Color(0.12, 0.08, 0.06, 0.72)
	dir_bg.set_corner_radius_all(2)
	dir_bg.content_margin_left = 3.0
	dir_bg.content_margin_right = 3.0
	compass_dir_lbl.add_theme_stylebox_override("normal", dir_bg)

	TidewoodUITheme.style_label(resource_chip, 6, TidewoodUITheme.COL_CREAM, 2)
	var rc_bg := StyleBoxFlat.new()
	rc_bg.bg_color = Color(0.14, 0.09, 0.07, 0.80)
	rc_bg.border_color = TidewoodUITheme.COL_BRASS
	rc_bg.set_border_width_all(1)
	rc_bg.set_corner_radius_all(3)
	rc_bg.content_margin_left = 4.0
	rc_bg.content_margin_right = 4.0
	rc_bg.content_margin_top = 2.0
	rc_bg.content_margin_bottom = 2.0
	resource_chip.add_theme_stylebox_override("normal", rc_bg)

	TidewoodUITheme.style_label(toast_label, 7, TidewoodUITheme.COL_CREAM, 2)
	toast_label.add_theme_stylebox_override("normal", TidewoodUITheme.make_panel_style(Color(0.12, 0.08, 0.06, 0.86), TidewoodUITheme.COL_BRASS, 1, 3))

	for b in [dbg_toggle_btn, btn_1x, btn_20x, btn_rain, btn_dusk, btn_night, btn_crimson]:
		TidewoodUITheme.style_small_button(b, TidewoodUITheme.COL_BRASS)
		b.add_theme_font_size_override("font_size", 6)
		b.add_theme_stylebox_override("normal", TidewoodUITheme.make_button_style(Color("#382119"), TidewoodUITheme.COL_BRASS, 4.0, 2.0))


func _setup_joystick_theme() -> void:
	var ring_sb := StyleBoxTexture.new()
	ring_sb.texture = TEX_JOY_RING
	var ring_pressed := StyleBoxTexture.new()
	ring_pressed.texture = TEX_JOY_RING
	ring_pressed.modulate_color = Color(1.12, 1.06, 0.94, 1.0)
	var knob_sb := StyleBoxTexture.new()
	knob_sb.texture = TEX_JOY_KNOB
	var knob_pressed := StyleBoxTexture.new()
	knob_pressed.texture = TEX_JOY_KNOB
	knob_pressed.modulate_color = Color(1.18, 1.1, 0.92, 1.0)

	joystick.add_theme_stylebox_override("normal_joystick", ring_sb)
	joystick.add_theme_stylebox_override("pressed_joystick", ring_pressed)
	joystick.add_theme_stylebox_override("normal_tip", knob_sb)
	joystick.add_theme_stylebox_override("pressed_tip", knob_pressed)
	joystick.joystick_mode = VirtualJoystick.JOYSTICK_FIXED
	joystick.visibility_mode = VirtualJoystick.VISIBILITY_ALWAYS
	joystick.joystick_size = 52.0
	joystick.tip_size = 24.0
	joystick.clampzone_ratio = 0.72
	joystick.deadzone_ratio = 0.14
	joystick.action_left = &"move_left"
	joystick.action_right = &"move_right"
	joystick.action_up = &"move_up"
	joystick.action_down = &"move_down"


func _build_crimson_pips() -> void:
	_pip_rects.clear()
	for child in pips_row.get_children():
		child.queue_free()
	for _i in range(TimeManager.CRIMSON_TIDE_INTERVAL):
		var gem := TextureRect.new()
		gem.custom_minimum_size = Vector2(6, 8)
		gem.texture = TEX_GEM
		gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pips_row.add_child(gem)
		_pip_rects.append(gem)


func _refresh_inventory_chip() -> void:
	var w: int = SaveManager.get_item_count("wood")
	var s: int = SaveManager.get_item_count("stone")
	var b: int = SaveManager.get_item_count("berries")
	var o: int = SaveManager.get_item_count("ore")
	if o > 0:
		resource_chip.text = "W:%d S:%d B:%d O:%d" % [w, s, b, o]
	else:
		resource_chip.text = "W:%d S:%d B:%d" % [w, s, b]


func _refresh_clock() -> void:
	time_label.text = TimeManager.get_formatted_time()
	if TimeManager.crimson_tide_active:
		day_label.text = "D%d CRIMSON" % TimeManager.day
		day_label.add_theme_color_override("font_color", Color("#FF9A92"))
	else:
		day_label.text = "D%d · %s" % [TimeManager.day, TimeManager.get_phase_name()]
		day_label.add_theme_color_override("font_color", TidewoodUITheme.COL_CREAM)

	clock_hand.rotation = (TimeManager.current_hour / 24.0) * TAU - PI
	tide_icon.texture = TIDE_ICONS[clampi(TimeManager.current_tide, 0, TIDE_ICONS.size() - 1)]
	weather_icon.texture = WEATHER_ICONS[clampi(TimeManager.current_weather, 0, WEATHER_ICONS.size() - 1)]

	var pips: int = TimeManager.get_crimson_tide_pips()
	for i in range(_pip_rects.size()):
		if i < pips:
			_pip_rects[i].modulate = Color(1.0, 0.45, 0.4, 1.0) if TimeManager.crimson_tide_active else Color.WHITE
		else:
			_pip_rects[i].modulate = Color(0.28, 0.22, 0.22, 0.45)

	# UI-07 status buffs/debuffs
	wet_badge.visible = TimeManager.is_wet_weather()
	crimson_badge.visible = TimeManager.crimson_tide_active or TimeManager.is_crimson_tide_day()

	if _survivor != null and _hearth != null:
		var dist: float = _survivor.global_position.distance_to(_hearth.global_position)
		comfort_bar.value = clampf(100.0 - maxf(0.0, dist - 40.0) * 0.32, 35.0, 100.0)
		warmth_badge.visible = dist <= 84.0
	else:
		warmth_badge.visible = false


func _update_compass() -> void:
	if _survivor == null or _hearth == null:
		return
	var delta_v: Vector2 = _hearth.global_position - _survivor.global_position
	var dist: float = delta_v.length()
	var norm_x: float = clampf(delta_v.x / 180.0, -1.0, 1.0)
	compass_pin.position.x = 72.0 + norm_x * 48.0 - 6.0
	if dist < 24.0:
		compass_dir_lbl.text = "HEARTH"
	else:
		var deg: float = rad_to_deg(delta_v.angle())
		if deg >= -45.0 and deg < 45.0:
			compass_dir_lbl.text = "E %dm" % int(round(dist / 16.0))
		elif deg >= 45.0 and deg < 135.0:
			compass_dir_lbl.text = "S %dm" % int(round(dist / 16.0))
		elif deg >= -135.0 and deg < -45.0:
			compass_dir_lbl.text = "N %dm" % int(round(dist / 16.0))
		else:
			compass_dir_lbl.text = "W %dm" % int(round(dist / 16.0))


func _highlight_debug_buttons() -> void:
	TidewoodUITheme.style_small_button(btn_1x, TidewoodUITheme.COL_GOLD if TimeManager.time_scale <= 2.0 else TidewoodUITheme.COL_BRASS, TimeManager.time_scale <= 2.0)
	TidewoodUITheme.style_small_button(btn_20x, TidewoodUITheme.COL_GOLD if TimeManager.time_scale > 2.0 else TidewoodUITheme.COL_BRASS, TimeManager.time_scale > 2.0)
	btn_1x.add_theme_font_size_override("font_size", 6)
	btn_20x.add_theme_font_size_override("font_size", 6)


func _forward_action(action_name: String) -> void:
	if _survivor != null and _survivor.has_method("trigger_action"):
		_survivor.call("trigger_action", action_name)
