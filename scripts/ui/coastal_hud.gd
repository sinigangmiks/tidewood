extends CanvasLayer

## Target-Look Minimalist HUD for Tidewood v1.1.0 (UI-16 + UI-13 + UI-14 + UI-17).
## Features:
## - Clean two-step mobile Build Mode (hides combat HUD, 4 pills + Done, blueprint drawer + Place/Cancel)
## - process_mode = PROCESS_MODE_ALWAYS so X/close buttons always respond even while paused
## - Lv1 badge beside cyan XP bar, crisp red border ring on threatened pets (no pink fill)
## - Icon + 1-word labels inside UI-14 radial wedges, zero-clip ToastBanner

signal build_mode_toggled(active: bool)
signal build_selection_changed(item_id: String, demolish_mode: bool)
signal build_confirm_requested
signal build_cancel_requested
signal debug_boss_requested
signal relic_selected(relic_id: String)
signal autopilot_toggled(flag_name: String)
signal waystone_travel_requested(tile: Vector2i, label: String)
signal hero_skill_requested
signal whistle_pets_requested
signal enter_homestead_requested

const TEX_JOY_RING: Texture2D = preload("res://assets/art_sliced/ui/m0_11/joystick_ring.png")
const TEX_JOY_KNOB: Texture2D = preload("res://assets/art_sliced/ui/m0_11/joystick_knob.png")

@onready var top_left_cluster: Control = $SafeArea/Root/TopLeftCluster
@onready var top_right_medallions: Control = $SafeArea/Root/TopRightMedallions
@onready var hero_portrait: TextureRect = $SafeArea/Root/TopLeftCluster/HeroBarWrap/HeroPortrait
@onready var hp_bar: TextureProgressBar = $SafeArea/Root/TopLeftCluster/HeroBarWrap/HPBar
@onready var xp_bar: TextureProgressBar = $SafeArea/Root/TopLeftCluster/HeroBarWrap/XPBar
@onready var level_label: Label = $SafeArea/Root/TopLeftCluster/HeroBarWrap/LevelLabel
@onready var ollie_port: TextureRect = $SafeArea/Root/TopLeftCluster/PetsRow/OllieWrap/OlliePort
@onready var ollie_alert: Panel = $SafeArea/Root/TopLeftCluster/PetsRow/OllieWrap/AlertRing
@onready var fenn_port: TextureRect = $SafeArea/Root/TopLeftCluster/PetsRow/FennWrap/FennPort
@onready var fenn_alert: Panel = $SafeArea/Root/TopLeftCluster/PetsRow/FennWrap/AlertRing
@onready var chubby_port: TextureRect = $SafeArea/Root/TopLeftCluster/PetsRow/ChubbyWrap/ChubbyPort
@onready var chubby_alert: Panel = $SafeArea/Root/TopLeftCluster/PetsRow/ChubbyWrap/AlertRing

@onready var compass_btn: TextureButton = $SafeArea/Root/TopRightMedallions/Row/CompassBtn
@onready var daynight_btn: TextureButton = $SafeArea/Root/TopRightMedallions/Row/DayNightBtn
@onready var clock_label: Label = $SafeArea/Root/TopRightMedallions/ClockLabel

@onready var boss_bar_wrap: Control = $SafeArea/Root/BossBarWrap
@onready var boss_name_label: Label = $SafeArea/Root/BossBarWrap/BossName
@onready var boss_bar: TextureProgressBar = $SafeArea/Root/BossBarWrap/BossBar
@onready var secondary_boss_pill: Label = $SafeArea/Root/BossBarWrap/SecondaryBossPill

@onready var joystick: VirtualJoystick = $SafeArea/Root/VirtualJoystick
@onready var quick_dock: Control = $SafeArea/Root/QuickDock
@onready var slot_skill: TextureButton = $SafeArea/Root/QuickDock/SlotSkill
@onready var slot_potion: TextureButton = $SafeArea/Root/QuickDock/SlotPotion
@onready var btn_attack: TextureButton = $SafeArea/Root/QuickDock/BtnAttack
@onready var btn_interact: TextureButton = $SafeArea/Root/QuickDock/BtnInteract
@onready var btn_build: TextureButton = $SafeArea/Root/QuickDock/BtnBuild
@onready var btn_radial: TextureButton = $SafeArea/Root/QuickDock/BtnRadial
@onready var slot_bag: TextureButton = $SafeArea/Root/QuickDock/SlotBag
@onready var slot_rest: TextureButton = $SafeArea/Root/QuickDock/SlotRest

