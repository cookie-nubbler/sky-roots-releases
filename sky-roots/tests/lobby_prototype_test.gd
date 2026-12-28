extends SceneTree

const TEST_SAVE_PATH := "user://lobby_prototype_test.cfg"
const RUN_SCENE := "res://scenes/root_rooms_prototype.tscn"
const LOBBY_SCENE := "res://scenes/lobby_prototype.tscn"


func _initialize() -> void:
	var absolute_save_path := ProjectSettings.globalize_path(TEST_SAVE_PATH)
	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(absolute_save_path)
	var lobby_scene := load("res://scenes/lobby_prototype.tscn") as PackedScene
	var lobby := lobby_scene.instantiate()
	root.add_child(lobby)
	current_scene = lobby
	call_deferred("_run_checks", lobby, absolute_save_path)


func _run_checks(lobby: Node, absolute_save_path: String) -> void:
	await process_frame
	var root_prototype: Node = lobby.get_node(
		"LobbyView/LobbyViewport/RootSystemPrototype"
	)
	root_prototype.set("meta_save_path", TEST_SAVE_PATH)
	root_prototype.set("meta_skill_points", 5)
	root_prototype.set("meta_total_fertilizer", 5)
	var seeded_nodes: Array[String] = ["seed"]
	root_prototype.set("unlocked_meta_nodes", seeded_nodes)
	var trunk: Dictionary = root_prototype.call("_meta_node_by_id", "trunk")
	var trunk_screen_position: Vector2 = (
		root_prototype.call("_meta_node_position", trunk)
		+ root_prototype.get("camera_offset")
	)
	root_prototype.call("_handle_meta_tree_click", trunk_screen_position)
	if not _expect(
		root_prototype.get("meta_skill_points") == 4
		and root_prototype.get("unlocked_meta_nodes").has("trunk"),
		"The lobby should spend fertilizer on a permanent tree branch."
	):
		return

	if not _check_tree_growth(root_prototype) or not _check_surface(root_prototype) or not _check_critters() or not _check_moles():
		return
	if not _check_tree_picker(lobby, root_prototype):
		return

	var loam_toggle: Rect2 = root_prototype.call("_lobby_soil_toggle_rect", 1)
	var toggle_event := InputEventMouseButton.new()
	toggle_event.button_index = MOUSE_BUTTON_LEFT
	toggle_event.pressed = true
	toggle_event.position = loam_toggle.get_center()
	root_prototype.call("_handle_lobby_input", toggle_event)
	if not _expect(
		root_prototype.get("soil_options_enabled")["loam"],
		"The lobby soil control should toggle the selected effect."
	):
		return
	var configured_soil_features: Array = root_prototype.get("soil_features").duplicate(true)
	var start_button: Button = lobby.get_node("StartRunButton")
	if not _expect(start_button.disabled == false, "The lobby should allow starting a run."):
		return
	start_button.pressed.emit()
	await _wait_for_scene(RUN_SCENE)
	if not _expect(
		current_scene != null and current_scene.scene_file_path == "res://scenes/root_rooms_prototype.tscn",
		"Starting a run from the lobby should open the rooms prototype."
	):
		return
	var run_root: Node = current_scene.get_node(
		"RootView/RootViewport/RootSystemPrototype"
	)
	var run_rooms: Node = current_scene.get_node(
		"RoomsView/RoomsViewport/UndergroundRoomsPrototype"
	)
	if not _expect(
		run_root.get("soil_features") == configured_soil_features
		and run_root.get("soil_options_enabled")["loam"],
		"Lobby soil placement and enabled modifiers should carry into the run."
	):
		return
	run_root.set("meta_save_path", TEST_SAVE_PATH)
	run_root.call("_load_meta_progression")
	run_rooms.set("floor_number", 3)
	run_rooms.call("_finish_run", "death")
	if not await _leave_end_screen():
		return
	if not _expect(
		current_scene != null and current_scene.scene_file_path == "res://scenes/lobby_prototype.tscn",
		"A death should lead back to the lobby."
	):
		return
	var returned_lobby_root: Node = current_scene.get_node(
		"LobbyView/LobbyViewport/RootSystemPrototype"
	)
	returned_lobby_root.set("meta_save_path", TEST_SAVE_PATH)
	returned_lobby_root.call("_load_meta_progression")
	if not _expect(
		returned_lobby_root.get("meta_skill_points") == 9
		and returned_lobby_root.get("meta_total_fertilizer") == 10,
		"Death should pay the floor reached, plus one each for rocks and loam."
	):
		return
	var returned_start_button: Button = current_scene.get_node("StartRunButton")
	returned_start_button.pressed.emit()
	await _wait_for_scene(RUN_SCENE)
	var win_root: Node = current_scene.get_node(
		"RootView/RootViewport/RootSystemPrototype"
	)
	var win_rooms: Node = current_scene.get_node(
		"RoomsView/RoomsViewport/UndergroundRoomsPrototype"
	)
	win_root.set("meta_save_path", TEST_SAVE_PATH)
	win_root.call("_load_meta_progression")
	win_rooms.set("floor_number", 6)
	win_rooms.set("debug_doors_unlocked", true)
	var rooms: Array = win_rooms.get("rooms")
	var exit_room: Dictionary = rooms[0]
	exit_room["special_type"] = "exit"
	rooms[0] = exit_room
	win_rooms.set("rooms", rooms)
	win_rooms.set("player_position", Vector2.ZERO)
	win_rooms.call("_try_enter_door")
	if not await _leave_end_screen():
		return
	if not _expect(
		current_scene != null and current_scene.scene_file_path == "res://scenes/lobby_prototype.tscn",
		"A victory should also lead back to the lobby."
	):
		return
	var victory_lobby_root: Node = current_scene.get_node(
		"LobbyView/LobbyViewport/RootSystemPrototype"
	)
	victory_lobby_root.set("meta_save_path", TEST_SAVE_PATH)
	victory_lobby_root.call("_load_meta_progression")
	if not _expect(
		victory_lobby_root.get("meta_skill_points") == 16
		and victory_lobby_root.get("meta_total_fertilizer") == 17,
		"Victory should pay the final floor reached, plus one for the default rocks."
	):
		return
	DirAccess.remove_absolute(absolute_save_path)
	quit()


