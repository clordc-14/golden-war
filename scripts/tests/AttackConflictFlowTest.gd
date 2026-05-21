extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")


func _init() -> void:
	var failed := false
	failed = not _test_attack_conflict_winner_cancels_loser_attack() or failed
	failed = not _test_attack_conflict_tie_resolves_simultaneously() or failed

	if failed:
		print("Attack conflict flow tests failed.")
		quit(1)
	else:
		print("Attack conflict flow tests passed.")
		quit(0)


func _test_attack_conflict_winner_cancels_loser_attack() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	_give_turn(room, ["P1", "P2"])

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2", "conflict_choice": ActionTypesScript.RPS_ROCK},
	}, {})
	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P1", "conflict_choice": ActionTypesScript.RPS_SCISSORS},
	}, {})

	return (
		_expect(bool(room["players"]["P1"].get("alive", false)), "conflict winner survives")
		and _expect(not bool(room["players"]["P2"].get("alive", true)), "conflict loser is eliminated")
		and _expect(int(room["players"]["P2"]["inventory"].get("knife", 0)) == 1, "loser attack is canceled before cost")
	)


func _test_attack_conflict_tie_resolves_simultaneously() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	_give_turn(room, ["P1", "P2"])

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2", "conflict_choice": ActionTypesScript.RPS_ROCK},
	}, {})
	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P1", "conflict_choice": ActionTypesScript.RPS_ROCK},
	}, {})

	return (
		_expect(not bool(room["players"]["P1"].get("alive", true)), "tie eliminates P1")
		and _expect(not bool(room["players"]["P2"].get("alive", true)), "tie eliminates P2")
		and _expect(room.get("result") == "DRAW", "tie simultaneous attacks can draw")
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
