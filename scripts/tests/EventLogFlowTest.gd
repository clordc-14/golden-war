extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const EventLoggerScript := preload("res://scripts/core/EventLogger.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")


func _init() -> void:
	var failed := false
	failed = not _test_event_history_keeps_full_replay_log() or failed
	failed = not _test_defense_log_records_remaining_counts() or failed
	failed = not _test_box_state_logs_are_replayable() or failed
	failed = not _test_attack_conflict_log_records_choices() or failed
	failed = not _test_reselect_log_records_reason() or failed

	if failed:
		print("Event log flow tests failed.")
		quit(1)
	else:
		print("Event log flow tests passed.")
		quit(0)


func _test_event_history_keeps_full_replay_log() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	for index in range(95):
		state.add_event(room, "复盘日志 %d" % index)

	var visible_events: Array = room.get("events", [])
	var history_events: Array = room.get("event_history", [])
	var newest_event: Dictionary = history_events[-1]
	return (
		_expect(visible_events.size() == 80, "visible log keeps latest 80 entries")
		and _expect(history_events.size() > visible_events.size(), "history log keeps full replay entries")
		and _expect(typeof(history_events[-1]) == TYPE_DICTIONARY, "event history stores structured event records")
		and _expect(int(newest_event.get("schema_version", 0)) == EventLoggerScript.EVENT_SCHEMA_VERSION, "event record keeps schema version")
		and _expect(newest_event.get("category", "") == EventLoggerScript.DEFAULT_CATEGORY, "event record keeps category")
		and _expect(newest_event.has("round"), "event record keeps round number")
		and _expect(newest_event.has("phase"), "event record keeps phase")
		and _expect(newest_event.has("message"), "event record keeps message")
		and _expect(newest_event.has("text"), "event record keeps display text")
		and _expect(_events_contain(history_events, "复盘日志 0"), "history keeps earliest replay entry")
		and _expect(_events_contain(history_events, "复盘日志 94"), "history keeps newest replay entry")
		and _expect(not _events_contain(visible_events, "复盘日志 0"), "visible log still drops old entries")
	)


func _test_defense_log_records_remaining_counts() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["shield"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	_give_turn(room, ["P1"])

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, {})

	var log_text := _event_text(room)
	return (
		_expect(log_text.contains("盾牌抵挡了攻击"), "defense log names shield block")
		and _expect(log_text.contains("剩余 0 个盾牌"), "defense log records remaining shield count")
		and _expect(log_text.contains("开始结算，目标：玩家 2"), "attack resolution log names target")
	)


func _test_box_state_logs_are_replayable() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["players"]["P1"]["inventory"]["box"] = 1
	room["players"]["P2"]["money"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)

	_give_turn(room, ["P1"])
	state.submit_action(room, "P1", {"type": ActionTypesScript.ACTION_BOX_STUFF, "payload": {"target_id": "P2"}}, {})
	_give_turn(room, ["P1"])
	state.submit_action(room, "P1", {"type": ActionTypesScript.ACTION_BOX_LOCK, "payload": {"target_id": "P2"}}, {})
	_give_turn(room, ["P2"])
	state.submit_action(room, "P2", {"type": ActionTypesScript.ACTION_BUY, "payload": {"item": ActionTypesScript.ITEM_KEY}}, {})
	_give_turn(room, ["P2"])
	state.submit_action(room, "P2", {"type": ActionTypesScript.ACTION_UNLOCK_BOX, "payload": {}}, {})
	_give_turn(room, ["P2"])
	state.submit_action(room, "P2", {"type": ActionTypesScript.ACTION_ESCAPE_BOX, "payload": {}}, {})

	var log_text := _event_text(room)
	return (
		_expect(log_text.contains("箱子状态：被塞入箱子，玩家 1 控制"), "box log records stuffed state")
		and _expect(log_text.contains("箱子状态：已上锁，玩家 1 控制"), "box log records locked state")
		and _expect(log_text.contains("钥匙不消耗"), "box log records key rule")
		and _expect(log_text.contains("箱子状态：未处于箱子流程，无控制者"), "box log records escape state")
	)


func _test_attack_conflict_log_records_choices() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["players"]["P1"]["inventory"]["knife"] = 1
	room["players"]["P2"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	_give_turn(room, ["P1", "P2"])

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2", "conflict_choice": ActionTypesScript.RPS_ROCK},
	}, {})
	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P1", "conflict_choice": ActionTypesScript.RPS_SCISSORS},
	}, {})

	var log_text := _event_text(room)
	return (
		_expect(log_text.contains("冲突选择：玩家 1=石头，玩家 2=剪刀"), "conflict log records both choices")
		and _expect(log_text.contains("优先结算攻击"), "conflict log records priority resolution")
		and _expect(log_text.contains("取消原因：攻击冲突中后手攻击者已不再存活"), "conflict log records cancellation reason")
	)


func _test_reselect_log_records_reason() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	room["players"]["P1"]["inventory"]["knife"] = 1
	state.set_pair_distance(room, "P1", "P2", ActionTypesScript.DISTANCE_NEAR)
	_give_turn(room, ["P1", "P2"])

	state.submit_action(room, "P1", {
		"type": ActionTypesScript.ACTION_KNIFE_ATTACK,
		"payload": {"target_id": "P2"},
	}, {})
	state.submit_action(room, "P2", {
		"type": ActionTypesScript.ACTION_MOVE_AWAY,
		"payload": {"target_id": "P1"},
	}, {})

	var log_text := _event_text(room)
	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_ACTION_SELECT, "reselect returns to action select")
		and _expect(log_text.contains("需要重新选择本回合行动"), "reselect log explains required action")
		and _expect(log_text.contains("原因：玩家 1 的小刀攻击失效：目标没有靠近"), "reselect log records invalidation reason")
	)


func _give_turn(room: Dictionary, action_player_queue: Array[String]) -> void:
	room["round"] = max(1, int(room.get("round", 0)))
	room["phase"] = ActionTypesScript.PHASE_ACTION_SELECT
	room["current_player_id"] = action_player_queue[0] if not action_player_queue.is_empty() else ""
	room["action_player_queue"] = action_player_queue.duplicate()
	room["pending_actions"] = {}


func _events_contain(events: Array, text: String) -> bool:
	var state := GameStateScript.new()
	for event_value in events:
		if state.event_text(event_value).contains(text):
			return true
	return false


func _event_text(room: Dictionary) -> String:
	var state := GameStateScript.new()
	var text := ""
	for event_value in room.get("event_history", room.get("events", [])):
		if text != "":
			text += "\n"
		text += state.event_text(event_value)
	return text


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
