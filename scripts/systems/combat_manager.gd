class_name CombatManager
extends Node2D

## Passive Orbiting Relics, Auto-Strike Melee, Elemental Relic Synergies (M3-14),
## Physical World-Floor Loot Drops (M1-10), XP Progression, and Enemy Projectiles.

signal xp_changed(xp: int, xp_to_next: int, level: int)
signal level_up_ready(choices: Array[Dictionary])
signal player_damaged(hp: float, absorbed: bool)
signal boss_damaged(amount: float)
signal synergy_triggered(synergy_name: String, pos: Vector2)
signal loot_picked_up(label: String)

const DROP_TEXTURES: Dictionary = {
	"xp_crystal": "res://assets/art_sliced/props/m1_10/r2_c0.png",
	"coin_pouch": "res://assets/art_sliced/props/m1_10/r2_c1.png",
	"beast_trophy": "res://assets/art_sliced/props/m1_10/r2_c2.png",
	"blueprint": "res://assets/art_sliced/props/m1_10/r2_c3.png",
}

var owned_relics: Dictionary = {
	"sun_blade": 1,
	"tide_orb": 1,
}
var level: int = 1
var xp: int = 0
var xp_to_next: int = 40
var coins: int = 0
var trophies: int = 0
var blueprints: int = 0

var _orbit_sprites: Dictionary = {}  # relic_id -> Sprite2D
var _orbit_angle: float = 0.0
var _auto_strike_cd: float = 0.0
var _combat_active_timer: float = 0.0
var _relic_hit_cd: Dictionary = {}
var _drops: Array[Dictionary] = []
var _enemy_projectiles: Array[Dictionary] = []
var _spell_vfx: Array[Dictionary] = []
var _ward_sprite: Sprite2D = null
var _unshaded_add_mat: CanvasItemMaterial = null
var _boss_ref: Node2D = null
var _extra_boss_refs: Array[Node2D] = []
var _rng := RandomNumberGenerator.new()
var camp_safe_center: Vector2 = Vector2(320.0, 152.0)
var camp_safe_radius: float = 132.0
var build_mode_active: bool = false
var _relics_deployed: bool = false
var _vfx_frame_cache: Dictionary = {}
var _drop_tex_cache: Dictionary = {}
var _proj_tex_cache: Dictionary = {}


func _ready() -> void:
	_rng.seed = 20260410
	_unshaded_add_mat = CanvasItemMaterial.new()
	_unshaded_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_unshaded_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_cache_textures()
	_sync_orbit_sprites()


func _cache_textures() -> void:
	for k_var in DROP_TEXTURES.keys():
		var p: String = str(DROP_TEXTURES[k_var])
		if ResourceLoader.exists(p):
			_drop_tex_cache[str(k_var)] = load(p) as Texture2D
	for sheet in ["m3_14", "m3_15"]:
		for r in range(4):
			for c in range(4):
				var p: String = "res://assets/art_sliced/vfx/%s/r%d_c%d.png" % [sheet, r, c]
				if ResourceLoader.exists(p):
					_vfx_frame_cache["%s:%d:%d" % [sheet, r, c]] = load(p) as Texture2D


func _exit_tree() -> void:
	_orbit_sprites.clear()
	_drops.clear()
	_enemy_projectiles.clear()
	_spell_vfx.clear()
	_vfx_frame_cache.clear()
	_drop_tex_cache.clear()
	_proj_tex_cache.clear()
	_unshaded_add_mat = null
	_boss_ref = null


func bind_boss(boss_node: Node2D) -> void:
	_boss_ref = boss_node


func bind_extra_boss(boss_node: Node2D) -> void:
	if boss_node != null and not _extra_boss_refs.has(boss_node):
		_extra_boss_refs.append(boss_node)


func are_relics_deployed() -> bool:
	return _relics_deployed


func trigger_weapon_drawn(duration: float = 5.0) -> void:
	_combat_active_timer = maxf(_combat_active_timer, duration)


func damage_boss(amount: float) -> void:
	boss_damaged.emit(amount)


