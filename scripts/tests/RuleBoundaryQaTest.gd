extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")


func _init() -> void:
	var failed := false
	failed = not _test_eliminated_attacker_pending_attack_is_canceled() or failed
	failed = not _test_eliminated_box_controller_releases_target_and_loses_income() or failed
	failed = not _test_cannon_fire_skips_targets_that_changed_layer() or failed
	failed = not _test_box_vacuum_ignores_shields_but_uses_substitute() or failed
	failed = not _test_company_income_continues_while_boxed() or failed

	if failed:
		print("Rule boundary QA tests failed.")
		quit(1)
	else:
		print("Rule boundary QA tests passed.")
		quit(0)


func _test_eliminated_attacker_pending_attack_is_canceled() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(3, {})
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P1"]["inventory"]["bullets"] = 1
	room["players"]["P1"]["gun_aim_target_id"] = "P2"
	room["players"]["P2"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P2", "P3", ActionTypesScript.DISTANCE_NEAR)
	_give_turn(room, ["P1", "P2"])

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_SHOOT,
		"payload": {"target_id": "P2"},
	}, {})
	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P3"},
	}, {})

	return (
		_expect(not bool(room["players"]["P2"].get("alive", true)), "higher-threat gun shot eliminates P2")
		and _expect(bool(room["players"]["P3"].get("alive", false)), "eliminated attacker cannot still knife P3")
		and _expect(int(room["players"]["P2"]["inventory"].get("knife", 0)) == 1, "canceled attacker keeps unused knife")
		and _expect(int(room["players"]["P1"]["inventory"].get("bullets", 0)) == 0, "resolved gun shot consumes bullet")
	)


func _test_eliminated_box_controller_releases_target_and_loses_income() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(3, {})
	room["players"]["P1"]["inventory"]["company"] = 1
	room["players"]["P2"]["box_state"] = ActionTypesScript.BOX_LOCKED
	room["players"]["P2"]["boxed_by_player_id"] = "P1"
	room["players"]["P3"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P3", "P1", ActionTypesScript.DISTANCE_NEAR)
	_give_turn(room, ["P3"])

	state.submit_action(room, "P3", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P1"},
	}, {})

	return (
		_expect(not bool(room["players"]["P1"].get("alive", true)), "box controller is eliminated")
		and _expect(room["players"]["P2"].get("box_state", "") == ActionTypesScript.BOX_NONE, "eliminated controller releases controlled box")
		and _expect(room["players"]["P2"].get("boxed_by_player_id", "") == "", "released box clears controller")
		and _expect(int(room["players"]["P1"].get("money", 0)) == 0, "eliminated company owner does not receive round income")
	)


func _test_cannon_fire_skips_targets_that_changed_layer() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(3, {})
	room["players"]["P1"]["inventory"]["cannon"] = 1
	room["players"]["P1"]["inventory"]["cannonballs"] = 1
	room["players"]["P1"]["cannon_aim_target_ids"] = ["P2", "P3"]
	room["players"]["P2"]["inventory"]["shovel"] = 1
	_give_turn(room, ["P2", "P1"])

	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_DIG,
		"payload": {},
	}, {})
	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_CANNON_FIRE,
		"payload": {},
	}, {})

	return (
		_expect(bool(room["players"]["P2"].get("alive", false)), "changed-layer cannon target is skipped")
		and _expect(not bool(room["players"]["P3"].get("alive", true)), "still-valid cannon target is hit")
		and _expect(int(room["players"]["P1"]["inventory"].get("cannonballs", 0)) == 0, "cannon fire consumes cannonball when at least one target remains")
	)


func _test_box_vacuum_ignores_shields_but_uses_substitute() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["players"]["P1"]["inventory"]["box"] = 1
	room["players"]["P2"]["inventory"]["shield"] = 1
	room["players"]["P2"]["inventory"]["substituteShield"] = 1
	room["players"]["P2"]["inventory"]["substitute"] = 1
	room["players"]["P2"]["box_state"] = ActionTypesScript.BOX_LOCKED
	room["players"]["P2"]["boxed_by_player_id"] = "P1"
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	_give_turn(room, ["P1"])

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_BOX_VACUUM,
		"payload": {"target_id": "P2"},
	}, {})

	var p2_inventory: Dictionary = room["players"]["P2"].get("inventory", {})
	return (
		_expect(bool(room["players"]["P2"].get("alive", false)), "substitute blocks box vacuum")
		and _expect(int(p2_inventory.get("shield", 0)) == 1, "box vacuum ignores normal shield")
		and _expect(int(p2_inventory.get("substituteShield", 0)) == 1, "box vacuum ignores substitute shield")
		and _expect(int(p2_inventory.get("substitute", 0)) == 0, "box vacuum consumes substitute")
		and _expect(room["players"]["P2"].get("box_state", "") == ActionTypesScript.BOX_INSIDE, "blocked box vacuum returns target to inside-box state")
	)


func _test_company_income_continues_while_boxed() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["round"] = 1
	room["phase"] = ActionTypesScript.PHASE_ACTION_SELECT
	room["players"]["P1"]["inventory"]["company"] = 1
	room["players"]["P1"]["box_state"] = ActionTypesScript.BOX_LOCKED
	room["players"]["P1"]["boxed_by_player_id"] = "P2"

	state.start_next_round(room)
	return _expect(int(room["players"]["P1"].get("money", 0)) == 1, "company passive income continues while boxed")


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
