extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")
const TestScenariosScript := preload("res://scripts/core/TestScenarios.gd")


func _init() -> void:
	var failed := false
	failed = not _test_faster_reaction_cancels_slower_attack() or failed
	failed = not _test_equal_reaction_resolves_simultaneously() or failed
	failed = not _test_reaction_duel_phase_accepts_click_submission() or failed
	failed = not _test_multi_player_duel_uses_reaction_order() or failed
	failed = not _test_non_duel_attack_still_resolves_after_duel() or failed
	failed = not _test_rps_conflict_mode_still_falls_back() or failed

	if failed:
		print("Cowboy duel flow tests failed.")
		quit(1)
	else:
		print("Cowboy duel flow tests passed.")
		quit(0)


func _test_faster_reaction_cancels_slower_attack() -> bool:
	var state := GameStateScript.new()
	var room := _make_duel_room(state, 2, ["P1", "P2"])
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	state.submit_action(room, "P1", _knife_attack("P2", 120), {})
	state.submit_action(room, "P2", _knife_attack("P1", 360), {})

	return (
		_expect(bool(room["players"]["P1"].get("alive", false)), "faster duelist survives")
		and _expect(not bool(room["players"]["P2"].get("alive", true)), "slower duelist is eliminated")
		and _expect(int(room["players"]["P1"]["inventory"].get("knife", 0)) == 0, "faster attack consumes knife")
		and _expect(int(room["players"]["P2"]["inventory"].get("knife", 0)) == 1, "slower canceled attack keeps knife")
		and _expect(_event_log_text(room).contains("牛仔对决反应排序"), "duel logs reaction order")
	)


func _test_equal_reaction_resolves_simultaneously() -> bool:
	var state := GameStateScript.new()
	var room := _make_duel_room(state, 2, ["P1", "P2"])
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	state.submit_action(room, "P1", _knife_attack("P2", 200), {})
	state.submit_action(room, "P2", _knife_attack("P1", 200), {})

	return (
		_expect(not bool(room["players"]["P1"].get("alive", true)), "same reaction eliminates P1")
		and _expect(not bool(room["players"]["P2"].get("alive", true)), "same reaction eliminates P2")
		and _expect(room.get("result") == "DRAW", "same reaction can draw")
		and _expect(_event_log_text(room).contains("同一反应点"), "same reaction is logged as one settlement point")
	)


func _test_reaction_duel_phase_accepts_click_submission() -> bool:
	var state := GameStateScript.new()
	var scenarios := TestScenariosScript.new()
	var room := scenarios.create_room(TestScenariosScript.SCENARIO_COWBOY_DUEL, {})

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, {})
	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P1"},
	}, {})

	if not (
		_expect(room.get("phase") == ActionTypesScript.PHASE_REACTION_DUEL, "mutual attacks enter reaction duel phase")
		and _expect(room.get("current_player_id") == "P1", "first duelist is prompted")
	):
		return false

	state.submit_reaction_duel(room, "P1", 90.0, {})
	if not (
		_expect(room.get("phase") == ActionTypesScript.PHASE_REACTION_DUEL, "duel waits for remaining click")
		and _expect(room.get("current_player_id") == "P2", "second duelist is prompted")
	):
		return false

	state.submit_reaction_duel(room, "P2", 400.0, {})
	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_GAME_OVER, "duel resolves after all clicks")
		and _expect(room.get("winner_id") == "P1", "faster click wins duel")
		and _expect(int(room["players"]["P2"]["inventory"].get("knife", 0)) == 1, "slower click keeps canceled knife")
	)


