extends Control

const ActionTypesScript := preload("res://scripts/core/ActionTypes.gd")
const GameConfigScript := preload("res://scripts/core/GameConfig.gd")
const GameStateScript := preload("res://scripts/core/GameState.gd")
const TestScenariosScript := preload("res://scripts/core/TestScenarios.gd")
const ActionPanelGroupsScript := preload("res://scripts/ui/ActionPanelGroups.gd")
const PlayerCardScene := preload("res://scenes/ui/PlayerCard.tscn")

var config_loader := GameConfigScript.new()
var game_state := GameStateScript.new()
var test_scenarios := TestScenariosScript.new()
var action_panel_groups := ActionPanelGroupsScript.new()
var config := {}
var room := {}
var current_player_count := 2

var phase_label: Label
var round_label: Label
var current_player_label: Label
var timer_label: Label
var config_label: Label
var player_list: VBoxContainer
var relation_placeholder: Label
var action_content: VBoxContainer
var event_log: RichTextLabel
var player_count_select: OptionButton
var scenario_select: OptionButton
var start_button: Button
var restart_button: Button
var load_scenario_button: Button
var setup_controls: HBoxContainer
var utility_controls: HBoxContainer
var cannon_aim_selecting := false
var cannon_aim_player_id := ""
var cannon_aim_target_ids: Array[String] = []
var reaction_duel_started_msec := 0
var reaction_duel_player_id := ""


func _ready() -> void:
	config = config_loader.load_config()
	_build_ui()
	_create_setup_room(2)


func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color(0.075, 0.082, 0.075)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)

	page.add_child(_build_top_bar())
	page.add_child(_build_main_area())
	page.add_child(_build_bottom_bar())


func _build_top_bar() -> Control:
	var panel := _make_panel(Color(0.14, 0.16, 0.13), Color(0.35, 0.41, 0.32))
	panel.custom_minimum_size = Vector2(0, 78)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(_with_margin(row, 14))

	var title := Label.new()
	title.text = "本地生存 Demo"
	title.add_theme_font_size_override("font_size", 24)
	title.custom_minimum_size = Vector2(210, 0)
	row.add_child(title)

	round_label = _make_status_label()
	phase_label = _make_status_label()
	current_player_label = _make_status_label()
	timer_label = _make_status_label()
	config_label = _make_status_label()

	row.add_child(round_label)
	row.add_child(phase_label)
	row.add_child(current_player_label)
	row.add_child(timer_label)
	row.add_child(config_label)

	return panel


func _build_main_area() -> Control:
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)

	var player_panel := _make_section("玩家区")
	player_panel.custom_minimum_size = Vector2(300, 0)
	player_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var player_content := player_panel.find_child("Content", true, false) as VBoxContainer
	player_content.add_theme_constant_override("separation", 10)
	player_list = player_content
	split.add_child(player_panel)

	var relation_panel := _make_section("层级与关系")
	relation_panel.custom_minimum_size = Vector2(470, 0)
	relation_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	relation_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	relation_placeholder = _make_body_label()
	var relation_content := relation_panel.find_child("Content", true, false) as VBoxContainer
	relation_content.add_child(relation_placeholder)
	split.add_child(relation_panel)

	var log_panel := _make_section("事件日志")
	log_panel.custom_minimum_size = Vector2(340, 0)
	log_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	event_log = RichTextLabel.new()
	event_log.bbcode_enabled = true
	event_log.fit_content = false
	event_log.scroll_active = true
	event_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var log_content := log_panel.find_child("Content", true, false) as VBoxContainer
	log_content.add_child(event_log)
	split.add_child(log_panel)

	return split


