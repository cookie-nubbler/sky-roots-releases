extends SceneTree


func _initialize() -> void:
	var prototype_script := load("res://scripts/root_system_prototype.gd") as Script
	var prototype: Node = prototype_script.new()
	root.add_child(prototype)
	call_deferred("_run_checks", prototype, prototype_script)


func _run_checks(prototype: Node, prototype_script: Script) -> void:
	await process_frame
	# Runs use random zone centres; the checks below use the fixed layout.
	prototype.call("_use_default_zone_layout")

	var test_save_path := "user://root_system_prototype_test.cfg"
	var absolute_save_path := ProjectSettings.globalize_path(test_save_path)
	if FileAccess.file_exists(test_save_path):
		DirAccess.remove_absolute(absolute_save_path)
	prototype.set("meta_save_path", test_save_path)
	prototype.set("meta_skill_points", 5)
	prototype.set("meta_total_fertilizer", 5)
	var test_unlocked_nodes: Array[String] = ["seed"]
	prototype.set("unlocked_meta_nodes", test_unlocked_nodes)

	var sections: Array = prototype.get("sections")
	if not _expect(sections.size() == 1, "The network should start with only the origin."):
		return
	prototype.call("_set_soil_modifier_enabled", "rocks", false)

	var origin_connection: Vector2 = prototype.call("_port_position", 0, 0)
	var origin_screen_connection: Vector2 = origin_connection + prototype.get("camera_offset")
	prototype.call("_begin_root_drag", origin_screen_connection)
	prototype.call("_finish_root_drag", origin_screen_connection)
	if not _expect(
		sections.size() == 1,
		"Clicking a connection without dragging should not place a root."
	):
		return
	prototype.call("_begin_root_drag", origin_screen_connection)
	prototype.call("_update_root_drag", Vector2(origin_screen_connection.x, 0.0))
	prototype.call("_finish_root_drag", Vector2(origin_screen_connection.x, 0.0))
	if not _expect(
		sections.size() == 1
		and prototype.get("placement_message") == "That piece would cross the soil divider.",
		"Aim dragging can pass above the canopy while the soil barrier still blocks placement."
	):
		return
	_drag_root(prototype, origin_connection, PI * 0.5)
	if not _expect(
		sections.size() == 2,
		"Dragging from the origin should place a root section. "
		+ str(prototype.get("placement_message"))
	):
		return
	if not _expect(
		is_equal_approx(sections[1]["rotation"], PI * 0.5),
		"Dragging should set the root angle freely, without snapping."
	):
		return

	if not _check_kept_endpoint_answers(prototype):
		return

	var branch_position: Vector2 = prototype.call("_port_position", 0, 0)
	var close_branch_error: String = prototype.call(
		"_placement_error",
		0,
		0,
		"feeder",
		branch_position,
		PI * 0.5 + deg_to_rad(5.0),
		false
	)
	if not _expect(
		close_branch_error == "Branches here need at least 10 deg spacing.",
		"Branches within 10 degrees at a joint should be blocked."
	):
		return
	var shallow_branch_error: String = prototype.call(
		"_placement_error",
		0,
		0,
		"feeder",
		branch_position,
		PI * 0.5 + deg_to_rad(15.0),
		false
	)
	if not _expect(
		shallow_branch_error == "Roots cannot touch ancestors or overlap at a shallow angle.",
		"Shallow overlapping branches should be blocked after spacing checks."
	):
		return
	if not _expect(
		sections[0]["port_children"][0].size() == 1,
		"Rejected branches should not occupy their connection."
	):
		return

	var flip_event := InputEventKey.new()
	flip_event.keycode = KEY_F
	flip_event.pressed = true
	prototype.call("_unhandled_input", flip_event)
	# Lightning is a locked root; open it for this placement.
	prototype.set("unlocked_meta_nodes", _typed_strings(["seed", "crossbreeding"]))
	prototype.call("_handle_palette_click", (prototype.call("_part_button_rect", 4) as Rect2).get_center())
	if not _expect(prototype.get("selected_part_index") == 4, "The lightning root should be selectable."):
		return
	prototype.call("_set_soil_modifier_enabled", "rocks", false)
	var first_section_endpoint: Vector2 = prototype.call("_port_position", 1, 0)
	_drag_root(prototype, first_section_endpoint, 0.0)
	if not _expect(
		sections.size() == 3
		and sections[2]["part_id"] == "lightning"
		and sections[2]["flip"],
		"The side lightning root should place on a connected end and keep its flip. "
		+ str(prototype.get("placement_message"))
	):
		return
	prototype.set("unlocked_meta_nodes", _typed_strings(["seed"]))
	var lightning_endpoint: Vector2 = prototype.call("_port_position", 2, 0)
	if not _expect(
		is_equal_approx(lightning_endpoint.x - sections[2]["position"].x, 130.0),
		"The lightning root should extend well to the side."
	):
		return
	if not _expect(not prototype.get("next_flip"), "The flip setting should reset after placement."):
		return

	prototype.call("_set_soil_modifier_enabled", "rocks", true)
	var rocks: Array = prototype.get("soil_features").filter(
		func(feature: Dictionary) -> bool: return feature["id"] == "rocks"
	)
	if not _expect(rocks.size() == 30, "The data-defined rock field should contain frequent blockers."):
		return
	for rock in rocks:
		if not _expect(
			rock["radius"] >= 24.0 and rock["radius"] <= 38.0,
			"Generated rocks should use the slightly larger configured radius range."
		):
			return
	var loam_patches: Array = prototype.get("soil_features").filter(
		func(feature: Dictionary) -> bool: return feature["id"] == "loam"
	)
	var mulch_patches: Array = prototype.get("soil_features").filter(
		func(feature: Dictionary) -> bool: return feature["id"] == "mulch"
	)
	if not _expect(
		loam_patches.size() == 18 and mulch_patches.size() == 8,
		"Loam and mulch patch counts should come from their modifier definitions."
	):
		return
	for patch in mulch_patches:
		if not _expect(
			patch["radius"] >= 22.0 and patch["radius"] <= 42.0,
			"Mulch patches should use the smaller configured radius range."
		):
			return

	var stat_zones: Array = prototype.get("STAT_ZONES")
	var upper_zone_spacing: float = (
		stat_zones[1]["center"] - stat_zones[0]["center"]
	).length()
	var lower_zone_spacing: float = (
		stat_zones[3]["center"] - stat_zones[2]["center"]
	).length()
	if not _expect(
		lower_zone_spacing < upper_zone_spacing,
		"The lower stat spots should be closer together than the upper pair."
	):
		return
	var first_rock: Dictionary = rocks[0]
	if not _expect(
		prototype.call(
			"_part_overlaps_soil_obstacle",
			"feeder",
			first_rock["position"],
			0.0,
			false
		),
		"Root geometry should be blocked by enabled rocks."
	):
		return
	prototype.call("_handle_palette_click", prototype.call("_soil_toggle_rect", 0).get_center())
	if not _expect(
		not prototype.call("_soil_modifier_is_enabled", "rocks"),
		"The rock option should toggle off from the panel."
	):
		return
	if not _expect(
		not prototype.call(
			"_part_overlaps_soil_obstacle",
			"feeder",
			first_rock["position"],
			0.0,
			false
		),
		"Disabled rock blockers should allow roots through."
	):
		return
	prototype.call("_handle_palette_click", prototype.call("_soil_toggle_rect", 0).get_center())
	if not _expect(
		prototype.call("_soil_modifier_is_enabled", "rocks"),
		"The rock option should toggle back on."
	):
		return

	var locked_totals: Dictionary = prototype.call("_calculate_stat_totals")
	if not _expect(
		locked_totals["DAMAGE"] == 0.0
		and locked_totals["MOVEMENT"] == 0.0
		and locked_totals["ATTACK SPEED"] == 0.0
		and locked_totals["HEALTH"] == 0.0,
		"Root stat-zone gains should stay locked until First Growth is purchased."
	):
		return
	var stat_unlocked_nodes: Array[String] = ["seed", "trunk"]
	prototype.set("unlocked_meta_nodes", stat_unlocked_nodes)
	sections.append({
		"part_id": "feeder",
		"position": Vector2(796.0, 500.0),
		"rotation": 0.0,
		"flip": false,
		"port_children": [[]]
	})
	var totals: Dictionary = prototype.call("_calculate_stat_totals")
	if not _expect(
		is_equal_approx(totals["DAMAGE"], 1.0),
		"A root at a zone center should add one boost point: "
		+ str(totals)
		+ " unlocked="
		+ str(prototype.get("unlocked_meta_nodes"))
	):
		return
	var stat_section: Dictionary = sections[sections.size() - 1]
	var stat_center: Vector2 = prototype.call("_section_center", stat_section)
	var soil_features: Array = prototype.get("soil_features")
	soil_features.append({"id": "loam", "position": stat_center, "radius": 24.0})
	prototype.call("_handle_palette_click", prototype.call("_soil_toggle_rect", 1).get_center())
	totals = prototype.call("_calculate_stat_totals")
	if not _expect(
		is_equal_approx(totals["DAMAGE"], 0.0)
		and prototype.call("_soil_modifier_is_enabled", "loam"),
		"Loam should suppress stat gain in its patch when toggled on."
	):
		return
	prototype.call("_handle_palette_click", prototype.call("_soil_toggle_rect", 1).get_center())
	soil_features.remove_at(soil_features.size() - 1)
	soil_features.append({"id": "mulch", "position": stat_center, "radius": 24.0})
	prototype.call("_handle_palette_click", prototype.call("_soil_toggle_rect", 2).get_center())
	totals = prototype.call("_calculate_stat_totals")
	if not _expect(
		is_equal_approx(totals["DAMAGE"], 1.5)
		and prototype.call("_soil_modifier_is_enabled", "mulch"),
		"Mulch should multiply stat gains by its data-defined multiplier."
	):
		return
	prototype.call("_handle_palette_click", prototype.call("_soil_toggle_rect", 2).get_center())
	soil_features.remove_at(soil_features.size() - 1)

	sections.append({
		"part_id": "feeder",
		"position": Vector2(796.0, 760.0),
		"rotation": 0.0,
		"flip": false,
		"port_children": [[]]
	})
	prototype.call("_update_skill_unlocks", sections.size() - 1)
	var unlocked_skills: Array = prototype.get("unlocked_skills")
	if not _expect(
		unlocked_skills.has("critical_bloom"),
		"Touching the damage-themed skill spot should unlock Critical Bloom."
	):
		return

	prototype.set("unlocked_meta_nodes", test_unlocked_nodes)
	var trunk_node: Dictionary = prototype.call("_meta_node_by_id", "trunk")
	var camera_offset: Vector2 = prototype.get("camera_offset")
	var trunk_child: Dictionary = prototype.call("_meta_node_by_id", "silk_guard")
	var trunk_child_position: Vector2 = prototype.call("_meta_node_position", trunk_child)
	if not _expect(
		not prototype.call("_meta_node_is_revealed", trunk_child),
		"Unreached upgrade branches should remain hidden by fog."
	):
		return
	prototype.call("_handle_meta_tree_click", trunk_child_position + camera_offset)
	if not _expect(
		prototype.get("meta_skill_points") == 5
		and not prototype.get("unlocked_meta_nodes").has("silk_guard"),
		"A meta branch should remain locked until its parent is grown. "
		+ str(prototype.get("meta_skill_points"))
		+ " "
		+ str(prototype.get("unlocked_meta_nodes"))
	):
		return
	prototype.call("_handle_meta_tree_click", trunk_node["position"] + camera_offset)
	if not _expect(
		prototype.get("meta_skill_points") == 4
		and prototype.get("unlocked_meta_nodes").has("trunk"),
		"Unlocking the starting growth upgrade should spend one point."
	):
		return
	var starting_bonus: Dictionary = prototype.call("_get_meta_root_stat_bonus")
	if not _expect(
		starting_bonus["DAMAGE"] == 0.0
		and starting_bonus["MOVEMENT"] == 0.0
		and starting_bonus["ATTACK SPEED"] == 0.0
		and starting_bonus["HEALTH"] == 0.0
		and prototype.call("_meta_unlock_is_active", "root_stats")
		and prototype.call("_calculate_stat_totals")["DAMAGE"] > 0.0,
		"First Growth should unlock root-zone gains without granting flat stat points."
	):
		return
	for node_id in ["silk_guard", "waxy_cuticle"]:
		var node: Dictionary = prototype.call("_meta_node_by_id", node_id)
		prototype.call(
			"_handle_meta_tree_click",
			prototype.call("_meta_node_position", node) + camera_offset
		)
	if not _expect(
		prototype.get("meta_skill_points") == 2
		and prototype.call("get_meta_combat_effects")["parry_unlocked"]
		and prototype.call("get_meta_combat_effects")["leaf_shield"]
		and prototype.call("_meta_node_is_revealed", prototype.call("_meta_node_by_id", "second_leaf")),
		"A branch should grow in order and reveal its next upgrade."
	):
		return
	var loaded_prototype: Node = prototype_script.new()
	loaded_prototype.set("meta_save_path", test_save_path)
	loaded_prototype.call("_load_meta_progression")
	if not _expect(
		loaded_prototype.get("meta_skill_points") == 2
		and loaded_prototype.get("unlocked_meta_nodes").has("waxy_cuticle"),
		"Meta progression should persist across prototype instances."
	):
		return
	loaded_prototype.free()

	prototype.call("_handle_meta_tree_reset_click")
	if not _expect(
		prototype.get("meta_skill_points") == 2
		and prototype.get("meta_reset_confirmation_armed"),
		"Resetting the permanent tree should require a second confirmation."
	):
		return
	prototype.call("_handle_meta_tree_reset_click")
	var reset_bonuses: Dictionary = prototype.call("_get_meta_root_stat_bonus")
	if not _expect(
		prototype.get("meta_skill_points") == 5
		and prototype.get("meta_total_fertilizer") == 5
		and prototype.get("unlocked_meta_nodes") == ["seed"]
		and reset_bonuses["DAMAGE"] == 0.0
		and not prototype.call("_meta_unlock_is_active", "root_stats")
		and not prototype.call("get_meta_combat_effects")["parry_unlocked"]
		and prototype.call("get_meta_combat_effects")["parry_duration_bonus"] == 0.0,
		"Confirmed reset should refund spent points and clear tree effects without losing lifetime fertilizer."
	):
		return

	var legacy_config := ConfigFile.new()
	legacy_config.set_value("meta", "version", 1)
	legacy_config.set_value("meta", "skill_points", 4)
	legacy_config.set_value("meta", "unlocked_nodes", ["seed", "trunk", "trunk_2", "left_bough"])
	legacy_config.save(test_save_path)
	var legacy_prototype: Node = prototype_script.new()
	legacy_prototype.set("meta_save_path", test_save_path)
	legacy_prototype.call("_load_meta_progression")
	if not _expect(
		legacy_prototype.get("meta_skill_points") == 4
		and legacy_prototype.get("unlocked_meta_nodes") == ["seed", "trunk"],
		"Older tree saves should keep First Growth and refund removed upgrades."
	):
		return
	legacy_prototype.free()

	var initial_offset: Vector2 = prototype.get("camera_offset")
	var pan_start := InputEventMouseButton.new()
	pan_start.button_index = MOUSE_BUTTON_RIGHT
	pan_start.position = Vector2(300.0, 300.0)
	pan_start.pressed = true
	prototype.call("_unhandled_input", pan_start)
	var pan_motion := InputEventMouseMotion.new()
	pan_motion.relative = Vector2(-100.0, -100.0)
	prototype.call("_unhandled_input", pan_motion)
	var panned_offset: Vector2 = prototype.get("camera_offset")
	if not _expect(
		panned_offset.x < initial_offset.x and panned_offset.y < initial_offset.y,
		"Right-dragging should pan across the larger map."
	):
		return
	var sky_pan_motion := InputEventMouseMotion.new()
	sky_pan_motion.relative = Vector2(0.0, 1000.0)
	prototype.call("_unhandled_input", sky_pan_motion)
	var sky_offset: Vector2 = prototype.get("camera_offset")
	if not _expect(
		is_equal_approx(sky_offset.y, 320.0),
		"Dragging the map down should reveal more sky above the tree."
	):
		return
	var zoom_anchor := Vector2(280.0, 250.0)
	var starting_zoom: float = prototype.get("camera_zoom")
	var world_anchor_before: Vector2 = zoom_anchor / starting_zoom - sky_offset
	var zoom_in := InputEventMouseButton.new()
	zoom_in.button_index = MOUSE_BUTTON_WHEEL_UP
	zoom_in.pressed = true
	zoom_in.position = zoom_anchor
	prototype.call("_unhandled_input", zoom_in)
	var zoom_after_in: float = prototype.get("camera_zoom")
	var zoom_offset_after_in: Vector2 = prototype.get("camera_offset")
	var world_anchor_after: Vector2 = zoom_anchor / zoom_after_in - zoom_offset_after_in
	if not _expect(
		zoom_after_in > 1.0
		and world_anchor_before.distance_to(world_anchor_after) < 0.01,
		"Wheel zoom should anchor the map position under the cursor."
	):
		return
	for _step in range(20):
		prototype.call("_set_camera_zoom", 2.0, zoom_anchor)
	if not _expect(
		is_equal_approx(prototype.get("camera_zoom"), 1.5),
		"Zoom should clamp at 150%."
	):
		return
	for _step in range(30):
		prototype.call("_set_camera_zoom", 0.1, zoom_anchor)
	if not _expect(
		is_equal_approx(prototype.get("camera_zoom"), 0.5),
		"Zoom should clamp at 50%."
	):
		return

	sections.clear()
	sections.append({
		"part_id": "feeder",
		"position": Vector2(900.0, 600.0),
		"rotation": 0.0,
		"flip": false,
		"port_children": [[]]
	})
	if not _expect(
		prototype.call(
			"_overlaps_existing_root",
			"feeder",
			Vector2(950.0, 600.0),
			deg_to_rad(3.0),
			false,
			-1
		),
		"Shallow root overlaps should be rejected."
	):
		return
	if not _expect(
		not prototype.call(
			"_overlaps_existing_root",
			"feeder",
			Vector2(950.0, 600.0),
			PI * 0.5,
			false,
			-1
		),
		"A perpendicular T-junction should be allowed."
	):
		return

	sections.clear()
	sections.append({
		"part_id": "feeder",
		"position": Vector2.ZERO,
		"rotation": 0.0,
		"parent_index": -1
	})
	if not _expect(
		not prototype.call(
			"_overlaps_existing_root",
			"feeder",
			Vector2(108.0, 0.0),
			0.0,
			false,
			0
		),
		"A root should be allowed to meet its parent at the intended port only."
	):
		return
	sections.clear()
	sections.append({
		"part_id": "feeder",
		"position": Vector2(145.0, 0.0),
		"rotation": 0.0,
		"parent_index": -1
	})
	sections.append({
		"part_id": "feeder",
		"position": Vector2.ZERO,
		"rotation": 0.0,
		"parent_index": 0
	})
	if not _expect(
		prototype.call(
			"_overlaps_existing_root",
			"feeder",
			Vector2(108.0, 0.0),
			0.0,
			false,
			1
		),
		"A root should not touch its grandparent."
	):
		return

	if not _check_layout(prototype_script):
		return
	if not _check_weeper(prototype):
		return
	if not _check_pruning(prototype, prototype_script):
		return
	if not _check_supple_stem(prototype, prototype_script):
		return
	if not _check_blend_and_new_zones(prototype):
		return
	if not _check_locked_content(prototype):
		return
	if not _check_zone_layouts(prototype, prototype_script):
		return
	if not _check_repeatables_in_tree(prototype, prototype_script):
		return
	if not _check_trees(prototype, prototype_script):
		return

	DirAccess.remove_absolute(absolute_save_path)
	quit()


