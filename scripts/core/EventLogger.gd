extends RefCounted
class_name EventLogger

const EVENT_SCHEMA_VERSION := 1
const VISIBLE_EVENT_LIMIT := 80
const DEFAULT_CATEGORY := "rule"


static func initialize_room(room: Dictionary) -> void:
	if not room.has("events"):
		room["events"] = []
	if not room.has("event_history"):
		room["event_history"] = []
	room["event_schema_version"] = EVENT_SCHEMA_VERSION


static func add_event(room: Dictionary, message: String, category: String = DEFAULT_CATEGORY, details: Dictionary = {}) -> void:
	initialize_room(room)

	var event_record := make_event(room, message, category, details)
	room["event_history"].append(event_record)
	room["events"].append(event_record)

	while room["events"].size() > VISIBLE_EVENT_LIMIT:
		room["events"].pop_front()


static func make_event(room: Dictionary, message: String, category: String = DEFAULT_CATEGORY, details: Dictionary = {}) -> Dictionary:
	var round_number := int(room.get("round", 0))
	var normalized_category := DEFAULT_CATEGORY if category == "" else category
	var event_message := str(message)
	return {
		"schema_version": EVENT_SCHEMA_VERSION,
		"round": round_number,
		"phase": str(room.get("phase", "")),
		"category": normalized_category,
		"message": event_message,
		"text": format_event_text(round_number, event_message),
		"details": details.duplicate(true),
	}


static func format_event_text(round_number: int, message: String) -> String:
	return "第 %d 回合：%s" % [round_number, message]


static func event_text(event_value) -> String:
	if typeof(event_value) == TYPE_DICTIONARY:
		var event_record: Dictionary = event_value
		if event_record.has("text"):
			return str(event_record.get("text", ""))
		return format_event_text(
			int(event_record.get("round", 0)),
			str(event_record.get("message", ""))
		)
	return str(event_value)


static func event_category(event_value) -> String:
	if typeof(event_value) == TYPE_DICTIONARY:
		var event_record: Dictionary = event_value
		return str(event_record.get("category", DEFAULT_CATEGORY))
	return DEFAULT_CATEGORY
