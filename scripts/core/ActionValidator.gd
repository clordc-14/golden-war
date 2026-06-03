extends RefCounted
class_name ActionValidator

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const PurchaseValidatorScript := preload("res://scripts/core/PurchaseValidator.gd")


static func get_available_actions(room: Dictionary, player_id: String, config: Dictionary, owner) -> Array:
	var actions: Array = []
	var base_reason := action_availability_reason(room, player_id)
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
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_APPROACH, "靠近", base_reason, owner)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_MOVE_AWAY, "远离", base_reason, owner)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_GUN_AIM, "枪瞄准", base_reason, owner)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_BOX_STUFF, "塞入箱子", base_reason, owner)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_BOX_LOCK, "箱子上锁", base_reason, owner)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_BOX_VACUUM, "抽空氧气", base_reason, owner)
	_append_cannon_aim_action_options(actions, room, player_id, base_reason, owner)
	actions.append(_make_pick_special_item_action_option(room, player_id, config, base_reason, owner))
	_append_use_counter_aim_action_options(actions, room, player_id, base_reason, owner)
	actions.append(_make_use_temporary_protection_action_option(room, player_id, base_reason, owner))
	actions.append(_make_use_force_layer_swap_action_option(room, player_id, base_reason, owner))
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_KNIFE_ATTACK, "小刀攻击", base_reason, owner)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_GUN_SHOOT, "枪射击", base_reason, owner)
	_append_target_action_options(actions, room, player_id, ActionTypesScript.ACTION_SHOVEL_ATTACK, "铲子攻击", base_reason, owner)
	actions.append(_make_escape_box_action_option(room, player_id, base_reason))
	actions.append(_make_unlock_box_action_option(room, player_id, base_reason))
	_append_cannon_fire_action_options(actions, room, player_id, base_reason, owner)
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


static func validate_action(room: Dictionary, player_id: String, action: Dictionary, config: Dictionary, owner) -> Dictionary:
	var base_reason := action_availability_reason(room, player_id)
	if base_reason != "":
		return _validation(false, base_reason)

	var action_type: String = action.get("type", "")
	match action_type:
		ActionTypesScript.ACTION_PASS:
			return _validation(true)
		ActionTypesScript.ACTION_EARN:
			return validate_earn_action(room, player_id)
		ActionTypesScript.ACTION_BUY:
			return PurchaseValidatorScript.validate_buy_item(room, player_id, action_item(action), config)
		ActionTypesScript.ACTION_DIG:
			return validate_dig_action(room, player_id)
		ActionTypesScript.ACTION_MOVE_AWAY:
			return validate_target_action(room, player_id, action_target_id(action), action_type, owner)
		ActionTypesScript.ACTION_ESCAPE_AIM:
			return validate_escape_aim(room, player_id)
		ActionTypesScript.ACTION_ESCAPE_BOX:
			return validate_escape_box(room, player_id)
		ActionTypesScript.ACTION_UNLOCK_BOX:
			return validate_unlock_box(room, player_id)
		ActionTypesScript.ACTION_APPROACH:
			return validate_target_action(room, player_id, action_target_id(action), action_type, owner)
		ActionTypesScript.ACTION_KNIFE_APPROACH:
			return validate_target_action(room, player_id, action_target_id(action), action_type, owner)
		ActionTypesScript.ACTION_GUN_AIM:
			return validate_target_action(room, player_id, action_target_id(action), action_type, owner)
		ActionTypesScript.ACTION_SHOVEL_APPROACH:
			return validate_target_action(room, player_id, action_target_id(action), action_type, owner)
		ActionTypesScript.ACTION_BOX_STUFF:
			return validate_target_action(room, player_id, action_target_id(action), action_type, owner)
		ActionTypesScript.ACTION_BOX_LOCK:
			return validate_target_action(room, player_id, action_target_id(action), action_type, owner)
		ActionTypesScript.ACTION_CANNON_AIM:
			return validate_cannon_aim(room, player_id, action_target_ids(action), owner)
		ActionTypesScript.ACTION_PICK_SPECIAL_ITEM:
			return validate_pick_special_item(room, player_id, action, config, owner)
		ActionTypesScript.ACTION_USE_COUNTER_AIM:
			return validate_use_counter_aim(room, player_id, action, owner)
		ActionTypesScript.ACTION_USE_TEMPORARY_PROTECTION:
			return validate_use_temporary_protection(room, player_id, owner)
		ActionTypesScript.ACTION_USE_FORCE_LAYER_SWAP:
			return validate_use_force_layer_swap(room, player_id, owner)
		ActionTypesScript.ACTION_KNIFE_ATTACK:
			return validate_attack_action(room, player_id, action_target_id(action), action_type, owner)
		ActionTypesScript.ACTION_GUN_SHOOT:
			return validate_attack_action(room, player_id, action_target_id(action), action_type, owner)
		ActionTypesScript.ACTION_SHOVEL_ATTACK:
			return validate_attack_action(room, player_id, action_target_id(action), action_type, owner)
		ActionTypesScript.ACTION_BOX_VACUUM:
			return validate_attack_action(room, player_id, action_target_id(action), action_type, owner)
		ActionTypesScript.ACTION_CANNON_FIRE:
			return validate_cannon_fire(room, player_id, action_target_id(action), owner)
		_:
			return _validation(false, "未知行动")