func _check_layout(prototype_script: Script) -> bool:
	var bubbles: Array = prototype_script.get_script_constant_map()["SKILL_BUBBLES"]
	var zone_centers: Array = []
	for zone in prototype_script.get_script_constant_map()["STAT_ZONES"]:
		zone_centers.append(zone["center"])
	var map_size: Vector2 = prototype_script.get_script_constant_map()["MAP_SIZE"]
	var soil_line: float = prototype_script.get_script_constant_map()["SOIL_LINE_Y"]
	for index in range(bubbles.size()):
		var bubble: Dictionary = bubbles[index]
		var center: Vector2 = bubble["position"]
		var radius: float = bubble["radius"]
		if not _expect(
			center.y - radius > soil_line and center.x - radius > 0.0
			and center.x + radius < map_size.x and center.y + radius < map_size.y,
			"Skill bubble %s should sit inside the map below the soil line." % bubble["id"]
		):
			return false
		for zone_center in zone_centers:
			if not _expect(
				center.distance_to(zone_center) > radius + 20.0,
				"Skill bubble %s should not sit on a stat zone center." % bubble["id"]
			):
				return false
		for other_index in range(index + 1, bubbles.size()):
			var other: Dictionary = bubbles[other_index]
			if not _expect(
				center.distance_to(other["position"]) >= radius + other["radius"] + 10.0,
				"Skill bubbles %s and %s overlap or nearly touch." % [bubble["id"], other["id"]]
			):
				return false

	var tree_positions: Array = []
	for node_id in prototype_script.get_script_constant_map()["META_TREE_NODES"]:
		tree_positions.append(node_id["position"])
	for index in range(tree_positions.size()):
		for other_index in range(index + 1, tree_positions.size()):
			if not _expect(
				tree_positions[index].distance_to(tree_positions[other_index]) >= 50.0,
				"Meta tree nodes should not crowd each other."
			):
				return false
	# Bubbles from the fallback zone layout must keep their clearance.
	var fallback: Dictionary = prototype_script.get_script_constant_map()["FALLBACK_ZONE_CENTERS"]
	var clearance: float = prototype_script.get_script_constant_map()["ZONE_BUBBLE_CLEARANCE"]
	for zone_name in fallback:
		for bubble in bubbles:
			if not _expect(
				fallback[zone_name].distance_to(bubble["position"]) >= clearance,
				"Fallback zone %s should keep clear of bubble %s." % [zone_name, bubble["id"]]
			):
				return false
	return true


