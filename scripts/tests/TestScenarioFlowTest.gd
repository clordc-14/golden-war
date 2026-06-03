extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")
const TestScenariosScript := preload("res://scripts/core/TestScenarios.gd")
const PlayerCardScene := preload("res://scenes/ui/PlayerCard.tscn")


func _init() -> void:
	var failed := false
	failed = not _test_scenario_list_has_entries() or failed
	failed = not _test_economy_scenario_shop_state() or failed
	failed = not _test_distance_scenario_blocks_different_layer() or failed
	failed = not _test_attack_scenario_shield_blocks() or failed
	failed = not _test_draw_scenario_can_end_in_draw() or failed
	failed = not _test_cowboy_duel_scenario_enters_reaction_phase() or failed
	failed = not _test_demo_rehearsal_scenario_is_ready() or failed
	failed = not _test_player_card_renders_scenario_cannon_targets() or failed

	if failed:
		print("Test scenario flow tests failed.")
		quit(1)
	else:
		print("Test scenario flow tests passed.")
		quit(0)


func _test_scenario_list_has_entries() -> bool:
	var scenarios := TestScenariosScript.new()
	var entries := scenarios.list_scenarios()
	return (
		_expect(entries.size() >= 4, "scenario list exposes day 8-10 test entries")
		and _expect(str(entries[0].get("id", "")) != "", "scenario entries have ids")
		and _expect(str(entries[0].get("name", "")) != "", "scenario entries have names")
	)


func _test_economy_scenario_shop_state() -> bool:
	var scenarios := TestScenariosScript.new()
	var state := GameStateScript.new()
	var room := scenarios.create_room(TestScenariosScript.SCENARIO_ECONOMY, {})
	var options := state.get_available_actions(room, "P1", {})
	var knife_option := _find_buy_option(options, ActionTypesScript.ITEM_KNIFE)
	var bullet_option := _find_buy_option(options, ActionTypesScript.ITEM_BULLET)

	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_ACTION_SELECT, "economy scenario starts in action phase")
		and _expect(room.get("current_player_id") == "P1", "economy scenario starts with P1")
		and _expect(int(room["players"]["P1"].get("money", 0)) == 5, "economy scenario gives P1 test money")
		and _expect(bool(knife_option.get("enabled", false)), "economy scenario can buy knife")
		and _expect(str(bullet_option.get("reason", "")) == "需要先拥有枪", "economy scenario exposes purchase failure reason")
	)


func _test_distance_scenario_blocks_different_layer() -> bool:
	var scenarios := TestScenariosScript.new()
	var state := GameStateScript.new()
	var room := scenarios.create_room(TestScenariosScript.SCENARIO_DISTANCE, {})
	var p2_aim := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_AIM,
		"payload": {"target_id": "P2"},
	}, {})
	var p3_aim := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_AIM,
		"payload": {"target_id": "P3"},
	}, {})

	return (
		_expect(room["players"]["P3"].get("layer", "") == ActionTypesScript.LAYER_LOWER, "distance scenario puts P3 on lower layer")
		and _expect(bool(p2_aim.get("ok", false)), "distance scenario allows aiming same-layer P2")
		and _expect(not bool(p3_aim.get("ok", true)), "distance scenario blocks aiming different-layer P3")
	)


func _test_attack_scenario_shield_blocks() -> bool:
	var scenarios := TestScenariosScript.new()
	var state := GameStateScript.new()
	var room := scenarios.create_room(TestScenariosScript.SCENARIO_ATTACK, {})

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, {})

	return (
		_expect(bool(room["players"]["P2"].get("alive", false)), "shield scenario keeps P2 alive after first attack")
		and _expect(int(room["players"]["P2"]["inventory"].get("shield", 0)) == 0, "shield scenario consumes P2 shield")
		and _expect(room.get("phase") == ActionTypesScript.PHASE_RPS_SELECT, "shield scenario advances after blocked attack")
	)