# Scene changes wait until the transition has covered the screen.
func _wait_for_scene(path: String) -> void:
	var give_up := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < give_up:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == path:
			break
	await process_frame


# Checks that the end screen shows up, then takes its way back to the lobby.
func _leave_end_screen() -> bool:
	var end_screen: CanvasLayer = current_scene.get("run_menus").get("end_screen")
	var give_up := Time.get_ticks_msec() + 5000
	while not end_screen.visible and Time.get_ticks_msec() < give_up:
		await process_frame
	if not _expect(end_screen.visible, "The end of a run should open its end screen."):
		return false
	end_screen.call("skip_reveal")
	(end_screen.get("tree_button") as Button).pressed.emit()
	await _wait_for_scene(LOBBY_SCENE)
	return true


# Every fourth upgrade thickens the trunk, only repeatables grow leaves, thin branches sway
# more, and animals move in as the tree grows.
func _check_tree_growth(root_prototype: Node) -> bool:
	var owned: Array[String] = root_prototype.get("unlocked_meta_nodes")
	var levels: Dictionary = root_prototype.get("repeat_levels")
	var three_grown: Array[String] = ["seed", "trunk", "silk_guard", "extra_shoot"]
	root_prototype.set("unlocked_meta_nodes", three_grown)
	root_prototype.set("repeat_levels", {})
	var stage_before: int = root_prototype.call("_trunk_stage")
	var bare_leaves: int = root_prototype.call("_collect_leaf_sprays").size()
	root_prototype.set("repeat_levels", {"thicker_bark": 1})
	var stage_after: int = root_prototype.call("_trunk_stage")
	var grown_leaves: int = root_prototype.call("_collect_leaf_sprays").size()
	var early_residents: Dictionary = root_prototype.call("_find_resident_homes")
	var counts: Dictionary = root_prototype.call("_spray_counts")
	var leafy_everywhere: bool = ["silk_guard", "extra_shoot", "thicker_bark"].all(
		func(id: String) -> bool: return counts.get(id, 0.0) > 0.0
	)
	root_prototype.set("repeat_levels", {"thicker_bark": 5, "supple_stem": 5, "reach_health": 5, "richer_soil": 5})
	var full_leaves: int = root_prototype.call("_collect_leaf_sprays").size()
	var late_residents: Dictionary = root_prototype.call("_find_resident_homes")
	root_prototype.call("_set_sway_joints")
	var sway: RefCounted = root_prototype.get("sway")
	for step in range(20):
		sway.call("update", 1.0, 1.7)
	var trunk_bend: float = sway.call("at", Vector2(1200.0, 212.0)).length()
	var limb_bend: float = sway.call("at", Vector2(1096.0, 166.0)).length()
	var shoot_bend: float = sway.call("at", Vector2(1006.0, 132.0)).length()
	root_prototype.set("unlocked_meta_nodes", owned)
	root_prototype.set("repeat_levels", levels)
	return (
		_expect(stage_before == 0 and stage_after == 1, "The fourth upgrade should thicken the trunk.")
		and _expect(bare_leaves == 0 and grown_leaves > 0, "Only repeatable upgrades should grow leaves.")
		and _expect(leafy_everywhere, "A repeatable level should add leaves all over the tree.")
		and _expect(full_leaves > grown_leaves * 4, "More repeatable levels should grow many more leaves.")
		and _expect(trunk_bend < limb_bend and limb_bend < shoot_bend, "Weaker branches should sway more.")
		and _expect(shoot_bend < 7.0, "The sway should stay small enough to click a bud.")
		and _expect(early_residents.keys() == ["bluetit"], "Only the first animal should live in a young tree.")
		and _expect(late_residents.has("owl"), "An owl should live in a tree with many upgrades.")
	)