func _check_weeper(prototype: Node) -> bool:
	prototype.set("soil_features", [])
	# A weeper's centre lies straight below its origin point, so it gets the bonus.
	_set_sections(prototype, [
		_origin_section(),
		_section("weeper", Vector2(850.0, 445.0), PI * 0.5, 0, 0)
	])
	var down_damage: float = prototype.call("_section_contributions")[1]["DAMAGE"]
	_set_sections(prototype, [
		_origin_section(),
		_section("weeper", Vector2(850.0, 555.0), -PI * 0.5, 0, 0)
	])
	var up_damage: float = prototype.call("_section_contributions")[1]["DAMAGE"]
	if not _expect(
		is_equal_approx(down_damage, 1.4) and is_equal_approx(up_damage, 1.0),
		"A weeper should gain 40%% only when it grows downward (down %s, up %s)." % [down_damage, up_damage]
	):
		return false
	return true


func _check_pruning(prototype: Node, prototype_script: Script) -> bool:
	var node := prototype.call("_meta_node_by_id", "pruning") as Dictionary
	if not _expect(
		node["parent"] == "extra_shoot" and node["cost"] == 3 and node["effects"]["prune"] == 1,
		"Pruning should be a 3-point child of Extra Shoot."
	):
		return false
	prototype.set("prune_used_this_floor", false)
	prototype.set("limited_sections", true)
	var unlocked: Array[String] = ["seed", "trunk", "extra_shoot", "pruning", "sunlight", "restless_growth"]
	prototype.set("unlocked_meta_nodes", unlocked)
	prototype.set("part_stock", {"bulb": 0, "sponge": 0, "feeder": 0, "taproot": 0})
	prototype.set("soil_features", [])
	# Origin -> bulb (reaches Second Wind), origin -> feeder -> taproot, origin -> sponge.
	_set_sections(prototype, [
		_origin_section(),
		_section("bulb", Vector2(650.0, 1650.0), 0.0, 0, 0),
		_section("feeder", Vector2(1000.0, 700.0), 0.0, 0, 0),
		_section("taproot", Vector2(1110.0, 700.0), 0.0, 2, 0),
		_section("sponge", Vector2(1400.0, 900.0), 0.0, 0, 0)
	])
	var sections: Array = prototype.get("sections")
	sections[0]["port_children"] = [[1, 2, 4]]
	sections[2]["port_children"] = [[3]]
	prototype.set("unlocked_skills", prototype.call("_skills_reached_by_sections"))
	if not _expect(
		prototype.get("unlocked_skills").has("second_wind"),
		"The bulb on the Second Wind spot should unlock it."
	):
		return false

	if not _expect(
		not prototype.call("_prune_section", 2)
		and prototype.get("placement_message") == "Only an end root can be pruned."
		and sections.size() == 5,
		"Pruning should refuse a root that still has children."
	):
		return false
	if not _expect(
		not prototype.call("_prune_section", 0)
		and prototype.get("placement_message") == "The origin cannot be pruned.",
		"Pruning should refuse the origin."
	):
		return false
	if not _expect(
		not prototype.call("_prune_section", 4)
		and str(prototype.get("placement_message")).begins_with("Sponges cannot be pruned"),
		"Pruning should refuse sponges, since their loam would return."
	):
		return false
	if not _expect(sections.size() == 5 and prototype.get("prune_used_this_floor") == false,
		"Refused prunes should leave the network and the floor's use untouched."
	):
		return false

	var emitted: Array = [false]
	prototype.unlocked_skills_changed.connect(func(_ids: Array[String]) -> void: emitted[0] = true)
	if not _expect(
		prototype.call("_prune_section", 1)
		and prototype.get("part_stock")["bulb"] == 1
		and not prototype.get("unlocked_skills").has("second_wind")
		and emitted[0],
		"Cutting the bulb should return it to stock and drop the bubble only it reached."
	):
		return false
	if not _expect(
		sections.size() == 4
		and sections[1]["part_id"] == "feeder"
		and sections[2]["part_id"] == "taproot"
		and sections[3]["part_id"] == "sponge"
		and sections[2]["parent_index"] == 1
		and sections[3]["parent_index"] == 0
		and sections[0]["port_children"][0] == [1, 3]
		and sections[1]["port_children"][0] == [2],
		"Section indices and parent links should shift down after a cut."
	):
		return false
	if not _links_consistent(sections):
		return false

	if not _expect(
		not prototype.call("_prune_section", 3)
		and prototype.get("placement_message") == "Already pruned a root this floor.",
		"Only one root should be pruned per floor."
	):
		return false
	prototype.call("reset_prune_for_floor")
	if not _expect(
		prototype.call("_prune_available") and prototype.call("_prune_section", 2)
		and prototype.get("part_stock")["taproot"] == 1
		and sections.size() == 3
		and sections[0]["port_children"][0] == [1, 2]
		and _links_consistent(sections),
		"The prune should be available again after a new floor, and it should keep links consistent."
	):
		return false

	# Screen clicks: the feeder is now an end root (its taproot was cut), so a click cuts it.
	# A second click this floor is refused, and empty map space says so.
	prototype.set("camera_offset", Vector2(-600.0, 0.0))
	prototype.set("camera_zoom", 1.0)
	prototype.call("reset_prune_for_floor")
	prototype.call("_prune_at_screen_position", Vector2(450.0, 700.0))
	if not _expect(
		prototype.get("placement_message") == "Pruned feeder back into stock." and sections.size() == 2,
		"Clicking an end root on the map should cut it."
	):
		return false
	prototype.call("_prune_at_screen_position", Vector2(800.0, 900.0))
	if not _expect(
		prototype.get("placement_message") == "Already pruned a root this floor.",
		"A second click this floor should be refused, even on the sponge."
	):
		return false
	prototype.call("_prune_at_screen_position", Vector2(300.0, 1200.0))
	if not _expect(
		prototype.get("placement_message") == "Point at a root to cut it.",
		"Clicking empty map space should explain that a root is needed."
	):
		return false

	# Without the upgrade nothing is cut.
	var not_owned: Array[String] = ["seed", "trunk"]
	prototype.set("unlocked_meta_nodes", not_owned)
	if not _expect(
		not prototype.call("_prune_section", 1) and prototype.get("placement_message") == "Pruning is not available.",
		"Pruning without the upgrade should be refused."
	):
		return false
	prototype.set("unlocked_meta_nodes", unlocked)
	prototype.set("limited_sections", false)
	prototype.call("reset_for_new_run")
	return true


