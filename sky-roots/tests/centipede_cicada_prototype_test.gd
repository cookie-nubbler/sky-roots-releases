extends SceneTree

const Centipede := preload("res://scripts/boss_centipede.gd")
const STEP := 1.0 / 60.0

var prototype: Node
var failures := 0
# How often each deeper bug was placed.
var met: Dictionary = {}


func _initialize() -> void:
	var scene := load("res://scenes/underground_rooms_prototype.tscn") as PackedScene
	prototype = scene.instantiate()
	root.add_child(prototype)
	call_deferred("_run_checks")


func _run_checks() -> void:
	await process_frame
	prototype.set_physics_process(false)
	prototype.call("_start_run", 1937)
	_clear()
	await process_frame
	_check_floor_plan()
	for bug in prototype.get("DEEPER_BUGS"):
		_expect(met.get(bug["stats"], 0) > 0, "%s should turn up in a run." % bug["stats"].display_name)
	_check_body()
	_check_lunge()
	_check_lash()
	_check_shed()
	await _check_reward()
	_check_cicada()
	if failures == 0:
		print("Centipede and cicada checks passed.")
	quit(1 if failures > 0 else 0)


func _check_floor_plan() -> void:
	var floors: Array = prototype.get("prepared_floor_options")
	for depth in range(floors.size()):
		var wanted := ""
		if depth + 1 == 3:
			wanted = "centipede"
		elif depth == floors.size() - 1:
			wanted = "borer"
		# The first floor is a single option instead of a list.
		var options: Array = [floors[depth]] if floors[depth] is Dictionary else floors[depth]
		for option in options:
			_expect(option.get("boss", "") == wanted, "Floor %d should hold the right boss." % (depth + 1))
			_check_roster(option, depth + 1)


func _check_roster(option: Dictionary, on_floor: int) -> void:
	for room in option["rooms"]:
		var types: Array = room["enemy_types"]
		for bug in prototype.get("DEEPER_BUGS"):
			var count := types.count(bug["stats"])
			met[bug["stats"]] = int(met.get(bug["stats"], 0)) + count
			_expect(count == 0 or on_floor >= bug["floor"], "%s came too early." % bug["stats"].display_name)
			_expect(count <= bug["limit"], "Too many of %s in one room." % bug["stats"].display_name)


func _check_body() -> void:
	var boss := _add_centipede(Vector2.ZERO)
	_place_leaf(Vector2(250.0, 0.0))
	boss.set("attack_cooldown", 99.0)
	_step(boss, 150)
	var segments: Array = boss.get("segments")
	for index in range(1, segments.size()):
		_expect(
			segments[index].distance_to(segments[index - 1]) <= Centipede.SPACING + 0.01,
			"The body should hold together."
		)
	_expect(not boss.freeze(1.0), "A boss should not freeze.")

	# A sword only finds the head and the tail.
	var health := boss.current_health
	boss.set_physics_process(false)
	segments = []
	for index in range(Centipede.FULL_LENGTH):
		segments.append(Vector2(-index * Centipede.SPACING, 0.0))
	boss.position = Vector2.ZERO
	boss.get("segments").assign(segments)
	_strike(segments[6] + Vector2(0.0, 50.0), Vector2.UP)
	_expect(boss.current_health == health, "Its armour should stop the sword.")
	_strike(segments[-1] + Vector2(0.0, 50.0), Vector2.UP)
	_expect(boss.current_health < health, "Its tail should be hurt by the sword.")
	health = boss.current_health
	_strike(Vector2(0.0, 50.0), Vector2.UP)
	_expect(boss.current_health < health, "Its head should be hurt by the sword.")

	# Its body hurts a leaf that touches it as it crawls.
	_place_leaf(segments[5])
	boss.call("_enter", Centipede.State.CRAWLING)
	_step(boss, 1)
	_expect(_health_lost() == Centipede.BODY_DAMAGE, "Touching the crawling body should hurt.")
	_clear()


func _check_lunge() -> void:
	var boss := _add_centipede(Vector2.ZERO)
	_place_leaf(Vector2(180.0, 0.0))
	_ready_to_attack(boss)
	_expect(_step_until(boss, Centipede.State.WINDUP), "It should wind up when the leaf is near.")
	_step_until(boss, Centipede.State.LUNGING)
	_step_until(boss, Centipede.State.RECOVERING)
	_expect(_health_lost() == boss.stats.attack_damage, "A lunge should hurt a leaf in its lane.")

	_place_leaf(Vector2(180.0, 0.0))
	boss.position = Vector2.ZERO
	_ready_to_attack(boss)
	_step_until(boss, Centipede.State.WINDUP)
	while boss.windup_progress < Centipede.LUNGE_AIM_LOCK:
		_step(boss, 1)
	prototype.set("player_position", Vector2(100.0, 160.0))
	_step_until(boss, Centipede.State.RECOVERING)
	_expect(_health_lost() == 0, "Stepping out of the lane should avoid the lunge.")
	_clear()


func _check_lash() -> void:
	var boss := _add_centipede(Vector2.ZERO)
	_place_leaf(Vector2(-400.0, 0.0))
	boss.get("segments").assign(range(Centipede.FULL_LENGTH).map(
		func(index: int) -> Vector2: return Vector2(-index * Centipede.SPACING, 0.0)
	))
	_place_leaf(boss.hit_spots()[1] + Vector2(-60.0, 0.0))
	_ready_to_attack(boss)
	_step(boss, 1)
	_expect(boss.get("attack") == "lash", "A leaf behind the tail should draw a lash.")
	_step_until(boss, Centipede.State.CRAWLING)
	_expect(_health_lost() == boss.stats.attack_damage, "The lash should hurt a leaf beside the tail.")
	_clear()


