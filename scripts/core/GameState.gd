extends RefCounted
class_name GameState

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const ActionValidatorScript := preload("res://scripts/core/ActionValidator.gd")
const PurchaseValidatorScript := preload("res://scripts/core/PurchaseValidator.gd")
const CombatResolverScript := preload("res://scripts/core/CombatResolver.gd")
const DefenseResolverScript := preload("res://scripts/core/DefenseResolver.gd")
const RoundManagerScript := preload("res://scripts/core/RoundManager.gd")
const EventLoggerScript := preload("res://scripts/core/EventLogger.gd")

const ATTACK_CONFLICT_MODE_RPS := "RPS"
const ATTACK_CONFLICT_MODE_REACTION_DUEL := "REACTION_DUEL"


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
		"event_schema_version": EventLoggerScript.EVENT_SCHEMA_VERSION,
		"attack_conflict_mode": _read_attack_conflict_mode(config),
		"reaction_duel_seconds": _read_config_float(config, "timers", "reactionDuelSeconds", 5.0),
		"reaction_duel": {},
		"special_items_enabled": _read_special_items_enabled(config),
		"special_item_first_spawn_after_rounds": _read_special_config_int(config, "firstSpawnAfterRounds", 5),
		"special_item_min_rounds_between_spawns": _read_special_config_int(config, "minRoundsBetweenSpawns", 3),
		"special_item_spawn_chance": _read_special_config_float(config, "spawnChance", 0.35),
		"special_item_max_active_per_round": min(1, max(0, _read_special_config_int(config, "maxActivePerRound", 1))),
		"special_item_temporary_protection_rounds": _read_special_config_int(config, "temporaryProtectionRounds", 3),
		"special_item_pool": _read_special_item_pool(config),
		"special_item_rng_state": _read_special_config_int(config, "rngSeed", 15015),
		"last_special_item_round": 0,
		"next_special_item": {},
		"active_special_item": {},
		"special_item_spawn_history": [],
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
	return RoundManagerScript.new(self).start_game(room)


func start_next_round(room: Dictionary) -> Dictionary:
	return RoundManagerScript.new(self).start_next_round(room)


func submit_rps(room: Dictionary, player_id: String, choice: String) -> Dictionary:
	return RoundManagerScript.new(self).submit_rps(room, player_id, choice)


func resolve_rps(room: Dictionary) -> Dictionary:
	return RoundManagerScript.new(self).resolve_rps(room)


func get_available_actions(room: Dictionary, player_id: String, config: Dictionary = {}) -> Array:
	return ActionValidatorScript.get_available_actions(room, player_id, config, self)


func validate_action(room: Dictionary, player_id: String, action: Dictionary, config: Dictionary = {}) -> Dictionary:
	return ActionValidatorScript.validate_action(room, player_id, action, config, self)


func submit_action(room: Dictionary, player_id: String, action: Dictionary, config: Dictionary = {}) -> Dictionary:
	return RoundManagerScript.new(self).submit_action(room, player_id, action, config)


func submit_reaction_duel(room: Dictionary, player_id: String, reaction_ms: float, config: Dictionary = {}) -> Dictionary:
	return RoundManagerScript.new(self).submit_reaction_duel(room, player_id, reaction_ms, config)


func resolve_actions(room: Dictionary, config: Dictionary = {}) -> Dictionary:
	return RoundManagerScript.new(self).resolve_actions(room, config)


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
		ActionTypesScript.ACTION_PICK_SPECIAL_ITEM:
			return _apply_pick_special_item_action(room, player_id, action, config)
		ActionTypesScript.ACTION_USE_COUNTER_AIM:
			return _apply_counter_aim_action(room, player_id, action)
		ActionTypesScript.ACTION_USE_TEMPORARY_PROTECTION:
			return _apply_temporary_protection_action(room, player_id, config)
		ActionTypesScript.ACTION_USE_FORCE_LAYER_SWAP:
			return _apply_force_layer_swap_action(room, player_id)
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
	return DefenseResolverScript.new(self).resolve_damage(room, attacker_id, target_id, attack_type)

func check_victory(room: Dictionary) -> Dictionary:
	return RoundManagerScript.new(self).check_victory(room)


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