func _check_supple_stem(prototype: Node, prototype_script: Script) -> bool:
	var test_save_path: String = prototype.get("meta_save_path")
	var supple: Dictionary = prototype.call("_repeat_by_id", "supple_stem")
	if not _expect(
		supple["base_cost"] == 2 and supple["parent"] == "silk_guard" and supple["amount"] == 0.05,
		"Supple Stem should be a 5% slow-resistance repeatable with base cost 2."
	):
		return false
	var spent_by_level := {}
	# First Growth and Silk Guard (1 point each) are paid for, so 20 points remain for the levels.
	var unlocked: Array[String] = ["seed", "trunk", "silk_guard"]
	prototype.set("unlocked_meta_nodes", unlocked)
	prototype.set("meta_total_fertilizer", 22)
	prototype.set("meta_skill_points", 20)
	prototype.set("repeat_levels", {})
	prototype.set("meta_save_message", "")
	for level in range(5):
		var before: int = prototype.get("meta_skill_points")
		prototype.call("_buy_repeat_upgrade", supple)
		var paid := before - int(prototype.get("meta_skill_points"))
		spent_by_level[level] = paid
		if not _expect(paid == 2 + level, "Supple Stem level %d should cost %d, not %d." % [level + 1, 2 + level, paid]):
			return false
		if level == 1:
			# Save after two levels and check that a fresh load gets the same state back.
			var reloaded: Node = prototype_script.new()
			reloaded.set("meta_save_path", test_save_path)
			reloaded.call("_load_meta_progression")
			if not _expect(
				reloaded.get("meta_skill_points") == 15
				and reloaded.get("repeat_levels")["supple_stem"] == 2
				and is_equal_approx(reloaded.call("get_meta_effect", "slow_resistance"), 0.1),
				"Supple Stem levels and their cost should survive a save and load."
			):
				reloaded.free()
				return false
			reloaded.free()
	if not _expect(
		prototype.get("meta_skill_points") == 0,
		"Five Supple Stem levels should cost 20 in total."
	):
		return false
	prototype.call("_buy_repeat_upgrade", supple)
	if not _expect(
		prototype.get("meta_save_message") == "That upgrade is at its limit."
		and prototype.get("meta_skill_points") == 0,
		"Supple Stem should stop at five levels."
	):
		return false
	if not _expect(
		is_equal_approx(prototype.call("get_meta_combat_effects")["slow_resistance"], 0.25),
		"Five Supple Stem levels should give 25% slow resistance to combat."
	):
		return false
	if not _expect(
		prototype.call("_repeat_spent", {"supple_stem": 3}) == 9
		and prototype.call("_repeat_spent", {"reach_damage": 1, "reach_speed": 1}) == 3
		and prototype.call("_repeat_spent", {"thicker_bark": 2}) == 3,
		"Repeat spending should match base costs and leave the other groups unchanged."
	):
		return false

	# Tree reset refunds every spent point, including Supple Stem levels.
	prototype.call("_handle_meta_tree_reset_click")
	prototype.call("_handle_meta_tree_reset_click")
	if not _expect(
		prototype.get("meta_skill_points") == 22 and prototype.get("repeat_levels").is_empty(),
		"Tree reset should refund Supple Stem levels in full."
	):
		return false
	var refunded: Node = prototype_script.new()
	refunded.set("meta_save_path", test_save_path)
	refunded.call("_load_meta_progression")
	var refunded_points: int = refunded.get("meta_skill_points")
	var refunded_levels: Dictionary = refunded.get("repeat_levels")
	refunded.free()
	if not _expect(
		refunded_points == 22 and refunded_levels.is_empty(),
		"The refund should be saved."
	):
		return false
	prototype.set("unlocked_meta_nodes", ["seed"])
	return true


