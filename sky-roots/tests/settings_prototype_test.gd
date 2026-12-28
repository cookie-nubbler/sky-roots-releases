extends SceneTree

const GameSettings := preload("res://scripts/game_settings.gd")
const TEST_PATH := "user://settings_prototype_test.cfg"


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	await process_frame
	GameSettings.save_path = TEST_PATH
	GameSettings.reset_settings()
	GameSettings.reset_bindings()

	if not _expect(
		InputMap.has_action("move_up")
		and GameSettings.binding("move_up") is InputEventKey
		and (GameSettings.binding("move_up") as InputEventKey).keycode == KEY_W
		and GameSettings.binding("attack") is InputEventMouseButton
		and (GameSettings.binding("attack") as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT,
		"Default bindings should be registered in the input map."
	):
		return

	# Saved values come back after a reload.
	GameSettings.set_value("shake", 0.25)
	var saved := ConfigFile.new()
	if not _expect(
		saved.load(TEST_PATH) == OK and is_equal_approx(saved.get_value("settings", "shake"), 0.25),
		"Changing a setting should save it."
	):
		return
	saved.set_value("settings", "shake", 0.75)
	saved.set_value("settings", "aim_mode", 1)
	saved.set_value("settings", "volume", "loud")
	saved.save(TEST_PATH)
	GameSettings.load_saved()
	if not _expect(
		is_equal_approx(GameSettings.value("shake"), 0.75)
		and GameSettings.value("aim_mode") == 1
		and is_equal_approx(GameSettings.value("volume"), 1.0),
		"Loading should bring back saved values and ignore wrongly typed ones."
	):
		return
	GameSettings.reset_settings()

	# Sliders and choices are clamped to their range.
	GameSettings.set_value("volume", 3.0)
	var volume_high: float = GameSettings.value("volume")
	GameSettings.set_value("shake", -2.0)
	var shake_low: float = GameSettings.value("shake")
	GameSettings.set_value("aim_mode", 9)
	var aim_high: int = GameSettings.value("aim_mode")
	if not _expect(
		is_equal_approx(volume_high, 1.0) and is_equal_approx(shake_low, 0.0) and aim_high == 2,
		"Sliders should clamp to 0..1 and choices to their option range."
	):
		return
	GameSettings.reset_settings()

	# A free key can be bound.
	var free_result := GameSettings.rebind("dash", _key(KEY_G))
	if not _expect(
		free_result == "dash" and GameSettings.binding_text("dash") == "G",
		"A free key should bind to the action without swapping."
	):
		return

	# A used key swaps both actions.
	var swap_result := GameSettings.rebind("interact", _key(KEY_M))
	if not _expect(
		swap_result == "room_map"
		and GameSettings.binding_text("interact") == "M"
		and GameSettings.binding_text("room_map") == "E",
		"Binding a used key should swap the two actions."
	):
		return

	# Escape and number keys are refused.
	var escape_result := GameSettings.rebind("dash", _key(KEY_ESCAPE))
	var number_result := GameSettings.rebind("dash", _key(KEY_1))
	if not _expect(
		escape_result == "" and number_result == "" and GameSettings.binding_text("dash") == "G",
		"Escape and number keys should be refused and leave the binding alone."
	):
		return

	# Mouse buttons can be bound, but wheel buttons cannot.
	var middle := InputEventMouseButton.new()
	middle.button_index = MOUSE_BUTTON_MIDDLE
	middle.pressed = true
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	var middle_result := GameSettings.rebind("dash", middle)
	var wheel_result := GameSettings.rebind("dash", wheel)
	if not _expect(
		middle_result == "dash"
		and GameSettings.binding_text("dash") == "Middle click"
		and wheel_result == "",
		"A mouse button should bind, and the wheel should be refused."
	):
		return

	GameSettings.reset_bindings()
	if not _expect(
		GameSettings.binding_text("dash") == "Space"
		and GameSettings.binding_text("interact") == "E"
		and GameSettings.binding_text("room_map") == "M"
		and GameSettings.binding_text("attack") == "Left click"
		and GameSettings.binding_text("parry") == "Right click",
		"Resetting bindings should restore every default."
	):
		return

	# Two actions saved with the same input fall back to all defaults.
	saved = ConfigFile.new()
	saved.set_value("keys", "move_up", "key:%d" % KEY_S)
	saved.set_value("keys", "move_down", "key:%d" % KEY_S)
	saved.save(TEST_PATH)
	GameSettings.load_saved()
	if not _expect(
		GameSettings.binding_text("move_up") == "W" and GameSettings.binding_text("move_down") == "S",
		"Duplicate saved bindings should fall back to the defaults."
	):
		return

	# Rebinding a map key in the underground rooms scene changes which key toggles the map.
	var scene := load("res://scenes/underground_rooms_prototype.tscn") as PackedScene
	var prototype := scene.instantiate()
	root.add_child(prototype)
	await process_frame
	prototype.call("_start_run", 1937)
	prototype.set("floor_choice_pending", false)
	GameSettings.rebind("room_map", _key(KEY_N))
	var expanded_before: bool = prototype.get("map_expanded")
	prototype.call("_unhandled_input", _key(KEY_M))
	if not _expect(
		prototype.get("map_expanded") == expanded_before,
		"The old map key should do nothing after rebinding."
	):
		return
	prototype.call("_unhandled_input", _key(KEY_N))
	if not _expect(
		prototype.get("map_expanded") != expanded_before,
		"The new map key should toggle the map."
	):
		return

	GameSettings.reset_bindings()
	GameSettings.reset_settings()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	print("Settings checks passed.")
	quit()


func _key(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code as Key
	event.pressed = true
	return event


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