func add_event(room: Dictionary, message: String, category: String = EventLoggerScript.DEFAULT_CATEGORY, details: Dictionary = {}) -> void:
	EventLoggerScript.add_event(room, message, category, details)


func event_text(event_value) -> String:
	return EventLoggerScript.event_text(event_value)


func event_category(event_value) -> String:
	return EventLoggerScript.event_category(event_value)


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
		"special_inventory": {
			"counterAim": 0,
			"temporaryProtection": 0,
			"forceLayerSwap": 0,
		},
		"temporary_protection_rounds": 0,
		"temporary_protection_blocks": 0,
		"box_state": ActionTypesScript.BOX_NONE,
		"boxed_by_player_id": "",
	}


func _action_availability_reason(room: Dictionary, player_id: String) -> String:
	return ActionValidatorScript.action_availability_reason(room, player_id)


func _validate_earn_action(room: Dictionary, player_id: String) -> Dictionary:
	return ActionValidatorScript.validate_earn_action(room, player_id)


func _validate_buy_item(room: Dictionary, player_id: String, item: String, config: Dictionary) -> Dictionary:
	return PurchaseValidatorScript.validate_buy_item(room, player_id, item, config)


func _validate_target_action(room: Dictionary, player_id: String, target_id: String, action_type: String) -> Dictionary:
	return ActionValidatorScript.validate_target_action(room, player_id, target_id, action_type, self)


func _validate_attack_action(room: Dictionary, player_id: String, target_id: String, action_type: String) -> Dictionary:
	return ActionValidatorScript.validate_attack_action(room, player_id, target_id, action_type, self)


func _validate_near_attack_relation(room: Dictionary, player_id: String, target_id: String) -> Dictionary:
	return ActionValidatorScript.validate_near_attack_relation(room, player_id, target_id, self)


func _validate_action_target(room: Dictionary, player_id: String, target_id: String) -> Dictionary:
	return ActionValidatorScript.validate_action_target(room, player_id, target_id)


func _validate_same_layer_approach(relation: String) -> Dictionary:
	return ActionValidatorScript.validate_same_layer_approach(relation)


func _validate_dig_action(room: Dictionary, player_id: String) -> Dictionary:
	return ActionValidatorScript.validate_dig_action(room, player_id)


func _validate_escape_aim(room: Dictionary, player_id: String) -> Dictionary:
	return ActionValidatorScript.validate_escape_aim(room, player_id)


func _validate_escape_box(room: Dictionary, player_id: String) -> Dictionary:
	return ActionValidatorScript.validate_escape_box(room, player_id)


func _validate_unlock_box(room: Dictionary, player_id: String) -> Dictionary:
	return ActionValidatorScript.validate_unlock_box(room, player_id)


func _validate_cannon_aim(room: Dictionary, player_id: String, target_ids: Array[String]) -> Dictionary:
	return ActionValidatorScript.validate_cannon_aim(room, player_id, target_ids, self)


func _validate_cannon_fire(room: Dictionary, player_id: String, target_id: String = "") -> Dictionary:
	return ActionValidatorScript.validate_cannon_fire(room, player_id, target_id, self)


func _validate_cannon_direct_fire(room: Dictionary, player_id: String, target_id: String) -> Dictionary:
	return ActionValidatorScript.validate_cannon_direct_fire(room, player_id, target_id, self)


func _validate_pick_special_item(room: Dictionary, player_id: String, action: Dictionary, config: Dictionary) -> Dictionary:
	return ActionValidatorScript.validate_pick_special_item(room, player_id, action, config, self)


func _validate_use_counter_aim(room: Dictionary, player_id: String, action: Dictionary) -> Dictionary:
	return ActionValidatorScript.validate_use_counter_aim(room, player_id, action, self)


func _validate_use_temporary_protection(room: Dictionary, player_id: String) -> Dictionary:
	return ActionValidatorScript.validate_use_temporary_protection(room, player_id, self)


func _validate_use_force_layer_swap(room: Dictionary, player_id: String) -> Dictionary:
	return ActionValidatorScript.validate_use_force_layer_swap(room, player_id, self)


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


