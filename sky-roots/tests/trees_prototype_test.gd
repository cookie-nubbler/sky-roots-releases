extends SceneTree

# Fights as each tree: stats, weapons, traits, abilities and their own stat zones.

const TreeTypes := preload("res://scripts/tree_types.gd")
const Weapons := preload("res://scripts/weapons.gd")
const STEP := 1.0 / 60.0
const NO_ROOTS := {
	"DAMAGE": 0.0, "MOVEMENT": 0.0, "ATTACK SPEED": 0.0, "HEALTH": 0.0, "EVASION": 0.0, "MOMENTUM": 0.0
}


func _initialize() -> void:
	var scene := load("res://scenes/underground_rooms_prototype.tscn") as PackedScene
	var prototype := scene.instantiate()
	root.add_child(prototype)
	call_deferred("_run_checks", prototype)


func _run_checks(prototype: Node) -> void:
	await process_frame
	prototype.set_physics_process(false)
	prototype.call("_start_run", 1937)
	for child in prototype.get_children():
		if child is PrototypeEnemy:
			child.queue_free()
	await process_frame
	if (
		_check_data()
		and _check_stats(prototype)
		and await _check_combo(prototype)
		and await _check_fan(prototype)
		and await _check_switch(prototype)
		and await _check_bow(prototype)
		and await _check_samara(prototype)
		and await _check_hammer(prototype)
		and await _check_lance(prototype)
		and await _check_daggers(prototype)
		and await _check_coconut(prototype)
		and await _check_flail(prototype)
		and await _check_petal_step(prototype)
		and await _check_traits(prototype)
		and await _check_abilities(prototype)
		and await _check_new_abilities(prototype)
		and await _check_shed_bark(prototype)
		and await _check_windfall(prototype)
		and await _check_great_toll(prototype)
		and await _check_own_stats(prototype)
		and await _check_hit_bonuses(prototype)
	):
		quit(0)


# Every entry names things that exist, and weapons stay near the sword's strength.
func _check_data() -> bool:
	var sword_rate := _damage_rate(Weapons.WEAPONS["sword"], 1.0)
	for tree_id: String in TreeTypes.TREE_IDS:
		var tree: Dictionary = TreeTypes.TREES.get(tree_id, {})
		if not _expect(Weapons.WEAPONS.has(tree.get("weapon", "")), "%s needs a real weapon." % tree_id):
			return false
		var unlock: Dictionary = tree["unlock"]
		if not _expect(
			unlock.is_empty() or int(unlock.get("fertilizer", 0)) > 0 or TreeTypes.FEATS.has(unlock.get("feat", "")),
			"%s needs a way to unlock it." % tree_id
		):
			return false
		var weapon: Dictionary = Weapons.WEAPONS[tree["weapon"]]
		var best := _damage_rate(weapon, weapon.get("tip_damage", 1.0))
		# Fighting from afar is safer, so it deals less.
		var limits := Vector2(0.6, 0.8) if weapon.get("ranged", false) else Vector2(0.85, 1.05)
		if not _expect(
			best <= sword_rate * limits.y and best >= sword_rate * limits.x,
			"The %s should be about as strong as the sword, not %.2f of it." % [weapon["name"], best / sword_rate]
		):
			return false
	return _expect(TreeTypes.TREES.size() == TreeTypes.TREE_IDS.size(), "Every tree should be listed.")


# Damage a combo deals to one bug per unit of time.
func _damage_rate(weapon: Dictionary, multiplier: float) -> float:
	var total := 0.0
	for swing: Dictionary in weapon["swings"]:
		var hits := 2.0 if swing.get("shot", {}).get("returns", false) else 1.0
		total += float(swing["damage"]) * multiplier * hits
	return total / (weapon["swings"].size() * float(weapon["tempo"]))