func _build_bottom_bar() -> Control:
	var panel := _make_panel(Color(0.13, 0.14, 0.13), Color(0.35, 0.38, 0.33))
	panel.custom_minimum_size = Vector2(0, 300)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(_with_margin(box, 14))

	var header := Label.new()
	header.text = "操作区"
	header.add_theme_font_size_override("font_size", 18)
	box.add_child(header)

	var action_scroll := ScrollContainer.new()
	action_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	action_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(action_scroll)

	action_content = VBoxContainer.new()
	action_content.add_theme_constant_override("separation", 8)
	action_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	action_scroll.add_child(action_content)

	setup_controls = HBoxContainer.new()
	setup_controls.add_theme_constant_override("separation", 10)
	box.add_child(setup_controls)

	player_count_select = OptionButton.new()
	player_count_select.add_item("2 名玩家", 2)
	player_count_select.add_item("3 名玩家", 3)
	player_count_select.add_item("4 名玩家", 4)
	player_count_select.item_selected.connect(_on_player_count_selected)
	setup_controls.add_child(player_count_select)

	start_button = Button.new()
	start_button.text = "开始游戏"
	start_button.pressed.connect(_on_start_pressed)
	setup_controls.add_child(start_button)

	utility_controls = HBoxContainer.new()
	utility_controls.add_theme_constant_override("separation", 10)
	box.add_child(utility_controls)

	restart_button = Button.new()
	restart_button.text = "重开本局"
	restart_button.pressed.connect(_on_restart_pressed)
	utility_controls.add_child(restart_button)

	scenario_select = OptionButton.new()
	scenario_select.custom_minimum_size = Vector2(180, 0)
	for scenario in test_scenarios.list_scenarios():
		var index := scenario_select.item_count
		scenario_select.add_item(str(scenario.get("name", "测试场景")))
		scenario_select.set_item_metadata(index, str(scenario.get("id", "")))
	utility_controls.add_child(scenario_select)

	load_scenario_button = Button.new()
	load_scenario_button.text = "载入测试场景"
	load_scenario_button.pressed.connect(_on_load_scenario_pressed)
	utility_controls.add_child(load_scenario_button)

	return panel


func _create_setup_room(player_count: int) -> void:
	current_player_count = player_count
	room = game_state.create_local_room(player_count, config)
	for message in config_loader.messages:
		game_state.add_event(room, message)
	_render_room()


func _on_player_count_selected(index: int) -> void:
	if room.get("phase", ActionTypesScript.PHASE_SETUP) != ActionTypesScript.PHASE_SETUP:
		return

	_create_setup_room(player_count_select.get_item_id(index))


func _on_start_pressed() -> void:
	if room.get("phase", ActionTypesScript.PHASE_SETUP) != ActionTypesScript.PHASE_SETUP:
		return

	game_state.start_game(room)
	_render_room()


func _on_restart_pressed() -> void:
	_create_setup_room(current_player_count)


func _on_load_scenario_pressed() -> void:
	var scenario_id := ""
	if scenario_select != null and scenario_select.item_count > 0:
		scenario_id = str(scenario_select.get_item_metadata(scenario_select.selected))

	room = test_scenarios.create_room(scenario_id, config)
	current_player_count = int(room.get("player_order", []).size())
	_select_player_count(current_player_count)
	_render_room()


func _render_room() -> void:
	var phase: String = room.get("phase", ActionTypesScript.PHASE_SETUP)
	var current_player_id := _get_reference_player_id()

	round_label.text = "回合：%d" % int(room.get("round", 0))
	phase_label.text = "阶段：" + _format_phase(phase)
	current_player_label.text = "当前操作：" + _format_player_name(current_player_id)
	timer_label.text = "倒计时：" + _format_timer(phase)
	config_label.text = "配置：" + ("默认值" if config_loader.used_default else "已加载")

	_sync_control_states(phase)
	_render_players(current_player_id)
	_render_relations(current_player_id)
	_render_action_area(phase)
	_render_event_log()


func _render_players(reference_player_id: String) -> void:
	_clear_children(player_list)

	var players: Dictionary = room.get("players", {})
	for player_id in room.get("player_order", []):
		var player: Dictionary = players[player_id]
		var relation := game_state.get_relation_from_self(room, reference_player_id, player_id)
		var card = PlayerCardScene.instantiate()
		player_list.add_child(card)
		card.render(player, relation, player_id == reference_player_id, _get_aimed_by_ids(player_id), _get_near_player_names(player_id))


func _render_relations(reference_player_id: String) -> void:
	var players: Dictionary = room.get("players", {})
	var upper_names: Array[String] = []
	var lower_names: Array[String] = []

	for player_id in room.get("player_order", []):
		var player: Dictionary = players[player_id]
		if player.get("layer", ActionTypesScript.LAYER_UPPER) == ActionTypesScript.LAYER_UPPER:
			upper_names.append(_format_player_name(player_id))
		else:
			lower_names.append(_format_player_name(player_id))

	var lines: Array[String] = []
	lines.append("上层：" + _format_name_list(upper_names))
	lines.append("下层：" + _format_name_list(lower_names))
	lines.append("")
	lines.append("参照玩家：" + _format_player_name(reference_player_id))
	lines.append("本回合特殊道具：" + _format_special_spawn(room.get("active_special_item", {})))
	lines.append("下一回合预告：" + _format_special_spawn(room.get("next_special_item", {})))

	lines.append("距离状态：")
	for player_id_value in room.get("player_order", []):
		var player_id := str(player_id_value)
		lines.append("%s：%s" % [
			_format_player_name(player_id),
			_format_distance_state(player_id),
		])
	lines.append("")

	var order: Array = room.get("player_order", [])
	for left_index in range(order.size()):
		for right_index in range(left_index + 1, order.size()):
			var left_id := str(order[left_index])
			var right_id := str(order[right_index])
			var relation := game_state.get_relation_from_self(room, left_id, right_id)
			lines.append("%s / %s：%s" % [
				_format_player_name(left_id),
				_format_player_name(right_id),
			_format_relation(relation),
		])

	relation_placeholder.text = _join_lines(lines)


