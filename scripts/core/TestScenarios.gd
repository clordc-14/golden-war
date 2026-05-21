extends RefCounted
class_name TestScenarios

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")

const SCENARIO_ECONOMY := "economy_shop"
const SCENARIO_DISTANCE := "distance_aim"
const SCENARIO_ATTACK := "attack_shield"
const SCENARIO_DRAW := "draw_attack"
const SCENARIO_DEMO_REHEARSAL := "demo_rehearsal"


func list_scenarios() -> Array[Dictionary]:
	return [
		{
			"id": SCENARIO_ECONOMY,
			"name": "经济与购买",
			"description": "P1 拥有 5 金，直接测试购买、上限和购买失败原因。",
			"player_count": 2,
		},
		{
			"id": SCENARIO_DISTANCE,
			"name": "距离/层级/瞄准",
			"description": "P1 拥有小刀、枪和铲子，P3 位于下层，用于测试靠近、瞄准和不同层限制。",
			"player_count": 3,
		},
		{
			"id": SCENARIO_ATTACK,
			"name": "攻击与盾牌",
			"description": "P1 已靠近并瞄准 P2，P2 有盾牌，用于测试攻击、防御和消耗。",
			"player_count": 2,
		},
		{
			"id": SCENARIO_DRAW,
			"name": "同时攻击平局",
			"description": "P1 与 P2 都有小刀且互相靠近，可测试同结算点同时淘汰。",
			"player_count": 2,
		},
		{
			"id": SCENARIO_DEMO_REHEARSAL,
			"name": "演示包验收",
			"description": "4 人局，P1 拥有首版核心道具，P2 有盾牌且已被瞄准，P3 在下层，用于演示核心状态和不可用原因。",
			"player_count": 4,
		},
	]


func create_room(scenario_id: String, config: Dictionary = {}) -> Dictionary:
	var state := GameStateScript.new()
	var scenario := get_scenario(scenario_id)
	var room := state.create_local_room(int(scenario.get("player_count", 2)), config)

	match scenario_id:
		SCENARIO_ECONOMY:
			_setup_economy_room(room)
		SCENARIO_DISTANCE:
			_setup_distance_room(room, state)
		SCENARIO_ATTACK:
			_setup_attack_room(room, state)
		SCENARIO_DRAW:
			_setup_draw_room(room, state)
		SCENARIO_DEMO_REHEARSAL:
			_setup_demo_rehearsal_room(room, state)
		_:
			_setup_economy_room(room)

	state.add_event(room, "已载入测试场景：%s。" % str(scenario.get("name", scenario_id)))
	state.add_event(room, str(scenario.get("description", "")))
	return room


func get_scenario(scenario_id: String) -> Dictionary:
	for scenario in list_scenarios():
		if str(scenario.get("id", "")) == scenario_id:
			return scenario
	return list_scenarios()[0]


func _setup_action_phase(room: Dictionary, action_player_queue: Array[String]) -> void:
	room["round"] = 1
	room["phase"] = ActionTypesScript.PHASE_ACTION_SELECT
	room["current_player_id"] = action_player_queue[0] if not action_player_queue.is_empty() else ""
	room["action_player_queue"] = action_player_queue.duplicate()
	room["pending_actions"] = {}
	room["pending_rps"] = {}
	room["winner_id"] = ""
	room["result"] = ""


func _setup_economy_room(room: Dictionary) -> void:
	_setup_action_phase(room, ["P1"])
	room["players"]["P1"]["money"] = 5


func _setup_distance_room(room: Dictionary, state) -> void:
	_setup_action_phase(room, ["P1"])
	room["players"]["P1"]["money"] = 3
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P1"]["inventory"]["bullets"] = 1
	room["players"]["P1"]["inventory"]["shovel"] = 1
	room["players"]["P2"]["inventory"]["gun"] = 1
	room["players"]["P2"]["gun_aim_target_id"] = "P1"
	room["players"]["P3"]["layer"] = ActionTypesScript.LAYER_LOWER
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	state.clear_invalid_relations_for_player(room, "P3")


func _setup_attack_room(room: Dictionary, state) -> void:
	_setup_action_phase(room, ["P1"])
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P1"]["inventory"]["bullets"] = 1
	room["players"]["P1"]["inventory"]["shovel"] = 1
	room["players"]["P1"]["gun_aim_target_id"] = "P2"
	room["players"]["P2"]["inventory"]["shield"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)


func _setup_draw_room(room: Dictionary, state) -> void:
	_setup_action_phase(room, ["P1", "P2"])
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)


func _setup_demo_rehearsal_room(room: Dictionary, state) -> void:
	_setup_action_phase(room, ["P1"])
	room["players"]["P1"]["money"] = 4
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P1"]["inventory"]["bullets"] = 1
	room["players"]["P1"]["inventory"]["shovel"] = 1
	room["players"]["P1"]["gun_aim_target_id"] = "P2"
	room["players"]["P2"]["inventory"]["shield"] = 1
	room["players"]["P3"]["layer"] = ActionTypesScript.LAYER_LOWER
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	state.clear_invalid_relations_for_player(room, "P3")
