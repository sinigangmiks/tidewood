extends CanvasLayer

## Dedicated untinted HUD CanvasLayer for Tidewood v0.4.0.
## Crafted carved-wood/brass textured UI ONLY (zero flat brown StyleBoxFlat boxes).
## Floating M0-10 clock dial, compact UI-05 status bars, slim XP bar, UI-07 buffs,
## smart top-right resource strip (hides zero counts), single-row Build Dock,
## ornate UI-08 Boss Health Bar & Victory/Defeat ribbons, and Relic Upgrade modal.

signal build_mode_toggled(active: bool)
signal build_selection_changed(item_id: String, demolish_mode: bool)
signal debug_boss_requested
signal relic_selected(relic_id: String)
signal autopilot_toggled(flag_name: String)
signal waystone_travel_requested(tile: Vector2i, label: String)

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

const CAT_SHORT_LABELS: Dictionary = {
	"Walls & Gates": "Wall",
	"Floors": "Flr",
	"Stations": "Stn",
	"Defenses": "Def",
	"Farming & Traps": "Farm",
	"Comfort Decor": "Dec",
}

@onready var clock_hand: Line2D = $SafeArea/Root/TopLeftCluster/ClockCluster/DialWrap/ClockHand
@onready var time_label: Label = $SafeArea/Root/TopLeftCluster/ClockCluster/InfoVBox/TimeRow/TimeLabel
@onready var day_label: Label = $SafeArea/Root/TopLeftCluster/ClockCluster/InfoVBox/TimeRow/DayLabel
@onready var tide_icon: TextureRect = $SafeArea/Root/TopLeftCluster/ClockCluster/InfoVBox/IconsRow/TideIcon
@onready var weather_icon: TextureRect = $SafeArea/Root/TopLeftCluster/ClockCluster/InfoVBox/IconsRow/WeatherIcon
@onready var pips_row: HBoxContainer = $SafeArea/Root/TopLeftCluster/ClockCluster/InfoVBox/IconsRow/PipsFrame/PipsRow

@onready var hp_bar: TextureProgressBar = $SafeArea/Root/TopLeftCluster/BarsColumn/HPWrap/Bar
@onready var stamina_bar: TextureProgressBar = $SafeArea/Root/TopLeftCluster/BarsColumn/StaminaWrap/Bar
@onready var comfort_bar: TextureProgressBar = $SafeArea/Root/TopLeftCluster/BarsColumn/ComfortWrap/Bar
@onready var level_label: Label = $SafeArea/Root/TopLeftCluster/XPRow/LevelLabel
@onready var xp_bar: ProgressBar = $SafeArea/Root/TopLeftCluster/XPRow/XPWrap/XPBar

@onready var wet_badge: TextureRect = $SafeArea/Root/TopLeftCluster/StatusBuffsRow/WetBadge
@onready var warmth_badge: TextureRect = $SafeArea/Root/TopLeftCluster/StatusBuffsRow/WarmthBadge
@onready var enclosed_badge: TextureRect = $SafeArea/Root/TopLeftCluster/StatusBuffsRow/EnclosedBadge
@onready var well_rested_badge: TextureRect = $SafeArea/Root/TopLeftCluster/StatusBuffsRow/WellRestedBadge
@onready var crimson_badge: TextureRect = $SafeArea/Root/TopLeftCluster/StatusBuffsRow/CrimsonBadge

@onready var compass_pin: TextureRect = $SafeArea/Root/CompassWrap/HomePin
@onready var compass_dir_lbl: Label = $SafeArea/Root/CompassWrap/DirLabel

@onready var boss_bar_wrap: Control = $SafeArea/Root/BossBarWrap
@onready var boss_name_label: Label = $SafeArea/Root/BossBarWrap/BossName
@onready var boss_bar: TextureProgressBar = $SafeArea/Root/BossBarWrap/BossBar

@onready var resource_strip_panel: PanelContainer = $SafeArea/Root/TopRight/Row/ResourceStripBtn
@onready var wood_ic: TextureRect = $SafeArea/Root/TopRight/Row/ResourceStripBtn/HBox/WoodIc
@onready var wood_val: Label = $SafeArea/Root/TopRight/Row/ResourceStripBtn/HBox/WoodVal
@onready var stone_ic: TextureRect = $SafeArea/Root/TopRight/Row/ResourceStripBtn/HBox/StoneIc
@onready var stone_val: Label = $SafeArea/Root/TopRight/Row/ResourceStripBtn/HBox/StoneVal
@onready var berry_ic: TextureRect = $SafeArea/Root/TopRight/Row/ResourceStripBtn/HBox/BerryIc
@onready var berry_val: Label = $SafeArea/Root/TopRight/Row/ResourceStripBtn/HBox/BerryVal
@onready var ore_ic: TextureRect = $SafeArea/Root/TopRight/Row/ResourceStripBtn/HBox/OreIc
@onready var ore_val: Label = $SafeArea/Root/TopRight/Row/ResourceStripBtn/HBox/OreVal

@onready var menu_btn: TextureButton = $SafeArea/Root/TopRight/Row/MenuButton
@onready var dbg_toggle_btn: Button = $SafeArea/Root/TopRight/Row/DebugToggle
@onready var dbg_bar: HBoxContainer = $SafeArea/Root/TopRight/DebugBar
@onready var btn_1x: Button = $SafeArea/Root/TopRight/DebugBar/Btn1x
@onready var btn_20x: Button = $SafeArea/Root/TopRight/DebugBar/Btn20x
@onready var btn_rain: Button = $SafeArea/Root/TopRight/DebugBar/BtnRain
@onready var btn_dusk: Button = $SafeArea/Root/TopRight/DebugBar/BtnDusk
@onready var btn_night: Button = $SafeArea/Root/TopRight/DebugBar/BtnNight
@onready var btn_crimson: Button = $SafeArea/Root/TopRight/DebugBar/BtnCrimson
@onready var btn_boss: Button = $SafeArea/Root/TopRight/DebugBar/BtnBoss

@onready var btn_auto_fight: TextureButton = $SafeArea/Root/TopRight/AutopilotRow/BtnAutoFight
@onready var btn_auto_work: TextureButton = $SafeArea/Root/TopRight/AutopilotRow/BtnAutoWork
@onready var btn_auto_home: TextureButton = $SafeArea/Root/TopRight/AutopilotRow/BtnAutoHome
@onready var ollie_port: TextureRect = $SafeArea/Root/CompanionStrip/OlliePort
@onready var fenn_port: TextureRect = $SafeArea/Root/CompanionStrip/FennPort
@onready var chubby_port: TextureRect = $SafeArea/Root/CompanionStrip/ChubbyPort
@onready var wisp_port: TextureRect = $SafeArea/Root/CompanionStrip/WispPort

@onready var build_bar_panel: PanelContainer = $SafeArea/Root/BuildBarPanel
@onready var cat_tabs: HBoxContainer = $SafeArea/Root/BuildBarPanel/HBox/CatScroll
@onready var step_left_btn: Button = $SafeArea/Root/BuildBarPanel/HBox/StepLeftBtn
@onready var step_right_btn: Button = $SafeArea/Root/BuildBarPanel/HBox/StepRightBtn
@onready var items_scroll: ScrollContainer = $SafeArea/Root/BuildBarPanel/HBox/ItemsScroll
@onready var demo_btn: Button = $SafeArea/Root/BuildBarPanel/HBox/DemoBtn
@onready var close_build_btn: Button = $SafeArea/Root/BuildBarPanel/HBox/CloseBuildBtn
@onready var items_row: HBoxContainer = $SafeArea/Root/BuildBarPanel/HBox/ItemsScroll/ItemsRow

@onready var joystick: VirtualJoystick = $SafeArea/Root/VirtualJoystick
@onready var btn_attack: TextureButton = $SafeArea/Root/ActionCluster/AttackButton
@onready var btn_interact: TextureButton = $SafeArea/Root/ActionCluster/InteractButton
@onready var btn_build: TextureButton = $SafeArea/Root/ActionCluster/BuildButton
@onready var btn_rest: TextureButton = $SafeArea/Root/ActionCluster/RestButton
@onready var btn_bag: TextureButton = $SafeArea/Root/ActionCluster/BagButton
@onready var btn_map: TextureButton = $SafeArea/Root/ActionCluster/MapButton

@onready var toast_label: Label = $SafeArea/Root/ToastWrap/ToastLabel
@onready var banner_wrap: Control = $SafeArea/Root/BannerWrap
@onready var victory_tex: TextureRect = $SafeArea/Root/BannerWrap/VictoryTex
@onready var defeat_tex: TextureRect = $SafeArea/Root/BannerWrap/DefeatTex
@onready var banner_label: Label = $SafeArea/Root/BannerWrap/BannerLabel

