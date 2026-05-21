extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")


func _init() -> void:
	var failed := false
	failed = not _test_substitute_shield_blocks_before_substitute() or failed
	failed = not _test_substitute_adds_earn_income() or failed

	if failed:
		print("Substitute defense flow tests failed.")
		quit(1)
	else:
		print("Substitute defense flow tests passed.")
		quit(0)


func _test_substitute_shield_blocks_before_substitute() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["substitute"] = 1
	room["players"]["P2"]["inventory"]["substituteShield"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	_give_turn(room, ["P1"])
	state.submit_action(room, "P1", {"type": ActionTypesScript.ACTION_KNIFE_ATTACK, "payload": {"target_id": "P2"}}, {})
	var p2_inventory: Dictionary = room["players"]["P2"].get("inventory", {})
	return (
		_expect(bool(room["players"]["P2"].get("alive", false)), "target stays alive")
		and _expect(int(p2_inventory.get("substituteShield", 0)) == 0, "substitute shield is consumed first")
		and _expect(int(p2_inventory.get("substitute", 0)) == 1, "substitute remains")
	)


func _test_substitute_adds_earn_income() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["players"]["P1"]["inventory"]["substitute"] = 1

	_give_turn(room, ["P1"])
	state.submit_action(room, "P1", {"type": ActionTypesScript.ACTION_EARN, "payload": {}}, {})
	return _expect(int(room["players"]["P1"].get("money", 0)) == 2, "substitute makes earn action give 2 money")


func _give_turn(room: Dictionary, action_player_queue: Array[String]) -> void:
	room["round"] = max(1, int(room.get("round", 0)))
	room["phase"] = ActionTypesScript.PHASE_ACTION_SELECT
	room["current_player_id"] = action_player_queue[0] if not action_player_queue.is_empty() else ""
	room["action_player_queue"] = action_player_queue.duplicate()
	room["pending_actions"] = {}


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
