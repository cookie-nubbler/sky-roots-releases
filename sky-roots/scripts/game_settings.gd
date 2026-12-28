extends RefCounted
## Player settings and key bindings. Fully static, so any script can preload it.

static var save_path := "user://settings.cfg"

const SETTINGS: Array[Dictionary] = [
	{"id": "volume", "section": "Sound", "label": "Volume", "kind": "slider", "default": 1.0, "hint": "How loud the game is."},
	{"id": "shake", "section": "Screen", "label": "Screen shake", "kind": "slider", "default": 1.0, "hint": "How strongly the screen shakes on hits."},
	{"id": "hit_pause", "section": "Screen", "label": "Pause on hits", "kind": "toggle", "default": true, "hint": "A tiny freeze when a hit lands."},
	{"id": "quick_transitions", "section": "Screen", "label": "Quick transitions", "kind": "toggle", "default": false, "hint": "Short fades instead of moving soil."},
	{"id": "fullscreen", "section": "Screen", "label": "Full screen", "kind": "toggle", "default": false, "hint": "Fill the whole screen."},
	{"id": "vsync", "section": "Screen", "label": "Match screen refresh rate", "kind": "toggle", "default": true, "hint": "Stops the picture from tearing."},
	{"id": "aim_mode", "section": "Play", "label": "Movement and aiming", "kind": "choice", "default": 0, "hint": "How the sword points.", "options": ["Mouse aim", "Last moved direction", "Tank controls"]},
	{"id": "focus_pause", "section": "Play", "label": "Pause when the window loses focus", "kind": "toggle", "default": true, "hint": "Pause when you click away."},
]

const ACTIONS: Array[Dictionary] = [
	{"id": "move_up", "group": "Move", "label": "Up", "key": KEY_W},
	{"id": "move_down", "group": "Move", "label": "Down", "key": KEY_S},
	{"id": "move_left", "group": "Move", "label": "Left", "key": KEY_A},
	{"id": "move_right", "group": "Move", "label": "Right", "key": KEY_D},
	{"id": "attack", "group": "Fight", "label": "Attack", "mouse": MOUSE_BUTTON_LEFT},
	{"id": "parry", "group": "Fight", "label": "Parry or Root Whip", "mouse": MOUSE_BUTTON_RIGHT},
	{"id": "dash", "group": "Fight", "label": "Dash", "key": KEY_SPACE},
	{"id": "ability", "group": "Fight", "label": "Tree ability", "key": KEY_Q},
	{"id": "interact", "group": "Explore", "label": "Use a door or stairs", "key": KEY_E},
	{"id": "room_map", "group": "Explore", "label": "Resize the room map", "key": KEY_M},
	{"id": "flip_root", "group": "Roots", "label": "Flip the root", "key": KEY_F},
	{"id": "previous_root", "group": "Roots", "label": "Previous root", "key": KEY_Z},
	{"id": "next_root", "group": "Roots", "label": "Next root", "key": KEY_X},
	{"id": "prune", "group": "Roots", "label": "Prune an end root", "key": KEY_C},
	{"id": "debug_doors", "group": "Debug", "label": "Unlock all doors", "key": KEY_F3},
]

# These keys have fixed uses and cannot be bound.
const RESERVED_KEYS := [KEY_ESCAPE, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]

static var _values: Dictionary = {}


static func _static_init() -> void:
	for entry in SETTINGS:
		_values[entry["id"]] = entry["default"]
	for action in ACTIONS:
		var action_id: String = action["id"]
		if not InputMap.has_action(action_id):
			InputMap.add_action(action_id)
		_set_event(action_id, _default_event(action))
	load_saved()


static func value(id: String) -> Variant:
	if not _values.has(id):
		push_error("Unknown setting: " + id)
		return null
	return _values[id]


static func set_value(id: String, next: Variant) -> void:
	var found := definition(id)
	if found.is_empty():
		push_error("Unknown setting: " + id)
		return
	_values[id] = _normalize(found, next)
	_apply(id)
	_save()


## The definition of one setting (label, kind, default, options), or {} when unknown.
static func definition(id: String) -> Dictionary:
	for entry in SETTINGS:
		if entry["id"] == id:
			return entry
	return {}


static func binding_text(action_id: String) -> String:
	var event := binding(action_id)
	if event is InputEventKey:
		return OS.get_keycode_string((event as InputEventKey).keycode)
	if event is InputEventMouseButton:
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_LEFT:
			return "Left click"
		if button == MOUSE_BUTTON_RIGHT:
			return "Right click"
		if button == MOUSE_BUTTON_MIDDLE:
			return "Middle click"
		if button == MOUSE_BUTTON_XBUTTON1:
			return "Mouse 4"
		if button == MOUSE_BUTTON_XBUTTON2:
			return "Mouse 5"
		return "Mouse %d" % button
	return ""


static func binding(action_id: String) -> InputEvent:
	if not InputMap.has_action(action_id):
		return null
	var events := InputMap.action_get_events(action_id)
	if events.is_empty():
		return null
	return events[0] as InputEvent


## Returns "" when refused. Otherwise returns the action that held this input before (now moved to the old input),
## or action_id itself when nothing was swapped.
static func rebind(action_id: String, event: InputEvent) -> String:
	if _action(action_id).is_empty():
		return ""
	var new_event := _clean_event(event)
	if new_event == null:
		return ""
	var holder := ""
	for action in ACTIONS:
		var other_id: String = action["id"]
		if other_id != action_id and _signature(binding(other_id)) == _signature(new_event):
			holder = other_id
			break
	var old_event := binding(action_id)
	_set_event(action_id, new_event)
	if holder != "":
		_set_event(holder, old_event)
	_save()
	return holder if holder != "" else action_id