func _check_shed() -> void:
	var boss := _add_centipede(Vector2.ZERO)
	boss.take_damage(boss.stats.max_health / 2 - 1)
	_expect(boss.get("segments").size() == Centipede.FULL_LENGTH, "It should keep its body above half health.")
	boss.set("attack", "lash")
	boss.call("_start_windup", 0.5)
	boss.take_damage(1)
	_expect(not boss.windup_active, "Shedding should call off a lash, because the tail has moved.")
	_expect(boss.get("segments").size() == Centipede.SHED_LENGTH, "At half health it should shed its back half.")
	_expect(boss.hit_spots()[1] == boss.get("segments")[-1], "The new end should be its tail.")
	_place_leaf(Vector2(200.0, 0.0))
	prototype.set("invulnerable_timer", 99.0)
	_ready_to_attack(boss)
	_step_until(boss, Centipede.State.LUNGING)
	_step_until(boss, Centipede.State.WINDUP)
	_expect(_step_until(boss, Centipede.State.LUNGING), "It should lunge twice after shedding.")
	_step_until(boss, Centipede.State.RECOVERING)
	_expect(boss.get("state") == Centipede.State.RECOVERING, "It should rest after the second lunge.")
	_clear()


# Beating it in its room gives a root pick, once.
func _check_reward() -> void:
	await process_frame
	var rewards := [0]
	prototype.connect("mid_boss_cleared", func() -> void: rewards[0] += 1)
	prototype.call("_load_floor_option", prototype.get("prepared_floor_options")[2][0])
	var rooms: Array = prototype.get("rooms")
	for index in range(rooms.size()):
		if rooms[index].get("has_boss", false):
			prototype.call("_clear_active_enemies")
			prototype.set("current_room_index", index)
			prototype.call("_spawn_room_enemies")
	var boss: PrototypeEnemy = prototype.get("active_boss")
	_expect(boss.get_script() == Centipede, "The floor 3 boss should be the Centipede.")
	boss.set_physics_process(false)
	boss.take_damage(9999)
	for _frame in range(3):
		await process_frame
		prototype.call("_physics_process", STEP)
	_expect(rewards[0] == 1, "Beating the Centipede should pay once, not %d times." % rewards[0])
	_clear()
	await process_frame


func _check_cicada() -> void:
	prototype.call("_spawn_enemy", load("res://resources/cicada_stats.tres"), Vector2.ZERO, false, 1, 0)
	var cicada := _last_enemy()
	cicada.set_physics_process(false)
	_place_leaf(Vector2(150.0, 0.0))
	cicada.attack_cooldown = 0.0
	_step(cicada, 60)
	_expect(cicada.get("rings").size() == 1, "It should sing one ring.")
	_step(cicada, 45)
	_expect(_health_lost() == cicada.stats.attack_damage, "The ring should hurt a leaf it sweeps over.")
	_step(cicada, 60)
	_expect(cicada.get("rings").is_empty(), "The ring should fade.")

	_place_leaf(Vector2(150.0, 0.0))
	cicada.call("_perform_attack")
	prototype.set("invulnerable_timer", 99.0)
	_step(cicada, 45)
	prototype.set("invulnerable_timer", 0.0)
	_step(cicada, 45)
	_expect(_health_lost() == 0, "A leaf that dashes through the ring should not be hurt.")

	_place_leaf(Vector2(330.0, 0.0))
	cicada.call("_perform_attack")
	cicada.freeze(5.0)
	_step(cicada, 100)
	_expect(cicada.get("rings").is_empty(), "A ring should spread while its singer is frozen.")
	_expect(_health_lost() == 0, "A ring should not reach past its range.")


func _add_centipede(at: Vector2) -> PrototypeEnemy:
	var boss: PrototypeEnemy = Centipede.new()
	boss.base_stats = load("res://resources/centipede_stats.tres")
	boss.position = at
	boss.arena = Rect2(-450.0, -300.0, 900.0, 600.0)
	prototype.add_child(boss)
	boss.set_physics_process(false)
	return boss


func _last_enemy() -> PrototypeEnemy:
	var found: PrototypeEnemy = null
	for child in prototype.get_children():
		if child is PrototypeEnemy and not child.is_queued_for_deletion():
			found = child
	return found


func _ready_to_attack(boss: PrototypeEnemy) -> void:
	boss.call("_enter", Centipede.State.CRAWLING)
	boss.attack_cooldown = 0.0


func _place_leaf(at: Vector2) -> void:
	prototype.set("player_position", at)
	prototype.set("invulnerable_timer", 0.0)
	prototype.set("current_health", prototype.get("stats").max_health)


func _health_lost() -> int:
	return prototype.get("stats").max_health - prototype.get("current_health")


func _strike(from: Vector2, aim: Vector2) -> void:
	prototype.set("player_position", from)
	prototype.set("swing_direction", aim)
	prototype.set("combo_stage", 1)
	prototype.call("_hit_targets")


func _step(enemy: PrototypeEnemy, ticks: int) -> void:
	for _tick in range(ticks):
		enemy.call("_physics_process", STEP)


func _step_until(boss: PrototypeEnemy, wanted: int) -> bool:
	for _tick in range(300):
		boss.call("_physics_process", STEP)
		if boss.get("state") == wanted:
			return true
	return false


func _clear() -> void:
	for child in prototype.get_children():
		if child is PrototypeEnemy:
			prototype.remove_child(child)
			child.queue_free()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
