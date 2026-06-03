extends RefCounted
class_name GameConfig

const CONFIG_PATH := "res://data/game_config.json"

const DEFAULT_CONFIG := {
	"timers": {
		"rpsSelectSeconds": 6,
		"actionSelectSeconds": 20,
		"reactionDuelSeconds": 5,
	},
	"players": {
		"minPlayers": 2,
		"maxPlayers": 4,
	},
	"prices": {
		"knife": 1,
		"shield": 1,
		"gun": 2,
		"box": 2,
		"bullet": 1,
		"shovel": 3,
		"cannon": 5,
		"cannonball": 2,
		"substitute": 6,
		"company": 10,
		"key": 1,
		"substituteShield": 1,
	},
	"caps": {
		"knife": 1,
		"shield": 1,
		"gun": 1,
		"box": 1,
		"bullets": 3,
		"shovel": 1,
		"cannon": 1,
		"cannonballs": 1,
		"substitute": 1,
		"company": 1,
		"key": 1,
		"substituteShield": 1,
		"counterAim": 1,
		"temporaryProtection": 1,
		"forceLayerSwap": 1,
	},
	"attackConflictMode": "REACTION_DUEL",
	"specialItems": {
		"enabled": true,
		"firstSpawnAfterRounds": 5,
		"minRoundsBetweenSpawns": 3,
		"spawnChance": 0.35,
		"maxActivePerRound": 1,
		"temporaryProtectionRounds": 3,
		"rngSeed": 15015,
		"pool": [
			"COUNTER_AIM",
			"TEMPORARY_PROTECTION",
			"FORCE_LAYER_SWAP",
		],
	},
}

var used_default := false
var messages: Array[String] = []


func load_config(path: String = CONFIG_PATH) -> Dictionary:
	used_default = false
	messages.clear()

	if not FileAccess.file_exists(path):
		return _fallback("Config file not found, using built-in defaults.")

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _fallback("Config file could not be read, using built-in defaults.")

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return _fallback("Config file format is invalid, using built-in defaults.")

	var parsed_config: Dictionary = parsed
	messages.append("Config loaded: " + path)
	return _merge_defaults(DEFAULT_CONFIG, parsed_config)


func _fallback(message: String) -> Dictionary:
	used_default = true
	messages.append(message)
	return DEFAULT_CONFIG.duplicate(true)


func _merge_defaults(defaults: Dictionary, overrides: Dictionary) -> Dictionary:
	var merged := defaults.duplicate(true)

	for key in overrides.keys():
		var default_value = merged.get(key)
		var override_value = overrides[key]
		if typeof(default_value) == TYPE_DICTIONARY and typeof(override_value) == TYPE_DICTIONARY:
			merged[key] = _merge_defaults(default_value, override_value)
		else:
			merged[key] = override_value

	return merged