func _check_stats(prototype: Node) -> bool:
	for expected: Array in [["oak", 50, 230.0], ["cherry", 40, 248.0], ["willow", 60, 207.0], ["pine", 55, 212.0],
			["maple", 45, 239.0], ["baobab", 75, 196.0], ["blackthorn", 42, 242.0],
			["birch", 38, 253.0], ["palm", 50, 223.0], ["ginkgo", 65, 202.0], ["oak", 50, 230.0]]:
		prototype.call("apply_tree", expected[0])
		var stats: PlayerStats = prototype.get("stats")
		if not _expect(
			stats.max_health == expected[1] and prototype.get("current_health") == expected[1]
			and is_equal_approx(stats.movement_speed, expected[2]) and stats.attack_damage == 20,
			"The %s should start with its own health and speed." % expected[0]
		):
			return false
	return true


# The fan's combo takes three swings, and only the last one is the finisher.
func _check_combo(prototype: Node) -> bool:
	_reset(prototype, "cherry")
	for expected: Array in [[true, 0, 1], [false, 1, 1], [false, 2, 2]]:
		prototype.call("_start_combo_swing", expected[0])
		if not _expect(
			prototype.get("combo_step") == expected[1] and prototype.get("combo_stage") == expected[2],
			"Fan swing %d is out of order." % (expected[1] + 1)
		):
			return false
	if not _expect(
		is_equal_approx(prototype.get("attack_cooldown"), 0.65 * 0.65), "The fan should swing faster than the sword."
	):
		return false
	_reset(prototype, "oak")
	prototype.call("_start_combo_swing", true)
	prototype.call("_start_combo_swing", false)
	return _expect(prototype.get("combo_stage") == 2, "The sword's second swing should still be its finisher.")


func _check_fan(prototype: Node) -> bool:
	await _reset(prototype, "cherry")
	var near := _spawn(prototype, Vector2(50.0, 0.0))
	var far := _spawn(prototype, Vector2(210.0, 0.0))
	var beyond := _spawn(prototype, Vector2(330.0, 0.0))
	var behind := _spawn(prototype, Vector2(-120.0, 0.0))
	far.windup_active = true
	_swing(prototype, 1, 0)
	if not _expect(near.current_health == 989 and far.current_health == 1000, "A slap should hit close bugs for 11."):
		return false
	_swing(prototype, 2, 2)
	if not _expect(near.current_health == 989, "The gust should do the finisher's hitting, not the fan."):
		return false
	_step_tree(prototype, 40)
	return _expect(
		near.current_health == 969 and far.current_health == 980 and not far.windup_active
		and beyond.current_health == 1000 and behind.current_health == 1000
		and prototype.get("tree_combat").shots.is_empty(),
		"The gust should hit each bug in its path once, interrupt, and end after 240."
	)


func _check_switch(prototype: Node) -> bool:
	await _reset(prototype, "willow")
	var close := _spawn(prototype, Vector2(60.0, 0.0))
	var tip := _spawn(prototype, Vector2(125.0, 0.0))
	var side := _spawn(prototype, Vector2(80.0, 80.0))
	_swing(prototype, 1, 0)
	return _expect(
		close.current_health == 984 and tip.current_health == 976 and side.current_health == 1000,
		"The switch should hit for 16, for 24 at the tip, and miss bugs to the side."
	)


func _check_bow(prototype: Node) -> bool:
	await _reset(prototype, "pine")
	var first := _spawn(prototype, Vector2(150.0, 0.0))
	var second := _spawn(prototype, Vector2(260.0, 0.0))
	_swing(prototype, 1, 0)
	_step_tree(prototype, 40)
	if not _expect(
		first.current_health == 988 and second.current_health == 1000
		and prototype.get("tree_combat").shots.is_empty(),
		"A needle should stop in the first bug for 12."
	):
		return false
	_swing(prototype, 2, 2)
	_step_tree(prototype, 40)
	if not _expect(
		first.current_health == 966 and second.current_health == 978, "The third needle should fly through bugs for 22."
	):
		return false
	# Walls stop needles, even with a bug behind them.
	var walls: Rect2 = prototype.call("room_bounds")
	var outside := _spawn(prototype, Vector2(walls.end.x + 80.0, 200.0))
	prototype.set("player_position", Vector2(walls.end.x - 30.0, 200.0))
	_swing(prototype, 2, 2)
	_step_tree(prototype, 40)
	return _expect(outside.current_health == 1000, "A needle should stop at the wall.")