# The bumpy ground is decoration, so it may never hide soil where roots can grow.
func _check_surface(root_prototype: Node) -> bool:
	var soil_line: float = root_prototype.get("SOIL_LINE_Y")
	var heights: Dictionary = {}
	for x in range(0, 2401, 5):
		var height: float = root_prototype.call("_surface_y", float(x))
		heights[roundi(height)] = true
		if not _expect(height < soil_line, "The surface should stay above the soil line at x %d." % x):
			return false
	return _expect(heights.size() > 8, "The surface should be irregular.")


func _check_critters() -> bool:
	var critters: RefCounted = load("res://scripts/surface_critters.gd").new()
	var far_left := Rect2(0.0, 0.0, 900.0, 600.0)
	var away := Rect2(700.0, 0.0, 900.0, 600.0)
	critters.call("update", 0.1, away)
	if not _expect(_all_critters(critters, "idle"), "Animals should wait at the far left."):
		return false
	for step in range(80):
		critters.call("update", 0.1, far_left)
	if not _expect(_all_critters(critters, "gone"), "Animals should run away when they are watched."):
		return false
	for step in range(300):
		critters.call("update", 0.1, away)
	return _expect(_all_critters(critters, "idle"), "Animals should come back once nobody is looking.")


# Over a few minutes every mole should be seen eating or working, and some go outside.
func _check_moles() -> bool:
	var moles: RefCounted = load("res://scripts/moles.gd").new()
	var seen := {}
	for step in range(1200):
		moles.call("update", 0.1)
		for state: String in moles.call("states"):
			seen[state] = true
	var roots: Node = load("res://scripts/root_system_prototype.gd").new()
	var expected := 0
	for modifier: Dictionary in roots.get("SOIL_MODIFIERS"):
		expected += int(modifier["count"])
	var burrow: Rect2 = moles.get("BURROW")
	for map_index in range(40):
		roots.call("_build_soil_features")
		var features: Array = roots.get("soil_features")
		if not _expect(features.size() == expected, "Keeping the burrow clear should not remove rocks or loam."):
			roots.free()
			return false
		for feature: Dictionary in features:
			var spot: Vector2 = feature["position"]
			if not _expect(
				spot.distance_to(spot.clamp(burrow.position, burrow.end)) > float(feature["radius"]),
				"Rocks and loam should not cover the moles' burrow."
			):
				roots.free()
				return false
	roots.free()
	return _expect(
		seen.has("foraging") and seen.has("eating") and seen.has("digging"),
		"Moles should dig, look for food and eat. Seen: %s" % str(seen.keys())
	)


func _all_critters(critters: RefCounted, state: String) -> bool:
	return critters.call("states").all(func(current: String) -> bool: return current == state)


func _check_tree_picker(lobby: Node, root_prototype: Node) -> bool:
	var picker: Control = null
	for child in lobby.get_children():
		if child.has_method("show_tree"):
			picker = child
	if not _expect(picker != null, "The lobby should show the tree picker."):
		return false
	var closed_rect := picker.get_rect()
	for node: Dictionary in root_prototype.get_script().get_script_constant_map()["META_TREE_NODES"]:
		var bud: Vector2 = root_prototype.call("_meta_node_position", node) + root_prototype.get("camera_offset")
		if not _expect(not closed_rect.has_point(bud), "The closed tree picker should not cover the %s bud." % node["id"]):
			return false

	var points: int = root_prototype.get("meta_skill_points")
	var total: int = root_prototype.get("meta_total_fertilizer")
	picker.call("show_tree", "cherry")
	if not _expect(
		not picker.call("press_action") and root_prototype.get("selected_tree") == "oak",
		"The Cherry Blossom should not be sold for less than its price."
	):
		return false
	root_prototype.set("meta_skill_points", 6)
	root_prototype.set("meta_total_fertilizer", total + 6 - points)
	if not _expect(
		picker.call("press_action")
		and root_prototype.get("selected_tree") == "cherry"
		and root_prototype.get("meta_skill_points") == 1,
		"The picker should buy the Cherry Blossom and grow it."
	):
		return false
	picker.call("show_tree", "willow")
	if not _expect(
		not picker.call("press_action") and root_prototype.get("selected_tree") == "cherry",
		"The Weeping Willow should stay locked until its feat is done."
	):
		return false
	picker.call("show_tree", "oak")
	if not _expect(
		picker.call("press_action") and root_prototype.get("selected_tree") == "oak",
		"The picker should switch back to an unlocked tree."
	):
		return false

	# Leave the lobby as the later checks expect it.
	picker.set("open", false)
	var no_trees: Array[String] = []
	root_prototype.set("bought_trees", no_trees)
	root_prototype.set("meta_skill_points", points)
	root_prototype.set("meta_total_fertilizer", total)
	return root_prototype.call(
		"_save_meta_progression", points, root_prototype.get("unlocked_meta_nodes"), total
	)


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	var absolute_save_path := ProjectSettings.globalize_path(TEST_SAVE_PATH)
	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(absolute_save_path)
	push_error(message)
	quit(1)
	return false
