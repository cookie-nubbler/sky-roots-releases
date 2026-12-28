extends SceneTree

const GameSettings := preload("res://scripts/game_settings.gd")
const TreeTypes := preload("res://scripts/tree_types.gd")
const SAVE_PATH := "user://pause_menu_prototype_test.cfg"

var menu
var heard_settings: Array[String] = []
var commands: Array[String] = []
var restarts := 0


func _initialize() -> void:
	GameSettings.save_path = SAVE_PATH
	var menu_script := load("res://scripts/pause_menu.gd") as GDScript
	menu = menu_script.new()
	root.add_child(menu)
	call_deferred("_run_checks", menu_script)


func _run_checks(menu_script: GDScript) -> void:
	await process_frame
	menu.setting_changed.connect(func(id: String) -> void: heard_settings.append(id))
	menu.debug_command.connect(func(id: String) -> void: commands.append(id))
	menu.restart_requested.connect(func() -> void: restarts += 1)

	paused = false
	menu.open()
	if not _expect(paused and menu.is_open, "Opening should pause the game."):
		return
	menu.close()
	if not _expect(not paused and not menu.is_open, "Closing should unpause a game that was running."):
		return
	paused = true
	menu.open()
	menu.close()
	if not _expect(paused, "Closing should keep a game that was already paused paused."):
		return
	paused = false

	menu.can_open = func() -> bool: return false
	menu.open()
	if not _expect(not menu.is_open and not paused, "can_open returning false should block opening."):
		return
	menu.can_open = Callable()

	menu._input(_key(KEY_ESCAPE, true))
	if not _expect(menu.is_open and paused, "An unhandled Escape press should open the menu."):
		return
	menu._input(_key(KEY_ESCAPE, true))
	if not _expect(not menu.is_open and not paused, "Escape should close the menu."):
		return

	menu.get_run_info = func() -> Dictionary: return _sample_run()
	menu.open("run")
	for id in menu.tab_buttons.keys():
		menu.show_tab(id)
		if not _expect(menu.current_tab == id, "Tab %s should be shown." % id):
			return
	menu.close()

	menu.open("settings")
	var slider: HSlider = menu.setting_controls["volume"]
	slider.value = 0.5
	if not _expect(is_equal_approx(float(GameSettings.value("volume")), 0.5), "A slider should change its setting."):
		return
	if not _expect(heard_settings.has("volume"), "A slider change should emit setting_changed."):
		return
	var toggle: Button = menu.setting_controls["hit_pause"]
	toggle.button_pressed = false
	if not _expect(GameSettings.value("hit_pause") == false, "A switch should change its setting."):
		return
	var choice: OptionButton = menu.setting_controls["aim_mode"]
	choice.select(2)
	choice.item_selected.emit(2)
	if not _expect(GameSettings.value("aim_mode") == 2 and heard_settings.has("aim_mode"), "A choice should change its setting."):
		return

	menu.show_tab("keys")
	menu.key_buttons["dash"].pressed.emit()
	menu._input(_key(KEY_G, true))
	var dash := GameSettings.binding("dash") as InputEventKey
	if not _expect(dash != null and dash.keycode == KEY_G, "A pressed key should rebind the waiting action."):
		return
	menu.key_buttons["ability"].pressed.emit()
	menu._input(_key(KEY_ESCAPE, true))
	var ability := GameSettings.binding("ability") as InputEventKey
	if not _expect(ability.keycode == KEY_Q and menu.waiting_action == "" and menu.is_open, "Escape while waiting should change nothing."):
		return

	menu.show_tab("run")
	menu.restart_button.pressed.emit()
	if not _expect(restarts == 0 and menu.is_open, "The first restart press should only arm it."):
		return
	menu.restart_button.pressed.emit()
	if not _expect(restarts == 1 and not menu.is_open, "The second restart press should restart and close."):
		return

	menu.open("debug")
	if not _expect(menu.tab_buttons.has("debug"), "The debug tab should exist in a debug build."):
		return
	menu.debug_buttons["clear_room"].pressed.emit()
	if not _expect(not menu.is_open and commands == ["clear_room"], "A debug command should close the menu and emit its id."):
		return

	var lobby = menu_script.new()
	lobby.in_lobby = true
	root.add_child(lobby)
	if not _expect(not lobby.tab_buttons.has("run") and not lobby.tab_buttons.has("debug"), "The lobby menu should have no run or debug tab."):
		return
	if not _expect(lobby.tab_buttons.has("settings") and lobby.tab_buttons.has("keys"), "The lobby menu should keep settings and keys."):
		return
	root.remove_child(lobby)
	lobby.free()

	GameSettings.reset_settings()
	GameSettings.reset_bindings()
	paused = false
	root.remove_child(menu)
	menu.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	print("Pause menu checks passed.")
	quit()


func _key(code: int, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code as Key
	event.physical_keycode = code as Key
	event.pressed = pressed
	return event


func _sample_run() -> Dictionary:
	return {
		"tree": TreeTypes.tree("oak"),
		"title": "Oak leaf",
		"subtitle": "Floor 3",
		"stats": [
			{"icon": "heart", "value": "12", "caption": "Roots"},
			{"icon": "sword", "value": "40", "caption": "Bugs"},
			{"icon": "clock", "value": "3:12", "caption": "Time"},
		],
		"families": [{"name": "Thorn", "color": Color("#f09a84"), "text": "Three joined roots."}],
		"skills": ["Quick feet", "Sharp edge"],
	}


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
