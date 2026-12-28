extends SceneTree


func _initialize() -> void:
	var combined_scene := load("res://scenes/combined_prototype.tscn") as PackedScene
	var prototype := combined_scene.instantiate()
	root.add_child(prototype)
	call_deferred("_run_checks", prototype)


func _run_checks(prototype: Node) -> void:
	await process_frame
	var root_prototype: Node = prototype.get_node(
		"RootView/RootViewport/RootSystemPrototype"
	)
	var top_down: TopDownPlayer = prototype.get_node(
		"TopDownView/TopDownViewport/TopDownPrototype"
	)
	# Runs use random zone centres; these checks place roots on the fixed layout.
	root_prototype.call("_use_default_zone_layout")
	var seeded_nodes: Array[String] = ["seed", "trunk"]
	root_prototype.set("unlocked_meta_nodes", seeded_nodes)
	top_down.apply_root_stat_totals(root_prototype.call("get_stat_totals"))
	var initial_attack_damage: int = top_down.stats.attack_damage
	var initial_attack_cooldown: float = top_down.stats.attack_cooldown
	var initial_movement_speed: float = top_down.stats.movement_speed
	var initial_max_health: int = top_down.stats.max_health
	var root_sections: Array = root_prototype.get("sections")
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
		top_down.stats.attack_damage > initial_attack_damage,
		"Damage-zone roots should increase top-down attack damage."
	):
		return
	if not _expect(
		top_down.stats.attack_cooldown < initial_attack_cooldown,
		"Attack-speed roots should reduce the top-down attack cooldown."
	):
		return
	if not _expect(
		top_down.stats.movement_speed > initial_movement_speed,
		"Movement-zone roots should increase top-down movement speed."
	):
		return
	if not _expect(
		top_down.stats.max_health > initial_max_health
		and top_down.current_health == top_down.stats.max_health,
		"Health-zone roots should increase and fill top-down max health."
	):
		return
	prototype.queue_free()
	quit()


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