static func action_availability_reason(room: Dictionary, player_id: String) -> String:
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


static func validate_earn_action(_room: Dictionary, _player_id: String) -> Dictionary:
	return _validation(true)


static func validate_target_action(room: Dictionary, player_id: String, target_id: String, action_type: String, owner) -> Dictionary:
	var basic_validation := validate_action_target(room, player_id, target_id)
	if not basic_validation.get("ok", false):
		return basic_validation

	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players[player_id]
	var inventory: Dictionary = player.get("inventory", {})
	var relation: String = owner.get_relation_from_self(room, player_id, target_id)
	if player_box_state(room, player_id) != ActionTypesScript.BOX_NONE:
		return _validation(false, "被困在箱子中不能执行该行动")

	match action_type:
		ActionTypesScript.ACTION_MOVE_AWAY:
			if relation != ActionTypesScript.DISTANCE_NEAR:
				return _validation(false, "目标没有靠近")
		ActionTypesScript.ACTION_APPROACH:
			var combined_approach_validation := validate_same_layer_approach(relation)
			if not combined_approach_validation.get("ok", false):
				return combined_approach_validation
		ActionTypesScript.ACTION_KNIFE_APPROACH:
			if int(inventory.get("knife", 0)) <= 0:
				return _validation(false, "没有小刀")
			var approach_validation := validate_same_layer_approach(relation)
			if not approach_validation.get("ok", false):
				return approach_validation
		ActionTypesScript.ACTION_SHOVEL_APPROACH:
			if int(inventory.get("shovel", 0)) <= 0:
				return _validation(false, "没有铲子")
			var shovel_approach_validation := validate_same_layer_approach(relation)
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
			var stuff_near_validation := validate_near_attack_relation(room, player_id, target_id, owner)
			if not stuff_near_validation.get("ok", false):
				return stuff_near_validation
			if player_box_state(room, target_id) != ActionTypesScript.BOX_NONE:
				return _validation(false, "目标已经在箱子流程中")
		ActionTypesScript.ACTION_BOX_LOCK:
			if int(inventory.get("box", 0)) <= 0:
				return _validation(false, "没有箱子")
			if relation == ActionTypesScript.RELATION_DIFFERENT_LAYER:
				return _validation(false, "目标不同层")
			if player_box_state(room, target_id) != ActionTypesScript.BOX_INSIDE:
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


