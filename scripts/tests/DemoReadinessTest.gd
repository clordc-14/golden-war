extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")
const TestScenariosScript := preload("res://scripts/core/TestScenarios.gd")


func _init() -> void:
	var failed := false
	failed = not _test_four_player_room_supports_demo_scope() or failed
	failed = not _test_minimum_demo_loop_can_end_in_win() or failed
	failed = not _test_demo_acceptance_routes_cover_two_to_four_players() or failed
	failed = not _test_two_player_demo_route_can_finish() or failed
	failed = not _test_three_player_demo_route_exposes_box_and_cannon() or failed
	failed = not _test_gun_rule_allows_aim_or_near() or failed
	failed = not _test_demo_rehearsal_scene_exposes_core_states() or failed
	failed = not _test_day_two_scenarios_expose_complete_rules() or failed
	failed = not _test_day_fifteen_scenarios_expose_special_items() or failed
	failed = not _test_event_log_is_capped_for_long_playtest() or failed
	failed = not _test_windows_export_preset_is_ready_for_demo_package() or failed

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


func _test_demo_acceptance_routes_cover_two_to_four_players() -> bool:
	var scenarios := TestScenariosScript.new()
	var expected_counts := {
		TestScenariosScript.SCENARIO_DEMO_TWO_PLAYER_ROUTE: 2,
		TestScenariosScript.SCENARIO_DEMO_THREE_PLAYER_ROUTE: 3,
		TestScenariosScript.SCENARIO_DEMO_REHEARSAL: 4,
	}

	for scenario_id_value in expected_counts.keys():
		var scenario_id := str(scenario_id_value)
		var expected_count := int(expected_counts[scenario_id_value])
		var scenario := scenarios.get_scenario(scenario_id)
		var room := scenarios.create_room(scenario_id, {})
		if not (
			_expect(int(scenario.get("player_count", 0)) == expected_count, "%s advertises expected player count" % scenario_id)
			and _expect(room.get("player_order", []).size() == expected_count, "%s creates expected player count" % scenario_id)
			and _expect(str(scenario.get("name", "")) != "", "%s has display name" % scenario_id)
			and _expect(str(scenario.get("description", "")) != "", "%s has rehearsal description" % scenario_id)
		):
			return false

	return true


func _test_two_player_demo_route_can_finish() -> bool:
	var scenarios := TestScenariosScript.new()
	var state := GameStateScript.new()
	var room := scenarios.create_room(TestScenariosScript.SCENARIO_DEMO_TWO_PLAYER_ROUTE, {})
	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, {})

	return (
		_expect(room.get("phase", "") == ActionTypesScript.PHASE_GAME_OVER, "2-player demo route reaches game over")
		and _expect(room.get("winner_id", "") == "P1", "2-player demo route records P1 winner")
		and _expect(not bool(room["players"]["P2"].get("alive", true)), "2-player demo route eliminates P2")
	)