func _render_action_area(phase: String) -> void:
	_clear_children(action_content)
	setup_controls.visible = phase == ActionTypesScript.PHASE_SETUP
	if phase != ActionTypesScript.PHASE_ACTION_SELECT:
		_clear_cannon_aim_selection()
	if phase != ActionTypesScript.PHASE_REACTION_DUEL:
		_clear_reaction_duel_timer()

	match phase:
		ActionTypesScript.PHASE_SETUP:
			_add_action_text("选择 2 到 4 名玩家后点击开始游戏。当前房间已完成玩家初始化。")
		ActionTypesScript.PHASE_RPS_SELECT:
			_render_rps_panel()
		ActionTypesScript.PHASE_ACTION_SELECT:
			_render_action_right_panel()
		ActionTypesScript.PHASE_REACTION_DUEL:
			_render_reaction_duel_panel()
		ActionTypesScript.PHASE_GAME_OVER:
			_add_action_text(_format_game_result())
		_:
			_add_action_text("后续阶段将在对应开发日接入。")


func _render_rps_panel() -> void:
	var current_player_id: String = room.get("current_player_id", "")
	var pending_rps: Dictionary = room.get("pending_rps", {})
	var players: Dictionary = room.get("players", {})
	var submitted_lines: Array[String] = []
	var waiting_names: Array[String] = []

	for player_id in room.get("player_order", []):
		var player: Dictionary = players.get(player_id, {})
		if not player.get("alive", false):
			continue

		if pending_rps.has(player_id):
			submitted_lines.append("%s：%s" % [
				_format_player_name(player_id),
				_format_rps_choice(pending_rps[player_id]),
			])
		else:
			waiting_names.append(_format_player_name(player_id))

	var lines: Array[String] = []
	lines.append("石头剪刀布阶段")
	lines.append("当前请选择：" + _format_player_name(current_player_id))
	lines.append("已提交：" + ("无" if submitted_lines.is_empty() else _join_lines_with_separator(submitted_lines, "，")))
	lines.append("待选择：" + ("无" if waiting_names.is_empty() else _format_name_list(waiting_names)))
	_add_action_text(_join_lines(lines))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	action_content.add_child(row)

	row.add_child(_make_rps_button("石头", ActionTypesScript.RPS_ROCK))
	row.add_child(_make_rps_button("剪刀", ActionTypesScript.RPS_SCISSORS))
	row.add_child(_make_rps_button("布", ActionTypesScript.RPS_PAPER))
	row.add_child(_make_rps_button("放弃", ActionTypesScript.RPS_FORFEIT))


func _render_action_right_panel() -> void:
	var action_player_queue: Array = room.get("action_player_queue", [])
	var pending_actions: Dictionary = room.get("pending_actions", {})
	var current_player_id: String = room.get("current_player_id", "")
	var action_player_names: Array[String] = []
	var pending_action_lines: Array[String] = []
	for player_id_value in action_player_queue:
		var player_id := str(player_id_value)
		action_player_names.append(_format_player_name(player_id))
		if pending_actions.has(player_id):
			var pending_action: Dictionary = pending_actions[player_id]
			pending_action_lines.append("%s：%s" % [
				_format_player_name(player_id),
				_format_action(pending_action),
			])

	var lines: Array[String] = []
	lines.append("本回合获得行动权：" + _format_name_list(action_player_names))
	lines.append("当前行动：" + _format_player_name(current_player_id))
	lines.append("已锁定：" + ("无" if pending_action_lines.is_empty() else _join_lines_with_separator(pending_action_lines, "，")))
	_add_action_text(_join_lines(lines))

	if cannon_aim_selecting and cannon_aim_player_id != current_player_id:
		_clear_cannon_aim_selection()
	if cannon_aim_selecting:
		_render_cannon_aim_panel(current_player_id)
		return

	var available_actions := game_state.get_available_actions(room, current_player_id, config)
	_render_action_options(available_actions)