func grant_relic(relic_id: String, player_pos: Vector2) -> void:
	var cur: int = int(owned_relics.get(relic_id, 0))
	owned_relics[relic_id] = cur + 1
	if relic_id == "hearth_grace":
		SaveManager.player_hp = clampf(SaveManager.player_hp + 20.0, 0.0, 100.0)
	_sync_orbit_sprites()
	_spawn_levelup_aura(player_pos)
	AudioManager.play_craft_done()


func gain_xp(amount: int) -> bool:
	xp += maxi(0, amount)
	var leveled: bool = false
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = int(round(float(xp_to_next) * 1.38))
		leveled = true
		var choices: Array[Dictionary] = RelicCatalog.roll_choices(owned_relics, level, 3)
		level_up_ready.emit(choices)
	xp_changed.emit(xp, xp_to_next, level)
	return leveled


func apply_damage_to_player(amount: float) -> float:
	var has_ward: bool = int(owned_relics.get("rune_ward", 0)) > 0
	var final_dmg: float = amount * (0.65 if has_ward else 1.0)
	SaveManager.player_hp = maxf(0.0, SaveManager.player_hp - final_dmg)
	player_damaged.emit(SaveManager.player_hp, has_ward)
	return final_dmg


func get_turret_rate_multiplier() -> float:
	return 1.0 + float(int(owned_relics.get("hearth_grace", 0))) * 0.14


func get_move_speed_multiplier() -> float:
	return 1.0 + float(int(owned_relics.get("swift_boots", 0))) * 0.12


func spawn_drop(drop_type: String, pos: Vector2, value: int = 10) -> void:
	var sp := Sprite2D.new()
	sp.texture = _drop_tex_cache.get(drop_type, _drop_tex_cache.get("xp_crystal")) as Texture2D
	sp.position = pos + Vector2(_rng.randf_range(-8, 8), _rng.randf_range(-6, 4))
	sp.scale = Vector2(0.72, 0.72)
	sp.z_index = 2
	add_child(sp)
	_drops.append({"node": sp, "type": drop_type, "value": value, "bob": _rng.randf_range(0.0, TAU)})


func spawn_enemy_projectile(start_pos: Vector2, dir: Vector2, dmg: float, proj_tex: String) -> void:
	if not _proj_tex_cache.has(proj_tex) and ResourceLoader.exists(proj_tex):
		_proj_tex_cache[proj_tex] = load(proj_tex) as Texture2D
	var sp := Sprite2D.new()
	sp.texture = _proj_tex_cache.get(proj_tex) as Texture2D
	sp.position = start_pos
	sp.rotation = dir.angle()
	sp.scale = Vector2(0.78, 0.78)
	sp.z_index = 4
	sp.material = _unshaded_add_mat
	add_child(sp)
	_enemy_projectiles.append({"node": sp, "pos": start_pos, "vel": dir * 105.0, "dmg": dmg, "life": 2.4})


func trigger_manual_strike(player_pos: Vector2, swarm: SwarmManager) -> bool:
	trigger_weapon_drawn(5.0)
	return _perform_melee_strike(player_pos, swarm, 1.3)


func trigger_spell_vfx(row: int, pos: Vector2, scale_val: float = 0.95) -> void:
	var sp := Sprite2D.new()
	sp.texture = _vfx_frame_cache.get("m3_14:%d:0" % row) as Texture2D
	sp.position = pos
	sp.scale = Vector2.ONE * scale_val
	sp.z_index = 6
	sp.material = _unshaded_add_mat
	add_child(sp)
	_spell_vfx.append({"node": sp, "row": row, "t": 0.0, "dur": 0.42, "sheet": "m3_14", "sc": scale_val})


func _spawn_levelup_aura(player_pos: Vector2) -> void:
	var sp := Sprite2D.new()
	sp.texture = _vfx_frame_cache.get("m3_15:3:0") as Texture2D
	sp.position = player_pos + Vector2(0, -10)
	sp.scale = Vector2(1.45, 1.45)
	sp.z_index = 7
	sp.material = _unshaded_add_mat
	add_child(sp)
	_spell_vfx.append({"node": sp, "row": 3, "t": 0.0, "dur": 0.65, "sheet": "m3_15", "sc": 1.45})