@onready var build_drawer: PanelContainer = $SafeArea/Root/BuildDrawer
@onready var items_scroll: ScrollContainer = $SafeArea/Root/BuildDrawer/DrawerPad/ItemsScroll
@onready var items_row: HBoxContainer = $SafeArea/Root/BuildDrawer/DrawerPad/ItemsScroll/ItemsRow
@onready var right_cluster: Control = $SafeArea/Root/RightActionCluster
@onready var right_attack_btn: TextureButton = $SafeArea/Root/RightActionCluster/RightAttackBtn
@onready var right_interact_btn: TextureButton = $SafeArea/Root/RightActionCluster/RightInteractBtn
@onready var right_dodge_btn: TextureButton = $SafeArea/Root/RightActionCluster/RightDodgeBtn
@onready var right_skill_btn: TextureButton = $SafeArea/Root/RightActionCluster/RightSkillBtn
@onready var build_cat_strip: PanelContainer = $SafeArea/Root/BuildCatStrip
@onready var cat_row: HBoxContainer = $SafeArea/Root/BuildCatStrip/CatHBox/CatRow
@onready var done_build_btn: TextureButton = $SafeArea/Root/BuildCatStrip/CatHBox/DoneBuildBtn
@onready var build_confirm_pill: PanelContainer = $SafeArea/Root/BuildConfirmPill
@onready var place_btn: Button = $SafeArea/Root/BuildConfirmPill/HBox/PlaceBtn
@onready var cancel_btn: Button = $SafeArea/Root/BuildConfirmPill/HBox/CancelBtn

@onready var radial_overlay: Control = $SafeArea/Root/RadialOverlay
@onready var rad_autopilot: Button = $SafeArea/Root/RadialOverlay/WheelWrap/RadAutopilot
@onready var rad_whistle: Button = $SafeArea/Root/RadialOverlay/WheelWrap/RadWhistle
@onready var rad_almanac: Button = $SafeArea/Root/RadialOverlay/WheelWrap/RadAlmanac
@onready var rad_home: Button = $SafeArea/Root/RadialOverlay/WheelWrap/RadHome
@onready var rad_close: TextureButton = $SafeArea/Root/RadialOverlay/WheelWrap/RadClose

@onready var toast_panel: PanelContainer = $SafeArea/Root/ToastWrap/ToastPanel
@onready var toast_label: Label = $SafeArea/Root/ToastWrap/ToastPanel/HBox/ToastLabel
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
@onready var pause_settings_modal: Control = $PauseSettingsModal

