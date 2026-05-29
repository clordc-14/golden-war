extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameConfigScript := preload("res://scripts/core/GameConfig.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")
const TestScenariosScript := preload("res://scripts/core/TestScenarios.gd")


func _init() -> void:
	var failed := false
	failed = not _test_frozen_public_methods_exist() or failed
	failed = not _test_frozen_action_types_are_declared() or failed
	failed = not _test_frozen_config_covers_items() or failed
	failed = not _test_frozen_scenarios_and_log_contract() or failed
	failed = not _test_day_seven_freeze_doc_exists() or failed

	if failed:
		print("Gameplay freeze readiness tests failed.")
		quit(1)
	else:
		print("Gameplay freeze readiness tests passed.")
		quit(0)


func _test_frozen_public_methods_exist() -> bool:
	var state := GameStateScript.new()
	var method_names := [
		"create_local_room",
		"start_game",
		"start_next_round",
		"submit_rps",
		"resolve_rps",
		"get_available_actions",
		"validate_action",
		"submit_action",
		"resolve_actions",
		"apply_action",
		"resolve_damage",
		"check_victory",
		"get_pair_distance",
		"set_pair_distance",
		"get_relation_from_self",
		"clear_invalid_relations_for_player",
		"add_event",
	]
	var ok := true
	for method_name_value in method_names:
		var method_name := str(method_name_value)
		ok = _expect(state.has_method(method_name), "GameState keeps frozen public method: %s" % method_name) and ok
	return ok


func _test_frozen_action_types_are_declared() -> bool:
	var action_types := [
		ActionTypesScript.ACTION_PASS,
		ActionTypesScript.ACTION_EARN,
		ActionTypesScript.ACTION_BUY,
		ActionTypesScript.ACTION_MOVE_AWAY,
		ActionTypesScript.ACTION_DIG,
		ActionTypesScript.ACTION_ESCAPE_AIM,
		ActionTypesScript.ACTION_APPROACH,
		ActionTypesScript.ACTION_KNIFE_APPROACH,
		ActionTypesScript.ACTION_KNIFE_ATTACK,
		ActionTypesScript.ACTION_GUN_AIM,
		ActionTypesScript.ACTION_GUN_SHOOT,
		ActionTypesScript.ACTION_SHOVEL_APPROACH,
		ActionTypesScript.ACTION_SHOVEL_ATTACK,
		ActionTypesScript.ACTION_BOX_STUFF,
		ActionTypesScript.ACTION_BOX_LOCK,
		ActionTypesScript.ACTION_BOX_VACUUM,
		ActionTypesScript.ACTION_ESCAPE_BOX,
		ActionTypesScript.ACTION_UNLOCK_BOX,
		ActionTypesScript.ACTION_CANNON_AIM,
		ActionTypesScript.ACTION_CANNON_FIRE,
	]
	var items := [
		ActionTypesScript.ITEM_KNIFE,
		ActionTypesScript.ITEM_SHIELD,
		ActionTypesScript.ITEM_GUN,
		ActionTypesScript.ITEM_BULLET,
		ActionTypesScript.ITEM_SHOVEL,
		ActionTypesScript.ITEM_BOX,
		ActionTypesScript.ITEM_CANNON,
		ActionTypesScript.ITEM_CANNONBALL,
		ActionTypesScript.ITEM_SUBSTITUTE,
		ActionTypesScript.ITEM_COMPANY,
		ActionTypesScript.ITEM_KEY,
		ActionTypesScript.ITEM_SUBSTITUTE_SHIELD,
	]
	var state_values := [
		ActionTypesScript.PHASE_SETUP,
		ActionTypesScript.PHASE_RPS_SELECT,
		ActionTypesScript.PHASE_ACTION_SELECT,
		ActionTypesScript.PHASE_GAME_OVER,
		ActionTypesScript.LAYER_UPPER,
		ActionTypesScript.LAYER_LOWER,
		ActionTypesScript.DISTANCE_FAR,
		ActionTypesScript.DISTANCE_NEAR,
		ActionTypesScript.RELATION_DIFFERENT_LAYER,
		ActionTypesScript.BOX_NONE,
		ActionTypesScript.BOX_INSIDE,
		ActionTypesScript.BOX_LOCKED,
	]

	var ok := true
	for action_value in action_types:
		ok = _expect(str(action_value) != "", "frozen action type is declared: %s" % str(action_value)) and ok
	for item_value in items:
		ok = _expect(str(item_value) != "", "frozen item type is declared: %s" % str(item_value)) and ok
	for state_value in state_values:
		ok = _expect(str(state_value) != "", "frozen state value is declared: %s" % str(state_value)) and ok
	return ok