func step_combat(delta: float, player_pos: Vector2, swarm: SwarmManager) -> void:
	_orbit_angle += delta * 2.5
	_auto_strike_cd = maxf(0.0, _auto_strike_cd - delta)
	_combat_active_timer = maxf(0.0, _combat_active_timer - delta)

	# Hide passive orbiting relics safely inside calm camp clearing so pets and hero stay readable!
	var enemy_nearby: bool = (swarm != null and swarm.spatial_hash.find_nearest(player_pos, 150.0) >= 0)
	var any_boss_alive: bool = (_boss_ref != null and _boss_ref.visible and bool(_boss_ref.call("is_alive")))
	if not any_boss_alive:
		for eb in _extra_boss_refs:
			if is_instance_valid(eb) and eb.visible and bool(eb.call("is_alive")):
				any_boss_alive = true
				break
	var outside_camp: bool = player_pos.distance_to(camp_safe_center) > camp_safe_radius
	var _unused_camp_flag: bool = outside_camp
	# Hide passive orbiting relics during ALL calm travel/exploration (camp, trails, water, build mode)!
	# Only manifest cleanly when enemies/bosses are nearby or weapons are actively drawn!
	_relics_deployed = (not build_mode_active) and ((_combat_active_timer > 0.0) or enemy_nearby or any_boss_alive)

	# Position orbiting relics cleanly around Survivor (visible only when deployed)
	var active_ids: Array[String] = []
	for rid_var in _orbit_sprites.keys():
		active_ids.append(str(rid_var))
	for i in range(active_ids.size()):
		var rid: String = active_ids[i]
		var sp: Sprite2D = _orbit_sprites[rid] as Sprite2D
		if not is_instance_valid(sp):
			continue
		sp.visible = _relics_deployed
		if not _relics_deployed:
			continue
		var ang: float = _orbit_angle + (TAU * float(i) / maxf(1.0, float(active_ids.size())))
		var orb_pos := player_pos + Vector2(cos(ang) * 31.0, sin(ang) * 16.0 - 8.0)
		sp.position = orb_pos
		sp.rotation = ang + PI * 0.25 if rid == "sun_blade" else 0.0

		var cd_rem: float = maxf(0.0, float(_relic_hit_cd.get(rid, 0.0)) - delta)
		_relic_hit_cd[rid] = cd_rem
		if cd_rem <= 0.0 and swarm != null:
			var hit_id: int = swarm.spatial_hash.find_nearest(orb_pos, 18.0)
			if hit_id >= 0:
				_relic_hit_cd[rid] = 0.45
				_apply_relic_hit(rid, hit_id, orb_pos, swarm)
			elif _boss_ref != null and _boss_ref.visible and bool(_boss_ref.call("is_alive")) and orb_pos.distance_to(_boss_ref.global_position + Vector2(0, -22)) <= 32.0:
				_relic_hit_cd[rid] = 0.55
				boss_damaged.emit(_get_relic_damage(rid))
				if rid == "storm_fang" and TimeManager.is_wet_weather():
					trigger_spell_vfx(0, _boss_ref.global_position + Vector2(0, -24), 1.1)

	# Rune Ward dome visual (only when deployed)
	if _ward_sprite != null:
		_ward_sprite.visible = _relics_deployed and int(owned_relics.get("rune_ward", 0)) > 0
		_ward_sprite.position = player_pos + Vector2(0, -10)
		_ward_sprite.modulate.a = 0.34 + 0.12 * sin(_orbit_angle * 2.0)

	# Survivor auto-strike nearest threat in melee range
	if _auto_strike_cd <= 0.0 and swarm != null:
		var has_threat: bool = (swarm.spatial_hash.find_nearest(player_pos, 34.0) >= 0) or (_boss_ref != null and _boss_ref.visible and bool(_boss_ref.call("is_alive")) and player_pos.distance_to(_boss_ref.global_position) <= 44.0)
		if has_threat:
			var swift_lv: int = int(owned_relics.get("swift_boots", 0))
			_auto_strike_cd = maxf(0.45, 0.92 - float(swift_lv) * 0.1)
			_perform_melee_strike(player_pos, swarm, 1.0)

	_tick_drops(delta, player_pos)
	_tick_enemy_projectiles(delta, player_pos)
	_tick_spell_vfx(delta)


