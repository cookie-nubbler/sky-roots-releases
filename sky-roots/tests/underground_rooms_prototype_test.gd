extends SceneTree


func _initialize() -> void:
	var prototype_scene := load("res://scenes/underground_rooms_prototype.tscn") as PackedScene
	var prototype := prototype_scene.instantiate()
	root.add_child(prototype)
	call_deferred("_run_checks", prototype)


func _run_checks(prototype: Node) -> void:
	await process_frame
	prototype.call("_start_run", 1937)
	var prepared_options: Array = prototype.get("prepared_floor_options")
	if not _expect(
		prepared_options.size() == 6,
		"A run should pre-generate its starting floor, branch floors, and final boss floor."
	):
		return
	var expected_branch_counts := [1, 2, 3, 4, 5, 1]
	for depth in range(1, prepared_options.size()):
		if not _expect(
			prepared_options[depth].size() == expected_branch_counts[depth],
			"Each floor depth should pre-generate the requested number of route options."
		):
			return
		for floor_option in prepared_options[depth]:
			var content_is_valid: bool = (
				["challenge", "treasure", "none"].has(floor_option["content_type"])
				if depth < prepared_options.size() - 1
				else floor_option["content_type"] == "final_boss"
			)
			if not _expect(
				floor_option["rooms"].size() >= 5
				and floor_option["rooms"].size() <= 7
				and content_is_valid
				and _has_special_rooms(floor_option["rooms"]),
				"Every branch option should have a valid floor type and guaranteed exit stairs."
			):
				return
	if not _expect(
		prepared_options[5][0]["is_final_boss_floor"],
		"The final single route should be marked as a boss-floor placeholder."
	):
		return
	prototype.set("floor_choice_pending", true)
	var start_node: Rect2 = prototype.call("_floor_web_node_rect", 0, 0)
	var next_node: Rect2 = prototype.call("_floor_web_node_rect", 1, 0)
	var later_node: Rect2 = prototype.call("_floor_web_node_rect", 4, 4)
	var next_indices: Array = prototype.call("_floor_web_option_indices", 1)
	var widest_indices: Array = prototype.call("_floor_web_option_indices", 4)
	var final_indices: Array = prototype.call("_floor_web_option_indices", 5)
	var hovered_node: Dictionary = prototype.call(
		"_floor_web_hovered_node",
		next_node.get_center()
	)
	var hovered_children: Array = prototype.call(
		"_floor_web_child_indices",
		hovered_node["depth"],
		hovered_node["option"]
	)
	if not _expect(
		next_indices.size() == 2
		and widest_indices.size() == 5
		and final_indices.size() == 1
		and start_node.position.y < next_node.position.y
		and next_node.position.y < later_node.position.y,
		"The downward floor web should widen to five choices before converging on one final boss."
	):
		return
	if not _expect(
		hovered_node["depth"] == 1
		and hovered_node["option"] == 0
		and hovered_children == [0, 1],
		"Hovering a floor should identify and highlight its two children."
	):
		return
	for depth in range(4):
		for parent_index in range(expected_branch_counts[depth]):
			var children: Array = prototype.call(
				"_floor_web_child_indices",
				depth,
				parent_index
			)
			if not _expect(
				children.size() == 2
				and children[0] == parent_index
				and children[1] == parent_index + 1,
				"Each non-final floor option should connect to only its two nodes below."
			):
				return
	prototype.queue_redraw()
	await process_frame
	prototype.set("floor_choice_pending", false)
	var camera: Camera2D = prototype.get_node("Camera2D")
	var compact_map_scale: float = prototype.call("_room_map_scale")
	var map_toggle := InputEventKey.new()
	map_toggle.keycode = KEY_M
	map_toggle.pressed = true
	prototype.call("_unhandled_input", map_toggle)
	if not _expect(
		prototype.get("map_expanded")
		and is_equal_approx(prototype.call("_room_map_scale"), compact_map_scale / 0.72),
		"M should expand the compact map to its previous display size."
	):
		return
	prototype.call("_unhandled_input", map_toggle)
	if not _expect(
		not prototype.get("map_expanded"),
		"M should toggle the map back to compact mode."
	):
		return
	var visible_size: Vector2 = prototype.get_viewport_rect().size / camera.zoom
	var camera_center: Vector2 = camera.get_screen_center_position()
	if not _expect(
		not prototype.call("_is_enemy_offscreen", camera_center + Vector2(10.0, 0.0)),
		"Enemies in the camera view should not get edge indicators."
	):
		return
	var offscreen_target := camera_center + Vector2(visible_size.x, 0.0)
	if not _expect(
		prototype.call("_is_enemy_offscreen", offscreen_target),
		"Enemies beyond the camera view should get an edge indicator."
	):
		return
	var indicator_position: Vector2 = prototype.call(
		"_offscreen_indicator_position",
		offscreen_target
	)
	var indicator_offset: Vector2 = indicator_position - camera_center
	var indicator_edge: Vector2 = visible_size * 0.5 - Vector2(24.0, 24.0) / camera.zoom.x
	if not _expect(
		indicator_offset.x > 0.0
		and is_equal_approx(indicator_offset.x, indicator_edge.x)
		and absf(indicator_offset.y) < 0.01,
		"An offscreen enemy indicator should point toward the enemy and sit inside the screen edge."
	):
		return

	var rooms: Array = prototype.get("rooms")
	if not _expect(
		rooms.size() >= 5 and rooms.size() <= 7,
		"Each run should generate between five and seven rooms."
	):
		return
	if not _expect(_all_rooms_reachable(rooms), "Every generated room should be reachable."):
		return
	if not _expect(_has_special_rooms(rooms), "Each floor should guarantee its exit room."):
		return

	var initial_layout: Array[Vector2i] = []
	var initial_sizes: Array[Vector2] = []
	var initial_doors: Array = []
	var has_multiple_north_doors := false
	var has_varied_room_sizes := false
	var first_room_size: Vector2 = rooms[0]["size"]
	for room in rooms:
		initial_layout.append(room["grid"])
		initial_sizes.append(room["size"])
		initial_doors.append(room["doors"].duplicate(true))
		var side_counts := {"N": 0, "E": 0, "S": 0, "W": 0}
		var map_box_size: Vector2 = prototype.call("_room_map_box_size", room, 1.0)
		var expected_map_box_size := Vector2(
			30.0 * room["size"].x / 880.0,
			22.0 * room["size"].y / 500.0
		)
		if not _expect(
			map_box_size.is_equal_approx(expected_map_box_size),
			"The room-map footprint should reflect each irregular room's actual size."
		):
			return
		var enemy_positions: Array = room["enemy_positions"]
		if not _expect(
			enemy_positions.size() == room["enemy_types"].size()
			and enemy_positions.size() == room["starting_enemy_count"]
			and enemy_positions.size() == mini(5, 2 + int(room["depth"]) / 2) * 2,
			"Each room should have double its previous starting enemy count and valid placements."
		):
			return
		for position in enemy_positions:
			var room_size: Vector2 = room["size"]
			if not _expect(
				absf(position.x) < room_size.x * 0.4
				and absf(position.y) < room_size.y * 0.4,
				"Enemy spawn points should stay inside their irregular chambers."
			):
				return
		for door in room["doors"]:
			side_counts[door["direction"]] += 1
		if side_counts["N"] >= 2:
			has_multiple_north_doors = true
		if not _expect(
			room["doors"].size() <= 4
			and side_counts["N"] <= 2
			and side_counts["E"] <= 2
			and side_counts["S"] <= 2
			and side_counts["W"] <= 2,
			"Rooms may have at most four connections and two doors per wall."
		):
			return
		if room["size"] != first_room_size:
			has_varied_room_sizes = true
		var base_size: Vector2 = room["base_size"]
		var expected_width := base_size.x * (
			2.0 if side_counts["N"] >= 2 or side_counts["S"] >= 2 else 1.0
		)
		var expected_height := base_size.y * (
			2.0 if side_counts["E"] >= 2 or side_counts["W"] >= 2 else 1.0
		)
		if not _expect(
			is_equal_approx(room["size"].x, expected_width)
			and is_equal_approx(room["size"].y, expected_height),
			"Rooms with multiple same-side doors should double their size along that wall."
		):
			return
	if not _expect(
		has_multiple_north_doors,
		"At least one chamber should have multiple exits on the same side."
	):
		return
	if not _expect(has_varied_room_sizes, "Chamber sizes should vary within a run."):
		return

	prototype.call("_generate_dungeon", 1937)
	var repeated_rooms: Array = prototype.get("rooms")
	if not _expect(repeated_rooms.size() == rooms.size(), "A seed should reproduce its room count."):
		return
	for index in range(rooms.size()):
		if not _expect(
			initial_layout[index] == repeated_rooms[index]["grid"]
			and initial_sizes[index] == repeated_rooms[index]["size"]
			and initial_doors[index] == repeated_rooms[index]["doors"],
			"The same seed should reproduce room sizes, layout, and connections."
		):
			return

	var saw_five_rooms := false
	var saw_seven_rooms := false
	var saw_disconnected_touching_pair := false
	var saw_missing_challenge := false
	var saw_missing_treasure := false
	var saw_none_floor := false
	var saw_challenge_floor := false
	var saw_treasure_floor := false
	for seed in range(64):
		prototype.call("_generate_dungeon", seed)
		var generated_rooms: Array = prototype.get("rooms")
		if not _expect(
			generated_rooms.size() >= 5 and generated_rooms.size() <= 7,
			"Generated run sizes must stay between five and seven rooms."
		):
			return
		saw_five_rooms = saw_five_rooms or generated_rooms.size() == 5
		saw_seven_rooms = saw_seven_rooms or generated_rooms.size() == 7
		if not _expect(
			_all_rooms_reachable(generated_rooms),
			"Offshoots and skipped touching links must not disconnect the dungeon."
		):
			return
		for generated_room in generated_rooms:
			var is_challenge: bool = generated_room["special_type"] == "challenge"
			var min_waves := 2 if is_challenge else 1
			var max_waves := 3 if is_challenge else 2
			if not _expect(
				generated_room["reinforcement_wave_limit"] >= min_waves
				and generated_room["reinforcement_wave_limit"] <= max_waves,
				"Rooms should randomly choose one or two reinforcement waves; challenge rooms get one more."
			):
				return
		if not _expect(
			_has_special_rooms(generated_rooms),
			"Every generated floor should contain exactly one exit."
		):
			return
		var special_types: Array[String] = []
		for generated_room in generated_rooms:
			if generated_room["special_type"] != "normal":
				special_types.append(generated_room["special_type"])
		saw_missing_challenge = saw_missing_challenge or not special_types.has("challenge")
		saw_missing_treasure = saw_missing_treasure or not special_types.has("treasure")
		var content_type: String = prototype.call("_floor_content_type")
		saw_none_floor = saw_none_floor or content_type == "none"
		saw_challenge_floor = saw_challenge_floor or content_type == "challenge"
		saw_treasure_floor = saw_treasure_floor or content_type == "treasure"
		if not _expect(
			_all_links_adjacent_and_directional(prototype, generated_rooms),
			"Doors must lead only to correctly oriented orthogonal or diagonal neighbors."
		):
			return
		if not _expect(
			_door_offsets_match_map_order(generated_rooms),
			"Same-wall door offsets should follow their destination rooms' map order."
		):
			return
		if not _expect(
			generated_rooms[generated_rooms.size() - 1]["doors"].size() == 1,
			"Some generated rooms should be dead ends instead of every room having multiple exits."
		):
			return
		saw_disconnected_touching_pair = (
			saw_disconnected_touching_pair or _has_touching_unconnected_rooms(generated_rooms)
		)
		if not _expect(
			_map_diagonals_are_at_most_one_to_one(prototype, generated_rooms),
			"Diagonal room-map links should not be steeper than 1:1."
		):
			return
	if not _expect(
		saw_five_rooms and saw_seven_rooms,
		"Room count should vary across seeds and include both ends of the five-to-seven range."
	):
		return
	if not _expect(
		saw_missing_challenge
		and saw_missing_treasure
		and saw_none_floor
		and saw_challenge_floor
		and saw_treasure_floor,
		"Challenge and treasure rooms should be optional; floors should also include none."
	):
		return
	if not _expect(
		saw_disconnected_touching_pair,
		"Some touching chambers should remain unconnected rather than automatically linking."
	):
		return

	prototype.call("_start_run", 1937)
	var camera_zoom: Vector2 = camera.zoom
	rooms = prototype.get("rooms")
	var start_room: Dictionary = rooms[0]
	var start_door: Dictionary = start_room["doors"][0]
	var door_position: Vector2 = prototype.call("_door_position", start_door, start_room)
	var limits: Vector2 = start_room["size"] * 0.5 - Vector2(28.0, 28.0)
	prototype.set(
		"player_position",
		Vector2(clampf(door_position.x, -limits.x, limits.x), clampf(door_position.y, -limits.y, limits.y))
	)
	if not _expect(
		not prototype.call("_try_enter_door"),
		"An uncleared room should keep its doorways locked."
	):
		return

	var starting_enemy_count: int = prototype.call("_active_enemy_count")
	var reinforcement_threshold := ceili(float(starting_enemy_count) * 2.0 / 3.0)
	var initial_enemies: Array[PrototypeEnemy] = []
	for child in prototype.get_children():
		if child is PrototypeEnemy and not child.is_queued_for_deletion():
			initial_enemies.append(child)
	for index in range(reinforcement_threshold):
		initial_enemies[index].take_damage(999)
	prototype.call("_refresh_room_clear_state")
	var first_wave_count: int = rooms[0]["stage_enemy_count"]
	var wave_limit: int = rooms[0]["reinforcement_wave_limit"]
	if not _expect(
		rooms[0]["reinforcement_waves_spawned"] == 1
		and wave_limit >= 1
		and wave_limit <= 2
		and first_wave_count >= 2
		and first_wave_count <= 3
		and prototype.call("_active_enemy_count_for_stage", 1) == first_wave_count,
		"Defeating two-thirds should silently drop the first wave, with one or two waves chosen for the room."
	):
		return

	for wave_number in range(1, wave_limit + 1):
		var wave_enemies: Array[PrototypeEnemy] = []
		for child in prototype.get_children():
			if (
				child is PrototypeEnemy
				and not child.is_queued_for_deletion()
				and int(child.get_meta("encounter_stage", -1)) == wave_number
			):
				wave_enemies.append(child)
		var wave_threshold := ceili(float(wave_enemies.size()) * 2.0 / 3.0)
		for index in range(wave_threshold):
			wave_enemies[index].take_damage(999)
		prototype.call("_refresh_room_clear_state")
		if wave_number < wave_limit:
			var next_wave_count: int = rooms[0]["stage_enemy_count"]
			if not _expect(
				rooms[0]["reinforcement_waves_spawned"] == wave_number + 1
				and next_wave_count >= 2
				and next_wave_count <= 3
				and prototype.call("_active_enemy_count_for_stage", wave_number + 1)
				== next_wave_count,
				"Two-thirds of a reinforcement wave should silently trigger the next wave."
			):
				return
		for child in prototype.get_children():
			if (
				child is PrototypeEnemy
				and not child.is_queued_for_deletion()
				and int(child.get_meta("encounter_stage", -1)) == wave_number
			):
				child.take_damage(999)

	for child in prototype.get_children():
		if child is PrototypeEnemy and not child.is_queued_for_deletion():
			child.take_damage(999)
	await process_frame
	prototype.call("_refresh_room_clear_state")
	if not _expect(
		prototype.call("_try_enter_door")
		and prototype.get("current_room_index") == start_door["target"],
		"A cleared room should let the player enter through the selected connected doorway."
	):
		return
	if not _expect(
		prototype.get_node("Camera2D").zoom == camera_zoom,
		"Camera zoom should remain unchanged when entering differently sized rooms."
	):
		return

	var debug_toggle := InputEventKey.new()
	debug_toggle.keycode = KEY_F3
	debug_toggle.pressed = true
	prototype.call("_unhandled_input", debug_toggle)
	if not _expect(
		prototype.get("debug_doors_unlocked"),
		"F3 should enable the visible debug door toggle."
	):
		return
	var current_room_index: int = prototype.get("current_room_index")
	var current_room: Dictionary = rooms[current_room_index]
	var debug_door: Dictionary = current_room["doors"][0]
	var debug_position: Vector2 = prototype.call("_door_position", debug_door, current_room)
	var debug_limits: Vector2 = current_room["size"] * 0.5 - Vector2(28.0, 28.0)
	prototype.set(
		"player_position",
		Vector2(clampf(debug_position.x, -debug_limits.x, debug_limits.x), clampf(debug_position.y, -debug_limits.y, debug_limits.y))
	)
	if not _expect(
		prototype.call("_active_enemy_count") > 0
		and prototype.call("_try_enter_door")
		and prototype.get("current_room_index") == debug_door["target"],
		"Debug door mode should allow travel through uncleared rooms."
	):
		return
	var previous_floor: int = prototype.get("floor_number")
	var exit_room_index := -1
	for room_index in range(rooms.size()):
		if rooms[room_index]["special_type"] == "exit":
			exit_room_index = room_index
			break
	prototype.set("current_room_index", exit_room_index)
	prototype.set("player_position", Vector2.ZERO)
	if not _expect(
		prototype.call("_try_enter_door")
		and prototype.get("floor_choice_pending")
		and prototype.get("floor_number") == previous_floor,
		"Using exit stairs should open a choice between pregenerated next floors."
	):
		return
	var expected_option: Dictionary = prepared_options[previous_floor][1]
	prototype.call("_select_floor_option", 1)
	if not _expect(
		not prototype.get("floor_choice_pending")
		and prototype.get("floor_number") == previous_floor + 1
		and prototype.get("run_seed") == expected_option["seed"]
		and prototype.get("current_room_index") == 0,
		"Selecting an option should load its already generated map."
	):
		return
	prototype.set("floor_choice_pending", true)
	var linked_options: Array = prototype.call("_floor_web_option_indices", 2)
	if not _expect(
		linked_options == [1, 2],
		"A selected route should only offer its two connected child floors."
	):
		return
	prototype.call("_select_floor_option", 0)
	if not _expect(
		prototype.get("floor_number") == 2,
		"An unconnected floor should not be selectable."
	):
		return
	var run_endings: Array[Dictionary] = []
	prototype.run_ended.connect(
		func(outcome: String, floors_descended: int) -> void:
			run_endings.append({
				"outcome": outcome,
				"floors_descended": floors_descended
			})
	)
	prototype.call("_start_run", 1937)
	prototype.set("floor_number", 4)
	prototype.set("current_health", 0)
	prototype.call("_physics_process", 1.0 / 60.0)
	prototype.call("_finish_run", "death")
	if not _expect(
		run_endings.size() == 1
		and run_endings[0]["outcome"] == "death"
		and run_endings[0]["floors_descended"] == 4,
		"Death should emit one run-ending event with the current floor count."
	):
		return
	prototype.call("_start_run", 1937)
	prototype.set("floor_number", 6)
	prototype.set("debug_doors_unlocked", true)
	var final_floor_rooms: Array = prototype.get("rooms")
	var final_exit: Dictionary = final_floor_rooms[0]
	final_exit["special_type"] = "exit"
	final_floor_rooms[0] = final_exit
	prototype.set("rooms", final_floor_rooms)
	prototype.set("player_position", Vector2.ZERO)
	prototype.call("_try_enter_door")
	if not _expect(
		run_endings.size() == 2
		and run_endings[1]["outcome"] == "victory"
		and run_endings[1]["floors_descended"] == 6,
		"Clearing the final exit should emit a victory with all floors descended."
	):
		return
	prototype.call("_start_run", 1937)
	var challenge_rooms: Array = prototype.get("rooms")
	var challenge_index: int = prototype.get("current_room_index")
	var challenge_room: Dictionary = challenge_rooms[challenge_index]
	challenge_room["special_type"] = "challenge"
	challenge_room["cleared"] = false
	challenge_room["reinforcement_waves_spawned"] = challenge_room["reinforcement_wave_limit"]
	challenge_rooms[challenge_index] = challenge_room
	prototype.set("rooms", challenge_rooms)
	for child in prototype.get_children():
		if child is PrototypeEnemy and not child.is_queued_for_deletion():
			child.take_damage(999)
	var challenge_wins: Array[int] = []
	prototype.challenge_room_cleared.connect(
		func(room_index: int) -> void: challenge_wins.append(room_index)
	)
	prototype.call("_refresh_room_clear_state")
	prototype.call("_refresh_room_clear_state")
	if not _expect(
		challenge_wins.size() == 1 and challenge_wins[0] == challenge_index,
		"Clearing a challenge room should announce the root pick exactly once."
	):
		return
	prototype.queue_free()
	quit()


