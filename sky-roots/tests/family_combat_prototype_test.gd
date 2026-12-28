extends SceneTree

const STEP := 1.0 / 60.0
const FULL_HEALTH := 999


func _initialize() -> void:
	var scene := load("res://scenes/underground_rooms_prototype.tscn") as PackedScene
	var prototype := scene.instantiate()
	root.add_child(prototype)
	call_deferred("_run_checks", prototype)


func _run_checks(prototype: Node) -> void:
	await process_frame
	prototype.set_physics_process(false)
	prototype.call("_start_run", 1937)
	prototype.set("invulnerable_timer", 999.0)

	# Two joined roots of each family give nothing yet.
	var combat = await _reset(prototype, {"bramble": 2, "moonseed": 2, "hoarfrost": 2, "fairy_ring": 2})
	var quiet_bug := _spawn(prototype, Vector2(100, 0))
	for _i in range(10):
		_hit(combat, quiet_bug, false)
	if not _expect(
		combat.hover_blades == 0 and combat.frost_counts.is_empty() and combat.moon_positions().is_empty(),
		"Count 2 should give no effects."
	):
		return

	# Bramble: a blade on the 5th hit, at most 2, and a finisher throws them.
	combat = await _reset(prototype, {"bramble": 3})
	var bramble_bug := _spawn(prototype, Vector2(100, 0))
	for _i in range(4):
		_hit(combat, bramble_bug, false)
	if not _expect(combat.hover_blades == 0, "The 4th hit should not grow a blade."):
		return
	_hit(combat, bramble_bug, false)
	if not _expect(combat.hover_blades == 1, "The 5th hit should grow a blade."):
		return
	for _i in range(10):
		_hit(combat, bramble_bug, false)
	if not _expect(combat.hover_blades == 2, "Blades should stop at 2 at tier 1."):
		return
	bramble_bug.position = Vector2(400, 0)
	combat.on_swing_finished(true)
	if not _expect(
		combat.hover_blades == 2 and combat.flying_blades.is_empty(),
		"A finisher should not throw when no bug is within 320."
	):
		return
	bramble_bug.position = Vector2(150, 0)
	var before_throw := bramble_bug.current_health
	combat.on_swing_finished(true)
	if not _expect(
		combat.hover_blades == 0 and combat.flying_blades.size() == 2,
		"The finisher should throw both blades."
	):
		return
	_step(combat, 60)
	if not _expect(
		bramble_bug.current_health < before_throw and combat.flying_blades.is_empty(),
		"Thrown blades should hurt the bug and vanish."
	):
		return

	# A thrown blade vanishes after 1 s even when it cannot reach its target.
	combat = await _reset(prototype, {"bramble": 3})
	var ghost_bug := _spawn(prototype, Vector2(150, 0))
	for _i in range(5):
		_hit(combat, ghost_bug, false)
	for _i in range(5):
		_hit(combat, ghost_bug, false)
	ghost_bug.position = Vector2(150, 0)
	combat.on_swing_finished(true)
	ghost_bug.untouchable = true
	_step(combat, 62)
	if not _expect(combat.flying_blades.is_empty(), "A thrown blade should vanish after 1 s."):
		return

	# Moonseed: one hit on contact, none again within 1 s, another after more than 1 s.
	combat = await _reset(prototype, {"moonseed": 3})
	var moon_bug := _spawn(prototype, Vector2(0, 0))
	var before_moon := moon_bug.current_health
	_moon_frames(combat, moon_bug, 1)
	if not _expect(moon_bug.current_health < before_moon, "A touching moon should hurt the bug."):
		return
	var after_first := moon_bug.current_health
	_moon_frames(combat, moon_bug, 54)
	if not _expect(moon_bug.current_health == after_first, "A moon should not hit again within 1 s."):
		return
	_moon_frames(combat, moon_bug, 8)
	if not _expect(moon_bug.current_health < after_first, "A moon should hit again after 1 s of contact."):
		return

	# Hoarfrost: the 4th hit freezes, the bug stays put, and tier 2 finishers gain 1.5x.
	combat = await _reset(prototype, {"hoarfrost": 3})
	var frost_bug := _spawn(prototype, Vector2(100, 0))
	for _i in range(3):
		_hit(combat, frost_bug, false)
	if not _expect(frost_bug.frozen_timer == 0.0, "Three hits should not freeze the bug."):
		return
	_hit(combat, frost_bug, false)
	if not _expect(frost_bug.frozen_timer > 0.0, "The 4th hit should freeze the bug."):
		return
	var frozen_at := frost_bug.position
	for _i in range(30):
		frost_bug._physics_process(STEP)
	if not _expect(frost_bug.position == frozen_at, "A frozen bug should not move."):
		return
	combat.set_counts({"hoarfrost": 5})
	if not _expect(
		is_equal_approx(combat.damage_multiplier(frost_bug, true), 1.5)
		and is_equal_approx(combat.damage_multiplier(frost_bug, false), 1.0),
		"At tier 2 a finisher on frozen ice should deal 1.5x, other hits 1.0x."
	):
		return

	# Heavy bugs never freeze, but the 4th hit deals extra damage.
	combat = await _reset(prototype, {"hoarfrost": 3})
	var heavy_bug := _spawn(prototype, Vector2(100, 0))
	heavy_bug.heavy = true
	for _i in range(3):
		_hit(combat, heavy_bug, false)
	var before_fourth := heavy_bug.current_health
	_hit(combat, heavy_bug, false)
	if not _expect(
		heavy_bug.frozen_timer == 0.0 and before_fourth - heavy_bug.current_health > 10,
		"A heavy bug should not freeze but should take extra damage on the 4th hit."
	):
		return

	# Fairy Ring: a burst hurts a neighbour 60 away, not one 200 away.
	combat = await _reset(prototype, {"fairy_ring": 3})
	var dying := _spawn(prototype, Vector2(-300, 0), 1)
	var near := _spawn(prototype, Vector2(-240, 0))
	var far := _spawn(prototype, Vector2(-100, 0))
	dying.take_damage(1)
	_step(combat, 40)
	if not _expect(
		near.current_health < FULL_HEALTH and far.current_health == FULL_HEALTH,
		"A burst should hurt a neighbour 60 away and not one 200 away."
	):
		return

	# Fairy Ring chains: a bug killed by a burst sprouts again only at tier 2.
	for counts in [{"fairy_ring": 3}, {"fairy_ring": 5}]:
		combat = await _reset(prototype, counts)
		var origin := _spawn(prototype, Vector2(-300, 0), 1)
		var middle := _spawn(prototype, Vector2(-240, 0), 1)
		var chained := _spawn(prototype, Vector2(-180, 0))
		origin.take_damage(1)
		_step(combat, 100)
		var chain_hurt := chained.current_health < FULL_HEALTH
		if not _expect(
			chain_hurt == (counts["fairy_ring"] == 5),
			"A burst-killed bug should sprout again only at tier 2 (count %d)." % counts["fairy_ring"]
		):
			return

	# Untouchable bugs are never hurt.
	combat = await _reset(prototype, {"moonseed": 3})
	var ghost := _spawn(prototype, Vector2(0, 0))
	ghost.untouchable = true
	var ghost_health := ghost.current_health
	_moon_frames(combat, ghost, 62)
	if not _expect(ghost.current_health == ghost_health, "An untouchable bug should never be hurt."):
		return

	if not await _check_flytrap(prototype) or not await _check_dandelion(prototype):
		return

	print("family combat checks passed")
	quit()