func _render_reaction_duel_panel() -> void:
	var current_player_id: String = room.get("current_player_id", "")
	_ensure_reaction_duel_timer(current_player_id)

	var reaction_duel: Dictionary = room.get("reaction_duel", {})
	var reaction_times: Dictionary = reaction_duel.get("reaction_times", {})
	var participant_names: Array[String] = []
	var submitted_lines: Array[String] = []
	for player_id_value in reaction_duel.get("participants", []):
		var player_id := str(player_id_value)
		participant_names.append(_format_player_name(player_id))
		if reaction_times.has(player_id):
			submitted_lines.append("%s：%d ms" % [
				_format_player_name(player_id),
				int(reaction_times[player_id]),
			])

	var lines: Array[String] = []
	lines.append("牛仔对决")
	lines.append("参与者：" + _format_name_list(participant_names))
	lines.append("当前拔枪：" + _format_player_name(current_player_id))
	lines.append("已点击：" + ("无" if submitted_lines.is_empty() else _join_lines_with_separator(submitted_lines, "，")))
	_add_action_text(_join_lines(lines))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	action_content.add_child(row)

	var fire_button := Button.new()
	fire_button.text = "拔枪"
	fire_button.custom_minimum_size = Vector2(190, 58)
	fire_button.add_theme_font_size_override("font_size", 18)
	fire_button.pressed.connect(_on_reaction_duel_fire_pressed)
	row.add_child(fire_button)

	var timeout_button := Button.new()
	timeout_button.text = "未点击"
	timeout_button.custom_minimum_size = Vector2(190, 58)
	timeout_button.add_theme_font_size_override("font_size", 18)
	timeout_button.pressed.connect(_on_reaction_duel_timeout_pressed)
	row.add_child(timeout_button)


func _render_action_options(available_actions: Array) -> void:
	var grouped_options := action_panel_groups.group_options_by_category(available_actions)
	for category in action_panel_groups.get_category_order():
		var options: Array = grouped_options.get(category, [])
		var visible_options := _enabled_action_options(options)
		if visible_options.is_empty():
			continue

		_add_action_group(category, visible_options)


func _add_action_group(category: String, options: Array) -> void:
	if options.is_empty():
		return

	var group_box := VBoxContainer.new()
	group_box.add_theme_constant_override("separation", 6)
	group_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_content.add_child(group_box)

	var label := _make_action_group_label()
	label.text = "%s（%d 可用）" % [
		action_panel_groups.category_label(category),
		action_panel_groups.count_enabled_actions(options),
	]
	group_box.add_child(label)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	group_box.add_child(grid)

	for option in action_panel_groups.order_options(options):
		grid.add_child(_make_action_button(option))


func _add_action_text(text: String) -> Label:
	var label := _make_body_label()
	label.text = text
	action_content.add_child(label)
	return label


func _make_rps_button(label_text: String, choice: String) -> Button:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = Vector2(116, 42)
	button.add_theme_font_size_override("font_size", 17)
	button.pressed.connect(func(): _on_rps_choice_pressed(choice))
	return button


func _make_action_button(option: Dictionary) -> Button:
	var button := Button.new()
	var enabled := bool(option.get("enabled", false))
	var reason := str(option.get("reason", ""))
	button.text = str(option.get("label", "行动"))
	if not enabled and reason != "":
		button.tooltip_text = "不可用：" + reason
	button.disabled = not enabled
	button.custom_minimum_size = Vector2(190, 58)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 14)

	var action := {
		"type": str(option.get("type", "")),
		"payload": _option_payload(option),
	}
	button.pressed.connect(func(): _on_action_button_pressed(action, option))
	return button


func _render_cannon_aim_panel(player_id: String) -> void:
	var selected_names: Array[String] = []
	for target_id in cannon_aim_target_ids:
		selected_names.append(_format_player_name(target_id))

	var lines: Array[String] = []
	lines.append("大炮瞄准：第 %d 次选择" % (cannon_aim_target_ids.size() + 1))
	lines.append("已选目标：" + ("无" if selected_names.is_empty() else _format_name_list(selected_names)))
	_add_action_text(_join_lines(lines))

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	action_content.add_child(grid)

	for target_id in _cannon_aim_candidate_ids(player_id):
		grid.add_child(_make_cannon_aim_target_button(target_id))

	var skip_label := "放弃瞄准" if cannon_aim_target_ids.is_empty() else "放弃第二目标"
	grid.add_child(_make_cannon_aim_skip_button(skip_label))


func _make_cannon_aim_target_button(target_id: String) -> Button:
	var button := Button.new()
	button.text = "瞄准 " + _format_player_name(target_id)
	button.custom_minimum_size = Vector2(190, 58)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(func(): _on_cannon_aim_target_pressed(target_id))
	return button


