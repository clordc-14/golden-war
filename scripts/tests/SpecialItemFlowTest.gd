extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")
const TestScenariosScript := preload("res://scripts/core/TestScenarios.gd")


func _init() -> void:
	var failed := false
	failed = not _test_special_item_schedule_respects_first_round_and_gap() or failed
	failed = not _test_pick_special_item_uses_action_right() or failed
	failed = not _test_counter_aim_redirects_gun_aim() or failed
	failed = not _test_counter_aim_can_make_aiming_player_give_up() or failed
	failed = not _test_temporary_protection_blocks_before_shield() or failed
	failed = not _test_temporary_protection_expires_after_three_rounds() or failed
	failed = not _test_force_layer_swap_clears_invalid_relations() or failed
	failed = not _test_special_item_scenarios_are_available() or failed

	if failed:
		print("Special item flow tests failed.")
		quit(1)
	else:
		print("Special item flow tests passed.")
		quit(0)


func _test_special_item_schedule_respects_first_round_and_gap() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, _special_config([ActionTypesScript.SPECIAL_COUNTER_AIM], 1.0))
	state.start_game(room)

	for _index in range(4):
		state.start_next_round(room)
		if not (
			_expect(int(room.get("round", 0)) <= 5, "pre-spawn rounds stay within first five rounds")
			and _expect(room.get("active_special_item", {}).is_empty(), "no special item appears during the first five rounds")
		):
			return false

	state.start_next_round(room)
	if not (
		_expect(int(room.get("round", 0)) == 6, "first eligible special-item round is round 6")
		and _expect(str(room.get("active_special_item", {}).get("item_type", "")) == ActionTypesScript.SPECIAL_COUNTER_AIM, "round 6 spawns the configured single item")
		and _expect(room.get("special_item_spawn_history", []).size() == 1, "only one special item is recorded for the spawn round")
	):
		return false

	state.start_next_round(room)
	if not (
		_expect(int(room.get("round", 0)) == 7, "round advances after first spawn")
		and _expect(room.get("active_special_item", {}).is_empty(), "unclaimed special item disappears at round end")
	):
		return false

	state.start_next_round(room)
	if not _expect(room.get("active_special_item", {}).is_empty(), "gap round 8 has no special item"):
		return false
	state.start_next_round(room)
	if not _expect(room.get("active_special_item", {}).is_empty(), "gap round 9 has no special item"):
		return false

	state.start_next_round(room)
	return (
		_expect(int(room.get("round", 0)) == 10, "next eligible round is after three full gap rounds")
		and _expect(str(room.get("active_special_item", {}).get("item_type", "")) == ActionTypesScript.SPECIAL_COUNTER_AIM, "next eligible round can spawn again")
		and _expect(room.get("special_item_spawn_history", []).size() == 2, "spawn history records one item per spawn round")
	)


func _test_pick_special_item_uses_action_right() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, _special_config([ActionTypesScript.SPECIAL_COUNTER_AIM], 1.0))
	_give_turn(room, ["P1"])
	room["round"] = 6
	room["active_special_item"] = {
		"item_type": ActionTypesScript.SPECIAL_COUNTER_AIM,
		"round": 6,
	}
	room["last_special_item_round"] = 6

	var validation := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_PICK_SPECIAL_ITEM,
		"payload": {"item_type": ActionTypesScript.SPECIAL_COUNTER_AIM},
	}, _special_config([ActionTypesScript.SPECIAL_COUNTER_AIM], 1.0))
	if not _expect(bool(validation.get("ok", false)), "action-right player can pick active special item"):
		return false

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_PICK_SPECIAL_ITEM,
		"payload": {"item_type": ActionTypesScript.SPECIAL_COUNTER_AIM},
	}, _special_config([ActionTypesScript.SPECIAL_COUNTER_AIM], 1.0))

	return (
		_expect(int(room["players"]["P1"]["special_inventory"].get("counterAim", 0)) == 1, "picked special item enters special inventory")
		and _expect(room.get("active_special_item", {}).is_empty(), "picked special item leaves the board")
	)


