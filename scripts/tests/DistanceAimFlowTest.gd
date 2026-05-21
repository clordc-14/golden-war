extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")


func _init() -> void:
	var failed := false
	failed = not _test_approach_action_is_merged() or failed
	failed = not _test_basic_approach_and_move_away() or failed
	failed = not _test_switching_approach_breaks_detached_old_near_relation() or failed
	failed = not _test_switching_approach_keeps_connected_old_near_relation() or failed
	failed = not _test_approach_does_not_require_items() or failed
	failed = not _test_dig_option_requires_shovel() or failed
	failed = not _test_dig_switches_layer_and_keeps_shovel() or failed
	failed = not _test_dig_clears_near_relation_and_gun_aims() or failed
	failed = not _test_dig_resolves_before_gun_aim() or failed
	failed = not _test_gun_aim_and_escape_aim() or failed
	failed = not _test_different_layer_blocks_approach_and_aim() or failed

	if failed:
		print("Distance and aim flow tests failed.")
		quit(1)
	else:
		print("Distance and aim flow tests passed.")
		quit(0)


func _test_approach_action_is_merged() -> bool:
	var state := GameStateScript.new()
	var room := _make_action_room_for_player(state, "P1")

	var options := state.get_available_actions(room, "P1", {})
	return (
		_expect(_count_options(options, ActionTypesScript.ACTION_APPROACH) == 1, "approach action is shown once per target")
		and _expect(_count_options(options, ActionTypesScript.ACTION_KNIFE_APPROACH) == 0, "knife approach is not shown separately")
		and _expect(_count_options(options, ActionTypesScript.ACTION_SHOVEL_APPROACH) == 0, "shovel approach is not shown separately")
	)


func _test_basic_approach_and_move_away() -> bool:
	var state := GameStateScript.new()
	var room := _make_action_room_for_player(state, "P1")

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_APPROACH,
		"payload": {"target_id": "P2"},
	}, {})

	if not _expect(state.get_pair_distance(room, "P1", "P2") == ActionTypesScript.DISTANCE_NEAR, "basic approach sets near distance"):
		return false

	room = _make_action_room_for_player(state, "P1")
	var far_move_away := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_MOVE_AWAY,
		"payload": {"target_id": "P2"},
	}, {})
	if not _expect(not bool(far_move_away.get("ok", true)), "move away is disabled before players are near"):
		return false

	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_MOVE_AWAY,
		"payload": {"target_id": "P2"},
	}, {})

	return _expect(state.get_pair_distance(room, "P1", "P2") == ActionTypesScript.DISTANCE_FAR, "move away restores far distance")


func _test_switching_approach_breaks_detached_old_near_relation() -> bool:
	var state := GameStateScript.new()
	var room := _make_manual_action_room(state, 3, "P1")
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	state.set_pair_distance(room, "P2", "P3", ActionTypesScript.DISTANCE_FAR)

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_APPROACH,
		"payload": {"target_id": "P3"},
	}, {})

	return (
		_expect(state.get_pair_distance(room, "P1", "P2") == ActionTypesScript.DISTANCE_FAR, "switching to detached target breaks old near relation")
		and _expect(state.get_pair_distance(room, "P1", "P3") == ActionTypesScript.DISTANCE_NEAR, "switching to detached target approaches new target")
		and _expect(state.get_pair_distance(room, "P2", "P3") == ActionTypesScript.DISTANCE_FAR, "switching target does not change old-target/new-target relation")
	)


func _test_switching_approach_keeps_connected_old_near_relation() -> bool:
	var state := GameStateScript.new()
	var room := _make_manual_action_room(state, 3, "P1")
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	state.set_pair_distance(room, "P2", "P3", ActionTypesScript.DISTANCE_NEAR)

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_APPROACH,
		"payload": {"target_id": "P3"},
	}, {})

	return (
		_expect(state.get_pair_distance(room, "P1", "P2") == ActionTypesScript.DISTANCE_NEAR, "switching to connected target keeps old near relation")
		and _expect(state.get_pair_distance(room, "P1", "P3") == ActionTypesScript.DISTANCE_NEAR, "switching to connected target approaches new target")
	)


func _test_approach_does_not_require_items() -> bool:
	var state := GameStateScript.new()
	var room := _make_action_room_for_player(state, "P1")

	var options := state.get_available_actions(room, "P1", {})
	var approach_option := _find_option(options, ActionTypesScript.ACTION_APPROACH)

	return _expect(bool(approach_option.get("enabled", false)), "approach is enabled without knife or shovel")


func _test_dig_option_requires_shovel() -> bool:
	var state := GameStateScript.new()
	var room := _make_action_room_for_player(state, "P1")

	var options := state.get_available_actions(room, "P1", {})
	var dig_option := _find_option(options, ActionTypesScript.ACTION_DIG)
	if not _expect(not bool(dig_option.get("enabled", true)), "dig is disabled without shovel"):
		return false
	if not _expect(dig_option.get("reason", "") == "没有铲子", "dig disabled reason is missing shovel"):
		return false

	room["players"]["P1"]["inventory"]["shovel"] = 1
	options = state.get_available_actions(room, "P1", {})
	dig_option = _find_option(options, ActionTypesScript.ACTION_DIG)
	return _expect(bool(dig_option.get("enabled", false)), "dig is enabled with shovel")


