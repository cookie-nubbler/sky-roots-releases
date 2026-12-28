extends SceneTree

const PillBug := preload("res://scripts/bug_pill_bug.gd")
const Bombardier := preload("res://scripts/bug_bombardier.gd")

const STEP := 1.0 / 60.0
const MAX_FRAMES := 600
const EDGE_EPSILON := 0.01
const LEAF_AHEAD := Vector2(100.0, 0.0)
const LEAF_BEHIND := Vector2(-100.0, 0.0)
const LEAF_BELOW := Vector2(0.0, 100.0)
const START_GAP := 50.0


func _initialize() -> void:
	var scene := load("res://scenes/underground_rooms_prototype.tscn") as PackedScene
	var prototype := scene.instantiate()
	root.add_child(prototype)
	call_deferred("_run_checks", prototype)


func _run_checks(prototype: Node) -> void:
	await process_frame
	prototype.set_physics_process(false)
	prototype.call("_start_run", 1937)
	_clear(prototype)
	await process_frame

	var pill_stats: EnemyStats = load("res://resources/pill_bug_stats.tres")
	var bomb_stats: EnemyStats = load("res://resources/bombardier_stats.tres")

	# Pill bug: curls, rolls, turns at walls, stays inside, and is dizzy after its third wall.
	var pill := _spawn(prototype, pill_stats, Vector2.ZERO)
	var arena: Rect2 = pill.get("arena")
	# Near the bottom edge and aimed down the room, three wall touches fit in the roll's time.
	pill.position = Vector2(0.0, arena.end.y - START_GAP)
	_reset_leaf(prototype, pill.position + LEAF_BELOW)
	var states := {}
	var walls := 0
	var bounces := 0
	var on_edge_before := false
	for _frame in range(MAX_FRAMES):
		if pill.get("state") == PillBug.State.DIZZY:
			break
		prototype.set("invulnerable_timer", 0.0)
		pill.call("_physics_process", STEP)
		var point: Vector2 = pill.position
		if not _inside(arena, point):
			_fail("Pill bug left its arena.")
			return
		states[pill.get("state")] = true
		var on_edge := _on_edge(arena, point)
		if states.has(PillBug.State.ROLLING):
			if on_edge and not on_edge_before:
				walls += 1
			if on_edge_before and not on_edge and pill.get("state") == PillBug.State.ROLLING:
				bounces += 1
		on_edge_before = on_edge
	if not _expect(states.has(PillBug.State.CURLING), "Pill bug should curl first."):
		return
	if not _expect(states.has(PillBug.State.ROLLING), "Pill bug should roll."):
		return
	if not _expect(bounces >= 1, "Pill bug should turn around at a wall."):
		return
	if not _expect(walls == 3, "Pill bug should count three wall touches."):
		return
	if not _expect(pill.get("state") == PillBug.State.DIZZY, "Pill bug should be dizzy after its third wall."):
		return

	# Dizzy takes full damage.
	var health_before: int = pill.get("current_health")
	pill.call("take_damage", 10)
	if not _expect(health_before - int(pill.get("current_health")) == 10, "Dizzy pill bug should take full damage."):
		return

	# Pill bug: a leaf in its path is hurt by its attack damage.
	pill = _spawn(prototype, pill_stats, Vector2.ZERO)
	_reset_leaf(prototype, LEAF_AHEAD)
	var leaf_before: int = prototype.get("current_health")
	for _frame in range(MAX_FRAMES):
		prototype.set("invulnerable_timer", 0.0)
		pill.call("_physics_process", STEP)
		if prototype.get("current_health") < leaf_before:
			break
	if not _expect(
		leaf_before - int(prototype.get("current_health")) == pill_stats.attack_damage,
		"A leaf in the roll's path should take the pill bug's attack damage once."
	):
		return

	# Pill bug: half damage while rolling, no knockback.
	pill = _spawn(prototype, pill_stats, Vector2.ZERO)
	_reset_leaf(prototype, LEAF_AHEAD)
	for _frame in range(MAX_FRAMES):
		prototype.set("invulnerable_timer", 0.0)
		pill.call("_physics_process", STEP)
		if pill.get("state") == PillBug.State.ROLLING:
			break
	if not _expect(pill.get("state") == PillBug.State.ROLLING, "Pill bug should reach its roll."):
		return
	health_before = pill.get("current_health")
	pill.call("take_damage", 10, Vector2.RIGHT * 200.0, true)
	if not _expect(health_before - int(pill.get("current_health")) == 5, "A rolling pill bug should take half damage."):
		return
	if not _expect(pill.get("state") == PillBug.State.ROLLING, "Damage should not stop a roll."):
		return
	if not _expect(pill.get("stagger_timer") == 0.0, "A rolling pill bug should not be knocked back."):
		return

	# Pill bug: an interrupt during the curl cancels the roll.
	pill = _spawn(prototype, pill_stats, Vector2.ZERO)
	_reset_leaf(prototype, LEAF_AHEAD)
	pill.call("_physics_process", STEP)
	if not _expect(pill.get("state") == PillBug.State.CURLING, "Pill bug should be curling before the interrupt."):
		return
	pill.call("take_damage", 5, Vector2.RIGHT * 100.0, true)
	if not _expect(pill.get("state") == PillBug.State.WALKING, "An interrupt should send a curling pill bug back to walking."):
		return
	if not _expect(
		is_equal_approx(pill.get("attack_cooldown"), pill_stats.attack_interval),
		"An interrupted curl should restart the full cooldown."
	):
		return
	for _frame in range(60):
		prototype.set("invulnerable_timer", 0.0)
		pill.call("_physics_process", STEP)
		if pill.get("state") == PillBug.State.ROLLING or pill.get("state") == PillBug.State.CURLING:
			_fail("An interrupted pill bug should not curl or roll again so soon.")
			return

	# Bombardier: hurts a leaf in front once per spray.
	var bomb := _spawn(prototype, bomb_stats, Vector2.ZERO)
	_reset_leaf(prototype, LEAF_AHEAD)
	leaf_before = prototype.get("current_health")
	var hits := 0
	for _frame in range(MAX_FRAMES):
		prototype.set("invulnerable_timer", 0.0)
		var before_frame: int = prototype.get("current_health")
		bomb.call("_physics_process", STEP)
		if prototype.get("current_health") < before_frame:
			hits += 1
		if bomb.get("state") == Bombardier.State.RESTING:
			break
	if not _expect(hits == 1, "A leaf in front should be hurt exactly once per spray."):
		return
	if not _expect(
		leaf_before - int(prototype.get("current_health")) == bomb_stats.attack_damage,
		"The spray should deal the bombardier's attack damage."
	):
		return

	# Bombardier: a leaf moving behind it during the aim is not hurt, and its heading holds still.
	bomb = _spawn(prototype, bomb_stats, Vector2.ZERO)
	_reset_leaf(prototype, LEAF_AHEAD)
	bomb.call("_physics_process", STEP)
	if not _expect(bomb.get("state") == Bombardier.State.AIMING, "Bombardier should be aiming."):
		return
	var heading: Vector2 = bomb.get("heading")
	_reset_leaf(prototype, LEAF_BEHIND)
	leaf_before = prototype.get("current_health")
	for _frame in range(MAX_FRAMES):
		prototype.set("invulnerable_timer", 0.0)
		prototype.set("player_position", LEAF_BEHIND)
		bomb.call("_physics_process", STEP)
		if bomb.get("state") == Bombardier.State.AIMING or bomb.get("state") == Bombardier.State.SPRAYING:
			if not _expect(
				bomb.get("heading").is_equal_approx(heading),
				"The bombardier should not turn while aiming or spraying."
			):
				return
		if bomb.get("state") == Bombardier.State.RESTING:
			break
	if not _expect(
		int(prototype.get("current_health")) == leaf_before,
		"A leaf behind the bombardier should not be hurt by the spray."
	):
		return

	print("bugs roll spray prototype tests passed")
	quit(0)