func _test_counter_aim_redirects_gun_aim() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(3, _special_config())
	_give_turn(room, ["P2"])
	room["players"]["P2"]["special_inventory"]["counterAim"] = 1
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P1"]["gun_aim_target_id"] = "P2"

	var actions := state.get_available_actions(room, "P2", _special_config())
	if not _expect(_has_counter_aim_option(actions, "P1", "P3"), "counter aim exposes redirect option"):
		return false

	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_USE_COUNTER_AIM,
		"payload": {
			"aiming_player_id": "P1",
			"redirect_target_id": "P3",
		},
	}, _special_config())
	return (
		_expect(room["players"]["P1"].get("gun_aim_target_id", "") == "P3", "counter aim redirects gun aim to selected player")
		and _expect(int(room["players"]["P2"]["special_inventory"].get("counterAim", 0)) == 0, "counter aim item is consumed")
	)


func _test_counter_aim_can_make_aiming_player_give_up() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(3, _special_config())
	_give_turn(room, ["P2"])
	room["players"]["P2"]["special_inventory"]["counterAim"] = 1
	room["players"]["P1"]["inventory"]["cannon"] = 1
	room["players"]["P1"]["cannon_aim_target_ids"] = ["P2"]

	var actions := state.get_available_actions(room, "P2", _special_config())
	if not _expect(_has_counter_aim_option(actions, "P1", ""), "counter aim exposes give-up option"):
		return false

	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_USE_COUNTER_AIM,
		"payload": {
			"aiming_player_id": "P1",
			"redirect_target_id": "",
		},
	}, _special_config())
	return (
		_expect(not room["players"]["P1"].get("cannon_aim_target_ids", []).has("P2"), "counter aim removes original cannon target")
		and _expect(room["players"]["P1"].get("cannon_aim_target_ids", []).is_empty(), "give-up option leaves no redirected cannon target")
		and _expect(int(room["players"]["P2"]["special_inventory"].get("counterAim", 0)) == 0, "counter aim give-up item is consumed")
	)


func _test_temporary_protection_blocks_before_shield() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, _special_config())
	_give_turn(room, ["P2"])
	room["players"]["P2"]["special_inventory"]["temporaryProtection"] = 1
	room["players"]["P2"]["inventory"]["shield"] = 1

	state.submit_action(room, "P2", {"type": ActionTypesScript.ACTION_USE_TEMPORARY_PROTECTION, "payload": {}}, _special_config())
	if not (
		_expect(int(room["players"]["P2"].get("temporary_protection_blocks", 0)) == 1, "temporary protection grants one block")
		and _expect(int(room["players"]["P2"]["special_inventory"].get("temporaryProtection", 0)) == 0, "temporary protection item is consumed")
	):
		return false

	_give_turn(room, ["P1"])
	room["players"]["P1"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, _special_config())

	return (
		_expect(bool(room["players"]["P2"].get("alive", false)), "temporary protection blocks shield-blockable damage")
		and _expect(int(room["players"]["P2"].get("temporary_protection_blocks", 0)) == 0, "temporary protection disappears after blocking")
		and _expect(int(room["players"]["P2"]["inventory"].get("shield", 0)) == 1, "shield remains because protection had priority")
	)


func _test_temporary_protection_expires_after_three_rounds() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, _special_config())
	_give_turn(room, ["P2"])
	room["players"]["P2"]["special_inventory"]["temporaryProtection"] = 1

	state.apply_action(room, "P2", {"type": ActionTypesScript.ACTION_USE_TEMPORARY_PROTECTION, "payload": {}}, _special_config())
	if not (
		_expect(int(room["players"]["P2"].get("temporary_protection_rounds", 0)) == 3, "temporary protection starts with three rounds")
		and _expect(int(room["players"]["P2"].get("temporary_protection_blocks", 0)) == 1, "temporary protection starts with one block")
	):
		return false

	state.start_next_round(room)
	if not _expect(int(room["players"]["P2"].get("temporary_protection_rounds", 0)) == 2, "temporary protection has two rounds left after one round end"):
		return false
	state.start_next_round(room)
	if not _expect(int(room["players"]["P2"].get("temporary_protection_rounds", 0)) == 1, "temporary protection has one round left after two round ends"):
		return false
	state.start_next_round(room)
	return (
		_expect(int(room["players"]["P2"].get("temporary_protection_rounds", 0)) == 0, "temporary protection expires after three round ends")
		and _expect(int(room["players"]["P2"].get("temporary_protection_blocks", 0)) == 0, "temporary protection block expires with duration")
	)


