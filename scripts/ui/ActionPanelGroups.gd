extends RefCounted

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")

const ACTION_CATEGORY_ECONOMY := "economy"
const ACTION_CATEGORY_MOVEMENT := "movement"
const ACTION_CATEGORY_SPECIAL := "special"
const ACTION_CATEGORY_AIM := "aim"
const ACTION_CATEGORY_ATTACK := "attack"
const ACTION_CATEGORY_CONTROL := "control"
const ACTION_CATEGORY_DEFENSE := "defense"
const ACTION_CATEGORY_ORDER := [
	"economy",
	"movement",
	"special",
	"aim",
	"attack",
	"control",
	"defense",
]


func get_category_order() -> Array:
	return ACTION_CATEGORY_ORDER.duplicate()


func group_options_by_category(available_actions: Array) -> Dictionary:
	var grouped_options := {}
	for category in ACTION_CATEGORY_ORDER:
		grouped_options[category] = []

	for option_value in available_actions:
		var option: Dictionary = option_value
		var category := action_category(option)
		if not grouped_options.has(category):
			grouped_options[category] = []
		var category_options: Array = grouped_options.get(category, [])
		category_options.append(option)
		grouped_options[category] = category_options

	return grouped_options


func action_category(option: Dictionary) -> String:
	var action_type := str(option.get("type", ""))
	if action_type == ActionTypesScript.ACTION_EARN or action_type == ActionTypesScript.ACTION_BUY:
		return ACTION_CATEGORY_ECONOMY
	if action_type == ActionTypesScript.ACTION_DIG or action_type == ActionTypesScript.ACTION_APPROACH or action_type == ActionTypesScript.ACTION_MOVE_AWAY or action_type == ActionTypesScript.ACTION_KNIFE_APPROACH or action_type == ActionTypesScript.ACTION_SHOVEL_APPROACH:
		return ACTION_CATEGORY_MOVEMENT
	if action_type == ActionTypesScript.ACTION_PICK_SPECIAL_ITEM or action_type == ActionTypesScript.ACTION_USE_COUNTER_AIM or action_type == ActionTypesScript.ACTION_USE_TEMPORARY_PROTECTION or action_type == ActionTypesScript.ACTION_USE_FORCE_LAYER_SWAP:
		return ACTION_CATEGORY_SPECIAL
	if action_type == ActionTypesScript.ACTION_GUN_AIM or action_type == ActionTypesScript.ACTION_CANNON_AIM:
		return ACTION_CATEGORY_AIM
	if action_type == ActionTypesScript.ACTION_KNIFE_ATTACK or action_type == ActionTypesScript.ACTION_GUN_SHOOT or action_type == ActionTypesScript.ACTION_SHOVEL_ATTACK or action_type == ActionTypesScript.ACTION_CANNON_FIRE:
		return ACTION_CATEGORY_ATTACK
	if action_type == ActionTypesScript.ACTION_BOX_STUFF or action_type == ActionTypesScript.ACTION_BOX_LOCK or action_type == ActionTypesScript.ACTION_BOX_VACUUM:
		return ACTION_CATEGORY_CONTROL
	if action_type == ActionTypesScript.ACTION_ESCAPE_AIM or action_type == ActionTypesScript.ACTION_ESCAPE_BOX or action_type == ActionTypesScript.ACTION_UNLOCK_BOX or action_type == ActionTypesScript.ACTION_PASS:
		return ACTION_CATEGORY_DEFENSE
	return ACTION_CATEGORY_CONTROL


func category_label(category: String) -> String:
	if category == ACTION_CATEGORY_ECONOMY:
		return "经济"
	if category == ACTION_CATEGORY_MOVEMENT:
		return "移动"
	if category == ACTION_CATEGORY_SPECIAL:
		return "特殊"
	if category == ACTION_CATEGORY_AIM:
		return "瞄准"
	if category == ACTION_CATEGORY_ATTACK:
		return "攻击"
	if category == ACTION_CATEGORY_CONTROL:
		return "控制"
	if category == ACTION_CATEGORY_DEFENSE:
		return "防御"
	return "其他"


func count_enabled_actions(options: Array) -> int:
	var count := 0
	for option_value in options:
		var option: Dictionary = option_value
		if bool(option.get("enabled", false)):
			count += 1
	return count


func order_options(options: Array) -> Array:
	var ordered_options: Array = []
	for option_value in options:
		var option: Dictionary = option_value
		if bool(option.get("enabled", false)):
			ordered_options.append(option)
	for option_value in options:
		var option: Dictionary = option_value
		if not bool(option.get("enabled", false)):
			ordered_options.append(option)
	return ordered_options