func _test_frozen_config_covers_items() -> bool:
	var config := GameConfigScript.new().load_config()
	var prices: Dictionary = config.get("prices", {})
	var caps: Dictionary = config.get("caps", {})
	var players: Dictionary = config.get("players", {})
	var expected_items := [
		ActionTypesScript.ITEM_KNIFE,
		ActionTypesScript.ITEM_SHIELD,
		ActionTypesScript.ITEM_GUN,
		ActionTypesScript.ITEM_BULLET,
		ActionTypesScript.ITEM_SHOVEL,
		ActionTypesScript.ITEM_BOX,
		ActionTypesScript.ITEM_CANNON,
		ActionTypesScript.ITEM_CANNONBALL,
		ActionTypesScript.ITEM_SUBSTITUTE,
		ActionTypesScript.ITEM_COMPANY,
		ActionTypesScript.ITEM_KEY,
		ActionTypesScript.ITEM_SUBSTITUTE_SHIELD,
	]

	var ok := (
		_expect(int(players.get("minPlayers", 0)) == 2, "frozen config keeps 2-player minimum")
		and _expect(int(players.get("maxPlayers", 0)) == 4, "frozen config keeps 4-player maximum")
	)
	for item_value in expected_items:
		var item := str(item_value)
		ok = _expect(prices.has(item), "config keeps price for %s" % item) and ok
		ok = _expect(caps.has(_cap_key_for_item(item)), "config keeps cap for %s" % item) and ok
	return ok


func _test_frozen_scenarios_and_log_contract() -> bool:
	var scenarios := TestScenariosScript.new()
	var state := GameStateScript.new()
	var scenario_ids := []
	for scenario_value in scenarios.list_scenarios():
		var scenario: Dictionary = scenario_value
		scenario_ids.append(str(scenario.get("id", "")))
		if not _expect(str(scenario.get("name", "")) != "", "%s keeps display name" % str(scenario.get("id", ""))):
			return false
		if not _expect(str(scenario.get("description", "")) != "", "%s keeps description" % str(scenario.get("id", ""))):
			return false

	var expected_scenarios := [
		TestScenariosScript.SCENARIO_ECONOMY,
		TestScenariosScript.SCENARIO_DISTANCE,
		TestScenariosScript.SCENARIO_ATTACK,
		TestScenariosScript.SCENARIO_DRAW,
		TestScenariosScript.SCENARIO_BOX_CONTROL,
		TestScenariosScript.SCENARIO_CANNON_STRIKE,
		TestScenariosScript.SCENARIO_SUBSTITUTE_DEFENSE,
		TestScenariosScript.SCENARIO_COMPANY_ENGINE,
		TestScenariosScript.SCENARIO_DEMO_TWO_PLAYER_ROUTE,
		TestScenariosScript.SCENARIO_DEMO_THREE_PLAYER_ROUTE,
		TestScenariosScript.SCENARIO_DEMO_REHEARSAL,
	]
	var ok := true
	for scenario_id_value in expected_scenarios:
		var scenario_id := str(scenario_id_value)
		ok = _expect(scenario_ids.has(scenario_id), "frozen scenario exists: %s" % scenario_id) and ok

	var room := scenarios.create_room(TestScenariosScript.SCENARIO_DEMO_REHEARSAL, {})
	state.add_event(room, "Day 7 freeze log probe.")
	var p1_inventory: Dictionary = room["players"]["P1"].get("inventory", {})
	var actions := state.get_available_actions(room, "P1", {})
	ok = (
		_expect(room.get("player_order", []).size() == 4, "demo rehearsal keeps four players")
		and _expect(room.has("events"), "room keeps visible event log")
		and _expect(room.has("event_history"), "room keeps full event history")
		and _expect(str(room.get("event_history", [])[-1]).contains("Day 7 freeze"), "event history records added events")
		and _expect(int(p1_inventory.get("company", 0)) == 1, "demo rehearsal keeps company")
		and _expect(int(p1_inventory.get("key", 0)) == 1, "demo rehearsal keeps key")
		and _expect(_has_action(actions, ActionTypesScript.ACTION_BOX_LOCK), "demo rehearsal exposes box lock")
		and _expect(_has_action(actions, ActionTypesScript.ACTION_CANNON_FIRE), "demo rehearsal exposes cannon fire")
	) and ok
	return ok


func _test_day_seven_freeze_doc_exists() -> bool:
	if not _expect(FileAccess.file_exists("res://docs/day-7-gameplay-freeze.md"), "Day 7 freeze doc exists"):
		return false

	var file := FileAccess.open("res://docs/day-7-gameplay-freeze.md", FileAccess.READ)
	if not _expect(file != null, "Day 7 freeze doc can be read"):
		return false

	var text := file.get_as_text()
	return (
		_expect(text.contains("v0.2 local full rules"), "freeze doc records v0.2 marker")
		and _expect(text.contains("核心规则接口冻结"), "freeze doc records public API freeze")
		and _expect(text.contains("已知问题"), "freeze doc records known issues")
		and _expect(text.contains("未来趣味玩法 backlog"), "freeze doc records future backlog")
	)


func _cap_key_for_item(item: String) -> String:
	match item:
		ActionTypesScript.ITEM_BULLET:
			return "bullets"
		ActionTypesScript.ITEM_CANNONBALL:
			return "cannonballs"
		_:
			return item


func _has_action(actions: Array, action_type: String) -> bool:
	for option_value in actions:
		var option: Dictionary = option_value
		if option.get("type", "") == action_type:
			return true
	return false


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
