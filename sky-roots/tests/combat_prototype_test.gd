extends SceneTree

const Boss := preload("res://scripts/prototype_boss.gd")

const STEP := 1.0 / 60.0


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

	# Dash: moves, cannot be hurt, then cools down.
	var start: Vector2 = prototype.get("player_position")
	if not _expect(prototype.call("try_dash"), "Dash should start."):
		return
	if not _expect(not prototype.call("take_damage", 5), "A dashing leaf should not be hurt."):
		return
	for _frame in range(12):
		prototype.call("_physics_process", STEP)
	if not _expect(prototype.get("player_position").distance_to(start) > 90.0, "Dash should cover ground."):
		return
	if not _expect(not prototype.call("try_dash"), "Dash should have a cooldown."):
		return

	# Quickstep adds a second charge, and charges return one at a time.
	prototype.call("apply_meta_combat_effects", {"dash_charges": 1})
	prototype.call("reset_combat_motion")
	if not _expect(prototype.call("try_dash"), "First charge should dash."):
		return
	prototype.set("dash_timer", 0.0)
	if not _expect(prototype.call("try_dash"), "Second charge should dash."):
		return
	prototype.set("dash_timer", 0.0)
	if not _expect(not prototype.call("try_dash"), "No third charge."):
		return
	prototype.call("_recharge_dash", 1.15)
	if not _expect(prototype.get("dash_charges") == 1, "One charge should return at a time."):
		return
	prototype.call("apply_meta_combat_effects", {})

	# Second Wind adds a third charge on top of Quickstep. Removing it trims charges, and
	# repeated refreshes never refill a spent charge.
	prototype.call("apply_meta_combat_effects", {"dash_charges": 1})
	prototype.call("apply_unlocked_root_skills", ["second_wind"])
	prototype.call("reset_combat_motion")
	if not _expect(
		prototype.get("max_dash_charges") == 3 and prototype.get("dash_charges") == 3,
		"Second Wind with Quickstep should give three dash charges."
	):
		return
	prototype.call("apply_unlocked_root_skills", [])
	if not _expect(
		prototype.get("max_dash_charges") == 2 and prototype.get("dash_charges") == 2,
		"Removing Second Wind should trim charges to the new maximum."
	):
		return
	prototype.call("apply_unlocked_root_skills", ["second_wind"])
	if not _expect(prototype.call("try_dash"), "A charge should dash after Second Wind returns."):
		return
	prototype.set("dash_timer", 0.0)
	var charges_after_spend: int = prototype.get("dash_charges")
	prototype.call("apply_unlocked_root_skills", ["second_wind"])
	prototype.call("apply_unlocked_root_skills", ["second_wind", "second_wind"])
	if not _expect(
		prototype.get("dash_charges") == charges_after_spend,
		"Repeated skill refreshes should not refill a spent dash charge."
	):
		return
	prototype.call("apply_unlocked_root_skills", [])
	prototype.call("apply_meta_combat_effects", {})
	prototype.call("reset_combat_motion")

	# Light Step: dash cooldown is 10% shorter.
	prototype.call("apply_unlocked_root_skills", ["light_step"])
	if not _expect(
		is_equal_approx(prototype.call("_dash_cooldown"), 1.035),
		"Light Step should make the dash cooldown 1.035s."
	):
		return
	prototype.call("apply_unlocked_root_skills", [])

	# Long Stem: sword hit reach is 6% longer.
	prototype.call("apply_unlocked_root_skills", ["long_stem"])
	if not _expect(
		is_equal_approx(prototype.call("_sword_hit_reach"), 72.0 * 1.06),
		"Long Stem should lengthen sword reach by 6%."
	):
		return
	prototype.call("apply_unlocked_root_skills", [])

	# Slow resistance reduces the slow strength, not the duration.
	prototype.call("apply_meta_combat_effects", {"slow_resistance": 0.2})
	prototype.set("slow_multiplier", 1.0)
	prototype.call("apply_slow", 0.5, 1.0)
	if not _expect(
		is_equal_approx(prototype.get("slow_multiplier"), 0.6),
		"20% slow resistance should turn a 50% slow into a 40% slow."
	):
		return
	prototype.call("apply_meta_combat_effects", {})
	prototype.set("slow_multiplier", 1.0)
	prototype.set("slow_timer", 0.0)

	# Hit: knockback, then a short invulnerable window.
	prototype.call("reset_combat_motion")
	var source: Vector2 = prototype.get("player_position") + Vector2(20.0, 0.0)
	prototype.call("take_damage", 5, source)
	if not _expect(prototype.get("knockback_velocity").x < 0.0, "A hit should push the leaf away."):
		return
	if not _expect(not prototype.call("take_damage", 5), "A second hit should not land at once."):
		return

	# Finisher: more damage, shove, and it interrupts a wind-up.
	prototype.call("reset_combat_motion")
	var enemy := PrototypeEnemy.new()
	enemy.base_stats = load("res://resources/woodlouse_stats.tres")
	enemy.position = prototype.get("player_position") + Vector2(50.0, 0.0)
	prototype.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.windup_active = true
	prototype.set("swing_direction", Vector2.RIGHT)
	prototype.set("combo_stage", 2)
	prototype.call("_hit_targets")
	if not _expect(
		enemy.current_health == 55 - 26 and not enemy.windup_active and enemy.knockback_velocity.x > 0.0,
		"The second swing should hit harder, push, and interrupt."
	):
		return
	enemy.queue_free()

	# A floor 1 woodlouse takes three base hits: swing, finisher, swing.
	var louse_health: int = load("res://resources/woodlouse_stats.tres").max_health
	var swing: int = prototype.get("stats").attack_damage
	var finisher := roundi(swing * 1.3)
	if not _expect(
		swing + finisher < louse_health and swing + finisher + swing >= louse_health,
		"A base woodlouse should take three hits."
	):
		return

	# Last-moved aim follows the pointer when still and only leans toward it when moving.
	prototype.set("attack_aim_mode", 1)
	var mouse_aim: Vector2 = prototype.call("_get_mouse_aim_direction")
	prototype.set("player_is_moving", false)
	if not _expect(
		prototype.call("_get_attack_direction").is_equal_approx(mouse_aim),
		"A still leaf should aim at the pointer."
	):
		return
	prototype.set("player_is_moving", true)
	prototype.set("last_moved_direction", -mouse_aim.rotated(0.5))
	var leaned: Vector2 = prototype.call("_get_attack_direction")
	if not _expect(
		is_equal_approx(absf(leaned.angle_to(-mouse_aim.rotated(0.5))), 0.35),
		"A moving leaf should lean only slightly toward the pointer."
	):
		return
	prototype.set("attack_aim_mode", 0)

	# The guard holds the blade across the front, centered on the aim.
	prototype.set("guard_pose_angle", 0.0)
	var pose: Dictionary = prototype.call("_get_guard_pose")
	var blade := Vector2.RIGHT.rotated(pose["angle"])
	var middle: Vector2 = pose["origin"] + blade * 32.0 - prototype.get("player_position")
	if not _expect(
		absf(blade.x) < 0.01 and middle.is_equal_approx(Vector2(26.0, 0.0)),
		"A parry should hold the sword parallel to the front of the leaf."
	):
		return

	# A swing holds its aim; between swings the sword turns with the pointer.
	var aim: Vector2 = prototype.call("_get_attack_direction")
	prototype.set("swing_direction", -aim)
	prototype.set("combo_stage", 1)
	prototype.set("swing_animating", true)
	prototype.call("_aim_between_swings", 1.0)
	if not _expect(prototype.get("swing_direction").is_equal_approx(-aim), "A swing should not turn midway."):
		return
	prototype.set("swing_animating", false)
	prototype.call("_aim_between_swings", 1.0)
	if not _expect(prototype.get("swing_direction").is_equal_approx(aim), "Between swings the sword should follow the aim."):
		return
	prototype.set("swing_direction", -aim)
	prototype.call("_start_combo_swing", false)
	if not _expect(prototype.get("swing_direction").is_equal_approx(aim), "The second swing should take the new aim."):
		return
	prototype.set("swing_animating", false)
	prototype.set("swing_active", false)
	prototype.set("combo_stage", 0)

	# Melee parry alone does not stop silk.
	prototype.set("meta_parry_unlocked", true)
	prototype.set("secondary_guard_timer", 0.3)
	if not _expect(not prototype.call("try_parry", true), "Projectiles should need Silk Cutter."):
		return

	# Parry stops silk with the upgrade.
	prototype.set("meta_parry_projectiles", true)
	prototype.set("meta_parry_unlocked", true)
	prototype.set("secondary_guard_timer", 0.3)
	var spitter := PrototypeEnemy.new()
	spitter.base_stats = load("res://resources/caterpillar_stats.tres")
	prototype.add_child(spitter)
	spitter.set_physics_process(false)
	spitter.position = prototype.get("player_position") + Vector2(100.0, 0.0)
	var health: int = prototype.get("current_health")
	spitter.silk_shots.append(PrototypeEnemy.SilkShot.new(prototype.get("player_position"), Vector2.LEFT))
	spitter.call("_update_silk_shots", 0.0)
	if not _expect(
		spitter.silk_shots.is_empty() and prototype.get("current_health") == health,
		"Parry should block silk."
	):
		return
	spitter.queue_free()

	# Rot patches only hurt once armed.
	var slug := PrototypeEnemy.new()
	slug.base_stats = load("res://resources/rot_slug_stats.tres")
	prototype.add_child(slug)
	slug.set_physics_process(false)
	slug.call("_perform_attack")
	slug.call("_update_rot_patches", 0.1)
	if not _expect(prototype.get("current_health") == health, "A new patch should not hurt yet."):
		return
	slug.call("_update_rot_patches", 0.8)
	if not _expect(prototype.get("current_health") < health, "An armed patch should hurt."):
		return
	slug.queue_free()
	await process_frame

	# Enemies grow with the floor.
	prototype.set("floor_number", 6)
	prototype.call("_spawn_enemy", load("res://resources/woodlouse_stats.tres"), Vector2.ZERO, false, 1, 0)
	var deep_enemy: PrototypeEnemy = prototype.get_child(prototype.get_child_count() - 1)
	if not _expect(
		deep_enemy.current_health == 83 and deep_enemy.stats.attack_damage == 15,
		"Floor 6 enemies should be tougher and hit harder."
	):
		return
	deep_enemy.queue_free()
	prototype.set("floor_number", 1)
	await process_frame

	# The map travels to cleared rooms only, and not during a fight.
	if not _expect(not prototype.call("_teleport_to_room", 1), "No travel during a fight."):
		return
	_clear(prototype)
	await process_frame
	var map_rooms: Array = prototype.get("rooms")
	var visible: Vector2 = prototype.get_viewport_rect().size / prototype.get("camera").zoom
	var origin: Vector2 = prototype.get("camera").get_screen_center_position() - visible * 0.5
	var rects: Array = prototype.call("_room_map_layout", origin, visible)["rects"]
	if not _expect(prototype.call("_map_room_at", rects[1].get_center()) == 1, "Map boxes should be clickable."):
		return
	map_rooms[1]["cleared"] = false
	if not _expect(not prototype.call("_teleport_to_room", 1), "Uncleared rooms are not reachable."):
		return
	map_rooms[1]["cleared"] = true
	if not _expect(
		prototype.call("_teleport_to_room", 1) and prototype.get("current_room_index") == 1,
		"A cleared room should be reachable from the map."
	):
		return

	# The final floor's exit room holds the boss.
	var options: Array = prototype.get("prepared_floor_options")
	prototype.call("_load_floor_option", options[5][0])
	await process_frame
	var rooms: Array = prototype.get("rooms")
	var exit_index := -1
	for index in range(rooms.size()):
		if rooms[index].get("has_boss", false):
			exit_index = index
	if not _expect(exit_index >= 0 and rooms[exit_index]["special_type"] == "exit", "The boss should guard the exit."):
		return
	_clear(prototype)
	await process_frame
	prototype.set("current_room_index", exit_index)
	prototype.call("_spawn_room_enemies")
	if not _expect(prototype.call("_active_enemy_count") == 1, "The boss room should hold only the boss."):
		return
	var boss: PrototypeEnemy
	for child in prototype.get_children():
		if child is PrototypeEnemy and not child.is_queued_for_deletion():
			boss = child
	boss.set_physics_process(false)
	prototype.set("player_position", Vector2.ZERO)
	prototype.set("floor_number", 6)
	if not _expect(not prototype.call("_try_enter_door"), "The exit should stay shut while the boss lives."):
		return
	boss.take_damage(400, Vector2(500.0, 0.0), true)
	await process_frame
	if not _expect(
		boss.knockback_velocity == Vector2.ZERO and prototype.call("_active_enemy_count") == 3,
		"The boss should not be shoved and should call two woodlice at half health."
	):
		return
	if not _check_boss_attacks(prototype, boss):
		return
	_clear(prototype)
	await process_frame
	prototype.call("_refresh_room_clear_state")
	if not _expect(
		prototype.call("_try_enter_door") and prototype.get("run_outcome") == "victory",
		"Defeating the boss should allow victory."
	):
		return
	# Dew Drop: clearing a room with enemies heals 3% once.
	prototype.call("apply_unlocked_root_skills", ["dew_drop"])
	_clear(prototype)
	await process_frame
	var dew_room: Dictionary = prototype.get("rooms")[prototype.get("current_room_index")]
	dew_room["cleared"] = false
	dew_room["starting_enemy_count"] = 3
	dew_room["reinforcement_wave_limit"] = 0
	var max_health: int = prototype.get("stats").max_health
	prototype.set("current_health", 10)
	prototype.call("_refresh_room_clear_state")
	if not _expect(
		prototype.get("current_health") == mini(max_health, 10 + ceili(max_health * 0.03)),
		"Dew Drop should heal 3% of max health when a room is cleared."
	):
		return
	prototype.set("current_health", 10)
	prototype.call("_refresh_room_clear_state")
	if not _expect(
		prototype.get("current_health") == 10,
		"Dew Drop should heal only once per room."
	):
		return
	prototype.call("apply_unlocked_root_skills", [])

	# Cutting and replanting a Health root must not heal.
	var totals := {"DAMAGE": 0.0, "MOVEMENT": 0.0, "ATTACK SPEED": 0.0, "HEALTH": 1.0}
	prototype.call("apply_root_stat_totals", totals)
	prototype.set("current_health", 50)
	totals["HEALTH"] = 0.0
	prototype.call("apply_root_stat_totals", totals)
	totals["HEALTH"] = 1.0
	prototype.call("apply_root_stat_totals", totals)
	if not _expect(
		prototype.get("current_health") == 50,
		"Losing and regaining max health should not heal."
	):
		return
	if not _check_new_stats(prototype):
		return
	prototype.queue_free()
	quit()


