extends CanvasLayer

## Target-Look Minimalist HUD for Tidewood v1.0.0 (UI-16 + UI-13 + UI-14 + UI-17).
## Zero clutter, razor-sharp Nearest pixel filtering:
## - Top-Left: UI-16 hero portrait ring + HP crimson / XP cyan bars + 3 tiny pet rings
## - Top-Right: ONLY Compass (Map) & Sun/Moon Dial (Menu/Time) + subtle clock label
## - Bottom-Left: Dynamic VirtualJoystick (hidden when idle!)
## - Bottom-Center: UI-16 Docked Half-Wheel Hub + UI-14 4-Quadrant Quick-Action Radial Wheel

signal build_mode_toggled(active: bool)
signal build_selection_changed(item_id: String, demolish_mode: bool)
signal debug_boss_requested
signal relic_selected(relic_id: String)
signal autopilot_toggled(flag_name: String)
signal waystone_travel_requested(tile: Vector2i, label: String)
signal hero_skill_requested
signal whistle_pets_requested
signal enter_homestead_requested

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

@onready var hero_portrait: TextureRect = $SafeArea/Root/TopLeftCluster/HeroBarWrap/HeroPortrait
@onready var hp_bar: TextureProgressBar = $SafeArea/Root/TopLeftCluster/HeroBarWrap/HPBar
@onready var xp_bar: TextureProgressBar = $SafeArea/Root/TopLeftCluster/HeroBarWrap/XPBar
@onready var ollie_port: TextureRect = $SafeArea/Root/TopLeftCluster/PetsRow/OllieWrap/OlliePort
@onready var fenn_port: TextureRect = $SafeArea/Root/TopLeftCluster/PetsRow/FennWrap/FennPort
@onready var chubby_port: TextureRect = $SafeArea/Root/TopLeftCluster/PetsRow/ChubbyWrap/ChubbyPort

@onready var compass_btn: TextureButton = $SafeArea/Root/TopRightMedallions/Row/CompassBtn
@onready var daynight_btn: TextureButton = $SafeArea/Root/TopRightMedallions/Row/DayNightBtn
@onready var clock_label: Label = $SafeArea/Root/TopRightMedallions/ClockLabel

@onready var boss_bar_wrap: Control = $SafeArea/Root/BossBarWrap
@onready var boss_name_label: Label = $SafeArea/Root/BossBarWrap/BossName
@onready var boss_bar: TextureProgressBar = $SafeArea/Root/BossBarWrap/BossBar

@onready var joystick: VirtualJoystick = $SafeArea/Root/VirtualJoystick
@onready var slot_skill: TextureButton = $SafeArea/Root/QuickDock/SlotSkill
@onready var slot_potion: TextureButton = $SafeArea/Root/QuickDock/SlotPotion
@onready var btn_attack: TextureButton = $SafeArea/Root/QuickDock/BtnAttack
@onready var btn_interact: TextureButton = $SafeArea/Root/QuickDock/BtnInteract
@onready var btn_build: TextureButton = $SafeArea/Root/QuickDock/BtnBuild
@onready var btn_radial: TextureButton = $SafeArea/Root/QuickDock/BtnRadial
@onready var slot_bag: TextureButton = $SafeArea/Root/QuickDock/SlotBag
@onready var slot_rest: TextureButton = $SafeArea/Root/QuickDock/SlotRest

@onready var build_bar_panel: PanelContainer = $SafeArea/Root/BuildBarPanel
@onready var cat_tabs: HBoxContainer = $SafeArea/Root/BuildBarPanel/HBox/CatScroll
@onready var step_left_btn: Button = $SafeArea/Root/BuildBarPanel/HBox/StepLeftBtn
@onready var step_right_btn: Button = $SafeArea/Root/BuildBarPanel/HBox/StepRightBtn
@onready var items_scroll: ScrollContainer = $SafeArea/Root/BuildBarPanel/HBox/ItemsScroll
@onready var demo_btn: Button = $SafeArea/Root/BuildBarPanel/HBox/DemoBtn
@onready var close_build_btn: Button = $SafeArea/Root/BuildBarPanel/HBox/CloseBuildBtn
@onready var items_row: HBoxContainer = $SafeArea/Root/BuildBarPanel/HBox/ItemsScroll/ItemsRow