func _test_multi_player_duel_uses_reaction_order() -> bool:
	var state := GameStateScript.new()
	var room := _make_duel_room(state, 3, ["P1", "P2", "P3"])
	for player_id in ["P1", "P2", "P3"]:
		room["players"][player_id]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	state.set_pair_distance(room, "P2", "P3", ActionTypesScript.DISTANCE_NEAR)
	state.set_pair_distance(room, "P3", "P1", ActionTypesScript.DISTANCE_NEAR)

	state.submit_action(room, "P1", _knife_attack("P2", 300), {})
	state.submit_action(room, "P2", _knife_attack("P3", 100), {})
	state.submit_action(room, "P3", _knife_attack("P1", 200), {})

	return (
		_expect(bool(room["players"]["P1"].get("alive", false)), "multi duel leaves P1 alive")
		and _expect(not bool(room["players"]["P2"].get("alive", true)), "multi duel eliminates P2")
		and _expect(not bool(room["players"]["P3"].get("alive", true)), "multi duel eliminates P3")
		and _expect(int(room["players"]["P3"]["inventory"].get("knife", 0)) == 1, "eliminated before reaction point keeps knife")
		and _expect(room.get("winner_id") == "P1", "multi duel winner is P1")
	)


func _test_non_duel_attack_still_resolves_after_duel() -> bool:
	var state := GameStateScript.new()
	var room := _make_duel_room(state, 3, ["P1", "P2", "P3"])
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["knife"] = 1
	room["players"]["P3"]["inventory"]["gun"] = 1
	room["players"]["P3"]["inventory"]["bullets"] = 1
	room["players"]["P3"]["gun_aim_target_id"] = "P1"
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	state.submit_action(room, "P1", _knife_attack("P2", 100), {})
	state.submit_action(room, "P2", _knife_attack("P1", 400), {})
	state.submit_action(room, "P3", {
		"type": ActionTypesScript.ACTION_GUN_SHOOT,
		"payload": {"target_id": "P1"},
	}, {})

	return (
		_expect(not bool(room["players"]["P2"].get("alive", true)), "duel attack resolves first")
		and _expect(not bool(room["players"]["P1"].get("alive", true)), "non-duel gun attack resolves after duel")
		and _expect(bool(room["players"]["P3"].get("alive", false)), "non-duel attacker survives")
		and _expect(int(room["players"]["P3"]["inventory"].get("bullets", 0)) == 0, "non-duel attack consumes bullet")
		and _expect(room.get("winner_id") == "P3", "non-duel attack can win after duel")
	)


func _test_rps_conflict_mode_still_falls_back() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {"attackConflictMode": GameStateScript.ATTACK_CONFLICT_MODE_RPS})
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
		_expect(room.get("phase") != ActionTypesScript.PHASE_REACTION_DUEL, "RPS mode does not enter reaction duel")
		and _expect(bool(room["players"]["P1"].get("alive", false)), "RPS winner survives")
		and _expect(not bool(room["players"]["P2"].get("alive", true)), "RPS loser is eliminated")
	)


func _make_duel_room(state, player_count: int, action_player_queue: Array[String]) -> Dictionary:
	var room: Dictionary = state.create_local_room(player_count, {
		"attackConflictMode": GameStateScript.ATTACK_CONFLICT_MODE_REACTION_DUEL,
		"timers": {"reactionDuelSeconds": 5},
	})
	_give_turn(room, action_player_queue)
	return room


func _give_turn(room: Dictionary, action_player_queue: Array[String]) -> void:
	room["round"] = 1
	room["phase"] = ActionTypesScript.PHASE_ACTION_SELECT
	room["current_player_id"] = action_player_queue[0] if not action_player_queue.is_empty() else ""
	room["action_player_queue"] = action_player_queue.duplicate()
	room["pending_actions"] = {}


func _knife_attack(target_id: String, reaction_ms: int) -> Dictionary:
	return {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {
			"target_id": target_id,
			"reactionMs": reaction_ms,
		},
	}


func _event_log_text(room: Dictionary) -> String:
	var parts: Array[String] = []
	var state := GameStateScript.new()
	for event_value in room.get("event_history", []):
		parts.append(state.event_text(event_value))
	return "\n".join(parts)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