func _make_cannon_aim_skip_button(label_text: String) -> Button:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = Vector2(190, 58)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(_on_cannon_aim_skip_pressed)
	return button


func _start_cannon_aim_selection(player_id: String) -> void:
	cannon_aim_selecting = true
	cannon_aim_player_id = player_id
	cannon_aim_target_ids = []
	_render_room()


func _clear_cannon_aim_selection() -> void:
	cannon_aim_selecting = false
	cannon_aim_player_id = ""
	cannon_aim_target_ids = []


func _ensure_reaction_duel_timer(player_id: String) -> void:
	if reaction_duel_player_id == player_id and reaction_duel_started_msec > 0:
		return
	reaction_duel_player_id = player_id
	reaction_duel_started_msec = Time.get_ticks_msec()


func _clear_reaction_duel_timer() -> void:
	reaction_duel_player_id = ""
	reaction_duel_started_msec = 0


func _cannon_aim_candidate_ids(player_id: String) -> Array[String]:
	var candidate_ids: Array[String] = []
	for target_id_value in room.get("player_order", []):
		var target_id := str(target_id_value)
		if target_id == player_id or cannon_aim_target_ids.has(target_id):
			continue

		var trial_target_ids := cannon_aim_target_ids.duplicate()
		trial_target_ids.append(target_id)
		var validation := game_state.validate_action(room, player_id, {
			"type": ActionTypesScript.ACTION_CANNON_AIM,
			"payload": {"target_ids": trial_target_ids},
		}, config)
		if validation.get("ok", false):
			candidate_ids.append(target_id)
	return candidate_ids


func _on_cannon_aim_target_pressed(target_id: String) -> void:
	if not cannon_aim_selecting:
		return
	if not cannon_aim_target_ids.has(target_id):
		cannon_aim_target_ids.append(target_id)

	if cannon_aim_target_ids.size() >= 2 or _cannon_aim_candidate_ids(cannon_aim_player_id).is_empty():
		_submit_cannon_aim_selection()
	else:
		_render_room()


func _on_cannon_aim_skip_pressed() -> void:
	if cannon_aim_target_ids.is_empty():
		_clear_cannon_aim_selection()
		_render_room()
		return
	_submit_cannon_aim_selection()


func _submit_cannon_aim_selection() -> void:
	var player_id := cannon_aim_player_id
	var target_ids := cannon_aim_target_ids.duplicate()
	_clear_cannon_aim_selection()
	game_state.submit_action(room, player_id, {
		"type": ActionTypesScript.ACTION_CANNON_AIM,
		"payload": {"target_ids": target_ids},
	}, config)
	_render_room()


func _enabled_action_options(options: Array) -> Array:
	var enabled_options: Array = []
	for option_value in options:
		var option: Dictionary = option_value
		if bool(option.get("enabled", false)):
			enabled_options.append(option)
	return enabled_options


func _on_rps_choice_pressed(choice: String) -> void:
	var current_player_id: String = room.get("current_player_id", "")
	_clear_cannon_aim_selection()
	game_state.submit_rps(room, current_player_id, choice)
	_render_room()


func _on_action_button_pressed(action: Dictionary, option: Dictionary = {}) -> void:
	var current_player_id: String = room.get("current_player_id", "")
	var payload: Dictionary = option.get("payload", {})
	if str(action.get("type", "")) == ActionTypesScript.ACTION_CANNON_AIM and str(payload.get("selection_mode", "")) == "two_step":
		_start_cannon_aim_selection(current_player_id)
		return

	_clear_cannon_aim_selection()
	game_state.submit_action(room, current_player_id, action, config)
	_render_room()


func _on_reaction_duel_fire_pressed() -> void:
	var current_player_id: String = room.get("current_player_id", "")
	var elapsed_ms := float(Time.get_ticks_msec() - reaction_duel_started_msec)
	_clear_reaction_duel_timer()
	game_state.submit_reaction_duel(room, current_player_id, elapsed_ms, config)
	_render_room()


func _on_reaction_duel_timeout_pressed() -> void:
	var current_player_id: String = room.get("current_player_id", "")
	_clear_reaction_duel_timer()
	game_state.submit_reaction_duel(room, current_player_id, -1.0, config)
	_render_room()


func _render_event_log() -> void:
	var formatted_lines: Array[String] = []
	var replay_events: Array = room.get("event_history", room.get("events", []))
	for event_value in replay_events:
		var event_text := game_state.event_text(event_value)
		formatted_lines.append("[color=%s]%s[/color]" % [_event_color(event_text), event_text])
	event_log.text = _join_lines(formatted_lines)
	event_log.call_deferred("scroll_to_line", max(0, event_log.get_line_count() - 1))