func _typed_strings(values: Array) -> Array[String]:
	var result: Array[String] = []
	for value in values:
		result.append(value)
	return result


func _zone_centre(prototype: Node, zone_name: String) -> Vector2:
	return prototype.call("get_zone_centers")[zone_name]


# A feeder or sleeper whose body centre sits on the target point.
func _section_centred_on(prototype: Node, part_id: String, target: Vector2) -> Dictionary:
	var section := _section(part_id, Vector2.ZERO, 0.0, 0, 0)
	var centre: Vector2 = prototype.call("_section_center", section)
	section["position"] = target - centre
	return section


func _check_blend_and_new_zones(prototype: Node) -> bool:
	prototype.set("soil_features", [])
	prototype.set("unlocked_meta_nodes", _typed_strings([
		"seed", "trunk", "extra_shoot", "silk_guard", "sunlight",
		"quiet_instinct", "restless_growth", "crossbreeding"
	]))

	# A blend zone gives 0.4 of each of its two stats at the falloff centre.
	_set_sections(prototype, [
		_origin_section(),
		_section_centred_on(prototype, "feeder", _zone_centre(prototype, "DAMAGE + SPEED"))
	])
	var blend_totals: Dictionary = prototype.call("_calculate_stat_totals")
	if not _expect(
		is_equal_approx(blend_totals["DAMAGE"], 0.4)
		and is_equal_approx(blend_totals["ATTACK SPEED"], 0.4)
		and is_equal_approx(blend_totals["MOVEMENT"], 0.0)
		and is_equal_approx(blend_totals["HEALTH"], 0.0),
		"DAMAGE + SPEED should give 0.4 Damage and 0.4 Attack Speed: %s" % str(blend_totals)
	):
		return false

	# Sleeper still gets no HEALTH, including from the MOVE + HEALTH blend.
	_set_sections(prototype, [
		_origin_section(),
		_section_centred_on(prototype, "sleeper", _zone_centre(prototype, "MOVE + HEALTH"))
	])
	prototype.call("set_sleeper_buds_awake", true)
	var sleeper_totals: Dictionary = prototype.call("_calculate_stat_totals")
	prototype.call("set_sleeper_buds_awake", false)
	if not _expect(
		is_equal_approx(sleeper_totals["MOVEMENT"], 0.8)
		and is_equal_approx(sleeper_totals["HEALTH"], 0.0),
		"Awake Sleeper in the MOVE + HEALTH blend should add 0.8 Movement and no Health: %s" % str(sleeper_totals)
	):
		return false

	# The three new single stats each fill from their own zone only.
	for stat_name in ["EVASION", "MOMENTUM"]:
		_set_sections(prototype, [
			_origin_section(),
			_section_centred_on(prototype, "feeder", _zone_centre(prototype, stat_name))
		])
		var new_totals: Dictionary = prototype.call("_calculate_stat_totals")
		if not _expect(
			is_equal_approx(new_totals[stat_name], 1.0)
			and is_equal_approx(new_totals["DAMAGE"], 0.0)
			and is_equal_approx(new_totals["HEALTH"], 0.0),
			"A root in the %s zone should add 1 %s only: %s" % [stat_name, stat_name, str(new_totals)]
		):
			return false

	# Mycorrhizal Bridge needs two core stats touched. EVASION does not count toward it,
	# and the bonus lands on the four core stats only.
	prototype.set("unlocked_skills", _typed_strings(["mycorrhizal_bridge"]))
	_set_sections(prototype, [
		_origin_section(),
		_section_centred_on(prototype, "feeder", _zone_centre(prototype, "DAMAGE")),
		_section_centred_on(prototype, "feeder", _zone_centre(prototype, "EVASION"))
	])
	var one_core_totals: Dictionary = prototype.call("_calculate_stat_totals")
	if not _expect(
		is_equal_approx(one_core_totals["DAMAGE"], 1.0)
		and is_equal_approx(one_core_totals["HEALTH"], 0.0),
		"EVASION should not count toward Mycorrhizal Bridge's two-stat rule: %s" % str(one_core_totals)
	):
		return false
	_set_sections(prototype, [
		_origin_section(),
		_section_centred_on(prototype, "feeder", _zone_centre(prototype, "DAMAGE")),
		_section_centred_on(prototype, "feeder", _zone_centre(prototype, "MOVEMENT")),
		_section_centred_on(prototype, "feeder", _zone_centre(prototype, "EVASION"))
	])
	var skill_totals: Dictionary = prototype.call("_calculate_stat_totals")
	if not _expect(
		is_equal_approx(skill_totals["DAMAGE"], 1.25)
		and is_equal_approx(skill_totals["MOVEMENT"], 1.25)
		and is_equal_approx(skill_totals["HEALTH"], 0.25)
		and is_equal_approx(skill_totals["ATTACK SPEED"], 0.25)
		and is_equal_approx(skill_totals["EVASION"], 1.0),
		"Mycorrhizal Bridge should add 0.25 to the four core stats only: %s" % str(skill_totals)
	):
		return false
	prototype.set("unlocked_skills", _typed_strings([]))
	prototype.set("unlocked_meta_nodes", _typed_strings(["seed"]))
	return true


func _total_of(totals: Dictionary) -> float:
	var total := 0.0
	for stat_name in totals:
		total += float(totals[stat_name])
	return total


func _bubble_by_id(prototype: Node, bubble_id: String) -> Dictionary:
	for bubble in prototype.get("SKILL_BUBBLES"):
		if bubble["id"] == bubble_id:
			return bubble
	return {}


