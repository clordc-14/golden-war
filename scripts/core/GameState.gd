extends RefCounted
class_name GameState

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")

const VISIBLE_EVENT_LIMIT := 80


func create_local_room(player_count: int, config: Dictionary = {}) -> Dictionary:
	var min_players := _read_config_int(config, "players", "minPlayers", 2)
	var max_players := _read_config_int(config, "players", "maxPlayers", 4)
	var normalized_count := _clamp_player_count(player_count, min_players, max_players)

	var new_room := {
		"phase": ActionTypesScript.PHASE_SETUP,
		"round": 0,
		"current_player_id": "",
		"players": {},
		"player_order": [],
		"distances": {},
		"pending_rps": {},
		"action_player_queue": [],
		"pending_actions": {},
		"winner_id": "",
		"result": "",
		"events": [],
		"event_history": [],
	}

	for index in range(normalized_count):
		var player_id := "P%d" % (index + 1)
		new_room["player_order"].append(player_id)
		new_room["players"][player_id] = _create_player(player_id, index)

	for left_index in range(normalized_count):
		for right_index in range(left_index + 1, normalized_count):
			var left_id: String = new_room["player_order"][left_index]
			var right_id: String = new_room["player_order"][right_index]
			new_room["distances"][pair_key(left_id, right_id)] = ActionTypesScript.DISTANCE_FAR

	add_event(new_room, "已创建 %d 名玩家的本地房间。" % normalized_count)
	add_event(new_room, "所有玩家初始为存活、0 金钱、上层、无道具，两两关系为远离。")
	return new_room


func start_game(room: Dictionary) -> Dictionary:
	if room.is_empty():
		return room

	room["round"] = 1
	room["phase"] = ActionTypesScript.PHASE_RPS_SELECT
	room["pending_rps"] = {}
	room["action_player_queue"] = []
	room["pending_actions"] = {}
	room["current_player_id"] = _first_alive_player_id(room)
	add_event(room, "游戏开始，进入第 1 回合石头剪刀布阶段。")
	return room


func start_next_round(room: Dictionary) -> Dictionary:
	if room.is_empty() or room.get("phase", "") == ActionTypesScript.PHASE_GAME_OVER:
		return room

	room["round"] = int(room.get("round", 0)) + 1
	_apply_round_start_income(room)
	room["phase"] = ActionTypesScript.PHASE_RPS_SELECT
	room["pending_rps"] = {}
	room["action_player_queue"] = []
	room["pending_actions"] = {}
	room["current_player_id"] = _first_alive_player_id(room)
	add_event(room, "进入第 %d 回合石头剪刀布阶段。" % int(room.get("round", 0)))
	return room


func submit_rps(room: Dictionary, player_id: String, choice: String) -> Dictionary:
	if room.is_empty():
		return room

	if room.get("phase", ActionTypesScript.PHASE_SETUP) != ActionTypesScript.PHASE_RPS_SELECT:
		add_event(room, "当前阶段不能提交石头剪刀布。")
		return room

	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		add_event(room, "未知玩家不能提交石头剪刀布。")
		return room

	var player: Dictionary = players[player_id]
	if not player.get("alive", false):
		add_event(room, "%s 已被淘汰，不能提交石头剪刀布。" % _player_name(room, player_id))
		return room

	if not _is_valid_rps_choice(choice):
		add_event(room, "%s 提交了无效的石头剪刀布选择。" % _player_name(room, player_id))
		return room

	if not room.has("pending_rps"):
		room["pending_rps"] = {}

	room["pending_rps"][player_id] = choice
	add_event(room, "%s 选择了%s。" % [_player_name(room, player_id), _rps_choice_label(choice)])

	var next_player_id := _next_pending_rps_player_id(room)
	if next_player_id == "":
		resolve_rps(room)
	else:
		room["current_player_id"] = next_player_id

	return room


func resolve_rps(room: Dictionary) -> Dictionary:
	if room.is_empty():
		return room

	room["phase"] = ActionTypesScript.PHASE_RPS_RESOLVE
	if not room.has("pending_rps"):
		room["pending_rps"] = {}

	var alive_ids := _alive_player_ids(room)
	for player_id in alive_ids:
		if not room["pending_rps"].has(player_id):
			room["pending_rps"][player_id] = ActionTypesScript.RPS_FORFEIT
			add_event(room, "%s 未选择，按放弃处理。" % _player_name(room, player_id))

	var non_forfeit_choices: Array[String] = []
	for player_id in alive_ids:
		var choice: String = room["pending_rps"].get(player_id, ActionTypesScript.RPS_FORFEIT)
		if choice != ActionTypesScript.RPS_FORFEIT and not non_forfeit_choices.has(choice):
			non_forfeit_choices.append(choice)

	var winners: Array[String] = []
	if non_forfeit_choices.size() == 2:
		var winning_choice := _winning_rps_choice(non_forfeit_choices[0], non_forfeit_choices[1])
		for player_id in alive_ids:
			if room["pending_rps"].get(player_id, ActionTypesScript.RPS_FORFEIT) == winning_choice:
				winners.append(player_id)

	room["action_player_queue"] = winners
	room["pending_actions"] = {}

	if winners.is_empty():
		add_event(room, _rps_summary(room) + "无人获得行动权。")
		check_victory(room)
		if room.get("phase", "") != ActionTypesScript.PHASE_GAME_OVER:
			start_next_round(room)
	else:
		room["phase"] = ActionTypesScript.PHASE_ACTION_SELECT
		room["current_player_id"] = winners[0]
		add_event(room, _rps_summary(room) + "%s 获得行动权。" % _player_name_list(room, winners))

	return room


func get_available_actions(room: Dictionary, player_id: String, config: Dictionary = {}) -> Array:
	var actions: Array = []
	var base_reason := _action_availability_reason(room, player_id)
	var can_act := base_reason == ""

	actions.append(_make_action_option(
		ActionTypesScript.ACTION_EARN,
		"赚钱",
		can_act,
		base_reason,
		{},
		false
	))
	actions.append(_make_buy_action_option(room, player_id, config, ActionTypesScript.ITEM_KNIFE, base_reason))
	actions.append(_make_buy_action_option(room, player_id, config, ActionTypesScript.ITEM_SHIELD, base_reason))
	actions.append(_make_buy_action_option(room, player_id, config, ActionTypesScript.ITEM_GUN, base_reason))
	actions.append(_make_buy_action_option(room, player_id, config, ActionTypesScript.ITEM_BOX, base_reason))
	actions.append(_make_buy_action_option(room, player_id, config, ActionTypesScript.ITEM_BULLET, base_reason))
	actions.append(_make_buy_action_option(room, player_id, config, ActionTypesScript.ITEM_SHOVEL, base_reason))
	actions.append(_make_buy_action_option(room, player_id, config, ActionTypesScript.ITEM_CANNON, base_reason))
	actions.append(_make_buy_action_option(room, player_id, config, ActionTypesScript.ITEM_CANNONBALL, base_reason))
	actions.append(_make_buy_action_option(room, player_id, config, ActionTypesScript.ITEM_SUBSTITUTE, base_reason))
	actions.append(_make_buy_action_option(room, player_id, config, ActionTypesScript.ITEM_COMPANY, base_reason))
	actions.append(_make_buy_action_option(room, player_id, config, ActionTypesScript.ITEM_KEY, base_reason))
	actions.append(_make_buy_action_option(room, player_id, config, ActionTypesScript.ITEM_SUBSTITUTE_SHIELD, base_reason))
	actions.append(_make_dig_action_option(room, player_id, base_reason))
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_APPROACH, "靠近", base_reason)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_MOVE_AWAY, "远离", base_reason)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_GUN_AIM, "枪瞄准", base_reason)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_BOX_STUFF, "塞入箱子", base_reason)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_BOX_LOCK, "箱子上锁", base_reason)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_BOX_VACUUM, "抽空氧气", base_reason)
	_append_cannon_aim_action_options(actions, room, player_id, base_reason)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_KNIFE_ATTACK, "小刀攻击", base_reason)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_GUN_SHOOT, "枪射击", base_reason)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_SHOVEL_ATTACK, "铲子攻击", base_reason)
	actions.append(_make_escape_box_action_option(room, player_id, base_reason))
	actions.append(_make_unlock_box_action_option(room, player_id, base_reason))
	actions.append(_make_cannon_fire_action_option(room, player_id, base_reason))
	actions.append(_make_escape_aim_action_option(room, player_id, base_reason))
	actions.append(_make_action_option(
		ActionTypesScript.ACTION_PASS,
		"放弃",
		can_act,
		base_reason,
		{},
		false
	))

	return actions


func validate_action(room: Dictionary, player_id: String, action: Dictionary, config: Dictionary = {}) -> Dictionary:
	var base_reason := _action_availability_reason(room, player_id)
	if base_reason != "":
		return _validation(false, base_reason)

	var action_type: String = action.get("type", "")
	match action_type:
		ActionTypesScript.ACTION_PASS:
			return _validation(true)
		ActionTypesScript.ACTION_EARN:
			return _validate_earn_action(room, player_id)
		ActionTypesScript.ACTION_BUY:
			return _validate_buy_item(room, player_id, _action_item(action), config)
		ActionTypesScript.ACTION_DIG:
			return _validate_dig_action(room, player_id)
		ActionTypesScript.ACTION_MOVE_AWAY:
			return _validate_target_action(room, player_id, _action_target_id(action), action_type)
		ActionTypesScript.ACTION_ESCAPE_AIM:
			return _validate_escape_aim(room, player_id)
		ActionTypesScript.ACTION_ESCAPE_BOX:
			return _validate_escape_box(room, player_id)
		ActionTypesScript.ACTION_UNLOCK_BOX:
			return _validate_unlock_box(room, player_id)
		ActionTypesScript.ACTION_APPROACH:
			return _validate_target_action(room, player_id, _action_target_id(action), action_type)
		ActionTypesScript.ACTION_KNIFE_APPROACH:
			return _validate_target_action(room, player_id, _action_target_id(action), action_type)
		ActionTypesScript.ACTION_GUN_AIM:
			return _validate_target_action(room, player_id, _action_target_id(action), action_type)
		ActionTypesScript.ACTION_SHOVEL_APPROACH:
			return _validate_target_action(room, player_id, _action_target_id(action), action_type)
		ActionTypesScript.ACTION_BOX_STUFF:
			return _validate_target_action(room, player_id, _action_target_id(action), action_type)
		ActionTypesScript.ACTION_BOX_LOCK:
			return _validate_target_action(room, player_id, _action_target_id(action), action_type)
		ActionTypesScript.ACTION_CANNON_AIM:
			return _validate_cannon_aim(room, player_id, _action_target_ids(action))
		ActionTypesScript.ACTION_KNIFE_ATTACK:
			return _validate_attack_action(room, player_id, _action_target_id(action), action_type)
		ActionTypesScript.ACTION_GUN_SHOOT:
			return _validate_attack_action(room, player_id, _action_target_id(action), action_type)
		ActionTypesScript.ACTION_SHOVEL_ATTACK:
			return _validate_attack_action(room, player_id, _action_target_id(action), action_type)
		ActionTypesScript.ACTION_BOX_VACUUM:
			return _validate_attack_action(room, player_id, _action_target_id(action), action_type)
		ActionTypesScript.ACTION_CANNON_FIRE:
			return _validate_cannon_fire(room, player_id)
		_:
			return _validation(false, "未知行动")