@onready var inventory_modal: Control = $SafeArea/Root/InventoryModal
@onready var crafting_modal: Control = $SafeArea/Root/CraftingModal
@onready var relic_modal: Control = $SafeArea/Root/RelicUpgradeModal
@onready var trade_modal: Control = $SafeArea/Root/TradeModal
@onready var world_map_modal: Control = $SafeArea/Root/WorldMapModal

var _survivor: Node2D = null
var _hearth: Node2D = null
var _pip_rects: Array[TextureRect] = []
var _toast_timer: float = 0.0
var _banner_timer: float = 0.0

var _build_active: bool = false
var _build_cat: String = "Walls & Gates"
var _selected_build_id: String = "wall"
var _demolish_mode: bool = false
var _cat_buttons: Dictionary = {}

var _comfort_score: int = 25
var _is_enclosed: bool = false


func _ready() -> void:
	_style_hud()
	_setup_joystick_theme()
	_build_crimson_pips()
	_build_category_tabs()

	menu_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	)
	resource_strip_panel.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			AudioManager.play_ui_tap()
			open_inventory(false)
	)
	dbg_toggle_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		dbg_bar.visible = not dbg_bar.visible
	)
	_sync_debug_bar_visibility(GameConfig.show_debug_bar)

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
		show_toast("Jumped to 22:00 Night — swarms emerge!")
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
	btn_boss.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		debug_boss_requested.emit()
	)
	btn_auto_fight.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		autopilot_toggled.emit("fight")
	)
	btn_auto_work.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		autopilot_toggled.emit("work")
	)
	btn_auto_home.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		autopilot_toggled.emit("home")
	)
	step_left_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		items_scroll.scroll_horizontal = maxi(0, items_scroll.scroll_horizontal - 52)
	)
	step_right_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		items_scroll.scroll_horizontal += 52
	)

	demo_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		_demolish_mode = not _demolish_mode
		_rebuild_build_bar()
		build_selection_changed.emit(_selected_build_id, _demolish_mode)
	)
	close_build_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		set_build_mode(false)
	)

	btn_attack.pressed.connect(func() -> void: _forward_action("attack"))
	btn_interact.pressed.connect(func() -> void: _forward_action("interact"))
	btn_build.pressed.connect(func() -> void: _forward_action("build"))
	btn_rest.pressed.connect(func() -> void: _forward_action("rest"))
	btn_bag.pressed.connect(func() -> void: _forward_action("inventory"))
	btn_map.pressed.connect(func() -> void: _forward_action("map"))

	inventory_modal.connect("open_crafting_requested", func() -> void: open_crafting("Tools"))
	inventory_modal.connect("action_feedback", show_toast)
	crafting_modal.connect("open_inventory_requested", func() -> void: open_inventory(false))
	crafting_modal.connect("action_feedback", show_toast)
	relic_modal.connect("relic_chosen", func(rid: String) -> void:
		get_tree().paused = false
		relic_selected.emit(rid)
	)
	trade_modal.connect("action_feedback", show_toast)
	world_map_modal.connect("waystone_travel_requested", func(tile: Vector2i, label: String) -> void:
		waystone_travel_requested.emit(tile, label)
	)

	GameConfig.debug_bar_toggled.connect(_sync_debug_bar_visibility)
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
	_rebuild_build_bar()


func _exit_tree() -> void:
	if GameConfig.debug_bar_toggled.is_connected(_sync_debug_bar_visibility):
		GameConfig.debug_bar_toggled.disconnect(_sync_debug_bar_visibility)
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


func _sync_debug_bar_visibility(enabled: bool) -> void:
	dbg_toggle_btn.visible = enabled
	if not enabled:
		dbg_bar.visible = false


func _on_time_event_1(_v: int) -> void:
	_refresh_clock()


func _on_time_event_2(_h: int, _m: int) -> void:
	_refresh_clock()


func bind_world(survivor_node: Node2D, hearth_node: Node2D) -> void:
	_survivor = survivor_node
	_hearth = hearth_node


func set_comfort_state(score: int, enclosed: bool) -> void:
	_comfort_score = clampi(score, 0, 100)
	_is_enclosed = enclosed
	comfort_bar.value = float(_comfort_score)
	enclosed_badge.visible = _is_enclosed


func set_xp_state(xp_val: int, xp_next: int, level_val: int) -> void:
	level_label.text = "Lv%d" % level_val
	xp_bar.max_value = maxf(1.0, float(xp_next))
	xp_bar.value = clampf(float(xp_val), 0.0, float(xp_next))


func set_boss_state(visible_flag: bool, hp_val: float, max_hp_val: float, boss_name: String = "REEF LEVIATHAN") -> void:
	boss_bar_wrap.visible = visible_flag
	compass_dir_lbl.visible = not visible_flag
	if visible_flag:
		boss_name_label.text = boss_name
		boss_bar.max_value = maxf(1.0, max_hp_val)
		boss_bar.value = clampf(hp_val, 0.0, max_hp_val)


func show_banner(is_victory: bool, text: String, duration: float = 3.6) -> void:
	banner_wrap.visible = true
	victory_tex.visible = is_victory
	defeat_tex.visible = not is_victory
	banner_label.text = text
	banner_label.add_theme_color_override("font_color", TidewoodUITheme.COL_INK if is_victory else TidewoodUITheme.COL_GOLD)
	banner_label.add_theme_constant_override("outline_size", 0 if is_victory else 2)
	_banner_timer = duration


func open_relic_upgrade(choices: Array[Dictionary], level_num: int) -> void:
	inventory_modal.visible = false
	crafting_modal.visible = false
	trade_modal.visible = false
	world_map_modal.visible = false
	set_build_mode(false)
	relic_modal.call("open_choices", choices, level_num)


func open_trade_modal(trader_id: String = "merchant", tab: String = "buy") -> void:
	inventory_modal.visible = false
	crafting_modal.visible = false
	world_map_modal.visible = false
	set_build_mode(false)
	trade_modal.call("open_trader", trader_id, tab)


func open_world_map(player_tile: Vector2i, comp_positions: Array[Vector2] = []) -> void:
	inventory_modal.visible = false
	crafting_modal.visible = false
	trade_modal.visible = false
	set_build_mode(false)
	world_map_modal.call("open_map", player_tile, comp_positions)


func set_autopilot_ui(auto_fight: bool, auto_work: bool, auto_home: bool) -> void:
	btn_auto_fight.modulate = Color(1.22, 1.15, 0.72, 1.0) if auto_fight else Color(0.88, 0.84, 0.78, 0.82)
	btn_auto_work.modulate = Color(1.22, 1.15, 0.72, 1.0) if auto_work else Color(0.88, 0.84, 0.78, 0.82)
	btn_auto_home.modulate = Color(1.22, 1.15, 0.72, 1.0) if auto_home else Color(0.88, 0.84, 0.78, 0.82)


func update_companion_portraits(states: Dictionary) -> void:
	for pair in [["ollie", ollie_port], ["fenn", fenn_port], ["chubby", chubby_port], ["wisp", wisp_port]]:
		var cid: String = str(pair[0])
		var rect: TextureRect = pair[1] as TextureRect
		var lbl: String = str(states.get(cid, "Camp"))
		rect.tooltip_text = "%s: %s" % [cid.capitalize(), lbl]
		if lbl == "Alert!":
			rect.modulate = Color(1.3, 0.75, 0.7, 1.0)
		elif lbl == "Healing":
			rect.modulate = Color(0.75, 1.25, 1.0, 1.0)
		elif lbl == "Napping":
			rect.modulate = Color(0.82, 0.84, 0.96, 0.88)
		else:
			rect.modulate = Color.WHITE


func _player_tile() -> Vector2i:
	if _survivor == null:
		return ChunkManager.CAMP_HEARTH_TILE
	return Vector2i(int(floor(_survivor.global_position.x / 16.0)), int(floor(_survivor.global_position.y / 16.0)))


func open_inventory(show_crafted: bool = false) -> void:
	crafting_modal.visible = false
	trade_modal.visible = false
	world_map_modal.visible = false
	inventory_modal.call("open_modal", _player_tile(), show_crafted)


func open_crafting(pillar: String = "Tools") -> void:
	inventory_modal.visible = false
	trade_modal.visible = false
	world_map_modal.visible = false
	crafting_modal.call("open_modal", _player_tile(), pillar)


func is_modal_open() -> bool:
	return inventory_modal.visible or crafting_modal.visible or relic_modal.visible or trade_modal.visible or world_map_modal.visible


func toggle_build_mode() -> void:
	set_build_mode(not _build_active)


func set_build_mode(active: bool) -> void:
	_build_active = active
	build_bar_panel.visible = _build_active
	if _build_active:
		inventory_modal.visible = false
		crafting_modal.visible = false
		_rebuild_build_bar()
		build_selection_changed.emit(_selected_build_id, _demolish_mode)
	build_mode_toggled.emit(_build_active)


func is_build_mode_active() -> bool:
	return _build_active