func _get_relic_damage(rid: String) -> float:
	var lv: int = maxi(1, int(owned_relics.get(rid, 1)))
	var tb: float = 1.0 + float(int(owned_relics.get("tide_breaker", 0))) * 0.5
	return (14.0 + float(lv - 1) * 7.0) * tb


func _apply_relic_hit(rid: String, enemy_id: int, orb_pos: Vector2, swarm: SwarmManager) -> void:
	var dmg: float = _get_relic_damage(rid)
	var e_pos: Vector2 = swarm.spatial_hash.get_position_of(enemy_id)
	var is_wet: bool = swarm.is_enemy_wet(enemy_id)
	var has_storm: bool = (rid == "storm_fang" or int(owned_relics.get("storm_fang", 0)) > 0)
	var has_ember: bool = (rid == "sun_blade" or int(owned_relics.get("ember_wind", 0)) > 0)
	var has_wind: bool = (int(owned_relics.get("swift_boots", 0)) > 0 or int(owned_relics.get("ember_wind", 0)) > 0)

	var syn: Dictionary = RelicCatalog.compute_synergy(is_wet, has_storm and rid == "storm_fang", has_ember and rid == "sun_blade", has_wind)
	if bool(syn["triggered"]):
		dmg *= float(syn["multiplier"])
		var s_name: String = str(syn["synergy"])
		trigger_spell_vfx(int(syn["vfx_row"]), e_pos + Vector2(0, -12), 1.05)
		synergy_triggered.emit(s_name, e_pos)
		if s_name == "chain_lightning":
			var extra_hits: PackedInt32Array = swarm.spatial_hash.query_radius(e_pos, 68.0, enemy_id)
			var cnt: int = 0
			for cid in extra_hits:
				if cnt >= int(syn["chains"]):
					break
				swarm.apply_damage(cid, dmg * 0.6, Vector2.ZERO, false, false, false)
				cnt += 1
		elif s_name == "firestorm_vortex":
			var vortex_hits: PackedInt32Array = swarm.spatial_hash.query_radius(e_pos, 48.0, enemy_id)
			for vid in vortex_hits:
				swarm.apply_damage(vid, dmg * 0.55, (swarm.spatial_hash.get_position_of(vid) - e_pos), false, false, true)

	swarm.apply_damage(
		enemy_id,
		dmg,
		(e_pos - orb_pos),
		rid == "tide_orb",
		rid == "tide_orb",
		rid == "sun_blade"
	)


func _perform_melee_strike(player_pos: Vector2, swarm: SwarmManager, mult: float) -> bool:
	var sword_bonus: float = 10.0 if SaveManager.get_item_count("iron_sword") > 0 else 0.0
	var dmg: float = (18.0 + sword_bonus) * mult
	var hit_any: bool = false
	if swarm != null:
		var near_ids: PackedInt32Array = swarm.spatial_hash.query_radius(player_pos, 38.0)
		for eid in near_ids:
			var epos: Vector2 = swarm.spatial_hash.get_position_of(eid)
			swarm.apply_damage(eid, dmg, (epos - player_pos), false, false, false)
			hit_any = true
	if _boss_ref != null and _boss_ref.visible and bool(_boss_ref.call("is_alive")) and player_pos.distance_to(_boss_ref.global_position) <= 48.0:
		boss_damaged.emit(dmg)
		hit_any = true
	if hit_any:
		AudioManager.play_harvest_stone()
		# Play M3-15 crimson claw/slash spark
		var sp := Sprite2D.new()
		sp.texture = _vfx_frame_cache.get("m3_15:0:0") as Texture2D
		sp.position = player_pos + Vector2(12, -12)
		sp.scale = Vector2(0.75, 0.75)
		sp.z_index = 6
		sp.material = _unshaded_add_mat
		add_child(sp)
		_spell_vfx.append({"node": sp, "row": 0, "t": 0.0, "dur": 0.18, "sheet": "m3_15", "sc": 0.75})
	return hit_any


