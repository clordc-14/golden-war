extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")


func _init() -> void:
	var failed := false
	failed = not _test_box_lock_unlock_and_escape_flow() or failed
	failed = not _test_box_vacuum_uses_substitute_then_eliminates() or failed

	if failed:
		print("Box flow tests failed.")
		quit(1)
	else:
		print("Box flow tests passed.")
		quit(0)


func _test_box_lock_unlock_and_escape_flow() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["players"]["P1"]["inventory"]["box"] = 1
	room["players"]["P2"]["money"] = 2
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	_give_turn(room, ["P1"])
	state.submit_action(room, "P1", {"type": ActionTypesScript.ACTION_BOX_STUFF, "payload": {"target_id": "P2"}}, {})
	if not _expect(room["players"]["P2"].get("box_state") == ActionTypesScript.BOX_INSIDE, "target is inside box"):
		return false

	_give_turn(room, ["P1"])
	state.submit_action(room, "P1", {"type": ActionTypesScript.ACTION_BOX_LOCK, "payload": {"target_id": "P2"}}, {})
	if not _expect(room["players"]["P2"].get("box_state") == ActionTypesScript.BOX_LOCKED, "target box is locked"):
		return false

	_give_turn(room, ["P2"])
	var earn_validation := state.validate_action(room, "P2", {"type": ActionTypesScript.ACTION_EARN, "payload": {}}, {})
	if not _expect(bool(earn_validation.get("ok", false)), "locked player can earn"):
		return false

	state.submit_action(room, "P2", {"type": ActionTypesScript.ACTION_EARN, "payload": {}}, {})
	if not _expect(int(room["players"]["P2"].get("money", 0)) == 3, "locked player earns money"):
		return false

	_give_turn(room, ["P2"])
	state.submit_action(room, "P2", {"type": ActionTypesScript.ACTION_BUY, "payload": {"item": ActionTypesScript.ITEM_SHIELD}}, {})
	if not _expect(int(room["players"]["P2"]["inventory"].get("shield", 0)) == 1, "locked player can buy non-key item"):
		return false

	_give_turn(room, ["P2"])
	state.submit_action(room, "P2", {"type": ActionTypesScript.ACTION_BUY, "payload": {"item": ActionTypesScript.ITEM_KEY}}, {})
	if not _expect(int(room["players"]["P2"]["inventory"].get("key", 0)) == 1, "locked player can buy key"):
		return false

	_give_turn(room, ["P2"])
	state.submit_action(room, "P2", {"type": ActionTypesScript.ACTION_UNLOCK_BOX, "payload": {}}, {})
	if not _expect(room["players"]["P2"].get("box_state") == ActionTypesScript.BOX_INSIDE, "unlock returns to inside state"):
		return false

	_give_turn(room, ["P2"])
	state.submit_action(room, "P2", {"type": ActionTypesScript.ACTION_ESCAPE_BOX, "payload": {}}, {})
	return _expect(room["players"]["P2"].get("box_state") == ActionTypesScript.BOX_NONE, "target escapes box")


func _test_box_vacuum_uses_substitute_then_eliminates() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["players"]["P1"]["inventory"]["box"] = 1
	room["players"]["P2"]["inventory"]["substitute"] = 1
	room["players"]["P2"]["box_state"] = ActionTypesScript.BOX_LOCKED
	room["players"]["P2"]["boxed_by_player_id"] = "P1"
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	_give_turn(room, ["P1"])
	state.submit_action(room, "P1", {"type": ActionTypesScript.ACTION_BOX_VACUUM, "payload": {"target_id": "P2"}}, {})
	if not (
		_expect(bool(room["players"]["P2"].get("alive", false)), "substitute blocks first vacuum")
		and _expect(int(room["players"]["P2"]["inventory"].get("substitute", 0)) == 0, "substitute is consumed")
		and _expect(room["players"]["P2"].get("box_state") == ActionTypesScript.BOX_INSIDE, "box returns to inside state")
	):
		return false

	room["players"]["P2"]["box_state"] = ActionTypesScript.BOX_LOCKED
	room["players"]["P2"]["boxed_by_player_id"] = "P1"
	_give_turn(room, ["P1"])
	state.submit_action(room, "P1", {"type": ActionTypesScript.ACTION_BOX_VACUUM, "payload": {"target_id": "P2"}}, {})
	return _expect(not bool(room["players"]["P2"].get("alive", true)), "vacuum eliminates without substitute")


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
