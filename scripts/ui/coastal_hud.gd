extends CanvasLayer

## Dedicated untinted HUD CanvasLayer for Tidewood Milestone 0.
## Includes M0-10 Clock Dial + 5-pip Crimson Tide bar + Tide/Weather icons,
## UI-05 HP/Stamina/Comfort bars, Compass Strip pointing to the Hearth,
## Godot 4.8 built-in VirtualJoystick (bottom-left), Touch Action Buttons (bottom-right),
## and collapsible corner debug bar (1x, 20x, Dusk, Night, Crimson Tide).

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

@onready var clock_panel: PanelContainer = $Root/ClockCluster
@onready var clock_hand: Line2D = $Root/ClockCluster/HBox/DialWrap/ClockHand
@onready var time_label: Label = $Root/ClockCluster/HBox/InfoVBox/TimeLabel
@onready var day_label: Label = $Root/ClockCluster/HBox/InfoVBox/DayLabel
@onready var tide_icon: TextureRect = $Root/ClockCluster/HBox/InfoVBox/IconsRow/TideIcon
@onready var weather_icon: TextureRect = $Root/ClockCluster/HBox/InfoVBox/IconsRow/WeatherIcon
@onready var pips_row: HBoxContainer = $Root/ClockCluster/HBox/InfoVBox/PipsFrame/PipsRow

@onready var hp_bar: TextureProgressBar = $Root/BarsColumn/HPWrap/Bar
@onready var stamina_bar: TextureProgressBar = $Root/BarsColumn/StaminaWrap/Bar
@onready var comfort_bar: TextureProgressBar = $Root/BarsColumn/ComfortWrap/Bar

@onready var compass_pin: TextureRect = $Root/CompassWrap/HomePin
@onready var compass_dir_lbl: Label = $Root/CompassWrap/DirLabel

@onready var menu_btn: TextureButton = $Root/TopRight/Row/MenuButton
@onready var dbg_toggle_btn: Button = $Root/TopRight/Row/DebugToggle
@onready var dbg_bar: HBoxContainer = $Root/TopRight/DebugBar
@onready var btn_1x: Button = $Root/TopRight/DebugBar/Btn1x
@onready var btn_20x: Button = $Root/TopRight/DebugBar/Btn20x
@onready var btn_dusk: Button = $Root/TopRight/DebugBar/BtnDusk
@onready var btn_night: Button = $Root/TopRight/DebugBar/BtnNight
@onready var btn_crimson: Button = $Root/TopRight/DebugBar/BtnCrimson

@onready var joystick: VirtualJoystick = $Root/VirtualJoystick
@onready var btn_attack: TextureButton = $Root/ActionCluster/AttackButton
@onready var btn_interact: TextureButton = $Root/ActionCluster/InteractButton
@onready var btn_build: TextureButton = $Root/ActionCluster/BuildButton
@onready var btn_rest: TextureButton = $Root/ActionCluster/RestButton
@onready var btn_bag: TextureButton = $Root/ActionCluster/BagButton
@onready var btn_map: TextureButton = $Root/ActionCluster/MapButton

@onready var toast_label: Label = $Root/ToastLabel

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
	btn_dusk.pressed.connect(func() -> void:
		TimeManager.jump_to(TimeManager.day, 17.5, false)
		show_toast("Jumped to 17:30 Dusk — lanterns lit!")
	)
	btn_night.pressed.connect(func() -> void:
		TimeManager.jump_to(TimeManager.day, 21.5, false)
		show_toast("Jumped to 21:30 Night")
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

	_refresh_clock()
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
	clock_panel.add_theme_stylebox_override("panel", TidewoodUITheme.make_panel_style(Color(0.15, 0.09, 0.07, 0.88), TidewoodUITheme.COL_BRASS, 1, 4))
	var cp_sb: StyleBoxFlat = clock_panel.get_theme_stylebox("panel") as StyleBoxFlat
	cp_sb.content_margin_left = 5.0
	cp_sb.content_margin_right = 5.0
	cp_sb.content_margin_top = 4.0
	cp_sb.content_margin_bottom = 4.0
	TidewoodUITheme.style_label(time_label, 9, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_label(day_label, 7, TidewoodUITheme.COL_CREAM, 2)
	TidewoodUITheme.style_label(compass_dir_lbl, 6, TidewoodUITheme.COL_GOLD, 2)
	var dir_bg := StyleBoxFlat.new()
	dir_bg.bg_color = Color(0.12, 0.08, 0.06, 0.72)
	dir_bg.set_corner_radius_all(2)
	dir_bg.content_margin_left = 3.0
	dir_bg.content_margin_right = 3.0
	compass_dir_lbl.add_theme_stylebox_override("normal", dir_bg)
	TidewoodUITheme.style_label(toast_label, 8, TidewoodUITheme.COL_CREAM, 2)
	toast_label.add_theme_stylebox_override("normal", TidewoodUITheme.make_panel_style(Color(0.12, 0.08, 0.06, 0.84), TidewoodUITheme.COL_BRASS, 1, 3))

	for b in [dbg_toggle_btn, btn_1x, btn_20x, btn_dusk, btn_night, btn_crimson]:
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
	joystick.joystick_size = 54.0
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
		gem.custom_minimum_size = Vector2(7, 10)
		gem.texture = TEX_GEM
		gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pips_row.add_child(gem)
		_pip_rects.append(gem)


func _refresh_clock() -> void:
	time_label.text = TimeManager.get_formatted_time()
	if TimeManager.crimson_tide_active:
		day_label.text = "D%d CRIMSON" % TimeManager.day
		day_label.add_theme_color_override("font_color", Color("#FF8A7A"))
	else:
		day_label.text = "Day %d · %s" % [TimeManager.day, TimeManager.get_phase_name()]
		day_label.add_theme_color_override("font_color", TidewoodUITheme.COL_CREAM)

	# Rotate brass clock hand (12:00 Noon straight up = 0 rad, 00:00 Midnight straight down = PI)
	var angle: float = (TimeManager.current_hour / 24.0) * TAU - PI
	clock_hand.rotation = angle

	tide_icon.texture = TIDE_ICONS[clampi(TimeManager.current_tide, 0, TIDE_ICONS.size() - 1)]
	weather_icon.texture = WEATHER_ICONS[clampi(TimeManager.current_weather, 0, WEATHER_ICONS.size() - 1)]

	var pips: int = TimeManager.get_crimson_tide_pips()
	for i in range(_pip_rects.size()):
		if i < pips:
			_pip_rects[i].modulate = Color(1.0, 0.4, 0.35, 1.0) if TimeManager.crimson_tide_active else Color.WHITE
		else:
			_pip_rects[i].modulate = Color(0.28, 0.22, 0.22, 0.45)

	# Cozy hearth warmth drives Comfort indicator subtly in M0
	if _survivor != null and _hearth != null:
		var dist: float = _survivor.global_position.distance_to(_hearth.global_position)
		comfort_bar.value = clampf(100.0 - maxf(0.0, dist - 40.0) * 0.32, 35.0, 100.0)


func _update_compass() -> void:
	if _survivor == null or _hearth == null:
		return
	var delta_v: Vector2 = _hearth.global_position - _survivor.global_position
	var dist: float = delta_v.length()
	var norm_x: float = clampf(delta_v.x / 180.0, -1.0, 1.0)
	# Compass strip interior spans x = 18..134 inside 152px wide CompassWrap
	compass_pin.position.x = 76.0 + norm_x * 52.0 - 6.0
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
