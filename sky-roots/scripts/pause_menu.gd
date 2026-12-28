extends CanvasLayer
# The pause menu: run, settings, keys and debug tabs, built in code over the game.

const MenuKit := preload("res://scripts/menu_kit.gd")
const MenuIcons := preload("res://scripts/menu_icons.gd")
const GameSettings := preload("res://scripts/game_settings.gd")

signal opened
signal closed
signal restart_requested
signal leave_requested
signal setting_changed(id: String)
signal debug_command(id: String)
signal debug_toggled(id: String, on: bool)
signal game_speed_changed(speed: float)

const TAB_ORDER: Array[String] = ["run", "settings", "keys", "debug"]
const TAB_NAMES := {"run": "Run", "settings": "Settings", "keys": "Keys", "debug": "Debug"}
const TAB_ICONS := {"run": "leaf", "settings": "gear", "keys": "keycap", "debug": "bug"}
const SECTION_ICONS := {"Sound": "speaker", "Screen": "screen", "Play": "aim"}
const ARM_NOTES := {
	"restart": "This run ends and pays nothing.",
	"leave": "The leaf goes home with fertilizer for the floors it finished.",
}
const NAVIGATION: Array[String] = [
	"ui_up", "ui_down", "ui_left", "ui_right", "ui_accept", "ui_focus_next", "ui_focus_prev", "ui_cancel",
]
const DEBUG_SWITCHES: Array[Dictionary] = [
	{"id": "doors", "label": "Unlock all doors", "icon": "key"},
	{"id": "invincible", "label": "The leaf cannot be hurt", "icon": "shield"},
	{"id": "frame_rate", "label": "Show the frame rate", "icon": "clock"},
]
const DEBUG_COMMANDS: Array[Dictionary] = [
	{"id": "clear_room", "label": "Defeat all bugs here", "icon": "sword"},
	{"id": "heal", "label": "Heal fully", "icon": "heart"},
	{"id": "level_up", "label": "Gain a level", "icon": "star"},
	{"id": "random_root", "label": "Get a random root", "icon": "root"},
	{"id": "next_floor", "label": "Go to the next floor", "icon": "stairs"},
	{"id": "new_layout", "label": "New layout", "icon": "dice"},
	{"id": "show_death", "label": "See the death screen", "icon": "skull"},
	{"id": "show_victory", "label": "See the victory screen", "icon": "crown"},
]

var in_lobby := false
var can_open := Callable()
var get_run_info := Callable()
var debug_state := {}
var current_tab := ""
var was_paused := false
var is_open := false
var armed := ""
var waiting_action := ""
var game_speed := 1.0

var setting_controls: Dictionary = {}
var key_buttons: Dictionary = {}
var tab_buttons: Dictionary = {}
var debug_switches: Dictionary = {}
var debug_buttons: Dictionary = {}
var resume_button: Button
var restart_button: Button
var leave_button: Button
var speed_slider: HSlider

var _tab_ids: Array[String] = []
var _tab_group := ButtonGroup.new()
var _shade: ColorRect
var _scroll: ScrollContainer
var _arm_note: Label
var _key_status_label: Label
var _speed_label: Label
var _key_status := ""


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in TAB_ORDER:
		if id == "run" and in_lobby:
			continue
		if id == "debug" and (in_lobby or Coop.shares_run() or not OS.is_debug_build()):
			continue
		_tab_ids.append(id)
	_build_shell()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not in_lobby and not is_open and not Coop.shares_run():
		if bool(GameSettings.value("focus_pause")):
			open()


func _exit_tree() -> void:
	if is_open:
		is_open = false
		get_tree().paused = was_paused


func _input(event: InputEvent) -> void:
	if not is_open:
		if _is_escape_press(event) and not get_viewport().is_input_handled():
			open()
			if is_open:
				get_viewport().set_input_as_handled()
		return
	if waiting_action != "":
		_wait_for_input(event)
		return
	if not (event is InputEventKey):
		return
	if _is_escape_press(event):
		if armed != "":
			_disarm()
		else:
			close()
		get_viewport().set_input_as_handled()
		return
	if _is_navigation(event):
		return
	get_viewport().set_input_as_handled()


