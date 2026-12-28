class_name CombatManager
extends Node2D

## Tidewood v1.4.0 — Clean Zero-Orbit Combat Manager with 16-Relic Synergy System,
## One-Shot Animated VFX Bursts (`v140/anim_vfx_bursts/`), Duo Resonance Announcements,
## World-Floor Loot Drops, XP Progression & Enemy Projectiles.
## ZERO permanent orbiting/spinning sprites around the hero!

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

var relic_system: RelicSystem = RelicSystem.new()
var owned_relics: Dictionary = {
	"stormfang_totem": 1,
	"tidebreaker_conch": 1,
}
var level: int = 1
var xp: int = 0
var xp_to_next: int = 40
var coins: int = 0
var trophies: int = 0
var blueprints: int = 0
var bark_shield_hp: float = 0.0

var _auto_strike_cd: float = 0.0
var _drops: Array[Dictionary] = []
var _enemy_projectiles: Array[Dictionary] = []
var _burst_vfx: Array[Dictionary] = []
var _unshaded_add_mat: CanvasItemMaterial = null
var _boss_ref: Node2D = null
var _extra_boss_refs: Array[Node2D] = []
var _rng := RandomNumberGenerator.new()
var camp_safe_center: Vector2 = Vector2(320.0, 152.0)
var camp_safe_radius: float = 132.0
var build_mode_active: bool = false
var _burst_cache: Dictionary = {} # key -> Array[Texture2D]
var _static_vfx_cache: Dictionary = {}
var _drop_tex_cache: Dictionary = {}
var _proj_tex_cache: Dictionary = {}


func _ready() -> void:
	_rng.seed = 2026140
	_unshaded_add_mat = CanvasItemMaterial.new()
	_unshaded_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_unshaded_add_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_cache_textures()


func _cache_textures() -> void:
	for k_var in DROP_TEXTURES.keys():
		var p: String = str(DROP_TEXTURES[k_var])
		if ResourceLoader.exists(p):
			_drop_tex_cache[str(k_var)] = load(p) as Texture2D
	for bname in ["lightning", "tidal_wave", "taunt_ember", "sanctuary_heal"]:
		var arr: Array[Texture2D] = []
		for i in range(4):
			var bp: String = "res://assets/art_sliced/v140/anim_vfx_bursts/%s_%d.png" % [bname, i]
			if ResourceLoader.exists(bp):
				arr.append(load(bp) as Texture2D)
		_burst_cache[bname] = arr
	for sname in ["proc_cinderbrand_ring", "proc_mistveil_smoke", "proc_chain_lightning", "proc_tidal_wave", "chubby_bark_shield", "chubby_taunt_ring", "fenn_ambush_mark", "fenn_pounce_slash", "ollie_field_ration", "ollie_repair_burst", "wisp_heal_ring", "wisp_sanctuary_ward", "synergy_tempest_surge", "synergy_wildfire_pack"]:
		var sp: String = "res://assets/art_sliced/v140/vfx_static/%s.png" % sname
		if ResourceLoader.exists(sp):
			_static_vfx_cache[sname] = load(sp) as Texture2D


func _exit_tree() -> void:
	_drops.clear()
	_enemy_projectiles.clear()
	_burst_vfx.clear()
	_burst_cache.clear()
	_static_vfx_cache.clear()
	_drop_tex_cache.clear()
	_proj_tex_cache.clear()
	_unshaded_add_mat = null
	_boss_ref = null


func get_orbit_sprite_count() -> int:
	# Permanent guarantee: ZERO spinning/orbiting sprites ever attached to hero!
	return 0


func are_relics_deployed() -> bool:
	return false


func trigger_weapon_drawn(_duration: float = 5.0) -> void:
	pass


func bind_boss(boss_node: Node2D) -> void:
	_boss_ref = boss_node


func bind_extra_boss(boss_node: Node2D) -> void:
	if boss_node != null and not _extra_boss_refs.has(boss_node):
		_extra_boss_refs.append(boss_node)


func damage_boss(amount: float) -> void:
	boss_damaged.emit(amount)


