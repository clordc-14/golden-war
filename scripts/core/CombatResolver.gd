extends RefCounted
class_name CombatResolver

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const DefenseResolverScript := preload("res://scripts/core/DefenseResolver.gd")

const ATTACK_CONFLICT_MODE_RPS := "RPS"
const ATTACK_CONFLICT_MODE_REACTION_DUEL := "REACTION_DUEL"

var owner


func _init(state_owner) -> void:
	owner = state_owner


func apply_attack_action(room: Dictionary, player_id: String, action: Dictionary, action_type: String) -> Dictionary:
	return _apply_attack_action(room, player_id, action, action_type)


func resolve_attack_actions(room: Dictionary, action_player_queue: Array, pending_actions: Dictionary) -> bool:
	return _resolve_attack_actions(room, action_player_queue, pending_actions)


func is_attack_action(action_type: String) -> bool:
	return _is_attack_action(action_type)


func attack_action_label(action_type: String) -> String:
	return _attack_action_label(action_type)


func attack_threat_rank(action_type: String) -> int:
	return _attack_threat_rank(action_type)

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
	if _attack_conflict_mode(room) == ATTACK_CONFLICT_MODE_REACTION_DUEL:
		var duel_attacks := _reaction_duel_attacks(prepared_attacks)
		if not duel_attacks.is_empty():
			if not _has_reaction_times_for_attacks(room, duel_attacks):
				_start_reaction_duel(room, duel_attacks)
				return true

			_resolve_reaction_duel_attacks(room, duel_attacks)
			for duel_attack in duel_attacks:
				handled_attackers[str(duel_attack.get("attacker_id", ""))] = true
			_clear_reaction_duel(room)
	else:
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
	var is_direct_cannon_fire := false
	if action_type == ActionTypesScript.ACTION_CANNON_FIRE:
		is_direct_cannon_fire = requested_target_id != ""
		if is_direct_cannon_fire:
			target_ids.append(requested_target_id)
		else:
			target_ids = _valid_cannon_target_ids(room, player_id)
		target_id = requested_target_id if is_direct_cannon_fire else (target_ids[0] if not target_ids.is_empty() else "")
	else:
		target_ids.append(target_id)
	var validation := _validate_cannon_fire(room, player_id, requested_target_id) if action_type == ActionTypesScript.ACTION_CANNON_FIRE else _validate_attack_action(room, player_id, target_id, action_type)
	if not validation.get("ok", false):
		return {
			"ok": false,
			"reason": validation.get("reason", "未知原因"),
			"attacker_id": player_id,
			"target_id": target_id,
			"target_ids": target_ids,
			"attack_type": action_type,
			"conflict_choice": _action_conflict_choice(action),
			"has_reaction_ms": _action_has_reaction_ms(action),
			"reaction_ms": _action_reaction_ms(action),
			"cannon_direct_fire": is_direct_cannon_fire,
		}

	return {
		"ok": true,
		"reason": "",
		"attacker_id": player_id,
		"target_id": target_id,
		"target_ids": target_ids,
		"attack_type": action_type,
		"conflict_choice": _action_conflict_choice(action),
		"has_reaction_ms": _action_has_reaction_ms(action),
		"reaction_ms": _action_reaction_ms(action),
		"cannon_direct_fire": is_direct_cannon_fire,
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
		var valid_targets := _current_cannon_fire_target_ids(room, prepared_attack)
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
		var target_id := _prepared_primary_target_id(prepared_attack) if bool(prepared_attack.get("cannon_direct_fire", false)) else ""
		return _validate_cannon_fire(room, attacker_id, target_id)
	return _validate_attack_action(room, attacker_id, _prepared_primary_target_id(prepared_attack), attack_type)

func _current_cannon_fire_target_ids(room: Dictionary, prepared_attack: Dictionary) -> Array[String]:
	var attacker_id := str(prepared_attack.get("attacker_id", ""))
	if bool(prepared_attack.get("cannon_direct_fire", false)):
		var target_id := _prepared_primary_target_id(prepared_attack)
		if _validate_cannon_direct_fire(room, attacker_id, target_id).get("ok", false):
			var direct_targets: Array[String] = []
			direct_targets.append(target_id)
			return direct_targets
		return []
	return _valid_cannon_target_ids(room, attacker_id)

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


func _reaction_duel_attacks(prepared_attacks: Array[Dictionary]) -> Array[Dictionary]:
	var target_by_attacker := {}
	for prepared_attack in prepared_attacks:
		var attacker_id := str(prepared_attack.get("attacker_id", ""))
		var target_id := _prepared_primary_target_id(prepared_attack)
		if attacker_id == "" or target_id == "":
			continue
		target_by_attacker[attacker_id] = target_id

	var duel_attacker_ids := {}
	for attacker_id_value in target_by_attacker.keys():
		var path: Array[String] = []
		var seen := {}
		var current_id := str(attacker_id_value)
		while target_by_attacker.has(current_id):
			if seen.has(current_id):
				var cycle_start := int(seen[current_id])
				if path.size() - cycle_start > 1:
					for index in range(cycle_start, path.size()):
						duel_attacker_ids[path[index]] = true
				break

			seen[current_id] = path.size()
			path.append(current_id)
			current_id = str(target_by_attacker[current_id])

	var duel_attacks: Array[Dictionary] = []
	for prepared_attack in prepared_attacks:
		if duel_attacker_ids.has(str(prepared_attack.get("attacker_id", ""))):
			duel_attacks.append(prepared_attack)
	return duel_attacks


func _has_reaction_times_for_attacks(room: Dictionary, prepared_attacks: Array[Dictionary]) -> bool:
	for prepared_attack in prepared_attacks:
		if _reaction_ms_for_attack(room, prepared_attack) < 0:
			return false
	return true


func _start_reaction_duel(room: Dictionary, prepared_attacks: Array[Dictionary]) -> void:
	var previous_duel: Dictionary = room.get("reaction_duel", {})
	var previous_times: Dictionary = previous_duel.get("reaction_times", {})
	var previous_signature := str(previous_duel.get("signature", ""))
	var participants := _reaction_duel_participants(prepared_attacks)
	var signature := _join_strings(participants, "|")
	var duel_seconds := float(room.get("reaction_duel_seconds", 5.0))
	var reaction_times := {}
	for player_id_value in previous_times.keys():
		var player_id := str(player_id_value)
		if participants.has(player_id):
			reaction_times[player_id] = int(previous_times[player_id_value])
	for prepared_attack in prepared_attacks:
		var attacker_id := str(prepared_attack.get("attacker_id", ""))
		if not reaction_times.has(attacker_id) and bool(prepared_attack.get("has_reaction_ms", false)):
			reaction_times[attacker_id] = _clamp_reaction_ms(room, float(prepared_attack.get("reaction_ms", -1.0)))

	room["phase"] = ActionTypesScript.PHASE_REACTION_DUEL
	room["current_player_id"] = _first_missing_reaction_participant(participants, reaction_times)
	room["reaction_duel"] = {
		"participants": participants,
		"entries": _reaction_duel_entries(prepared_attacks),
		"reaction_times": reaction_times,
		"seconds": duel_seconds,
		"signature": signature,
	}

	if previous_signature != signature:
		add_event(room, "牛仔对决开始：%s 进入 %.1f 秒反应窗口。" % [
			_reaction_duel_entry_summary(room, prepared_attacks),
			duel_seconds,
		])


func _reaction_duel_participants(prepared_attacks: Array[Dictionary]) -> Array[String]:
	var participants: Array[String] = []
	for prepared_attack in prepared_attacks:
		var attacker_id := str(prepared_attack.get("attacker_id", ""))
		if attacker_id != "" and not participants.has(attacker_id):
			participants.append(attacker_id)
	return participants


func _reaction_duel_entries(prepared_attacks: Array[Dictionary]) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for prepared_attack in prepared_attacks:
		entries.append({
			"attacker_id": str(prepared_attack.get("attacker_id", "")),
			"target_id": _prepared_primary_target_id(prepared_attack),
			"attack_type": str(prepared_attack.get("attack_type", "")),
		})
	return entries


func _first_missing_reaction_participant(participants: Array[String], reaction_times: Dictionary) -> String:
	for player_id in participants:
		if not reaction_times.has(player_id):
			return player_id
	return ""


func _resolve_reaction_duel_attacks(room: Dictionary, prepared_attacks: Array[Dictionary]) -> void:
	var ordered_attacks := prepared_attacks.duplicate()
	ordered_attacks.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		var left_ms := _reaction_ms_for_attack(room, left)
		var right_ms := _reaction_ms_for_attack(room, right)
		if left_ms == right_ms:
			return _player_order_index(room, str(left.get("attacker_id", ""))) < _player_order_index(room, str(right.get("attacker_id", "")))
		return left_ms < right_ms
	)

	add_event(room, "牛仔对决反应排序：%s。" % _reaction_duel_order_summary(room, ordered_attacks))
	var index := 0
	while index < ordered_attacks.size():
		var reaction_ms := _reaction_ms_for_attack(room, ordered_attacks[index])
		var same_point_attacks: Array[Dictionary] = []
		while index < ordered_attacks.size() and _reaction_ms_for_attack(room, ordered_attacks[index]) == reaction_ms:
			same_point_attacks.append(ordered_attacks[index])
			index += 1

		if same_point_attacks.size() > 1:
			add_event(room, "牛仔对决同一反应点 %s：%s 同时结算。" % [
				_reaction_ms_label(room, reaction_ms),
				_player_name_list(room, _reaction_duel_participants(same_point_attacks)),
			])
			_resolve_simultaneous_attack_group(room, same_point_attacks)
		else:
			_resolve_single_reaction_attack(room, same_point_attacks[0])


