extends SceneTree

const Aphid := preload("res://scripts/bug_aphid.gd")
const Antlion := preload("res://scripts/bug_antlion.gd")
const APHID_PATH := "res://resources/aphid_stats.tres"
const ANTLION_PATH := "res://resources/antlion_stats.tres"
const STEP := 1.0 / 60.0
const HEAL_WAIT_FRAMES := 300
const HEAL_AMOUNT := 12
const LEAF_NEAR := Vector2(-60.0, 0.0)
const LEAF_FAR := Vector2(-300.0, 0.0)


func _initialize() -> void:
	var scene := load("res://scenes/underground_rooms_prototype.tscn") as PackedScene
	var prototype := scene.instantiate()
	root.add_child(prototype)
	call_deferred("_run_checks", prototype)


func _run_checks(prototype: Node) -> void:
	await process_frame
	prototype.set_physics_process(false)
	prototype.call("_start_run", 1937)
	await process_frame

	if not _check_aphid_flees(prototype):
		return
	if not _check_aphid_stays_alone(prototype):
		return
	if not _check_aphid_heals(prototype, 20):
		return
	if not _check_aphid_heal_is_capped(prototype):
		return
	if not _check_finisher_stops_heal(prototype):
		return
	if not await _check_dead_patient_ends_heal(prototype):
		return
	if not _check_antlion_trap(prototype):
		return
	if not _check_antlion_ignores_outside_leaf(prototype):
		return
	quit()


func _check_aphid_flees(prototype: Node) -> bool:
	_clear(prototype)
	var aphid := _spawn(prototype, load(APHID_PATH), Vector2.ZERO, 1)
	_spawn(prototype, prototype.get("woodlouse_stats"), Vector2(120.0, 120.0), 2)
	_place_leaf(prototype, LEAF_NEAR)
	var start: float = aphid.position.distance_to(LEAF_NEAR)
	_step(aphid, 30)
	return _expect(
		aphid.position.distance_to(_leaf(prototype)) > start + 10.0,
		"An aphid should move away from a near leaf."
	)


func _check_aphid_stays_alone(prototype: Node) -> bool:
	_clear(prototype)
	var aphid := _spawn(prototype, load(APHID_PATH), Vector2.ZERO, 1)
	_place_leaf(prototype, LEAF_NEAR)
	_step(aphid, 30)
	return _expect(aphid.position == Vector2.ZERO, "A lone aphid should stay put.")


func _check_aphid_heals(prototype: Node, missing: int) -> bool:
	_clear(prototype)
	_spawn(prototype, load(APHID_PATH), Vector2.ZERO, 1)
	var woodlouse := _spawn(prototype, prototype.get("woodlouse_stats"), Vector2(60.0, 0.0), 2)
	woodlouse.set("current_health", _max_health(woodlouse) - missing)
	var before := _health(woodlouse)
	_place_leaf(prototype, LEAF_FAR)
	_step(_first_aphid(prototype), HEAL_WAIT_FRAMES)
	return _expect(
		_health(woodlouse) == before + HEAL_AMOUNT,
		"An aphid should heal a hurt bug by %d." % HEAL_AMOUNT
	)


func _check_aphid_heal_is_capped(prototype: Node) -> bool:
	_clear(prototype)
	_spawn(prototype, load(APHID_PATH), Vector2.ZERO, 1)
	var woodlouse := _spawn(prototype, prototype.get("woodlouse_stats"), Vector2(60.0, 0.0), 2)
	woodlouse.set("current_health", _max_health(woodlouse) - 5)
	_place_leaf(prototype, LEAF_FAR)
	_step(_first_aphid(prototype), HEAL_WAIT_FRAMES)
	return _expect(
		_health(woodlouse) == _max_health(woodlouse),
		"A heal should not lift a bug above its maximum health."
	)


func _check_finisher_stops_heal(prototype: Node) -> bool:
	_clear(prototype)
	var aphid := _spawn(prototype, load(APHID_PATH), Vector2.ZERO, 1)
	var woodlouse := _spawn(prototype, prototype.get("woodlouse_stats"), Vector2(60.0, 0.0), 2)
	woodlouse.set("current_health", _max_health(woodlouse) - 20)
	_place_leaf(prototype, LEAF_FAR)
	var frames := 0
	while aphid.get("state") != Aphid.State.HEALING and frames < HEAL_WAIT_FRAMES:
		_step(aphid, 1)
		frames += 1
	if not _expect(aphid.get("state") == Aphid.State.HEALING, "The aphid should start healing."):
		return false
	aphid.call("take_damage", 1, Vector2.ZERO, true)
	var before := _health(woodlouse)
	_step(aphid, 60)
	return _expect(
		_health(woodlouse) == before and aphid.get("state") == Aphid.State.ROAMING,
		"A finisher should stop the heal."
	)


