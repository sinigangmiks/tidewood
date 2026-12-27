class_name TraderCatalog
extends RefCounted

## Wandering Trader & Herbalist shop catalog for Tidewood Milestone 4 (UI-09 / M4-04).
## Uses SaveManager.coins (Tide-Coins) for Buy, Sell, and Rare Blueprint/Outfit stock.

const TRADERS: Dictionary = {
	"merchant": {
		"name": "OLD SALT MERCHANT",
		"greeting": "Fair winds! Trade planks, fish, or rare charts.",
		"portrait": "res://assets/art_sliced/ui/ui_09/r0_c0.png",
		"buy": [
			{"item": "driftwood", "qty": 5, "price": 8},
			{"item": "redwood_log", "qty": 3, "price": 12},
			{"item": "stone", "qty": 5, "price": 10},
			{"item": "iron_ore", "qty": 3, "price": 18},
			{"item": "flax_reeds", "qty": 4, "price": 10},
			{"item": "brass_gear", "qty": 2, "price": 22},
		],
		"sell": [
			{"item": "raw_fish", "qty": 1, "price": 7},
			{"item": "grilled_fish", "qty": 1, "price": 12},
			{"item": "pearl_shell", "qty": 1, "price": 15},
			{"item": "driftwood", "qty": 3, "price": 4},
			{"item": "iron_ingot", "qty": 1, "price": 18},
		],
		"rare": [
			{"id": "rare_rowboat", "item": "rowboat", "qty": 1, "price": 40, "label": "Rowboat Deed"},
			{"id": "rare_outfit_scout", "item": "outfit_scout", "qty": 1, "price": 32, "label": "Scout Vest"},
			{"id": "rare_waystone_kit", "item": "waystone_kit", "qty": 1, "price": 35, "label": "Waystone Kit"},
		],
	},
	"herbalist": {
		"name": "COASTAL HERBALIST",
		"greeting": "Fresh tonics, kelp, and forest-woven cloaks!",
		"portrait": "res://assets/art_sliced/ui/ui_09/r0_c1.png",
		"buy": [
			{"item": "berries", "qty": 5, "price": 8},
			{"item": "tubers", "qty": 4, "price": 10},
			{"item": "moon_kelp", "qty": 2, "price": 16},
			{"item": "healing_tonic", "qty": 1, "price": 20},
			{"item": "stamina_tonic", "qty": 1, "price": 16},
		],
		"sell": [
			{"item": "berries", "qty": 3, "price": 5},
			{"item": "resin", "qty": 1, "price": 10},
			{"item": "moon_kelp", "qty": 1, "price": 9},
			{"item": "sea_crystal", "qty": 1, "price": 20},
		],
		"rare": [
			{"id": "rare_outfit_trapper", "item": "outfit_trapper", "qty": 1, "price": 36, "label": "Trapper Poncho"},
			{"id": "rare_outfit_rune", "item": "outfit_rune", "qty": 1, "price": 60, "label": "Rune Mantle"},
			{"id": "rare_rune_core", "item": "rune_core", "qty": 1, "price": 38, "label": "Rune Core"},
		],
	},
}


static func buy_item(item_id: String, qty: int, price: int, rare_id: String = "") -> Dictionary:
	if not rare_id.is_empty() and bool(SaveManager.trader_bought_rare.get(rare_id, false)):
		return {"ok": false, "reason": "Already purchased."}
	if not SaveManager.spend_coins(price):
		return {"ok": false, "reason": "Need %d Tide-Coins." % price}
	SaveManager.add_item(item_id, qty)
	if not rare_id.is_empty():
		SaveManager.trader_bought_rare[rare_id] = true
	if item_id == "waystone_kit":
		SaveManager.add_item("stone", 4)
		SaveManager.add_item("sea_crystal", 1)
	if item_id.begins_with("outfit_") and RecipeCatalog.ITEM_INFO.has(item_id):
		var oi: int = int((RecipeCatalog.ITEM_INFO[item_id] as Dictionary).get("outfit_idx", -1))
		if oi >= 0:
			GameConfig.unlock_outfit(oi)
			GameConfig.set_outfit(oi)
	return {"ok": true, "item": item_id, "qty": qty}


static func sell_item(item_id: String, qty: int, price: int) -> Dictionary:
	if not SaveManager.consume_item(item_id, qty):
		return {"ok": false, "reason": "Need %dx %s." % [qty, RecipeCatalog.get_item_name(item_id)]}
	SaveManager.add_coins(price)
	return {"ok": true, "item": item_id, "qty": qty, "coins": price}