static func validate_attack_action(room: Dictionary, player_id: String, target_id: String, action_type: String, owner) -> Dictionary:
	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return _validation(false, "未知玩家")

	var player: Dictionary = players[player_id]
	var inventory: Dictionary = player.get("inventory", {})
	if player_box_state(room, player_id) != ActionTypesScript.BOX_NONE:
		return _validation(false, "被困在箱子中不能攻击")

	match action_type:
		ActionTypesScript.ACTION_KNIFE_ATTACK:
			var knife_target_validation := validate_action_target(room, player_id, target_id)
			if not knife_target_validation.get("ok", false):
				return knife_target_validation
			if int(inventory.get("knife", 0)) <= 0:
				return _validation(false, "没有小刀")
			return validate_near_attack_relation(room, player_id, target_id, owner)
		ActionTypesScript.ACTION_GUN_SHOOT:
			if int(inventory.get("gun", 0)) <= 0:
				return _validation(false, "没有枪")
			if int(inventory.get("bullets", 0)) <= 0:
				return _validation(false, "没有子弹")

			var gun_target_id := gun_shoot_target_id(room, player_id, target_id)
			if gun_target_id == "":
				return _validation(false, "需要先瞄准目标或靠近目标")

			var gun_target_validation := validate_action_target(room, player_id, gun_target_id)
			if not gun_target_validation.get("ok", false):
				return gun_target_validation

			var gun_relation: String = owner.get_relation_from_self(room, player_id, gun_target_id)
			if gun_relation == ActionTypesScript.RELATION_DIFFERENT_LAYER:
				return _validation(false, "目标不同层")
			if player.get("gun_aim_target_id", "") != gun_target_id and gun_relation != ActionTypesScript.DISTANCE_NEAR:
				return _validation(false, "需要先瞄准目标或靠近目标")
		ActionTypesScript.ACTION_SHOVEL_ATTACK:
			var shovel_target_validation := validate_action_target(room, player_id, target_id)
			if not shovel_target_validation.get("ok", false):
				return shovel_target_validation
			if int(inventory.get("shovel", 0)) <= 0:
				return _validation(false, "没有铲子")
			return validate_near_attack_relation(room, player_id, target_id, owner)
		ActionTypesScript.ACTION_BOX_VACUUM:
			var box_target_validation := validate_action_target(room, player_id, target_id)
			if not box_target_validation.get("ok", false):
				return box_target_validation
			if int(inventory.get("box", 0)) <= 0:
				return _validation(false, "没有箱子")
			if owner.get_relation_from_self(room, player_id, target_id) == ActionTypesScript.RELATION_DIFFERENT_LAYER:
				return _validation(false, "目标不同层")
			if player_box_state(room, target_id) != ActionTypesScript.BOX_LOCKED:
				return _validation(false, "目标箱子尚未上锁")
			if str(players[target_id].get("boxed_by_player_id", "")) != player_id:
				return _validation(false, "只能抽空自己锁住的箱子")
		ActionTypesScript.ACTION_CANNON_FIRE:
			return validate_cannon_fire(room, player_id, target_id, owner)
		_:
			return _validation(false, "未知攻击行动")

	return _validation(true)


static func validate_near_attack_relation(room: Dictionary, player_id: String, target_id: String, owner) -> Dictionary:
	var relation: String = owner.get_relation_from_self(room, player_id, target_id)
	if relation == ActionTypesScript.RELATION_DIFFERENT_LAYER:
		return _validation(false, "目标不同层")
	if relation != ActionTypesScript.DISTANCE_NEAR:
		return _validation(false, "目标没有靠近")
	return _validation(true)


static func validate_action_target(room: Dictionary, player_id: String, target_id: String) -> Dictionary:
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


static func validate_same_layer_approach(relation: String) -> Dictionary:
	if relation == ActionTypesScript.RELATION_DIFFERENT_LAYER:
		return _validation(false, "目标不同层")
	if relation == ActionTypesScript.DISTANCE_NEAR:
		return _validation(false, "已经靠近")
	return _validation(true)


