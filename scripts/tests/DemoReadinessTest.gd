extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")
const TestScenariosScript := preload("res://scripts/core/TestScenarios.gd")


func _init() -> void:
	var failed := false
	failed = not _test_four_player_room_supports_demo_scope() or failed
	failed = not _test_minimum_demo_loop_can_end_in_win() or failed
	failed = not _test_gun_rule_allows_aim_or_near() or failed
	failed = not _test_demo_rehearsal_scene_exposes_core_states() or failed
	failed = not _test_event_log_is_capped_for_long_playtest() or failed

	if failed:
		print("Demo readiness tests failed.")
		quit(1)
	else:
		print("Demo readiness tests passed.")
		quit(0)


func _test_four_player_room_supports_demo_scope() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(4, {})
	state.start_game(room)

	return (
		_expect(room.get("player_order", []).size() == 4, "demo supports four local players")
		and _expect(room.get("phase", "") == ActionTypesScript.PHASE_RPS_SELECT, "demo starts in RPS phase")
		and _expect(state.get_pair_distance(room, "P1", "P4") == ActionTypesScript.DISTANCE_FAR, "all demo players start far")
		and _expect(room["players"]["P4"].get("alive", false), "fourth player starts alive")
	)


func _test_minimum_demo_loop_can_end_in_win() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	state.start_game(room)

	if not _submit_p1_action(state, room, {"type": ActionTypesScript.ACTION_EARN, "payload": {}}):
		return false
	if not _expect(int(room["players"]["P1"].get("money", 0)) == 1, "demo loop earns money"):
		return false

	if not _submit_p1_action(state, room, {
		"type": ActionTypesScript.ACTION_BUY,
		"payload": {"item": ActionTypesScript.ITEM_KNIFE},
	}):
		return false
	if not _expect(int(room["players"]["P1"]["inventory"].get("knife", 0)) == 1, "demo loop buys knife"):
		return false

	if not _submit_p1_action(state, room, {
		"type": ActionTypesScript.ACTION_APPROACH,
		"payload": {"target_id": "P2"},
	}):
		return false
	if not _expect(state.get_pair_distance(room, "P1", "P2") == ActionTypesScript.DISTANCE_NEAR, "demo loop approaches target"):
		return false

	if not _submit_p1_action(state, room, {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}):
		return false

	return (
		_expect(room.get("phase", "") == ActionTypesScript.PHASE_GAME_OVER, "demo loop reaches game over")
		and _expect(room.get("winner_id", "") == "P1", "demo loop records a winner")
		and _expect(not bool(room["players"]["P2"].get("alive", true)), "demo loop eliminates final opponent")
	)


func _test_gun_rule_allows_aim_or_near() -> bool:
	var state := GameStateScript.new()
	var room := _make_manual_action_room(state, 2, ["P1"])
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P1"]["inventory"]["bullets"] = 1

	var far_without_aim := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_SHOOT,
		"payload": {"target_id": "P2"},
	}, {})
	if not _expect(not bool(far_without_aim.get("ok", true)), "gun cannot shoot far target without aim"):
		return false
	if not _expect(str(far_without_aim.get("reason", "")) == "需要先瞄准目标或靠近目标", "gun missing-aim-or-near reason is clear"):
		return false

	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	var near_without_aim := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_SHOOT,
		"payload": {"target_id": "P2"},
	}, {})
	if not _expect(bool(near_without_aim.get("ok", false)), "gun can shoot near target without aim"):
		return false

	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_FAR)
	room["players"]["P1"]["gun_aim_target_id"] = "P2"
	var aimed_target := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_SHOOT,
		"payload": {"target_id": "P2"},
	}, {})
	return _expect(bool(aimed_target.get("ok", false)), "gun can shoot saved aim target")


func _test_demo_rehearsal_scene_exposes_core_states() -> bool:
	var scenarios := TestScenariosScript.new()
	var state := GameStateScript.new()
	var room := scenarios.create_room(TestScenariosScript.SCENARIO_DEMO_REHEARSAL, {})
	var p1_inventory: Dictionary = room["players"]["P1"].get("inventory", {})

	var different_layer_aim := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_AIM,
		"payload": {"target_id": "P3"},
	}, {})
	var aimed_shot := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_SHOOT,
		"payload": {"target_id": "P2"},
	}, {})

	return (
		_expect(room.get("player_order", []).size() == 4, "demo rehearsal uses full player count")
		and _expect(int(p1_inventory.get("knife", 0)) == 1, "demo rehearsal includes knife")
		and _expect(int(p1_inventory.get("gun", 0)) == 1, "demo rehearsal includes gun")
		and _expect(int(p1_inventory.get("bullets", 0)) == 1, "demo rehearsal includes bullet")
		and _expect(int(p1_inventory.get("shovel", 0)) == 1, "demo rehearsal includes shovel")
		and _expect(room["players"]["P1"].get("gun_aim_target_id", "") == "P2", "demo rehearsal includes saved aim")
		and _expect(not bool(different_layer_aim.get("ok", true)), "demo rehearsal shows different-layer rule")
		and _expect(bool(aimed_shot.get("ok", false)), "demo rehearsal allows aimed shot")
	)


func _test_event_log_is_capped_for_long_playtest() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	for index in range(90):
		state.add_event(room, "试玩日志 %d" % index)

	var events: Array = room.get("events", [])
	return (
		_expect(events.size() == 80, "event log keeps the latest 80 entries")
		and _expect(not str(events[0]).contains("试玩日志 0"), "event log drops oldest entries")
		and _expect(str(events[-1]).contains("试玩日志 89"), "event log keeps newest entry")
	)


func _submit_p1_action(state, room: Dictionary, action: Dictionary) -> bool:
	if not _expect(room.get("phase", "") == ActionTypesScript.PHASE_RPS_SELECT, "demo loop waits for RPS before action"):
		return false

	state.submit_rps(room, "P1", ActionTypesScript.RPS_ROCK)
	state.submit_rps(room, "P2", ActionTypesScript.RPS_SCISSORS)
	if not _expect(room.get("phase", "") == ActionTypesScript.PHASE_ACTION_SELECT, "P1 wins action right"):
		return false

	state.submit_action(room, "P1", action, {})
	return true


func _make_manual_action_room(state, player_count: int, action_player_queue: Array[String]) -> Dictionary:
	var room: Dictionary = state.create_local_room(player_count, {})
	room["round"] = 1
	room["phase"] = ActionTypesScript.PHASE_ACTION_SELECT
	room["current_player_id"] = action_player_queue[0] if not action_player_queue.is_empty() else ""
	room["action_player_queue"] = action_player_queue
	room["pending_actions"] = {}
	return room


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
