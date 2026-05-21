extends SceneTree

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")


func _init() -> void:
	var failed := false
	failed = not _test_two_player_win() or failed
	failed = not _test_same_choice_auto_next_round() or failed
	failed = not _test_three_player_single_winner() or failed
	failed = not _test_three_gestures_auto_next_round() or failed
	failed = not _test_multiple_winners() or failed
	failed = not _test_all_forfeit_auto_next_round() or failed

	if failed:
		print("RPS flow tests failed.")
		quit(1)
	else:
		print("RPS flow tests passed.")
		quit(0)


func _test_two_player_win() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	state.start_game(room)
	state.submit_rps(room, "P1", ActionTypesScript.RPS_ROCK)
	if not _expect(room.get("phase") == ActionTypesScript.PHASE_RPS_SELECT, "P1 submit keeps RPS phase"):
		return false
	if not _expect(room.get("current_player_id") == "P2", "P2 becomes current after P1 submit"):
		return false

	state.submit_rps(room, "P2", ActionTypesScript.RPS_SCISSORS)
	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_ACTION_SELECT, "rock beats scissors into action phase")
		and _expect(room.get("current_player_id") == "P1", "P1 is current action player")
		and _expect(room.get("action_player_queue") == ["P1"], "P1 is only action winner")
	)


func _test_same_choice_auto_next_round() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(2, {})
	state.start_game(room)
	state.submit_rps(room, "P1", ActionTypesScript.RPS_ROCK)
	state.submit_rps(room, "P2", ActionTypesScript.RPS_ROCK)
	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_RPS_SELECT, "same choices return to RPS phase")
		and _expect(int(room.get("round")) == 2, "same choices advance to round 2")
		and _expect(room.get("action_player_queue").is_empty(), "same choices grant no action")
		and _expect(room.get("pending_rps").is_empty(), "next round clears pending RPS")
	)


func _test_three_player_single_winner() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(3, {})
	state.start_game(room)
	state.submit_rps(room, "P1", ActionTypesScript.RPS_ROCK)
	state.submit_rps(room, "P2", ActionTypesScript.RPS_SCISSORS)
	state.submit_rps(room, "P3", ActionTypesScript.RPS_SCISSORS)
	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_ACTION_SELECT, "two gestures can grant action")
		and _expect(room.get("action_player_queue") == ["P1"], "rock player wins against scissors players")
	)


func _test_three_gestures_auto_next_round() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(3, {})
	state.start_game(room)
	state.submit_rps(room, "P1", ActionTypesScript.RPS_ROCK)
	state.submit_rps(room, "P2", ActionTypesScript.RPS_SCISSORS)
	state.submit_rps(room, "P3", ActionTypesScript.RPS_PAPER)
	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_RPS_SELECT, "three gestures return to RPS phase")
		and _expect(int(room.get("round")) == 2, "three gestures advance to next round")
		and _expect(room.get("action_player_queue").is_empty(), "three gestures grant no action")
	)


func _test_multiple_winners() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(3, {})
	state.start_game(room)
	state.submit_rps(room, "P1", ActionTypesScript.RPS_ROCK)
	state.submit_rps(room, "P2", ActionTypesScript.RPS_ROCK)
	state.submit_rps(room, "P3", ActionTypesScript.RPS_SCISSORS)
	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_ACTION_SELECT, "multiple winners enter action phase")
		and _expect(room.get("action_player_queue") == ["P1", "P2"], "all winning gesture players gain action")
		and _expect(room.get("current_player_id") == "P1", "first winner acts first")
	)


func _test_all_forfeit_auto_next_round() -> bool:
	var state := GameStateScript.new()
	var room := state.create_local_room(3, {})
	state.start_game(room)
	state.submit_rps(room, "P1", ActionTypesScript.RPS_FORFEIT)
	state.submit_rps(room, "P2", ActionTypesScript.RPS_FORFEIT)
	state.submit_rps(room, "P3", ActionTypesScript.RPS_FORFEIT)
	return (
		_expect(room.get("phase") == ActionTypesScript.PHASE_RPS_SELECT, "all forfeit returns to RPS phase")
		and _expect(int(room.get("round")) == 2, "all forfeit advances to next round")
		and _expect(room.get("action_player_queue").is_empty(), "all forfeit grants no action")
	)


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
	return condition