static func validate_dig_action(room: Dictionary, player_id: String) -> Dictionary:
	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return _validation(false, "未知玩家")

	var player: Dictionary = players[player_id]
	var inventory: Dictionary = player.get("inventory", {})
	if player_box_state(room, player_id) != ActionTypesScript.BOX_NONE:
		return _validation(false, "被困在箱子中不能挖地")
	if int(inventory.get("shovel", 0)) <= 0:
		return _validation(false, "没有铲子")

	return _validation(true)


static func validate_escape_aim(room: Dictionary, player_id: String) -> Dictionary:
	if player_box_state(room, player_id) != ActionTypesScript.BOX_NONE:
		return _validation(false, "被困在箱子中不能逃离瞄准")
	if aiming_player_ids(room, player_id).is_empty():
		return _validation(false, "没有被瞄准")
	return _validation(true)


static func validate_escape_box(room: Dictionary, player_id: String) -> Dictionary:
	if player_box_state(room, player_id) != ActionTypesScript.BOX_INSIDE:
		return _validation(false, "没有处于可逃出的箱子状态")
	return _validation(true)


static func validate_unlock_box(room: Dictionary, player_id: String) -> Dictionary:
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	if player_box_state(room, player_id) != ActionTypesScript.BOX_LOCKED:
		return _validation(false, "没有被锁在箱子中")

	var inventory: Dictionary = player.get("inventory", {})
	if int(inventory.get("key", 0)) <= 0:
		return _validation(false, "需要钥匙")
	return _validation(true)


static func validate_cannon_aim(room: Dictionary, player_id: String, target_ids: Array[String], owner) -> Dictionary:
	if target_ids.is_empty():
		return _validation(false, "需要选择目标")
	if target_ids.size() > 2:
		return _validation(false, "大炮最多瞄准两个目标")

	var seen: Array[String] = []
	for target_id in target_ids:
		if seen.has(target_id):
			return _validation(false, "大炮目标不能重复")
		seen.append(target_id)
		var target_validation := validate_target_action(room, player_id, target_id, ActionTypesScript.ACTION_CANNON_AIM, owner)
		if not target_validation.get("ok", false):
			return target_validation
	return _validation(true)


static func validate_cannon_fire(room: Dictionary, player_id: String, target_id: String, owner) -> Dictionary:
	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return _validation(false, "未知玩家")

	var player: Dictionary = players[player_id]
	if player_box_state(room, player_id) != ActionTypesScript.BOX_NONE:
		return _validation(false, "被困在箱子中不能开炮")

	var inventory: Dictionary = player.get("inventory", {})
	if int(inventory.get("cannon", 0)) <= 0:
		return _validation(false, "没有大炮")
	if int(inventory.get("cannonballs", 0)) <= 0:
		return _validation(false, "没有炮弹")

	if target_id != "":
		return validate_cannon_direct_fire(room, player_id, target_id, owner)

	var valid_targets := valid_cannon_target_ids(room, player_id, owner)
	if valid_targets.is_empty():
		return _validation(false, "没有有效大炮瞄准目标")
	return _validation(true)


static func validate_cannon_direct_fire(room: Dictionary, player_id: String, target_id: String, owner) -> Dictionary:
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	if not player.get("cannon_aim_target_ids", []).is_empty():
		return _validation(false, "已有大炮瞄准目标，不能直接开炮")

	var target_validation := validate_action_target(room, player_id, target_id)
	if not target_validation.get("ok", false):
		return target_validation

	var relation: String = owner.get_relation_from_self(room, player_id, target_id)
	if relation == ActionTypesScript.RELATION_DIFFERENT_LAYER:
		return _validation(false, "目标不同层")
	if relation != ActionTypesScript.DISTANCE_NEAR:
		return _validation(false, "目标没有靠近")
	return _validation(true)


