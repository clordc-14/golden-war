extends RefCounted
class_name TestScenarios

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")

const SCENARIO_ECONOMY := "economy_shop"
const SCENARIO_DISTANCE := "distance_aim"
const SCENARIO_ATTACK := "attack_shield"
const SCENARIO_DRAW := "draw_attack"
const SCENARIO_BOX_CONTROL := "box_control"
const SCENARIO_CANNON_STRIKE := "cannon_strike"
const SCENARIO_SUBSTITUTE_DEFENSE := "substitute_defense"
const SCENARIO_COMPANY_ENGINE := "company_engine"
const SCENARIO_COWBOY_DUEL := "cowboy_duel"
const SCENARIO_MULTI_COWBOY_DUEL := "multi_cowboy_duel"
const SCENARIO_SPECIAL_ITEM_REFRESH := "special_item_refresh"
const SCENARIO_COUNTER_AIM := "counter_aim"
const SCENARIO_TEMPORARY_PROTECTION := "temporary_protection"
const SCENARIO_FORCE_LAYER_SWAP := "force_layer_swap"
const SCENARIO_DEMO_TWO_PLAYER_ROUTE := "demo_two_player_route"
const SCENARIO_DEMO_THREE_PLAYER_ROUTE := "demo_three_player_route"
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
			"id": SCENARIO_BOX_CONTROL,
			"name": "箱子控制链",
			"description": "P1 拥有箱子且已将 P2 塞入箱子，可直接测试上锁、抽空氧气、钥匙和逃出箱子。",
			"player_count": 2,
		},
		{
			"id": SCENARIO_CANNON_STRIKE,
			"name": "大炮双目标",
			"description": "P1 拥有大炮和炮弹，已瞄准 P2/P3，可直接测试双目标开炮、盾牌无效和替身抵挡。",
			"player_count": 3,
		},
		{
			"id": SCENARIO_SUBSTITUTE_DEFENSE,
			"name": "替身防御",
			"description": "P2 正在攻击拥有替身与替身盾牌的 P1，可直接测试替身盾牌优先抵挡和替身防御。",
			"player_count": 2,
		},
		{
			"id": SCENARIO_COMPANY_ENGINE,
			"name": "公司收入",
			"description": "P1 已拥有公司，可直接测试回合开始收入、公司持有上限和赚钱叠加。",
			"player_count": 2,
		},
		{
			"id": SCENARIO_COWBOY_DUEL,
			"name": "牛仔对决",
			"description": "P1 与 P2 都有小刀且互相靠近；两人同回合攻击会进入牛仔对决反应窗口。",
			"player_count": 2,
		},
		{
			"id": SCENARIO_MULTI_COWBOY_DUEL,
			"name": "多人牛仔对决",
			"description": "P1/P2/P3 构成互打链路，P4 可执行非互打攻击，用于验证反应排序与威胁等级结算。",
			"player_count": 4,
		},
		{
			"id": SCENARIO_SPECIAL_ITEM_REFRESH,
			"name": "特殊道具刷新",
			"description": "第 6 回合已生成一种特殊道具，可测试行动权获取；刷新规则要求前 5 回合不出现，出现间隔至少 3 个完整回合。",
			"player_count": 2,
		},
		{
			"id": SCENARIO_COUNTER_AIM,
			"name": "反制瞄准",
			"description": "P2 持有反制瞄准且正被 P1 的枪和 P3 的大炮瞄准，可直接测试让原瞄准方改瞄其他存活玩家或放弃瞄准。",
			"player_count": 3,
		},
		{
			"id": SCENARIO_TEMPORARY_PROTECTION,
			"name": "临时保护",
			"description": "P2 持有临时保护和盾牌，P1 可用小刀攻击；先让 P2 使用保护，再确认保护罩像盾牌一样抵挡伤害且优先于盾牌消耗。",
			"player_count": 2,
		},
		{
			"id": SCENARIO_FORCE_LAYER_SWAP,
			"name": "强制换层",
			"description": "P2 持有强制换层且与 P1 靠近并被瞄准，可直接测试换层和关系清理。",
			"player_count": 3,
		},
		{
			"id": SCENARIO_DEMO_TWO_PLAYER_ROUTE,
			"name": "2 人演示路线",
			"description": "P1 已拥有小刀并靠近 P2，可直接演示行动结算、淘汰和胜利。",
			"player_count": 2,
		},
		{
			"id": SCENARIO_DEMO_THREE_PLAYER_ROUTE,
			"name": "3 人演示路线",
			"description": "P1 可演示箱子上锁和大炮双目标；P2 已在箱子中，P3 拥有替身。",
			"player_count": 3,
		},
		{
			"id": SCENARIO_DEMO_REHEARSAL,
			"name": "4 人演示包验收",
			"description": "4 人局，P1 拥有完整首版核心道具，P2 有盾牌且已被瞄准，P3 在下层，P4 已在箱子中。",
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
		SCENARIO_BOX_CONTROL:
			_setup_box_control_room(room, state)
		SCENARIO_CANNON_STRIKE:
			_setup_cannon_strike_room(room, state)
		SCENARIO_SUBSTITUTE_DEFENSE:
			_setup_substitute_defense_room(room, state)
		SCENARIO_COMPANY_ENGINE:
			_setup_company_engine_room(room)
		SCENARIO_COWBOY_DUEL:
			_setup_cowboy_duel_room(room, state)
		SCENARIO_MULTI_COWBOY_DUEL:
			_setup_multi_cowboy_duel_room(room, state)
		SCENARIO_SPECIAL_ITEM_REFRESH:
			_setup_special_item_refresh_room(room)
		SCENARIO_COUNTER_AIM:
			_setup_counter_aim_room(room)
		SCENARIO_TEMPORARY_PROTECTION:
			_setup_temporary_protection_room(room, state)
		SCENARIO_FORCE_LAYER_SWAP:
			_setup_force_layer_swap_room(room, state)
		SCENARIO_DEMO_TWO_PLAYER_ROUTE:
			_setup_demo_two_player_route_room(room, state)
		SCENARIO_DEMO_THREE_PLAYER_ROUTE:
			_setup_demo_three_player_route_room(room, state)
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


func _setup_box_control_room(room: Dictionary, state) -> void:
	_setup_action_phase(room, ["P1"])
	room["players"]["P1"]["inventory"]["box"] = 1
	room["players"]["P2"]["money"] = 1
	room["players"]["P2"]["box_state"] = ActionTypesScript.BOX_INSIDE
	room["players"]["P2"]["boxed_by_player_id"] = "P1"
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)