func _totals(evasion: float, momentum: float, health := 0.0) -> Dictionary:
	return {
		"DAMAGE": 0.0,
		"MOVEMENT": 0.0,
		"ATTACK SPEED": 0.0,
		"HEALTH": health,
		"EVASION": evasion,
		"MOMENTUM": momentum
	}


# Dodges come from a bag of 20 draws with N dodges, drawn without replacement.
func _check_new_stats(prototype: Node) -> bool:
	prototype.call("apply_meta_combat_effects", {})
	prototype.call("apply_unlocked_root_skills", [])
	prototype.get("combat_rng").seed = 4242

	# Exactly N dodges in every 20 draws, for N = 0..4.
	for points in range(0, 5):
		prototype.call("apply_root_stat_totals", _totals(float(points), 0.0, 0.0))
		var dodges := 0
		for _draw in range(20):
			if prototype.call("_draw_dodge"):
				dodges += 1
		if not _expect(dodges == points, "EVASION %d should give %d dodges in 20 draws (got %d)." % [points, points, dodges]):
			return false
	# Fractional points floor: 3.9 is 3 dodges, and anything past 4 is capped at 4.
	prototype.call("apply_root_stat_totals", _totals(3.9, 0.0))
	if not _expect(prototype.get("dodge_points") == 3, "EVASION should count full points only."):
		return false
	prototype.call("apply_root_stat_totals", _totals(9.0, 0.0))
	if not _expect(prototype.get("dodge_points") == 4, "EVASION should cap at four dodges."):
		return false

	# A refresh with the same N leaves the bag alone.
	prototype.call("reset_combat_motion")
	prototype.call("apply_root_stat_totals", _totals(2.0, 0.0))
	var cycle_dodges := 0
	for _draw in range(7):
		if prototype.call("_draw_dodge"):
			cycle_dodges += 1
	var bag_before: int = prototype.call("get_dodge_bag_state")["remaining"]
	prototype.call("apply_root_stat_totals", _totals(2.0, 0.0))
	prototype.call("apply_root_stat_totals", _totals(2.4, 0.0))
	if not _expect(
		prototype.call("get_dodge_bag_state")["remaining"] == bag_before,
		"Refreshing with the same EVASION should not rebuild the bag."
	):
		return false
	for _draw in range(13):
		if prototype.call("_draw_dodge"):
			cycle_dodges += 1
	if not _expect(cycle_dodges == 2, "The 20 draws of a cycle should contain exactly two dodges."):
		return false

	# Cutting and replanting cannot farm dodges: the cycle keeps the dodges it already used.
	prototype.call("apply_root_stat_totals", _totals(2.0, 0.0))
	var used := 0
	for _draw in range(5):
		if prototype.call("_draw_dodge"):
			used += 1
	prototype.call("apply_root_stat_totals", _totals(0.0, 0.0))
	prototype.call("apply_root_stat_totals", _totals(2.0, 0.0))
	var replanted := 0
	for _draw in range(15):
		if prototype.call("_draw_dodge"):
			replanted += 1
	if not _expect(
		used + replanted == 2,
		"Cutting and replanting should not reset the cycle (used %d, then %d)." % [used, replanted]
	):
		return false

	# Through take_damage: with N = 4, four of every 20 hits are avoided.
	prototype.call("apply_root_stat_totals", _totals(4.0, 0.0))
	prototype.call("reset_combat_motion")
	var avoided := 0
	for _hit in range(20):
		prototype.set("current_health", prototype.get("stats").max_health)
		prototype.call("reset_combat_motion")
		if not prototype.call("take_damage", 1):
			avoided += 1
	if not _expect(avoided == 4, "Four of 20 hits should be dodged with EVASION 4 (got %d)." % avoided):
		return false
	prototype.call("apply_root_stat_totals", _totals(0.0, 0.0))
	prototype.set("current_health", prototype.get("stats").max_health)
	prototype.call("reset_combat_motion")
	if not _expect(
		prototype.call("take_damage", 1) and prototype.call("get_dodge_bag_state")["points"] == 0,
		"With no EVASION every hit should land."
	):
		return false

	# Root stats no longer add reach; only Long Stem lengthens the sword.
	prototype.call("apply_root_stat_totals", _totals(0.0, 0.0))
	if not _expect(is_equal_approx(prototype.call("_sword_hit_reach"), 72.0), "Sword reach should be unchanged without Long Stem."):
		return false
	prototype.call("apply_unlocked_root_skills", [])

	# MOMENTUM: +4% per point while moving, capped at +20%; nothing while still.
	prototype.call("apply_root_stat_totals", _totals(0.0, 3.0))
	prototype.set("player_is_moving", false)
	if not _expect(prototype.call("get_attack_damage") == 20, "Momentum should not apply while standing still."):
		return false
	prototype.set("player_is_moving", true)
	if not _expect(prototype.call("get_attack_damage") == 22, "Momentum 3 should add 12%% while moving (20 -> 22)."):
		return false
	prototype.call("apply_root_stat_totals", _totals(0.0, 9.0))
	if not _expect(prototype.call("get_attack_damage") == 24, "Momentum should cap at +20%% (20 -> 24)."):
		return false
	prototype.set("player_is_moving", false)

	# Deep Roots still covers only the four core stats.
	prototype.call("apply_unlocked_root_skills", ["deep_roots"])
	prototype.call("apply_root_stat_totals", _totals(0.0, 0.0, 0.0))
	var deep_totals: Dictionary = prototype.get("root_stat_totals")
	if not _expect(
		is_equal_approx(deep_totals["HEALTH"], 0.5) and is_equal_approx(deep_totals["EVASION"], 0.0),
		"Deep Roots should add 0.5 to core stats only."
	):
		return false
	prototype.call("apply_unlocked_root_skills", [])
	prototype.call("apply_root_stat_totals", _totals(0.0, 0.0))
	return true