func _check_samara(prototype: Node) -> bool:
	await _reset(prototype, "maple")
	var bug := _spawn(prototype, Vector2(120.0, 0.0))
	var beyond := _spawn(prototype, Vector2(260.0, 0.0))
	_swing(prototype, 2, 1)
	_step_tree(prototype, 15)
	if not _expect(bug.current_health == 988, "The samara should hit once for 12 on its way out."):
		return false
	# It comes back to where the leaf is now.
	prototype.set("player_position", Vector2(0.0, 30.0))
	_step_tree(prototype, 60)
	return _expect(
		bug.current_health == 976 and beyond.current_health == 1000
		and prototype.get("tree_combat").shots.is_empty(),
		"The samara should hit again on its way back, then be caught."
	)


func _check_hammer(prototype: Node) -> bool:
	await _reset(prototype, "baobab")
	var ahead := _spawn(prototype, Vector2(90.0, 0.0))
	var beside := _spawn(prototype, Vector2(62.0, 60.0))
	var behind := _spawn(prototype, Vector2(-70.0, 0.0))
	_swing(prototype, 1, 0)
	if not _expect(ahead.current_health == 970 and behind.current_health == 1000, "The sweep should hit for 30."):
		return false
	var before := beside.current_health
	ahead.windup_active = true
	_swing(prototype, 2, 1)
	return _expect(
		ahead.current_health == 928 and beside.current_health == before - 42 and behind.current_health == 1000
		and not ahead.windup_active,
		"The slam should hit and interrupt everything around its point for 42."
	)


func _check_lance(prototype: Node) -> bool:
	await _reset(prototype, "blackthorn")
	var far := _spawn(prototype, Vector2(110.0, 0.0))
	var side := _spawn(prototype, Vector2(70.0, 60.0))
	_swing(prototype, 1, 0)
	_swing(prototype, 2, 2)
	return _expect(
		far.current_health == 1000 - 14 - 27 and side.current_health == 1000,
		"The lance should reach far for 14 and 27, and miss bugs to the side."
	)


# Quick Cuts: every hit in a row is worth 3% more, until 1.5 seconds pass without one.
func _check_daggers(prototype: Node) -> bool:
	await _reset(prototype, "birch")
	var combat: Node = prototype.get("tree_combat")
	var bug := _spawn(prototype, Vector2(50.0, 0.0))
	var beside := _spawn(prototype, Vector2(45.0, 20.0))
	_swing(prototype, 1, 0)
	if not _expect(
		bug.current_health == 992 and beside.current_health == 992 and combat.streak == 1,
		"A cut should hit for 8, and hitting two bugs at once should count as one hit in a row."
	):
		return false
	for _hit in range(9):
		_swing(prototype, 1, 1)
	if not _expect(
		combat.streak == 6 and is_equal_approx(combat.attack_multiplier(), 1.18), "Quick Cuts should stop at 18%."
	):
		return false
	var before := bug.current_health
	_swing(prototype, 2, 3)
	if not _expect(bug.current_health == before - 20, "Both blades should hit for 20 at the end of a long row."):
		return false
	_step_tree(prototype, 95)
	if not _expect(combat.streak == 0, "Waiting should end the row."):
		return false
	bug.position = Vector2(300.0, 0.0)
	beside.position = Vector2(300.0, 0.0)
	_swing(prototype, 1, 0)
	return _expect(combat.streak == 0, "A cut that misses should not count.")


# Coconuts leap from bug to bug, but never hit one twice.
func _check_coconut(prototype: Node) -> bool:
	await _reset(prototype, "palm")
	var row: Array[PrototypeEnemy] = []
	for place: Vector2 in [Vector2(150.0, 0.0), Vector2(200.0, 90.0), Vector2(120.0, 160.0), Vector2(40.0, 220.0)]:
		row.append(_spawn(prototype, place))
	var lonely := _spawn(prototype, Vector2(-300.0, -100.0))
	_swing(prototype, 1, 0)
	_step_tree(prototype, 90)
	if not _expect(
		_health(row) == [984, 984, 1000, 1000] and prototype.get("tree_combat").shots.is_empty(),
		"The first coconut should hit one bug for 16 and leap to one more."
	):
		return false
	_swing(prototype, 2, 1)
	_step_tree(prototype, 120)
	if not _expect(
		_health(row) == [963, 963, 979, 979] and lonely.current_health == 1000
		and prototype.get("tree_combat").shots.is_empty(),
		"The second coconut should hit four bugs for 21, each of them once."
	):
		return false
	await _reset(prototype, "palm")
	var alone := _spawn(prototype, Vector2(150.0, 0.0))
	_swing(prototype, 2, 1)
	_step_tree(prototype, 60)
	return _expect(
		alone.current_health == 979 and prototype.get("tree_combat").shots.is_empty(),
		"A coconut with nowhere to leap should stop."
	)


func _check_flail(prototype: Node) -> bool:
	await _reset(prototype, "ginkgo")
	var ahead := _spawn(prototype, Vector2(80.0, 0.0))
	var behind := _spawn(prototype, Vector2(-100.0, 0.0))
	var far := _spawn(prototype, Vector2(-200.0, 0.0))
	_swing(prototype, 1, 0)
	if not _expect(ahead.current_health == 976 and behind.stagger_timer == 0.0, "The bell should hit for 24."):
		return false
	_swing(prototype, 2, 2)
	return _expect(
		ahead.current_health == 942 and is_equal_approx(ahead.stagger_timer, 0.5)
		and behind.current_health == 1000 and is_equal_approx(behind.stagger_timer, 0.5)
		and far.stagger_timer == 0.0,
		"The last blow should hit for 34 and stun every bug within 120 for half a second."
	)


func _health(bugs: Array[PrototypeEnemy]) -> Array:
	return bugs.map(func(bug: PrototypeEnemy) -> int: return bug.current_health)


func _check_traits(prototype: Node) -> bool:
	await _reset(prototype, "maple")
	prototype.set("current_health", 23)
	if not _expect(prototype.call("get_attack_damage") == 20, "Autumn Fire should wait until below half health."):
		return false
	prototype.set("current_health", 22)
	if not _expect(prototype.call("get_attack_damage") == 23, "Autumn Fire should add 15% damage."):
		return false

	await _reset(prototype, "blackthorn")
	prototype.set("invulnerable_timer", 0.0)
	var near := _spawn(prototype, Vector2(80.0, 0.0))
	var far := _spawn(prototype, Vector2(180.0, 0.0))
	prototype.call("take_damage", 5)
	return _expect(
		near.current_health == 988 and near.knockback_velocity.x > 0.0 and far.current_health == 1000,
		"Prickles should hurt bugs close by for 12 when the leaf is hurt."
	)


func _check_petal_step(prototype: Node) -> bool:
	await _reset(prototype, "cherry")
	var crossed := _spawn(prototype, Vector2(50.0, 0.0))
	var missed := _spawn(prototype, Vector2(50.0, 90.0))
	var combat: Node = prototype.get("tree_combat")
	combat.on_dash_started()
	combat.on_dash_moved(Vector2.ZERO, Vector2(40.0, 0.0))
	combat.on_dash_moved(Vector2(40.0, 0.0), Vector2(110.0, 0.0))
	if not _expect(
		crossed.current_health == 992 and missed.current_health == 1000,
		"A dash should cut a bug once for 40% damage."
	):
		return false
	combat.on_dash_started()
	combat.on_dash_moved(Vector2.ZERO, Vector2(110.0, 0.0))
	if not _expect(crossed.current_health == 984, "The next dash should cut it again."):
		return false
	combat.set_tree(TreeTypes.tree("oak"))
	combat.on_dash_moved(Vector2.ZERO, Vector2(110.0, 0.0))
	return _expect(crossed.current_health == 984, "Other trees should not cut with a dash.")


func _check_abilities(prototype: Node) -> bool:
	await _reset(prototype, "oak")
	var combat: Node = prototype.get("tree_combat")
	if not _expect(not combat.try_ability(), "The oak has no ability."):
		return false

	await _reset(prototype, "cherry")
	var near := _spawn(prototype, Vector2(100.0, 0.0))
	var far := _spawn(prototype, Vector2(200.0, 0.0))
	near.windup_active = true
	if not _expect(combat.try_ability() and not combat.try_ability(), "Petal Burst should need to recharge."):
		return false
	if not _expect(
		near.current_health == 990 and near.knockback_velocity.x > 0.0 and not near.windup_active
		and far.current_health == 1000,
		"Petal Burst should hurt, shove and interrupt bugs close by only."
	):
		return false
	# A new room clears effects but must not hand the ability back.
	prototype.call("reset_combat_motion")
	if not _expect(not combat.try_ability(), "Changing rooms should not recharge an ability."):
		return false
	_step_tree(prototype, 10 * 60 + 2)
	if not _expect(combat.try_ability(), "Petal Burst should be ready after 10 seconds."):
		return false

	# Gather slides bugs to the whip's tip from both sides.
	await _reset(prototype, "willow")
	var pulled := _spawn(prototype, Vector2(220.0, 0.0))
	var pushed := _spawn(prototype, Vector2(0.0, 40.0))
	combat.try_ability()
	for _tick in range(60):
		for bug: PrototypeEnemy in [pulled, pushed]:
			bug.position += bug.knockback_velocity * STEP
			bug.knockback_velocity = bug.knockback_velocity.move_toward(Vector2.ZERO, PrototypeEnemy.KNOCKBACK_FRICTION * STEP)
	return _expect(
		absf(pulled.position.x - 112.5) < 8.0 and absf(pushed.position.y - 112.5) < 8.0
		and pulled.current_health == 995,
		"Gather should bring bugs to the tip of the whip."
	)


func _check_new_abilities(prototype: Node) -> bool:
	var combat: Node = prototype.get("tree_combat")
	await _reset(prototype, "pine")
	var ring: Array[PrototypeEnemy] = []
	for angle: float in [0.0, PI * 0.5, PI]:
		ring.append(_spawn(prototype, Vector2.from_angle(angle) * 150.0))
	combat.try_ability()
	_step_tree(prototype, 40)
	for bug in ring:
		if not _expect(bug.current_health == 991, "Needle Ring should hit bugs on every side for 9."):
			return false

	await _reset(prototype, "baobab")
	prototype.set("invulnerable_timer", 0.0)
	combat.try_ability()
	if not _expect(
		not prototype.call("take_damage", 10) and prototype.get("current_health") == 75, "Bark Up should block a hit."
	):
		return false
	prototype.set("invulnerable_timer", 0.0)
	if not _expect(
		prototype.call("take_damage", 10) and prototype.get("current_health") == 65, "Bark Up should block one hit only."
	):
		return false
	await _reset(prototype, "baobab")
	prototype.set("invulnerable_timer", 0.0)
	combat.try_ability()
	_step_tree(prototype, 4 * 60 + 2)
	if not _expect(prototype.call("take_damage", 10), "Bark Up should fall off after 4 seconds."):
		return false

	await _reset(prototype, "blackthorn")
	var charges: int = prototype.get("dash_charges")
	var crossed := _spawn(prototype, Vector2(60.0, 0.0))
	if not _expect(
		combat.try_ability() and prototype.get("dash_timer") > 0.0 and prototype.get("dash_charges") == charges
		and prototype.call("is_invulnerable"),
		"Skewer should charge without using a dash."
	):
		return false
	combat.on_dash_moved(Vector2.ZERO, Vector2(50.0, 0.0))
	combat.on_dash_moved(Vector2(50.0, 0.0), Vector2(120.0, 0.0))
	if not _expect(crossed.current_health == 982, "Skewer should hit each bug once for 18."):
		return false
	# An ordinary dash afterwards does no damage.
	combat.on_dash_started()
	combat.on_dash_moved(Vector2.ZERO, Vector2(120.0, 0.0))
	prototype.set("dash_timer", 0.0)
	return _expect(crossed.current_health == 982, "Only Skewer should cut, not every dash.")