static func validate_pick_special_item(room: Dictionary, player_id: String, action: Dictionary, config: Dictionary, owner) -> Dictionary:
	if not bool(room.get("special_items_enabled", false)):
		return _validation(false, "特殊道具刷新未启用")

	var active_item: Dictionary = room.get("active_special_item", {})
	if active_item.is_empty():
		return _validation(false, "本回合没有可获取特殊道具")

	var active_item_type := str(active_item.get("item_type", ""))
	var requested_item_type: String = owner._action_special_item_type(action)
	if requested_item_type == "":
		requested_item_type = active_item_type
	if requested_item_type != active_item_type:
		return _validation(false, "本回合不是该特殊道具")

	var current_count: int = owner._special_item_count(room, player_id, active_item_type)
	var cap: int = owner._special_item_cap(config, active_item_type)
	if current_count >= cap:
		return _validation(false, "特殊道具栏已达到上限")

	return _validation(true)


static func validate_use_counter_aim(room: Dictionary, player_id: String, action: Dictionary, owner) -> Dictionary:
	if owner._special_item_count(room, player_id, ActionTypesScript.SPECIAL_COUNTER_AIM) <= 0:
		return _validation(false, "没有反制瞄准")
	var aiming_ids := aiming_player_ids(room, player_id)
	if aiming_ids.is_empty():
		return _validation(false, "没有被瞄准")

	var aiming_player_id := action_aiming_player_id(action)
	if aiming_player_id == "" and aiming_ids.size() == 1:
		aiming_player_id = aiming_ids[0]
	if aiming_player_id == "":
		return _validation(false, "需要选择原瞄准方")
	if not aiming_ids.has(aiming_player_id):
		return _validation(false, "该玩家没有瞄准你")

	var redirect_target_id := action_redirect_target_id(action)
	if redirect_target_id != "":
		var candidates := counter_aim_redirect_candidate_ids(room, player_id, aiming_player_id)
		if not candidates.has(redirect_target_id):
			return _validation(false, "反制瞄准转移目标无效")
	return _validation(true)


static func validate_use_temporary_protection(room: Dictionary, player_id: String, owner) -> Dictionary:
	if owner._special_item_count(room, player_id, ActionTypesScript.SPECIAL_TEMPORARY_PROTECTION) <= 0:
		return _validation(false, "没有临时保护")

	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	if int(player.get("temporary_protection_rounds", 0)) > 0 and int(player.get("temporary_protection_blocks", 0)) > 0:
		return _validation(false, "已有临时保护")
	return _validation(true)


static func validate_use_force_layer_swap(room: Dictionary, player_id: String, owner) -> Dictionary:
	if owner._special_item_count(room, player_id, ActionTypesScript.SPECIAL_FORCE_LAYER_SWAP) <= 0:
		return _validation(false, "没有强制换层")
	if player_box_state(room, player_id) != ActionTypesScript.BOX_NONE:
		return _validation(false, "被困在箱子中不能强制换层")
	return _validation(true)


static func action_item(action: Dictionary) -> String:
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		return str(payload.get("item", action.get("item", "")))
	return str(action.get("item", ""))


static func action_target_id(action: Dictionary) -> String:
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


static func action_target_ids(action: Dictionary) -> Array[String]:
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

	var single_target_id := action_target_id(action)
	if single_target_id != "":
		target_ids.append(single_target_id)
	return target_ids


static func action_aiming_player_id(action: Dictionary) -> String:
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		if payload.has("aiming_player_id"):
			return str(payload.get("aiming_player_id", ""))
		if payload.has("aimingPlayerId"):
			return str(payload.get("aimingPlayerId", ""))
		if payload.has("aiming_player"):
			return str(payload.get("aiming_player", ""))
		if payload.has("aimingPlayer"):
			return str(payload.get("aimingPlayer", ""))
	if action.has("aiming_player_id"):
		return str(action.get("aiming_player_id", ""))
	if action.has("aimingPlayerId"):
		return str(action.get("aimingPlayerId", ""))
	if action.has("aiming_player"):
		return str(action.get("aiming_player", ""))
	if action.has("aimingPlayer"):
		return str(action.get("aimingPlayer", ""))
	return ""


