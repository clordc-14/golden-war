extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")


func _init() -> void:
	var failed := false
	failed = not _test_cannon_hits_two_targets_and_ignores_shield() or failed
	failed = not _test_escape_aim_removes_cannon_target() or failed
	failed = not _test_cannon_direct_fire_near_target_without_aim() or failed
	failed = not _test_cannon_direct_fire_blocked_after_aiming() or failed

	if failed:
		print("Cannon flow tests failed.")
		quit(1)
	else:
		print("Cannon flow tests passed.")
		quit(0)


func _test_cannon_hits_two_targets_and_ignores_shield() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(3, {})
	room["players"]["P1"]["inventory"]["cannon"] = 1
	room["players"]["P1"]["inventory"]["cannonballs"] = 1
	room["players"]["P2"]["inventory"]["shield"] = 1
	room["players"]["P3"]["inventory"]["substitute"] = 1

	_give_turn(room, ["P1"])
	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_CANNON_AIM,
		"payload": {"target_ids": ["P2", "P3"]},
	}, {})
	if not _expect(room["players"]["P1"].get("cannon_aim_target_ids", []) == ["P2", "P3"], "cannon stores two targets"):
		return false

	_give_turn(room, ["P1"])
	state.submit_action(room, "P1", {"type": ActionTypesScript.ACTION_CANNON_FIRE, "payload": {}}, {})
	return (
		_expect(not bool(room["players"]["P2"].get("alive", true)), "cannon ignores shield and eliminates P2")
		and _expect(bool(room["players"]["P3"].get("alive", false)), "substitute blocks cannon for P3")
		and _expect(int(room["players"]["P3"]["inventory"].get("substitute", 0)) == 0, "cannon consumes substitute")
		and _expect(int(room["players"]["P1"]["inventory"].get("cannonballs", 0)) == 0, "cannon fire consumes cannonball")
	)


func _test_escape_aim_removes_cannon_target() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(3, {})
	room["players"]["P1"]["inventory"]["cannon"] = 1
	room["players"]["P1"]["inventory"]["cannonballs"] = 1
	room["players"]["P1"]["cannon_aim_target_ids"] = ["P2", "P3"]

	_give_turn(room, ["P2"])
	state.submit_action(room, "P2", {"type": ActionTypesScript.ACTION_ESCAPE_AIM, "payload": {}}, {})
	return _expect(room["players"]["P1"].get("cannon_aim_target_ids", []) == ["P3"], "escape aim removes only escaping target")


func _test_cannon_direct_fire_near_target_without_aim() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["players"]["P1"]["inventory"]["cannon"] = 1
	room["players"]["P1"]["inventory"]["cannonballs"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	_give_turn(room, ["P1"])
	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_CANNON_FIRE,
		"payload": {"target_id": "P2"},
	}, {})

	return (
		_expect(not bool(room["players"]["P2"].get("alive", true)), "near target can be hit by direct cannon fire")
		and _expect(int(room["players"]["P1"]["inventory"].get("cannonballs", 0)) == 0, "direct cannon fire consumes cannonball")
	)


func _test_cannon_direct_fire_blocked_after_aiming() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(3, {})
	room["players"]["P1"]["inventory"]["cannon"] = 1
	room["players"]["P1"]["inventory"]["cannonballs"] = 1
	room["players"]["P1"]["cannon_aim_target_ids"] = ["P3"]
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	_give_turn(room, ["P1"])
	var validation := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_CANNON_FIRE,
		"payload": {"target_id": "P2"},
	}, {})

	return (
		_expect(not bool(validation.get("ok", true)), "aimed cannon cannot direct-fire a nearby target")
		and _expect(str(validation.get("reason", "")).contains("已有大炮瞄准目标"), "direct fire explains aimed-state block")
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
