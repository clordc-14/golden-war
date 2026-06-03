extends RefCounted
class_name RoundManager

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")

var owner


func _init(state_owner) -> void:
	owner = state_owner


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

	owner._finish_special_item_round(room)
	owner._schedule_next_special_item(room)

	room["round"] = int(room.get("round", 0)) + 1
	_apply_round_start_income(room)
	room["phase"] = ActionTypesScript.PHASE_RPS_SELECT
	room["pending_rps"] = {}
	room["action_player_queue"] = []
	room["pending_actions"] = {}
	room["current_player_id"] = _first_alive_player_id(room)
	add_event(room, "进入第 %d 回合石头剪刀布阶段。" % int(room.get("round", 0)))
	owner._activate_special_item_for_current_round(room)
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


func submit_action(room: Dictionary, player_id: String, action: Dictionary, config: Dictionary = {}) -> Dictionary:
	if room.is_empty():
		return room

	var validation: Dictionary = owner.validate_action(room, player_id, action, config)
	if not validation.get("ok", false):
		add_event(room, "%s 行动无效：%s。" % [_player_name(room, player_id), validation.get("reason", "未知原因")])
		return room

	var pending_actions: Dictionary = room.get("pending_actions", {})
	pending_actions[player_id] = action.duplicate(true)
	room["pending_actions"] = pending_actions
	add_event(room, "%s 锁定行动：%s。" % [_player_name(room, player_id), owner._action_display_label(action)])

	var next_player_id := _next_pending_action_player_id(room)
	if next_player_id == "":
		resolve_actions(room, config)
	else:
		room["current_player_id"] = next_player_id

	return room


func submit_reaction_duel(room: Dictionary, player_id: String, reaction_ms: float, config: Dictionary = {}) -> Dictionary:
	if room.is_empty():
		return room

	if room.get("phase", ActionTypesScript.PHASE_SETUP) != ActionTypesScript.PHASE_REACTION_DUEL:
		add_event(room, "当前阶段不能提交牛仔对决反应。")
		return room

	var reaction_duel: Dictionary = room.get("reaction_duel", {})
	var participants: Array = reaction_duel.get("participants", [])
	if not participants.has(player_id):
		add_event(room, "%s 不在本次牛仔对决中。" % _player_name(room, player_id))
		return room

	var reaction_times: Dictionary = reaction_duel.get("reaction_times", {})
	if reaction_times.has(player_id):
		add_event(room, "%s 已提交牛仔对决反应。" % _player_name(room, player_id))
		return room

	var duel_seconds := float(reaction_duel.get("seconds", room.get("reaction_duel_seconds", 5.0)))
	var normalized_ms := _normalize_reaction_ms(reaction_ms, duel_seconds)
	reaction_times[player_id] = normalized_ms
	reaction_duel["reaction_times"] = reaction_times
	room["reaction_duel"] = reaction_duel

	add_event(room, "%s 牛仔对决反应：%s。" % [
		_player_name(room, player_id),
		_reaction_time_label(normalized_ms, duel_seconds),
	])

	var next_player_id := _next_pending_reaction_player_id(room)
	if next_player_id == "":
		resolve_actions(room, config)
	else:
		room["current_player_id"] = next_player_id

	return room


func resolve_actions(room: Dictionary, config: Dictionary = {}) -> Dictionary:
	if room.is_empty():
		return room

	var continuing_reaction_duel: bool = room.get("phase", "") == ActionTypesScript.PHASE_REACTION_DUEL
	if not continuing_reaction_duel:
		room["phase"] = ActionTypesScript.PHASE_ACTION_RESOLVE
	var pending_actions: Dictionary = room.get("pending_actions", {})
	var action_player_queue: Array = room.get("action_player_queue", [])
	var players: Dictionary = room.get("players", {})

	if not continuing_reaction_duel:
		for player_id in _action_player_ids_by_priority(action_player_queue, pending_actions):
			var player: Dictionary = players.get(player_id, {})
			if not player.get("alive", false):
				continue

			var action: Dictionary = pending_actions.get(player_id, {
				"type": ActionTypesScript.ACTION_PASS,
				"payload": {},
			})
			if owner._is_attack_action(str(action.get("type", ""))):
				continue
			owner.apply_action(room, player_id, action, config)

	var needs_reselect: bool = owner._resolve_attack_actions(room, action_player_queue, pending_actions)
	if needs_reselect:
		return room

	room["pending_actions"] = {}
	room["action_player_queue"] = []
	check_victory(room)
	if room.get("phase", "") != ActionTypesScript.PHASE_GAME_OVER:
		start_next_round(room)
	return room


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


