class_name HarvestNode
extends StaticBody2D

## Harvestable M1-01 resource node or ADD-04 Low-Tide beach discovery.
## Emits hit flash, squash tween, M3-11 chop/mine sparks, and updates SaveManager.

signal harvested(item_id: String, qty: int, display_name: String)

var chunk_key: String = ""
var node_id: String = ""
var kind: String = "resource"  # "resource" or "loot"
var item_id: String = "wood"
var item_qty: int = 1
var display_name: String = "Resource"
var hits_left: int = 2
var is_stone_like: bool = false
var opened_texture: Texture2D = null
var already_harvested: bool = false

var _sprite: Sprite2D = null
var _shadow: Sprite2D = null
var _spark_tex: Texture2D = null


func setup_resource(c_key: String, n_id: String, rtype: String, def: Dictionary) -> void:
	chunk_key = c_key
	node_id = n_id
	kind = "resource"
	item_id = str(def["item"])
	item_qty = int(def["qty"])
	display_name = str(def["label"])
	hits_left = int(def["hp"])
	is_stone_like = (rtype in ["iron_ore", "copper_ore", "boulder"])
	_spark_tex = load("res://assets/art_sliced/vfx/m3_11/r2_c2.png" if is_stone_like else "res://assets/art_sliced/vfx/m3_11/r2_c0.png") as Texture2D
	if rtype in ["pine_sapling", "young_pine", "driftwood"]:
		opened_texture = load("res://assets/art_sliced/props/m1_10/r0_c0.png") as Texture2D
	elif rtype == "berry_bush":
		opened_texture = load("res://assets/art_sliced/props/m1_10/r0_c1.png") as Texture2D
	elif is_stone_like:
		opened_texture = load("res://assets/art_sliced/props/m1_10/r0_c2.png") as Texture2D
	else:
		opened_texture = load("res://assets/art_sliced/props/m1_10/r0_c3.png") as Texture2D

	_shadow = Sprite2D.new()
	_shadow.texture = load("res://assets/art_sliced/vfx/m0_07/shadow_sm.png") as Texture2D
	_shadow.modulate = Color(1, 1, 1, 0.55)
	_shadow.position = Vector2(0, -1)
	_shadow.z_index = -1
	add_child(_shadow)

	_sprite = Sprite2D.new()
	_sprite.texture = load(str(def["tex"])) as Texture2D
	_sprite.offset = Vector2(0, -14)
	add_child(_sprite)

	if bool(def.get("solid", false)):
		var cs := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 6.5
		cs.shape = circle
		cs.position = Vector2(0, -3)
		add_child(cs)


func setup_low_tide_loot(c_key: String, l_id: String, def: Dictionary, is_opened: bool) -> void:
	chunk_key = c_key
	node_id = l_id
	kind = "loot"
	item_id = str(def["item"])
	item_qty = int(def["qty"])
	display_name = str(def["label"])
	hits_left = 0 if is_opened else 1
	already_harvested = is_opened
	is_stone_like = true
	opened_texture = load(str(def["opened"])) as Texture2D
	_spark_tex = load("res://assets/art_sliced/vfx/m3_11/r0_c3.png") as Texture2D

	_shadow = Sprite2D.new()
	_shadow.texture = load("res://assets/art_sliced/vfx/m0_07/shadow_sm.png") as Texture2D
	_shadow.modulate = Color(1, 1, 1, 0.45)
	_shadow.position = Vector2(0, -1)
	_shadow.z_index = -1
	add_child(_shadow)

	_sprite = Sprite2D.new()
	_sprite.texture = opened_texture if is_opened else (load(str(def["intact"])) as Texture2D)
	_sprite.offset = Vector2(0, -12)
	add_child(_sprite)


func set_tide_exposed(exposed: bool) -> void:
	if kind != "loot":
		return
	visible = exposed


func interact() -> bool:
	if already_harvested or not visible:
		return false

	hits_left -= 1
	if is_stone_like:
		AudioManager.play_harvest_stone()
	else:
		AudioManager.play_harvest_wood()
	_spawn_spark()
	_play_hit_bounce()

	if hits_left <= 0:
		already_harvested = true
		SaveManager.add_item(item_id, item_qty)
		if kind == "loot":
			SaveManager.record_harvested_loot(chunk_key, node_id)
			if opened_texture != null and _sprite != null:
				_sprite.texture = opened_texture
		else:
			SaveManager.record_removed_node(chunk_key, node_id)
			if opened_texture != null and _sprite != null:
				_sprite.texture = opened_texture
				_sprite.scale = Vector2(0.85, 0.85)
				_sprite.offset = Vector2(0, -10)
				for ch in get_children():
					if ch is CollisionShape2D:
						(ch as CollisionShape2D).disabled = true
			else:
				queue_free()
		harvested.emit(item_id, item_qty, display_name)
		return true
	return false


func _play_hit_bounce() -> void:
	if _sprite == null:
		return
	var tw: Tween = create_tween()
	tw.tween_property(_sprite, "scale", Vector2(1.18, 0.84), 0.06)
	tw.tween_property(_sprite, "scale", Vector2(0.95, 1.06), 0.07)
	tw.tween_property(_sprite, "scale", Vector2.ONE, 0.07)


func _spawn_spark() -> void:
	if _spark_tex == null or get_parent() == null:
		return
	var sp := Sprite2D.new()
	sp.texture = _spark_tex
	sp.global_position = global_position + Vector2(0, -10)
	sp.scale = Vector2(0.55, 0.55)
	sp.z_index = 4
	get_parent().add_child(sp)
	var tw: Tween = sp.create_tween()
	tw.tween_property(sp, "position:y", sp.position.y - 10.0, 0.28)
	tw.parallel().tween_property(sp, "modulate:a", 0.0, 0.28)
	tw.tween_callback(sp.queue_free)