func _check_shed_bark(prototype: Node) -> bool:
	await _reset(prototype, "birch")
	var combat: Node = prototype.get("tree_combat")
	var near := _spawn(prototype, Vector2(60.0, 0.0))
	var far := _spawn(prototype, Vector2(150.0, 0.0))
	if not _expect(
		combat.try_ability() and prototype.get("dash_timer") > 0.0
		and prototype.get("dash_direction").is_equal_approx(-prototype.call("get_aim")),
		"Shed Bark should spring away from the aim."
	):
		return false
	_step_tree(prototype, 27)
	if not _expect(near.current_health == 1000, "The bark should wait before it bursts."):
		return false
	_step_tree(prototype, 5)
	prototype.set("dash_timer", 0.0)
	if not _expect(
		near.current_health == 982 and near.knockback_velocity.x > 0.0 and far.current_health == 1000
		and combat.fuses.is_empty(),
		"The bark should burst for 18 where the leaf stood."
	):
		return false
	# Leaving the room takes the bark away.
	combat.ability_cooldown = 0.0
	combat.try_ability()
	prototype.call("reset_combat_motion")
	_step_tree(prototype, 40)
	return _expect(near.current_health == 982, "Bark from the last room should not burst in the next one.")


# A beaten bug drops a coconut, and one that the coconut beats drops the next.
func _check_windfall(prototype: Node) -> bool:
	await _reset(prototype, "palm")
	var first := _spawn(prototype, Vector2(100.0, 0.0))
	var second := _spawn(prototype, Vector2(150.0, 0.0))
	var third := _spawn(prototype, Vector2(220.0, 0.0))
	second.current_health = 5
	first.take_damage(1000)
	if not _expect(second.current_health == 5, "The coconut should need a moment to fall."):
		return false
	_step_tree(prototype, 30)
	if not _expect(
		second.current_health == 0 and third.current_health == 1000, "The coconut should hit bugs around the beaten one."
	):
		return false
	_step_tree(prototype, 30)
	if not _expect(third.current_health == 992, "A bug beaten by a coconut should drop another, for 8."):
		return false
	await _reset(prototype, "oak")
	_spawn(prototype, Vector2(100.0, 0.0)).take_damage(1000)
	return _expect(prototype.get("tree_combat").fuses.is_empty(), "Other trees should not drop coconuts.")


func _check_great_toll(prototype: Node) -> bool:
	await _reset(prototype, "ginkgo")
	var combat: Node = prototype.get("tree_combat")
	var near := _spawn(prototype, Vector2(150.0, 0.0))
	var far := _spawn(prototype, Vector2(230.0, 0.0))
	near.windup_active = true
	combat.try_ability()
	return _expect(
		near.current_health == 992 and is_equal_approx(near.stagger_timer, 1.2) and not near.windup_active
		and near.knockback_velocity == Vector2.ZERO
		and far.current_health == 1000 and far.stagger_timer == 0.0,
		"Great Toll should hit bugs close by for 8 and hold them for 1.2 seconds."
	)


# NEEDLES, AUTUMN, SLOE, SILVER and SHORE strengthen some hits, and HEARTWOOD softens hits taken.
func _check_hit_bonuses(prototype: Node) -> bool:
	var combat: Node = prototype.get("tree_combat")
	for expected: Array in [
		["NEEDLES", Vector2(200.0, 0.0), 1000, false, 1.08, 1.2],
		["NEEDLES", Vector2(60.0, 0.0), 1000, false, 1.0, 1.0],
		["AUTUMN", Vector2(60.0, 0.0), 499, false, 1.08, 1.2],
		["AUTUMN", Vector2(60.0, 0.0), 500, false, 1.0, 1.0],
		["SLOE", Vector2(60.0, 0.0), 1000, true, 1.1, 1.25],
		["SLOE", Vector2(60.0, 0.0), 1000, false, 1.0, 1.0],
	]:
		for points: Array in [[2.0, expected[4]], [50.0, expected[5]]]:
			await _reset(prototype, "oak", {expected[0]: points[0]})
			var bug := _spawn(prototype, expected[1])
			bug.current_health = expected[2]
			if not _expect(
				is_equal_approx(combat.hit_multiplier(bug, expected[3]), points[1]),
				"%s with %d points should multiply this hit by %.2f." % [expected[0], points[0], points[1]]
			):
				return false
	for expected: Array in [["SILVER", 2.0, 1.1], ["SILVER", 50.0, 1.25], ["SHORE", 2.0, 1.08], ["SHORE", 50.0, 1.2]]:
		await _reset(prototype, "oak", {expected[0]: expected[1]})
		_step_tree(prototype, 61)
		var bug := _spawn(prototype, Vector2(60.0, 0.0))
		_spawn(prototype, Vector2(-60.0, 0.0))
		if not _expect(is_equal_approx(combat.hit_multiplier(bug, false), 1.0), "%s should need its moment." % expected[0]):
			return false
		if expected[0] == "SILVER":
			combat.on_dash_moved(Vector2.ZERO, Vector2.ZERO)
		else:
			_spawn(prototype, Vector2(0.0, 100.0))
		if not _expect(
			is_equal_approx(combat.hit_multiplier(bug, false), expected[2]),
			"%s with %d points should multiply this hit by %.2f." % [expected[0], expected[1], expected[2]]
		):
			return false
	for expected: Array in [[2.0, 10.9], [50.0, 10.75]]:
		await _reset(prototype, "ginkgo", {"AGES": expected[0]})
		combat.try_ability()
		_step_tree(prototype, 60)
		if not _expect(
			is_equal_approx(combat.ability_cooldown, expected[1]), "AGES should make the ability recharge faster."
		):
			return false
	await _reset(prototype, "baobab", {"HEARTWOOD": 50.0})
	return _expect(
		combat.soften(10) == 8 and combat.soften(1) == 1 and combat.soften(0) == 0,
		"HEARTWOOD should take off at most 20%, and never a whole hit."
	)


