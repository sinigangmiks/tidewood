extends Control

## Enterable Homestead Cabin Interior Sanctuary (M2-13) for Tidewood v1.0.0.
## Displays roaring fireplace + additive hearth floor glow, quilted safe-rest bed,
## candlelit stew table, potion bookshelf, plush pet bed/bowls, and Boss Trophy Wall
## dynamically mounting Crimson Leviathan, Elder Treant, and Abyssal Monarch shields.

signal exit_requested
signal rest_requested

@onready var trophy_crimson: TextureRect = $Room/TrophyWall/CrimsonShield
@onready var trophy_treant: TextureRect = $Room/TrophyWall/TreantShield
@onready var trophy_abyssal: TextureRect = $Room/TrophyWall/AbyssalShield
@onready var status_lbl: Label = $TopStrip/StatusLabel
@onready var rest_btn: Button = $Footer/RestBtn
@onready var upgrade_btn: Button = $Footer/UpgradeBtn
@onready var exit_btn: Button = $Footer/ExitBtn
@onready var hearth_glow: Sprite2D = $Room/HearthGlow


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	$TopStrip.add_theme_stylebox_override("panel", TidewoodUITheme.make_strip_style(10.0, 3.0))
	TidewoodUITheme.style_label(status_lbl, 7, TidewoodUITheme.COL_GOLD, 2)
	TidewoodUITheme.style_small_button(rest_btn, TidewoodUITheme.COL_GOLD, true, 12.0, 3.0)
	TidewoodUITheme.style_small_button(upgrade_btn, TidewoodUITheme.COL_SURF, false, 12.0, 3.0)
	TidewoodUITheme.style_small_button(exit_btn, TidewoodUITheme.COL_BRASS, false, 12.0, 3.0)
	for b in [rest_btn, upgrade_btn, exit_btn]:
		b.add_theme_font_size_override("font_size", 6)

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
	exit_btn.pressed.connect(func() -> void:
		AudioManager.play_ui_back()
		visible = false
		exit_requested.emit()
	)


func open_interior() -> void:
	_refresh()
	visible = true
	AudioManager.play_sfx("gate", -10.0)


func _refresh() -> void:
	var c_done: bool = bool(SaveManager.bosses_defeated.get("crimson_leviathan", false))
	var t_done: bool = bool(SaveManager.bosses_defeated.get("elder_treant", false))
	var a_done: bool = bool(SaveManager.bosses_defeated.get("abyssal_monarch", false))

	trophy_crimson.modulate = Color.WHITE if c_done else Color(0.18, 0.14, 0.14, 0.45)
	trophy_treant.modulate = Color.WHITE if t_done else Color(0.18, 0.14, 0.14, 0.45)
	trophy_abyssal.modulate = Color.WHITE if a_done else Color(0.18, 0.14, 0.14, 0.45)

	var tier_names: Array[String] = ["Driftwood Hut", "Mossy Cottage", "Lookout Homestead"]
	status_lbl.text = "HOMESTEAD INTERIOR · TIER %d (%s) · COMFORT 100" % [
		SaveManager.homestead_tier,
		tier_names[clampi(SaveManager.homestead_tier - 1, 0, 2)],
	]
	upgrade_btn.disabled = SaveManager.homestead_tier >= 3
	upgrade_btn.text = "Max Tier 3" if SaveManager.homestead_tier >= 3 else ("Upgrade Tier %d" % (SaveManager.homestead_tier + 1))