static func action_redirect_target_id(action: Dictionary) -> String:
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		if payload.has("redirect_target_id"):
			return str(payload.get("redirect_target_id", ""))
		if payload.has("redirectTargetId"):
			return str(payload.get("redirectTargetId", ""))
		if payload.has("target_id"):
			return str(payload.get("target_id", ""))
		if payload.has("targetId"):
			return str(payload.get("targetId", ""))
	if action.has("redirect_target_id"):
		return str(action.get("redirect_target_id", ""))
	if action.has("redirectTargetId"):
		return str(action.get("redirectTargetId", ""))
	if action.has("target_id"):
		return str(action.get("target_id", ""))
	if action.has("targetId"):
		return str(action.get("targetId", ""))
	return ""


static func gun_shoot_target_id(room: Dictionary, player_id: String, requested_target_id: String) -> String:
	if requested_target_id != "":
		return requested_target_id

	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	return str(player.get("gun_aim_target_id", ""))


static func player_box_state(room: Dictionary, player_id: String) -> String:
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	return str(player.get("box_state", ActionTypesScript.BOX_NONE))


static func valid_cannon_target_ids(room: Dictionary, player_id: String, owner) -> Array[String]:
	var valid_targets: Array[String] = []
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	for target_id_value in player.get("cannon_aim_target_ids", []):
		var target_id := str(target_id_value)
		var target_player: Dictionary = players.get(target_id, {})
		if target_player.is_empty() or not target_player.get("alive", false):
			continue
		if owner.get_relation_from_self(room, player_id, target_id) == ActionTypesScript.RELATION_DIFFERENT_LAYER:
			continue
		valid_targets.append(target_id)
	return valid_targets


static func aiming_player_ids(room: Dictionary, target_player_id: String) -> Array[String]:
	var aiming_ids: Array[String] = []
	var players: Dictionary = room.get("players", {})
	for player_id in room.get("player_order", []):
		var player: Dictionary = players.get(player_id, {})
		if player.get("alive", false) and player.get("gun_aim_target_id", "") == target_player_id:
			aiming_ids.append(player_id)
		elif player.get("alive", false) and player.get("cannon_aim_target_ids", []).has(target_player_id):
			aiming_ids.append(player_id)
	return aiming_ids


static func counter_aim_redirect_candidate_ids(room: Dictionary, counter_player_id: String, aiming_player_id: String) -> Array[String]:
	var candidate_ids: Array[String] = []
	var players: Dictionary = room.get("players", {})
	for player_id_value in room.get("player_order", []):
		var target_id := str(player_id_value)
		if target_id == counter_player_id or target_id == aiming_player_id:
			continue

		var target_player: Dictionary = players.get(target_id, {})
		if target_player.get("alive", false):
			candidate_ids.append(target_id)
	return candidate_ids


static func is_attack_action(action_type: String) -> bool:
	return [
		ActionTypesScript.ACTION_KNIFE_ATTACK,
		ActionTypesScript.ACTION_GUN_SHOOT,
		ActionTypesScript.ACTION_SHOVEL_ATTACK,
		ActionTypesScript.ACTION_BOX_VACUUM,
		ActionTypesScript.ACTION_CANNON_FIRE,
	].has(action_type)


