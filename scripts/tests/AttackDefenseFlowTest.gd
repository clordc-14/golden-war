extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")


func _init() -> void:
	var failed := false
	failed = not _test_knife_attack_eliminates_and_consumes_knife() or failed
	failed = not _test_shield_blocks_attack_and_is_consumed() or failed
	failed = not _test_gun_shoot_requires_aim_or_near() or failed
	failed = not _test_gun_can_shoot_aimed_far_target() or failed
	failed = not _test_shovel_attack_eliminates_and_consumes_shovel() or failed
	failed = not _test_elimination_clears_near_relations_and_gun_aims() or failed
	failed = not _test_simultaneous_attacks_can_draw() or failed

	if failed:
		print("Attack and defense flow tests failed.")
		quit(1)
	else:
		print("Attack and defense flow tests passed.")
		quit(0)


func _test_knife_attack_eliminates_and_consumes_knife() -> bool:
	var state := GameStateScript.new()
	var room := _make_action_room_for_player(state, "P1")
	room["players"]["P1"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, {})

	var p1_inventory: Dictionary = room["players"]["P1"].get("inventory", {})
	return (
		_expect(not bool(room["players"]["P2"].get("alive", true)), "knife attack eliminates unshielded target")
		and _expect(int(p1_inventory.get("knife", 0)) == 0, "knife attack consumes knife")
		and _expect(room.get("phase") == ActionTypesScript.PHASE_GAME_OVER, "last survivor ends the game")
		and _expect(room.get("winner_id") == "P1", "attacker wins after eliminating final opponent")
	)


func _test_shield_blocks_attack_and_is_consumed() -> bool:
	var state := GameStateScript.new()
	var room := _make_action_room_for_player(state, "P1")
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["shield"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, {})

	var p1_inventory: Dictionary = room["players"]["P1"].get("inventory", {})
	var p2_inventory: Dictionary = room["players"]["P2"].get("inventory", {})
	return (
		_expect(bool(room["players"]["P2"].get("alive", false)), "shield keeps target alive")
		and _expect(int(p2_inventory.get("shield", 0)) == 0, "shield is consumed after blocking")
		and _expect(int(p1_inventory.get("knife", 0)) == 0, "blocked knife attack still consumes knife")
		and _expect(room.get("phase") == ActionTypesScript.PHASE_RPS_SELECT, "blocked attack advances to next round")
	)


func _test_gun_shoot_requires_aim_or_near() -> bool:
	var state := GameStateScript.new()
	var room := _make_action_room_for_player(state, "P1")
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P1"]["inventory"]["bullets"] = 1

	var far_validation := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_SHOOT,
		"payload": {"target_id": "P2"},
	}, {})
	if not _expect(not bool(far_validation.get("ok", true)), "gun cannot shoot far target without aim"):
		return false

	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	var near_validation := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_SHOOT,
		"payload": {"target_id": "P2"},
	}, {})
	if not _expect(bool(near_validation.get("ok", false)), "gun can shoot near target without aim"):
		return false

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_SHOOT,
		"payload": {"target_id": "P2"},
	}, {})

	var p1_inventory: Dictionary = room["players"]["P1"].get("inventory", {})
	return (
		_expect(not bool(room["players"]["P2"].get("alive", true)), "near gun shot eliminates target")
		and _expect(int(p1_inventory.get("bullets", 0)) == 0, "gun shot consumes one bullet")
		and _expect(int(p1_inventory.get("gun", 0)) == 1, "gun shot keeps the gun")
	)


func _test_gun_can_shoot_aimed_far_target() -> bool:
	var state := GameStateScript.new()
	var room := _make_action_room_for_player(state, "P1")
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P1"]["inventory"]["bullets"] = 1
	room["players"]["P1"]["gun_aim_target_id"] = "P2"

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_SHOOT,
		"payload": {},
	}, {})

	var p1_inventory: Dictionary = room["players"]["P1"].get("inventory", {})
	return (
		_expect(not bool(room["players"]["P2"].get("alive", true)), "gun can shoot stored aim target")
		and _expect(int(p1_inventory.get("bullets", 0)) == 0, "aimed gun shot consumes bullet")
	)


func _test_shovel_attack_eliminates_and_consumes_shovel() -> bool:
	var state := GameStateScript.new()
	var room := _make_action_room_for_player(state, "P1")
	room["players"]["P1"]["inventory"]["shovel"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_SHOVEL_ATTACK,
		"payload": {"target_id": "P2"},
	}, {})

	var p1_inventory: Dictionary = room["players"]["P1"].get("inventory", {})
	return (
		_expect(not bool(room["players"]["P2"].get("alive", true)), "shovel attack eliminates unshielded target")
		and _expect(int(p1_inventory.get("shovel", 0)) == 0, "shovel attack consumes shovel")
	)


func _test_elimination_clears_near_relations_and_gun_aims() -> bool:
	var state := GameStateScript.new()
	var room := _make_manual_action_room(state, 3, ["P1"])
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["gun"] = 1
	room["players"]["P2"]["gun_aim_target_id"] = "P1"
	room["players"]["P3"]["inventory"]["gun"] = 1
	room["players"]["P3"]["gun_aim_target_id"] = "P2"
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	state.set_pair_distance(room, "P2", "P3", ActionTypesScript.DISTANCE_NEAR)

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, {})

	return (
		_expect(not bool(room["players"]["P2"].get("alive", true)), "target is eliminated")
		and _expect(state.get_pair_distance(room, "P1", "P2") == ActionTypesScript.DISTANCE_FAR, "elimination clears attacker-target near relation")
		and _expect(state.get_pair_distance(room, "P2", "P3") == ActionTypesScript.DISTANCE_FAR, "elimination clears all target near relations")
		and _expect(room["players"]["P2"].get("gun_aim_target_id", "") == "", "elimination clears target's own aim")
		and _expect(room["players"]["P3"].get("gun_aim_target_id", "") == "", "elimination clears incoming aim to target")
	)


func _test_simultaneous_attacks_can_draw() -> bool:
	var state := GameStateScript.new()
	var room := _make_manual_action_room(state, 2, ["P1", "P2"])
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, {})
	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P1"},
	}, {})

	return (
		_expect(not bool(room["players"]["P1"].get("alive", true)), "simultaneous attack eliminates P1")
		and _expect(not bool(room["players"]["P2"].get("alive", true)), "simultaneous attack eliminates P2")
		and _expect(room.get("phase") == ActionTypesScript.PHASE_GAME_OVER, "simultaneous eliminations end the game")
		and _expect(room.get("result") == "DRAW", "zero survivors is a draw")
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