@onready var radial_overlay: Control = $SafeArea/Root/RadialOverlay
@onready var rad_autopilot: Button = $SafeArea/Root/RadialOverlay/WheelWrap/RadAutopilot
@onready var rad_whistle: Button = $SafeArea/Root/RadialOverlay/WheelWrap/RadWhistle
@onready var rad_almanac: Button = $SafeArea/Root/RadialOverlay/WheelWrap/RadAlmanac
@onready var rad_home: Button = $SafeArea/Root/RadialOverlay/WheelWrap/RadHome
@onready var rad_close: TextureButton = $SafeArea/Root/RadialOverlay/WheelWrap/RadClose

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
@onready var almanac_modal: Control = $SafeArea/Root/AlmanacModal
@onready var homestead_interior: Control = $HomesteadInterior
@onready var victory_screen: Control = $VictoryScreen

var _survivor: Node2D = null
var _hearth: Node2D = null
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
	_setup_dynamic_joystick()
	_build_category_tabs()
	_sync_hero_icons()

	compass_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		_forward_action("map")
	)
	daynight_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	)

	btn_attack.pressed.connect(func() -> void: _forward_action("attack"))
	btn_interact.pressed.connect(func() -> void: _forward_action("interact"))
	btn_build.pressed.connect(func() -> void: _forward_action("build"))
	slot_bag.pressed.connect(func() -> void: _forward_action("inventory"))
	slot_rest.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		enter_homestead_requested.emit()
	)
	slot_skill.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		hero_skill_requested.emit()
	)
	slot_potion.pressed.connect(func() -> void:
		var res: Dictionary = RecipeCatalog.use_consumable("healing_tonic")
		if not bool(res["ok"]):
			res = RecipeCatalog.use_consumable("berries")
		if bool(res["ok"]):
			AudioManager.play_sfx("drink", -9.0)
			show_toast("Healed +%d HP!" % int(res["hp"]))
		else:
			show_toast("No potion or berries!")
	)
	btn_radial.pressed.connect(func() -> void:
		AudioManager.play_radial_hover()
		radial_overlay.visible = not radial_overlay.visible
	)

	rad_autopilot.pressed.connect(func() -> void:
		radial_overlay.visible = false
		autopilot_toggled.emit("work")
	)
	rad_whistle.pressed.connect(func() -> void:
		radial_overlay.visible = false
		AudioManager.play_pet_whistle()
		whistle_pets_requested.emit()
	)
	rad_almanac.pressed.connect(func() -> void:
		radial_overlay.visible = false
		open_almanac("trophies")
	)
	rad_home.pressed.connect(func() -> void:
		radial_overlay.visible = false
		enter_homestead_requested.emit()
	)
	rad_close.pressed.connect(func() -> void:
		radial_overlay.visible = false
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
		AudioManager.play_ui_back()
		set_build_mode(false)
	)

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
	almanac_modal.connect("whistle_pets_requested", func() -> void: whistle_pets_requested.emit())
	GameConfig.hero_changed.connect(func(_i: int) -> void: _sync_hero_icons())
	SaveManager.victory_achieved.connect(func() -> void: open_victory())

	_refresh_clock()
	_rebuild_build_bar()


func _sync_hero_icons() -> void:
	hero_portrait.texture = load(GameConfig.get_hero_portrait_path()) as Texture2D
	slot_skill.texture_normal = load(GameConfig.get_hero_emblem_path()) as Texture2D
	slot_skill.tooltip_text = str(GameConfig.get_active_hero()["skill_name"])


func bind_world(survivor_node: Node2D, hearth_node: Node2D) -> void:
	_survivor = survivor_node
	_hearth = hearth_node


func set_comfort_state(score: int, enclosed: bool) -> void:
	_comfort_score = clampi(score, 0, 100)
	_is_enclosed = enclosed


func set_xp_state(xp_val: int, xp_next: int, _level_val: int) -> void:
	xp_bar.max_value = maxf(1.0, float(xp_next))
	xp_bar.value = clampf(float(xp_val), 0.0, float(xp_next))