static func _append_target_action_options(
	actions: Array,
	room: Dictionary,
	player_id: String,
	action_type: String,
	label_prefix: String,
	base_reason: String,
	owner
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
			var validation := validate_attack_action(room, player_id, target_id, action_type, owner) if is_attack_action(action_type) else validate_target_action(room, player_id, target_id, action_type, owner)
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


static func _append_cannon_aim_action_options(actions: Array, room: Dictionary, player_id: String, base_reason: String, owner) -> void:
	var enabled := false
	var reason := base_reason
	var selectable_target_ids := _cannon_aim_selectable_target_ids(room, player_id, owner)
	if reason == "":
		enabled = not selectable_target_ids.is_empty()
		reason = "" if enabled else "没有可瞄准目标"

	actions.append(_make_action_option(
		ActionTypesScript.ACTION_CANNON_AIM,
		"大炮瞄准",
		enabled,
		reason,
		{
			"selection_mode": "two_step",
			"candidate_ids": selectable_target_ids,
		},
		true
	))


static func _cannon_aim_selectable_target_ids(room: Dictionary, player_id: String, owner) -> Array[String]:
	var selectable_target_ids: Array[String] = []
	for target_id_value in room.get("player_order", []):
		var target_id := str(target_id_value)
		if target_id == player_id:
			continue
		if validate_cannon_aim(room, player_id, [target_id], owner).get("ok", false):
			selectable_target_ids.append(target_id)
	return selectable_target_ids


static func _make_escape_aim_action_option(room: Dictionary, player_id: String, base_reason: String) -> Dictionary:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := validate_escape_aim(room, player_id)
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


static func _make_escape_box_action_option(room: Dictionary, player_id: String, base_reason: String) -> Dictionary:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := validate_escape_box(room, player_id)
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


static func _make_unlock_box_action_option(room: Dictionary, player_id: String, base_reason: String) -> Dictionary:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := validate_unlock_box(room, player_id)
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


static func _append_cannon_fire_action_options(actions: Array, room: Dictionary, player_id: String, base_reason: String, owner) -> void:
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	var aimed_target_ids: Array = player.get("cannon_aim_target_ids", [])
	if not aimed_target_ids.is_empty():
		actions.append(_make_cannon_fire_action_option(room, player_id, "", "大炮开炮", base_reason, owner))
		return

	var added_direct_option := false
	for target_id_value in room.get("player_order", []):
		var target_id := str(target_id_value)
		if target_id == player_id:
			continue
		actions.append(_make_cannon_fire_action_option(
			room,
			player_id,
			target_id,
			"大炮直射 %s" % _player_name(room, target_id),
			base_reason,
			owner
		))
		added_direct_option = true

	if not added_direct_option:
		actions.append(_make_cannon_fire_action_option(room, player_id, "", "大炮开炮", base_reason, owner))


static func _make_cannon_fire_action_option(room: Dictionary, player_id: String, target_id: String, label: String, base_reason: String, owner) -> Dictionary:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := validate_cannon_fire(room, player_id, target_id, owner)
		enabled = bool(validation.get("ok", false))
		reason = str(validation.get("reason", ""))

	var payload := {}
	if target_id != "":
		payload["target_id"] = target_id

	return _make_action_option(
		ActionTypesScript.ACTION_CANNON_FIRE,
		label,
		enabled,
		reason,
		payload,
		target_id != ""
	)


static func _make_pick_special_item_action_option(room: Dictionary, player_id: String, config: Dictionary, base_reason: String, owner) -> Dictionary:
	var active_item_type: String = owner._active_special_item_type(room)
	var label := "获取特殊道具"
	var payload := {}
	if active_item_type != "":
		label = "获取%s" % owner._special_item_label(active_item_type)
		payload["item_type"] = active_item_type

	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := validate_pick_special_item(room, player_id, {"type": ActionTypesScript.ACTION_PICK_SPECIAL_ITEM, "payload": payload}, config, owner)
		enabled = bool(validation.get("ok", false))
		reason = str(validation.get("reason", ""))

	return _make_action_option(
		ActionTypesScript.ACTION_PICK_SPECIAL_ITEM,
		label,
		enabled,
		reason,
		payload,
		false
	)


static func _append_use_counter_aim_action_options(actions: Array, room: Dictionary, player_id: String, base_reason: String, owner) -> void:
	if base_reason != "":
		actions.append(_make_action_option(
			ActionTypesScript.ACTION_USE_COUNTER_AIM,
			"使用反制瞄准",
			false,
			base_reason,
			{},
			false
		))
		return

	var aiming_ids := aiming_player_ids(room, player_id)
	if owner._special_item_count(room, player_id, ActionTypesScript.SPECIAL_COUNTER_AIM) <= 0 or aiming_ids.is_empty():
		var validation := validate_use_counter_aim(room, player_id, {"type": ActionTypesScript.ACTION_USE_COUNTER_AIM, "payload": {}}, owner)
		actions.append(_make_action_option(
			ActionTypesScript.ACTION_USE_COUNTER_AIM,
			"使用反制瞄准",
			false,
			str(validation.get("reason", "")),
			{},
			false
		))
		return

	for aiming_player_id in aiming_ids:
		var redirect_target_ids := counter_aim_redirect_candidate_ids(room, player_id, aiming_player_id)
		for redirect_target_id in redirect_target_ids:
			var redirect_payload := {
				"aiming_player_id": aiming_player_id,
				"redirect_target_id": redirect_target_id,
			}
			var redirect_validation := validate_use_counter_aim(room, player_id, {
				"type": ActionTypesScript.ACTION_USE_COUNTER_AIM,
				"payload": redirect_payload,
			}, owner)
			actions.append(_make_action_option(
				ActionTypesScript.ACTION_USE_COUNTER_AIM,
				"让%s瞄准%s" % [_player_name(room, aiming_player_id), _player_name(room, redirect_target_id)],
				bool(redirect_validation.get("ok", false)),
				str(redirect_validation.get("reason", "")),
				redirect_payload,
				false
			))

		var pass_payload := {
			"aiming_player_id": aiming_player_id,
			"redirect_target_id": "",
		}
		var pass_validation := validate_use_counter_aim(room, player_id, {
			"type": ActionTypesScript.ACTION_USE_COUNTER_AIM,
			"payload": pass_payload,
		}, owner)
		actions.append(_make_action_option(
			ActionTypesScript.ACTION_USE_COUNTER_AIM,
			"让%s放弃瞄准" % _player_name(room, aiming_player_id),
			bool(pass_validation.get("ok", false)),
			str(pass_validation.get("reason", "")),
			pass_payload,
			false
		))


static func _make_use_temporary_protection_action_option(room: Dictionary, player_id: String, base_reason: String, owner) -> Dictionary:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := validate_use_temporary_protection(room, player_id, owner)
		enabled = bool(validation.get("ok", false))
		reason = str(validation.get("reason", ""))

	return _make_action_option(
		ActionTypesScript.ACTION_USE_TEMPORARY_PROTECTION,
		"使用临时保护",
		enabled,
		reason,
		{},
		false
	)


static func _make_use_force_layer_swap_action_option(room: Dictionary, player_id: String, base_reason: String, owner) -> Dictionary:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := validate_use_force_layer_swap(room, player_id, owner)
		enabled = bool(validation.get("ok", false))
		reason = str(validation.get("reason", ""))

	return _make_action_option(
		ActionTypesScript.ACTION_USE_FORCE_LAYER_SWAP,
		"使用强制换层",
		enabled,
		reason,
		{},
		false
	)


static func _make_dig_action_option(room: Dictionary, player_id: String, base_reason: String) -> Dictionary:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := validate_dig_action(room, player_id)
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


static func _make_buy_action_option(
	room: Dictionary,
	player_id: String,
	config: Dictionary,
	item: String,
	base_reason: String
) -> Dictionary:
	var enabled := false
	var reason := base_reason
	if reason == "":
		var validation := PurchaseValidatorScript.validate_buy_item(room, player_id, item, config)
		enabled = bool(validation.get("ok", false))
		reason = str(validation.get("reason", ""))

	return _make_action_option(
		ActionTypesScript.ACTION_BUY,
		"购买%s（%d 金）" % [PurchaseValidatorScript.item_label(item), PurchaseValidatorScript.item_price(config, item)],
		enabled,
		reason,
		{"item": item},
		false
	)


static func _make_action_option(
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


static func _player_name(room: Dictionary, player_id: String) -> String:
	var players: Dictionary = room.get("players", {})
	var player: Dictionary = players.get(player_id, {})
	return player.get("name", player_id)


static func _validation(ok: bool, reason: String = "") -> Dictionary:
	return {
		"ok": ok,
		"reason": reason,
	}
