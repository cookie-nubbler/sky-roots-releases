extends SceneTree


func _initialize() -> void:
	var combined_scene := load("res://scenes/root_rooms_prototype.tscn") as PackedScene
	var prototype := combined_scene.instantiate()
	root.add_child(prototype)
	call_deferred("_run_checks", prototype)


func _run_checks(prototype: Node) -> void:
	await process_frame
	var root_prototype: Node = prototype.get_node(
		"RootView/RootViewport/RootSystemPrototype"
	)
	var rooms_prototype: Node = prototype.get_node(
		"RoomsView/RoomsViewport/UndergroundRoomsPrototype"
	)
	var seeded_nodes: Array[String] = ["seed", "trunk"]
	root_prototype.set("unlocked_meta_nodes", seeded_nodes)
	rooms_prototype.call(
		"apply_root_stat_totals",
		root_prototype.call("get_stat_totals")
	)
	rooms_prototype.call(
		"apply_meta_combat_effects",
		{"parry_unlocked": false, "parry_duration_bonus": 0.0}
	)
	rooms_prototype.call("_start_secondary_guard")
	if not _expect(
		rooms_prototype.get("secondary_guard_timer") == 0.0
		and not rooms_prototype.call("try_parry"),
		"Parrying should remain unavailable before Silk Parry is unlocked."
	):
		return
	var part_stock: Dictionary = root_prototype.get("part_stock")
	var soil_features: Array = root_prototype.get("soil_features")
	var initial_soil_feature_position: Vector2 = soil_features[0]["position"]
	var stocked_part_types := 0
	for count in part_stock.values():
		if int(count) == 1:
			stocked_part_types += 1
	if not _expect(
		_sum_stock(part_stock) == 3 and stocked_part_types == 3,
		"A new run should randomly stock three distinct root sections."
	):
		return
	var available_part_ids: Array = part_stock.keys()
	var starter_part := ""
	for part_id in available_part_ids:
		if int(part_stock[part_id]) > 0:
			starter_part = part_id
			break
	var listed_part_ids: Array = []
	for part_id in available_part_ids:
		if int(part_stock[part_id]) > 0:
			listed_part_ids.append(part_id)
	root_prototype.set("selected_part_index", listed_part_ids.find(starter_part))
	root_prototype.call("_set_soil_modifier_enabled", "rocks", false)
	root_prototype.call("_place_root_at_connection", 0, 0, PI * 0.5)
	var root_sections: Array = root_prototype.get("sections")
	if not _expect(
		part_stock[starter_part] == 0 and root_sections.size() == 2,
		"Placing a section should consume its limited stock."
	):
		return
	var listed_after_spend: Array = root_prototype.call("_listed_part_ids")
	if not _expect(
		not listed_after_spend.has(starter_part) and root_sections.size() == 2,
		"A root with no stock left should drop out of the root list."
	):
		return

	# Runs use random zone centres; these checks place roots on the fixed layout.
	root_prototype.call("_use_default_zone_layout")
	var initial_attack_damage: int = rooms_prototype.get("stats").attack_damage
	var initial_movement_speed: float = rooms_prototype.get("stats").movement_speed
	var initial_max_health: int = rooms_prototype.get("stats").max_health
	var initial_health: int = rooms_prototype.get("current_health")
	var zone_centers := [
		Vector2(850.0, 500.0),
		Vector2(1550.0, 500.0),
		Vector2(850.0, 1130.0),
		Vector2(1550.0, 1130.0)
	]
	for center in zone_centers:
		root_sections.append({
			"part_id": "feeder",
			"position": center - Vector2(54.0, 0.0),
			"rotation": 0.0,
			"flip": false,
			"port_children": [[]]
		})

	await process_frame
	await process_frame
	if not _expect(
		rooms_prototype.get("stats").attack_damage > initial_attack_damage,
		"Damage roots should increase room-prototype attack damage."
	):
		return
	if not _expect(
		rooms_prototype.get("stats").movement_speed > initial_movement_speed,
		"Movement roots should increase room-prototype movement speed."
	):
		return
	if not _expect(
		rooms_prototype.get("stats").max_health > initial_max_health
		and rooms_prototype.get("current_health") > initial_health,
		"Health roots should increase and fill room-prototype health."
	):
		return

	root_sections.append({
		"part_id": "feeder",
		"position": Vector2(796.0, 1390.0),
		"rotation": 0.0,
		"flip": false,
		"port_children": [[]]
	})
	root_prototype.call("_update_skill_unlocks", root_sections.size() - 1)
	if not _expect(
		rooms_prototype.get("unlocked_root_skills").has("root_whip"),
		"Touching Root Whip should unlock its right-click attack in the rooms prototype."
	):
		return
	root_sections.append({
		"part_id": "feeder",
		"position": Vector2(1146.0, 930.0),
		"rotation": 0.0,
		"flip": false,
		"port_children": [[]]
	})
	var totals_without_bridge: Dictionary = root_prototype.call("_calculate_stat_totals")
	root_prototype.call("_update_skill_unlocks", root_sections.size() - 1)
	var totals_with_bridge: Dictionary = root_prototype.call("_calculate_stat_totals")
	if not _expect(
		rooms_prototype.get("unlocked_root_skills").has("mycorrhizal_bridge"),
		"Touching Mycorrhizal Bridge should unlock its run skill."
	):
		return
	for stat_name in ["DAMAGE", "MOVEMENT", "ATTACK SPEED", "HEALTH"]:
		if not _expect(
			is_equal_approx(
				totals_with_bridge[stat_name] - totals_without_bridge[stat_name],
				0.25
			),
			"Mycorrhizal Bridge should add 0.25 to each stat when roots reach multiple zones."
		):
			return

	rooms_prototype.call("apply_root_stat_totals", {
		"DAMAGE": 0.0,
		"MOVEMENT": 0.0,
		"ATTACK SPEED": 0.0,
		"HEALTH": 0.0
	})
	rooms_prototype.call(
		"apply_unlocked_root_skills",
		["deep_roots", "swift_thorn", "critical_bloom", "root_whip"]
	)
	# Base health is 50, so 50 * 1.05 rounds to 53.
	if not _expect(
		rooms_prototype.get("stats").attack_damage == 21
		and rooms_prototype.get("stats").max_health == 53
		and rooms_prototype.get("stats").movement_speed == 241.5
		and rooms_prototype.get("stats").attack_cooldown < 0.65,
		"Deep Roots should add half a point to each of the four root stats."
	):
		return
	rooms_prototype.call("apply_root_stat_totals", {
		"DAMAGE": 0.0,
		"MOVEMENT": 3.0,
		"ATTACK SPEED": 0.0,
		"HEALTH": 0.0
	})
	if not _expect(
		rooms_prototype.call("get_attack_damage") == 22,
		"Swift Thorn should add one damage per three Movement points."
	):
		return
	if not _expect(
		rooms_prototype.call("_damage_for_roll", 100, 0.099) == 175
		and rooms_prototype.call("_damage_for_roll", 100, 0.1) == 100,
		"Critical Bloom should deal 175% damage on rolls below its 10% chance."
	):
		return
	root_prototype.emit_signal(
		"meta_combat_effects_changed",
		{"parry_unlocked": true, "parry_duration_bonus": 0.12}
	)
	rooms_prototype.call("_start_secondary_guard")
	if not _expect(
		is_equal_approx(rooms_prototype.get("secondary_guard_timer"), 0.42)
		and rooms_prototype.call("try_parry"),
		"Silk Parry should unlock the action and extend its combat window."
	):
		return
	rooms_prototype.call(
		"apply_meta_combat_effects",
		{"parry_unlocked": true, "parry_duration_bonus": 0.0}
	)

	var test_enemy := PrototypeEnemy.new()
	test_enemy.base_stats = rooms_prototype.get("woodlouse_stats")
	test_enemy.position = Vector2(45.0, 0.0)
	rooms_prototype.add_child(test_enemy)
	await process_frame
	var enemy_health: int = test_enemy.get("current_health")
	rooms_prototype.call("_start_secondary_guard")
	if not _expect(
		test_enemy.get("current_health") < enemy_health,
		"Root Whip should damage nearby enemies when its secondary action is used."
	):
		return

	if not _expect(
		is_equal_approx(
			rooms_prototype.get_node("Camera2D").position_smoothing_speed,
			10.0
		),
		"The rooms camera should use the more responsive follow speed."
	):
		return

	rooms_prototype.call("_start_run", 1937, true)
	if not _expect(
		root_sections.size() > 1 and _sum_stock(part_stock) == 2,
		"Continuing deeper should retain the current root build and remaining stock."
	):
		return
	rooms_prototype.call("_start_run", 1937)
	part_stock = root_prototype.get("part_stock")
	stocked_part_types = 0
	for count in part_stock.values():
		if int(count) == 1:
			stocked_part_types += 1
	soil_features = root_prototype.get("soil_features")
	if not _expect(
		root_sections.size() == 1
		and _sum_stock(part_stock) == 3
		and stocked_part_types == 3
		and soil_features[0]["position"] == initial_soil_feature_position
		and rooms_prototype.get("unlocked_root_skills").is_empty(),
		"A fresh run should reset the build and stock without changing lobby soil settings."
	):
		return

	var rooms: Array = rooms_prototype.get("rooms")
	var treasure_room: Dictionary = rooms[0]
	treasure_room["special_type"] = "treasure"
	treasure_room["reinforcement_waves_spawned"] = treasure_room["reinforcement_wave_limit"]
	rooms[0] = treasure_room
	for child in rooms_prototype.get_children():
		if child is PrototypeEnemy and not child.is_queued_for_deletion():
			child.take_damage(999)
	rooms_prototype.call("_refresh_room_clear_state")
	treasure_room = rooms[0]
	if not _expect(
		treasure_room["cleared"]
		and treasure_room["treasure_reward_claimed"]
		and not treasure_room["treasure_reward_part"].is_empty()
		and _sum_stock(part_stock) == 4,
		"Clearing a treasure room should award exactly one random root section."
	):
		return
	rooms_prototype.call("_refresh_room_clear_state")
	if not _expect(
		_sum_stock(part_stock) == 4,
		"A treasure room should not award its section more than once."
	):
		return
	rooms_prototype.call("_start_run", 1937, true)
	if not _expect(
		_sum_stock(part_stock) == 4,
		"Root stock should carry between floors in the same run."
	):
		return
	var max_health: int = rooms_prototype.get("stats").max_health
	root_prototype.call("set_sleeper_buds_awake", false)
	rooms_prototype.set("current_health", max_health)
	prototype.call("_on_leaf_damaged")
	if not _expect(
		not root_prototype.get("sleeper_buds_awake"),
		"Sleeper buds should stay asleep above half health."
	):
		return
	rooms_prototype.set("current_health", floori(max_health / 2.0))
	prototype.call("_on_leaf_damaged")
	if not _expect(
		root_prototype.get("sleeper_buds_awake"),
		"Sleeper buds should wake at half health."
	):
		return
	# Pruning is refreshed when a new floor starts.
	root_prototype.set("prune_used_this_floor", true)
	rooms_prototype.call("_start_run", 1937, true)
	if not _expect(
		not root_prototype.get("prune_used_this_floor"),
		"Starting a new floor should make pruning available again."
	):
		return
	prototype.queue_free()
	quit()


func _sum_stock(stock: Dictionary) -> int:
	var total := 0
	for count in stock.values():
		total += int(count)
	return total


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