func _all_rooms_reachable(rooms: Array) -> bool:
	var seen := {0: true}
	var frontier: Array[int] = [0]
	while not frontier.is_empty():
		var room_index: int = frontier.pop_front()
		for door in rooms[room_index]["doors"]:
			var target: int = door["target"]
			if not seen.has(target):
				seen[target] = true
				frontier.append(target)
	return seen.size() == rooms.size()


func _has_special_rooms(rooms: Array) -> bool:
	var special_types := {}
	for room in rooms:
		if room["special_type"] != "normal":
			if special_types.has(room["special_type"]):
				return false
			special_types[room["special_type"]] = true
	return (
		not special_types.has("normal")
		and special_types.size() >= 1
		and special_types.has("exit")
		and special_types.size() <= 3
	)


func _has_touching_unconnected_rooms(rooms: Array) -> bool:
	for first_index in range(rooms.size()):
		for second_index in range(first_index + 1, rooms.size()):
			var delta: Vector2i = rooms[second_index]["grid"] - rooms[first_index]["grid"]
			if delta == Vector2i.ZERO or maxi(absi(delta.x), absi(delta.y)) != 1:
				continue
			var connected := false
			for door in rooms[first_index]["doors"]:
				if door["target"] == second_index:
					connected = true
					break
			if not connected:
				return true
	return false