func _check_flytrap(prototype: Node) -> bool:
	const SIX_SECONDS := 361
	var leaf: Vector2 = prototype.get("player_position")
	var bite := roundi(prototype.call("get_attack_damage") * 0.6)
	var combat = await _reset(prototype, {"flytrap": 3})
	combat.trap_timer = 0.0
	_step(combat, SIX_SECONDS)
	if not _expect(combat.traps.is_empty(), "No trap should sprout without bugs."):
		return false
	var prey := _spawn(prototype, leaf + Vector2(400, 0))
	_step(combat, SIX_SECONDS)
	if not _expect(
		combat.traps.size() == 1 and combat.traps[0]["position"] == leaf, "A trap should sprout under the leaf after 6 s."
	):
		return false
	_step(combat, SIX_SECONDS)
	if not _expect(combat.traps.size() == 1, "The first gift should keep one trap."):
		return false
	_step(combat, 40)
	prey.position = leaf + Vector2(10, 0)
	var before := prey.current_health
	_step(combat, 20)
	if not _expect(prey.current_health == before - bite, "A trap should bite once, for 60% of the attack damage."):
		return false
	_step(combat, 60)
	if not _expect(combat.traps.is_empty(), "A trap that has bitten should be gone."):
		return false

	# Only the second gift heals, and only when the trap is what kills the bug.
	for case: Array in [[3, 1, 0], [5, 1, 1], [5, FULL_HEALTH, 0]]:
		combat = await _reset(prototype, {"flytrap": case[0]})
		prototype.set("current_health", 10)
		var meal := _spawn(prototype, leaf + Vector2(10, 0), case[1])
		combat.plant_trap(leaf)
		_step(combat, 40)
		if case[1] == FULL_HEALTH:
			meal.take_damage(FULL_HEALTH)
		if not _expect(
			prototype.get("current_health") == 10 + int(case[2]),
			"With %d joined, a bitten bug of %d health should heal %d." % case
		):
			return false

	combat = await _reset(prototype, {"flytrap": 5})
	for offset in [0, 100, 200]:
		combat.plant_trap(leaf + Vector2(0, offset))
	if not _expect(
		combat.traps.size() == 2 and combat.traps[0]["position"] == leaf + Vector2(0, 100),
		"The second gift should keep two traps, and the oldest should wither first."
	):
		return false
	combat.set_counts({})
	return _expect(combat.traps.is_empty(), "Traps should go with the family.")