func _test_three_player_demo_route_exposes_box_and_cannon() -> bool:
	var scenarios := TestScenariosScript.new()
	var state := GameStateScript.new()
	var room := scenarios.create_room(TestScenariosScript.SCENARIO_DEMO_THREE_PLAYER_ROUTE, {})
	var box_lock := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_BOX_LOCK,
		"payload": {"target_id": "P2"},
	}, {})
	var cannon_fire := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_CANNON_FIRE,
		"payload": {},
	}, {})
	if not (
		_expect(room.get("player_order", []).size() == 3, "3-player demo route uses three players")
		and _expect(room["players"]["P2"].get("box_state", "") == ActionTypesScript.BOX_INSIDE, "3-player demo route starts P2 inside box")
		and _expect(int(room["players"]["P3"]["inventory"].get("substitute", 0)) == 1, "3-player demo route gives P3 substitute")
		and _expect(bool(box_lock.get("ok", false)), "3-player demo route can lock box")
		and _expect(bool(cannon_fire.get("ok", false)), "3-player demo route can fire cannon")
	):
		return false

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_CANNON_FIRE,
		"payload": {},
	}, {})
	return (
		_expect(not bool(room["players"]["P2"].get("alive", true)), "3-player cannon demo eliminates boxed target")
		and _expect(bool(room["players"]["P3"].get("alive", false)), "3-player cannon demo keeps substitute target alive")
		and _expect(int(room["players"]["P3"]["inventory"].get("substitute", 0)) == 0, "3-player cannon demo consumes substitute")
		and _expect(int(room["players"]["P1"]["inventory"].get("cannonballs", 0)) == 0, "3-player cannon demo consumes cannonball")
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
	var box_lock := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_BOX_LOCK,
		"payload": {"target_id": "P4"},
	}, {})
	var cannon_fire := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_CANNON_FIRE,
		"payload": {},
	}, {})
	var income_room := scenarios.create_room(TestScenariosScript.SCENARIO_DEMO_REHEARSAL, {})
	var start_money := int(income_room["players"]["P1"].get("money", 0))
	state.submit_action(income_room, "P1", {"type": ActionTypesScript.ACTION_PASS, "payload": {}}, {})

	return (
		_expect(room.get("player_order", []).size() == 4, "demo rehearsal uses full player count")
		and _expect(int(p1_inventory.get("knife", 0)) == 1, "demo rehearsal includes knife")
		and _expect(int(p1_inventory.get("gun", 0)) == 1, "demo rehearsal includes gun")
		and _expect(int(p1_inventory.get("bullets", 0)) == 1, "demo rehearsal includes bullet")
		and _expect(int(p1_inventory.get("shovel", 0)) == 1, "demo rehearsal includes shovel")
		and _expect(int(p1_inventory.get("box", 0)) == 1, "demo rehearsal includes box")
		and _expect(int(p1_inventory.get("cannon", 0)) == 1, "demo rehearsal includes cannon")
		and _expect(int(p1_inventory.get("cannonballs", 0)) == 1, "demo rehearsal includes cannonball")
		and _expect(int(p1_inventory.get("substitute", 0)) == 1, "demo rehearsal includes substitute")
		and _expect(int(p1_inventory.get("substituteShield", 0)) == 1, "demo rehearsal includes substitute shield")
		and _expect(int(p1_inventory.get("company", 0)) == 1, "demo rehearsal includes company")
		and _expect(int(p1_inventory.get("key", 0)) == 1, "demo rehearsal includes key")
		and _expect(room["players"]["P1"].get("gun_aim_target_id", "") == "P2", "demo rehearsal includes saved aim")
		and _expect(room["players"]["P1"].get("cannon_aim_target_ids", []).size() == 2, "demo rehearsal includes cannon targets")
		and _expect(room["players"]["P4"].get("box_state", "") == ActionTypesScript.BOX_INSIDE, "demo rehearsal includes box state")
		and _expect(not bool(different_layer_aim.get("ok", true)), "demo rehearsal shows different-layer rule")
		and _expect(bool(aimed_shot.get("ok", false)), "demo rehearsal allows aimed shot")
		and _expect(bool(box_lock.get("ok", false)), "demo rehearsal allows box lock")
		and _expect(bool(cannon_fire.get("ok", false)), "demo rehearsal allows cannon fire")
		and _expect(int(income_room["players"]["P1"].get("money", 0)) == start_money + 1, "demo rehearsal shows company income")
	)


func _test_day_two_scenarios_expose_complete_rules() -> bool:
	var scenarios := TestScenariosScript.new()
	var state := GameStateScript.new()
	var ids := []
	for scenario_value in scenarios.list_scenarios():
		var scenario = scenario_value
		ids.append(str(scenario.get("id", "")))

	if not (
		_expect(ids.has(TestScenariosScript.SCENARIO_BOX_CONTROL), "day 2 exposes box scenario")
		and _expect(ids.has(TestScenariosScript.SCENARIO_CANNON_STRIKE), "day 2 exposes cannon scenario")
		and _expect(ids.has(TestScenariosScript.SCENARIO_SUBSTITUTE_DEFENSE), "day 2 exposes substitute scenario")
		and _expect(ids.has(TestScenariosScript.SCENARIO_COMPANY_ENGINE), "day 2 exposes company scenario")
	):
		return false

	var box_room := scenarios.create_room(TestScenariosScript.SCENARIO_BOX_CONTROL, {})
	var box_lock := state.validate_action(box_room, "P1", {
		"type": ActionTypesScript.ACTION_BOX_LOCK,
		"payload": {"target_id": "P2"},
	}, {})
	if not (
		_expect(int(box_room["players"]["P1"]["inventory"].get("box", 0)) == 1, "box scenario gives P1 box")
		and _expect(box_room["players"]["P2"].get("box_state", "") == ActionTypesScript.BOX_INSIDE, "box scenario starts P2 inside box")
		and _expect(bool(box_lock.get("ok", false)), "box scenario can lock immediately")
	):
		return false

	var cannon_room := scenarios.create_room(TestScenariosScript.SCENARIO_CANNON_STRIKE, {})
	var cannon_fire := state.validate_action(cannon_room, "P1", {
		"type": ActionTypesScript.ACTION_CANNON_FIRE,
		"payload": {},
	}, {})
	if not (
		_expect(cannon_room["players"]["P1"].get("cannon_aim_target_ids", []).size() == 2, "cannon scenario stores two targets")
		and _expect(bool(cannon_fire.get("ok", false)), "cannon scenario can fire immediately")
	):
		return false

	var substitute_room := scenarios.create_room(TestScenariosScript.SCENARIO_SUBSTITUTE_DEFENSE, {})
	state.submit_action(substitute_room, "P2", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P1"},
	}, {})
	if not (
		_expect(bool(substitute_room["players"]["P1"].get("alive", false)), "substitute scenario keeps target alive")
		and _expect(int(substitute_room["players"]["P1"]["inventory"].get("substituteShield", 0)) == 0, "substitute scenario consumes substitute shield first")
		and _expect(int(substitute_room["players"]["P1"]["inventory"].get("substitute", 0)) == 1, "substitute scenario keeps substitute after shield block")
	):
		return false

	var company_room := scenarios.create_room(TestScenariosScript.SCENARIO_COMPANY_ENGINE, {})
	state.submit_action(company_room, "P1", {"type": ActionTypesScript.ACTION_PASS, "payload": {}}, {})
	return _expect(int(company_room["players"]["P1"].get("money", 0)) == 3, "company scenario pays next-round income")