func open(tab_id := "") -> void:
	if is_open:
		if tab_id != "":
			show_tab(tab_id)
		return
	if can_open.is_valid() and not can_open.call():
		return
	was_paused = get_tree().paused
	get_tree().paused = true
	is_open = true
	_shade.visible = true
	var wanted := tab_id if tab_buttons.has(tab_id) else current_tab
	if not tab_buttons.has(wanted):
		wanted = _tab_ids[0]
	show_tab(wanted)
	tab_buttons[wanted].grab_focus()
	opened.emit()


func close() -> void:
	if not is_open:
		return
	is_open = false
	waiting_action = ""
	_key_status = ""
	_disarm()
	_shade.visible = false
	get_tree().paused = was_paused
	closed.emit()


func show_tab(tab_id: String) -> void:
	if not tab_buttons.has(tab_id):
		push_error("There is no pause menu tab named %s." % tab_id)
		return
	_disarm()
	_stop_waiting()
	current_tab = tab_id
	tab_buttons[tab_id].button_pressed = true
	setting_controls.clear()
	key_buttons.clear()
	debug_switches.clear()
	debug_buttons.clear()
	speed_slider = null
	_key_status_label = null
	for child in _scroll.get_children():
		_scroll.remove_child(child)
		child.queue_free()
	_scroll.add_child(_build_page(tab_id))


func _build_shell() -> void:
	_shade = ColorRect.new()
	_shade.color = Color(0.02, 0.04, 0.04, 0.8)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.visible = false
	add_child(_shade)

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_child(centre)

	var panel := MenuKit.panel(24.0)
	panel.custom_minimum_size = Vector2(900.0, 600.0)
	centre.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	column.add_child(MenuKit.label("Settings" if in_lobby else "Paused", 26, MenuKit.TITLE))

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	column.add_child(body)

	var tabs := VBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	body.add_child(tabs)
	for id in _tab_ids:
		var tab := MenuKit.tab(TAB_NAMES[id], TAB_ICONS[id])
		tab.button_group = _tab_group
		tab.pressed.connect(show_tab.bind(id))
		tabs.add_child(tab)
		tab_buttons[id] = tab

	var holder := MenuKit.panel(12.0)
	holder.custom_minimum_size = Vector2(740.0, 440.0)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(holder)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.add_child(_scroll)

	var bottom := VBoxContainer.new()
	bottom.add_theme_constant_override("separation", 6)
	column.add_child(bottom)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	bottom.add_child(buttons)
	resume_button = MenuKit.button("Close" if in_lobby else "Resume", "play", true)
	resume_button.pressed.connect(_on_resume)
	buttons.add_child(resume_button)
	restart_button = MenuKit.button("Restart run", "retry")
	# A group starts over together, from the end screen.
	restart_button.visible = not in_lobby and not Coop.shares_run()
	restart_button.pressed.connect(_on_armable.bind("restart"))
	buttons.add_child(restart_button)
	leave_button = MenuKit.button("Back to the tree", "tree")
	leave_button.visible = not in_lobby
	leave_button.pressed.connect(_on_armable.bind("leave"))
	buttons.add_child(leave_button)
	_arm_note = MenuKit.label("", 13, MenuKit.LABEL)
	_arm_note.visible = false
	bottom.add_child(_arm_note)


func _build_page(tab_id: String) -> Control:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_right", 18)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	match tab_id:
		"run":
			_fill_run(column)
		"settings":
			_fill_settings(column)
		"keys":
			_fill_keys(column)
		"debug":
			_fill_debug(column)
	return margin


func _fill_run(column: VBoxContainer) -> void:
	var info := _run_info()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	column.add_child(top)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(150.0, 0.0)
	top.add_child(left)
	var picture := Control.new()
	picture.custom_minimum_size = Vector2(150.0, 150.0)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(picture)
	var tree_data: Dictionary = info.get("tree", {})
	if tree_data.has("leaf"):
		picture.draw.connect(func() -> void:
			MenuIcons.draw_leaf(picture, tree_data, picture.size * 0.5, 120.0)
		)
	left.add_child(MenuKit.label(str(info.get("title", "")), 20, MenuKit.TITLE))
	left.add_child(MenuKit.paragraph(str(info.get("subtitle", "")), 13, MenuKit.SOFT))

	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 12)
	top.add_child(grid)
	var stats: Array = info.get("stats", [])
	for item in stats:
		var entry: Dictionary = item
		grid.add_child(MenuKit.stat(str(entry.get("icon", "")), str(entry.get("value", "")), str(entry.get("caption", ""))))

	column.add_child(MenuKit.heading("Joined roots", "root"))
	var families: Array = info.get("families", [])
	if families.is_empty():
		column.add_child(MenuKit.paragraph("No family has three joined roots yet.", 14, MenuKit.SOFT))
	for item in families:
		var family: Dictionary = item
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var family_color: Color = family.get("color", MenuKit.LABEL)
		line.add_child(MenuKit.label(str(family.get("name", "")), 15, family_color))
		line.add_child(MenuKit.paragraph(str(family.get("text", "")), 14, MenuKit.TEXT))
		column.add_child(line)

	column.add_child(MenuKit.heading("Skills", "star"))
	var skill_names := PackedStringArray()
	var skills: Array = info.get("skills", [])
	for skill in skills:
		skill_names.append(str(skill))
	var skills_text := ", ".join(skill_names) if not skill_names.is_empty() else "None yet."
	column.add_child(MenuKit.paragraph(skills_text, 14, MenuKit.TEXT))


func _fill_settings(column: VBoxContainer) -> void:
	var sections: Array[String] = []
	for entry in GameSettings.SETTINGS:
		var section: String = entry["section"]
		if not sections.has(section):
			sections.append(section)
	for section in sections:
		column.add_child(MenuKit.heading(section, SECTION_ICONS.get(section, "gear")))
		for entry in GameSettings.SETTINGS:
			if entry["section"] == section:
				column.add_child(_setting_row(entry))

	var reset := MenuKit.button("Reset settings")
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.pressed.connect(_on_reset_settings)
	column.add_child(reset)