func _event_color(event_text: String) -> String:
	if event_text.contains("失败") or event_text.contains("无效") or event_text.contains("不能"):
		return "#e49b9b"
	if event_text.contains("游戏结束") or event_text.contains("获胜") or event_text.contains("平局"):
		return "#f2c46f"
	if event_text.contains("获得行动权") or event_text.contains("进入第"):
		return "#a9d18e"
	if event_text.contains("购买") or event_text.contains("赚取"):
		return "#8fc7ef"
	if event_text.contains("特殊道具") or event_text.contains("临时保护") or event_text.contains("反制瞄准") or event_text.contains("强制换层"):
		return "#d7c36a"
	if event_text.contains("淘汰") or event_text.contains("攻击") or event_text.contains("射击"):
		return "#f0a36e"
	if event_text.contains("测试场景"):
		return "#c9b8ff"
	return "#d6dbd4"


func _sync_control_states(phase: String) -> void:
	var is_setup := phase == ActionTypesScript.PHASE_SETUP
	if setup_controls != null:
		setup_controls.visible = is_setup
	if player_count_select != null:
		player_count_select.disabled = not is_setup
	if start_button != null:
		start_button.disabled = not is_setup
	if utility_controls != null:
		utility_controls.visible = true


func _select_player_count(player_count: int) -> void:
	if player_count_select == null:
		return

	for index in range(player_count_select.item_count):
		if player_count_select.get_item_id(index) == player_count:
			player_count_select.select(index)
			return


func _get_reference_player_id() -> String:
	var current_player_id: String = room.get("current_player_id", "")
	if current_player_id != "":
		return current_player_id

	for player_id in room.get("player_order", []):
		return player_id
	return ""


func _get_aimed_by_ids(target_player_id: String) -> Array[String]:
	var aimed_by_ids: Array[String] = []
	var players: Dictionary = room.get("players", {})
	for player_id in room.get("player_order", []):
		var player: Dictionary = players[player_id]
		if player.get("gun_aim_target_id", "") == target_player_id or player.get("cannon_aim_target_ids", []).has(target_player_id):
			aimed_by_ids.append(_format_player_name(player_id))
	return aimed_by_ids


func _get_near_player_names(player_id: String) -> Array[String]:
	var near_names: Array[String] = []
	for other_id_value in room.get("player_order", []):
		var other_id := str(other_id_value)
		if other_id == player_id:
			continue
		if game_state.get_relation_from_self(room, player_id, other_id) == ActionTypesScript.DISTANCE_NEAR:
			near_names.append(_format_player_name(other_id))
	return near_names


func _format_player_name(player_id: String) -> String:
	if player_id == "":
		return "无"

	var players: Dictionary = room.get("players", {})
	if not players.has(player_id):
		return player_id

	var player: Dictionary = players[player_id]
	return player.get("name", player_id)


func _format_phase(phase: String) -> String:
	match phase:
		ActionTypesScript.PHASE_SETUP:
			return "未开始"
		ActionTypesScript.PHASE_RPS_SELECT:
			return "石头剪刀布选择"
		ActionTypesScript.PHASE_RPS_RESOLVE:
			return "石头剪刀布结算"
		ActionTypesScript.PHASE_ACTION_SELECT:
			return "行动选择"
		ActionTypesScript.PHASE_ACTION_RESOLVE:
			return "行动结算"
		ActionTypesScript.PHASE_REACTION_DUEL:
			return "牛仔对决"
		ActionTypesScript.PHASE_GAME_OVER:
			return "游戏结束"
		_:
			return phase


func _format_timer(phase: String) -> String:
	match phase:
		ActionTypesScript.PHASE_RPS_SELECT:
			return "%d 秒" % int(config.get("timers", {}).get("rpsSelectSeconds", 6))
		ActionTypesScript.PHASE_ACTION_SELECT:
			return "%d 秒" % int(config.get("timers", {}).get("actionSelectSeconds", 20))
		ActionTypesScript.PHASE_REACTION_DUEL:
			return "%d 秒" % int(config.get("timers", {}).get("reactionDuelSeconds", 5))
		_:
			return "--"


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


func _format_distance_state(player_id: String) -> String:
	var near_names := _get_near_player_names(player_id)
	if near_names.is_empty():
		return "远离"

	var parts: Array[String] = []
	for player_name in near_names:
		parts.append("和%s靠近" % player_name)
	return _join_lines_with_separator(parts, "、")