func _test_force_layer_swap_clears_invalid_relations() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(3, _special_config())
	_give_turn(room, ["P2"])
	room["players"]["P2"]["special_inventory"]["forceLayerSwap"] = 1
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P1"]["gun_aim_target_id"] = "P2"
	room["players"]["P3"]["inventory"]["cannon"] = 1
	room["players"]["P3"]["cannon_aim_target_ids"] = ["P2"]
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	state.submit_action(room, "P2", {"type": ActionTypesScript.ACTION_USE_FORCE_LAYER_SWAP, "payload": {}}, _special_config())
	return (
		_expect(room["players"]["P2"].get("layer", "") == ActionTypesScript.LAYER_LOWER, "force layer swap moves player to lower layer")
		and _expect(state.get_pair_distance(room, "P1", "P2") == ActionTypesScript.DISTANCE_FAR, "force layer swap clears now-invalid near relation")
		and _expect(room["players"]["P1"].get("gun_aim_target_id", "") == "", "force layer swap clears incoming gun aim")
		and _expect(not room["players"]["P3"].get("cannon_aim_target_ids", []).has("P2"), "force layer swap clears incoming cannon aim")
		and _expect(int(room["players"]["P2"]["special_inventory"].get("forceLayerSwap", 0)) == 0, "force layer swap item is consumed")
	)


func _test_special_item_scenarios_are_available() -> bool:
	var scenarios := TestScenariosScript.new()
	var ids: Array[String] = []
	for scenario in scenarios.list_scenarios():
		ids.append(str(scenario.get("id", "")))

	return (
		_expect(ids.has(TestScenariosScript.SCENARIO_SPECIAL_ITEM_REFRESH), "special refresh scenario exists")
		and _expect(ids.has(TestScenariosScript.SCENARIO_COUNTER_AIM), "counter aim scenario exists")
		and _expect(ids.has(TestScenariosScript.SCENARIO_TEMPORARY_PROTECTION), "temporary protection scenario exists")
		and _expect(ids.has(TestScenariosScript.SCENARIO_FORCE_LAYER_SWAP), "force layer swap scenario exists")
	)


func _special_config(pool: Array = [], spawn_chance: float = 1.0) -> Dictionary:
	var item_pool := pool if not pool.is_empty() else [
		ActionTypesScript.SPECIAL_COUNTER_AIM,
		ActionTypesScript.SPECIAL_TEMPORARY_PROTECTION,
		ActionTypesScript.SPECIAL_FORCE_LAYER_SWAP,
	]
	return {
		"caps": {
			"counterAim": 1,
			"temporaryProtection": 1,
			"forceLayerSwap": 1,
		},
		"specialItems": {
			"enabled": true,
			"firstSpawnAfterRounds": 5,
			"minRoundsBetweenSpawns": 3,
			"spawnChance": spawn_chance,
			"maxActivePerRound": 1,
			"temporaryProtectionRounds": 3,
			"rngSeed": 15015,
			"pool": item_pool,
		},
	}


func _give_turn(room: Dictionary, action_player_queue: Array[String]) -> void:
	room["round"] = max(1, int(room.get("round", 0)))
	room["phase"] = ActionTypesScript.PHASE_ACTION_SELECT
	room["current_player_id"] = action_player_queue[0] if not action_player_queue.is_empty() else ""
	room["action_player_queue"] = action_player_queue.duplicate()
	room["pending_actions"] = {}


func _has_counter_aim_option(actions: Array, aiming_player_id: String, redirect_target_id: String) -> bool:
	for action in actions:
		if str(action.get("type", "")) != ActionTypesScript.ACTION_USE_COUNTER_AIM:
			continue
		if not bool(action.get("enabled", false)):
			continue

		var payload: Dictionary = action.get("payload", {})
		if (
			str(payload.get("aiming_player_id", "")) == aiming_player_id
			and str(payload.get("redirect_target_id", "")) == redirect_target_id
		):
			return true
	return false


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
