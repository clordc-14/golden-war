extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")


func _init() -> void:
	var failed := false
	failed = not _test_company_income_triggers_on_next_round() or failed
	failed = not _test_company_purchase_uses_configured_price_and_cap() or failed

	if failed:
		print("Company economy flow tests failed.")
		quit(1)
	else:
		print("Company economy flow tests passed.")
		quit(0)


func _test_company_income_triggers_on_next_round() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["round"] = 1
	room["phase"] = ActionTypesScript.PHASE_ACTION_SELECT
	room["players"]["P1"]["inventory"]["company"] = 1

	state.start_next_round(room)
	return _expect(int(room["players"]["P1"].get("money", 0)) == 1, "company gives income at round start")


func _test_company_purchase_uses_configured_price_and_cap() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["players"]["P1"]["money"] = 10
	_give_turn(room, ["P1"])

	state.submit_action(room, "P1", {"type": ActionTypesScript.ACTION_BUY, "payload": {"item": ActionTypesScript.ITEM_COMPANY}}, {})
	var p1_inventory: Dictionary = room["players"]["P1"].get("inventory", {})
	if not (
		_expect(int(p1_inventory.get("company", 0)) == 1, "company is purchased")
		and _expect(int(room["players"]["P1"].get("money", 0)) == 1, "company costs 10, then pays next-round income")
	):
		return false

	room["players"]["P1"]["money"] = 20
	_give_turn(room, ["P1"])
	var validation := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_BUY,
		"payload": {"item": ActionTypesScript.ITEM_COMPANY},
	}, {})
	return _expect(not bool(validation.get("ok", true)), "company cap prevents second purchase")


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
