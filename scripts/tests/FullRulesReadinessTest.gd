extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")


func _init() -> void:
	var failed := false
	failed = not _test_all_full_rule_actions_are_exposed() or failed

	if failed:
		print("Full rules readiness tests failed.")
		quit(1)
	else:
		print("Full rules readiness tests passed.")
		quit(0)


func _test_all_full_rule_actions_are_exposed() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(4, {})
	room["players"]["P1"]["money"] = 30
	room["players"]["P1"]["inventory"]["box"] = 1
	room["players"]["P1"]["inventory"]["cannon"] = 1
	room["players"]["P1"]["inventory"]["cannonballs"] = 1
	room["players"]["P1"]["inventory"]["substitute"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	_give_turn(room, ["P1"])

	var actions := state.get_available_actions(room, "P1", {})
	return (
		_expect(_has_action(actions, ActionTypesScript.ACTION_BOX_STUFF), "box stuff action is exposed")
		and _expect(_has_action(actions, ActionTypesScript.ACTION_CANNON_AIM), "cannon aim action is exposed")
		and _expect(_has_action(actions, ActionTypesScript.ACTION_CANNON_FIRE), "cannon fire action is exposed")
		and _expect(_has_buy(actions, ActionTypesScript.ITEM_COMPANY), "company buy is exposed")
		and _expect(_has_buy(actions, ActionTypesScript.ITEM_SUBSTITUTE_SHIELD), "substitute shield buy is exposed")
	)


func _has_action(actions: Array, action_type: String) -> bool:
	for option_value in actions:
		var option: Dictionary = option_value
		if option.get("type", "") == action_type:
			return true
	return false


func _has_buy(actions: Array, item: String) -> bool:
	for option_value in actions:
		var option: Dictionary = option_value
		if option.get("type", "") != ActionTypesScript.ACTION_BUY:
			continue
		var payload: Dictionary = option.get("payload", {})
		if payload.get("item", "") == item:
			return true
	return false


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