func grant_relic(relic_id: String, player_pos: Vector2) -> void:
	relic_system.equip_or_upgrade(relic_id)
	owned_relics[relic_id] = relic_system.get_rank(relic_id)
	spawn_animated_burst("sanctuary_heal", player_pos + Vector2(0, -12), 1.05, 0.48)
	var reson_now: Array[Dictionary] = relic_system.get_active_resonances()
	if not reson_now.is_empty():
		synergy_triggered.emit(str(reson_now[0]["name"]), player_pos)
	AudioManager.play_craft_done()


func gain_xp(amount: int) -> bool:
	xp += maxi(0, amount)
	var leveled: bool = false
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = int(round(float(xp_to_next) * 1.38))
		leveled = true
		var choices: Array[Dictionary] = relic_system.roll_upgrade_choices(3)
		level_up_ready.emit(choices)
	xp_changed.emit(xp, xp_to_next, level)
	return leveled


func apply_damage_to_player(amount: float) -> float:
	if relic_system.stealth_timer > 0.0:
		return 0.0
	var rem: float = amount
	var absorbed: bool = false
	if bark_shield_hp > 0.0:
		var blk: float = minf(bark_shield_hp, rem)
		bark_shield_hp -= blk
		rem -= blk
		absorbed = blk > 0.0
	SaveManager.player_hp = maxf(0.0, SaveManager.player_hp - rem)
	player_damaged.emit(SaveManager.player_hp, absorbed)
	return rem


func get_turret_rate_multiplier() -> float:
	return 1.0 + (0.14 if relic_system.has_relic("hearthstone_amulet") else 0.0)


func get_move_speed_multiplier() -> float:
	return 1.0 + (0.10 if relic_system.has_relic("phantom_fox_mask") else 0.0)


func trigger_strike_procs(target_pos: Vector2, swarm: SwarmManager, is_crit: bool = false) -> void:
	var procs: Array[Dictionary] = relic_system.on_player_strike(is_crit)
	for pr in procs:
		var vfx_nm: String = str(pr["vfx"])
		var dmg: float = float(pr["dmg"])
		var rad: float = float(pr["radius"])
		var res_nm: String = str(pr.get("resonance", ""))
		if vfx_nm == "lightning" or vfx_nm == "tidal_wave" or vfx_nm == "taunt_ember" or vfx_nm == "sanctuary_heal":
			spawn_animated_burst(vfx_nm, target_pos + Vector2(0, -14), 0.96, 0.42)
		else:
			spawn_static_proc("proc_cinderbrand_ring" if vfx_nm == "cinderbrand" else "proc_mistveil_smoke", target_pos + Vector2(0, -10), 0.85, 0.36)
		if not res_nm.is_empty():
			synergy_triggered.emit(res_nm, target_pos)
		if swarm != null and dmg > 0.0:
			var hits: PackedInt32Array = swarm.spatial_hash.query_radius(target_pos, rad)
			for hid in hits:
				swarm.apply_damage(hid, dmg, Vector2.ZERO, vfx_nm == "tidal_wave", false, vfx_nm == "cinderbrand")


func trigger_dodge_procs(player_pos: Vector2, swarm: SwarmManager) -> void:
	var procs: Array[Dictionary] = relic_system.on_player_dodge()
	for pr in procs:
		var vfx_nm: String = str(pr["vfx"])
		if vfx_nm == "tidal_wave":
			spawn_animated_burst("tidal_wave", player_pos + Vector2(0, -10), 1.05, 0.42)
		else:
			spawn_static_proc("proc_mistveil_smoke", player_pos + Vector2(0, -10), 0.92, 0.40)
		var dmg: float = float(pr["dmg"])
		var rad: float = float(pr["radius"])
		var push: float = float(pr["push"])
		if swarm != null and (dmg > 0.0 or push != 0.0):
			for eid in swarm.spatial_hash.query_radius(player_pos, rad):
				var epos: Vector2 = swarm.spatial_hash.get_position_of(eid)
				var kdir: Vector2 = (epos - player_pos).normalized() * (1.0 if push >= 0.0 else -1.0)
				swarm.apply_damage(eid, dmg, kdir, true, true, false)


func spawn_animated_burst(burst_name: String, pos: Vector2, sc: float = 0.92, dur: float = 0.44) -> void:
	var frames: Array = _burst_cache.get(burst_name, []) as Array
	if frames.is_empty():
		return
	var sp := Sprite2D.new()
	sp.texture = frames[0] as Texture2D
	sp.position = pos
	sp.scale = Vector2.ONE * sc
	sp.z_index = 6
	sp.material = _unshaded_add_mat
	add_child(sp)
	_burst_vfx.append({"node": sp, "frames": frames, "t": 0.0, "dur": dur, "static": false})