func set_boss_state(visible_flag: bool, hp_val: float, max_hp_val: float, boss_name: String = "REEF LEVIATHAN") -> void:
	boss_bar_wrap.visible = visible_flag
	if visible_flag:
		boss_name_label.text = boss_name
		boss_bar.max_value = maxf(1.0, max_hp_val)
		boss_bar.value = clampf(hp_val, 0.0, max_hp_val)


func set_autopilot_ui(_auto_fight: bool, _auto_work: bool, _auto_home: bool) -> void:
	pass


func set_radial_open(open_flag: bool) -> void:
	radial_overlay.visible = open_flag
	if open_flag:
		toast_label.visible = false


func update_companion_portraits(states: Dictionary) -> void:
	for pair in [["ollie", ollie_port], ["fenn", fenn_port], ["chubby", chubby_port]]:
		var cid: String = str(pair[0])
		var rect: TextureRect = pair[1] as TextureRect
		var lbl: String = str(states.get(cid, "Camp"))
		rect.tooltip_text = "%s: %s" % [cid.capitalize(), lbl]
		if lbl == "Alert!":
			rect.modulate = Color(1.3, 0.72, 0.68, 1.0)
		elif lbl == "Napping":
			rect.modulate = Color(0.82, 0.86, 0.96, 0.88)
		else:
			rect.modulate = Color.WHITE


func show_banner(is_victory: bool, text: String, duration: float = 3.2) -> void:
	banner_wrap.visible = true
	victory_tex.visible = is_victory
	defeat_tex.visible = not is_victory
	banner_label.text = text
	banner_label.add_theme_color_override("font_color", TidewoodUITheme.COL_INK if is_victory else TidewoodUITheme.COL_GOLD)
	banner_label.add_theme_constant_override("outline_size", 0 if is_victory else 2)
	_banner_timer = duration


func open_relic_upgrade(choices: Array[Dictionary], level_num: int) -> void:
	_close_all_modals()
	set_build_mode(false)
	relic_modal.call("open_choices", choices, level_num)


func open_trade_modal(trader_id: String = "merchant", tab: String = "buy") -> void:
	_close_all_modals()
	set_build_mode(false)
	trade_modal.call("open_trader", trader_id, tab)


func open_world_map(player_tile: Vector2i, comp_positions: Array[Vector2] = []) -> void:
	_close_all_modals()
	set_build_mode(false)
	world_map_modal.call("open_map", player_tile, comp_positions)


func open_almanac(tab: String = "trophies") -> void:
	_close_all_modals()
	set_build_mode(false)
	almanac_modal.call("open_almanac", tab)


func open_homestead_interior() -> void:
	_close_all_modals()
	set_build_mode(false)
	homestead_interior.call("open_interior")


func open_victory() -> void:
	_close_all_modals()
	set_build_mode(false)
	victory_screen.call("open_victory")


func open_inventory(show_crafted: bool = false) -> void:
	_close_all_modals()
	inventory_modal.call("open_modal", _player_tile(), show_crafted)


func open_crafting(pillar: String = "Tools") -> void:
	_close_all_modals()
	crafting_modal.call("open_modal", _player_tile(), pillar)


func _close_all_modals() -> void:
	inventory_modal.visible = false
	crafting_modal.visible = false
	trade_modal.visible = false
	world_map_modal.visible = false
	almanac_modal.visible = false
	homestead_interior.visible = false
	radial_overlay.visible = false
	boss_bar_wrap.visible = false
	toast_label.visible = false


func is_modal_open() -> bool:
	return inventory_modal.visible or crafting_modal.visible or relic_modal.visible or trade_modal.visible or world_map_modal.visible or almanac_modal.visible or homestead_interior.visible or victory_screen.visible or radial_overlay.visible


func toggle_build_mode() -> void:
	set_build_mode(not _build_active)


func set_build_mode(active: bool) -> void:
	_build_active = active
	build_bar_panel.visible = _build_active
	if _build_active:
		_close_all_modals()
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
	if is_modal_open() or boss_bar_wrap.visible:
		return
	toast_label.text = msg
	toast_label.visible = true
	toast_label.modulate.a = 1.0
	_toast_timer = 2.5