func _spawn(prototype: Node, enemy_stats: EnemyStats, spawn_position: Vector2) -> PrototypeEnemy:
	prototype.call("_spawn_enemy", enemy_stats, spawn_position, false, 1, 0)
	var bug: PrototypeEnemy = null
	for child in prototype.get_children():
		if child is PrototypeEnemy and not child.is_queued_for_deletion():
			bug = child
	bug.set_physics_process(false)
	bug.set("attack_cooldown", 0.0)
	return bug


func _reset_leaf(prototype: Node, leaf_position: Vector2) -> void:
	prototype.set("player_position", leaf_position)
	prototype.set("invulnerable_timer", 0.0)
	prototype.set("current_health", prototype.get("stats").max_health)


func _clear(prototype: Node) -> void:
	for child in prototype.get_children():
		if child is PrototypeEnemy:
			child.queue_free()


func _inside(arena: Rect2, point: Vector2) -> bool:
	return (
		point.x >= arena.position.x - EDGE_EPSILON
		and point.x <= arena.end.x + EDGE_EPSILON
		and point.y >= arena.position.y - EDGE_EPSILON
		and point.y <= arena.end.y + EDGE_EPSILON
	)


func _on_edge(arena: Rect2, point: Vector2) -> bool:
	return (
		absf(point.x - arena.position.x) < EDGE_EPSILON
		or absf(point.x - arena.end.x) < EDGE_EPSILON
		or absf(point.y - arena.position.y) < EDGE_EPSILON
		or absf(point.y - arena.end.y) < EDGE_EPSILON
	)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	_fail(message)
	return false
