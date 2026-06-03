extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")


func _init() -> void:
	var failed := false
	failed = not _test_two_player_cowboy_route_keeps_victory_condition() or failed
	failed = not _test_three_player_special_pick_keeps_round_rhythm() or failed
	failed = not _test_four_player_non_duel_attacks_keep_threat_order() or failed

	if failed:
		print("Fun rules acceptance tests failed.")
		quit(1)
	else:
		print("Fun rules acceptance tests passed.")
		quit(0)


func _test_two_player_cowboy_route_keeps_victory_condition() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, _fun_config())
	_give_turn(room, ["P1", "P2"])
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2", "reactionMs": 120},
	}, _fun_config())
	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P1", "reactionMs": 420},
	}, _fun_config())

	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_GAME_OVER, "2-player cowboy route reaches game over")
		and _expect(room.get("result") == "WIN", "2-player cowboy route keeps win result")
		and _expect(room.get("winner_id") == "P1", "faster cowboy duelist wins")
		and _expect(bool(room["players"]["P1"].get("alive", false)), "faster cowboy duelist survives")
		and _expect(not bool(room["players"]["P2"].get("alive", true)), "slower cowboy duelist is eliminated")
		and _expect(int(room["players"]["P2"]["inventory"].get("knife", 0)) == 1, "canceled slower attack keeps its knife")
	)


func _test_three_player_special_pick_keeps_round_rhythm() -> bool:
	var state := GameStateScript.new()
	var config := _fun_config([ActionTypesScript.SPECIAL_COUNTER_AIM], 1.0)
	var room := state.create_local_room(3, config)
	state.start_game(room)
	for _index in range(5):
		state.start_next_round(room)

	if not (
		_expect(int(room.get("round", 0)) == 6, "3-player route reaches first eligible special-item round")
		and _expect(str(room.get("active_special_item", {}).get("item_type", "")) == ActionTypesScript.SPECIAL_COUNTER_AIM, "one configured special item is active")
	):
		return false

	state.submit_rps(room, "P1", ActionTypesScript.RPS_ROCK)
	state.submit_rps(room, "P2", ActionTypesScript.RPS_SCISSORS)
	state.submit_rps(room, "P3", ActionTypesScript.RPS_SCISSORS)
	if not (
		_expect(room.get("phase") == ActionTypesScript.PHASE_ACTION_SELECT, "RPS still grants normal action rights after special spawn")
		and _expect(room.get("action_player_queue", []) == ["P1"], "only RPS winner can pick the special item")
	):
		return false

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_PICK_SPECIAL_ITEM,
		"payload": {"item_type": ActionTypesScript.SPECIAL_COUNTER_AIM},
	}, config)

	return (
		_expect(int(room["players"]["P1"]["special_inventory"].get("counterAim", 0)) == 1, "picked item enters the special inventory")
		and _expect(room.get("active_special_item", {}).is_empty(), "picked special item leaves the board")
		and _expect(int(room.get("round", 0)) == 7, "picking a special item consumes the action and advances the round")
		and _expect(room.get("phase") == ActionTypesScript.PHASE_RPS_SELECT, "round rhythm returns to RPS after pick action")
		and _expect(room.get("winner_id", "") == "", "special item pickup does not create a winner")
	)


func _test_four_player_non_duel_attacks_keep_threat_order() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(4, _fun_config())
	_give_turn(room, ["P1", "P2", "P3", "P4"])
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["gun"] = 1
	room["players"]["P2"]["inventory"]["bullets"] = 1
	room["players"]["P2"]["gun_aim_target_id"] = "P4"
	room["players"]["P3"]["inventory"]["cannon"] = 1
	room["players"]["P3"]["inventory"]["cannonballs"] = 1
	room["players"]["P3"]["cannon_aim_target_ids"] = ["P1"]
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, _fun_config())
	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_GUN_SHOOT,
		"payload": {"target_id": "P4"},
	}, _fun_config())
	state.submit_action(room, "P3", {
		"type": ActionTypesScript.ACTION_CANNON_FIRE,
		"payload": {},
	}, _fun_config())
	state.submit_action(room, "P4", {
		"type": ActionTypesScript.ACTION_PASS,
		"payload": {},
	}, _fun_config())

	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_RPS_SELECT, "4-player threat route continues because two players remain")
		and _expect(room.get("winner_id", "") == "", "4-player threat route does not create a winner while two players survive")
		and _expect(bool(room["players"]["P2"].get("alive", false)), "P2 survives because lower-threat knife was canceled")
		and _expect(bool(room["players"]["P3"].get("alive", false)), "P3 survives after resolving the highest-threat attack")
		and _expect(not bool(room["players"]["P1"].get("alive", true)), "cannon eliminates P1 before knife damage")
		and _expect(not bool(room["players"]["P4"].get("alive", true)), "gun resolves after cannon and eliminates P4")
		and _expect(int(room["players"]["P1"]["inventory"].get("knife", 0)) == 1, "canceled knife attack does not spend the knife")
		and _expect(int(room["players"]["P2"]["inventory"].get("bullets", 0)) == 0, "gun attack spends one bullet")
		and _expect(int(room["players"]["P3"]["inventory"].get("cannonballs", 0)) == 0, "cannon attack spends one cannonball")
	)


func _give_turn(room: Dictionary, action_player_queue: Array[String]) -> void:
	room["round"] = max(1, int(room.get("round", 0)))
	room["phase"] = ActionTypesScript.PHASE_ACTION_SELECT
	room["current_player_id"] = action_player_queue[0] if not action_player_queue.is_empty() else ""
	room["action_player_queue"] = action_player_queue.duplicate()
	room["pending_actions"] = {}


func _fun_config(pool: Array = [], spawn_chance: float = 1.0) -> Dictionary:
	var item_pool := pool if not pool.is_empty() else [
		ActionTypesScript.SPECIAL_COUNTER_AIM,
		ActionTypesScript.SPECIAL_TEMPORARY_PROTECTION,
		ActionTypesScript.SPECIAL_FORCE_LAYER_SWAP,
	]
	return {
		"attackConflictMode": GameStateScript.ATTACK_CONFLICT_MODE_REACTION_DUEL,
		"timers": {"reactionDuelSeconds": 5},
		"caps": {
			"knife": 1,
			"shield": 1,
			"gun": 1,
			"box": 1,
			"bullets": 3,
			"shovel": 1,
			"cannon": 1,
			"cannonballs": 1,
			"substitute": 1,
			"company": 1,
			"key": 1,
			"substituteShield": 1,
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
			"rngSeed": 16016,
			"pool": item_pool,
		},
	}


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