func select_build_item(cat: String, item_id: String, demolish: bool = false) -> void:
	if BuildManager.CATEGORIES.has(cat):
		_build_cat = cat
	_selected_build_id = item_id
	_demolish_mode = demolish
	_rebuild_build_bar()
	build_selection_changed.emit(_selected_build_id, _demolish_mode)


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
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			banner_wrap.visible = false


func _style_hud() -> void:
	# Sleek single-row carved wood-brass Build Dock (zero flat brown box!)
	build_bar_panel.add_theme_stylebox_override("panel", TidewoodUITheme.make_strip_style(3.0, 2.0))
	set_autopilot_ui(false, false, false)

	# Floating outlined text next to M0-10 clock dial (zero box backdrop!)
	TidewoodUITheme.style_label(time_label, 8, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_label(day_label, 6, TidewoodUITheme.COL_CREAM, 2)
	TidewoodUITheme.style_label(level_label, 6, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_label(boss_name_label, 7, Color("#FFD2C8"), 2)
	TidewoodUITheme.style_label(banner_label, 14, TidewoodUITheme.COL_INK, 0)

	# Slim XP bar fill
	var xp_bg := StyleBoxFlat.new()
	xp_bg.bg_color = Color(0.08, 0.09, 0.12, 0.85)
	var xp_fg := StyleBoxFlat.new()
	xp_fg.bg_color = Color("#5FB7C4")
	xp_bar.add_theme_stylebox_override("background", xp_bg)
	xp_bar.add_theme_stylebox_override("fill", xp_fg)

	# Clean floating compass label (no heavy black rectangle!)
	TidewoodUITheme.style_label(compass_dir_lbl, 6, TidewoodUITheme.COL_GOLD, 2)

	for lbl in [wood_val, stone_val, berry_val, ore_val]:
		TidewoodUITheme.style_label(lbl, 6, TidewoodUITheme.COL_CREAM, 2)

	# Carved wood-brass top-right resource strip (auto-sizes to visible icons!)
	resource_strip_panel.add_theme_stylebox_override("panel", TidewoodUITheme.make_strip_style(6.0, 2.0))

	# Compact carved wood toast strip (auto-sizes to text!)
	TidewoodUITheme.style_label(toast_label, 6, TidewoodUITheme.COL_CREAM, 2)
	toast_label.add_theme_stylebox_override("normal", TidewoodUITheme.make_strip_style(10.0, 3.0))

	for b in [dbg_toggle_btn, btn_1x, btn_20x, btn_rain, btn_dusk, btn_night, btn_crimson, btn_boss]:
		TidewoodUITheme.style_small_button(b, TidewoodUITheme.COL_BRASS, false, 4.0, 1.0)
		b.add_theme_font_size_override("font_size", 5)
	TidewoodUITheme.style_mini_tab(step_left_btn, false, false)
	TidewoodUITheme.style_mini_tab(step_right_btn, false, false)
	step_left_btn.add_theme_font_size_override("font_size", 5)
	step_right_btn.add_theme_font_size_override("font_size", 5)
	TidewoodUITheme.style_mini_tab(close_build_btn, false, false)
	close_build_btn.add_theme_font_size_override("font_size", 5)


func _build_category_tabs() -> void:
	_cat_buttons.clear()
	for ch in cat_tabs.get_children():
		ch.queue_free()
	for cat in BuildManager.CATEGORIES:
		var btn := Button.new()
		btn.text = str(CAT_SHORT_LABELS.get(cat, cat))
		btn.custom_minimum_size = Vector2(18, 24)
		btn.add_theme_font_size_override("font_size", 5)
		var cap_cat: String = cat
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_tap()
			_build_cat = cap_cat
			_demolish_mode = false
			items_scroll.scroll_horizontal = 0
			var list: Array[Dictionary] = BuildManager.get_items_for_category(cap_cat)
			if not list.is_empty():
				_selected_build_id = str(list[0]["id"])
			_rebuild_build_bar()
			build_selection_changed.emit(_selected_build_id, _demolish_mode)
		)
		cat_tabs.add_child(btn)
		_cat_buttons[cat] = btn


func _rebuild_build_bar() -> void:
	for cat in BuildManager.CATEGORIES:
		if _cat_buttons.has(cat):
			var b: Button = _cat_buttons[cat] as Button
			var act: bool = (cat == _build_cat and not _demolish_mode)
			TidewoodUITheme.style_mini_tab(b, act, false)
			b.add_theme_font_size_override("font_size", 5)

	TidewoodUITheme.style_mini_tab(demo_btn, _demolish_mode, _demolish_mode)
	demo_btn.add_theme_font_size_override("font_size", 5)

	for ch in items_row.get_children():
		ch.queue_free()

	for item in BuildManager.get_items_for_category(_build_cat):
		var iid: String = str(item["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(24, 24)
		var is_sel: bool = (not _demolish_mode and iid == _selected_build_id)
		TidewoodUITheme.style_slot_button(btn, is_sel, false)
		btn.tooltip_text = str(item["name"])

		var ic := TextureRect.new()
		ic.texture = load(str(item["icon"])) as Texture2D
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.set_anchors_preset(Control.PRESET_FULL_RECT)
		ic.offset_left = 3
		ic.offset_top = 3
		ic.offset_right = -3
		ic.offset_bottom = -3
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(ic)

		var cap_id: String = iid
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_tap()
			_selected_build_id = cap_id
			_demolish_mode = false
			_rebuild_build_bar()
			build_selection_changed.emit(_selected_build_id, _demolish_mode)
		)
		items_row.add_child(btn)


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
	joystick.joystick_size = 50.0
	joystick.tip_size = 22.0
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
		gem.custom_minimum_size = Vector2(5, 7)
		gem.texture = TEX_GEM
		gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pips_row.add_child(gem)
		_pip_rects.append(gem)


func _refresh_inventory_chip() -> void:
	var w: int = SaveManager.get_item_count("driftwood") + SaveManager.get_item_count("redwood_log")
	var s: int = SaveManager.get_item_count("stone")
	var b: int = SaveManager.get_item_count("berries")
	var o: int = SaveManager.get_item_count("iron_ore")

	# Hide zero-count resources to keep the top-right strip crisp & uncluttered!
	var any_shown: bool = false
	for pair in [[wood_ic, wood_val, w], [stone_ic, stone_val, s], [berry_ic, berry_val, b], [ore_ic, ore_val, o]]:
		var show_item: bool = int(pair[2]) > 0
		(pair[0] as Control).visible = show_item
		(pair[1] as Control).visible = show_item
		(pair[1] as Label).text = str(int(pair[2]))
		if show_item:
			any_shown = true
	resource_strip_panel.visible = any_shown


func _refresh_clock() -> void:
	time_label.text = TimeManager.get_formatted_time()
	if TimeManager.crimson_tide_active:
		day_label.text = "D%d!" % TimeManager.day
		day_label.add_theme_color_override("font_color", Color("#FF9A92"))
	else:
		day_label.text = "D%d" % TimeManager.day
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

	hp_bar.value = SaveManager.player_hp
	stamina_bar.value = SaveManager.player_stamina
	comfort_bar.value = float(_comfort_score)

	wet_badge.visible = TimeManager.is_wet_weather()
	crimson_badge.visible = TimeManager.crimson_tide_active or TimeManager.is_crimson_tide_day()
	enclosed_badge.visible = _is_enclosed
	well_rested_badge.visible = SaveManager.well_rested_hours > 0

	if _survivor != null and _hearth != null:
		var dist: float = _survivor.global_position.distance_to(_hearth.global_position)
		warmth_badge.visible = dist <= 84.0
	else:
		warmth_badge.visible = false


func _update_compass() -> void:
	if _survivor == null or _hearth == null:
		return
	var delta_v: Vector2 = _hearth.global_position - _survivor.global_position
	var dist: float = delta_v.length()
	var norm_x: float = clampf(delta_v.x / 180.0, -1.0, 1.0)
	compass_pin.position.x = 66.0 + norm_x * 44.0 - 5.5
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
	TidewoodUITheme.style_small_button(btn_1x, TidewoodUITheme.COL_GOLD if TimeManager.time_scale <= 2.0 else TidewoodUITheme.COL_BRASS, TimeManager.time_scale <= 2.0, 4.0, 1.0)
	TidewoodUITheme.style_small_button(btn_20x, TidewoodUITheme.COL_GOLD if TimeManager.time_scale > 2.0 else TidewoodUITheme.COL_BRASS, TimeManager.time_scale > 2.0, 4.0, 1.0)
	btn_1x.add_theme_font_size_override("font_size", 5)
	btn_20x.add_theme_font_size_override("font_size", 5)


func _forward_action(action_name: String) -> void:
	AudioManager.play_ui_tap()
	if _survivor != null and _survivor.has_method("trigger_action"):
		_survivor.call("trigger_action", action_name)