func _test_draw_scenario_can_end_in_draw() -> bool:
	var scenarios := TestScenariosScript.new()
	var state := GameStateScript.new()
	var room := scenarios.create_room(TestScenariosScript.SCENARIO_DRAW, {})

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, {})
	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P1"},
	}, {})

	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_GAME_OVER, "draw scenario ends the game")
		and _expect(room.get("result") == "DRAW", "draw scenario can produce draw result")
	)


func _test_cowboy_duel_scenario_enters_reaction_phase() -> bool:
	var scenarios := TestScenariosScript.new()
	var state := GameStateScript.new()
	var room := scenarios.create_room(TestScenariosScript.SCENARIO_COWBOY_DUEL, {})

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, {})
	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P1"},
	}, {})

	if not _expect(room.get("phase") == ActionTypesScript.PHASE_REACTION_DUEL, "cowboy scenario enters reaction duel"):
		return false

	state.submit_reaction_duel(room, "P1", 100.0, {})
	state.submit_reaction_duel(room, "P2", 350.0, {})
	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_GAME_OVER, "cowboy scenario resolves after clicks")
		and _expect(room.get("winner_id") == "P1", "cowboy scenario faster P1 wins")
	)


func _test_demo_rehearsal_scenario_is_ready() -> bool:
	var scenarios := TestScenariosScript.new()
	var state := GameStateScript.new()
	var room := scenarios.create_room(TestScenariosScript.SCENARIO_DEMO_REHEARSAL, {})
	var p1_inventory: Dictionary = room["players"]["P1"].get("inventory", {})
	var p2_inventory: Dictionary = room["players"]["P2"].get("inventory", {})
	var p3_approach := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_APPROACH,
		"payload": {"target_id": "P3"},
	}, {})
	var p2_shoot := state.validate_action(room, "P1", {
		"type": ActionTypesScript.ACTION_GUN_SHOOT,
		"payload": {"target_id": "P2"},
	}, {})

	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_ACTION_SELECT, "demo rehearsal starts in action phase")
		and _expect(room.get("player_order", []).size() == 4, "demo rehearsal uses four players")
		and _expect(int(p1_inventory.get("knife", 0)) == 1, "demo rehearsal gives P1 knife")
		and _expect(int(p1_inventory.get("gun", 0)) == 1, "demo rehearsal gives P1 gun")
		and _expect(int(p1_inventory.get("bullets", 0)) == 1, "demo rehearsal gives P1 bullet")
		and _expect(int(p1_inventory.get("shovel", 0)) == 1, "demo rehearsal gives P1 shovel")
		and _expect(int(p2_inventory.get("shield", 0)) == 1, "demo rehearsal gives P2 shield")
		and _expect(room["players"]["P3"].get("layer", "") == ActionTypesScript.LAYER_LOWER, "demo rehearsal puts P3 on lower layer")
		and _expect(not bool(p3_approach.get("ok", true)), "demo rehearsal exposes different-layer approach failure")
		and _expect(bool(p2_shoot.get("ok", false)), "demo rehearsal can shoot the aimed target")
	)


func _test_player_card_renders_scenario_cannon_targets() -> bool:
	var scenarios := TestScenariosScript.new()
	var room := scenarios.create_room(TestScenariosScript.SCENARIO_COUNTER_AIM, {})
	var card = PlayerCardScene.instantiate()
	var aimed_by_ids: Array[String] = []
	var near_player_names: Array[String] = []
	card.render(room["players"]["P3"], ActionTypesScript.RELATION_SELF, false, aimed_by_ids, near_player_names)
	var rendered_text: String = card.control_label.text
	card.free()
	return _expect(rendered_text.contains("P2"), "player card renders untyped scenario cannon targets")


func _find_buy_option(options: Array, item: String) -> Dictionary:
	for option_value in options:
		var option: Dictionary = option_value
		if option.get("type", "") != ActionTypesScript.ACTION_BUY:
			continue

		var payload_value = option.get("payload", {})
		if typeof(payload_value) != TYPE_DICTIONARY:
			continue

		var payload: Dictionary = payload_value
		if str(payload.get("item", "")) == item:
			return option
	return {}


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