func _apply_pick_special_item_action(room: Dictionary, player_id: String, action: Dictionary, config: Dictionary) -> Dictionary:
	var validation := _validate_pick_special_item(room, player_id, action, config)
	if not validation.get("ok", false):
		add_event(room, "%s 获取特殊道具失败：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return validation

	var active_item: Dictionary = room.get("active_special_item", {})
	var item_type := str(active_item.get("item_type", _action_special_item_type(action)))
	_add_special_item_to_player(room, player_id, item_type)
	room["active_special_item"] = {}
	add_event(room, "%s 消耗行动权获取了特殊道具：%s。" % [
		_player_name(room, player_id),
		_special_item_label(item_type),
	])
	return _validation(true)


func _apply_counter_aim_action(room: Dictionary, player_id: String, action: Dictionary) -> Dictionary:
	var validation := _validate_use_counter_aim(room, player_id, action)
	if not validation.get("ok", false):
		add_event(room, "%s 使用反制瞄准失败：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return validation

	var aiming_ids := _aiming_player_ids(room, player_id)
	var aiming_player_id := _action_aiming_player_id(action)
	if aiming_player_id == "" and aiming_ids.size() == 1:
		aiming_player_id = aiming_ids[0]
	var redirect_target_id := _action_redirect_target_id(action)

	var aiming_player: Dictionary = room.get("players", {}).get(aiming_player_id, {})
	var changed_gun := false
	var changed_cannon := false
	if aiming_player.get("gun_aim_target_id", "") == player_id:
		aiming_player["gun_aim_target_id"] = redirect_target_id
		changed_gun = true

	var cannon_targets: Array = aiming_player.get("cannon_aim_target_ids", [])
	if cannon_targets.has(player_id):
		cannon_targets.erase(player_id)
		if redirect_target_id != "" and not cannon_targets.has(redirect_target_id):
			cannon_targets.append(redirect_target_id)
		aiming_player["cannon_aim_target_ids"] = cannon_targets
		changed_cannon = true

	_consume_special_item(room, player_id, ActionTypesScript.SPECIAL_COUNTER_AIM)
	var aim_source_text := _counter_aim_source_text(changed_gun, changed_cannon)
	if redirect_target_id == "":
		add_event(room, "%s 使用反制瞄准，让 %s 放弃指向自己的%s瞄准。" % [
			_player_name(room, player_id),
			_player_name(room, aiming_player_id),
			aim_source_text,
		])
	else:
		add_event(room, "%s 使用反制瞄准，让 %s 将指向自己的%s瞄准转移到 %s。" % [
			_player_name(room, player_id),
			_player_name(room, aiming_player_id),
			aim_source_text,
			_player_name(room, redirect_target_id),
		])
	return _validation(true)


func _apply_temporary_protection_action(room: Dictionary, player_id: String, config: Dictionary) -> Dictionary:
	var validation := _validate_use_temporary_protection(room, player_id)
	if not validation.get("ok", false):
		add_event(room, "%s 使用临时保护失败：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return validation

	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players[player_id]
	var duration: int = max(1, _special_temporary_protection_rounds(room, config))
	player["temporary_protection_rounds"] = duration
	player["temporary_protection_blocks"] = 1
	_consume_special_item(room, player_id, ActionTypesScript.SPECIAL_TEMPORARY_PROTECTION)
	add_event(room, "%s 使用临时保护，获得持续 %d 回合、可抵挡 1 次伤害的保护罩。" % [
		_player_name(room, player_id),
		duration,
	])
	return _validation(true)


func _apply_force_layer_swap_action(room: Dictionary, player_id: String) -> Dictionary:
	var validation := _validate_use_force_layer_swap(room, player_id)
	if not validation.get("ok", false):
		add_event(room, "%s 使用强制换层失败：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return validation

	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players[player_id]
	var old_layer := str(player.get("layer", ActionTypesScript.LAYER_UPPER))
	var new_layer := ActionTypesScript.LAYER_LOWER if old_layer == ActionTypesScript.LAYER_UPPER else ActionTypesScript.LAYER_UPPER
	player["layer"] = new_layer
	clear_invalid_relations_for_player(room, player_id)
	_consume_special_item(room, player_id, ActionTypesScript.SPECIAL_FORCE_LAYER_SWAP)
	add_event(room, "%s 使用强制换层，从%s切换到%s；不同层靠近关系、枪瞄准和大炮瞄准已清理。" % [
		_player_name(room, player_id),
		_layer_label(old_layer),
		_layer_label(new_layer),
	])
	return _validation(true)


func _apply_attack_action(room: Dictionary, player_id: String, action: Dictionary, action_type: String) -> Dictionary:
	return CombatResolverScript.new(self).apply_attack_action(room, player_id, action, action_type)

func _resolve_attack_actions(room: Dictionary, action_player_queue: Array, pending_actions: Dictionary) -> bool:
	return CombatResolverScript.new(self).resolve_attack_actions(room, action_player_queue, pending_actions)


func _attack_threat_rank(action_type: String) -> int:
	return CombatResolverScript.new(self).attack_threat_rank(action_type)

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


func _action_special_item_type(action: Dictionary) -> String:
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		if payload.has("item_type"):
			return str(payload.get("item_type", ""))
		if payload.has("itemType"):
			return str(payload.get("itemType", ""))
		if payload.has("special_item"):
			return str(payload.get("special_item", ""))
		if payload.has("item"):
			return str(payload.get("item", ""))
	if action.has("item_type"):
		return str(action.get("item_type", ""))
	if action.has("itemType"):
		return str(action.get("itemType", ""))
	if action.has("special_item"):
		return str(action.get("special_item", ""))
	if action.has("item"):
		return str(action.get("item", ""))
	return ""


func _action_aiming_player_id(action: Dictionary) -> String:
	return ActionValidatorScript.action_aiming_player_id(action)


func _action_redirect_target_id(action: Dictionary) -> String:
	return ActionValidatorScript.action_redirect_target_id(action)


func _action_conflict_choice(action: Dictionary) -> String:
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		return str(payload.get("conflict_choice", payload.get("conflictChoice", "")))
	return str(action.get("conflict_choice", action.get("conflictChoice", "")))


func _action_has_reaction_ms(action: Dictionary) -> bool:
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		return payload.has("reactionMs") or payload.has("reaction_ms") or payload.has("reactionTimeMs") or payload.has("reaction_time_ms")
	return action.has("reactionMs") or action.has("reaction_ms") or action.has("reactionTimeMs") or action.has("reaction_time_ms")


func _action_reaction_ms(action: Dictionary) -> float:
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		if payload.has("reactionMs"):
			return float(payload.get("reactionMs", -1.0))
		if payload.has("reaction_ms"):
			return float(payload.get("reaction_ms", -1.0))
		if payload.has("reactionTimeMs"):
			return float(payload.get("reactionTimeMs", -1.0))
		if payload.has("reaction_time_ms"):
			return float(payload.get("reaction_time_ms", -1.0))
	if action.has("reactionMs"):
		return float(action.get("reactionMs", -1.0))
	if action.has("reaction_ms"):
		return float(action.get("reaction_ms", -1.0))
	if action.has("reactionTimeMs"):
		return float(action.get("reactionTimeMs", -1.0))
	if action.has("reaction_time_ms"):
		return float(action.get("reaction_time_ms", -1.0))
	return -1.0


func _gun_shoot_target_id(room: Dictionary, player_id: String, requested_target_id: String) -> String:
	return ActionValidatorScript.gun_shoot_target_id(room, player_id, requested_target_id)


func _player_box_state(room: Dictionary, player_id: String) -> String:
	return ActionValidatorScript.player_box_state(room, player_id)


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
	return ActionValidatorScript.valid_cannon_target_ids(room, player_id, self)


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
		ActionTypesScript.ACTION_PICK_SPECIAL_ITEM:
			return "获取特殊道具 " + _special_item_label(_action_special_item_type(action))
		ActionTypesScript.ACTION_USE_COUNTER_AIM:
			var aiming_player_id := _action_aiming_player_id(action)
			var redirect_target_id := _action_redirect_target_id(action)
			if aiming_player_id == "":
				return "使用反制瞄准"
			if redirect_target_id == "":
				return "使用反制瞄准：%s 放弃瞄准" % aiming_player_id
			return "使用反制瞄准：%s 改瞄 %s" % [aiming_player_id, redirect_target_id]
		ActionTypesScript.ACTION_USE_TEMPORARY_PROTECTION:
			return "使用临时保护"
		ActionTypesScript.ACTION_USE_FORCE_LAYER_SWAP:
			return "使用强制换层"
		ActionTypesScript.ACTION_KNIFE_ATTACK:
			return "小刀攻击 " + _action_target_id(action)
		ActionTypesScript.ACTION_GUN_SHOOT:
			return "枪射击 " + _action_target_id(action)
		ActionTypesScript.ACTION_SHOVEL_ATTACK:
			return "铲子攻击 " + _action_target_id(action)
		_:
			return str(action.get("type", "未知行动"))


func _is_attack_action(action_type: String) -> bool:
	return CombatResolverScript.new(self).is_attack_action(action_type)

func _attack_source_label(action_type: String) -> String:
	return DefenseResolverScript.new(self).attack_source_label(action_type)

func _attack_action_label(action_type: String) -> String:
	return CombatResolverScript.new(self).attack_action_label(action_type)

func _attack_can_use_shield(action_type: String) -> bool:
	return DefenseResolverScript.new(self).attack_can_use_shield(action_type)

func _attack_can_use_substitute(action_type: String) -> bool:
	return DefenseResolverScript.new(self).attack_can_use_substitute(action_type)

func _is_buyable_item(item: String) -> bool:
	return PurchaseValidatorScript.is_buyable_item(item)


func _inventory_key_for_item(item: String) -> String:
	return PurchaseValidatorScript.inventory_key_for_item(item)


func _item_price(config: Dictionary, item: String) -> int:
	return PurchaseValidatorScript.item_price(config, item)


func _item_cap(config: Dictionary, item: String) -> int:
	return PurchaseValidatorScript.item_cap(config, item)


func _default_item_price(item: String) -> int:
	return PurchaseValidatorScript.default_item_price(item)


func _default_item_cap(item: String) -> int:
	return PurchaseValidatorScript.default_item_cap(item)


func _item_label(item: String) -> String:
	return PurchaseValidatorScript.item_label(item)


func _special_item_label(item_type: String) -> String:
	match item_type:
		ActionTypesScript.SPECIAL_COUNTER_AIM:
			return "反制瞄准"
		ActionTypesScript.SPECIAL_TEMPORARY_PROTECTION:
			return "临时保护"
		ActionTypesScript.SPECIAL_FORCE_LAYER_SWAP:
			return "强制换层"
		_:
			return item_type if item_type != "" else "特殊道具"


func _special_inventory_key(item_type: String) -> String:
	match item_type:
		ActionTypesScript.SPECIAL_COUNTER_AIM:
			return "counterAim"
		ActionTypesScript.SPECIAL_TEMPORARY_PROTECTION:
			return "temporaryProtection"
		ActionTypesScript.SPECIAL_FORCE_LAYER_SWAP:
			return "forceLayerSwap"
		_:
			return item_type


func _special_item_type_from_key(inventory_key: String) -> String:
	match inventory_key:
		"counterAim":
			return ActionTypesScript.SPECIAL_COUNTER_AIM
		"temporaryProtection":
			return ActionTypesScript.SPECIAL_TEMPORARY_PROTECTION
		"forceLayerSwap":
			return ActionTypesScript.SPECIAL_FORCE_LAYER_SWAP
		_:
			return inventory_key


func _counter_aim_source_text(changed_gun: bool, changed_cannon: bool) -> String:
	if changed_gun and changed_cannon:
		return "枪和大炮"
	if changed_gun:
		return "枪"
	if changed_cannon:
		return "大炮"
	return ""


func _special_item_count(room: Dictionary, player_id: String, item_type: String) -> int:
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	var special_inventory: Dictionary = player.get("special_inventory", {})
	return int(special_inventory.get(_special_inventory_key(item_type), 0))


func _special_item_cap(config: Dictionary, item_type: String) -> int:
	var caps: Dictionary = config.get("caps", {})
	return int(caps.get(_special_inventory_key(item_type), 1))


func _add_special_item_to_player(room: Dictionary, player_id: String, item_type: String) -> void:
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	var special_inventory: Dictionary = player.get("special_inventory", {})
	var key := _special_inventory_key(item_type)
	special_inventory[key] = int(special_inventory.get(key, 0)) + 1
	player["special_inventory"] = special_inventory


func _consume_special_item(room: Dictionary, player_id: String, item_type: String) -> void:
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	var special_inventory: Dictionary = player.get("special_inventory", {})
	var key := _special_inventory_key(item_type)
	special_inventory[key] = max(0, int(special_inventory.get(key, 0)) - 1)
	player["special_inventory"] = special_inventory


func _active_special_item_type(room: Dictionary) -> String:
	var active_item: Dictionary = room.get("active_special_item", {})
	return str(active_item.get("item_type", ""))


func _special_temporary_protection_rounds(room: Dictionary, config: Dictionary = {}) -> int:
	if room.has("special_item_temporary_protection_rounds"):
		return int(room.get("special_item_temporary_protection_rounds", 3))
	return _read_special_config_int(config, "temporaryProtectionRounds", 3)


func _finish_special_item_round(room: Dictionary) -> void:
	_expire_unclaimed_special_item(room)
	_tick_temporary_protection(room)


func _expire_unclaimed_special_item(room: Dictionary) -> void:
	var active_item: Dictionary = room.get("active_special_item", {})
	if active_item.is_empty():
		return

	add_event(room, "本回合特殊道具 %s 未被获取，回合结束后消失。" % _special_item_label(str(active_item.get("item_type", ""))))
	room["active_special_item"] = {}


func _tick_temporary_protection(room: Dictionary) -> void:
	var players: Dictionary = room.get("players", {})
	for player_id_value in room.get("player_order", []):
		var player_id := str(player_id_value)
		var player: Dictionary = players.get(player_id, {})
		var remaining_rounds := int(player.get("temporary_protection_rounds", 0))
		var blocks := int(player.get("temporary_protection_blocks", 0))
		if remaining_rounds <= 0 and blocks <= 0:
			continue

		if blocks <= 0:
			player["temporary_protection_rounds"] = 0
			player["temporary_protection_blocks"] = 0
			continue

		remaining_rounds = max(0, remaining_rounds - 1)
		player["temporary_protection_rounds"] = remaining_rounds
		if remaining_rounds == 0:
			player["temporary_protection_blocks"] = 0
			add_event(room, "%s 的临时保护持续时间结束。" % _player_name(room, player_id))


func _schedule_next_special_item(room: Dictionary) -> void:
	if not bool(room.get("special_items_enabled", false)):
		room["next_special_item"] = {}
		return
	if int(room.get("special_item_max_active_per_round", 1)) <= 0:
		room["next_special_item"] = {}
		return

	var upcoming_round := int(room.get("round", 0)) + 1
	if not _can_spawn_special_item_on_round(room, upcoming_round):
		room["next_special_item"] = {}
		return

	var spawn_roll := _next_special_random_float(room)
	var spawn_chance: float = clamp(float(room.get("special_item_spawn_chance", 0.0)), 0.0, 1.0)
	if spawn_roll > spawn_chance:
		room["next_special_item"] = {}
		return

	var item_type := _choose_special_item_type(room)
	if item_type == "":
		room["next_special_item"] = {}
		return

	room["next_special_item"] = {
		"item_type": item_type,
		"round": upcoming_round,
	}
	add_event(room, "特殊道具预告：第 %d 回合将出现 %s。本回合只会出现这一种随机特殊道具。" % [
		upcoming_round,
		_special_item_label(item_type),
	])


func _activate_special_item_for_current_round(room: Dictionary) -> void:
	var next_item: Dictionary = room.get("next_special_item", {})
	if next_item.is_empty():
		room["active_special_item"] = {}
		return

	var current_round := int(room.get("round", 0))
	if int(next_item.get("round", -1)) != current_round:
		room["active_special_item"] = {}
		return

	var item_type := str(next_item.get("item_type", ""))
	room["active_special_item"] = {
		"item_type": item_type,
		"round": current_round,
	}
	room["next_special_item"] = {}
	room["last_special_item_round"] = current_round
	var history: Array = room.get("special_item_spawn_history", [])
	history.append({
		"round": current_round,
		"item_type": item_type,
	})
	room["special_item_spawn_history"] = history
	add_event(room, "特殊道具生成：本回合出现 %s，拥有行动权的玩家可消耗行动权获取。" % _special_item_label(item_type))


func _can_spawn_special_item_on_round(room: Dictionary, round_number: int) -> bool:
	var first_after: int = max(0, int(room.get("special_item_first_spawn_after_rounds", 5)))
	if round_number <= first_after:
		return false

	var last_round := int(room.get("last_special_item_round", 0))
	if last_round <= 0:
		return true

	var min_between: int = max(0, int(room.get("special_item_min_rounds_between_spawns", 3)))
	return round_number - last_round > min_between


func _choose_special_item_type(room: Dictionary) -> String:
	var pool: Array = room.get("special_item_pool", [])
	if pool.is_empty():
		return ""

	var roll := _next_special_random_float(room)
	var index := int(floor(roll * float(pool.size())))
	if index >= pool.size():
		index = pool.size() - 1
	return str(pool[index])


func _next_special_random_float(room: Dictionary) -> float:
	var state := int(room.get("special_item_rng_state", 15015))
	state = int((state * 1103515245 + 12345) % 2147483648)
	room["special_item_rng_state"] = state
	return float(state) / 2147483648.0


func _layer_label(layer: String) -> String:
	match layer:
		ActionTypesScript.LAYER_UPPER:
			return "上层"
		ActionTypesScript.LAYER_LOWER:
			return "下层"
		_:
			return layer


func _winning_rps_choice(left_choice: String, right_choice: String) -> String:
	return RoundManagerScript.new(self).winning_rps_choice(left_choice, right_choice)


func _rps_choice_label(choice: String) -> String:
	return RoundManagerScript.new(self).rps_choice_label(choice)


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


func _read_config_float(config: Dictionary, section: String, key: String, default_value: float) -> float:
	var section_config: Dictionary = config.get(section, {})
	return float(section_config.get(key, default_value))


func _read_attack_conflict_mode(config: Dictionary) -> String:
	var mode := str(config.get("attackConflictMode", ""))
	if mode == "":
		var rules: Dictionary = config.get("rules", {})
		mode = str(rules.get("attackConflictMode", ATTACK_CONFLICT_MODE_RPS))
	if mode == ATTACK_CONFLICT_MODE_REACTION_DUEL:
		return ATTACK_CONFLICT_MODE_REACTION_DUEL
	return ATTACK_CONFLICT_MODE_RPS


func _read_special_items_enabled(config: Dictionary) -> bool:
	var special_config: Dictionary = config.get("specialItems", {})
	return bool(special_config.get("enabled", false))


func _read_special_config_int(config: Dictionary, key: String, default_value: int) -> int:
	var special_config: Dictionary = config.get("specialItems", {})
	return int(special_config.get(key, default_value))


func _read_special_config_float(config: Dictionary, key: String, default_value: float) -> float:
	var special_config: Dictionary = config.get("specialItems", {})
	return float(special_config.get(key, default_value))


func _read_special_item_pool(config: Dictionary) -> Array[String]:
	var special_config: Dictionary = config.get("specialItems", {})
	var raw_pool: Array = special_config.get("pool", [
		ActionTypesScript.SPECIAL_COUNTER_AIM,
		ActionTypesScript.SPECIAL_TEMPORARY_PROTECTION,
		ActionTypesScript.SPECIAL_FORCE_LAYER_SWAP,
	])
	var pool: Array[String] = []
	for item_value in raw_pool:
		var item_type := str(item_value)
		if _is_special_item_type(item_type) and not pool.has(item_type):
			pool.append(item_type)
	return pool


func _is_special_item_type(item_type: String) -> bool:
	return [
		ActionTypesScript.SPECIAL_COUNTER_AIM,
		ActionTypesScript.SPECIAL_TEMPORARY_PROTECTION,
		ActionTypesScript.SPECIAL_FORCE_LAYER_SWAP,
	].has(item_type)


func _clamp_player_count(player_count: int, min_players: int, max_players: int) -> int:
	var normalized_count := player_count
	if normalized_count < min_players:
		normalized_count = min_players
	if normalized_count > max_players:
		normalized_count = max_players
	return normalized_count