func _all_links_adjacent_and_directional(prototype: Node, rooms: Array) -> bool:
	for room in rooms:
		if room["doors"].size() > 4:
			return false
		var side_counts := {"N": 0, "E": 0, "S": 0, "W": 0}
		for door in room["doors"]:
			var neighbor: Dictionary = rooms[door["target"]]
			var delta: Vector2i = neighbor["grid"] - room["grid"]
			side_counts[door["direction"]] += 1
			if (
				delta == Vector2i.ZERO
				or maxi(absi(delta.x), absi(delta.y)) != 1
				or door["direction"] != prototype.call("_direction_for_grid_delta", delta)
			):
				return false
			var reciprocal_found := false
			for reciprocal in neighbor["doors"]:
				if (
					reciprocal["target"] == room["index"]
					and reciprocal["connection_id"] == door["connection_id"]
					and reciprocal["direction"] == prototype.call(
						"_opposite_direction",
						door["direction"]
					)
				):
					reciprocal_found = true
					break
			if not reciprocal_found:
				return false
		for count in side_counts.values():
			if count > 2:
				return false
	return true


func _door_offsets_match_map_order(rooms: Array) -> bool:
	for room in rooms:
		for first_door in room["doors"]:
			for second_door in room["doors"]:
				if first_door["direction"] != second_door["direction"]:
					continue
				var first_grid: Vector2i = rooms[first_door["target"]]["grid"]
				var second_grid: Vector2i = rooms[second_door["target"]]["grid"]
				var first_coordinate := (
					first_grid.x
					if first_door["direction"] == "N" or first_door["direction"] == "S"
					else first_grid.y
				)
				var second_coordinate := (
					second_grid.x
					if first_door["direction"] == "N" or first_door["direction"] == "S"
					else second_grid.y
				)
				if first_coordinate < second_coordinate and first_door["offset"] >= second_door["offset"]:
					return false
				if first_coordinate > second_coordinate and first_door["offset"] <= second_door["offset"]:
					return false
	return true


func _map_diagonals_are_at_most_one_to_one(prototype: Node, rooms: Array) -> bool:
	for room in rooms:
		for door in room["doors"]:
			if door["target"] <= room["index"]:
				continue
			var start := Vector2(room["grid"])
			var finish := Vector2(rooms[door["target"]]["grid"])
			var points: Array = prototype.call("_room_map_connection_points", start, finish)
			for index in range(points.size() - 1):
				var segment: Vector2 = points[index + 1] - points[index]
				if not is_zero_approx(segment.x) and not is_zero_approx(segment.y):
					if absf(segment.y) > absf(segment.x):
						return false
	return true


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