func _clear(prototype: Node) -> void:
	for child in prototype.get_children():
		if child is PrototypeEnemy:
			child.queue_free()


# Steps the boss by hand. It is below half health here, so it may charge twice.
func _check_boss_attacks(prototype: Node, boss: PrototypeEnemy) -> bool:
	var arena: Rect2 = boss.get("arena")
	prototype.set("invulnerable_timer", 999.0)
	_ready_boss(prototype, boss, 0, Vector2(arena.end.x - 200.0, 0.0), Vector2(arena.end.x, 0.0))
	if not _expect(_step_boss_until(boss, Boss.State.DAZED), "A charge into a wall should daze the boss."):
		return false
	_ready_boss(prototype, boss, 0, Vector2(arena.position.x, 0.0), Vector2(arena.position.x + 100.0, 0.0))
	if not _expect(
		_step_boss_until(boss, Boss.State.CHARGING)
		and _step_boss_until(boss, Boss.State.WINDUP)
		and boss.get("attack") == "charge"
		and _step_boss_until(boss, Boss.State.CHARGING),
		"A weakened boss should charge twice when no wall stops it."
	):
		return false
	_ready_boss(prototype, boss, 2, Vector2.ZERO, Vector2(150.0, 0.0))
	if not _expect(_step_boss_until(boss, Boss.State.BURROWED), "The boss should tunnel."):
		return false
	var health := boss.current_health
	boss.take_damage(50)
	if not _expect(boss.current_health == health and boss.untouchable, "The boss should be safe underground."):
		return false
	if not _expect(
		_step_boss_until(boss, Boss.State.HUNTING)
		and not boss.untouchable
		and boss.position.distance_to(prototype.get("player_position")) < 1.0
		and boss.attack_cooldown > 1.0,
		"The boss should surface under the leaf and then leave an opening."
	):
		return false
	prototype.set("invulnerable_timer", 0.0)
	prototype.set("player_position", Vector2.ZERO)
	return true


func _ready_boss(prototype: Node, boss: PrototypeEnemy, attack: int, from: Vector2, leaf: Vector2) -> void:
	boss.call("_enter", Boss.State.HUNTING)
	boss.set("charging_again", false)
	boss.set("next_attack", attack)
	boss.attack_cooldown = 0.0
	boss.position = from
	prototype.set("player_position", leaf)


func _step_boss_until(boss: PrototypeEnemy, wanted: int) -> bool:
	for _tick in range(300):
		boss.call("_physics_process", 1.0 / 60.0)
		if boss.get("state") == wanted:
			return true
	return false


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