static func reset_bindings() -> void:
	for action in ACTIONS:
		_set_event(action["id"], _default_event(action))
	_save()


static func reset_settings() -> void:
	for entry in SETTINGS:
		_values[entry["id"]] = entry["default"]
	_apply_volume()
	_apply_fullscreen()
	_apply_vsync()
	_save()


## Reads the save file. Bad or unknown entries keep their defaults.
static func load_saved() -> void:
	var file := ConfigFile.new()
	if file.load(save_path) != OK:
		_apply_saved()
		return
	for entry in SETTINGS:
		var id: String = entry["id"]
		if file.has_section_key("settings", id):
			var stored: Variant = file.get_value("settings", id)
			if typeof(stored) == typeof(entry["default"]):
				_values[id] = _normalize(entry, stored)
	var loaded := {}
	for action in ACTIONS:
		var action_id: String = action["id"]
		var event := _parse_event(str(file.get_value("keys", action_id, "")))
		loaded[action_id] = event if event != null else _default_event(action)
	if _has_duplicates(loaded):
		loaded.clear()
		for action in ACTIONS:
			loaded[action["id"]] = _default_event(action)
	for action_id in loaded:
		_set_event(action_id, loaded[action_id])
	_apply_saved()


static func _apply_saved() -> void:
	_apply_volume()
	# Window settings are only touched when they differ from the default.
	if value("fullscreen") != _default_of("fullscreen"):
		_apply_fullscreen()
	if value("vsync") != _default_of("vsync"):
		_apply_vsync()


static func _apply(id: String) -> void:
	match id:
		"volume":
			_apply_volume()
		"fullscreen":
			_apply_fullscreen()
		"vsync":
			_apply_vsync()


static func _apply_volume() -> void:
	var volume: float = value("volume")
	AudioServer.set_bus_volume_db(0, linear_to_db(volume))
	AudioServer.set_bus_mute(0, volume <= 0.0)


static func _apply_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.window_get_mode()
	var is_full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	var wanted: bool = value("fullscreen")
	# Leaving full screen only drops to windowed, so a maximized window is kept.
	if wanted and not is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not wanted and is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


static func _apply_vsync() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var wanted: int = DisplayServer.VSYNC_ENABLED if value("vsync") else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != wanted:
		DisplayServer.window_set_vsync_mode(wanted)


static func _save() -> void:
	var file := ConfigFile.new()
	for entry in SETTINGS:
		file.set_value("settings", entry["id"], _values[entry["id"]])
	for action in ACTIONS:
		var action_id: String = action["id"]
		var signature := _signature(binding(action_id))
		if signature != "":
			file.set_value("keys", action_id, signature)
	file.save(save_path)


static func _action(id: String) -> Dictionary:
	for action in ACTIONS:
		if action["id"] == id:
			return action
	return {}


static func _default_of(id: String) -> Variant:
	return definition(id)["default"]


static func _normalize(entry: Dictionary, next: Variant) -> Variant:
	match entry["kind"]:
		"toggle":
			return bool(next)
		"slider":
			return clampf(float(next), 0.0, 1.0)
	var options: Array = entry["options"]
	return clampi(int(next), 0, options.size() - 1)


static func _default_event(action: Dictionary) -> InputEvent:
	if action.has("mouse"):
		return _mouse_event(action["mouse"])
	return _key_event(action["key"])


static func _key_event(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code as Key
	return event


static func _mouse_event(button: int) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button as MouseButton
	return event


## Keys and mouse buttons only. Wheel buttons are refused.
static func _clean_event(event: InputEvent) -> InputEvent:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed:
			return null
		var code := key_event.keycode
		if code == KEY_NONE:
			code = key_event.physical_keycode
		if code == KEY_NONE or RESERVED_KEYS.has(code):
			return null
		return _key_event(code)
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if not mouse_event.pressed:
			return null
		var button := mouse_event.button_index
		if _is_wheel(button) or button == MOUSE_BUTTON_NONE:
			return null
		return _mouse_event(button)
	return null


static func _is_wheel(button: int) -> bool:
	return button >= MOUSE_BUTTON_WHEEL_UP and button <= MOUSE_BUTTON_WHEEL_RIGHT


## Parses "key:<int>" or "mouse:<int>". Returns null when the text is not a usable binding.
static func _parse_event(text: String) -> InputEvent:
	var parts := text.split(":")
	if parts.size() != 2 or not parts[1].is_valid_int():
		return null
	var code := int(parts[1])
	if parts[0] == "key":
		if code == KEY_NONE or RESERVED_KEYS.has(code):
			return null
		return _key_event(code)
	if parts[0] == "mouse":
		if code == MOUSE_BUTTON_NONE or _is_wheel(code):
			return null
		return _mouse_event(code)
	return null


static func _signature(event: InputEvent) -> String:
	if event is InputEventKey:
		return "key:%d" % (event as InputEventKey).keycode
	if event is InputEventMouseButton:
		return "mouse:%d" % (event as InputEventMouseButton).button_index
	return ""


static func _has_duplicates(events: Dictionary) -> bool:
	var seen := {}
	for action_id in events:
		var signature := _signature(events[action_id])
		if seen.has(signature):
			return true
		seen[signature] = true
	return false


static func _set_event(action_id: String, event: InputEvent) -> void:
	InputMap.action_erase_events(action_id)
	if event != null:
		InputMap.action_add_event(action_id, event)
