extends SceneTree

# The menus joined to a real run: pausing, leaving, dying, trying again and the debug tools.

const TEST_SAVE_PATH := "user://run_menus_prototype_test.cfg"

var run: Node
var roots: Node
var rooms: Node
var menus: Node
var pause_menu: CanvasLayer
var end_screen: CanvasLayer


func _initialize() -> void:
	run = (load("res://scenes/root_rooms_prototype.tscn") as PackedScene).instantiate()
	root.add_child(run)
	current_scene = run
	call_deferred("_run_checks")


func _run_checks() -> void:
	await process_frame
	roots = run.get_node("RootView/RootViewport/RootSystemPrototype")
	rooms = run.get_node("RoomsView/RoomsViewport/UndergroundRoomsPrototype")
	menus = run.get("run_menus")
	pause_menu = menus.get("pause_menu")
	end_screen = menus.get("end_screen")
	roots.set("meta_save_path", TEST_SAVE_PATH)
	rooms.set("debug_invincible", true)
	if await _check_pause() and await _check_debug() and await _check_leaving() and await _check_death():
		quit()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))


func _check_pause() -> bool:
	_press_escape()
	if not _expect(paused and pause_menu.get("is_open"), "Escape should pause a run."):
		return false
	var info: Dictionary = menus.call("get_run_info")
	if not _expect(info["stats"].size() == 9 and info["title"] != "", "The Run tab should get the numbers of the run."):
		return false
	_press_escape()
	if not _expect(not paused and not pause_menu.get("is_open"), "Escape should also resume."):
		return false
	# A level-up choice keeps the game paused after the menu over it is closed.
	run.call("gain_level")
	await process_frame
	var panel: CanvasLayer = run.get("level_up_panel")
	if not _expect(panel.visible and paused, "A free level should offer roots."):
		return false
	_press_escape()
	var one := InputEventKey.new()
	one.keycode = KEY_1
	one.pressed = true
	root.push_input(one)
	if not _expect(panel.visible, "Keys must not reach the choice under the pause menu."):
		return false
	_press_escape()
	if not _expect(paused and panel.visible, "Closing the menu should return to the choice."):
		return false
	panel.call("skip")
	return _expect(not paused, "Skipping the choice should resume the run.")


func _check_debug() -> bool:
	menus.call("run_debug_command", "clear_room")
	await _physics_frames(3)
	if not _expect(rooms.call("_active_enemy_count") == 0, "The debug tool should clear the room."):
		return false
	run.call("drop_choices")
	pause_menu.emit_signal("game_speed_changed", 0.5)
	if not _expect(is_equal_approx(Engine.time_scale, 0.5), "Game speed should change the time scale."):
		return false
	pause_menu.emit_signal("game_speed_changed", 1.0)
	menus.call("run_debug_command", "next_floor")
	if not _expect(rooms.get("floor_choice_pending"), "The debug tool should open the floor map."):
		return false
	var view: Dictionary = rooms.call("_floor_route_view")
	var choices: Array = view["nodes"].filter(func(node: Dictionary) -> bool: return node["state"] == "next")
	if not _expect(
		choices.size() == 2 and choices[0]["key"] == "1" and view["nodes"][-1]["icon"] == "borer",
		"The floor map should mark the floors that can be picked and end with the Borer."
	):
		return false
	rooms.call("_begin_descent", 1)
	await _wait_until(func() -> bool: return rooms.get("floor_number") == 2)
	if not _expect(rooms.get("floor_number") == 2 and not rooms.get("floor_choice_pending"), "Digging should reach the next floor."):
		return false
	var before: int = roots.get("meta_total_fertilizer")
	menus.call("run_debug_command", "show_victory")
	await _wait_until(func() -> bool: return end_screen.visible)
	end_screen.call("skip_reveal")
	(end_screen.get("tree_button") as Button).pressed.emit()
	await _physics_frames(2)
	return _expect(
		not end_screen.visible and not paused and roots.get("meta_total_fertilizer") == before
		and rooms.get("floor_number") == 2,
		"Looking at the victory screen should pay nothing and return to the run."
	)


func _check_leaving() -> bool:
	var before: int = roots.get("meta_total_fertilizer")
	pause_menu.emit_signal("leave_requested")
	await _wait_until(func() -> bool: return end_screen.visible)
	if not _expect(
		end_screen.visible and roots.get("meta_total_fertilizer") == before + 1,
		"Leaving on floor 2 should pay for the one finished floor."
	):
		return false
	return await _send_another_leaf()


func _check_death() -> bool:
	pause_menu.emit_signal("leave_requested")
	var before: int = roots.get("meta_total_fertilizer")
	await _wait_until(func() -> bool: return end_screen.visible)
	if not _expect(roots.get("meta_total_fertilizer") == before, "Leaving on floor 1 should pay nothing."):
		return false
	if not await _send_another_leaf():
		return false
	rooms.set("floor_number", 3)
	rooms.set("current_health", 0)
	await _wait_until(func() -> bool: return end_screen.visible)
	if not _expect(
		end_screen.visible and roots.get("meta_total_fertilizer") >= before + 3,
		"A death on floor 3 should pay for floor 3."
	):
		return false
	_press_escape()
	return _expect(not pause_menu.get("is_open"), "The pause menu should stay shut on the end screen.")


func _send_another_leaf() -> bool:
	end_screen.call("skip_reveal")
	(end_screen.get("again_button") as Button).pressed.emit()
	await _wait_until(func() -> bool: return not rooms.get("run_complete"))
	await _physics_frames(2)
	return _expect(
		not end_screen.visible and not paused and rooms.get("floor_number") == 1
		and rooms.get("current_health") == rooms.get("stats").max_health and run.get("bugs_this_run") == 0,
		"Sending another leaf should start a fresh run in place."
	)


func _press_escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event)


func _physics_frames(count: int) -> void:
	for _frame in range(count):
		await physics_frame


func _wait_until(condition: Callable) -> void:
	var give_up := Time.get_ticks_msec() + 5000
	while not condition.call() and Time.get_ticks_msec() < give_up:
		await process_frame


func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition
