extends SceneTree

# The permanent upgrades that reward playing well, and the flowers of the repeatable ones.

const SAVE := "user://upgrades_prototype_test.cfg"
const STEP := 1.0 / 60.0

var run: Node
var roots: Node
var rooms: Node
var failed := false


func _initialize() -> void:
	run = (load("res://scenes/root_rooms_prototype.tscn") as PackedScene).instantiate()
	root.add_child(run)
	_run_checks.call_deferred()


func _run_checks() -> void:
	await process_frame
	roots = run.get("root_prototype")
	rooms = run.get("rooms_prototype")
	roots.set("meta_save_path", SAVE)
	rooms.set_physics_process(false)
	_check_blooms()
	_check_unbroken()
	_check_close_call()
	_check_perfect_guard()
	_check_clean_cut()
	_check_last_drops_and_spotless()
	_check_skipping()
	_check_save()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	if not failed:
		print("Upgrade checks passed.")
	quit(1 if failed else 0)


func _own(ids: Array, levels: Dictionary = {}) -> void:
	var nodes: Array[String] = ["seed", "trunk"]
	nodes.append_array(ids)
	roots.set("unlocked_meta_nodes", nodes)
	roots.set("repeat_levels", levels)
	rooms.call("apply_meta_combat_effects", roots.call("get_meta_combat_effects"))
	rooms.call("reset_combat_motion")
	rooms.set("unbroken_kills", 0)
	rooms.set("current_health", rooms.get("stats").max_health)


func _bug() -> PrototypeEnemy:
	for child in rooms.get_children():
		if child is PrototypeEnemy:
			rooms.remove_child(child)
			child.free()
	var bug: PrototypeEnemy = rooms.call(
		"_add_enemy", load("res://resources/woodlouse_stats.tres"), rooms.get("player_position") + Vector2(40.0, 0.0), false, 1, 0
	)
	bug.set_physics_process(false)
	bug.stats.max_health = 1000
	bug.current_health = 1000
	return bug


func _check_blooms() -> void:
	_own(["silk_guard", "extra_shoot", "sunlight"], {"thicker_bark": 4, "reach_damage": 2, "reach_speed": 2})
	_expect(roots.call("get_meta_effect", "centipede_heal") == 0.0, "Level 4 should not bloom.")
	_expect(is_equal_approx(roots.call("_get_meta_root_stat_bonus")["DAMAGE"], 0.2), "Reach should not bloom at level 4.")
	_own(["silk_guard", "extra_shoot", "sunlight"], {
		"thicker_bark": 5, "supple_stem": 5, "reach_damage": 2, "reach_speed": 3, "richer_soil": 5, "sweet_sap": 5,
	})
	_expect(is_equal_approx(roots.call("get_meta_effect", "centipede_heal"), 0.1), "Thicker Bark should bloom at level 5.")
	var reach: Dictionary = roots.call("_get_meta_root_stat_bonus")
	_expect(
		is_equal_approx(reach["ATTACK SPEED"], 0.4) and is_equal_approx(reach["DAMAGE"], 0.2),
		"Reach should bloom on its highest stat only."
	)
	rooms.call("apply_slow", 0.5, 3.0)
	rooms.call("try_dash")
	_expect(rooms.get("slow_timer") == 0.0 and rooms.get("slow_multiplier") == 1.0, "A bloomed Supple Stem should end a slow.")
	rooms.set("current_health", 10)
	run.call("_on_mid_boss_cleared")
	_expect(rooms.get("current_health") == 10 + ceili(rooms.get("stats").max_health * 0.1), "The Centipede should heal 10%.")
	run.get("run_experience").experience = 0.0
	run.call("_on_challenge_room_cleared", 0)
	_expect(is_equal_approx(run.get("run_experience").experience, 27.0), "A challenge should give 20 exp, plus 10% from Richer Soil and 25% from Sunlight.")
	run.get("pending_rewards").clear()


func _check_unbroken() -> void:
	_own([])
	var plain: int = rooms.call("get_attack_damage")
	rooms.call("count_unbroken_kill")
	_expect(rooms.get("unbroken_kills") == 0, "Without Unbroken no kills should be counted.")
	_own(["silk_guard", "silk_cutter", "unbroken"])
	var bug := _bug()
	bug.take_damage(5000)
	_expect(rooms.get("unbroken_kills") == 1, "A beaten bug should count once.")
	for _kill in range(14):
		rooms.call("count_unbroken_kill")
	_expect(rooms.get("unbroken_kills") == 10, "Unbroken should stop at 10 bugs.")
	_expect(rooms.call("get_attack_damage") == roundi(plain * 1.1), "Ten bugs should give 10% damage.")
	rooms.call("take_damage", 1)
	_expect(rooms.get("unbroken_kills") == 0, "Being hurt should reset Unbroken.")


func _check_close_call() -> void:
	_own(["sunlight", "quickstep", "close_call"])
	var away: Vector2 = rooms.get("player_position") + Vector2(30.0, 0.0)
	rooms.call("take_damage", 1, away)
	rooms.call("take_damage", 1, away)
	_expect(not rooms.get("close_call_ready"), "Safety after being hurt is not a close call.")
	rooms.call("reset_combat_motion")
	rooms.call("try_dash")
	rooms.call("take_damage", 5)
	_expect(not rooms.get("close_call_ready"), "A puddle should not count.")
	rooms.call("take_damage", 5, away)
	_expect(rooms.get("close_call_ready"), "Dashing through an attack should count.")
	var bug := _bug()
	var swing := {"damage": 1.0, "knockback": 0.0}
	var base: int = rooms.call("get_attack_damage")
	rooms.call("_strike", bug, swing, false, Vector2.RIGHT, 1.0)
	_expect(1000 - bug.current_health == roundi(base * 1.2), "The next hit should deal 20% more.")
	var left := bug.current_health
	rooms.call("_strike", bug, swing, false, Vector2.RIGHT, 1.0)
	_expect(left - bug.current_health == base, "Only one hit should get the bonus.")
	# Silk passes a dashing leaf without calling take_damage.
	rooms.call("reset_combat_motion")
	rooms.call("try_dash")
	bug.call("_throw_silk", rooms.get("player_position"), Vector2.RIGHT)
	bug.stats.projectile_speed = 1.0
	bug.call("_update_silk_shots", STEP)
	_expect(rooms.get("close_call_ready"), "Dashing through silk should count.")


func _check_perfect_guard() -> void:
	_own(["silk_guard", "silk_cutter", "perfect_guard"])
	var bug := _bug()
	rooms.call("try_dash")
	var charges: int = rooms.get("dash_charges")
	rooms.call("_start_secondary_guard")
	rooms.set("secondary_guard_timer", rooms.get("secondary_guard_timer") - 0.1)
	_expect(rooms.call("try_parry"), "The guard should parry.")
	_expect(rooms.get("dash_charges") == charges + 1, "A perfect parry should give a dash back.")
	_expect(is_equal_approx(bug.stagger_timer, 0.8), "A perfect parry should stun bugs close by.")
	bug.take_damage(1, Vector2.RIGHT)
	_expect(is_equal_approx(bug.stagger_timer, 0.8), "A light hit should not cut the stun short.")
	bug.stagger_timer = 0.0
	rooms.call("reset_combat_motion")
	rooms.call("try_dash")
	rooms.call("_start_secondary_guard")
	rooms.set("secondary_guard_timer", rooms.get("secondary_guard_timer") - 0.2)
	_expect(rooms.call("try_parry"), "A late parry should still parry.")
	_expect(rooms.get("dash_charges") == charges and bug.stagger_timer == 0.0, "A late parry should give nothing extra.")
	bug.heavy = true
	bug.stun(1.0)
	_expect(bug.stagger_timer == 0.0, "Bosses should not be stunned.")


func _check_clean_cut() -> void:
	_own(["extra_shoot", "crossbreeding", "clean_cut"])
	var bug := _bug()
	var swing := {"damage": 1.0, "knockback": 100.0}
	rooms.call("_strike", bug, swing, true, Vector2.RIGHT, 1.0)
	_expect(is_equal_approx(bug.stagger_timer, 0.25), "Without a wind-up the stun should stay short.")
	bug.stagger_timer = 0.0
	bug.windup_active = true
	rooms.call("_strike", bug, swing, true, Vector2.RIGHT, 1.0)
	_expect(not bug.windup_active and is_equal_approx(bug.stagger_timer, 0.55), "An interrupt should stun 0.3s longer.")


func _check_last_drops_and_spotless() -> void:
	_own(["silk_guard", "waxy_cuticle", "last_drops", "sunlight", "quickstep", "spotless"])
	_bug().free()
	var room: Dictionary = rooms.get("rooms")[rooms.get("current_room_index")]
	var most: int = rooms.get("stats").max_health
	var experience: RefCounted = run.get("run_experience")
	for hurt: bool in [false, true]:
		var health := ceili(most * 0.3) - 1 if hurt else ceili(most * 0.3)
		room["cleared"] = false
		rooms.set("hurt_this_fight", hurt)
		rooms.set("current_health", health)
		experience.experience = 0.0
		rooms.call("clear_current_room")
		_expect(
			rooms.get("current_health") == health + (ceili(most * 0.1) if hurt else 0),
			"Last Drops should heal 10% below 30% health only."
		)
		_expect(
			is_equal_approx(experience.experience, 0.0 if hurt else 25.0 * 1.25),
			"Spotless should pay 25 exp and Sunlight's 25%, for unhurt fights only."
		)
	run.set("pending_level_ups", 0)


func _check_skipping() -> void:
	_own(["silk_guard"], {"sweet_sap": 3})
	rooms.set("current_health", 5)
	_expect(run.call("_skip_text") == "Skip and heal 16%", "The button should show the bigger heal.")
	run.set("pending_level_ups", 1)
	run.call("_on_level_up_skipped")
	_expect(rooms.get("current_health") == 5 + ceili(rooms.get("stats").max_health * 0.16), "Sweet Sap should heal more.")
	_own(["silk_guard"], {"sweet_sap": 5})
	run.get("run_experience").experience = 0.0
	_expect(run.call("_skip_text") == "Skip for 10 exp", "At full health a bloomed Sweet Sap should offer exp.")
	run.set("pending_level_ups", 1)
	run.call("_on_level_up_skipped")
	_expect(is_equal_approx(run.get("run_experience").experience, 10.0), "The skip should pay 10 exp.")
	rooms.set("current_health", 5)
	_expect(run.call("_skip_text") == "Skip and heal 20%", "Level 5 should heal 20%.")


# Buys every new node the way a click does, then loads the save again.
func _check_save() -> void:
	var bought := ["perfect_guard", "unbroken", "last_drops", "clean_cut", "close_call", "spotless"]
	_own(["silk_guard", "silk_cutter", "waxy_cuticle", "extra_shoot", "crossbreeding", "sunlight", "quickstep"])
	roots.set("bought_trees", [] as Array[String])
	# First Growth and six other branches cost 1 each, and Crossbreeding 3.
	roots.set("meta_total_fertilizer", 20)
	roots.set("meta_skill_points", 10)
	for id: String in bought:
		var node: Dictionary = roots.call("_meta_node_by_id", id)
		roots.call("_handle_meta_tree_click", (node["position"] + roots.get("camera_offset")) * float(roots.get("camera_zoom")))
	roots.set("unlocked_meta_nodes", ["seed"] as Array[String])
	roots.call("_load_meta_progression")
	_expect(roots.get("meta_skill_points") == 4, "Six new branches should cost 6.")
	for id: String in bought:
		_expect(roots.get("unlocked_meta_nodes").has(id), "%s should be bought and saved." % id)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)
