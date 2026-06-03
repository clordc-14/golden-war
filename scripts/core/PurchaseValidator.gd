extends RefCounted
class_name PurchaseValidator

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")


static func validate_buy_item(room: Dictionary, player_id: String, item: String, config: Dictionary) -> Dictionary:
	if not is_buyable_item(item):
		return _validation(false, "未知购买项")

	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return _validation(false, "未知玩家")

	var player: Dictionary = players[player_id]
	var inventory: Dictionary = player.get("inventory", {})

	if item == ActionTypesScript.ITEM_BULLET and int(inventory.get("gun", 0)) <= 0:
		return _validation(false, "需要先拥有枪")
	if item == ActionTypesScript.ITEM_CANNONBALL and int(inventory.get("cannon", 0)) <= 0:
		return _validation(false, "需要先拥有大炮")
	if item == ActionTypesScript.ITEM_SUBSTITUTE_SHIELD and int(inventory.get("substitute", 0)) <= 0:
		return _validation(false, "需要先拥有替身")

	var inventory_key := inventory_key_for_item(item)
	var current_count := int(inventory.get(inventory_key, 0))
	if current_count >= item_cap(config, item):
		return _validation(false, "已达到持有上限")

	var price := item_price(config, item)
	if int(player.get("money", 0)) < price:
		return _validation(false, "金钱不足")

	return _validation(true)


static func is_buyable_item(item: String) -> bool:
	return [
		ActionTypesScript.ITEM_KNIFE,
		ActionTypesScript.ITEM_SHIELD,
		ActionTypesScript.ITEM_GUN,
		ActionTypesScript.ITEM_BULLET,
		ActionTypesScript.ITEM_SHOVEL,
		ActionTypesScript.ITEM_BOX,
		ActionTypesScript.ITEM_CANNON,
		ActionTypesScript.ITEM_CANNONBALL,
		ActionTypesScript.ITEM_SUBSTITUTE,
		ActionTypesScript.ITEM_COMPANY,
		ActionTypesScript.ITEM_KEY,
		ActionTypesScript.ITEM_SUBSTITUTE_SHIELD,
	].has(item)


static func inventory_key_for_item(item: String) -> String:
	if item == ActionTypesScript.ITEM_BULLET:
		return "bullets"
	if item == ActionTypesScript.ITEM_CANNONBALL:
		return "cannonballs"
	return item


static func item_price(config: Dictionary, item: String) -> int:
	var prices: Dictionary = config.get("prices", {})
	return int(prices.get(item, default_item_price(item)))


static func item_cap(config: Dictionary, item: String) -> int:
	var caps: Dictionary = config.get("caps", {})
	return int(caps.get(inventory_key_for_item(item), default_item_cap(item)))


static func default_item_price(item: String) -> int:
	match item:
		ActionTypesScript.ITEM_KNIFE:
			return 1
		ActionTypesScript.ITEM_SHIELD:
			return 1
		ActionTypesScript.ITEM_GUN:
			return 2
		ActionTypesScript.ITEM_BULLET:
			return 1
		ActionTypesScript.ITEM_SHOVEL:
			return 3
		ActionTypesScript.ITEM_BOX:
			return 2
		ActionTypesScript.ITEM_CANNON:
			return 5
		ActionTypesScript.ITEM_CANNONBALL:
			return 2
		ActionTypesScript.ITEM_SUBSTITUTE:
			return 6
		ActionTypesScript.ITEM_COMPANY:
			return 10
		ActionTypesScript.ITEM_KEY:
			return 1
		ActionTypesScript.ITEM_SUBSTITUTE_SHIELD:
			return 1
		_:
			return 0


static func default_item_cap(item: String) -> int:
	match item:
		ActionTypesScript.ITEM_BULLET:
			return 3
		ActionTypesScript.ITEM_KNIFE:
			return 1
		ActionTypesScript.ITEM_SHIELD:
			return 1
		ActionTypesScript.ITEM_GUN:
			return 1
		ActionTypesScript.ITEM_SHOVEL:
			return 1
		ActionTypesScript.ITEM_BOX:
			return 1
		ActionTypesScript.ITEM_CANNON:
			return 1
		ActionTypesScript.ITEM_CANNONBALL:
			return 1
		ActionTypesScript.ITEM_SUBSTITUTE:
			return 1
		ActionTypesScript.ITEM_COMPANY:
			return 1
		ActionTypesScript.ITEM_KEY:
			return 1
		ActionTypesScript.ITEM_SUBSTITUTE_SHIELD:
			return 1
		_:
			return 0


static func item_label(item: String) -> String:
	match item:
		ActionTypesScript.ITEM_KNIFE:
			return "小刀"
		ActionTypesScript.ITEM_SHIELD:
			return "盾牌"
		ActionTypesScript.ITEM_GUN:
			return "枪"
		ActionTypesScript.ITEM_BULLET:
			return "子弹"
		ActionTypesScript.ITEM_SHOVEL:
			return "铲子"
		ActionTypesScript.ITEM_BOX:
			return "箱子"
		ActionTypesScript.ITEM_CANNON:
			return "大炮"
		ActionTypesScript.ITEM_CANNONBALL:
			return "炮弹"
		ActionTypesScript.ITEM_SUBSTITUTE:
			return "替身"
		ActionTypesScript.ITEM_COMPANY:
			return "公司"
		ActionTypesScript.ITEM_KEY:
			return "钥匙"
		ActionTypesScript.ITEM_SUBSTITUTE_SHIELD:
			return "替身盾牌"
		_:
			return item


static func _validation(ok: bool, reason: String = "") -> Dictionary:
	return {
		"ok": ok,
		"reason": reason,
	}