func _resolve_single_reaction_attack(room: Dictionary, prepared_attack: Dictionary) -> void:
	var players: Dictionary = room.get("players", {})
	var attacker_id := str(prepared_attack.get("attacker_id", ""))
	var attack_type := str(prepared_attack.get("attack_type", ""))
	var attacker: Dictionary = players.get(attacker_id, {})
	if not attacker.get("alive", false):
		add_event(room, "%s 已被更快的牛仔对决攻击淘汰，原%s取消且不消耗道具。" % [
			_player_name(room, attacker_id),
			_attack_action_label(attack_type),
		])
		return

	var current_validation := _validate_prepared_attack_current(room, prepared_attack)
	if not current_validation.get("ok", false):
		add_event(room, "%s 的%s取消：%s。" % [
			_player_name(room, attacker_id),
			_attack_action_label(attack_type),
			current_validation.get("reason", "目标状态已变化"),
		])
		return

	_consume_attack_cost(room, attacker_id, attack_type)
	_apply_prepared_attack_damage(room, prepared_attack)


func _resolve_simultaneous_attack_group(room: Dictionary, prepared_attacks: Array[Dictionary]) -> void:
	var players: Dictionary = room.get("players", {})
	var valid_attacks: Array[Dictionary] = []
	for prepared_attack in prepared_attacks:
		var attacker_id := str(prepared_attack.get("attacker_id", ""))
		var attack_type := str(prepared_attack.get("attack_type", ""))
		var attacker: Dictionary = players.get(attacker_id, {})
		if not attacker.get("alive", false):
			add_event(room, "%s 已在牛仔对决同一反应点前被淘汰，原%s取消且不消耗道具。" % [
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

		valid_attacks.append(prepared_attack)

	for prepared_attack in valid_attacks:
		_consume_attack_cost(room, str(prepared_attack.get("attacker_id", "")), str(prepared_attack.get("attack_type", "")))
	for prepared_attack in valid_attacks:
		_apply_prepared_attack_damage(room, prepared_attack)


func _clear_reaction_duel(room: Dictionary) -> void:
	room["reaction_duel"] = {}


func _reaction_ms_for_attack(room: Dictionary, prepared_attack: Dictionary) -> int:
	var attacker_id := str(prepared_attack.get("attacker_id", ""))
	var reaction_duel: Dictionary = room.get("reaction_duel", {})
	var reaction_times: Dictionary = reaction_duel.get("reaction_times", {})
	if reaction_times.has(attacker_id):
		return _clamp_reaction_ms(room, float(reaction_times[attacker_id]))
	if bool(prepared_attack.get("has_reaction_ms", false)):
		return _clamp_reaction_ms(room, float(prepared_attack.get("reaction_ms", -1.0)))
	return -1


func _clamp_reaction_ms(room: Dictionary, reaction_ms: float) -> int:
	var max_ms := int(round(max(0.1, float(room.get("reaction_duel_seconds", 5.0))) * 1000.0))
	if reaction_ms < 0.0:
		return max_ms

	var normalized_ms := int(round(reaction_ms))
	if normalized_ms < 0:
		return 0
	if normalized_ms > max_ms:
		return max_ms
	return normalized_ms


func _reaction_ms_label(room: Dictionary, reaction_ms: int) -> String:
	var max_ms := int(round(max(0.1, float(room.get("reaction_duel_seconds", 5.0))) * 1000.0))
	if reaction_ms >= max_ms:
		return "未点击/超时"
	return "%d ms" % reaction_ms


func _reaction_duel_order_summary(room: Dictionary, prepared_attacks: Array[Dictionary]) -> String:
	var parts: Array[String] = []
	for prepared_attack in prepared_attacks:
		var attacker_id := str(prepared_attack.get("attacker_id", ""))
		parts.append("%s=%s" % [
			_player_name(room, attacker_id),
			_reaction_ms_label(room, _reaction_ms_for_attack(room, prepared_attack)),
		])
	return _join_strings(parts, " -> ")


func _reaction_duel_entry_summary(room: Dictionary, prepared_attacks: Array[Dictionary]) -> String:
	var parts: Array[String] = []
	for prepared_attack in prepared_attacks:
		parts.append("%s 攻击 %s" % [
			_player_name(room, str(prepared_attack.get("attacker_id", ""))),
			_player_name(room, _prepared_primary_target_id(prepared_attack)),
		])
	return _join_strings(parts, "；")


func _player_order_index(room: Dictionary, player_id: String) -> int:
	var order: Array = room.get("player_order", [])
	var index := order.find(player_id)
	return index if index >= 0 else 9999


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
	match _attack_conflict_mode(room, left_attack, right_attack):
		ATTACK_CONFLICT_MODE_REACTION_DUEL:
			return _resolve_reaction_duel_conflict(room, left_attack, right_attack)
		_:
			return _resolve_rps_attack_conflict(room, left_attack, right_attack)

func _attack_conflict_mode(room: Dictionary, _left_attack: Dictionary = {}, _right_attack: Dictionary = {}) -> String:
	var mode := str(room.get("attack_conflict_mode", room.get("attackConflictMode", ATTACK_CONFLICT_MODE_RPS)))
	if mode == ATTACK_CONFLICT_MODE_REACTION_DUEL:
		return ATTACK_CONFLICT_MODE_REACTION_DUEL
	return ATTACK_CONFLICT_MODE_RPS

func _resolve_reaction_duel_conflict(room: Dictionary, left_attack: Dictionary, right_attack: Dictionary) -> bool:
	add_event(room, "%s 与 %s 进入反应对决，但该趣味玩法尚未启用，回退到攻击顺序石头剪刀布。" % [
		_player_name(room, str(left_attack.get("attacker_id", ""))),
		_player_name(room, str(right_attack.get("attacker_id", ""))),
	])
	return _resolve_rps_attack_conflict(room, left_attack, right_attack)

func _resolve_rps_attack_conflict(room: Dictionary, left_attack: Dictionary, right_attack: Dictionary) -> bool:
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

func _is_attack_action(action_type: String) -> bool:
	return [
		ActionTypesScript.ACTION_KNIFE_ATTACK,
		ActionTypesScript.ACTION_GUN_SHOOT,
		ActionTypesScript.ACTION_SHOVEL_ATTACK,
		ActionTypesScript.ACTION_BOX_VACUUM,
		ActionTypesScript.ACTION_CANNON_FIRE,
	].has(action_type)
func add_event(room: Dictionary, message: String) -> void:
	owner.add_event(room, message)


func resolve_damage(room: Dictionary, attacker_id: String, target_id: String, attack_type: String) -> Dictionary:
	return DefenseResolverScript.new(owner).resolve_damage(room, attacker_id, target_id, attack_type)


func _player_name(room: Dictionary, player_id: String) -> String:
	return owner._player_name(room, player_id)


func _player_name_list(room: Dictionary, player_ids: Array[String]) -> String:
	return owner._player_name_list(room, player_ids)


func _validation(ok: bool, reason: String = "") -> Dictionary:
	return owner._validation(ok, reason)


func _action_target_id(action: Dictionary) -> String:
	return owner._action_target_id(action)


func _action_conflict_choice(action: Dictionary) -> String:
	return owner._action_conflict_choice(action)


func _action_has_reaction_ms(action: Dictionary) -> bool:
	return owner._action_has_reaction_ms(action)


func _action_reaction_ms(action: Dictionary) -> float:
	return owner._action_reaction_ms(action)


func _gun_shoot_target_id(room: Dictionary, player_id: String, requested_target_id: String) -> String:
	return owner._gun_shoot_target_id(room, player_id, requested_target_id)


func _valid_cannon_target_ids(room: Dictionary, player_id: String) -> Array[String]:
	return owner._valid_cannon_target_ids(room, player_id)


func _validate_cannon_fire(room: Dictionary, player_id: String, target_id: String = "") -> Dictionary:
	return owner._validate_cannon_fire(room, player_id, target_id)


func _validate_cannon_direct_fire(room: Dictionary, player_id: String, target_id: String) -> Dictionary:
	return owner._validate_cannon_direct_fire(room, player_id, target_id)


func _validate_attack_action(room: Dictionary, player_id: String, target_id: String, action_type: String) -> Dictionary:
	return owner._validate_attack_action(room, player_id, target_id, action_type)


func _winning_rps_choice(left_choice: String, right_choice: String) -> String:
	return owner._winning_rps_choice(left_choice, right_choice)


func _rps_choice_label(choice: String) -> String:
	return owner._rps_choice_label(choice)


func _join_strings(values: Array[String], separator: String) -> String:
	return owner._join_strings(values, separator)
