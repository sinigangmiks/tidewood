extends GutTest

## Headless GUT tests for Tidewood v0.5.0 (True 2D Open World + Milestone 4):
## 2D (cx,cy) chunk streaming, biome variety & open north trail/bridge,
## companion auto-chore chest deposits, autopilot priority & manual override,
## fog-of-war discovery, Waystone cap (5 max), and Trader Tide-Coin transactions.


func before_each() -> void:
	SaveManager.reset_world_state(4082026)
	TimeManager.reset_clock(1, 10.5)
	GameConfig.set_outfit(-1)


func test_2d_chunk_streaming_and_biomes_all_directions() -> void:
	var cm := ChunkManager.new()
	var active: Array[Vector2i] = cm.get_active_chunk_coords_2d(Vector2(320.0, 160.0))
	assert_eq(active.size(), 15, "5x3 (RX=2, RY=1) active 2D chunk window should load 15 chunks.")
	assert_true(active.has(Vector2i(1, 0)), "Camp chunk (1,0) active.")
	assert_true(active.has(Vector2i(1, -1)), "Northern chunk (1,-1) active.")
	assert_true(active.has(Vector2i(1, 1)), "Southern ocean chunk (1,1) active.")
	assert_true(active.has(Vector2i(-1, 0)), "Western chunk (-1,0) active.")
	assert_true(active.has(Vector2i(3, 0)), "Eastern chunk (3,0) active.")
	cm.free()

	# Verify deterministic 2D biome variety & zero north trail blockage
	var north_chunk: Dictionary = ChunkManager.generate_chunk_data(4082026, 1, -1)
	assert_eq(str(north_chunk["key"]), "1,-1")
	var far_north: int = ChunkManager.get_biome(4082026, 20, -14)
	var beach: int = ChunkManager.get_biome(4082026, 20, 14)
	var ocean: int = ChunkManager.get_biome(4082026, 20, 24)
	assert_eq(far_north, ChunkManager.Biome.DEEP_REDWOOD)
	assert_eq(beach, ChunkManager.Biome.BEACH)
	assert_eq(ocean, ChunkManager.Biome.OCEAN_DEEP)

	# Verify open north trail & wooden plank bridge over northern river
	assert_true(ChunkManager.is_main_trail_tile(19, 3), "Open north pass must exist directly above camp.")
	var ry: int = ChunkManager.get_river_center_y(19, 4082026)
	assert_true(ChunkManager.is_river_tile(19, ry, 4082026))
	assert_true(ChunkManager.is_bridge_tile(19, ry, 4082026), "Wooden bridge must span river along main north trail.")


func test_curved_coastline_and_offshore_islet() -> void:
	var cove_shore: int = ChunkManager.get_curved_shore_row(20, TimeManager.TideState.LOW, 4082026)
	assert_eq(cove_shore, 17, "Starter cove beach stays gentle right under camp.")
	var varied: bool = false
	for x in range(-20, 60, 5):
		if ChunkManager.get_curved_shore_row(x, TimeManager.TideState.LOW, 4082026) != cove_shore:
			varied = true
			break
	assert_true(varied, "Outer coastline curves into real bays and peninsulas.")
	assert_true(ChunkManager.is_offshore_islet(4, cove_shore + 7, cove_shore, 4082026))


func test_companion_chore_deposits_into_storage_chest() -> void:
	var chest_tile := Vector2i(19, 8)
	SaveManager.set_structure(chest_tile, {"id": "chest", "tier": 1, "hp": 80.0, "max_hp": 80.0, "items": {}})

	var ollie := CompanionAgent.new()
	ollie.setup("ollie", Vector2(300, 160), Vector2(320, 152), 1)
	var deposited: bool = ollie.execute_deposit_into_camp(ChunkManager.CAMP_HEARTH_TILE)
	assert_true(deposited)
	var total_wood_or_fish: int = SaveManager.get_total_item_count_with_chests("driftwood", ChunkManager.CAMP_HEARTH_TILE) + SaveManager.get_total_item_count_with_chests("raw_fish", ChunkManager.CAMP_HEARTH_TILE)
	assert_gte(total_wood_or_fish, 1, "Ollie chore deposit must store driftwood or silver fish inside camp chest.")
	ollie.free()

	var fenn := CompanionAgent.new()
	fenn.setup("fenn", Vector2(330, 160), Vector2(320, 152), 2)
	fenn.execute_deposit_into_camp(ChunkManager.CAMP_HEARTH_TILE)
	assert_gte(SaveManager.get_total_item_count_with_chests("berries", ChunkManager.CAMP_HEARTH_TILE), 1, "Fenn deposits berries.")
	fenn.free()


func test_autopilot_priority_and_manual_override() -> void:
	var ap := AutopilotManager.new()
	ap.toggle_flag("work")
	ap.toggle_flag("fight")
	ap.toggle_flag("home")

	# Priority: Auto-Home > Auto-Fight > Auto-Work
	assert_eq(ap.resolve_priority(true, true, true), AutopilotManager.Mode.HOME)
	ap.toggle_flag("home")
	assert_eq(ap.resolve_priority(true, true, false), AutopilotManager.Mode.FIGHT)
	assert_eq(ap.resolve_priority(false, true, false), AutopilotManager.Mode.WORK)

	# Instant manual override clears ALL flags
	assert_true(ap.clear_all_on_manual_input())
	assert_false(ap.auto_fight)
	assert_false(ap.auto_work)
	assert_false(ap.auto_home)
	assert_eq(ap.active_mode, AutopilotManager.Mode.NONE)


func test_fog_of_war_waystone_cap_and_trader_transactions() -> void:
	assert_eq(SaveManager.get_discovered_chunk_count(), 0)
	assert_true(SaveManager.mark_chunk_discovered(1, 0))
	assert_false(SaveManager.mark_chunk_discovered(1, 0), "Rediscovering same chunk returns false.")
	assert_true(SaveManager.mark_chunk_discovered(1, -1))
	assert_eq(SaveManager.get_discovered_chunk_count(), 2)

	# Waystones strictly capped at 5
	for i in range(5):
		assert_true(SaveManager.register_waystone(Vector2i(10 + i * 3, 10), "WS %d" % i, i == 0))
	assert_false(SaveManager.register_waystone(Vector2i(40, 10), "WS Overflow", true), "6th Waystone must be blocked.")
	assert_eq(SaveManager.get_waystones_list().size(), 5)

	# Trader buy, sell, and rare outfit unlock
	SaveManager.coins = 50
	var bres: Dictionary = TraderCatalog.buy_item("driftwood", 5, 8)
	assert_true(bool(bres["ok"]))
	assert_eq(SaveManager.coins, 42)
	assert_eq(SaveManager.get_item_count("driftwood"), 5)

	var sres: Dictionary = TraderCatalog.sell_item("driftwood", 3, 4)
	assert_true(bool(sres["ok"]))
	assert_eq(SaveManager.coins, 46)
	assert_eq(SaveManager.get_item_count("driftwood"), 2)

	var ores: Dictionary = TraderCatalog.buy_item("outfit_scout", 1, 32, "rare_outfit_scout")
	assert_true(bool(ores["ok"]))
	assert_eq(GameConfig.active_outfit_index, 1, "Buying outfit unlocks and equips it.")
	var dup_rare: Dictionary = TraderCatalog.buy_item("outfit_scout", 1, 32, "rare_outfit_scout")
	assert_false(bool(dup_rare["ok"]), "Rare stock item cannot be bought twice.")