func _format_rps_choice(choice: String) -> String:
	match choice:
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


func _format_action(action: Dictionary) -> String:
	match str(action.get("type", "")):
		ActionTypesScript.ACTION_PASS:
			return "放弃"
		ActionTypesScript.ACTION_EARN:
			return "赚钱"
		ActionTypesScript.ACTION_BUY:
			return "购买" + _format_item_name(_action_item(action))
		ActionTypesScript.ACTION_DIG:
			return "铲子挖地"
		ActionTypesScript.ACTION_MOVE_AWAY:
			return "远离 " + _format_player_name(_action_target_id(action))
		ActionTypesScript.ACTION_ESCAPE_AIM:
			return "逃离瞄准"
		ActionTypesScript.ACTION_ESCAPE_BOX:
			return "逃出箱子"
		ActionTypesScript.ACTION_UNLOCK_BOX:
			return "开锁"
		ActionTypesScript.ACTION_APPROACH:
			return "靠近 " + _format_player_name(_action_target_id(action))
		ActionTypesScript.ACTION_KNIFE_APPROACH:
			return "小刀靠近 " + _format_player_name(_action_target_id(action))
		ActionTypesScript.ACTION_GUN_AIM:
			return "枪瞄准 " + _format_player_name(_action_target_id(action))
		ActionTypesScript.ACTION_SHOVEL_APPROACH:
			return "铲子靠近 " + _format_player_name(_action_target_id(action))
		ActionTypesScript.ACTION_BOX_STUFF:
			return "塞入箱子 " + _format_player_name(_action_target_id(action))
		ActionTypesScript.ACTION_BOX_LOCK:
			return "箱子上锁 " + _format_player_name(_action_target_id(action))
		ActionTypesScript.ACTION_BOX_VACUUM:
			return "抽空氧气 " + _format_player_name(_action_target_id(action))
		ActionTypesScript.ACTION_CANNON_AIM:
			return "大炮瞄准 " + _format_action_target_names(action)
		ActionTypesScript.ACTION_CANNON_FIRE:
			return "大炮开炮"
		ActionTypesScript.ACTION_PICK_SPECIAL_ITEM:
			return "获取特殊道具 " + _format_special_item_name(_action_special_item_type(action))
		ActionTypesScript.ACTION_USE_COUNTER_AIM:
			return _format_counter_aim_action(action)
		ActionTypesScript.ACTION_USE_TEMPORARY_PROTECTION:
			return "使用临时保护"
		ActionTypesScript.ACTION_USE_FORCE_LAYER_SWAP:
			return "使用强制换层"
		ActionTypesScript.ACTION_KNIFE_ATTACK:
			return "小刀攻击 " + _format_player_name(_action_target_id(action))
		ActionTypesScript.ACTION_GUN_SHOOT:
			return "枪射击 " + _format_player_name(_action_target_id(action))
		ActionTypesScript.ACTION_SHOVEL_ATTACK:
			return "铲子攻击 " + _format_player_name(_action_target_id(action))
		_:
			return str(action.get("type", "未知行动"))


func _action_item(action: Dictionary) -> String:
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		return str(payload.get("item", action.get("item", "")))
	return str(action.get("item", ""))


func _action_target_id(action: Dictionary) -> String:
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


func _action_target_ids(action: Dictionary) -> Array[String]:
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

	var single_target_id := _action_target_id(action)
	if single_target_id != "":
		target_ids.append(single_target_id)
	return target_ids


func _action_special_item_type(action: Dictionary) -> String:
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		if payload.has("item_type"):
			return str(payload.get("item_type", ""))
		if payload.has("itemType"):
			return str(payload.get("itemType", ""))
		if payload.has("item"):
			return str(payload.get("item", ""))
	if action.has("item_type"):
		return str(action.get("item_type", ""))
	if action.has("itemType"):
		return str(action.get("itemType", ""))
	if action.has("item"):
		return str(action.get("item", ""))
	return ""


func _action_aiming_player_id(action: Dictionary) -> String:
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		if payload.has("aiming_player_id"):
			return str(payload.get("aiming_player_id", ""))
		if payload.has("aimingPlayerId"):
			return str(payload.get("aimingPlayerId", ""))
	if action.has("aiming_player_id"):
		return str(action.get("aiming_player_id", ""))
	if action.has("aimingPlayerId"):
		return str(action.get("aimingPlayerId", ""))
	return ""