func submit_action(room: Dictionary, player_id: String, action: Dictionary, config: Dictionary = {}) -> Dictionary:
	if room.is_empty():
		return room

	var validation := validate_action(room, player_id, action, config)
	if not validation.get("ok", false):
		add_event(room, "%s 行动无效：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return room

	var pending_actions: Dictionary = room.get("pending_actions", {})
	pending_actions[player_id] = action.duplicate(true)
	room["pending_actions"] = pending_actions
	add_event(room, "%s 锁定行动：%s。" % [_player_name(room, player_id), _action_display_label(action)])

	var next_player_id := _next_pending_action_player_id(room)
	if next_player_id == "":
		resolve_actions(room, config)
	else:
		room["current_player_id"] = next_player_id

	return room


func resolve_actions(room: Dictionary, config: Dictionary = {}) -> Dictionary:
	if room.is_empty():
		return room

	room["phase"] = ActionTypesScript.PHASE_ACTION_RESOLVE
	var pending_actions: Dictionary = room.get("pending_actions", {})
	var action_player_queue: Array = room.get("action_player_queue", [])
	var players: Dictionary = room.get("players", {})

	for player_id in _action_player_ids_by_priority(action_player_queue, pending_actions):
		var player: Dictionary = players.get(player_id, {})
		if not player.get("alive", false):
			continue

		var action: Dictionary = pending_actions.get(player_id, {
			"type": ActionTypesScript.ACTION_PASS,
			"payload": {},
		})
		if _is_attack_action(str(action.get("type", ""))):
			continue
		apply_action(room, player_id, action, config)

	var needs_reselect := _resolve_attack_actions(room, action_player_queue, pending_actions)
	if needs_reselect:
		return room

	room["pending_actions"] = {}
	room["action_player_queue"] = []
	check_victory(room)
	if room.get("phase", "") != ActionTypesScript.PHASE_GAME_OVER:
		start_next_round(room)
	return room


func apply_action(room: Dictionary, player_id: String, action: Dictionary, config: Dictionary = {}) -> Dictionary:
	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return _validation(false, "未知玩家")

	var player: Dictionary = players[player_id]
	if not player.get("alive", false):
		return _validation(false, "玩家已淘汰")

	var action_type: String = action.get("type", "")
	match action_type:
		ActionTypesScript.ACTION_PASS:
			add_event(room, "%s 放弃了行动。" % _player_name(room, player_id))
			return _validation(true)
		ActionTypesScript.ACTION_EARN:
			var earn_amount := 1 + int(player.get("inventory", {}).get("substitute", 0))
			player["money"] = int(player.get("money", 0)) + earn_amount
			add_event(room, "%s 赚取 %d 金钱，当前金钱为 %d。" % [
				_player_name(room, player_id),
				earn_amount,
				int(player.get("money", 0)),
			])
			return _validation(true)
		ActionTypesScript.ACTION_BUY:
			return _apply_buy_action(room, player_id, action, config)
		ActionTypesScript.ACTION_DIG:
			return _apply_dig_action(room, player_id)
		ActionTypesScript.ACTION_MOVE_AWAY:
			return _apply_move_away_action(room, player_id, action)
		ActionTypesScript.ACTION_ESCAPE_AIM:
			return _apply_escape_aim_action(room, player_id)
		ActionTypesScript.ACTION_ESCAPE_BOX:
			return _apply_escape_box_action(room, player_id)
		ActionTypesScript.ACTION_UNLOCK_BOX:
			return _apply_unlock_box_action(room, player_id)
		ActionTypesScript.ACTION_APPROACH:
			return _apply_approach_action(room, player_id, action, "基础行动", action_type)
		ActionTypesScript.ACTION_KNIFE_APPROACH:
			return _apply_approach_action(room, player_id, action, "小刀", action_type)
		ActionTypesScript.ACTION_GUN_AIM:
			return _apply_gun_aim_action(room, player_id, action)
		ActionTypesScript.ACTION_SHOVEL_APPROACH:
			return _apply_approach_action(room, player_id, action, "铲子", action_type)
		ActionTypesScript.ACTION_BOX_STUFF:
			return _apply_box_stuff_action(room, player_id, action)
		ActionTypesScript.ACTION_BOX_LOCK:
			return _apply_box_lock_action(room, player_id, action)
		ActionTypesScript.ACTION_CANNON_AIM:
			return _apply_cannon_aim_action(room, player_id, action)
		ActionTypesScript.ACTION_KNIFE_ATTACK:
			return _apply_attack_action(room, player_id, action, action_type)
		ActionTypesScript.ACTION_GUN_SHOOT:
			return _apply_attack_action(room, player_id, action, action_type)
		ActionTypesScript.ACTION_SHOVEL_ATTACK:
			return _apply_attack_action(room, player_id, action, action_type)
		ActionTypesScript.ACTION_BOX_VACUUM:
			return _apply_attack_action(room, player_id, action, action_type)
		ActionTypesScript.ACTION_CANNON_FIRE:
			return _apply_attack_action(room, player_id, action, action_type)
		_:
			add_event(room, "%s 的未知行动被忽略。" % _player_name(room, player_id))
			return _validation(false, "未知行动")


func resolve_damage(room: Dictionary, attacker_id: String, target_id: String, attack_type: String) -> Dictionary:
	var players: Dictionary = room.get("players", {})
	if not players.has(target_id):
		return _validation(false, "未知目标")

	var target_player: Dictionary = players[target_id]
	if not target_player.get("alive", false):
		return _validation(false, "目标已淘汰")

	var inventory: Dictionary = target_player.get("inventory", {})
	if _attack_can_use_shield(attack_type) and int(inventory.get("shield", 0)) > 0:
		inventory["shield"] = max(0, int(inventory.get("shield", 0)) - 1)
		target_player["inventory"] = inventory
		add_event(room, "%s 使用%s攻击 %s，%s 的盾牌抵挡了攻击并消耗 1 个盾牌，剩余 %d 个盾牌。" % [
			_player_name(room, attacker_id),
			_attack_source_label(attack_type),
			_player_name(room, target_id),
			_player_name(room, target_id),
			int(inventory.get("shield", 0)),
		])
		return {
			"ok": true,
			"blocked": true,
			"reason": "",
		}

	if _attack_can_use_shield(attack_type) and int(inventory.get("substituteShield", 0)) > 0:
		inventory["substituteShield"] = max(0, int(inventory.get("substituteShield", 0)) - 1)
		target_player["inventory"] = inventory
		add_event(room, "%s 使用%s攻击 %s，%s 的替身盾牌抵挡了攻击并消耗 1 个替身盾牌，剩余 %d 个替身盾牌。" % [
			_player_name(room, attacker_id),
			_attack_source_label(attack_type),
			_player_name(room, target_id),
			_player_name(room, target_id),
			int(inventory.get("substituteShield", 0)),
		])
		return {
			"ok": true,
			"blocked": true,
			"reason": "",
		}

	if _attack_can_use_substitute(attack_type) and int(inventory.get("substitute", 0)) > 0:
		inventory["substitute"] = max(0, int(inventory.get("substitute", 0)) - 1)
		target_player["inventory"] = inventory
		var box_text := ""
		if attack_type == ActionTypesScript.ACTION_BOX_VACUUM:
			target_player["box_state"] = ActionTypesScript.BOX_INSIDE
			target_player["boxed_by_player_id"] = attacker_id
			box_text = "；箱子状态：%s" % _box_status_text(room, target_id)
		add_event(room, "%s 使用%s攻击 %s，%s 的替身抵挡了攻击并消耗 1 个替身，剩余 %d 个替身%s。" % [
			_player_name(room, attacker_id),
			_attack_source_label(attack_type),
			_player_name(room, target_id),
			_player_name(room, target_id),
			int(inventory.get("substitute", 0)),
			box_text,
		])
		return {
			"ok": true,
			"blocked": true,
			"reason": "",
		}

	target_player["alive"] = false
	_clear_eliminated_player_relations(room, target_id)
	add_event(room, "%s 使用%s攻击 %s，%s 被淘汰，相关靠近关系、枪瞄准、大炮瞄准和箱子状态已清理。" % [
		_player_name(room, attacker_id),
		_attack_source_label(attack_type),
		_player_name(room, target_id),
		_player_name(room, target_id),
	])
	return {
		"ok": true,
		"blocked": false,
		"reason": "",
	}


func check_victory(room: Dictionary) -> Dictionary:
	var alive_ids := _alive_player_ids(room)
	if alive_ids.size() == 1:
		room["phase"] = ActionTypesScript.PHASE_GAME_OVER
		room["winner_id"] = alive_ids[0]
		room["result"] = "WIN"
		room["current_player_id"] = alive_ids[0]
		add_event(room, "游戏结束，%s 获胜。" % _player_name(room, alive_ids[0]))
	elif alive_ids.is_empty():
		room["phase"] = ActionTypesScript.PHASE_GAME_OVER
		room["winner_id"] = ""
		room["result"] = "DRAW"
		room["current_player_id"] = ""
		add_event(room, "游戏结束，本局平局。")
	return room


func pair_key(a: String, b: String) -> String:
	var ids := [a, b]
	ids.sort()
	return "%s:%s" % [ids[0], ids[1]]


func get_pair_distance(room: Dictionary, a: String, b: String) -> String:
	return room.get("distances", {}).get(pair_key(a, b), ActionTypesScript.DISTANCE_FAR)


func set_pair_distance(room: Dictionary, a: String, b: String, distance: String) -> void:
	if not room.has("distances"):
		room["distances"] = {}
	room["distances"][pair_key(a, b)] = distance


func get_relation_from_self(room: Dictionary, self_id: String, target_id: String) -> String:
	if self_id == target_id:
		return ActionTypesScript.RELATION_SELF

	var players: Dictionary = room.get("players", {})
	if not players.has(self_id) or not players.has(target_id):
		return ActionTypesScript.DISTANCE_FAR

	var self_player: Dictionary = players[self_id]
	var target_player: Dictionary = players[target_id]
	if self_player.get("layer", ActionTypesScript.LAYER_UPPER) != target_player.get("layer", ActionTypesScript.LAYER_UPPER):
		return ActionTypesScript.RELATION_DIFFERENT_LAYER

	return get_pair_distance(room, self_id, target_id)


func clear_invalid_relations_for_player(room: Dictionary, player_id: String) -> void:
	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return

	var player: Dictionary = players[player_id]
	for other_id_value in players.keys():
		var other_id := str(other_id_value)
		if other_id == player_id:
			continue

		var other_player: Dictionary = players[other_id]
		if player.get("layer") != other_player.get("layer"):
			set_pair_distance(room, player_id, other_id, ActionTypesScript.DISTANCE_FAR)

		if other_player.get("gun_aim_target_id", "") == player_id:
			other_player["gun_aim_target_id"] = ""
		var cannon_targets: Array = other_player.get("cannon_aim_target_ids", [])
		if cannon_targets.has(player_id):
			cannon_targets.erase(player_id)
			other_player["cannon_aim_target_ids"] = cannon_targets

		if player.get("layer") != other_player.get("layer"):
			var own_cannon_targets: Array = player.get("cannon_aim_target_ids", [])
			if own_cannon_targets.has(other_id):
				own_cannon_targets.erase(other_id)
				player["cannon_aim_target_ids"] = own_cannon_targets

	player["gun_aim_target_id"] = ""


func _clear_eliminated_player_relations(room: Dictionary, player_id: String) -> void:
	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return

	var player: Dictionary = players[player_id]
	for other_id_value in room.get("player_order", []):
		var other_id := str(other_id_value)
		if other_id == player_id:
			continue

		set_pair_distance(room, player_id, other_id, ActionTypesScript.DISTANCE_FAR)
		var other_player: Dictionary = players.get(other_id, {})
		if other_player.get("gun_aim_target_id", "") == player_id:
			other_player["gun_aim_target_id"] = ""
		var cannon_targets: Array = other_player.get("cannon_aim_target_ids", [])
		if cannon_targets.has(player_id):
			cannon_targets.erase(player_id)
			other_player["cannon_aim_target_ids"] = cannon_targets
		if other_player.get("boxed_by_player_id", "") == player_id:
			other_player["box_state"] = ActionTypesScript.BOX_NONE
			other_player["boxed_by_player_id"] = ""

	player["gun_aim_target_id"] = ""
	player["cannon_aim_target_ids"] = []
	player["box_state"] = ActionTypesScript.BOX_NONE
	player["boxed_by_player_id"] = ""


func add_event(room: Dictionary, message: String) -> void:
	if not room.has("events"):
		room["events"] = []
	if not room.has("event_history"):
		room["event_history"] = []

	var round_number := int(room.get("round", 0))
	var event_text := "第 %d 回合：%s" % [round_number, message]
	room["event_history"].append(event_text)
	room["events"].append(event_text)

	while room["events"].size() > VISIBLE_EVENT_LIMIT:
		room["events"].pop_front()


func _create_player(player_id: String, seat_index: int) -> Dictionary:
	return {
		"id": player_id,
		"name": "玩家 %d" % (seat_index + 1),
		"seat_index": seat_index,
		"alive": true,
		"money": 0,
		"layer": ActionTypesScript.LAYER_UPPER,
		"inventory": {
			"knife": 0,
			"shield": 0,
			"gun": 0,
			"bullets": 0,
			"box": 0,
			"shovel": 0,
			"cannon": 0,
			"cannonballs": 0,
			"substitute": 0,
			"substituteShield": 0,
			"company": 0,
			"key": 0,
		},
		"gun_aim_target_id": "",
		"cannon_aim_target_ids": [],
		"box_state": ActionTypesScript.BOX_NONE,
		"boxed_by_player_id": "",
	}


func _apply_round_start_income(room: Dictionary) -> void:
	var players: Dictionary = room.get("players", {})
	for player_id_value in room.get("player_order", []):
		var player_id := str(player_id_value)
		var player: Dictionary = players.get(player_id, {})
		if not player.get("alive", false):
			continue

		var inventory: Dictionary = player.get("inventory", {})
		if int(inventory.get("company", 0)) <= 0:
			continue

		player["money"] = int(player.get("money", 0)) + int(inventory.get("company", 0))
		add_event(room, "%s 的公司带来 %d 金钱，当前金钱为 %d。" % [
			_player_name(room, player_id),
			int(inventory.get("company", 0)),
			int(player.get("money", 0)),
		])


func _first_alive_player_id(room: Dictionary) -> String:
	var players: Dictionary = room.get("players", {})
	for player_id in room.get("player_order", []):
		var player: Dictionary = players.get(player_id, {})
		if player.get("alive", false):
			return player_id
	return ""


func _next_pending_rps_player_id(room: Dictionary) -> String:
	var pending_rps: Dictionary = room.get("pending_rps", {})
	var players: Dictionary = room.get("players", {})
	for player_id in room.get("player_order", []):
		var player: Dictionary = players.get(player_id, {})
		if player.get("alive", false) and not pending_rps.has(player_id):
			return player_id
	return ""


func _alive_player_ids(room: Dictionary) -> Array[String]:
	var alive_ids: Array[String] = []
	var players: Dictionary = room.get("players", {})
	for player_id in room.get("player_order", []):
		var player: Dictionary = players.get(player_id, {})
		if player.get("alive", false):
			alive_ids.append(player_id)
	return alive_ids


func _next_pending_action_player_id(room: Dictionary) -> String:
	var pending_actions: Dictionary = room.get("pending_actions", {})
	var players: Dictionary = room.get("players", {})
	for player_id in room.get("action_player_queue", []):
		var player: Dictionary = players.get(player_id, {})
		if player.get("alive", false) and not pending_actions.has(player_id):
			return player_id
	return ""


func _action_player_ids_by_priority(action_player_queue: Array, pending_actions: Dictionary) -> Array[String]:
	var ordered_ids: Array[String] = []
	for priority in range(4):
		for player_id_value in action_player_queue:
			var player_id := str(player_id_value)
			var action: Dictionary = pending_actions.get(player_id, {
				"type": ActionTypesScript.ACTION_PASS,
				"payload": {},
			})
			if _action_priority(str(action.get("type", ""))) == priority:
				ordered_ids.append(player_id)
	return ordered_ids


func _action_priority(action_type: String) -> int:
	match action_type:
		ActionTypesScript.ACTION_ESCAPE_AIM, ActionTypesScript.ACTION_ESCAPE_BOX, ActionTypesScript.ACTION_UNLOCK_BOX, ActionTypesScript.ACTION_MOVE_AWAY, ActionTypesScript.ACTION_DIG:
			return 0
		ActionTypesScript.ACTION_EARN, ActionTypesScript.ACTION_BUY:
			return 1
		ActionTypesScript.ACTION_APPROACH, ActionTypesScript.ACTION_KNIFE_APPROACH, ActionTypesScript.ACTION_GUN_AIM, ActionTypesScript.ACTION_SHOVEL_APPROACH, ActionTypesScript.ACTION_BOX_STUFF, ActionTypesScript.ACTION_BOX_LOCK, ActionTypesScript.ACTION_CANNON_AIM:
			return 2
		ActionTypesScript.ACTION_KNIFE_ATTACK, ActionTypesScript.ACTION_GUN_SHOOT, ActionTypesScript.ACTION_SHOVEL_ATTACK, ActionTypesScript.ACTION_BOX_VACUUM, ActionTypesScript.ACTION_CANNON_FIRE:
			return 3
		_:
			return 3


func _action_availability_reason(room: Dictionary, player_id: String) -> String:
	if room.is_empty():
		return "房间尚未创建"
	if room.get("phase", ActionTypesScript.PHASE_SETUP) != ActionTypesScript.PHASE_ACTION_SELECT:
		return "当前阶段不能行动"

	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return "未知玩家"

	var player: Dictionary = players[player_id]
	if not player.get("alive", false):
		return "玩家已淘汰"
	if not room.get("action_player_queue", []).has(player_id):
		return "未获得行动权"
	if room.get("current_player_id", "") != player_id:
		return "还没轮到该玩家行动"
	if room.get("pending_actions", {}).has(player_id):
		return "本回合已选择行动"
	return ""


func _validate_earn_action(room: Dictionary, player_id: String) -> Dictionary:
	if _player_box_state(room, player_id) != ActionTypesScript.BOX_NONE:
		return _validation(false, "被困在箱子中不能赚钱")
	return _validation(true)


func _validate_buy_item(room: Dictionary, player_id: String, item: String, config: Dictionary) -> Dictionary:
	if not _is_buyable_item(item):
		return _validation(false, "未知购买项")

	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return _validation(false, "未知玩家")

	var player: Dictionary = players[player_id]
	var inventory: Dictionary = player.get("inventory", {})
	var box_state := str(player.get("box_state", ActionTypesScript.BOX_NONE))
	if box_state == ActionTypesScript.BOX_LOCKED and item != ActionTypesScript.ITEM_KEY:
		return _validation(false, "被锁在箱子中只能购买钥匙")

	if item == ActionTypesScript.ITEM_BULLET and int(inventory.get("gun", 0)) <= 0:
		return _validation(false, "需要先拥有枪")
	if item == ActionTypesScript.ITEM_CANNONBALL and int(inventory.get("cannon", 0)) <= 0:
		return _validation(false, "需要先拥有大炮")
	if item == ActionTypesScript.ITEM_SUBSTITUTE_SHIELD and int(inventory.get("substitute", 0)) <= 0:
		return _validation(false, "需要先拥有替身")

	var inventory_key := _inventory_key_for_item(item)
	var current_count := int(inventory.get(inventory_key, 0))
	if current_count >= _item_cap(config, item):
		return _validation(false, "已达到持有上限")

	var price := _item_price(config, item)
	if int(player.get("money", 0)) < price:
		return _validation(false, "金钱不足")

	return _validation(true)


func _validate_target_action(room: Dictionary, player_id: String, target_id: String, action_type: String) -> Dictionary:
	var basic_validation := _validate_action_target(room, player_id, target_id)
	if not basic_validation.get("ok", false):
		return basic_validation

	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players[player_id]
	var inventory: Dictionary = player.get("inventory", {})
	var relation := get_relation_from_self(room, player_id, target_id)
	if _player_box_state(room, player_id) != ActionTypesScript.BOX_NONE:
		return _validation(false, "被困在箱子中不能执行该行动")

	match action_type:
		ActionTypesScript.ACTION_MOVE_AWAY:
			if relation != ActionTypesScript.DISTANCE_NEAR:
				return _validation(false, "目标没有靠近")
		ActionTypesScript.ACTION_APPROACH:
			var combined_approach_validation := _validate_same_layer_approach(relation)
			if not combined_approach_validation.get("ok", false):
				return combined_approach_validation
		ActionTypesScript.ACTION_KNIFE_APPROACH:
			if int(inventory.get("knife", 0)) <= 0:
				return _validation(false, "没有小刀")
			var approach_validation := _validate_same_layer_approach(relation)
			if not approach_validation.get("ok", false):
				return approach_validation
		ActionTypesScript.ACTION_SHOVEL_APPROACH:
			if int(inventory.get("shovel", 0)) <= 0:
				return _validation(false, "没有铲子")
			var shovel_approach_validation := _validate_same_layer_approach(relation)
			if not shovel_approach_validation.get("ok", false):
				return shovel_approach_validation
		ActionTypesScript.ACTION_GUN_AIM:
			if int(inventory.get("gun", 0)) <= 0:
				return _validation(false, "没有枪")
			if relation == ActionTypesScript.RELATION_DIFFERENT_LAYER:
				return _validation(false, "目标不同层")
			if player.get("gun_aim_target_id", "") == target_id:
				return _validation(false, "已经瞄准该目标")
		ActionTypesScript.ACTION_BOX_STUFF:
			if int(inventory.get("box", 0)) <= 0:
				return _validation(false, "没有箱子")
			var stuff_near_validation := _validate_near_attack_relation(room, player_id, target_id)
			if not stuff_near_validation.get("ok", false):
				return stuff_near_validation
			if _player_box_state(room, target_id) != ActionTypesScript.BOX_NONE:
				return _validation(false, "目标已经在箱子流程中")
		ActionTypesScript.ACTION_BOX_LOCK:
			if int(inventory.get("box", 0)) <= 0:
				return _validation(false, "没有箱子")
			if relation == ActionTypesScript.RELATION_DIFFERENT_LAYER:
				return _validation(false, "目标不同层")
			if _player_box_state(room, target_id) != ActionTypesScript.BOX_INSIDE:
				return _validation(false, "目标尚未被塞入箱子")
			if str(players[target_id].get("boxed_by_player_id", "")) != player_id:
				return _validation(false, "只能给自己塞入的箱子上锁")
		ActionTypesScript.ACTION_CANNON_AIM:
			if int(inventory.get("cannon", 0)) <= 0:
				return _validation(false, "没有大炮")
			if relation == ActionTypesScript.RELATION_DIFFERENT_LAYER:
				return _validation(false, "目标不同层")
		_:
			return _validation(false, "未知目标行动")

	return _validation(true)


func _validate_attack_action(room: Dictionary, player_id: String, target_id: String, action_type: String) -> Dictionary:
	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return _validation(false, "未知玩家")

	var player: Dictionary = players[player_id]
	var inventory: Dictionary = player.get("inventory", {})
	if _player_box_state(room, player_id) != ActionTypesScript.BOX_NONE:
		return _validation(false, "被困在箱子中不能攻击")

	match action_type:
		ActionTypesScript.ACTION_KNIFE_ATTACK:
			var knife_target_validation := _validate_action_target(room, player_id, target_id)
			if not knife_target_validation.get("ok", false):
				return knife_target_validation
			if int(inventory.get("knife", 0)) <= 0:
				return _validation(false, "没有小刀")
			return _validate_near_attack_relation(room, player_id, target_id)
		ActionTypesScript.ACTION_GUN_SHOOT:
			if int(inventory.get("gun", 0)) <= 0:
				return _validation(false, "没有枪")
			if int(inventory.get("bullets", 0)) <= 0:
				return _validation(false, "没有子弹")

			var gun_target_id := _gun_shoot_target_id(room, player_id, target_id)
			if gun_target_id == "":
				return _validation(false, "需要先瞄准目标或靠近目标")

			var gun_target_validation := _validate_action_target(room, player_id, gun_target_id)
			if not gun_target_validation.get("ok", false):
				return gun_target_validation

			var gun_relation := get_relation_from_self(room, player_id, gun_target_id)
			if gun_relation == ActionTypesScript.RELATION_DIFFERENT_LAYER:
				return _validation(false, "目标不同层")
			if player.get("gun_aim_target_id", "") != gun_target_id and gun_relation != ActionTypesScript.DISTANCE_NEAR:
				return _validation(false, "需要先瞄准目标或靠近目标")
		ActionTypesScript.ACTION_SHOVEL_ATTACK:
			var shovel_target_validation := _validate_action_target(room, player_id, target_id)
			if not shovel_target_validation.get("ok", false):
				return shovel_target_validation
			if int(inventory.get("shovel", 0)) <= 0:
				return _validation(false, "没有铲子")
			return _validate_near_attack_relation(room, player_id, target_id)
		ActionTypesScript.ACTION_BOX_VACUUM:
			var box_target_validation := _validate_action_target(room, player_id, target_id)
			if not box_target_validation.get("ok", false):
				return box_target_validation
			if int(inventory.get("box", 0)) <= 0:
				return _validation(false, "没有箱子")
			if get_relation_from_self(room, player_id, target_id) == ActionTypesScript.RELATION_DIFFERENT_LAYER:
				return _validation(false, "目标不同层")
			if _player_box_state(room, target_id) != ActionTypesScript.BOX_LOCKED:
				return _validation(false, "目标箱子尚未上锁")
			if str(players[target_id].get("boxed_by_player_id", "")) != player_id:
				return _validation(false, "只能抽空自己锁住的箱子")
		ActionTypesScript.ACTION_CANNON_FIRE:
			return _validate_cannon_fire(room, player_id)
		_:
			return _validation(false, "未知攻击行动")

	return _validation(true)


func _validate_near_attack_relation(room: Dictionary, player_id: String, target_id: String) -> Dictionary:
	var relation := get_relation_from_self(room, player_id, target_id)
	if relation == ActionTypesScript.RELATION_DIFFERENT_LAYER:
		return _validation(false, "目标不同层")
	if relation != ActionTypesScript.DISTANCE_NEAR:
		return _validation(false, "目标没有靠近")
	return _validation(true)


func _validate_action_target(room: Dictionary, player_id: String, target_id: String) -> Dictionary:
	if target_id == "":
		return _validation(false, "需要选择目标")

	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return _validation(false, "未知玩家")
	if not players.has(target_id):
		return _validation(false, "未知目标")
	if target_id == player_id:
		return _validation(false, "不能选择自己")

	var target_player: Dictionary = players[target_id]
	if not target_player.get("alive", false):
		return _validation(false, "目标已淘汰")

	return _validation(true)


func _validate_same_layer_approach(relation: String) -> Dictionary:
	if relation == ActionTypesScript.RELATION_DIFFERENT_LAYER:
		return _validation(false, "目标不同层")
	if relation == ActionTypesScript.DISTANCE_NEAR:
		return _validation(false, "已经靠近")
	return _validation(true)


func _validate_dig_action(room: Dictionary, player_id: String) -> Dictionary:
	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return _validation(false, "未知玩家")

	var player: Dictionary = players[player_id]
	var inventory: Dictionary = player.get("inventory", {})
	if _player_box_state(room, player_id) != ActionTypesScript.BOX_NONE:
		return _validation(false, "被困在箱子中不能挖地")
	if int(inventory.get("shovel", 0)) <= 0:
		return _validation(false, "没有铲子")

	return _validation(true)


func _validate_escape_aim(room: Dictionary, player_id: String) -> Dictionary:
	if _player_box_state(room, player_id) != ActionTypesScript.BOX_NONE:
		return _validation(false, "被困在箱子中不能逃离瞄准")
	if _aiming_player_ids(room, player_id).is_empty():
		return _validation(false, "没有被瞄准")
	return _validation(true)


func _validate_escape_box(room: Dictionary, player_id: String) -> Dictionary:
	if _player_box_state(room, player_id) != ActionTypesScript.BOX_INSIDE:
		return _validation(false, "没有处于可逃出的箱子状态")
	return _validation(true)


func _validate_unlock_box(room: Dictionary, player_id: String) -> Dictionary:
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	if _player_box_state(room, player_id) != ActionTypesScript.BOX_LOCKED:
		return _validation(false, "没有被锁在箱子中")

	var inventory: Dictionary = player.get("inventory", {})
	if int(inventory.get("key", 0)) <= 0:
		return _validation(false, "需要钥匙")
	return _validation(true)


func _validate_cannon_aim(room: Dictionary, player_id: String, target_ids: Array[String]) -> Dictionary:
	if target_ids.is_empty():
		return _validation(false, "需要选择目标")
	if target_ids.size() > 2:
		return _validation(false, "大炮最多瞄准两个目标")

	var seen: Array[String] = []
	for target_id in target_ids:
		if seen.has(target_id):
			return _validation(false, "大炮目标不能重复")
		seen.append(target_id)
		var target_validation := _validate_target_action(room, player_id, target_id, ActionTypesScript.ACTION_CANNON_AIM)
		if not target_validation.get("ok", false):
			return target_validation
	return _validation(true)


func _validate_cannon_fire(room: Dictionary, player_id: String) -> Dictionary:
	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return _validation(false, "未知玩家")

	var player: Dictionary = players[player_id]
	if _player_box_state(room, player_id) != ActionTypesScript.BOX_NONE:
		return _validation(false, "被困在箱子中不能开炮")

	var inventory: Dictionary = player.get("inventory", {})
	if int(inventory.get("cannon", 0)) <= 0:
		return _validation(false, "没有大炮")
	if int(inventory.get("cannonballs", 0)) <= 0:
		return _validation(false, "没有炮弹")

	var valid_targets := _valid_cannon_target_ids(room, player_id)
	if valid_targets.is_empty():
		return _validation(false, "没有有效大炮瞄准目标")
	return _validation(true)


func _apply_buy_action(room: Dictionary, player_id: String, action: Dictionary, config: Dictionary) -> Dictionary:
	var item := _action_item(action)
	var validation := _validate_buy_item(room, player_id, item, config)
	if not validation.get("ok", false):
		add_event(room, "%s 购买失败：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return validation

	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players[player_id]
	var inventory: Dictionary = player.get("inventory", {})
	var inventory_key := _inventory_key_for_item(item)
	var price := _item_price(config, item)
	player["money"] = int(player.get("money", 0)) - price
	inventory[inventory_key] = int(inventory.get(inventory_key, 0)) + 1

	var extra_text := ""
	if item == ActionTypesScript.ITEM_GUN:
		var bullet_cap := _item_cap(config, ActionTypesScript.ITEM_BULLET)
		var old_bullets := int(inventory.get("bullets", 0))
		var new_bullets: int = min(old_bullets + 1, bullet_cap)
		inventory["bullets"] = new_bullets
		var gained_bullets := new_bullets - old_bullets
		if gained_bullets > 0:
			extra_text = "，获得 %d 发子弹" % gained_bullets
	elif item == ActionTypesScript.ITEM_CANNON:
		var cannonball_cap := _item_cap(config, ActionTypesScript.ITEM_CANNONBALL)
		var old_cannonballs := int(inventory.get("cannonballs", 0))
		var new_cannonballs: int = min(old_cannonballs + 1, cannonball_cap)
		inventory["cannonballs"] = new_cannonballs
		var gained_cannonballs := new_cannonballs - old_cannonballs
		if gained_cannonballs > 0:
			extra_text = "，获得 %d 枚炮弹" % gained_cannonballs

	player["inventory"] = inventory
	add_event(room, "%s 购买了%s，花费 %d 金钱%s，当前金钱为 %d。" % [
		_player_name(room, player_id),
		_item_label(item),
		price,
		extra_text,
		int(player.get("money", 0)),
	])
	return _validation(true)


func _apply_move_away_action(room: Dictionary, player_id: String, action: Dictionary) -> Dictionary:
	var validation := _validate_target_action(room, player_id, _action_target_id(action), ActionTypesScript.ACTION_MOVE_AWAY)
	if not validation.get("ok", false):
		add_event(room, "%s 远离失败：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return validation

	var target_id := _action_target_id(action)
	set_pair_distance(room, player_id, target_id, ActionTypesScript.DISTANCE_FAR)
	add_event(room, "%s 与 %s 拉开距离。" % [_player_name(room, player_id), _player_name(room, target_id)])
	return _validation(true)


func _apply_dig_action(room: Dictionary, player_id: String) -> Dictionary:
	var validation := _validate_dig_action(room, player_id)
	if not validation.get("ok", false):
		add_event(room, "%s 挖地失败：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return validation

	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players[player_id]
	var old_layer: String = player.get("layer", ActionTypesScript.LAYER_UPPER)
	var new_layer := ActionTypesScript.LAYER_LOWER if old_layer == ActionTypesScript.LAYER_UPPER else ActionTypesScript.LAYER_UPPER
	player["layer"] = new_layer
	clear_invalid_relations_for_player(room, player_id)

	add_event(room, "%s 使用铲子挖地，从%s切换到%s；不同层靠近关系与相关枪瞄准已失效。" % [
		_player_name(room, player_id),
		_layer_label(old_layer),
		_layer_label(new_layer),
	])
	return _validation(true)


func _apply_escape_aim_action(room: Dictionary, player_id: String) -> Dictionary:
	var aiming_ids := _aiming_player_ids(room, player_id)
	for aiming_player_id in aiming_ids:
		var aiming_player: Dictionary = room.get("players", {}).get(aiming_player_id, {})
		aiming_player["gun_aim_target_id"] = ""
		var cannon_targets: Array = aiming_player.get("cannon_aim_target_ids", [])
		if cannon_targets.has(player_id):
			cannon_targets.erase(player_id)
			aiming_player["cannon_aim_target_ids"] = cannon_targets

	add_event(room, "%s 逃离了 %s 的瞄准。" % [
		_player_name(room, player_id),
		_player_name_list(room, aiming_ids),
	])
	return _validation(true)


func _apply_escape_box_action(room: Dictionary, player_id: String) -> Dictionary:
	var validation := _validate_escape_box(room, player_id)
	if not validation.get("ok", false):
		add_event(room, "%s 逃出箱子失败：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return validation

	var player: Dictionary = room.get("players", {}).get(player_id, {})
	player["box_state"] = ActionTypesScript.BOX_NONE
	player["boxed_by_player_id"] = ""
	add_event(room, "%s 逃出了箱子；箱子状态：%s。" % [
		_player_name(room, player_id),
		_box_status_text(room, player_id),
	])
	return _validation(true)


func _apply_unlock_box_action(room: Dictionary, player_id: String) -> Dictionary:
	var validation := _validate_unlock_box(room, player_id)
	if not validation.get("ok", false):
		add_event(room, "%s 开锁失败：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return validation

	var player: Dictionary = room.get("players", {}).get(player_id, {})
	player["box_state"] = ActionTypesScript.BOX_INSIDE
	add_event(room, "%s 使用钥匙打开了箱子锁，钥匙不消耗，仍需要下一次行动逃出箱子；箱子状态：%s。" % [
		_player_name(room, player_id),
		_box_status_text(room, player_id),
	])
	return _validation(true)


func _apply_approach_action(room: Dictionary, player_id: String, action: Dictionary, tool_label: String, action_type: String) -> Dictionary:
	var validation := _validate_target_action(room, player_id, _action_target_id(action), action_type)
	if not validation.get("ok", false):
		add_event(room, "%s 靠近失败：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return validation

	var target_id := _action_target_id(action)
	_clear_detached_near_relations_for_approach(room, player_id, target_id)
	set_pair_distance(room, player_id, target_id, ActionTypesScript.DISTANCE_NEAR)
	add_event(room, "%s 使用%s靠近了 %s。" % [
		_player_name(room, player_id),
		tool_label,
		_player_name(room, target_id),
	])
	return _validation(true)


func _clear_detached_near_relations_for_approach(room: Dictionary, player_id: String, target_id: String) -> void:
	for other_id_value in room.get("player_order", []):
		var other_id := str(other_id_value)
		if other_id == player_id or other_id == target_id:
			continue
		if get_pair_distance(room, player_id, other_id) != ActionTypesScript.DISTANCE_NEAR:
			continue
		if get_relation_from_self(room, other_id, target_id) == ActionTypesScript.DISTANCE_NEAR:
			continue

		set_pair_distance(room, player_id, other_id, ActionTypesScript.DISTANCE_FAR)
		add_event(room, "%s 改为靠近 %s，已与 %s 拉开距离。" % [
			_player_name(room, player_id),
			_player_name(room, target_id),
			_player_name(room, other_id),
		])


func _apply_gun_aim_action(room: Dictionary, player_id: String, action: Dictionary) -> Dictionary:
	var validation := _validate_target_action(room, player_id, _action_target_id(action), ActionTypesScript.ACTION_GUN_AIM)
	if not validation.get("ok", false):
		add_event(room, "%s 瞄准失败：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return validation

	var target_id := _action_target_id(action)
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	player["gun_aim_target_id"] = target_id
	add_event(room, "%s 瞄准了 %s。" % [_player_name(room, player_id), _player_name(room, target_id)])
	return _validation(true)


func _apply_box_stuff_action(room: Dictionary, player_id: String, action: Dictionary) -> Dictionary:
	var target_id := _action_target_id(action)
	var validation := _validate_target_action(room, player_id, target_id, ActionTypesScript.ACTION_BOX_STUFF)
	if not validation.get("ok", false):
		add_event(room, "%s 塞入箱子失败：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return validation

	var target_player: Dictionary = room.get("players", {}).get(target_id, {})
	target_player["box_state"] = ActionTypesScript.BOX_INSIDE
	target_player["boxed_by_player_id"] = player_id
	add_event(room, "%s 将 %s 塞入箱子；箱子状态：%s。" % [
		_player_name(room, player_id),
		_player_name(room, target_id),
		_box_status_text(room, target_id),
	])
	return _validation(true)


func _apply_box_lock_action(room: Dictionary, player_id: String, action: Dictionary) -> Dictionary:
	var target_id := _action_target_id(action)
	var validation := _validate_target_action(room, player_id, target_id, ActionTypesScript.ACTION_BOX_LOCK)
	if not validation.get("ok", false):
		add_event(room, "%s 箱子上锁失败：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return validation

	var target_player: Dictionary = room.get("players", {}).get(target_id, {})
	target_player["box_state"] = ActionTypesScript.BOX_LOCKED
	add_event(room, "%s 锁住了困住 %s 的箱子；箱子状态：%s。" % [
		_player_name(room, player_id),
		_player_name(room, target_id),
		_box_status_text(room, target_id),
	])
	return _validation(true)


func _apply_cannon_aim_action(room: Dictionary, player_id: String, action: Dictionary) -> Dictionary:
	var target_ids := _action_target_ids(action)
	var validation := _validate_cannon_aim(room, player_id, target_ids)
	if not validation.get("ok", false):
		add_event(room, "%s 大炮瞄准失败：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return validation

	var player: Dictionary = room.get("players", {}).get(player_id, {})
	player["cannon_aim_target_ids"] = target_ids.duplicate()
	add_event(room, "%s 用大炮瞄准了 %s。" % [_player_name(room, player_id), _player_name_list(room, target_ids)])
	return _validation(true)


func _apply_attack_action(room: Dictionary, player_id: String, action: Dictionary, action_type: String) -> Dictionary:
	var prepared_attack := _prepare_attack_action(room, player_id, action, action_type)
	if not prepared_attack.get("ok", false):
		add_event(room, "%s %s失败：%s。" % [
			_player_name(room, player_id),
			_attack_action_label(action_type),
			prepared_attack.get("reason", "未知原因"),
		])
		return _validation(false, prepared_attack.get("reason", "未知原因"))

	_consume_attack_cost(room, player_id, action_type)
	return resolve_damage(room, player_id, str(prepared_attack.get("target_id", "")), action_type)


func _resolve_attack_actions(room: Dictionary, action_player_queue: Array, pending_actions: Dictionary) -> bool:
	var players: Dictionary = room.get("players", {})
	var prepared_attacks: Array[Dictionary] = []
	var reselect_ids: Array[String] = []
	var reselect_reasons: Array[String] = []

	for player_id_value in action_player_queue:
		var player_id := str(player_id_value)
		var action: Dictionary = pending_actions.get(player_id, {
			"type": ActionTypesScript.ACTION_PASS,
			"payload": {},
		})
		var action_type := str(action.get("type", ""))
		if not _is_attack_action(action_type):
			continue

		var player: Dictionary = players.get(player_id, {})
		if not player.get("alive", false):
			continue

		var prepared_attack := _prepare_attack_action(room, player_id, action, action_type)
		if prepared_attack.get("ok", false):
			prepared_attacks.append(prepared_attack)
		else:
			var reason := str(prepared_attack.get("reason", "未知原因"))
			if _can_reselect_after_invalid_attack(reason):
				reselect_ids.append(player_id)
				reselect_reasons.append("%s 的%s失效：%s" % [
					_player_name(room, player_id),
					_attack_action_label(action_type),
					reason,
				])
				continue
			add_event(room, "%s %s失败：%s。" % [
				_player_name(room, player_id),
				_attack_action_label(action_type),
				reason,
			])

	if not reselect_ids.is_empty():
		_start_reselect_action(room, reselect_ids, reselect_reasons)
		return true

	var handled_attackers := {}
	for index in range(prepared_attacks.size()):
		var prepared_attack: Dictionary = prepared_attacks[index]
		var attacker_id := str(prepared_attack.get("attacker_id", ""))
		if handled_attackers.has(attacker_id):
			continue

		var counter_index := _find_direct_counter_attack(prepared_attacks, index)
		if counter_index == -1:
			continue

		var counter_attack: Dictionary = prepared_attacks[counter_index]
		if _resolve_attack_conflict(room, prepared_attack, counter_attack):
			handled_attackers[attacker_id] = true
			handled_attackers[str(counter_attack.get("attacker_id", ""))] = true

	var remaining_attacks: Array[Dictionary] = []
	for prepared_attack in prepared_attacks:
		if not handled_attackers.has(str(prepared_attack.get("attacker_id", ""))):
			remaining_attacks.append(prepared_attack)

	remaining_attacks.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		return _attack_threat_rank(str(left.get("attack_type", ""))) > _attack_threat_rank(str(right.get("attack_type", "")))
	)
	if remaining_attacks.size() > 1:
		add_event(room, "剩余攻击按威胁等级结算：%s。" % _prepared_attack_order_summary(room, remaining_attacks))

	for prepared_attack in remaining_attacks:
		var attacker_id := str(prepared_attack.get("attacker_id", ""))
		var attack_type := str(prepared_attack.get("attack_type", ""))
		var attacker: Dictionary = players.get(attacker_id, {})
		if not attacker.get("alive", false):
			add_event(room, "%s 已在本轮攻击结算中被淘汰，原%s取消且不消耗道具。" % [
				_player_name(room, attacker_id),
				_attack_action_label(attack_type),
			])
			continue

		var current_validation := _validate_prepared_attack_current(room, prepared_attack)
		if not current_validation.get("ok", false):
			add_event(room, "%s 的%s取消：%s。" % [
				_player_name(room, attacker_id),
				_attack_action_label(attack_type),
				current_validation.get("reason", "目标状态已变化"),
			])
			continue

		_consume_attack_cost(room, attacker_id, attack_type)
		_apply_prepared_attack_damage(room, prepared_attack)

	return false


func _prepare_attack_action(room: Dictionary, player_id: String, action: Dictionary, action_type: String) -> Dictionary:
	var requested_target_id := _action_target_id(action)
	var target_id := _gun_shoot_target_id(room, player_id, requested_target_id) if action_type == ActionTypesScript.ACTION_GUN_SHOOT else requested_target_id
	var target_ids: Array[String] = []
	if action_type == ActionTypesScript.ACTION_CANNON_FIRE:
		target_ids = _valid_cannon_target_ids(room, player_id)
	else:
		target_ids.append(target_id)
	var validation := _validate_cannon_fire(room, player_id) if action_type == ActionTypesScript.ACTION_CANNON_FIRE else _validate_attack_action(room, player_id, target_id, action_type)
	if not validation.get("ok", false):
		return {
			"ok": false,
			"reason": validation.get("reason", "未知原因"),
			"attacker_id": player_id,
			"target_id": target_id,
			"target_ids": target_ids,
			"attack_type": action_type,
			"conflict_choice": _action_conflict_choice(action),
		}

	return {
		"ok": true,
		"reason": "",
		"attacker_id": player_id,
		"target_id": target_id,
		"target_ids": target_ids,
		"attack_type": action_type,
		"conflict_choice": _action_conflict_choice(action),
	}


func _consume_attack_cost(room: Dictionary, player_id: String, action_type: String) -> void:
	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return

	var player: Dictionary = players[player_id]
	var inventory: Dictionary = player.get("inventory", {})
	match action_type:
		ActionTypesScript.ACTION_KNIFE_ATTACK:
			inventory["knife"] = max(0, int(inventory.get("knife", 0)) - 1)
			add_event(room, "%s 的小刀已消耗。" % _player_name(room, player_id))
		ActionTypesScript.ACTION_GUN_SHOOT:
			inventory["bullets"] = max(0, int(inventory.get("bullets", 0)) - 1)
			add_event(room, "%s 消耗 1 发子弹，剩余 %d 发。" % [
				_player_name(room, player_id),
				int(inventory.get("bullets", 0)),
			])
		ActionTypesScript.ACTION_SHOVEL_ATTACK:
			inventory["shovel"] = max(0, int(inventory.get("shovel", 0)) - 1)
			add_event(room, "%s 的铲子已消耗。" % _player_name(room, player_id))
		ActionTypesScript.ACTION_CANNON_FIRE:
			inventory["cannonballs"] = max(0, int(inventory.get("cannonballs", 0)) - 1)
			add_event(room, "%s 消耗 1 枚炮弹，剩余 %d 枚。" % [
				_player_name(room, player_id),
				int(inventory.get("cannonballs", 0)),
			])

	player["inventory"] = inventory


func _apply_prepared_attack_damage(room: Dictionary, prepared_attack: Dictionary) -> void:
	var attack_type := str(prepared_attack.get("attack_type", ""))
	var attacker_id := str(prepared_attack.get("attacker_id", ""))
	var target_ids: Array = prepared_attack.get("target_ids", [])
	if attack_type == ActionTypesScript.ACTION_CANNON_FIRE:
		var valid_targets := _valid_cannon_target_ids(room, attacker_id)
		add_event(room, "%s 的%s开始结算，当前有效目标：%s。" % [
			_player_name(room, attacker_id),
			_attack_action_label(attack_type),
			_player_name_list(room, valid_targets),
		])
		for target_id in valid_targets:
			resolve_damage(room, attacker_id, target_id, attack_type)
		return

	add_event(room, "%s 的%s开始结算，目标：%s。" % [
		_player_name(room, attacker_id),
		_attack_action_label(attack_type),
		_player_name_list(room, _prepared_target_ids_as_strings(prepared_attack)),
	])
	for target_id_value in target_ids:
		var target_id := str(target_id_value)
		if target_id == "":
			continue
		resolve_damage(room, attacker_id, target_id, attack_type)


func _validate_prepared_attack_current(room: Dictionary, prepared_attack: Dictionary) -> Dictionary:
	var attack_type := str(prepared_attack.get("attack_type", ""))
	var attacker_id := str(prepared_attack.get("attacker_id", ""))
	if attack_type == ActionTypesScript.ACTION_CANNON_FIRE:
		return _validate_cannon_fire(room, attacker_id)
	return _validate_attack_action(room, attacker_id, _prepared_primary_target_id(prepared_attack), attack_type)


func _can_reselect_after_invalid_attack(reason: String) -> bool:
	return [
		"目标没有靠近",
		"目标不同层",
		"目标已淘汰",
		"需要先瞄准目标或靠近目标",
		"没有有效大炮瞄准目标",
	].has(reason)


func _start_reselect_action(room: Dictionary, player_ids: Array[String], reasons: Array[String]) -> void:
	room["phase"] = ActionTypesScript.PHASE_ACTION_SELECT
	room["action_player_queue"] = player_ids.duplicate()
	room["pending_actions"] = {}
	room["current_player_id"] = player_ids[0] if not player_ids.is_empty() else ""
	var reason_text := "原因：%s。" % _join_strings(reasons, "；") if not reasons.is_empty() else "原因：目标状态变化。"
	add_event(room, "%s 的原攻击目标状态已变化，需要重新选择本回合行动。%s" % [
		_player_name_list(room, player_ids),
		reason_text,
	])


func _find_direct_counter_attack(prepared_attacks: Array[Dictionary], attack_index: int) -> int:
	var attack: Dictionary = prepared_attacks[attack_index]
	var attacker_id := str(attack.get("attacker_id", ""))
	var target_id := _prepared_primary_target_id(attack)
	if target_id == "":
		return -1

	for index in range(prepared_attacks.size()):
		if index == attack_index:
			continue

		var counter_attack: Dictionary = prepared_attacks[index]
		if str(counter_attack.get("attacker_id", "")) != target_id:
			continue
		if _prepared_primary_target_id(counter_attack) == attacker_id:
			return index

	return -1


func _resolve_attack_conflict(room: Dictionary, left_attack: Dictionary, right_attack: Dictionary) -> bool:
	var left_choice := str(left_attack.get("conflict_choice", ""))
	var right_choice := str(right_attack.get("conflict_choice", ""))
	if not _is_valid_conflict_choice(left_choice) or not _is_valid_conflict_choice(right_choice):
		add_event(room, "%s 与 %s 互相攻击，但攻击顺序石头剪刀布选择不完整，按威胁等级继续结算。冲突选择：%s。" % [
			_player_name(room, str(left_attack.get("attacker_id", ""))),
			_player_name(room, str(right_attack.get("attacker_id", ""))),
			_conflict_choice_summary(room, left_attack, right_attack),
		])
		if _attack_threat_rank(str(left_attack.get("attack_type", ""))) == _attack_threat_rank(str(right_attack.get("attack_type", ""))):
			_resolve_simultaneous_attack_pair(room, left_attack, right_attack)
			return true
		return false

	var winning_choice := _winning_rps_choice(left_choice, right_choice)
	if winning_choice == "":
		add_event(room, "%s 与 %s 互相攻击，攻击顺序石头剪刀布未分胜负，改为同时结算。冲突选择：%s。" % [
			_player_name(room, str(left_attack.get("attacker_id", ""))),
			_player_name(room, str(right_attack.get("attacker_id", ""))),
			_conflict_choice_summary(room, left_attack, right_attack),
		])
		_resolve_simultaneous_attack_pair(room, left_attack, right_attack)
		return true

	var first_attack := left_attack if left_choice == winning_choice else right_attack
	var second_attack := right_attack if first_attack == left_attack else left_attack
	var first_attacker_id := str(first_attack.get("attacker_id", ""))
	var second_attacker_id := str(second_attack.get("attacker_id", ""))
	add_event(room, "%s 与 %s 互相攻击，%s 的%s胜出，优先结算攻击。冲突选择：%s。" % [
		_player_name(room, first_attacker_id),
		_player_name(room, second_attacker_id),
		_player_name(room, first_attacker_id),
		_rps_choice_label(winning_choice),
		_conflict_choice_summary(room, left_attack, right_attack),
	])

	_consume_attack_cost(room, first_attacker_id, str(first_attack.get("attack_type", "")))
	_apply_prepared_attack_damage(room, first_attack)

	var players: Dictionary = room.get("players", {})
	var second_player: Dictionary = players.get(second_attacker_id, {})
	if second_player.get("alive", false):
		_consume_attack_cost(room, second_attacker_id, str(second_attack.get("attack_type", "")))
		_apply_prepared_attack_damage(room, second_attack)
	else:
		add_event(room, "%s 已被优先攻击淘汰，原攻击取消。取消原因：攻击冲突中后手攻击者已不再存活。" % _player_name(room, second_attacker_id))

	return true


func _resolve_simultaneous_attack_pair(room: Dictionary, left_attack: Dictionary, right_attack: Dictionary) -> void:
	_consume_attack_cost(room, str(left_attack.get("attacker_id", "")), str(left_attack.get("attack_type", "")))
	_consume_attack_cost(room, str(right_attack.get("attacker_id", "")), str(right_attack.get("attack_type", "")))
	_apply_prepared_attack_damage(room, left_attack)
	_apply_prepared_attack_damage(room, right_attack)


func _conflict_choice_summary(room: Dictionary, left_attack: Dictionary, right_attack: Dictionary) -> String:
	var left_attacker_id := str(left_attack.get("attacker_id", ""))
	var right_attacker_id := str(right_attack.get("attacker_id", ""))
	var left_choice := str(left_attack.get("conflict_choice", ""))
	var right_choice := str(right_attack.get("conflict_choice", ""))
	return "%s=%s，%s=%s" % [
		_player_name(room, left_attacker_id),
		_rps_choice_label(left_choice),
		_player_name(room, right_attacker_id),
		_rps_choice_label(right_choice),
	]


func _prepared_attack_order_summary(room: Dictionary, prepared_attacks: Array[Dictionary]) -> String:
	var parts: Array[String] = []
	for prepared_attack in prepared_attacks:
		var attacker_id := str(prepared_attack.get("attacker_id", ""))
		var attack_type := str(prepared_attack.get("attack_type", ""))
		parts.append("%s 的%s(威胁等级 %d，目标 %s)" % [
			_player_name(room, attacker_id),
			_attack_action_label(attack_type),
			_attack_threat_rank(attack_type),
			_player_name_list(room, _prepared_target_ids_as_strings(prepared_attack)),
		])
	return _join_strings(parts, " -> ")


func _prepared_target_ids_as_strings(prepared_attack: Dictionary) -> Array[String]:
	var target_ids: Array[String] = []
	for target_id_value in prepared_attack.get("target_ids", []):
		target_ids.append(str(target_id_value))
	return target_ids


func _prepared_primary_target_id(prepared_attack: Dictionary) -> String:
	var target_ids: Array = prepared_attack.get("target_ids", [])
	if target_ids.is_empty():
		return ""
	return str(target_ids[0])


func _is_valid_conflict_choice(choice: String) -> bool:
	return [
		ActionTypesScript.RPS_ROCK,
		ActionTypesScript.RPS_SCISSORS,
		ActionTypesScript.RPS_PAPER,
	].has(choice)


func _attack_threat_rank(action_type: String) -> int:
	match action_type:
		ActionTypesScript.ACTION_BOX_VACUUM:
			return 4
		ActionTypesScript.ACTION_CANNON_FIRE:
			return 3
		ActionTypesScript.ACTION_GUN_SHOOT:
			return 2
		ActionTypesScript.ACTION_KNIFE_ATTACK, ActionTypesScript.ACTION_SHOVEL_ATTACK:
			return 1
		_:
			return 0


func _append_target_action_options(
	actions: Array,
	room: Dictionary,
	player_id: String,
	action_type: String,
	label_prefix: String,
	base_reason: String
) -> void:
	var target_ids: Array = room.get("player_order", [])
	var has_target := false
	for target_id_value in target_ids:
		var target_id := str(target_id_value)
		if target_id == player_id:
			continue

		has_target = true
		var payload := {"target_id": target_id}
		var enabled := false
		var reason := base_reason
		if reason == "":
			var validation := _validate_attack_action(room, player_id, target_id, action_type) if _is_attack_action(action_type) else _validate_target_action(room, player_id, target_id, action_type)
			enabled = bool(validation.get("ok", false))
			reason = str(validation.get("reason", ""))

		actions.append(_make_action_option(
			action_type,
			"%s %s" % [label_prefix, _player_name(room, target_id)],
			enabled,
			reason,
			payload,
			true
		))

	if not has_target:
		actions.append(_make_action_option(
			action_type,
			label_prefix,
			false,
			"没有可选目标",
			{},
			true
		))


func _append_cannon_aim_action_options(actions: Array, room: Dictionary, player_id: String, base_reason: String) -> void:
	var target_ids: Array[String] = []
	for target_id_value in room.get("player_order", []):
		var target_id := str(target_id_value)
		if target_id != player_id:
			target_ids.append(target_id)

	if target_ids.is_empty():
		actions.append(_make_action_option(
			ActionTypesScript.ACTION_CANNON_AIM,
			"大炮瞄准",
			false,
			"没有可选目标",
			{},
			true
		))
		return

	for target_id in target_ids:
		_append_cannon_aim_option(actions, room, player_id, [target_id], base_reason)

	for left_index in range(target_ids.size()):
		for right_index in range(left_index + 1, target_ids.size()):
			_append_cannon_aim_option(actions, room, player_id, [target_ids[left_index], target_ids[right_index]], base_reason)


func _append_cannon_aim_option(actions: Array, room: Dictionary, player_id: String, target_ids: Array[String], base_reason: String) -> void:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := _validate_cannon_aim(room, player_id, target_ids)
		enabled = bool(validation.get("ok", false))
		reason = str(validation.get("reason", ""))

	actions.append(_make_action_option(
		ActionTypesScript.ACTION_CANNON_AIM,
		"大炮瞄准 %s" % _player_name_list(room, target_ids),
		enabled,
		reason,
		{"target_ids": target_ids.duplicate()},
		true
	))


func _make_escape_aim_action_option(room: Dictionary, player_id: String, base_reason: String) -> Dictionary:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := _validate_escape_aim(room, player_id)
		enabled = bool(validation.get("ok", false))
		reason = str(validation.get("reason", ""))

	return _make_action_option(
		ActionTypesScript.ACTION_ESCAPE_AIM,
		"逃离瞄准",
		enabled,
		reason,
		{},
		false
	)


func _make_escape_box_action_option(room: Dictionary, player_id: String, base_reason: String) -> Dictionary:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := _validate_escape_box(room, player_id)
		enabled = bool(validation.get("ok", false))
		reason = str(validation.get("reason", ""))

	return _make_action_option(
		ActionTypesScript.ACTION_ESCAPE_BOX,
		"逃出箱子",
		enabled,
		reason,
		{},
		false
	)


func _make_unlock_box_action_option(room: Dictionary, player_id: String, base_reason: String) -> Dictionary:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := _validate_unlock_box(room, player_id)
		enabled = bool(validation.get("ok", false))
		reason = str(validation.get("reason", ""))

	return _make_action_option(
		ActionTypesScript.ACTION_UNLOCK_BOX,
		"开锁",
		enabled,
		reason,
		{},
		false
	)


func _make_cannon_fire_action_option(room: Dictionary, player_id: String, base_reason: String) -> Dictionary:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := _validate_cannon_fire(room, player_id)
		enabled = bool(validation.get("ok", false))
		reason = str(validation.get("reason", ""))

	return _make_action_option(
		ActionTypesScript.ACTION_CANNON_FIRE,
		"大炮开炮",
		enabled,
		reason,
		{},
		false
	)


func _make_dig_action_option(room: Dictionary, player_id: String, base_reason: String) -> Dictionary:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := _validate_dig_action(room, player_id)
		enabled = bool(validation.get("ok", false))
		reason = str(validation.get("reason", ""))

	return _make_action_option(
		ActionTypesScript.ACTION_DIG,
		"铲子挖地",
		enabled,
		reason,
		{},
		false
	)


func _make_buy_action_option(
	room: Dictionary,
	player_id: String,
	config: Dictionary,
	item: String,
	base_reason: String
) -> Dictionary:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := _validate_buy_item(room, player_id, item, config)
		enabled = bool(validation.get("ok", false))
		reason = str(validation.get("reason", ""))

	return _make_action_option(
		ActionTypesScript.ACTION_BUY,
		"购买%s（%d 金）" % [_item_label(item), _item_price(config, item)],
		enabled,
		reason,
		{"item": item},
		false
	)


func _make_action_option(
	action_type: String,
	label: String,
	enabled: bool,
	reason: String,
	payload: Dictionary,
	requires_target: bool
) -> Dictionary:
	return {
		"type": action_type,
		"label": label,
		"enabled": enabled,
		"reason": "" if enabled else reason,
		"payload": payload,
		"requires_target": requires_target,
	}


func _validation(ok: bool, reason: String = "") -> Dictionary:
	return {
		"ok": ok,
		"reason": reason,
	}


func _action_item(action: Dictionary) -> String:
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		return str(payload.get("item", action.get("item", "")))
	return str(action.get("item", ""))


func _action_target_id(action: Dictionary) -> String:
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		if payload.has("target_id"):
			return str(payload.get("target_id", ""))
		if payload.has("targetId"):
			return str(payload.get("targetId", ""))
	if action.has("target_id"):
		return str(action.get("target_id", ""))
	if action.has("targetId"):
		return str(action.get("targetId", ""))
	return ""


func _action_target_ids(action: Dictionary) -> Array[String]:
	var target_ids: Array[String] = []
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		if payload.has("target_ids") and typeof(payload.get("target_ids")) == TYPE_ARRAY:
			for target_id_value in payload.get("target_ids", []):
				target_ids.append(str(target_id_value))
			return target_ids
		if payload.has("targetIds") and typeof(payload.get("targetIds")) == TYPE_ARRAY:
			for target_id_value in payload.get("targetIds", []):
				target_ids.append(str(target_id_value))
			return target_ids

	var single_target_id := _action_target_id(action)
	if single_target_id != "":
		target_ids.append(single_target_id)
	return target_ids


func _action_conflict_choice(action: Dictionary) -> String:
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		return str(payload.get("conflict_choice", payload.get("conflictChoice", "")))
	return str(action.get("conflict_choice", action.get("conflictChoice", "")))


func _gun_shoot_target_id(room: Dictionary, player_id: String, requested_target_id: String) -> String:
	if requested_target_id != "":
		return requested_target_id

	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	return str(player.get("gun_aim_target_id", ""))


func _player_box_state(room: Dictionary, player_id: String) -> String:
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	return str(player.get("box_state", ActionTypesScript.BOX_NONE))


func _box_status_text(room: Dictionary, player_id: String) -> String:
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	var box_state := str(player.get("box_state", ActionTypesScript.BOX_NONE))
	var controller_id := str(player.get("boxed_by_player_id", ""))
	var controller_text := "无控制者" if controller_id == "" else "%s 控制" % _player_name(room, controller_id)
	return "%s，%s" % [_box_state_label(box_state), controller_text]


func _box_state_label(box_state: String) -> String:
	match box_state:
		ActionTypesScript.BOX_INSIDE:
			return "被塞入箱子"
		ActionTypesScript.BOX_LOCKED:
			return "已上锁"
		ActionTypesScript.BOX_NONE:
			return "未处于箱子流程"
		_:
			return box_state


func _valid_cannon_target_ids(room: Dictionary, player_id: String) -> Array[String]:
	var valid_targets: Array[String] = []
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	for target_id_value in player.get("cannon_aim_target_ids", []):
		var target_id := str(target_id_value)
		var target_player: Dictionary = players.get(target_id, {})
		if target_player.is_empty() or not target_player.get("alive", false):
			continue
		if get_relation_from_self(room, player_id, target_id) == ActionTypesScript.RELATION_DIFFERENT_LAYER:
			continue
		valid_targets.append(target_id)
	return valid_targets


func _action_display_label(action: Dictionary) -> String:
	match str(action.get("type", "")):
		ActionTypesScript.ACTION_PASS:
			return "放弃"
		ActionTypesScript.ACTION_EARN:
			return "赚钱"
		ActionTypesScript.ACTION_BUY:
			return "购买" + _item_label(_action_item(action))
		ActionTypesScript.ACTION_DIG:
			return "铲子挖地"
		ActionTypesScript.ACTION_MOVE_AWAY:
			return "远离 " + _action_target_id(action)
		ActionTypesScript.ACTION_ESCAPE_AIM:
			return "逃离瞄准"
		ActionTypesScript.ACTION_ESCAPE_BOX:
			return "逃出箱子"
		ActionTypesScript.ACTION_UNLOCK_BOX:
			return "开锁"
		ActionTypesScript.ACTION_APPROACH:
			return "靠近 " + _action_target_id(action)
		ActionTypesScript.ACTION_KNIFE_APPROACH:
			return "小刀靠近 " + _action_target_id(action)
		ActionTypesScript.ACTION_GUN_AIM:
			return "枪瞄准 " + _action_target_id(action)
		ActionTypesScript.ACTION_SHOVEL_APPROACH:
			return "铲子靠近 " + _action_target_id(action)
		ActionTypesScript.ACTION_BOX_STUFF:
			return "塞入箱子 " + _action_target_id(action)
		ActionTypesScript.ACTION_BOX_LOCK:
			return "箱子上锁 " + _action_target_id(action)
		ActionTypesScript.ACTION_BOX_VACUUM:
			return "抽空氧气 " + _action_target_id(action)
		ActionTypesScript.ACTION_CANNON_AIM:
			return "大炮瞄准 " + _player_name_list_from_action(action)
		ActionTypesScript.ACTION_CANNON_FIRE:
			return "大炮开炮"
		ActionTypesScript.ACTION_KNIFE_ATTACK:
			return "小刀攻击 " + _action_target_id(action)
		ActionTypesScript.ACTION_GUN_SHOOT:
			return "枪射击 " + _action_target_id(action)
		ActionTypesScript.ACTION_SHOVEL_ATTACK:
			return "铲子攻击 " + _action_target_id(action)
		_:
			return str(action.get("type", "未知行动"))


func _is_attack_action(action_type: String) -> bool:
	return [
		ActionTypesScript.ACTION_KNIFE_ATTACK,
		ActionTypesScript.ACTION_GUN_SHOOT,
		ActionTypesScript.ACTION_SHOVEL_ATTACK,
		ActionTypesScript.ACTION_BOX_VACUUM,
		ActionTypesScript.ACTION_CANNON_FIRE,
	].has(action_type)


func _attack_source_label(action_type: String) -> String:
	match action_type:
		ActionTypesScript.ACTION_KNIFE_ATTACK:
			return "小刀"
		ActionTypesScript.ACTION_GUN_SHOOT:
			return "枪"
		ActionTypesScript.ACTION_SHOVEL_ATTACK:
			return "铲子"
		ActionTypesScript.ACTION_BOX_VACUUM:
			return "箱子抽氧"
		ActionTypesScript.ACTION_CANNON_FIRE:
			return "大炮"
		_:
			return "未知武器"


func _attack_action_label(action_type: String) -> String:
	match action_type:
		ActionTypesScript.ACTION_KNIFE_ATTACK:
			return "小刀攻击"
		ActionTypesScript.ACTION_GUN_SHOOT:
			return "枪射击"
		ActionTypesScript.ACTION_SHOVEL_ATTACK:
			return "铲子攻击"
		ActionTypesScript.ACTION_BOX_VACUUM:
			return "箱子抽氧"
		ActionTypesScript.ACTION_CANNON_FIRE:
			return "大炮开炮"
		_:
			return "攻击"


func _attack_can_use_shield(action_type: String) -> bool:
	return [
		ActionTypesScript.ACTION_KNIFE_ATTACK,
		ActionTypesScript.ACTION_GUN_SHOOT,
		ActionTypesScript.ACTION_SHOVEL_ATTACK,
	].has(action_type)


func _attack_can_use_substitute(action_type: String) -> bool:
	return [
		ActionTypesScript.ACTION_KNIFE_ATTACK,
		ActionTypesScript.ACTION_GUN_SHOOT,
		ActionTypesScript.ACTION_SHOVEL_ATTACK,
		ActionTypesScript.ACTION_BOX_VACUUM,
		ActionTypesScript.ACTION_CANNON_FIRE,
	].has(action_type)


func _is_buyable_item(item: String) -> bool:
	return [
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
	].has(item)


func _inventory_key_for_item(item: String) -> String:
	if item == ActionTypesScript.ITEM_BULLET:
		return "bullets"
	if item == ActionTypesScript.ITEM_CANNONBALL:
		return "cannonballs"
	return item


func _item_price(config: Dictionary, item: String) -> int:
	var prices: Dictionary = config.get("prices", {})
	return int(prices.get(item, _default_item_price(item)))


func _item_cap(config: Dictionary, item: String) -> int:
	var caps: Dictionary = config.get("caps", {})
	return int(caps.get(_inventory_key_for_item(item), _default_item_cap(item)))


func _default_item_price(item: String) -> int:
	match item:
		ActionTypesScript.ITEM_KNIFE:
			return 1
		ActionTypesScript.ITEM_SHIELD:
			return 1
		ActionTypesScript.ITEM_GUN:
			return 2
		ActionTypesScript.ITEM_BULLET:
			return 1
		ActionTypesScript.ITEM_SHOVEL:
			return 3
		ActionTypesScript.ITEM_BOX:
			return 2
		ActionTypesScript.ITEM_CANNON:
			return 5
		ActionTypesScript.ITEM_CANNONBALL:
			return 2
		ActionTypesScript.ITEM_SUBSTITUTE:
			return 6
		ActionTypesScript.ITEM_COMPANY:
			return 10
		ActionTypesScript.ITEM_KEY:
			return 1
		ActionTypesScript.ITEM_SUBSTITUTE_SHIELD:
			return 1
		_:
			return 0


func _default_item_cap(item: String) -> int:
	match item:
		ActionTypesScript.ITEM_BULLET:
			return 3
		ActionTypesScript.ITEM_KNIFE:
			return 1
		ActionTypesScript.ITEM_SHIELD:
			return 1
		ActionTypesScript.ITEM_GUN:
			return 1
		ActionTypesScript.ITEM_SHOVEL:
			return 1
		ActionTypesScript.ITEM_BOX:
			return 1
		ActionTypesScript.ITEM_CANNON:
			return 1
		ActionTypesScript.ITEM_CANNONBALL:
			return 1
		ActionTypesScript.ITEM_SUBSTITUTE:
			return 1
		ActionTypesScript.ITEM_COMPANY:
			return 1
		ActionTypesScript.ITEM_KEY:
			return 1
		ActionTypesScript.ITEM_SUBSTITUTE_SHIELD:
			return 1
		_:
			return 0


func _item_label(item: String) -> String:
	match item:
		ActionTypesScript.ITEM_KNIFE:
			return "小刀"
		ActionTypesScript.ITEM_SHIELD:
			return "盾牌"
		ActionTypesScript.ITEM_GUN:
			return "枪"
		ActionTypesScript.ITEM_BULLET:
			return "子弹"
		ActionTypesScript.ITEM_SHOVEL:
			return "铲子"
		ActionTypesScript.ITEM_BOX:
			return "箱子"
		ActionTypesScript.ITEM_CANNON:
			return "大炮"
		ActionTypesScript.ITEM_CANNONBALL:
			return "炮弹"
		ActionTypesScript.ITEM_SUBSTITUTE:
			return "替身"
		ActionTypesScript.ITEM_COMPANY:
			return "公司"
		ActionTypesScript.ITEM_KEY:
			return "钥匙"
		ActionTypesScript.ITEM_SUBSTITUTE_SHIELD:
			return "替身盾牌"
		_:
			return item


func _layer_label(layer: String) -> String:
	match layer:
		ActionTypesScript.LAYER_UPPER:
			return "上层"
		ActionTypesScript.LAYER_LOWER:
			return "下层"
		_:
			return layer


func _is_valid_rps_choice(choice: String) -> bool:
	return [
		ActionTypesScript.RPS_ROCK,
		ActionTypesScript.RPS_SCISSORS,
		ActionTypesScript.RPS_PAPER,
		ActionTypesScript.RPS_FORFEIT,
	].has(choice)


func _winning_rps_choice(left_choice: String, right_choice: String) -> String:
	if _rps_beats(left_choice, right_choice):
		return left_choice
	if _rps_beats(right_choice, left_choice):
		return right_choice
	return ""


func _rps_beats(left_choice: String, right_choice: String) -> bool:
	return (
		(left_choice == ActionTypesScript.RPS_ROCK and right_choice == ActionTypesScript.RPS_SCISSORS)
		or (left_choice == ActionTypesScript.RPS_SCISSORS and right_choice == ActionTypesScript.RPS_PAPER)
		or (left_choice == ActionTypesScript.RPS_PAPER and right_choice == ActionTypesScript.RPS_ROCK)
	)


func _rps_summary(room: Dictionary) -> String:
	var parts: Array[String] = []
	var pending_rps: Dictionary = room.get("pending_rps", {})
	for player_id in _alive_player_ids(room):
		var choice: String = pending_rps.get(player_id, ActionTypesScript.RPS_FORFEIT)
		parts.append("%s：%s" % [_player_name(room, player_id), _rps_choice_label(choice)])
	return "石头剪刀布结果：%s；" % _join_strings(parts, "，")


func _rps_choice_label(choice: String) -> String:
	match choice:
		"":
			return "未选择"
		ActionTypesScript.RPS_ROCK:
			return "石头"
		ActionTypesScript.RPS_SCISSORS:
			return "剪刀"
		ActionTypesScript.RPS_PAPER:
			return "布"
		ActionTypesScript.RPS_FORFEIT:
			return "放弃"
		_:
			return choice


func _aiming_player_ids(room: Dictionary, target_player_id: String) -> Array[String]:
	var aiming_ids: Array[String] = []
	var players: Dictionary = room.get("players", {})
	for player_id in room.get("player_order", []):
		var player: Dictionary = players.get(player_id, {})
		if player.get("alive", false) and player.get("gun_aim_target_id", "") == target_player_id:
			aiming_ids.append(player_id)
		elif player.get("alive", false) and player.get("cannon_aim_target_ids", []).has(target_player_id):
			aiming_ids.append(player_id)
	return aiming_ids


func _player_name(room: Dictionary, player_id: String) -> String:
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	return player.get("name", player_id)


func _player_name_list(room: Dictionary, player_ids: Array[String]) -> String:
	var names: Array[String] = []
	for player_id in player_ids:
		names.append(_player_name(room, player_id))
	return _join_strings(names, "、")


func _player_name_list_from_action(action: Dictionary) -> String:
	var target_ids := _action_target_ids(action)
	if target_ids.is_empty():
		return "目标"
	return _join_strings(target_ids, "、")


func _join_strings(values: Array[String], separator: String) -> String:
	var text := ""
	for index in range(values.size()):
		if index > 0:
			text += separator
		text += values[index]
	return text


func _read_config_int(config: Dictionary, section: String, key: String, default_value: int) -> int:
	var section_config: Dictionary = config.get(section, {})
	return int(section_config.get(key, default_value))


func _clamp_player_count(player_count: int, min_players: int, max_players: int) -> int:
	var normalized_count := player_count
	if normalized_count < min_players:
		normalized_count = min_players
	if normalized_count > max_players:
		normalized_count = max_players
	return normalized_count