func _setting_row(entry: Dictionary) -> HBoxContainer:
	var id: String = entry["id"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(MenuKit.label(str(entry["label"]), 15, MenuKit.TEXT))
	words.add_child(MenuKit.paragraph(str(entry["hint"]), 12, MenuKit.SOFT))
	row.add_child(words)

	var picker := HBoxContainer.new()
	picker.add_theme_constant_override("separation", 10)
	match entry["kind"]:
		"slider":
			var slider := MenuKit.slider(float(GameSettings.value(id)), 0.0, 1.0, 0.05)
			var percent := MenuKit.label(_percent(slider.value), 14, MenuKit.TEXT)
			percent.custom_minimum_size = Vector2(52.0, 0.0)
			percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			slider.value_changed.connect(func(next: float) -> void:
				percent.text = _percent(next)
				_change_setting(id, next)
			)
			picker.add_child(slider)
			picker.add_child(percent)
			setting_controls[id] = slider
		"toggle":
			var toggle := MenuKit.switch(bool(GameSettings.value(id)))
			toggle.toggled.connect(func(on: bool) -> void: _change_setting(id, on))
			picker.add_child(toggle)
			setting_controls[id] = toggle
		_:
			var choice := OptionButton.new()
			choice.custom_minimum_size = Vector2(210.0, 40.0)
			var style_source := MenuKit.button("")
			for state in ["normal", "hover", "pressed", "focus", "disabled"]:
				choice.add_theme_stylebox_override(state, style_source.get_theme_stylebox(state))
			style_source.free()
			choice.add_theme_font_size_override("font_size", 15)
			choice.add_theme_color_override("font_color", MenuKit.TITLE)
			var options: Array = entry["options"]
			for option in options:
				choice.add_item(str(option))
			choice.select(int(GameSettings.value(id)))
			choice.item_selected.connect(func(index: int) -> void: _change_setting(id, index))
			picker.add_child(choice)
			setting_controls[id] = choice
	row.add_child(picker)
	return row


func _fill_keys(column: VBoxContainer) -> void:
	_key_status_label = MenuKit.paragraph(_key_status_line(), 14, MenuKit.TEXT)
	column.add_child(_key_status_label)

	var groups: Array[String] = []
	for action in GameSettings.ACTIONS:
		var group: String = action["group"]
		if group == "Debug" and not tab_buttons.has("debug"):
			continue
		if not groups.has(group):
			groups.append(group)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	column.add_child(columns)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for side in [left, right]:
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.add_theme_constant_override("separation", 6)
		columns.add_child(side)
	for index in groups.size():
		var side: VBoxContainer = left if index % 2 == 0 else right
		side.add_child(MenuKit.label(groups[index], 14, MenuKit.LABEL))
		for action in GameSettings.ACTIONS:
			if action["group"] == groups[index]:
				side.add_child(_key_row(action))

	var reset := MenuKit.button("Reset keys")
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset.pressed.connect(_on_reset_keys)
	column.add_child(reset)


func _key_row(action: Dictionary) -> HBoxContainer:
	var id: String = action["id"]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var words := MenuKit.label(str(action["label"]), 15, MenuKit.TEXT)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var button := MenuKit.button(_key_text(id), "", false, 34.0)
	button.custom_minimum_size = Vector2(130.0, 34.0)
	button.pressed.connect(_start_waiting.bind(id))
	row.add_child(button)
	key_buttons[id] = button
	return row


func _fill_debug(column: VBoxContainer) -> void:
	column.add_child(MenuKit.label("Tools for testing. Fertilizer and trees earned with them are kept.", 13, MenuKit.SOFT))
	column.add_child(MenuKit.heading("Switches", "key"))
	for entry in DEBUG_SWITCHES:
		var id: String = entry["id"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.add_child(MenuIcons.control(entry["icon"], 28.0))
		var words := MenuKit.label(str(entry["label"]), 15, MenuKit.TEXT)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		var toggle := MenuKit.switch(bool(debug_state.get(id, false)))
		toggle.toggled.connect(_on_debug_toggled.bind(id))
		row.add_child(toggle)
		debug_switches[id] = toggle
		column.add_child(row)

	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 12)
	speed_row.add_child(MenuIcons.control("clock", 28.0))
	var speed_words := MenuKit.label("Game speed", 15, MenuKit.TEXT)
	speed_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_row.add_child(speed_words)
	speed_slider = MenuKit.slider(game_speed, 0.25, 2.0, 0.25)
	speed_slider.value_changed.connect(_on_speed_changed)
	speed_row.add_child(speed_slider)
	_speed_label = MenuKit.label(_speed_text(game_speed), 14, MenuKit.TEXT)
	_speed_label.custom_minimum_size = Vector2(60.0, 0.0)
	speed_row.add_child(_speed_label)
	column.add_child(speed_row)

	column.add_child(MenuKit.heading("Do it now", "star"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)
	for entry in DEBUG_COMMANDS:
		var id: String = entry["id"]
		var button := MenuKit.button(str(entry["label"]), str(entry["icon"]))
		button.custom_minimum_size = Vector2(330.0, 42.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_debug_command.bind(id))
		grid.add_child(button)
		debug_buttons[id] = button


func _on_resume() -> void:
	_disarm()
	close()


func _on_armable(kind: String) -> void:
	if armed != kind:
		_arm(kind)
		return
	close()
	if kind == "restart":
		restart_requested.emit()
	else:
		leave_requested.emit()


func _arm(kind: String) -> void:
	armed = kind
	_arm_note.text = ARM_NOTES[kind]
	_arm_note.visible = true
	_update_arm_buttons()


func _disarm() -> void:
	armed = ""
	if _arm_note != null:
		_arm_note.visible = false
	_update_arm_buttons()


func _update_arm_buttons() -> void:
	if restart_button == null:
		return
	restart_button.text = "Press again to restart" if armed == "restart" else "Restart run"
	leave_button.text = "Press again to leave" if armed == "leave" else "Back to the tree"


func _change_setting(id: String, next: Variant) -> void:
	_disarm()
	GameSettings.set_value(id, next)
	setting_changed.emit(id)


func _on_reset_settings() -> void:
	_disarm()
	GameSettings.reset_settings()
	show_tab("settings")
	for entry in GameSettings.SETTINGS:
		setting_changed.emit(entry["id"])


func _on_reset_keys() -> void:
	_disarm()
	GameSettings.reset_bindings()
	_stop_waiting()
	_key_status = "Keys are back to their defaults."
	_refresh_keys()


func _start_waiting(action_id: String) -> void:
	_disarm()
	waiting_action = action_id
	_key_status = ""
	_refresh_keys()


func _stop_waiting() -> void:
	waiting_action = ""
	_key_status = ""


func _wait_for_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		return
	if event is InputEventMouseButton:
		var button := (event as InputEventMouseButton).button_index
		if button >= MOUSE_BUTTON_WHEEL_UP and button <= MOUSE_BUTTON_WHEEL_RIGHT:
			return
	elif not (event is InputEventKey):
		return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or (event is InputEventKey and (event as InputEventKey).echo):
		return
	if _is_escape_press(event):
		_stop_waiting()
		_refresh_keys()
		return
	var action := waiting_action
	var result := GameSettings.rebind(action, event)
	if result == "":
		_key_status = "That key has a fixed use. Try another."
	elif result == action:
		_key_status = "%s is now %s." % [_action_label(action), GameSettings.binding_text(action)]
		waiting_action = ""
	else:
		_key_status = "%s and %s swapped keys." % [_action_label(action), _action_label(result)]
		waiting_action = ""
	_refresh_keys()


func _refresh_keys() -> void:
	for id in key_buttons:
		key_buttons[id].text = _key_text(id)
	if is_instance_valid(_key_status_label):
		_key_status_label.text = _key_status_line()


func _key_text(action_id: String) -> String:
	if waiting_action == action_id:
		return "Press a key…"
	return GameSettings.binding_text(action_id)


func _key_status_line() -> String:
	if _key_status != "":
		return _key_status
	if waiting_action != "":
		return "Press a key or mouse button for %s. Esc cancels." % _action_label(waiting_action)
	return "Click a key to change it. Esc always pauses, and 1 to 9 pick a root."


func _action_label(action_id: String) -> String:
	for action in GameSettings.ACTIONS:
		if action["id"] == action_id:
			return str(action["label"])
	return action_id


func _on_debug_toggled(on: bool, id: String) -> void:
	_disarm()
	debug_state[id] = on
	debug_toggled.emit(id, on)


func _on_speed_changed(speed: float) -> void:
	_disarm()
	game_speed = speed
	if _speed_label != null:
		_speed_label.text = _speed_text(speed)
	game_speed_changed.emit(speed)


func _on_debug_command(id: String) -> void:
	close()
	debug_command.emit(id)


func _run_info() -> Dictionary:
	if get_run_info.is_valid():
		var info: Variant = get_run_info.call()
		if info is Dictionary:
			return info
	return {}


func _percent(value: float) -> String:
	return "%d%%" % roundi(value * 100.0)


func _speed_text(speed: float) -> String:
	return "%.2fx" % speed


func _is_escape_press(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var key := event as InputEventKey
	return key.pressed and not key.echo and key.keycode == KEY_ESCAPE


func _is_navigation(event: InputEvent) -> bool:
	for action in NAVIGATION:
		if event.is_action(action):
			return true
	return false