func spawn_static_proc(static_name: String, pos: Vector2, sc: float = 0.85, dur: float = 0.42) -> void:
	var tex: Texture2D = _static_vfx_cache.get(static_name) as Texture2D
	if tex == null:
		return
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.position = pos
	sp.scale = Vector2.ONE * sc
	sp.z_index = 6
	sp.material = _unshaded_add_mat
	add_child(sp)
	_burst_vfx.append({"node": sp, "frames": [], "t": 0.0, "dur": dur, "static": true})


func trigger_spell_vfx(row: int, pos: Vector2, scale_val: float = 0.95) -> void:
	var map_names: Array[String] = ["lightning", "taunt_ember", "tidal_wave", "sanctuary_heal"]
	spawn_animated_burst(map_names[clampi(row, 0, 3)], pos, scale_val, 0.42)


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
	sp.scale = Vector2(0.55, 0.55)
	sp.z_index = 4
	sp.material = _unshaded_add_mat
	add_child(sp)
	_enemy_projectiles.append({"node": sp, "pos": start_pos, "vel": dir * 108.0, "dmg": dmg, "life": 2.4})


func trigger_manual_strike(player_pos: Vector2, swarm: SwarmManager) -> bool:
	return _perform_melee_strike(player_pos, swarm, 1.3)


func step_combat(delta: float, player_pos: Vector2, swarm: SwarmManager) -> void:
	relic_system.step(delta)
	_auto_strike_cd = maxf(0.0, _auto_strike_cd - delta)
	if relic_system.has_relic("hearthstone_amulet") and player_pos.distance_to(camp_safe_center) <= 96.0:
		SaveManager.player_hp = minf(100.0, SaveManager.player_hp + 2.0 * delta)
	_tick_drops(delta, player_pos)
	_tick_enemy_projectiles(delta, player_pos)
	_tick_burst_vfx(delta)


func _perform_melee_strike(player_pos: Vector2, swarm: SwarmManager, mult: float) -> bool:
	var sword_bonus: float = 10.0 if SaveManager.get_item_count("iron_sword") > 0 else 0.0
	var dmg: float = (18.0 + sword_bonus) * mult
	var hit_any: bool = false
	var last_pos: Vector2 = player_pos
	if swarm != null:
		var near_ids: PackedInt32Array = swarm.spatial_hash.query_radius(player_pos, 38.0)
		for eid in near_ids:
			var epos: Vector2 = swarm.spatial_hash.get_position_of(eid)
			swarm.apply_damage(eid, dmg, (epos - player_pos), false, false, false)
			last_pos = epos
			hit_any = true
	if _boss_ref != null and _boss_ref.visible and bool(_boss_ref.call("is_alive")) and player_pos.distance_to(_boss_ref.global_position) <= 48.0:
		boss_damaged.emit(dmg)
		last_pos = _boss_ref.global_position
		hit_any = true
	if hit_any:
		AudioManager.play_harvest_stone()
		trigger_strike_procs(last_pos, swarm, false)
	return hit_any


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
		if dist < 64.0:
			sp.position = sp.position.move_toward(player_pos, 118.0 * delta)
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


func _tick_burst_vfx(delta: float) -> void:
	for i in range(_burst_vfx.size() - 1, -1, -1):
		var v: Dictionary = _burst_vfx[i]
		var sp: Sprite2D = v["node"] as Sprite2D
		var t: float = float(v["t"]) + delta
		var dur: float = float(v["dur"])
		v["t"] = t
		if t >= dur or not is_instance_valid(sp):
			if is_instance_valid(sp):
				sp.queue_free()
			_burst_vfx.remove_at(i)
			continue
		var u: float = t / dur
		if not bool(v["static"]):
			var frames: Array = v["frames"] as Array
			var fi: int = clampi(int(floor(u * float(frames.size()))), 0, frames.size() - 1)
			sp.texture = frames[fi] as Texture2D
		else:
			sp.scale *= (1.0 + 0.35 * delta)
		sp.modulate.a = 1.0 - maxf(0.0, (u - 0.5) / 0.5)
