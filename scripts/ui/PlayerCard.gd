extends PanelContainer
class_name PlayerCard

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")

var name_label: Label
var status_label: Label
var money_label: Label
var layer_label: Label
var inventory_label: Label
var special_label: Label
var aim_label: Label
var control_label: Label
var relation_label: Label
var near_label: Label


func render(player: Dictionary, relation: String, is_current: bool, aimed_by_ids: Array[String], near_player_names: Array[String] = []) -> void:
	_ensure_ui()
	_apply_style(player.get("alive", false), is_current)

	name_label.text = "%s · 座位 %d" % [player.get("name", "玩家"), int(player.get("seat_index", 0)) + 1]
	status_label.text = "状态：" + ("存活" if player.get("alive", false) else "淘汰")
	money_label.text = "金钱：%d" % int(player.get("money", 0))
	layer_label.text = "层级：" + _format_layer(player.get("layer", ActionTypesScript.LAYER_UPPER))
	inventory_label.text = _format_inventory(player.get("inventory", {}))
	special_label.text = _format_special_inventory(player)
	aim_label.text = "被瞄准：" + ("无" if aimed_by_ids.is_empty() else _join_names(aimed_by_ids))
	control_label.text = _format_control_state(player)
	relation_label.text = "与当前操作：" + _format_relation(relation)
	near_label.text = "靠近对象：" + _format_distance_state(near_player_names)


func _ensure_ui() -> void:
	if name_label != null:
		return

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	add_child(_with_margin(box, 10))

	name_label = _make_label(17)
	status_label = _make_label(14)
	money_label = _make_label(14)
	layer_label = _make_label(14)
	inventory_label = _make_label(14)
	special_label = _make_label(14)
	aim_label = _make_label(14)
	control_label = _make_label(14)
	relation_label = _make_label(14)
	near_label = _make_label(14)

	box.add_child(name_label)
	box.add_child(status_label)
	box.add_child(money_label)
	box.add_child(layer_label)
	box.add_child(inventory_label)
	box.add_child(special_label)
	box.add_child(aim_label)
	box.add_child(control_label)
	box.add_child(relation_label)
	box.add_child(near_label)


func _apply_style(alive: bool, is_current: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.155, 0.175, 0.16) if alive else Color(0.11, 0.11, 0.11)
	style.border_color = Color(0.82, 0.68, 0.34) if is_current else Color(0.32, 0.36, 0.31)
	style.set_border_width_all(2 if is_current else 1)
	style.set_corner_radius_all(8)
	add_theme_stylebox_override("panel", style)

	modulate = Color(1, 1, 1, 1) if alive else Color(0.72, 0.72, 0.72, 1)


func _format_inventory(inventory: Dictionary) -> String:
	return "道具：刀 %d｜盾 %d｜枪 %d｜弹 %d｜箱 %d｜铲 %d｜炮 %d｜炮弹 %d｜替 %d｜替盾 %d｜司 %d｜钥 %d" % [
		int(inventory.get("knife", 0)),
		int(inventory.get("shield", 0)),
		int(inventory.get("gun", 0)),
		int(inventory.get("bullets", 0)),
		int(inventory.get("box", 0)),
		int(inventory.get("shovel", 0)),
		int(inventory.get("cannon", 0)),
		int(inventory.get("cannonballs", 0)),
		int(inventory.get("substitute", 0)),
		int(inventory.get("substituteShield", 0)),
		int(inventory.get("company", 0)),
		int(inventory.get("key", 0)),
	]


func _format_special_inventory(player: Dictionary) -> String:
	var special_inventory: Dictionary = player.get("special_inventory", {})
	var protection_rounds := int(player.get("temporary_protection_rounds", 0))
	var protection_blocks := int(player.get("temporary_protection_blocks", 0))
	var protection_text := "无"
	if protection_rounds > 0 and protection_blocks > 0:
		protection_text = "%d 回合/%d 次" % [protection_rounds, protection_blocks]

	return "特殊：反瞄 %d｜保护 %d｜换层 %d｜护罩 %s" % [
		int(special_inventory.get("counterAim", 0)),
		int(special_inventory.get("temporaryProtection", 0)),
		int(special_inventory.get("forceLayerSwap", 0)),
		protection_text,
	]


func _format_layer(layer: String) -> String:
	match layer:
		ActionTypesScript.LAYER_UPPER:
			return "上层"
		ActionTypesScript.LAYER_LOWER:
			return "下层"
		_:
			return layer


func _format_relation(relation: String) -> String:
	match relation:
		ActionTypesScript.RELATION_SELF:
			return "自己"
		ActionTypesScript.DISTANCE_FAR:
			return "远离"
		ActionTypesScript.DISTANCE_NEAR:
			return "靠近"
		ActionTypesScript.RELATION_DIFFERENT_LAYER:
			return "不同层"
		_:
			return relation


func _format_control_state(player: Dictionary) -> String:
	var parts: Array[String] = []
	var box_state := str(player.get("box_state", ActionTypesScript.BOX_NONE))
	match box_state:
		ActionTypesScript.BOX_INSIDE:
			parts.append("箱子：被塞入")
		ActionTypesScript.BOX_LOCKED:
			parts.append("箱子：上锁")

	var cannon_targets: Array = player.get("cannon_aim_target_ids", [])
	if not cannon_targets.is_empty():
		parts.append("大炮瞄准：" + _join_names(cannon_targets))

	if parts.is_empty():
		return "控制状态：无"
	return "控制状态：" + _join_names(parts)


func _format_distance_state(near_player_names: Array[String]) -> String:
	if near_player_names.is_empty():
		return "远离"

	var parts: Array[String] = []
	for player_name in near_player_names:
		parts.append("和%s靠近" % player_name)
	return _join_names(parts)


func _join_names(names: Array) -> String:
	var text := ""
	for index in range(names.size()):
		if index > 0:
			text += "、"
		text += str(names[index])
	return text


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _with_margin(child: Control, margin_size: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", margin_size)
	margin.add_theme_constant_override("margin_top", margin_size)
	margin.add_theme_constant_override("margin_right", margin_size)
	margin.add_theme_constant_override("margin_bottom", margin_size)
	margin.add_child(child)
	return margin