# The woodlouse is really freed here, unlike in the other checks.
func _check_dead_patient_ends_heal(prototype: Node) -> bool:
	_clear(prototype)
	var woodlouse := _spawn(prototype, prototype.get("woodlouse_stats"), Vector2(-60.0, 0.0), 1)
	var aphid := _spawn(prototype, load("res://resources/aphid_stats.tres"), Vector2.ZERO, 2)
	_place_leaf(prototype, Vector2(500.0, 0.0))
	woodlouse.set("current_health", 5)
	aphid.set("attack_cooldown", 0.0)
	_step(aphid, 5)
	if not _expect(aphid.get("state") == Aphid.State.HEALING, "The aphid should start healing."):
		return false
	woodlouse.call("take_damage", 99)
	woodlouse = null
	await process_frame
	await process_frame
	_step(aphid, 2)
	return _expect(
		aphid.get("state") == Aphid.State.ROAMING, "The aphid should stop healing a bug that died."
	)


func _check_antlion_trap(prototype: Node) -> bool:
	_clear(prototype)
	var antlion := _spawn(prototype, load(ANTLION_PATH), Vector2.ZERO, 1)
	if not _expect(antlion.get("untouchable") == true, "The antlion should start untouchable."):
		return false

	# A sword swing passes over it while it is buried.
	_place_leaf(prototype, Vector2(40.0, 0.0))
	prototype.set("swing_direction", Vector2.LEFT)
	prototype.set("combo_stage", 1)
	var health := _health(antlion)
	prototype.call("_hit_targets")
	if not _expect(_health(antlion) == health, "A sword swing should not hurt a buried antlion."):
		return false

	# The pit pulls the leaf inward without snapping.
	_place_leaf(prototype, Vector2(-100.0, 0.0))
	_step(antlion, 30)
	var leaf := _leaf(prototype)
	if not _expect(
		antlion.get("state") == Antlion.State.BURIED and leaf.x > -100.0 and leaf.length() < 100.0,
		"The pit should pull the leaf towards the centre."
	):
		return false

	# Close to the centre it snaps, and the leaf takes a hit.
	_place_leaf(prototype, Vector2(10.0, 0.0))
	_step(antlion, 1)
	if not _expect(antlion.get("state") == Antlion.State.SNAPPING, "The antlion should snap at the centre."):
		return false
	var before := _health(prototype)
	_step(antlion, 40)
	if not _expect(
		antlion.get("state") == Antlion.State.EXPOSED and not antlion.get("untouchable"),
		"After snapping the antlion should be touchable."
	):
		return false
	if not _expect(
		_health(prototype) == before - antlion.get("stats").attack_damage,
		"The snap should hurt a leaf in the centre by the attack damage."
	):
		return false

	# A sword hit now lands.
	_place_leaf(prototype, Vector2(40.0, 0.0))
	prototype.set("swing_direction", Vector2.LEFT)
	health = _health(antlion)
	prototype.call("_hit_targets")
	if not _expect(_health(antlion) < health, "A sword swing should hurt an exposed antlion."):
		return false

	# It buries itself again, then the leaf is left alone outside the pit.
	_place_leaf(prototype, Vector2(200.0, 0.0))
	_step(antlion, 170)
	return _expect(
		antlion.get("state") == Antlion.State.BURIED and antlion.get("untouchable") == true,
		"The antlion should bury itself again."
	)


func _check_antlion_ignores_outside_leaf(prototype: Node) -> bool:
	_clear(prototype)
	var antlion := _spawn(prototype, load(ANTLION_PATH), Vector2.ZERO, 1)
	_place_leaf(prototype, Vector2(200.0, 0.0))
	_step(antlion, 120)
	return _expect(
		_leaf(prototype) == Vector2(200.0, 0.0) and antlion.get("state") == Antlion.State.BURIED,
		"A leaf outside the pit should not be moved or trigger the antlion."
	)


func _spawn(prototype: Node, enemy_stats: Resource, at: Vector2, number: int) -> Node:
	prototype.call("_spawn_enemy", enemy_stats, at, false, number, 0)
	var bug: Node = prototype.get_child(prototype.get_child_count() - 1)
	bug.set_physics_process(false)
	return bug


func _first_aphid(prototype: Node) -> Node:
	for child in prototype.get_children():
		if child.get_script() == Aphid:
			return child
	return null


func _clear(prototype: Node) -> void:
	for child in prototype.get_children():
		if child is PrototypeEnemy:
			prototype.remove_child(child)
			child.free()


func _step(bug: Node, frames: int) -> void:
	for _tick in range(frames):
		bug.call("_physics_process", STEP)


func _place_leaf(prototype: Node, at: Vector2) -> void:
	prototype.set("invulnerable_timer", 0.0)
	prototype.set("dash_timer", 0.0)
	prototype.set("current_health", prototype.get("stats").max_health)
	prototype.set("player_position", at)


func _leaf(prototype: Node) -> Vector2:
	return prototype.get("player_position")


func _health(bug: Node) -> int:
	return bug.get("current_health")


func _max_health(bug: Node) -> int:
	return bug.get("stats").max_health


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
