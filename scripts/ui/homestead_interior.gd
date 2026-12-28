extends Control

## Enterable Homestead Cabin Interior Sanctuary (M2-13) for Tidewood v1.1.0.
## Solid wood walls with only 2 windows, clean non-overlapping Boss Trophy mounts
## (hides unearned shields so zero ghost silhouettes appear), M2-13 arched Exit Door,
## active Hero + Ollie, Fenn, and Chubby cozy inside by the fireplace!

signal exit_requested
signal rest_requested

@onready var trophy_crimson: TextureRect = $Room/CrimsonShield
@onready var trophy_treant: TextureRect = $Room/TreantShield
@onready var trophy_abyssal: TextureRect = $Room/AbyssalShield
@onready var active_hero_sprite: TextureRect = $Room/ActiveHeroSprite
@onready var exit_door_btn: TextureButton = $Room/ExitDoorBtn
@onready var status_lbl: Label = $TopStrip/StatusLabel
@onready var rest_btn: Button = $Footer/RestBtn
@onready var upgrade_btn: Button = $Footer/UpgradeBtn
@onready var fireplace: TextureRect = $Room/Fireplace
@onready var hearth_glow: Sprite2D = $Room/HearthGlow
@onready var ollie_inside: TextureRect = $Room/OllieInside
@onready var fenn_inside: TextureRect = $Room/FennInside
@onready var chubby_inside: TextureRect = $Room/ChubbyInside

var _anim_t: float = 0.0
var _comfort_score: int = 25
var _base_hero_y: float = 0.0
var _base_ollie_y: float = 0.0
var _base_fenn_y: float = 0.0
var _base_chubby_y: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_base_hero_y = active_hero_sprite.position.y
	_base_ollie_y = ollie_inside.position.y
	_base_fenn_y = fenn_inside.position.y
	_base_chubby_y = chubby_inside.position.y
	$TopStrip.add_theme_stylebox_override("panel", TidewoodUITheme.make_strip_style(10.0, 3.0))
	TidewoodUITheme.style_label(status_lbl, 7, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_small_button(rest_btn, TidewoodUITheme.COL_GOLD, true, 12.0, 3.0)
	TidewoodUITheme.style_small_button(upgrade_btn, TidewoodUITheme.COL_SURF, false, 12.0, 3.0)
	for b in [rest_btn, upgrade_btn]:
		b.add_theme_font_size_override("font_size", 6)
		b.add_theme_constant_override("outline_size", 3)

	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	hearth_glow.material = mat

	rest_btn.pressed.connect(func() -> void:
		AudioManager.play_dawn_chime()
		var hrs: int = TimeManager.rest_fast_forward(6.0)
		SaveManager.player_hp = 100.0
		SaveManager.player_stamina = 100.0
		SaveManager.well_rested_hours = 8
		status_lbl.text = "Well-Rested %dh until 06:00 Dawn!" % hrs
		rest_requested.emit()
	)
	upgrade_btn.pressed.connect(func() -> void:
		if SaveManager.homestead_tier < 3:
			var nt: int = SaveManager.upgrade_homestead()
			AudioManager.play_craft_done()
			_refresh()
			status_lbl.text = "Homestead Upgraded to Tier %d!" % nt
	)
	exit_door_btn.pressed.connect(_on_exit_pressed)


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_t += delta
	# Live fireplace flame flicker + soft floor light breathing + cozy idle breathing bob
	var flk: float = sin(_anim_t * 6.4) * 0.05 + sin(_anim_t * 13.1) * 0.03
	hearth_glow.scale = Vector2(2.65 + flk * 0.7, 1.82 + flk * 0.45)
	hearth_glow.modulate.a = clampf(0.84 + flk * 1.4, 0.72, 0.96)
	fireplace.modulate = Color(1.0 + maxf(0.0, flk) * 0.8, 0.97 + flk * 0.3, 0.92, 1.0)
	active_hero_sprite.position.y = _base_hero_y + sin(_anim_t * 2.4) * 1.1
	ollie_inside.position.y = _base_ollie_y + sin(_anim_t * 2.0 + 0.6) * 0.7
	fenn_inside.position.y = _base_fenn_y + sin(_anim_t * 1.9 + 1.8) * 0.7
	chubby_inside.position.y = _base_chubby_y + sin(_anim_t * 2.6 + 1.1) * 0.9


func _on_exit_pressed() -> void:
	AudioManager.play_ui_back()
	visible = false
	exit_requested.emit()


func open_interior(comfort_val: int = -1) -> void:
	if comfort_val >= 0:
		_comfort_score = clampi(comfort_val, 0, 100)
	else:
		_comfort_score = EnclosureChecker.compute_comfort_score(true, true, SaveManager.placed_floors.size(), SaveManager.placed_structures)
	_refresh()
	visible = true
	AudioManager.play_sfx("gate", -10.0)


func _hero_idle_texture() -> Texture2D:
	match GameConfig.get_active_hero_id():
		"witch":
			return load("res://assets/art_sliced/characters/h0_01/r0_c0.png") as Texture2D
		"fox_spy":
			return load("res://assets/art_sliced/characters/h0_02/r0_c0.png") as Texture2D
		"red_panda":
			return load("res://assets/art_sliced/characters/h0_03/r0_c0.png") as Texture2D
		_:
			return load("res://assets/art_sliced/characters/m0_06/r0_c0.png") as Texture2D


func _refresh() -> void:
	# Show ONLY earned boss shields (zero translucent ghost silhouettes!)
	trophy_crimson.visible = bool(SaveManager.bosses_defeated.get("crimson_leviathan", false))
	trophy_treant.visible = bool(SaveManager.bosses_defeated.get("elder_treant", false))
	trophy_abyssal.visible = bool(SaveManager.bosses_defeated.get("abyssal_monarch", false))

	active_hero_sprite.texture = _hero_idle_texture()

	var tier_names: Array[String] = ["Driftwood Hut", "Mossy Cottage", "Lookout Homestead"]
	status_lbl.text = "HOMESTEAD INTERIOR · TIER %d (%s) · COMFORT %d" % [
		SaveManager.homestead_tier,
		tier_names[clampi(SaveManager.homestead_tier - 1, 0, 2)],
		_comfort_score,
	]
	upgrade_btn.disabled = SaveManager.homestead_tier >= 3
	upgrade_btn.text = "Max Tier 3" if SaveManager.homestead_tier >= 3 else ("Upgrade Tier %d" % (SaveManager.homestead_tier + 1))