func _setup_cannon_strike_room(room: Dictionary, state) -> void:
	_setup_action_phase(room, ["P1"])
	room["players"]["P1"]["inventory"]["cannon"] = 1
	room["players"]["P1"]["inventory"]["cannonballs"] = 1
	room["players"]["P1"]["cannon_aim_target_ids"] = ["P2", "P3"]
	room["players"]["P2"]["inventory"]["shield"] = 1
	room["players"]["P3"]["inventory"]["substitute"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_FAR)
	state.set_pair_distance(room, "P1", "P3", ActionTypesScript.DISTANCE_FAR)


func _setup_substitute_defense_room(room: Dictionary, state) -> void:
	_setup_action_phase(room, ["P2"])
	room["players"]["P1"]["inventory"]["substitute"] = 1
	room["players"]["P1"]["inventory"]["substituteShield"] = 1
	room["players"]["P2"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)


func _setup_company_engine_room(room: Dictionary) -> void:
	_setup_action_phase(room, ["P1"])
	room["players"]["P1"]["money"] = 2
	room["players"]["P1"]["inventory"]["company"] = 1


func _setup_cowboy_duel_room(room: Dictionary, state) -> void:
	_setup_action_phase(room, ["P1", "P2"])
	room["attack_conflict_mode"] = GameStateScript.ATTACK_CONFLICT_MODE_REACTION_DUEL
	room["reaction_duel_seconds"] = 5.0
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)


func _setup_multi_cowboy_duel_room(room: Dictionary, state) -> void:
	_setup_action_phase(room, ["P1", "P2", "P3", "P4"])
	room["attack_conflict_mode"] = GameStateScript.ATTACK_CONFLICT_MODE_REACTION_DUEL
	room["reaction_duel_seconds"] = 5.0
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["knife"] = 1
	room["players"]["P3"]["inventory"]["knife"] = 1
	room["players"]["P4"]["inventory"]["gun"] = 1
	room["players"]["P4"]["inventory"]["bullets"] = 1
	room["players"]["P4"]["gun_aim_target_id"] = "P1"
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	state.set_pair_distance(room, "P2", "P3", ActionTypesScript.DISTANCE_NEAR)
	state.set_pair_distance(room, "P3", "P1", ActionTypesScript.DISTANCE_NEAR)


