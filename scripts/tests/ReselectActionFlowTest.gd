extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")


func _init() -> void:
	var failed := false
	failed = not _test_escape_before_attack_forces_reselect() or failed

	if failed:
		print("Reselect action flow tests failed.")
		quit(1)
	else:
		print("Reselect action flow tests passed.")
		quit(0)


func _test_escape_before_attack_forces_reselect() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["players"]["P1"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	_give_turn(room, ["P1", "P2"])

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, {})
	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_MOVE_AWAY,
		"payload": {"target_id": "P1"},
	}, {})

	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_ACTION_SELECT, "invalidated attacker returns to action select")
		and _expect(room.get("current_player_id") == "P1", "attacker chooses again")
		and _expect(room.get("action_player_queue") == ["P1"], "only attacker reselects")
		and _expect(room.get("pending_actions", {}).is_empty(), "old pending actions are cleared")
	)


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