func _check_own_stats(prototype: Node) -> bool:
	await _reset(prototype, "cherry", {"BLOSSOM": 2.0})
	if not _expect(
		prototype.call("_damage_for_roll", 20, 0.09) == 35 and prototype.call("_damage_for_roll", 20, 0.11) == 20,
		"Two BLOSSOM points should give a 10% critical chance."
	):
		return false
	await _reset(prototype, "cherry", {"BLOSSOM": 50.0})
	if not _expect(is_equal_approx(prototype.call("_critical_chance"), 0.25), "BLOSSOM should stop at 25%."):
		return false

	await _reset(prototype, "willow", {"SAP": 2.0})
	prototype.set("current_health", 30)
	for _kill in range(5):
		_spawn(prototype, Vector2(300.0, 0.0)).take_damage(1000)
	if not _expect(prototype.get("current_health") == 32, "Two SAP points should heal 2 health over 5 kills."):
		return false
	await _reset(prototype, "willow", {"SAP": 50.0})
	prototype.set("current_health", 30)
	_spawn(prototype, Vector2(300.0, 0.0)).take_damage(1000)
	return _expect(prototype.get("current_health") == 31, "SAP should heal at most 1 health per kill.")


func _reset(prototype: Node, tree_id: String, roots := {}) -> void:
	for child in prototype.get_children():
		if child is PrototypeEnemy:
			child.queue_free()
	var totals := NO_ROOTS.duplicate()
	totals.merge(roots, true)
	prototype.call("apply_root_stat_totals", totals)
	prototype.call("apply_tree", tree_id)
	prototype.set("player_position", Vector2.ZERO)
	prototype.set("current_health", prototype.get("stats").max_health)
	prototype.set("dash_timer", 0.0)
	prototype.set("swing_direction", Vector2.RIGHT)
	prototype.set("combo_stage", 0)
	prototype.set("combo_step", 0)
	await process_frame


func _spawn(prototype: Node, place: Vector2) -> PrototypeEnemy:
	var bug := PrototypeEnemy.new()
	bug.base_stats = load("res://resources/woodlouse_stats.tres")
	bug.position = place
	prototype.add_child(bug)
	bug.set_physics_process(false)
	bug.stats.max_health = 1000
	bug.current_health = 1000
	return bug


func _swing(prototype: Node, stage: int, step: int) -> void:
	prototype.set("combo_stage", stage)
	prototype.set("combo_step", step)
	prototype.set("swing_direction", Vector2.RIGHT)
	prototype.call("_hit_targets")


func _step_tree(prototype: Node, ticks: int) -> void:
	for _tick in range(ticks):
		prototype.get("tree_combat").call("_physics_process", STEP)


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