# Locked zones and bubbles give nothing and cannot be unlocked until their node is bought.
func _check_locked_content(prototype: Node) -> bool:
	prototype.set("soil_features", [])
	prototype.set("unlocked_skills", _typed_strings([]))
	prototype.set("unlocked_meta_nodes", _typed_strings(["seed", "trunk", "extra_shoot", "silk_guard", "sunlight"]))
	var locked_zones := ["EVASION", "MOMENTUM", "DAMAGE + SPEED", "MOVE + HEALTH"]
	for zone_name in locked_zones:
		_set_sections(prototype, [
			_origin_section(),
			_section_centred_on(prototype, "feeder", _zone_centre(prototype, zone_name))
		])
		var locked_totals: Dictionary = prototype.call("_calculate_stat_totals")
		if not _expect(
			_total_of(locked_totals) == 0.0,
			"Locked zone %s should give no stats: %s" % [zone_name, str(locked_totals)]
		):
			return false
	var locked_bubbles := ["dew_drop", "light_step", "second_wind", "long_stem"]
	for bubble_id in locked_bubbles:
		var bubble := _bubble_by_id(prototype, bubble_id)
		_set_sections(prototype, [
			_origin_section(),
			_section_centred_on(prototype, "feeder", bubble["position"])
		])
		prototype.set("unlocked_skills", _typed_strings([]))
		prototype.call("_update_skill_unlocks", 1)
		if not _expect(
			not prototype.get("unlocked_skills").has(bubble_id)
			and not prototype.call("_skills_reached_by_sections").has(bubble_id),
			"Locked bubble %s should not unlock by touching it." % bubble_id
		):
			return false
	prototype.set("unlocked_skills", _typed_strings([]))

	var locked_roots := ["sleeper", "sponge", "tuber", "weeper", "lightning", "graft", "mycelium"]
	var available: Array = prototype.call("_available_part_ids")
	for part_id in locked_roots:
		if not _expect(not available.has(part_id), "Locked root %s should not be offered." % part_id):
			return false
	for _roll in range(20):
		var stock: Dictionary = prototype.call("_random_starting_stock")
		for option in prototype.call("roll_part_options", 4):
			if not _expect(not locked_roots.has(option["id"]), "Level-up offered locked %s." % option["id"]):
				return false
		for part_id in locked_roots:
			if not _expect(stock[part_id] == 0, "Starting stock held locked %s." % part_id):
				return false
	prototype.set("unlocked_meta_nodes", _typed_strings(["seed", "quiet_instinct", "restless_growth", "crossbreeding"]))
	if not _expect(
		prototype.call("_available_part_ids").size() == prototype.get("PART_IDS").size(),
		"All roots should be offered once the three nodes are bought."
	):
		return false

	# Buying each new node turns on its own zones and bubbles.
	var purchases := [
		{"node": "quiet_instinct", "zones": ["EVASION"], "bubbles": ["dew_drop"]},
		{"node": "restless_growth", "zones": ["MOMENTUM"], "bubbles": ["light_step", "second_wind"]},
		{"node": "crossbreeding", "zones": ["DAMAGE + SPEED", "MOVE + HEALTH"], "bubbles": ["long_stem"]}
	]
	var parents := {"quiet_instinct": "silk_guard", "restless_growth": "sunlight", "crossbreeding": "extra_shoot"}
	for purchase in purchases:
		var node_id: String = purchase["node"]
		var node: Dictionary = prototype.call("_meta_node_by_id", node_id)
		prototype.set("unlocked_meta_nodes", _typed_strings(["seed", "trunk", "extra_shoot", "silk_guard", "sunlight"]))
		prototype.set("meta_skill_points", 3)
		prototype.set("meta_total_fertilizer", 10)
		prototype.set("meta_save_message", "")
		if not _expect(
			node["cost"] == 3 and node["parent"] == parents[node_id],
			"%s should cost 3 and grow from %s." % [node_id, parents[node_id]]
		):
			return false
		prototype.call("_handle_meta_tree_click", prototype.call("_meta_node_position", node) + prototype.get("camera_offset"))
		if not _expect(
			prototype.get("unlocked_meta_nodes").has(node_id) and prototype.get("meta_skill_points") == 0,
			"Buying %s should unlock it and spend 3 points: %s" % [node_id, str(prototype.get("unlocked_meta_nodes"))]
		):
			return false
		for zone_name in purchase["zones"]:
			_set_sections(prototype, [
				_origin_section(),
				_section_centred_on(prototype, "feeder", _zone_centre(prototype, zone_name))
			])
			var bought_totals: Dictionary = prototype.call("_calculate_stat_totals")
			if not _expect(
				_total_of(bought_totals) > 0.0,
				"Buying %s should enable the %s zone: %s" % [node_id, zone_name, str(bought_totals)]
			):
				return false
		for bubble_id in purchase["bubbles"]:
			var bubble := _bubble_by_id(prototype, bubble_id)
			_set_sections(prototype, [
				_origin_section(),
				_section_centred_on(prototype, "feeder", bubble["position"])
			])
			prototype.set("unlocked_skills", _typed_strings([]))
			prototype.call("_update_skill_unlocks", 1)
			if not _expect(
				prototype.get("unlocked_skills").has(bubble_id),
				"Buying %s should enable the %s bubble." % [node_id, bubble_id]
			):
				return false
	prototype.set("unlocked_skills", _typed_strings([]))
	prototype.set("unlocked_meta_nodes", _typed_strings(["seed"]))
	prototype.set("meta_skill_points", 5)
	return true


func _check_zone_layouts(prototype: Node, prototype_script: Script) -> bool:
	var rules_violations := 0
	var fallback_count := 0
	var seeds := 200
	var first_centres: Dictionary = {}
	var distinct_layouts := 0
	for layout_seed in range(seeds):
		prototype.set("zone_layout_seed", layout_seed)
		prototype.call("_build_zone_layout")
		var centres: Dictionary = prototype.call("get_zone_centers")
		if not prototype.call("_zone_layout_is_valid", centres):
			rules_violations += 1
		if prototype.get("zone_layout_used_fallback"):
			fallback_count += 1
		if centres.size() != 9:
			return _expect(false, "Every stat zone should get a centre (seed %d)." % layout_seed)
		if layout_seed == 0:
			first_centres = centres
		elif centres != first_centres:
			distinct_layouts += 1
	print("Zone layouts: %d of %d seeds violated a rule; fallback used %d times; %d seeds differ from seed 0." % [rules_violations, seeds, fallback_count, distinct_layouts])
	if not _expect(rules_violations == 0, "Random zone layouts should follow every placement rule."):
		return false
	if not _expect(distinct_layouts > 150, "Seeds should give varied zone layouts."):
		return false

	prototype.set("zone_layout_seed", 7)
	prototype.call("_build_zone_layout")
	var first_run: Dictionary = prototype.call("get_zone_centers")
	prototype.call("_build_zone_layout")
	if not _expect(first_run == prototype.call("get_zone_centers"), "The same seed should reproduce the same layout."):
		return false

	if not _expect(
		prototype.call("_zone_layout_is_valid", prototype_script.get_script_constant_map()["FALLBACK_ZONE_CENTERS"]),
		"The hand-made fallback layout should satisfy every rule."
	):
		return false
	var default_centres: Dictionary = {}
	for zone in prototype_script.get_script_constant_map()["STAT_ZONES"]:
		default_centres[zone["name"]] = zone["center"]
	if not _expect(
		not prototype.call("_zone_layout_is_valid", default_centres),
		"The original fixed centres sit above the soil line, so the rules should reject them."
	):
		return false
	# Rule checks: each one should fail on its own.
	var fallback: Dictionary = prototype_script.get_script_constant_map()["FALLBACK_ZONE_CENTERS"].duplicate()
	var crowded := fallback.duplicate()
	crowded["MOVEMENT"] = fallback["DAMAGE"] + Vector2(100.0, 0.0)
	var lonely := fallback.duplicate()
	for zone_name in lonely:
		lonely[zone_name] = lonely[zone_name] + Vector2(0.0, 300.0)
	var on_bubble := fallback.duplicate()
	on_bubble["EVASION"] = Vector2(850.0, 760.0)
	if not _expect(
		not prototype.call("_zone_layout_is_valid", crowded)
		and not prototype.call("_zone_layout_is_valid", on_bubble)
		and not prototype.call("_zone_layout_is_valid", lonely),
		"Spacing, bubble clearance and origin range should each reject a layout."
	):
		return false

	# Forced fixed layout for other tests: the original four at their current centres.
	prototype.call("_use_default_zone_layout")
	if not _expect(
		_zone_centre(prototype, "DAMAGE") == Vector2(850.0, 500.0)
		and _zone_centre(prototype, "HEALTH") == Vector2(1400.0, 1130.0),
		"The fixed test layout should keep the original four zone centres."
	):
		return false
	return true


