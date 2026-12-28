class_name CombatProfiles
extends RefCounted

## Standardized Combat Range Profiles & Tactical Constants for Tidewood v1.3.0.
## Ensures distinct Melee vs Ranged roles, 8-slot surrounding melee fanout,
## ranged kite/strafe buffer, line-of-sight checks, and 320px enemy leash range.

const MELEE_MIN_RANGE: float = 26.0
const MELEE_MAX_RANGE: float = 34.0
const MELEE_STRIKE_RADIUS: float = 34.0

const RANGED_MIN_RANGE: float = 95.0
const RANGED_MAX_RANGE: float = 140.0
const RANGED_KITE_BUFFER: float = 55.0

const ENEMY_LEASH_RANGE: float = 320.0
const ENEMY_SLOT_COUNT: int = 8
const ENEMY_SLOT_RADIUS: float = 26.0

const HITSTOP_DURATION: float = 0.04
const HIT_FLASH_DURATION: float = 0.09
const KNOCKBACK_DIST: float = 10.0


static func is_hero_ranged(hero_id: String) -> bool:
	return hero_id == "fox_spy" or hero_id == "witch"


static func get_hero_profile(hero_id: String) -> Dictionary:
	if is_hero_ranged(hero_id):
		return {
			"ranged": true,
			"min_range": RANGED_MIN_RANGE,
			"max_range": RANGED_MAX_RANGE,
			"kite_buffer": RANGED_KITE_BUFFER,
			"damage": 38.0 if hero_id == "fox_spy" else 48.0,
		}
	return {
		"ranged": false,
		"min_range": MELEE_MIN_RANGE,
		"max_range": MELEE_MAX_RANGE,
		"kite_buffer": 0.0,
		"damage": 24.0 if hero_id == "red_panda" else 20.0,
	}


static func get_surround_slot_pos(target_pos: Vector2, slot_index: int, radius: float = ENEMY_SLOT_RADIUS) -> Vector2:
	var idx: int = posmod(slot_index, ENEMY_SLOT_COUNT)
	var angle: float = (TAU / float(ENEMY_SLOT_COUNT)) * float(idx)
	# Slight 2.5D vertical flattening so surrounding circle reads naturally on oblique ground
	return target_pos + Vector2(cos(angle) * radius, sin(angle) * radius * 0.72)


static func has_line_of_sight(world_state: PhysicsDirectSpaceState2D, from_pos: Vector2, to_pos: Vector2, collision_mask: int = 1) -> bool:
	if world_state == null:
		return true
	var q := PhysicsRayQueryParameters2D.create(from_pos, to_pos, collision_mask)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var hit: Dictionary = world_state.intersect_ray(q)
	return hit.is_empty()