func _test_day_fifteen_scenarios_expose_special_items() -> bool:
	var scenarios := TestScenariosScript.new()
	var state := GameStateScript.new()
	var ids := []
	for scenario_value in scenarios.list_scenarios():
		var scenario = scenario_value
		ids.append(str(scenario.get("id", "")))

	if not (
		_expect(ids.has(TestScenariosScript.SCENARIO_SPECIAL_ITEM_REFRESH), "day 15 exposes special refresh scenario")
		and _expect(ids.has(TestScenariosScript.SCENARIO_COUNTER_AIM), "day 15 exposes counter aim scenario")
		and _expect(ids.has(TestScenariosScript.SCENARIO_TEMPORARY_PROTECTION), "day 15 exposes temporary protection scenario")
		and _expect(ids.has(TestScenariosScript.SCENARIO_FORCE_LAYER_SWAP), "day 15 exposes force layer swap scenario")
	):
		return false

	var refresh_room := scenarios.create_room(TestScenariosScript.SCENARIO_SPECIAL_ITEM_REFRESH, {})
	var refresh_actions := state.get_available_actions(refresh_room, "P1", {})
	if not (
		_expect(str(refresh_room.get("active_special_item", {}).get("item_type", "")) == ActionTypesScript.SPECIAL_COUNTER_AIM, "refresh scenario starts with one active special item")
		and _expect(_has_action(refresh_actions, ActionTypesScript.ACTION_PICK_SPECIAL_ITEM), "refresh scenario exposes pick special item action")
	):
		return false

	var counter_room := scenarios.create_room(TestScenariosScript.SCENARIO_COUNTER_AIM, {})
	var counter_actions := state.get_available_actions(counter_room, "P2", {})
	if not (
		_expect(int(counter_room["players"]["P2"]["special_inventory"].get("counterAim", 0)) == 1, "counter scenario gives P2 counter aim")
		and _expect(_has_action(counter_actions, ActionTypesScript.ACTION_USE_COUNTER_AIM), "counter scenario exposes counter aim action")
	):
		return false

	var protection_room := scenarios.create_room(TestScenariosScript.SCENARIO_TEMPORARY_PROTECTION, {})
	var protection_actions := state.get_available_actions(protection_room, "P2", {})
	if not (
		_expect(int(protection_room["players"]["P2"]["special_inventory"].get("temporaryProtection", 0)) == 1, "protection scenario gives P2 temporary protection")
		and _expect(_has_action(protection_actions, ActionTypesScript.ACTION_USE_TEMPORARY_PROTECTION), "protection scenario exposes temporary protection action")
	):
		return false

	var swap_room := scenarios.create_room(TestScenariosScript.SCENARIO_FORCE_LAYER_SWAP, {})
	var swap_actions := state.get_available_actions(swap_room, "P2", {})
	return (
		_expect(int(swap_room["players"]["P2"]["special_inventory"].get("forceLayerSwap", 0)) == 1, "swap scenario gives P2 force layer swap")
		and _expect(_has_action(swap_actions, ActionTypesScript.ACTION_USE_FORCE_LAYER_SWAP), "swap scenario exposes force layer swap action")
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


func _test_windows_export_preset_is_ready_for_demo_package() -> bool:
	if not _expect(FileAccess.file_exists("res://export_presets.cfg"), "Windows export preset file exists"):
		return false

	var file := FileAccess.open("res://export_presets.cfg", FileAccess.READ)
	if not _expect(file != null, "Windows export preset file can be read"):
		return false

	var text := file.get_as_text()
	return (
		_expect(text.contains("name=\"Windows Demo\""), "Windows Demo preset exists")
		and _expect(text.contains("platform=\"Windows Desktop\""), "Windows Demo targets Windows Desktop")
		and _expect(text.contains("export_path=\"builds/windows/GoldenWarDemo.exe\""), "Windows Demo exports to expected path")
		and _expect(text.contains("binary_format/embed_pck=true"), "Windows Demo embeds pck for handoff")
		and _expect(text.contains("application/product_name=\"Golden War Demo\""), "Windows Demo has product name")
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


func _has_action(actions: Array, action_type: String) -> bool:
	for option_value in actions:
		var option: Dictionary = option_value
		if option.get("type", "") == action_type and bool(option.get("enabled", false)):
			return true
	return false


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