func _check_repeatables_in_tree(prototype: Node, prototype_script: Script) -> bool:
	var test_save_path: String = prototype.get("meta_save_path")
	var expected_parents := {
		"thicker_bark": "silk_guard",
		"supple_stem": "silk_guard",
		"reach_damage": "extra_shoot",
		"reach_movement": "extra_shoot",
		"reach_speed": "extra_shoot",
		"reach_health": "extra_shoot",
		"richer_soil": "sunlight",
		"sweet_sap": "silk_guard"
	}
	var repeats: Array = prototype_script.get_script_constant_map()["REPEAT_UPGRADES"]
	var tree_nodes: Array = prototype_script.get_script_constant_map()["META_TREE_NODES"]
	for upgrade in repeats:
		if not _expect(
			expected_parents.get(upgrade["id"], "") == upgrade["parent"],
			"%s should be a side leaf of %s." % [upgrade["id"], expected_parents.get(upgrade["id"], "?")]
		):
			return false

	# Geometry: every tree node inside the tree area, no node crowding another, no edge
	# crossing another edge, and no node sitting on an edge it does not belong to.
	var points: Array = []
	var edges: Array = []
	for node in tree_nodes:
		points.append({"id": node["id"], "position": node["position"]})
		if not node["parent"].is_empty():
			edges.append([node["parent"], node["id"]])
	for upgrade in repeats:
		points.append({"id": upgrade["id"], "position": upgrade["position"]})
		edges.append([upgrade["parent"], upgrade["id"]])
	var positions := {}
	for point in points:
		positions[point["id"]] = point["position"]
	var map_size: Vector2 = prototype_script.get_script_constant_map()["MAP_SIZE"]
	var soil_line: float = prototype_script.get_script_constant_map()["SOIL_LINE_Y"]
	for point in points:
		var position: Vector2 = point["position"]
		if not _expect(
			position.x >= 0.0 and position.x <= map_size.x and position.y >= 0.0 and position.y < soil_line,
			"Tree node %s should sit inside the tree area." % point["id"]
		):
			return false
	for index in range(points.size()):
		for other_index in range(index + 1, points.size()):
			if not _expect(
				points[index]["position"].distance_to(points[other_index]["position"]) >= 26.0,
				"Tree nodes %s and %s overlap." % [points[index]["id"], points[other_index]["id"]]
			):
				return false
	for edge_index in range(edges.size()):
		var edge: Array = edges[edge_index]
		var start: Vector2 = positions[edge[0]]
		var end: Vector2 = positions[edge[1]]
		for point in points:
			if point["id"] in edge:
				continue
			if not _expect(
				not prototype.call("_segment_overlaps_circle", start, end, point["position"], 16.0),
				"Tree node %s should not sit on the branch to %s." % [point["id"], edge[1]]
			):
				return false
		for other_index in range(edge_index + 1, edges.size()):
			var other_edge: Array = edges[other_index]
			if edge[0] in other_edge or edge[1] in other_edge:
				continue
			if not _expect(
				not prototype.call(
					"_segments_intersect", start, end,
					positions[other_edge[0]], positions[other_edge[1]]
				),
				"Branches to %s and %s should not cross." % [edge[1], other_edge[1]]
			):
				return false

	# Gating: revealed and buyable only once the parent is owned.
	var bark: Dictionary = prototype.call("_repeat_by_id", "thicker_bark")
	prototype.set("repeat_levels", {})
	prototype.set("meta_skill_points", 10)
	prototype.set("meta_total_fertilizer", 10)
	prototype.set("meta_save_message", "")
	prototype.set("unlocked_meta_nodes", _typed_strings(["seed", "trunk"]))
	if not _expect(
		not prototype.call("_repeat_is_revealed", bark)
		and not prototype.call("_repeat_is_buyable", bark),
		"A repeatable should stay hidden until its parent branch is owned."
	):
		return false
	prototype.call("_buy_repeat_upgrade", bark)
	if not _expect(
		prototype.get("meta_skill_points") == 10
		and prototype.get("meta_save_message") == "Grow Silk Guard first.",
		"Buying a repeatable with no parent should be refused: %s" % prototype.get("meta_save_message")
	):
		return false
	prototype.set("unlocked_meta_nodes", _typed_strings(["seed", "trunk", "silk_guard"]))
	if not _expect(
		prototype.call("_repeat_is_revealed", bark) and prototype.call("_repeat_is_buyable", bark),
		"Thicker Bark should appear once Silk Guard is owned."
	):
		return false
	prototype.call("_buy_repeat_upgrade", bark)
	if not _expect(
		prototype.get("meta_skill_points") == 9
		and int(prototype.get("repeat_levels").get("thicker_bark", 0)) == 1,
		"Thicker Bark should cost 1 once its parent is owned."
	):
		return false

	# Old save: reach levels bought while the parent branch is not owned still load,
	# keep their effect, and refund on reset.
	var legacy := ConfigFile.new()
	legacy.set_value("meta", "version", 4)
	legacy.set_value("meta", "skill_points", 1)
	legacy.set_value("meta", "total_fertilizer", 5)
	legacy.set_value("meta", "unlocked_nodes", ["seed", "trunk"])
	legacy.set_value("meta", "repeat_levels", {"reach_damage": 2})
	legacy.save(test_save_path)
	var loaded: Node = prototype_script.new()
	loaded.set("meta_save_path", test_save_path)
	loaded.call("_load_meta_progression")
	var reach: Dictionary = loaded.call("_repeat_by_id", "reach_damage")
	if not _expect(
		loaded.get("meta_skill_points") == 1
		and int(loaded.get("repeat_levels").get("reach_damage", 0)) == 2
		and is_equal_approx(loaded.call("_get_meta_root_stat_bonus")["DAMAGE"], 0.2)
		and loaded.call("_repeat_is_revealed", reach)
		and not loaded.call("_repeat_is_buyable", reach),
		"An old save with unparented repeat levels should load, keep its effect and stay visible."
	):
		loaded.free()
		return false
	loaded.call("_handle_meta_tree_reset_click")
	loaded.call("_handle_meta_tree_reset_click")
	if not _expect(
		loaded.get("meta_skill_points") == 5 and loaded.get("repeat_levels").is_empty(),
		"Resetting an old save should refund its unparented repeat levels."
	):
		loaded.free()
		return false
	loaded.free()
	prototype.set("repeat_levels", {})
	prototype.set("unlocked_meta_nodes", _typed_strings(["seed"]))
	return true


func _tree_zone(prototype: Node) -> Dictionary:
	for zone in prototype.get("active_zones"):
		if zone["name"] == "TREE ZONE":
			return zone
	return {}