func _action_redirect_target_id(action: Dictionary) -> String:
	var payload_value = action.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		if payload.has("redirect_target_id"):
			return str(payload.get("redirect_target_id", ""))
		if payload.has("redirectTargetId"):
			return str(payload.get("redirectTargetId", ""))
	if action.has("redirect_target_id"):
		return str(action.get("redirect_target_id", ""))
	if action.has("redirectTargetId"):
		return str(action.get("redirectTargetId", ""))
	return ""


func _format_counter_aim_action(action: Dictionary) -> String:
	var aiming_player_id := _action_aiming_player_id(action)
	if aiming_player_id == "":
		return "使用反制瞄准"

	var redirect_target_id := _action_redirect_target_id(action)
	if redirect_target_id == "":
		return "反制瞄准：让%s放弃瞄准" % _format_player_name(aiming_player_id)
	return "反制瞄准：让%s瞄准%s" % [
		_format_player_name(aiming_player_id),
		_format_player_name(redirect_target_id),
	]


func _format_action_target_names(action: Dictionary) -> String:
	var names: Array[String] = []
	for target_id in _action_target_ids(action):
		names.append(_format_player_name(target_id))
	return _format_name_list(names)


func _option_payload(option: Dictionary) -> Dictionary:
	var payload_value = option.get("payload", {})
	if typeof(payload_value) == TYPE_DICTIONARY:
		var payload: Dictionary = payload_value
		return payload.duplicate(true)
	return {}


func _format_item_name(item: String) -> String:
	match item:
		ActionTypesScript.ITEM_KNIFE:
			return "小刀"
		ActionTypesScript.ITEM_SHIELD:
			return "盾牌"
		ActionTypesScript.ITEM_GUN:
			return "枪"
		ActionTypesScript.ITEM_BULLET:
			return "子弹"
		ActionTypesScript.ITEM_SHOVEL:
			return "铲子"
		ActionTypesScript.ITEM_BOX:
			return "箱子"
		ActionTypesScript.ITEM_CANNON:
			return "大炮"
		ActionTypesScript.ITEM_CANNONBALL:
			return "炮弹"
		ActionTypesScript.ITEM_SUBSTITUTE:
			return "替身"
		ActionTypesScript.ITEM_COMPANY:
			return "公司"
		ActionTypesScript.ITEM_KEY:
			return "钥匙"
		ActionTypesScript.ITEM_SUBSTITUTE_SHIELD:
			return "替身盾牌"
		_:
			return item


func _format_special_spawn(spawn: Dictionary) -> String:
	if spawn.is_empty():
		return "无"
	var round_text := ""
	if int(spawn.get("round", 0)) > 0:
		round_text = "（第 %d 回合）" % int(spawn.get("round", 0))
	return _format_special_item_name(str(spawn.get("item_type", ""))) + round_text


func _format_special_item_name(item_type: String) -> String:
	match item_type:
		ActionTypesScript.SPECIAL_COUNTER_AIM:
			return "反制瞄准"
		ActionTypesScript.SPECIAL_TEMPORARY_PROTECTION:
			return "临时保护"
		ActionTypesScript.SPECIAL_FORCE_LAYER_SWAP:
			return "强制换层"
		_:
			return item_type if item_type != "" else "特殊道具"


func _format_game_result() -> String:
	if room.get("result", "") == "DRAW":
		return "游戏结束：平局。"

	var winner_id: String = room.get("winner_id", "")
	if winner_id != "":
		return "游戏结束：" + _format_player_name(winner_id) + " 获胜。"

	return "游戏结束。"


func _format_name_list(names: Array[String]) -> String:
	if names.is_empty():
		return "无"
	return _join_lines_with_separator(names, "、")


func _join_lines(lines: Array) -> String:
	return _join_lines_with_separator(lines, "\n")


func _join_lines_with_separator(values: Array, separator: String) -> String:
	var text := ""
	for index in range(values.size()):
		if index > 0:
			text += separator
		text += str(values[index])
	return text


func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _make_section(title: String) -> PanelContainer:
	var panel := _make_panel(Color(0.105, 0.115, 0.105), Color(0.28, 0.31, 0.27))
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(_with_margin(outer, 14))

	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 18)
	outer.add_child(label)

	var content := VBoxContainer.new()
	content.name = "Content"
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(content)

	return panel


func _make_panel(background: Color, border: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _with_margin(child: Control, margin_size: int) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", margin_size)
	margin.add_theme_constant_override("margin_top", margin_size)
	margin.add_theme_constant_override("margin_right", margin_size)
	margin.add_theme_constant_override("margin_bottom", margin_size)
	margin.add_child(child)
	return margin


func _make_status_label() -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 15)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _make_body_label() -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 15)
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return label


func _make_action_group_label() -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.82))
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label
