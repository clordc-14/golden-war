extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")


func _init() -> void:
	var failed := false
	failed = not _test_earn_action_advances_round() or failed
	failed = not _test_buy_gun_grants_bullet() or failed
	failed = not _test_multiple_action_players_resolve_after_all_submit() or failed
	failed = not _test_purchase_validation_reasons() or failed

	if failed:
		print("Economy flow tests failed.")
		quit(1)
	else:
		print("Economy flow tests passed.")
		quit(0)


func _test_earn_action_advances_round() -> bool:
	var state := GameStateScript.new()
	var room := _make_two_player_action_room(state)
	state.submit_action(room, "P1", {"type": ActionTypesScript.ACTION_EARN, "payload": {}}, {})
	var player: Dictionary = room["players"]["P1"]
	return (
		_expect(int(player.get("money", 0)) == 1, "earn adds one money")
		and _expect(room.get("phase") == ActionTypesScript.PHASE_RPS_SELECT, "earn resolves into next RPS phase")
		and _expect(int(room.get("round", 0)) == 2, "earn advances to next round")
	)


func _test_buy_gun_grants_bullet() -> bool:
	var state := GameStateScript.new()
	var room := _make_two_player_action_room(state)
	room["players"]["P1"]["money"] = 2

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_BUY,
		"payload": {"item": ActionTypesScript.ITEM_GUN},
	}, {})

	var player: Dictionary = room["players"]["P1"]
	var inventory: Dictionary = player.get("inventory", {})
	return (
		_expect(int(player.get("money", 0)) == 0, "buying gun spends two money")
		and _expect(int(inventory.get("gun", 0)) == 1, "buying gun adds gun")
		and _expect(int(inventory.get("bullets", 0)) == 1, "buying gun grants one bullet")
	)


func _test_multiple_action_players_resolve_after_all_submit() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(3, {})
	state.start_game(room)
	state.submit_rps(room, "P1", ActionTypesScript.RPS_ROCK)
	state.submit_rps(room, "P2", ActionTypesScript.RPS_ROCK)
	state.submit_rps(room, "P3", ActionTypesScript.RPS_SCISSORS)

	room["players"]["P1"]["money"] = 1
	room["players"]["P2"]["money"] = 1
	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_BUY,
		"payload": {"item": ActionTypesScript.ITEM_SHIELD},
	}, {})

	var p1_inventory_before_resolve: Dictionary = room["players"]["P1"].get("inventory", {})
	if not _expect(int(p1_inventory_before_resolve.get("shield", 0)) == 0, "first action waits for remaining action players"):
		return false
	if not _expect(room.get("current_player_id") == "P2", "second winner becomes current action player"):
		return false

	state.submit_action(room, "P2", {"type": ActionTypesScript.ACTION_EARN, "payload": {}}, {})

	var p1: Dictionary = room["players"]["P1"]
	var p2: Dictionary = room["players"]["P2"]
	var p1_inventory: Dictionary = p1.get("inventory", {})
	return (
		_expect(int(p1_inventory.get("shield", 0)) == 1, "queued purchase resolves after all submit")
		and _expect(int(p1.get("money", 0)) == 0, "queued purchase spends money")
		and _expect(int(p2.get("money", 0)) == 2, "second queued action resolves")
		and _expect(room.get("phase") == ActionTypesScript.PHASE_RPS_SELECT, "all queued actions advance round")
	)


func _test_purchase_validation_reasons() -> bool:
	var state := GameStateScript.new()
	var room := _make_two_player_action_room(state)

	var options := state.get_available_actions(room, "P1", {})
	var knife_option := _find_option(options, ActionTypesScript.ACTION_BUY, ActionTypesScript.ITEM_KNIFE)
	if not _expect(not bool(knife_option.get("enabled", true)), "knife is disabled without money"):
		return false
	if not _expect(knife_option.get("reason", "") == "金钱不足", "knife disabled reason is money"):
		return false

	room["players"]["P1"]["money"] = 5
	room["players"]["P1"]["inventory"]["knife"] = 1
	options = state.get_available_actions(room, "P1", {})
	knife_option = _find_option(options, ActionTypesScript.ACTION_BUY, ActionTypesScript.ITEM_KNIFE)
	var bullet_option := _find_option(options, ActionTypesScript.ACTION_BUY, ActionTypesScript.ITEM_BULLET)
	if not _expect(knife_option.get("reason", "") == "已达到持有上限", "knife disabled reason is cap"):
		return false
	if not _expect(bullet_option.get("reason", "") == "需要先拥有枪", "bullet requires gun"):
		return false

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_BUY,
		"payload": {"item": ActionTypesScript.ITEM_BULLET},
	}, {})
	var pending_actions: Dictionary = room.get("pending_actions", {})
	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_ACTION_SELECT, "invalid purchase keeps action phase")
		and _expect(room.get("current_player_id") == "P1", "invalid purchase keeps current player")
		and _expect(pending_actions.is_empty(), "invalid purchase is not queued")
	)


func _make_two_player_action_room(state) -> Dictionary:
	var room: Dictionary = state.create_local_room(2, {})
	state.start_game(room)
	state.submit_rps(room, "P1", ActionTypesScript.RPS_ROCK)
	state.submit_rps(room, "P2", ActionTypesScript.RPS_SCISSORS)
	return room


func _find_option(options: Array, action_type: String, item: String = "") -> Dictionary:
	for option_value in options:
		var option: Dictionary = option_value
		if option.get("type", "") != action_type:
			continue
		if action_type == ActionTypesScript.ACTION_BUY and _option_item(option) != item:
			continue
		return option
	return {}


func _option_item(option: Dictionary) -> String:
	var payload_value = option.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		return str(payload.get("item", ""))
	return ""


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