func _check_trees(prototype: Node, prototype_script: Script) -> bool:
	var test_save_path: String = prototype.get("meta_save_path")
	prototype.set("soil_features", [])
	prototype.set("unlocked_skills", _typed_strings([]))
	prototype.set("unlocked_meta_nodes", _typed_strings(["seed", "trunk"]))
	prototype.set("repeat_levels", {})
	prototype.set("bought_trees", _typed_strings([]))
	prototype.set("feats", _typed_strings([]))
	prototype.set("selected_tree", "oak")
	prototype.set("meta_reset_confirmation_armed", false)
	prototype.set("meta_total_fertilizer", 7)
	prototype.set("meta_skill_points", 6)
	# Set the layout after the tree so the tree zone matches the oak.
	prototype.call("_use_default_zone_layout")

	# The oak is open and selected by default, and it has no tree zone.
	if not _expect(
		prototype.get("selected_tree") == "oak"
		and prototype.call("is_tree_unlocked", "oak")
		and not prototype.call("_is_content_available", _tree_zone(prototype)),
		"The oak should be selected and unlocked by default, with no tree zone."
	):
		return false

	# Cherry costs 5 fertilizer: 4 points is too few, and 6 buys it and leaves 1.
	prototype.set("meta_skill_points", 4)
	if not _expect(
		not prototype.call("buy_tree", "cherry")
		and not prototype.call("is_tree_unlocked", "cherry")
		and prototype.get("selected_tree") == "oak"
		and prototype.get("meta_skill_points") == 4,
		"Cherry should not be bought with only 4 points."
	):
		return false
	prototype.set("meta_skill_points", 6)
	if not _expect(
		prototype.call("buy_tree", "cherry")
		and prototype.get("meta_skill_points") == 1
		and prototype.get("bought_trees") == ["cherry"]
		and prototype.get("selected_tree") == "cherry",
		"Buying cherry with 6 points should leave 1 point and select cherry."
	):
		return false

	# Cherry's tree zone feeds BLOSSOM only.
	if not _expect(
		prototype.call("_is_content_available", _tree_zone(prototype)),
		"Cherry's tree zone should be open once cherry is selected."
	):
		return false
	_set_sections(prototype, [
		_origin_section(),
		_section_centred_on(prototype, "feeder", _zone_centre(prototype, "TREE ZONE"))
	])
	var cherry_totals: Dictionary = prototype.call("_calculate_stat_totals")
	if not _expect(
		is_equal_approx(cherry_totals["BLOSSOM"], 1.0)
		and is_equal_approx(cherry_totals["SAP"], 0.0)
		and is_equal_approx(cherry_totals["DAMAGE"], 0.0)
		and is_equal_approx(cherry_totals["HEALTH"], 0.0),
		"Cherry's tree zone should add 1 BLOSSOM and nothing else: %s" % str(cherry_totals)
	):
		return false

	# Willow is earned by a feat. It stays locked until the feat is recorded.
	if not _expect(
		not prototype.call("buy_tree", "willow")
		and not prototype.call("is_tree_unlocked", "willow")
		and not prototype.call("select_tree", "willow")
		and prototype.get("selected_tree") == "cherry",
		"Willow should stay locked, and cannot be selected, before the centipede feat."
	):
		return false
	if not _expect(
		prototype.call("record_feat", "centipede")
		and not prototype.call("record_feat", "centipede")
		and prototype.call("is_tree_unlocked", "willow")
		and prototype.get("feats") == ["centipede"],
		"The centipede feat should unlock willow once, and a repeat should be refused."
	):
		return false
	if not _expect(prototype.call("select_tree", "willow"), "An unlocked tree should be selectable."):
		return false
	prototype.set("winning_trees", _typed_strings([]))
	if not _expect(
		prototype.call("record_win") == 1 and prototype.call("record_win") == 1
		and prototype.call("select_tree", "cherry") and prototype.call("record_win") == 2,
		"Winning again with the same tree should count once, and a second tree should add one."
	):
		return false

	# The last select_tree call saved the state. A fresh instance should load the same trees, feats and points.
	var loaded: Node = prototype_script.new()
	loaded.set("meta_save_path", test_save_path)
	loaded.call("_load_meta_progression")
	if not _expect(
		loaded.get("selected_tree") == "cherry"
		and loaded.get("bought_trees") == ["cherry"]
		and loaded.get("feats") == ["centipede"]
		and loaded.get("winning_trees") == ["willow", "cherry"]
		and loaded.get("meta_skill_points") == 1
		and loaded.get("meta_total_fertilizer") == 7
		and loaded.call("is_tree_unlocked", "willow"),
		"Selected tree, bought trees, feats and points should survive a save and load."
	):
		loaded.free()
		return false
	loaded.free()

	# Resetting the upgrade tree keeps cherry and refunds only the total minus its 5 points.
	prototype.call("_handle_meta_tree_reset_click")
	prototype.call("_handle_meta_tree_reset_click")
	if not _expect(
		prototype.get("meta_skill_points") == 2
		and prototype.get("bought_trees") == ["cherry"]
		and prototype.get("selected_tree") == "cherry",
		"Tree reset should keep cherry and refund only total minus 5: %s" % str(prototype.get("meta_skill_points"))
	):
		return false

	# A save from before trees existed has no new keys. It should still load with the defaults.
	var old_config := ConfigFile.new()
	old_config.set_value("meta", "version", 4)
	old_config.set_value("meta", "skill_points", 5)
	old_config.set_value("meta", "total_fertilizer", 5)
	old_config.set_value("meta", "unlocked_nodes", ["seed"])
	old_config.save(test_save_path)
	var old_prototype: Node = prototype_script.new()
	old_prototype.set("meta_save_path", test_save_path)
	old_prototype.call("_load_meta_progression")
	if not _expect(
		old_prototype.get("selected_tree") == "oak"
		and old_prototype.get("bought_trees").is_empty()
		and old_prototype.get("feats").is_empty()
		and old_prototype.get("winning_trees").is_empty()
		and old_prototype.get("meta_skill_points") == 5,
		"A save without tree keys should load with the oak selected and nothing bought."
	):
		old_prototype.free()
		return false
	old_prototype.free()

	# Measure how often the random layout falls back, now that there are nine zones.
	var previous_seed: int = prototype.get("zone_layout_seed")
	var fallback_count := 0
	for layout_seed in range(200):
		prototype.set("zone_layout_seed", layout_seed)
		prototype.call("_build_zone_layout")
		if prototype.get("zone_layout_used_fallback"):
			fallback_count += 1
	print("Zone layouts with nine zones: fallback used %d of 200 seeds." % fallback_count)
	if not _expect(fallback_count == 0, "Random zone layouts with nine zones should not need the fallback."):
		return false
	prototype.set("zone_layout_seed", previous_seed)

	# Leave the prototype as the later checks expect: no trees, the default layout.
	prototype.set("bought_trees", _typed_strings([]))
	prototype.set("feats", _typed_strings([]))
	prototype.set("selected_tree", "oak")
	prototype.set("unlocked_meta_nodes", _typed_strings(["seed"]))
	prototype.set("meta_total_fertilizer", 5)
	prototype.set("meta_skill_points", 5)
	prototype.call("_use_default_zone_layout")
	return true


func _origin_section() -> Dictionary:
	return {
		"part_id": "origin",
		"position": Vector2(1200.0, 328.0),
		"rotation": PI * 0.5,
		"flip": false,
		"port_children": [[]]
	}


func _section(part_id: String, position: Vector2, rotation: float, parent_index: int, parent_port: int) -> Dictionary:
	return {
		"part_id": part_id,
		"position": position,
		"rotation": rotation,
		"flip": false,
		"parent_index": parent_index,
		"parent_port": parent_port,
		"port_children": [[]]
	}


func _set_sections(prototype: Node, new_sections: Array) -> void:
	var sections: Array = prototype.get("sections")
	sections.clear()
	for section in new_sections:
		sections.append(section)


func _links_consistent(sections: Array) -> bool:
	for index in range(1, sections.size()):
		var parent_index: int = sections[index]["parent_index"]
		if not _expect(
			parent_index >= 0 and parent_index < index
			and sections[parent_index]["port_children"][sections[index]["parent_port"]].has(index),
			"Section %d should be listed by its parent." % index
		):
			return false
	return true


# Endpoint answers are kept between frames, so they must follow every change to the rules' inputs.
func _check_kept_endpoint_answers(prototype: Node) -> bool:
	var position: Vector2 = prototype.call("_port_position", 1, 0)
	var clear: String = prototype.call("_endpoint_error", 1, 0, "feeder", 0.0)
	var features: Array = prototype.get("soil_features")
	var rock := {"id": "rocks", "position": position + Vector2(50.0, 0.0), "radius": 20.0}
	features.append(rock)
	prototype.call("_set_soil_modifier_enabled", "rocks", true)
	var blocked: String = prototype.call("_endpoint_error", 1, 0, "feeder", 0.0)
	features.erase(rock)
	prototype.call("_set_soil_modifier_enabled", "rocks", false)
	var clear_again: String = prototype.call("_endpoint_error", 1, 0, "feeder", 0.0)
	return _expect(
		clear.is_empty() and blocked == "That piece would hit a soil obstacle." and clear_again.is_empty(),
		"Endpoint markers should notice when a rock appears or goes away."
	)


func _drag_root(prototype: Node, start_world: Vector2, angle: float) -> void:
	var screen_position: Vector2 = start_world + prototype.get("camera_offset")
	prototype.call("_begin_root_drag", screen_position)
	prototype.call(
		"_update_root_drag",
		screen_position + Vector2(cos(angle), sin(angle)) * 120.0
	)
	prototype.call("_finish_root_drag", screen_position + Vector2(cos(angle), sin(angle)) * 120.0)


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