func _check_dandelion(prototype: Node) -> bool:
	var leaf: Vector2 = prototype.get("player_position")
	var seed_damage := roundi(prototype.call("get_attack_damage") * 0.2)
	for joined in [2, 3, 5]:
		var expected: int = {2: 0, 3: 2, 5: 3}[joined]
		var combat = await _reset(prototype, {"dandelion": joined})
		prototype.set("dash_timer", 0.0)
		prototype.set("dash_charges", 1)
		prototype.call("try_dash")
		if not _expect(combat.seeds.size() == expected, "%d joined should drop %d seeds." % [joined, expected]):
			return false
		var bug := _spawn(prototype, leaf + Vector2(150, 0))
		_step(combat, 90)
		if not _expect(
			bug.current_health == FULL_HEALTH - seed_damage * expected and combat.seeds.is_empty(),
			"Every seed should strike the bug once for 20% of the attack damage."
		):
			return false

	# Without a bug the first gift's seeds fade and the second gift's land and wait.
	var combat = await _reset(prototype, {"dandelion": 3})
	combat.on_dash_started()
	_step(combat, 30)
	if not _expect(combat.seeds.is_empty(), "Seeds should fade without a bug."):
		return false
	combat.set_counts({"dandelion": 5})
	for _dash in range(3):
		combat.on_dash_started()
	_step(combat, 30)
	if not _expect(
		combat.seeds.size() == 6 and combat.seeds.all(func(seed_data: Dictionary) -> bool: return seed_data["landed"]),
		"At most 6 seeds should land."
	):
		return false
	var visitor := _spawn(prototype, leaf + Vector2(500, 0))
	_step(combat, 30)
	if not _expect(combat.seeds.size() == 6, "Landed seeds should not chase a bug that is far away."):
		return false
	visitor.position = leaf + Vector2(60, 0)
	_step(combat, 90)
	return _expect(
		visitor.current_health == FULL_HEALTH - seed_damage * 6 and combat.seeds.is_empty(),
		"Landed seeds should strike a bug that comes close."
	)


# Clears the room and sets the joined groups. Returns the leaf's family combat node.
func _reset(prototype: Node, counts: Dictionary):
	_clear(prototype)
	await process_frame
	var combat = prototype.get("family_combat")
	combat.clear_effects()
	combat.set_counts({})
	combat.set("bramble_hits", 0)
	combat.set_counts(counts)
	return combat


func _clear(prototype: Node) -> void:
	for child in prototype.get_children():
		if child is PrototypeEnemy:
			child.queue_free()


func _spawn(prototype: Node, at: Vector2, health := FULL_HEALTH) -> PrototypeEnemy:
	prototype.call("_spawn_enemy", prototype.get("woodlouse_stats"), at, false, 1, 0)
	var bug: PrototypeEnemy = null
	for child in prototype.get_children():
		if child is PrototypeEnemy:
			bug = child
	bug.set_physics_process(false)
	bug.position = at
	bug.current_health = health
	return bug


# One sword swing that hits the bug.
func _hit(combat, bug: PrototypeEnemy, finisher: bool) -> void:
	var multiplier: float = combat.damage_multiplier(bug, finisher)
	bug.take_damage(roundi(10.0 * multiplier))
	combat.on_sword_hit(bug, finisher)
	combat.on_swing_finished(finisher)


func _step(combat, frames: int) -> void:
	for _i in range(frames):
		combat._physics_process(STEP)


# Keeps the bug on the inner moon while the combat node steps.
func _moon_frames(combat, bug: PrototypeEnemy, frames: int) -> void:
	for _i in range(frames):
		bug.position = combat.moon_positions()[0]
		combat._physics_process(STEP)


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