func _setup_special_item_refresh_room(room: Dictionary) -> void:
	_setup_action_phase(room, ["P1"])
	room["round"] = 6
	room["special_items_enabled"] = true
	room["special_item_first_spawn_after_rounds"] = 5
	room["special_item_min_rounds_between_spawns"] = 3
	room["last_special_item_round"] = 6
	room["active_special_item"] = {
		"item_type": ActionTypesScript.SPECIAL_COUNTER_AIM,
		"round": 6,
	}
	room["next_special_item"] = {}


func _setup_counter_aim_room(room: Dictionary) -> void:
	_setup_action_phase(room, ["P2"])
	room["players"]["P2"]["special_inventory"]["counterAim"] = 1
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P1"]["gun_aim_target_id"] = "P2"
	room["players"]["P3"]["inventory"]["cannon"] = 1
	room["players"]["P3"]["cannon_aim_target_ids"] = ["P2"]


func _setup_temporary_protection_room(room: Dictionary, state) -> void:
	_setup_action_phase(room, ["P2"])
	room["players"]["P2"]["special_inventory"]["temporaryProtection"] = 1
	room["players"]["P2"]["inventory"]["shield"] = 1
	room["players"]["P1"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)


func _setup_force_layer_swap_room(room: Dictionary, state) -> void:
	_setup_action_phase(room, ["P2"])
	room["players"]["P2"]["special_inventory"]["forceLayerSwap"] = 1
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P1"]["gun_aim_target_id"] = "P2"
	room["players"]["P3"]["inventory"]["cannon"] = 1
	room["players"]["P3"]["cannon_aim_target_ids"] = ["P2"]
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)


func _setup_demo_two_player_route_room(room: Dictionary, state) -> void:
	_setup_action_phase(room, ["P1"])
	room["players"]["P1"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)


func _setup_demo_three_player_route_room(room: Dictionary, state) -> void:
	_setup_action_phase(room, ["P1"])
	room["players"]["P1"]["inventory"]["box"] = 1
	room["players"]["P1"]["inventory"]["cannon"] = 1
	room["players"]["P1"]["inventory"]["cannonballs"] = 1
	room["players"]["P1"]["cannon_aim_target_ids"] = ["P2", "P3"]
	room["players"]["P2"]["money"] = 1
	room["players"]["P2"]["box_state"] = ActionTypesScript.BOX_INSIDE
	room["players"]["P2"]["boxed_by_player_id"] = "P1"
	room["players"]["P3"]["inventory"]["substitute"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	state.set_pair_distance(room, "P1", "P3", ActionTypesScript.DISTANCE_FAR)


func _setup_demo_rehearsal_room(room: Dictionary, state) -> void:
	_setup_action_phase(room, ["P1"])
	room["players"]["P1"]["money"] = 12
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P1"]["inventory"]["gun"] = 1
	room["players"]["P1"]["inventory"]["bullets"] = 1
	room["players"]["P1"]["inventory"]["shovel"] = 1
	room["players"]["P1"]["inventory"]["box"] = 1
	room["players"]["P1"]["inventory"]["cannon"] = 1
	room["players"]["P1"]["inventory"]["cannonballs"] = 1
	room["players"]["P1"]["inventory"]["substitute"] = 1
	room["players"]["P1"]["inventory"]["substituteShield"] = 1
	room["players"]["P1"]["inventory"]["company"] = 1
	room["players"]["P1"]["inventory"]["key"] = 1
	room["players"]["P1"]["gun_aim_target_id"] = "P2"
	room["players"]["P1"]["cannon_aim_target_ids"] = ["P2", "P4"]
	room["players"]["P2"]["inventory"]["shield"] = 1
	room["players"]["P3"]["layer"] = ActionTypesScript.LAYER_LOWER
	room["players"]["P4"]["inventory"]["substitute"] = 1
	room["players"]["P4"]["box_state"] = ActionTypesScript.BOX_INSIDE
	room["players"]["P4"]["boxed_by_player_id"] = "P1"
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	state.set_pair_distance(room, "P1", "P4", ActionTypesScript.DISTANCE_NEAR)
	state.clear_invalid_relations_for_player(room, "P3")