func _test_dig_switches_layer_and_keeps_shovel() -> bool:
	var state := GameStateScript.new()
	var room := _make_action_room_for_player(state, "P1")
	room["players"]["P1"]["inventory"]["shovel"] = 1

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_DIG,
		"payload": {},
	}, {})

	var player: Dictionary = room["players"]["P1"]
	var inventory: Dictionary = player.get("inventory", {})
	return (
		_expect(player.get("layer", "") == ActionTypesScript.LAYER_LOWER, "dig switches upper layer to lower layer")
		and _expect(int(inventory.get("shovel", 0)) == 1, "dig does not consume shovel")
		and _expect(room.get("phase") == ActionTypesScript.PHASE_RPS_SELECT, "dig resolves into next RPS phase")
	)


func _test_dig_clears_near_relation_and_gun_aims() -> bool:
	var state := GameStateScript.new()
	var room := _make_action_room_for_player(state, "P1")
	room["players"]["P1"]["inventory"]["shovel"] = 1
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P1"]["gun_aim_target_id"] = "P2"
	room["players"]["P2"]["inventory"]["gun"] = 1
	room["players"]["P2"]["gun_aim_target_id"] = "P1"
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_DIG,
		"payload": {},
	}, {})

	return (
		_expect(room["players"]["P1"].get("layer", "") == ActionTypesScript.LAYER_LOWER, "dig changes layer")
		and _expect(state.get_pair_distance(room, "P1", "P2") == ActionTypesScript.DISTANCE_FAR, "dig clears near relation with different-layer player")
		and _expect(room["players"]["P1"].get("gun_aim_target_id", "") == "", "dig clears player's own gun aim")
		and _expect(room["players"]["P2"].get("gun_aim_target_id", "") == "", "dig clears incoming gun aim")
	)


func _test_dig_resolves_before_gun_aim() -> bool:
	var state := GameStateScript.new()
	var room: Dictionary = state.create_local_room(2, {})
	room["round"] = 1
	room["phase"] = ActionTypesScript.PHASE_ACTION_SELECT
	room["current_player_id"] = "P2"
	room["action_player_queue"] = ["P2", "P1"]
	room["pending_actions"] = {}
	room["players"]["P2"]["inventory"]["shovel"] = 1
	room["players"]["P1"]["inventory"]["gun"] = 1

	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_DIG,
		"payload": {},
	}, {})
	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_AIM,
		"payload": {"target_id": "P2"},
	}, {})

	return (
		_expect(room["players"]["P2"].get("layer", "") == ActionTypesScript.LAYER_LOWER, "queued dig resolves before aim")
		and _expect(room["players"]["P1"].get("gun_aim_target_id", "") == "", "gun aim fails after target changes layer")
	)


func _test_gun_aim_and_escape_aim() -> bool:
	var state := GameStateScript.new()
	var room := _make_action_room_for_player(state, "P1")
	room["players"]["P1"]["inventory"]["gun"] = 1

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_AIM,
		"payload": {"target_id": "P2"},
	}, {})

	if not _expect(room["players"]["P1"].get("gun_aim_target_id", "") == "P2", "gun aim stores target id"):
		return false

	room = _make_action_room_for_player(state, "P2")
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P1"]["gun_aim_target_id"] = "P2"
	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_ESCAPE_AIM,
		"payload": {},
	}, {})

	return _expect(room["players"]["P1"].get("gun_aim_target_id", "") == "", "escape aim clears incoming gun aim")


func _test_different_layer_blocks_approach_and_aim() -> bool:
	var state := GameStateScript.new()
	var room := _make_action_room_for_player(state, "P1")
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P2"]["layer"] = ActionTypesScript.LAYER_LOWER

	var knife_validation := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_APPROACH,
		"payload": {"target_id": "P2"},
	}, {})
	var aim_validation := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_AIM,
		"payload": {"target_id": "P2"},
	}, {})

	return (
		_expect(not bool(knife_validation.get("ok", true)), "different layer blocks knife approach")
		and _expect(not bool(aim_validation.get("ok", true)), "different layer blocks gun aim")
	)


func _make_action_room_for_player(state, player_id: String) -> Dictionary:
	var room: Dictionary = state.create_local_room(2, {})
	state.start_game(room)
	if player_id == "P1":
		state.submit_rps(room, "P1", ActionTypesScript.RPS_ROCK)
		state.submit_rps(room, "P2", ActionTypesScript.RPS_SCISSORS)
	else:
		state.submit_rps(room, "P1", ActionTypesScript.RPS_SCISSORS)
		state.submit_rps(room, "P2", ActionTypesScript.RPS_ROCK)
	return room


func _make_manual_action_room(state, player_count: int, player_id: String) -> Dictionary:
	var room: Dictionary = state.create_local_room(player_count, {})
	room["round"] = 1
	room["phase"] = ActionTypesScript.PHASE_ACTION_SELECT
	room["current_player_id"] = player_id
	room["action_player_queue"] = [player_id]
	room["pending_actions"] = {}
	return room


func _count_options(options: Array, action_type: String) -> int:
	var count := 0
	for option_value in options:
		var option: Dictionary = option_value
		if option.get("type", "") == action_type:
			count += 1
	return count


func _find_option(options: Array, action_type: String) -> Dictionary:
	for option_value in options:
		var option: Dictionary = option_value
		if option.get("type", "") == action_type:
			return option
	return {}


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
