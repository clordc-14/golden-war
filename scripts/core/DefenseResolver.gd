extends RefCounted
class_name DefenseResolver

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")

var owner


func _init(state_owner) -> void:
	owner = state_owner


func attack_source_label(action_type: String) -> String:
	return _attack_source_label(action_type)


func attack_can_use_shield(action_type: String) -> bool:
	return _attack_can_use_shield(action_type)


func attack_can_use_substitute(action_type: String) -> bool:
	return _attack_can_use_substitute(action_type)

func resolve_damage(room: Dictionary, attacker_id: String, target_id: String, attack_type: String) -> Dictionary:
	var players: Dictionary = room.get("players", {})
	if not players.has(target_id):
		return _validation(false, "未知目标")

	var target_player: Dictionary = players[target_id]
	if not target_player.get("alive", false):
		return _validation(false, "目标已淘汰")

	var inventory: Dictionary = target_player.get("inventory", {})
	if _attack_can_use_shield(attack_type) and int(target_player.get("temporary_protection_rounds", 0)) > 0 and int(target_player.get("temporary_protection_blocks", 0)) > 0:
		target_player["temporary_protection_blocks"] = 0
		target_player["temporary_protection_rounds"] = 0
		add_event(room, "%s 使用%s攻击 %s，%s 的临时保护抵挡了本次伤害并消失。" % [
			_player_name(room, attacker_id),
			_attack_source_label(attack_type),
			_player_name(room, target_id),
			_player_name(room, target_id),
		])
		return {
			"ok": true,
			"blocked": true,
			"reason": "",
		}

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
func add_event(room: Dictionary, message: String) -> void:
	owner.add_event(room, message)


func _player_name(room: Dictionary, player_id: String) -> String:
	return owner._player_name(room, player_id)


func _box_status_text(room: Dictionary, player_id: String) -> String:
	return owner._box_status_text(room, player_id)


func _clear_eliminated_player_relations(room: Dictionary, player_id: String) -> void:
	owner._clear_eliminated_player_relations(room, player_id)


func _validation(ok: bool, reason: String = "") -> Dictionary:
	return owner._validation(ok, reason)