func winning_rps_choice(left_choice: String, right_choice: String) -> String:
	return _winning_rps_choice(left_choice, right_choice)


func rps_choice_label(choice: String) -> String:
	return _rps_choice_label(choice)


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


func _next_pending_reaction_player_id(room: Dictionary) -> String:
	var reaction_duel: Dictionary = room.get("reaction_duel", {})
	var reaction_times: Dictionary = reaction_duel.get("reaction_times", {})
	for player_id_value in reaction_duel.get("participants", []):
		var player_id := str(player_id_value)
		if not reaction_times.has(player_id):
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
		ActionTypesScript.ACTION_ESCAPE_AIM, ActionTypesScript.ACTION_ESCAPE_BOX, ActionTypesScript.ACTION_UNLOCK_BOX, ActionTypesScript.ACTION_MOVE_AWAY, ActionTypesScript.ACTION_DIG, ActionTypesScript.ACTION_PICK_SPECIAL_ITEM, ActionTypesScript.ACTION_USE_COUNTER_AIM, ActionTypesScript.ACTION_USE_TEMPORARY_PROTECTION, ActionTypesScript.ACTION_USE_FORCE_LAYER_SWAP:
			return 0
		ActionTypesScript.ACTION_EARN, ActionTypesScript.ACTION_BUY:
			return 1
		ActionTypesScript.ACTION_APPROACH, ActionTypesScript.ACTION_KNIFE_APPROACH, ActionTypesScript.ACTION_GUN_AIM, ActionTypesScript.ACTION_SHOVEL_APPROACH, ActionTypesScript.ACTION_BOX_STUFF, ActionTypesScript.ACTION_BOX_LOCK, ActionTypesScript.ACTION_CANNON_AIM:
			return 2
		ActionTypesScript.ACTION_KNIFE_ATTACK, ActionTypesScript.ACTION_GUN_SHOOT, ActionTypesScript.ACTION_SHOVEL_ATTACK, ActionTypesScript.ACTION_BOX_VACUUM, ActionTypesScript.ACTION_CANNON_FIRE:
			return 3
		_:
			return 3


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


func _normalize_reaction_ms(reaction_ms: float, duel_seconds: float) -> int:
	var max_ms := int(round(max(0.1, duel_seconds) * 1000.0))
	if reaction_ms < 0.0:
		return max_ms

	var normalized_ms := int(round(reaction_ms))
	if normalized_ms < 0:
		return 0
	if normalized_ms > max_ms:
		return max_ms
	return normalized_ms


func _reaction_time_label(reaction_ms: int, duel_seconds: float) -> String:
	var max_ms := int(round(max(0.1, duel_seconds) * 1000.0))
	if reaction_ms >= max_ms:
		return "未点击/超时（%d ms）" % reaction_ms
	return "%d ms" % reaction_ms


func add_event(room: Dictionary, message: String) -> void:
	owner.add_event(room, message)


func _player_name(room: Dictionary, player_id: String) -> String:
	return owner._player_name(room, player_id)


func _player_name_list(room: Dictionary, player_ids: Array[String]) -> String:
	return owner._player_name_list(room, player_ids)


func _join_strings(values: Array[String], separator: String) -> String:
	var text := ""
	for index in range(values.size()):
		if index > 0:
			text += separator
		text += values[index]
	return text
