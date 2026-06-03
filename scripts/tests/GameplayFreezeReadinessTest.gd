extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const CombatResolverScript := preload("res://scripts/core/CombatResolver.gd")
const DefenseResolverScript := preload("res://scripts/core/DefenseResolver.gd")
const EventLoggerScript := preload("res://scripts/core/EventLogger.gd")
const GameConfigScript := preload("res://scripts/core/GameConfig.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")
const RoundManagerScript := preload("res://scripts/core/RoundManager.gd")
const TestScenariosScript := preload("res://scripts/core/TestScenarios.gd")


func _init() -> void:
	var failed := false
	failed = not _test_frozen_public_methods_exist() or failed
	failed = not _test_day_9_resolvers_exist() or failed
	failed = not _test_day_10_round_manager_exists() or failed
	failed = not _test_day_11_event_logger_exists() or failed
	failed = not _test_day_14_cowboy_duel_contract() or failed
	failed = not _test_day_15_special_item_contract() or failed
	failed = not _test_frozen_action_types_are_declared() or failed
	failed = not _test_frozen_config_covers_items() or failed
	failed = not _test_frozen_scenarios_and_log_contract() or failed
	failed = not _test_day_12_ui_uses_frozen_rule_entry_points() or failed
	failed = not _test_roadmap_records_freeze_contract() or failed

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
		"submit_reaction_duel",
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


func _test_day_9_resolvers_exist() -> bool:
	var state := GameStateScript.new()
	var combat_resolver := CombatResolverScript.new(state)
	var defense_resolver := DefenseResolverScript.new(state)
	return (
		_expect(combat_resolver.has_method("resolve_attack_actions"), "CombatResolver exposes attack resolution")
		and _expect(combat_resolver.has_method("apply_attack_action"), "CombatResolver exposes single attack application")
		and _expect(defense_resolver.has_method("resolve_damage"), "DefenseResolver exposes damage resolution")
	)


func _test_day_10_round_manager_exists() -> bool:
	var state := GameStateScript.new()
	var round_manager := RoundManagerScript.new(state)
	return (
		_expect(round_manager.has_method("start_game"), "RoundManager exposes game start")
		and _expect(round_manager.has_method("start_next_round"), "RoundManager exposes next-round advance")
		and _expect(round_manager.has_method("submit_rps"), "RoundManager exposes RPS submission")
		and _expect(round_manager.has_method("resolve_rps"), "RoundManager exposes RPS resolution")
		and _expect(round_manager.has_method("submit_action"), "RoundManager exposes action queue submission")
		and _expect(round_manager.has_method("submit_reaction_duel"), "RoundManager exposes reaction duel submission")
		and _expect(round_manager.has_method("resolve_actions"), "RoundManager exposes action queue resolution")
		and _expect(round_manager.has_method("check_victory"), "RoundManager exposes victory check")
	)


func _test_day_11_event_logger_exists() -> bool:
	var room := {
		"round": 3,
		"phase": ActionTypesScript.PHASE_ACTION_SELECT,
	}
	EventLoggerScript.add_event(room, "structured event probe", "test", {"source": "readiness"})
	var event_record: Dictionary = room.get("event_history", [])[0]
	return (
		_expect(room.has("events"), "EventLogger creates visible event log")
		and _expect(room.has("event_history"), "EventLogger creates replay event history")
		and _expect(room.get("event_schema_version", 0) == EventLoggerScript.EVENT_SCHEMA_VERSION, "EventLogger stamps room schema version")
		and _expect(typeof(event_record) == TYPE_DICTIONARY, "EventLogger stores structured records")
		and _expect(EventLoggerScript.event_text(event_record) == "第 3 回合：structured event probe", "EventLogger formats display text")
		and _expect(EventLoggerScript.event_category(event_record) == "test", "EventLogger preserves category")
	)