func _player_tile() -> Vector2i:
	if _survivor == null:
		return ChunkManager.CAMP_HEARTH_TILE
	return Vector2i(int(floor(_survivor.global_position.x / 16.0)), int(floor(_survivor.global_position.y / 16.0)))


func _process(delta: float) -> void:
	_refresh_clock()
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.55:
			toast_label.modulate.a = maxf(0.0, _toast_timer / 0.55)
		if _toast_timer <= 0.0:
			toast_label.visible = false
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			banner_wrap.visible = false


func _refresh_clock() -> void:
	hp_bar.value = SaveManager.player_hp
	clock_label.text = "D%d · %s" % [TimeManager.day, TimeManager.get_formatted_time()]
	if TimeManager.crimson_tide_active or TimeManager.is_crimson_tide_day():
		daynight_btn.modulate = Color(1.28, 0.78, 0.78, 1.0)
	else:
		daynight_btn.modulate = Color.WHITE


func _style_hud() -> void:
	build_bar_panel.add_theme_stylebox_override("panel", TidewoodUITheme.make_strip_style(3.0, 2.0))
	TidewoodUITheme.style_label(clock_label, 6, TidewoodUITheme.COL_CREAM, 2)
	TidewoodUITheme.style_label(boss_name_label, 7, Color("#FFD2C8"), 2)
	TidewoodUITheme.style_label(banner_label, 14, TidewoodUITheme.COL_INK, 0)
	TidewoodUITheme.style_label(toast_label, 6, TidewoodUITheme.COL_GOLD, 2)
	toast_label.add_theme_stylebox_override("normal", TidewoodUITheme.make_toast_style(26.0, 4.0))

	for b in [rad_autopilot, rad_whistle, rad_almanac, rad_home]:
		b.flat = true
		b.add_theme_font_size_override("font_size", 6)
		b.add_theme_color_override("font_color", TidewoodUITheme.COL_GOLD)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_outline_color", TidewoodUITheme.COL_INK)
		b.add_theme_constant_override("outline_size", 2)
	TidewoodUITheme.style_brass_close_btn(rad_close)

	TidewoodUITheme.style_mini_tab(step_left_btn, false, false)
	TidewoodUITheme.style_mini_tab(step_right_btn, false, false)
	TidewoodUITheme.style_mini_tab(close_build_btn, false, false)
	for b in [step_left_btn, step_right_btn, close_build_btn]:
		b.add_theme_font_size_override("font_size", 5)


func _setup_dynamic_joystick() -> void:
	var ring_sb := StyleBoxTexture.new()
	ring_sb.texture = TEX_JOY_RING
	var knob_sb := StyleBoxTexture.new()
	knob_sb.texture = TEX_JOY_KNOB
	joystick.add_theme_stylebox_override("normal_joystick", ring_sb)
	joystick.add_theme_stylebox_override("pressed_joystick", ring_sb)
	joystick.add_theme_stylebox_override("normal_tip", knob_sb)
	joystick.add_theme_stylebox_override("pressed_tip", knob_sb)
	# Hidden when idle so beach & forest stay unobstructed!
	joystick.joystick_mode = VirtualJoystick.JOYSTICK_DYNAMIC
	joystick.visibility_mode = VirtualJoystick.VISIBILITY_WHEN_TOUCHED
	joystick.joystick_size = 52.0
	joystick.tip_size = 22.0
	joystick.clampzone_ratio = 0.72
	joystick.deadzone_ratio = 0.14
	joystick.action_left = &"move_left"
	joystick.action_right = &"move_right"
	joystick.action_up = &"move_up"
	joystick.action_down = &"move_down"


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
		TidewoodUITheme.style_slot_button(btn, (not _demolish_mode and iid == _selected_build_id), false)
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


func _forward_action(action_name: String) -> void:
	AudioManager.play_ui_tap()
	if _survivor != null and _survivor.has_method("trigger_action"):
		_survivor.call("trigger_action", action_name)