func _sync_orbit_sprites() -> void:
	for rid in ["sun_blade", "tide_orb", "storm_fang"]:
		if int(owned_relics.get(rid, 0)) > 0 and not _orbit_sprites.has(rid):
			var info: Dictionary = RelicCatalog.find_relic(rid)
			var sp := Sprite2D.new()
			sp.texture = load(str(info["icon"])) as Texture2D
			sp.scale = Vector2(0.56, 0.56)
			sp.z_index = 4
			sp.material = _unshaded_add_mat
			add_child(sp)
			_orbit_sprites[rid] = sp

	if _ward_sprite == null:
		_ward_sprite = Sprite2D.new()
		_ward_sprite.texture = load("res://assets/art_sliced/vfx/m3_14/r3_c2.png") as Texture2D
		_ward_sprite.scale = Vector2(0.95, 0.95)
		_ward_sprite.z_index = 5
		_ward_sprite.material = _unshaded_add_mat
		_ward_sprite.visible = false
		add_child(_ward_sprite)


func _tick_drops(delta: float, player_pos: Vector2) -> void:
	for i in range(_drops.size() - 1, -1, -1):
		var d: Dictionary = _drops[i]
		var sp: Sprite2D = d["node"] as Sprite2D
		if not is_instance_valid(sp):
			_drops.remove_at(i)
			continue
		var bob: float = float(d["bob"]) + delta * 4.5
		d["bob"] = bob
		var dist: float = sp.position.distance_to(player_pos)
		if dist < 58.0:
			sp.position = sp.position.move_toward(player_pos, 110.0 * delta)
		else:
			sp.position.y += sin(bob) * 0.08
		if dist < 14.0:
			var dtype: String = str(d["type"])
			var val: int = int(d["value"])
			match dtype:
				"xp_crystal":
					gain_xp(val)
				"coin_pouch":
					coins += val
					loot_picked_up.emit("+%d Coins" % val)
				"beast_trophy":
					trophies += 1
					SaveManager.add_item("resin", 1)
					loot_picked_up.emit("+1 Beast Trophy")
				"blueprint":
					blueprints += 1
					SaveManager.add_item("sea_crystal", 1)
					loot_picked_up.emit("Blueprint Scroll!")
			sp.queue_free()
			_drops.remove_at(i)


func _tick_enemy_projectiles(delta: float, player_pos: Vector2) -> void:
	for i in range(_enemy_projectiles.size() - 1, -1, -1):
		var p: Dictionary = _enemy_projectiles[i]
		var sp: Sprite2D = p["node"] as Sprite2D
		var life: float = float(p["life"]) - delta
		p["life"] = life
		var pos: Vector2 = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
		p["pos"] = pos
		if is_instance_valid(sp):
			sp.position = pos
		var hit: bool = false
		if pos.distance_to(player_pos + Vector2(0, -10)) <= 12.0:
			hit = true
			apply_damage_to_player(float(p["dmg"]))
		if hit or life <= 0.0:
			if is_instance_valid(sp):
				sp.queue_free()
			_enemy_projectiles.remove_at(i)


func _tick_spell_vfx(delta: float) -> void:
	for i in range(_spell_vfx.size() - 1, -1, -1):
		var v: Dictionary = _spell_vfx[i]
		var sp: Sprite2D = v["node"] as Sprite2D
		var t: float = float(v["t"]) + delta
		var dur: float = float(v["dur"])
		v["t"] = t
		if t >= dur or not is_instance_valid(sp):
			if is_instance_valid(sp):
				sp.queue_free()
			_spell_vfx.remove_at(i)
			continue
		var u: float = t / dur
		var fi: int = clampi(int(floor(u * 4.0)), 0, 3)
		var tex: Texture2D = _vfx_frame_cache.get("%s:%d:%d" % [str(v["sheet"]), int(v["row"]), fi]) as Texture2D
		if tex != null:
			sp.texture = tex
		sp.modulate.a = 1.0 - maxf(0.0, (u - 0.55) / 0.45)