func _test_day_14_cowboy_duel_contract() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {
		"attackConflictMode": GameStateScript.ATTACK_CONFLICT_MODE_REACTION_DUEL,
		"timers": {"reactionDuelSeconds": 5},
	})
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	room["round"] = 1
	room["phase"] = ActionTypesScript.PHASE_ACTION_SELECT
	room["current_player_id"] = "P1"
	room["action_player_queue"] = ["P1", "P2"]
	room["pending_actions"] = {}

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, {})
	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P1"},
	}, {})

	if not (
		_expect(room.get("phase") == ActionTypesScript.PHASE_REACTION_DUEL, "reaction mode enters cowboy duel phase")
		and _expect(room.get("reaction_duel", {}).get("participants", []).size() == 2, "cowboy duel tracks participants")
	):
		return false

	state.submit_reaction_duel(room, "P1", 100.0, {})
	state.submit_reaction_duel(room, "P2", 500.0, {})
	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_GAME_OVER, "cowboy duel resolves through frozen action flow")
		and _expect(room.get("winner_id") == "P1", "faster cowboy duel reaction wins")
	)


func _test_day_15_special_item_contract() -> bool:
	var config := GameConfigScript.new().load_config()
	var special_config: Dictionary = config.get("specialItems", {})
	var scenarios := TestScenariosScript.new()
	var scenario_ids: Array[String] = []
	for scenario_value in scenarios.list_scenarios():
		var scenario: Dictionary = scenario_value
		scenario_ids.append(str(scenario.get("id", "")))

	var state := GameStateScript.new()
	var room := state.create_local_room(2, {
		"caps": config.get("caps", {}),
		"specialItems": {
			"enabled": true,
			"firstSpawnAfterRounds": 5,
			"minRoundsBetweenSpawns": 3,
			"spawnChance": 1.0,
			"maxActivePerRound": 1,
			"temporaryProtectionRounds": 3,
			"rngSeed": 15015,
			"pool": [ActionTypesScript.SPECIAL_COUNTER_AIM],
		},
	})
	state.start_game(room)
	for _index in range(5):
		state.start_next_round(room)

	var ok := (
		_expect(bool(special_config.get("enabled", false)), "config enables day 15 special items")
		and _expect(int(special_config.get("firstSpawnAfterRounds", 0)) >= 5, "first special item appears only after five rounds")
		and _expect(int(special_config.get("minRoundsBetweenSpawns", 0)) >= 3, "special item spawns keep at least three full gap rounds")
		and _expect(int(special_config.get("maxActivePerRound", 0)) == 1, "only one special item kind can be active in a spawn round")
		and _expect(scenario_ids.has(TestScenariosScript.SCENARIO_SPECIAL_ITEM_REFRESH), "day 15 refresh scenario exists")
		and _expect(scenario_ids.has(TestScenariosScript.SCENARIO_COUNTER_AIM), "day 15 counter aim scenario exists")
		and _expect(scenario_ids.has(TestScenariosScript.SCENARIO_TEMPORARY_PROTECTION), "day 15 temporary protection scenario exists")
		and _expect(scenario_ids.has(TestScenariosScript.SCENARIO_FORCE_LAYER_SWAP), "day 15 force layer swap scenario exists")
		and _expect(int(room.get("round", 0)) == 6, "first deterministic special item spawn can occur on round 6")
		and _expect(str(room.get("active_special_item", {}).get("item_type", "")) == ActionTypesScript.SPECIAL_COUNTER_AIM, "special item spawn stores one item type")
	)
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
		ActionTypesScript.ACTION_PICK_SPECIAL_ITEM,
		ActionTypesScript.ACTION_USE_COUNTER_AIM,
		ActionTypesScript.ACTION_USE_TEMPORARY_PROTECTION,
		ActionTypesScript.ACTION_USE_FORCE_LAYER_SWAP,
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
	var special_items := [
		ActionTypesScript.SPECIAL_COUNTER_AIM,
		ActionTypesScript.SPECIAL_TEMPORARY_PROTECTION,
		ActionTypesScript.SPECIAL_FORCE_LAYER_SWAP,
	]
	var state_values := [
		ActionTypesScript.PHASE_SETUP,
		ActionTypesScript.PHASE_RPS_SELECT,
		ActionTypesScript.PHASE_ACTION_SELECT,
		ActionTypesScript.PHASE_REACTION_DUEL,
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
	for special_item_value in special_items:
		ok = _expect(str(special_item_value) != "", "frozen special item type is declared: %s" % str(special_item_value)) and ok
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
		and _expect(str(config.get("attackConflictMode", "")) == GameStateScript.ATTACK_CONFLICT_MODE_REACTION_DUEL, "config enables day 14 cowboy duel mode")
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
		TestScenariosScript.SCENARIO_COWBOY_DUEL,
		TestScenariosScript.SCENARIO_MULTI_COWBOY_DUEL,
		TestScenariosScript.SCENARIO_SPECIAL_ITEM_REFRESH,
		TestScenariosScript.SCENARIO_COUNTER_AIM,
		TestScenariosScript.SCENARIO_TEMPORARY_PROTECTION,
		TestScenariosScript.SCENARIO_FORCE_LAYER_SWAP,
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


func _test_day_12_ui_uses_frozen_rule_entry_points() -> bool:
	if not _expect(FileAccess.file_exists("res://scripts/ui/MainGame.gd"), "MainGame UI script exists"):
		return false

	var file := FileAccess.open("res://scripts/ui/MainGame.gd", FileAccess.READ)
	if not _expect(file != null, "MainGame UI script can be read"):
		return false

	var text := file.get_as_text()
	var ok := true
	var required_entry_points := [
		"game_state.create_local_room(",
		"game_state.start_game(",
		"game_state.submit_rps(",
		"game_state.get_available_actions(",
		"game_state.validate_action(",
		"game_state.submit_action(",
		"game_state.submit_reaction_duel(",
		"game_state.add_event(",
	]
	for entry_point_value in required_entry_points:
		var entry_point := str(entry_point_value)
		ok = _expect(text.contains(entry_point), "UI keeps frozen GameState entry point: %s" % entry_point) and ok

	var required_intent_payloads := [
		"\"type\": str(option.get(\"type\", \"\"))",
		"\"payload\": _option_payload(option)",
		"\"payload\": {\"target_ids\": target_ids}",
	]
	for payload_value in required_intent_payloads:
		var payload_text := str(payload_value)
		ok = _expect(text.contains(payload_text), "UI submits action intent payload: %s" % payload_text) and ok

	var forbidden_resolver_calls := [
		"CombatResolverScript",
		"DefenseResolverScript",
		"RoundManagerScript",
		"EventLoggerScript",
	]
	for resolver_value in forbidden_resolver_calls:
		var resolver_text := str(resolver_value)
		ok = _expect(not text.contains(resolver_text), "UI does not call resolver module directly: %s" % resolver_text) and ok

	var frozen_state_keys := [
		"money",
		"inventory",
		"alive",
		"layer",
		"pair_distances",
		"gun_aim_target_id",
		"cannon_aim_target_ids",
		"box_state",
		"boxed_by_player_id",
		"pending_rps",
		"pending_actions",
	]
	var write_operators := [" =", " +=", " -=", " *=", " /=", " %="]
	for state_key_value in frozen_state_keys:
		var state_key := str(state_key_value)
		var state_token := "[\"%s\"]" % state_key
		for operator_value in write_operators:
			var state_write := state_token + str(operator_value)
			ok = _expect(not text.contains(state_write), "UI does not directly write frozen rule state: %s" % state_write) and ok

	return ok


func _test_roadmap_records_freeze_contract() -> bool:
	if not _expect(FileAccess.file_exists("res://docs/post-demo-development-roadmap.md"), "roadmap doc exists"):
		return false

	var file := FileAccess.open("res://docs/post-demo-development-roadmap.md", FileAccess.READ)
	if not _expect(file != null, "roadmap doc can be read"):
		return false

	var text := file.get_as_text()
	return (
		_expect(text.contains("v0.2 local full rules"), "roadmap records v0.2 marker")
		and _expect(text.contains("核心规则接口冻结"), "roadmap records public API freeze")
		and _expect(text.contains("已知问题"), "roadmap records known issues")
		and _expect(text.contains("未来趣味玩法 backlog"), "roadmap records future backlog")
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