var _survivor: Node2D = null
var _hearth: Node2D = null
var _toast_timer: float = 0.0
var _banner_timer: float = 0.0
var _build_active: bool = false
var _build_cat: String = "Build"
var _drawer_open: bool = false
var _selected_build_id: String = "wall"
var _demolish_mode: bool = false
var _cat_buttons: Dictionary = {}
var _comfort_score: int = 25
var _is_enclosed: bool = false
var _pet_alert_style: StyleBoxFlat = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pet_alert_style = StyleBoxFlat.new()
	_pet_alert_style.bg_color = Color(0, 0, 0, 0)
	_pet_alert_style.border_color = Color("#FF4A42")
	_pet_alert_style.set_border_width_all(2)
	_pet_alert_style.set_corner_radius_all(12)
	for ar in [ollie_alert, fenn_alert, chubby_alert]:
		ar.add_theme_stylebox_override("panel", _pet_alert_style)

	_style_hud()
	_setup_dynamic_joystick()
	_build_category_pills()
	_sync_hero_icons()

	compass_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		_forward_action("map")
	)
	daynight_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		open_pause_settings()
	)

	btn_attack.pressed.connect(func() -> void: _forward_action("attack"))
	btn_interact.pressed.connect(func() -> void: _forward_action("interact"))
	btn_build.pressed.connect(func() -> void: _forward_action("build"))
	right_attack_btn.pressed.connect(func() -> void: _forward_action("attack"))
	right_interact_btn.pressed.connect(func() -> void: _forward_action("interact"))
	right_dodge_btn.pressed.connect(func() -> void: _forward_action("dodge"))
	right_skill_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_tap()
		hero_skill_requested.emit()
	)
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
		set_radial_open(not radial_overlay.visible)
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
		AudioManager.play_ui_back()
		radial_overlay.visible = false
	)

	done_build_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_back()
		set_build_mode(false)
	)
	place_btn.pressed.connect(func() -> void:
		build_confirm_requested.emit()
	)
	cancel_btn.pressed.connect(func() -> void:
		build_cancel_requested.emit()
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
	homestead_interior.connect("exit_requested", func() -> void:
		get_tree().paused = false
	)
	pause_settings_modal.connect("closed", func() -> void:
		get_tree().paused = false
	)
	pause_settings_modal.connect("main_menu_requested", func() -> void:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	)
	GameConfig.hero_changed.connect(func(_i: int) -> void: _sync_hero_icons())
	SaveManager.victory_achieved.connect(func() -> void: open_victory())

	_refresh_clock()
	_rebuild_build_drawer()


func _sync_hero_icons() -> void:
	hero_portrait.texture = load(GameConfig.get_hero_portrait_path()) as Texture2D
	var emb_tex: Texture2D = load(GameConfig.get_hero_emblem_path()) as Texture2D
	slot_skill.texture_normal = emb_tex
	slot_skill.tooltip_text = str(GameConfig.get_active_hero()["skill_name"])
	if right_skill_btn != null:
		right_skill_btn.texture_normal = emb_tex
		right_skill_btn.tooltip_text = str(GameConfig.get_active_hero()["skill_name"])


func bind_world(survivor_node: Node2D, hearth_node: Node2D) -> void:
	_survivor = survivor_node
	_hearth = hearth_node


func set_comfort_state(score: int, enclosed: bool) -> void:
	_comfort_score = clampi(score, 0, 100)
	_is_enclosed = enclosed


func set_xp_state(xp_val: int, xp_next: int, level_val: int) -> void:
	xp_bar.max_value = maxf(1.0, float(xp_next))
	xp_bar.value = clampf(float(xp_val), 0.0, float(xp_next))
	level_label.text = "Lv%d" % maxi(1, level_val)


func set_boss_state(visible_flag: bool, hp_val: float, max_hp_val: float, boss_name: String = "REEF LEVIATHAN", secondary_text: String = "") -> void:
	var allow_show: bool = visible_flag and not is_modal_open() and not _build_active
	boss_bar_wrap.visible = allow_show
	if allow_show:
		boss_name_label.text = boss_name
		boss_bar.max_value = maxf(1.0, max_hp_val)
		boss_bar.value = clampf(hp_val, 0.0, max_hp_val)
		secondary_boss_pill.visible = not secondary_text.is_empty()
		secondary_boss_pill.text = secondary_text
		toast_panel.visible = false
	else:
		secondary_boss_pill.visible = false


func set_autopilot_ui(_auto_fight: bool, _auto_work: bool, _auto_home: bool) -> void:
	pass


func set_radial_open(open_flag: bool) -> void:
	radial_overlay.visible = open_flag
	if open_flag:
		toast_panel.visible = false


func update_companion_portraits(states: Dictionary) -> void:
	var low_hp: bool = SaveManager.player_hp < 35.0
	for pair in [["ollie", ollie_port, ollie_alert], ["fenn", fenn_port, fenn_alert], ["chubby", chubby_port, chubby_alert]]:
		var cid: String = str(pair[0])
		var rect: TextureRect = pair[1] as TextureRect
		var alert_ring: Panel = pair[2] as Panel
		var lbl: String = str(states.get(cid, "Camp"))
		rect.tooltip_text = "%s: %s" % [cid.capitalize(), lbl]
		# Keep portraits crisp natural colors — show ONLY a crisp red border ring when threatened / low HP!
		rect.modulate = Color(0.84, 0.88, 0.94, 0.88) if lbl == "Napping" else Color.WHITE
		alert_ring.visible = (lbl == "Alert!") or low_hp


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


func open_homestead_interior(comfort_val: int = -1) -> void:
	_close_all_modals()
	set_build_mode(false)
	var use_comfort: int = _comfort_score if comfort_val < 0 else comfort_val
	get_tree().paused = true
	homestead_interior.call("open_interior", use_comfort)


func open_pause_settings() -> void:
	_close_all_modals()
	set_build_mode(false)
	get_tree().paused = true
	pause_settings_modal.call("open_pause_menu")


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
	pause_settings_modal.visible = false
	radial_overlay.visible = false
	boss_bar_wrap.visible = false
	toast_panel.visible = false


func is_modal_open() -> bool:
	return inventory_modal.visible or crafting_modal.visible or relic_modal.visible or trade_modal.visible or world_map_modal.visible or almanac_modal.visible or homestead_interior.visible or pause_settings_modal.visible or victory_screen.visible or radial_overlay.visible


func toggle_build_mode() -> void:
	set_build_mode(not _build_active)


func set_build_mode(active: bool) -> void:
	_build_active = active
	top_left_cluster.visible = not active
	top_right_medallions.visible = not active
	quick_dock.visible = not active
	right_cluster.visible = not active
	joystick.visible = not active
	build_cat_strip.visible = active
	if active:
		_close_all_modals()
		_drawer_open = (not _demolish_mode)
		build_drawer.visible = _drawer_open
		_rebuild_build_drawer()
		build_selection_changed.emit(_selected_build_id, _demolish_mode)
	else:
		_drawer_open = false
		build_drawer.visible = false
		build_confirm_pill.visible = false
	build_mode_toggled.emit(_build_active)


func select_mobile_category(cat: String) -> void:
	if not BuildManager.MOBILE_CATEGORIES.has(cat):
		return
	_build_cat = cat
	if cat == "Remove":
		_demolish_mode = true
		_drawer_open = false
	else:
		_demolish_mode = false
		_drawer_open = true
		var list: Array[Dictionary] = BuildManager.get_items_for_mobile_category(cat)
		if not list.is_empty():
			_selected_build_id = str(list[0]["id"])
		items_scroll.scroll_horizontal = 0
	build_drawer.visible = _build_active and _drawer_open
	_rebuild_build_drawer()
	build_selection_changed.emit(_selected_build_id, _demolish_mode)


func update_build_confirm_pill(show_flag: bool, _screen_pos: Vector2, valid_flag: bool) -> void:
	# Dock compact Place/Cancel bar cleanly right above BuildDrawer instead of covering active grid tiles
	build_confirm_pill.visible = _build_active and show_flag
	if not build_confirm_pill.visible:
		return
	place_btn.text = "Del" if _demolish_mode else "Place"
	place_btn.disabled = (not _demolish_mode) and (not valid_flag)


func is_build_mode_active() -> bool:
	return _build_active


func select_build_item(cat: String, item_id: String, demolish: bool = false) -> void:
	if BuildManager.MOBILE_CATEGORIES.has(cat):
		_build_cat = cat
	elif cat == "Farming & Traps":
		_build_cat = "Farm"
	elif cat == "Defenses":
		_build_cat = "Defense"
	else:
		_build_cat = "Build"
	_selected_build_id = item_id
	_demolish_mode = demolish
	_drawer_open = (not demolish)
	build_drawer.visible = _build_active and _drawer_open
	_rebuild_build_drawer()
	build_selection_changed.emit(_selected_build_id, _demolish_mode)


func show_toast(msg: String) -> void:
	if is_modal_open() or boss_bar_wrap.visible or _build_active:
		return
	toast_label.text = msg
	toast_panel.visible = true
	toast_panel.modulate.a = 1.0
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
			toast_panel.modulate.a = maxf(0.0, _toast_timer / 0.55)
		if _toast_timer <= 0.0:
			toast_panel.visible = false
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
	build_cat_strip.add_theme_stylebox_override("panel", TidewoodUITheme.make_strip_style(8.0, 3.0))
	build_drawer.add_theme_stylebox_override("panel", TidewoodUITheme.make_strip_style(10.0, 4.0))
	build_confirm_pill.add_theme_stylebox_override("panel", TidewoodUITheme.make_strip_style(12.0, 3.0))
	toast_panel.add_theme_stylebox_override("panel", TidewoodUITheme.make_strip_style(10.0, 3.0))

	TidewoodUITheme.style_label(clock_label, 6, TidewoodUITheme.COL_CREAM, 2)
	TidewoodUITheme.style_label(level_label, 6, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_label(boss_name_label, 7, Color("#FFD2C8"), 2)
	TidewoodUITheme.style_label(secondary_boss_pill, 5, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_label(banner_label, 14, TidewoodUITheme.COL_INK, 0)
	TidewoodUITheme.style_label(toast_label, 6, TidewoodUITheme.COL_GOLD, 2)

	for b in [rad_autopilot, rad_whistle, rad_almanac, rad_home]:
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size", 5)
		b.add_theme_color_override("font_color", TidewoodUITheme.COL_GOLD)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_outline_color", TidewoodUITheme.COL_INK)
		b.add_theme_constant_override("outline_size", 2)
		b.add_theme_constant_override("content_margin_top", 12)
	TidewoodUITheme.style_brass_close_btn(rad_close)
	rad_close.custom_minimum_size = Vector2(36, 36)

	TidewoodUITheme.style_mini_tab(place_btn, true, false)
	TidewoodUITheme.style_mini_tab(cancel_btn, false, false)
	place_btn.custom_minimum_size = Vector2(46, 18)
	cancel_btn.custom_minimum_size = Vector2(50, 18)
	place_btn.add_theme_font_size_override("font_size", 6)
	cancel_btn.add_theme_font_size_override("font_size", 6)


func _setup_dynamic_joystick() -> void:
	var ring_sb := StyleBoxTexture.new()
	ring_sb.texture = TEX_JOY_RING
	var knob_sb := StyleBoxTexture.new()
	knob_sb.texture = TEX_JOY_KNOB
	joystick.add_theme_stylebox_override("normal_joystick", ring_sb)
	joystick.add_theme_stylebox_override("pressed_joystick", ring_sb)
	joystick.add_theme_stylebox_override("normal_tip", knob_sb)
	joystick.add_theme_stylebox_override("pressed_tip", knob_sb)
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


func _build_category_pills() -> void:
	_cat_buttons.clear()
	for ch in cat_row.get_children():
		ch.queue_free()
	for mcat in BuildManager.MOBILE_CATEGORIES:
		var btn := Button.new()
		btn.text = mcat
		btn.custom_minimum_size = Vector2(62, 24)
		btn.add_theme_font_size_override("font_size", 6)
		var cap: String = mcat
		btn.pressed.connect(func() -> void:
			AudioManager.play_ui_tap()
			select_mobile_category(cap)
		)
		cat_row.add_child(btn)
		_cat_buttons[mcat] = btn


func _rebuild_build_drawer() -> void:
	for mcat in BuildManager.MOBILE_CATEGORIES:
		if _cat_buttons.has(mcat):
			var b: Button = _cat_buttons[mcat] as Button
			var act: bool = (mcat == _build_cat)
			var is_rm: bool = (mcat == "Remove")
			TidewoodUITheme.style_small_button(b, TidewoodUITheme.COL_CRIMSON if (is_rm and act) else (TidewoodUITheme.COL_GOLD if act else TidewoodUITheme.COL_BRASS), act, 8.0, 2.0)
			b.add_theme_font_size_override("font_size", 6)

	for ch in items_row.get_children():
		ch.queue_free()
	if _demolish_mode or _build_cat == "Remove":
		return

	var p_tile: Vector2i = _player_tile()
	for item in BuildManager.get_items_for_mobile_category(_build_cat):
		var iid: String = str(item["id"])
		var affordable: bool = BuildManager.can_afford_item(iid, p_tile)
		var selected: bool = (iid == _selected_build_id)
		var card := Button.new()
		card.custom_minimum_size = Vector2(56, 36)
		TidewoodUITheme.style_slot_button(card, selected, not affordable)
		card.modulate = Color.WHITE if affordable else Color(0.72, 0.70, 0.68, 0.74)

		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 3
		vb.offset_top = 2
		vb.offset_right = -3
		vb.offset_bottom = -2
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 0)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(vb)

		var top_hb := HBoxContainer.new()
		top_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		top_hb.add_theme_constant_override("separation", 3)
		top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(top_hb)

		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(18, 18)
		ic.texture = load(str(item["icon"])) as Texture2D
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_hb.add_child(ic)

		var pip: Dictionary = BuildManager.get_primary_cost_pip(iid)
		var cost_ic := TextureRect.new()
		cost_ic.custom_minimum_size = Vector2(9, 9)
		cost_ic.texture = load(RecipeCatalog.get_item_icon(str(pip["item"]))) as Texture2D
		cost_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cost_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cost_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_hb.add_child(cost_ic)

		var cost_lbl := Label.new()
		cost_lbl.text = str(pip["qty"])
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		TidewoodUITheme.style_label(cost_lbl, 5, TidewoodUITheme.COL_GOLD if affordable else Color("#FF9A92"), 2)
		top_hb.add_child(cost_lbl)

		var nm := Label.new()
		nm.text = str(item["name"])
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		TidewoodUITheme.style_label(nm, 5, TidewoodUITheme.COL_CREAM, 2)
		vb.add_child(nm)

		var cap_id: String = iid
		card.pressed.connect(func() -> void:
			AudioManager.play_ui_tap()
			_selected_build_id = cap_id
			_demolish_mode = false
			_rebuild_build_drawer()
			build_selection_changed.emit(_selected_build_id, _demolish_mode)
		)
		items_row.add_child(card)


func _forward_action(action_name: String) -> void:
	AudioManager.play_ui_tap()
	if _survivor != null and _survivor.has_method("trigger_action"):
		_survivor.call("trigger_action", action_name)
