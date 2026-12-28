extends Node2D

# What joined root families do in a fight. It is a child of the leaf's scene, so its
# drawing uses room coordinates.

const BugSprites := preload("res://scripts/bug_sprites.gd")
const RootFamilies := preload("res://scripts/root_families.gd")

const BRAMBLE_HIT_STEP_TIER_1 := 5
const BRAMBLE_HIT_STEP_TIER_2 := 4
const BRAMBLE_MAX_BLADES_TIER_1 := 2
const BRAMBLE_MAX_BLADES_TIER_2 := 4
const BLADE_ORBIT_RADIUS := 34.0
const BLADE_ORBIT_SPEED := 1.2
const BLADE_BOB_AMPLITUDE := 3.0
const BLADE_BOB_SPEED := 4.0
const BLADE_THROW_RANGE := 320.0
const BLADE_THROW_SPEED := 620.0
const BLADE_THROW_DAMAGE := 0.45
const BLADE_HIT_MARGIN := 8.0
const BLADE_LIFETIME := 1.0
const BLADE_TRAIL_LENGTH := 16.0
const BLADE_COLOR := Color("#c65b7c")

const MOON_INNER_RADIUS := 72.0
const MOON_OUTER_RADIUS := 116.0
const MOON_INNER_SPEED := 2.6
const MOON_OUTER_SPEED := -1.9
const MOON_DAMAGE := 0.25
const MOON_HIT_INTERVAL := 1.0
const MOON_HIT_MARGIN := 9.0
const MOON_GLOW_RADIUS := 14.0
const MOON_GLOW_ALPHA := 0.18
const MOON_ORBIT_ALPHA := 0.12
const MOON_COLOR := Color("#f0dc8c")

const FROST_HITS := 4
const FREEZE_DURATION := 0.9
const FROST_LOCK_AFTER_FREEZE := 2.5
const HEAVY_FROST_DAMAGE := 0.4
const FINISHER_ICE_MULTIPLIER := 1.5
# Below the bug, clear of its name and health bar.
const FROST_FLAKE_DROP := 24.0
const FROST_FLAKE_SPACING := 8.0
const FROST_FLAKE_ARM := 3.0
const FROST_COLOR := Color("#cfeefa")
const ICE_SIZE_FACTOR := 2.4
const ICE_FILL := Color("#9fd4f0", 0.38)
const ICE_EDGE := Color("#d8f1fb")
const ICE_BORDER_WIDTH := 2.0

const MUSHROOM_COUNT := 6
const MUSHROOM_RING_RADIUS := 26.0
const MUSHROOM_PIXEL_START := 0.4
const MUSHROOM_PIXEL_END := 1.8
const MUSHROOM_GROW_TIME := 0.6
const BURST_RADIUS := 85.0
const BURST_DAMAGE := 0.4
const BURST_DISPLAY_TIME := 0.25
const BURST_SPORE_COUNT := 8
const BURST_SPORE_SIZE := 5.0
const FAIRY_COLOR := Color("#c79af0")

const TRAP_INTERVAL := 6.0
const TRAP_GROW_TIME := 0.5
const TRAP_REACH := 20.0
const TRAP_DAMAGE := 0.6
const TRAP_SHUT_TIME := 0.7
const TRAP_HEAL := 1
# In a joined game the host answers a moment after the bite whether the bug died of it.
const TRAP_MEAL_WINDOW := 0.5
const TRAP_COLOR := Color("#8fce5a")

const SEED_DAMAGE := 0.2
const SEED_FLOAT_TIME := 0.3
const SEED_FLOAT_SPEED := 130.0
const SEED_FAN := 0.8
const SEED_SPEED := 300.0
const SEED_RANGE := 240.0
const SEED_CHASE_TIME := 1.6
const SEED_HIT_MARGIN := 7.0
# A landed seed takes off again when a bug comes this close.
const SEED_WAKE_RANGE := 110.0
const MAX_LANDED_SEEDS := 6
const SEED_COLOR := Color("#f2a65a")

const SPRITE_OUTLINE := 1.2
const SPRITE_PIXEL := 1.8
const ORBIT_ARC_POINTS := 64

var player: TopDownPlayer
# Family id to the size of its largest joined group.
var counts: Dictionary = {}

# Bramble.
var hover_blades := 0
var bramble_hits := 0
# Each thrown blade: position, angle, target (instance id), aim, age.
var flying_blades: Array[Dictionary] = []

# Hoarfrost, keyed by bug instance id.
var frost_counts: Dictionary = {}
var frozen_ids: Dictionary = {}
var frost_locked_until: Dictionary = {}

# Moonseed: cooldowns per bug, one float per moon.
var moon_cooldowns: Dictionary = {}

# Fairy Ring.
var mushrooms: Array[Dictionary] = []
var bursting := false

# Flytrap. Each trap: position, age, shut_time (-1 until it bites).
var traps: Array[Dictionary] = []
var trap_timer := 0.0
# Bug instance id to the time a trap bit it.
var trap_meals: Dictionary = {}
# Traps lie on the ground, so they are drawn on a node of their own that the leaf adds
# behind itself.
var ground := Node2D.new()
# A copy that only shows what another player's gifts do. Their own game places the traps.
var echo := false

# Dandelion. Each seed: position, drift, age, landed.
var seeds: Array[Dictionary] = []

var _clock := 0.0
var _orbit_time := 0.0
var _was_active := false


func _ready() -> void:
	ground.show_behind_parent = true
	ground.draw.connect(_draw_traps)
	player.bug_room().child_entered_tree.connect(_on_child_entered)
	for child in player.bug_room().get_children():
		var bug := child as PrototypeEnemy
		if bug != null:
			bug.defeated.connect(_on_bug_defeated.bind(bug))


func set_counts(next_counts: Dictionary) -> void:
	counts = next_counts.duplicate()
	if _tier("bramble") == 0:
		hover_blades = 0
	if _tier("hoarfrost") == 0:
		frost_counts.clear()
	if _tier("flytrap") == 0:
		traps.clear()
	if _tier("dandelion") == 0:
		seeds.clear()
	# Moons are worked out from the tier each frame, so they leave with it.


func on_sword_hit(enemy: PrototypeEnemy, finisher: bool) -> void:
	if _tier("bramble") > 0:
		_count_bramble_hit()
	if _tier("hoarfrost") > 0 and _is_live(enemy):
		_frost_hit(enemy, finisher)


# Draws ice on a bug that the partner froze.
func show_ice(bug: PrototypeEnemy) -> void:
	frozen_ids[bug.get_instance_id()] = true


# Extra damage for a sword hit that is about to land.
func damage_multiplier(enemy: PrototypeEnemy, finisher: bool) -> float:
	if _tier("hoarfrost") >= 2 and finisher and enemy.frozen_timer > 0.0:
		return FINISHER_ICE_MULTIPLIER
	return 1.0


func on_swing_finished(finisher: bool) -> void:
	if not finisher or hover_blades == 0 or player == null:
		return
	var leaf := player.player_position
	var target := _nearest_live_bug(leaf)
	if target == null or target.nearest_hit_spot(leaf).distance_to(leaf) > BLADE_THROW_RANGE:
		return
	for index in range(hover_blades):
		var offset := _hover_offset(index, hover_blades)
		flying_blades.append({
			"position": leaf + offset,
			"angle": offset.angle(),
			"target": target.get_instance_id(),
			"aim": target.nearest_hit_spot(leaf),
			"age": 0.0,
		})
	hover_blades = 0
	player.play_sound("dash")


# Called when the leaf dashes, with its dash_direction already set.
func on_dash_started() -> void:
	var tier := _tier("dandelion")
	if tier == 0:
		return
	var count := tier + 1
	for index in range(count):
		var spread := (float(index) / float(count - 1) - 0.5) * 2.0 * SEED_FAN
		seeds.append({
			"position": player.player_position,
			"drift": -player.dash_direction.rotated(spread),
			"age": 0.0,
			"landed": false,
		})


func plant_trap(spot: Vector2) -> void:
	var waiting := traps.filter(func(trap: Dictionary) -> bool: return trap["shut_time"] < 0.0)
	# The oldest withers to make room.
	if waiting.size() >= maxi(1, _tier("flytrap")):
		traps.erase(waiting[0])
	traps.append({"position": spot, "age": 0.0, "shut_time": -1.0})


func clear_effects() -> void:
	traps.clear()
	trap_meals.clear()
	seeds.clear()
	ground.queue_redraw()
	flying_blades.clear()
	mushrooms.clear()
	frost_counts.clear()
	frozen_ids.clear()
	frost_locked_until.clear()
	moon_cooldowns.clear()


# Room positions of the moons that are out. Used by the tests.
func moon_positions() -> Array[Vector2]:
	var positions: Array[Vector2] = []
	for index in range(_tier("moonseed")):
		positions.append(_moon_position(index))
	return positions


func _physics_process(delta: float) -> void:
	_clock += delta
	_orbit_time += delta
	var active := _has_work()
	if active:
		_prune_bug_data()
		_update_flying_blades(delta)
		_update_moons(delta)
		_update_mushrooms(delta)
		_update_traps(delta)
		_update_seeds(delta)
		active = _has_work()
	if active or _was_active:
		queue_redraw()
		ground.queue_redraw()
	_was_active = active


func _draw() -> void:
	if not _has_work():
		return
	_draw_hover_blades()
	_draw_flying_blades()
	_draw_moons()
	_draw_frost_and_ice()
	_draw_mushrooms()
	_draw_shut_traps()
	_draw_seeds()


func _has_work() -> bool:
	return (
		hover_blades > 0
		or not flying_blades.is_empty()
		or _tier("moonseed") > 0
		or not frost_counts.is_empty()
		or not frozen_ids.is_empty()
		or not frost_locked_until.is_empty()
		or not moon_cooldowns.is_empty()
		or not mushrooms.is_empty()
		or _tier("flytrap") > 0
		or not traps.is_empty()
		or not trap_meals.is_empty()
		or not seeds.is_empty()
	)


func _tier(family: String) -> int:
	return RootFamilies.tier(int(counts.get(family, 0)))


func _damage(share: float) -> int:
	return maxi(1, roundi(float(player.get_attack_damage()) * share))


func _is_live(bug: PrototypeEnemy) -> bool:
	return (
		is_instance_valid(bug)
		and not bug.is_queued_for_deletion()
		and bug.current_health > 0
		and not bug.untouchable
	)


func _live_bugs() -> Array[PrototypeEnemy]:
	var bugs: Array[PrototypeEnemy] = []
	for child in player.bug_room().get_children():
		var bug := child as PrototypeEnemy
		if bug != null and _is_live(bug):
			bugs.append(bug)
	return bugs


func _nearest_live_bug(from: Vector2) -> PrototypeEnemy:
	var best: PrototypeEnemy = null
	var best_distance := INF
	for bug in _live_bugs():
		var distance := bug.nearest_hit_spot(from).distance_to(from)
		if distance < best_distance:
			best = bug
			best_distance = distance
	return best


func _prune_bug_data() -> void:
	for id in frozen_ids.keys():
		var frozen := instance_from_id(id) as PrototypeEnemy
		if frozen == null or frozen.frozen_timer <= 0.0:
			frozen_ids.erase(id)
	for id in frost_locked_until.keys():
		if _clock >= frost_locked_until[id]:
			frost_locked_until.erase(id)
	for id in trap_meals.keys():
		if _clock > float(trap_meals[id]) + TRAP_MEAL_WINDOW:
			trap_meals.erase(id)
	for data in [frost_counts, frost_locked_until, moon_cooldowns]:
		for id in data.keys():
			if instance_from_id(id) == null:
				data.erase(id)


# Bramble ----------------------------------------------------------------

func _count_bramble_hit() -> void:
	bramble_hits += 1
	var tier := _tier("bramble")
	var step := BRAMBLE_HIT_STEP_TIER_1 if tier == 1 else BRAMBLE_HIT_STEP_TIER_2
	var cap := BRAMBLE_MAX_BLADES_TIER_1 if tier == 1 else BRAMBLE_MAX_BLADES_TIER_2
	if bramble_hits % step == 0 and hover_blades < cap:
		hover_blades += 1


# Where hovering blade number index sits, relative to the leaf.
func _hover_offset(index: int, count: int) -> Vector2:
	var angle := _orbit_time * BLADE_ORBIT_SPEED + TAU * float(index) / float(count)
	var radius := BLADE_ORBIT_RADIUS + sin(_orbit_time * BLADE_BOB_SPEED + float(index)) * BLADE_BOB_AMPLITUDE
	return Vector2.from_angle(angle) * radius


func _update_flying_blades(delta: float) -> void:
	if flying_blades.is_empty():
		return
	var bugs := _live_bugs()
	for index in range(flying_blades.size() - 1, -1, -1):
		var blade := flying_blades[index]
		blade["age"] = float(blade["age"]) + delta
		if float(blade["age"]) >= BLADE_LIFETIME:
			flying_blades.remove_at(index)
			continue
		var at: Vector2 = blade["position"]
		var aim := _blade_aim(blade)
		var next := at.move_toward(aim, BLADE_THROW_SPEED * delta)
		if next != at:
			blade["angle"] = (aim - at).angle()
		blade["position"] = next
		# With nobody left to chase, it ends where its last target was.
		if _blade_hits_bug(next, bugs) or next == aim:
			flying_blades.remove_at(index)


# Follows its target while it lives, then turns to the nearest other bug.
func _blade_aim(blade: Dictionary) -> Vector2:
	var target := instance_from_id(blade["target"]) as PrototypeEnemy
	if not _is_live(target):
		target = _nearest_live_bug(blade["position"])
	if target != null:
		blade["target"] = target.get_instance_id()
		blade["aim"] = target.nearest_hit_spot(blade["position"])
	return blade["aim"]


func _blade_hits_bug(point: Vector2, bugs: Array[PrototypeEnemy]) -> bool:
	for bug in bugs:
		if not _is_live(bug):
			continue
		if bug.nearest_hit_spot(point).distance_to(point) <= bug.hit_radius + BLADE_HIT_MARGIN:
			player.hurt(bug, _damage(BLADE_THROW_DAMAGE))
			return true
	return false


# Moonseed ---------------------------------------------------------------

func _moon_position(index: int) -> Vector2:
	var radius := MOON_INNER_RADIUS if index == 0 else MOON_OUTER_RADIUS
	var speed := MOON_INNER_SPEED if index == 0 else MOON_OUTER_SPEED
	return player.player_position + Vector2.from_angle(_orbit_time * speed) * radius


func _update_moons(delta: float) -> void:
	var moon_count := _tier("moonseed")
	if moon_count == 0:
		return
	var bugs := _live_bugs()
	for index in range(moon_count):
		var moon := _moon_position(index)
		for bug in bugs:
			if not _is_live(bug):
				continue
			var cooldowns: Array = moon_cooldowns.get_or_add(bug.get_instance_id(), [0.0, 0.0])
			cooldowns[index] = maxf(0.0, float(cooldowns[index]) - delta)
			if float(cooldowns[index]) > 0.0:
				continue
			if bug.nearest_hit_spot(moon).distance_to(moon) <= bug.hit_radius + MOON_HIT_MARGIN:
				player.hurt(bug, _damage(MOON_DAMAGE))
				cooldowns[index] = MOON_HIT_INTERVAL


# Hoarfrost --------------------------------------------------------------

func _frost_hit(enemy: PrototypeEnemy, finisher: bool) -> void:
	var id := enemy.get_instance_id()
	if enemy.frozen_timer > 0.0:
		# Only a finisher does anything to a frozen bug: it shatters the ice.
		if _tier("hoarfrost") >= 2 and finisher:
			player.thaw(enemy)
			frozen_ids.erase(id)
			frost_locked_until[id] = _clock + FROST_LOCK_AFTER_FREEZE
		return
	if _clock < float(frost_locked_until.get(id, 0.0)):
		return
	var frost := int(frost_counts.get(id, 0)) + 1
	if frost < FROST_HITS:
		frost_counts[id] = frost
		return
	frost_counts.erase(id)
	if player.chill(enemy, FREEZE_DURATION):
		frozen_ids[id] = true
		frost_locked_until[id] = _clock + FREEZE_DURATION + FROST_LOCK_AFTER_FREEZE
		player.play_sound("hit")
	elif enemy.heavy:
		player.hurt(enemy, _damage(HEAVY_FROST_DAMAGE))


# Fairy Ring -------------------------------------------------------------

func _on_child_entered(node: Node) -> void:
	var bug := node as PrototypeEnemy
	if bug != null:
		bug.defeated.connect(_on_bug_defeated.bind(bug))


func _on_bug_defeated(bug: PrototypeEnemy) -> void:
	var id := bug.get_instance_id()
	frost_counts.erase(id)
	frozen_ids.erase(id)
	frost_locked_until.erase(id)
	moon_cooldowns.erase(id)
	if trap_meals.has(id):
		trap_meals.erase(id)
		if _tier("flytrap") >= 2:
			player.heal_nearest(bug.position, TRAP_HEAL)
	var tier := _tier("fairy_ring")
	if tier == 0:
		return
	if bursting and tier < 2:
		return
	# "burst_time" is -1 until the ring bursts, then counts up while it shows.
	mushrooms.append({"position": bug.position, "age": 0.0, "burst_time": -1.0})


func _update_mushrooms(delta: float) -> void:
	# Walk backwards: a burst may add mushrooms at the end, and removals only shift later items.
	for index in range(mushrooms.size() - 1, -1, -1):
		var mushroom := mushrooms[index]
		var burst_time: float = mushroom["burst_time"]
		if burst_time < 0.0:
			mushroom["age"] = float(mushroom["age"]) + delta
			if float(mushroom["age"]) >= MUSHROOM_GROW_TIME:
				mushroom["burst_time"] = 0.0
				_burst(mushroom["position"])
		else:
			mushroom["burst_time"] = burst_time + delta
			if burst_time + delta >= BURST_DISPLAY_TIME:
				mushrooms.remove_at(index)


func _burst(center: Vector2) -> void:
	var victims: Array[PrototypeEnemy] = []
	for bug in _live_bugs():
		if bug.nearest_hit_spot(center).distance_to(center) <= BURST_RADIUS:
			victims.append(bug)
	player.play_sound("hit")
	var damage := _damage(BURST_DAMAGE)
	bursting = true
	for bug in victims:
		if _is_live(bug):
			player.hurt(bug, damage)
	bursting = false


# Flytrap ----------------------------------------------------------------

func _update_traps(delta: float) -> void:
	var bugs := _live_bugs()
	# Traps grow only while there is something to eat.
	if _tier("flytrap") > 0 and not echo and not bugs.is_empty():
		trap_timer += delta
		if trap_timer >= TRAP_INTERVAL:
			trap_timer = 0.0
			plant_trap(player.player_position)
			player.acted.emit(&"trap", [player.player_position])
	for index in range(traps.size() - 1, -1, -1):
		var trap := traps[index]
		if float(trap["shut_time"]) >= 0.0:
			trap["shut_time"] = float(trap["shut_time"]) + delta
			if float(trap["shut_time"]) >= TRAP_SHUT_TIME:
				traps.remove_at(index)
			continue
		trap["age"] = float(trap["age"]) + delta
		if float(trap["age"]) < TRAP_GROW_TIME:
			continue
		for bug in bugs:
			if _is_live(bug) and _is_near(bug, trap["position"], TRAP_REACH):
				trap["shut_time"] = 0.0
				_bite(bug)
				break


func _bite(bug: PrototypeEnemy) -> void:
	var id := bug.get_instance_id()
	trap_meals[id] = _clock
	player.play_sound("hit")
	player.hurt(bug, _damage(TRAP_DAMAGE))
	# Here the bug has died by now if it was going to. Only a puppet has to wait for the host.
	if not bug.puppet:
		trap_meals.erase(id)


func _is_near(bug: PrototypeEnemy, spot: Vector2, margin: float) -> bool:
	return bug.nearest_hit_spot(spot).distance_to(spot) <= bug.hit_radius + margin


# Dandelion --------------------------------------------------------------

func _update_seeds(delta: float) -> void:
	if seeds.is_empty():
		return
	var bugs := _live_bugs()
	# Seeds pick different bugs while there are enough.
	var taken: Array[PrototypeEnemy] = []
	for index in range(seeds.size() - 1, -1, -1):
		var seed_data := seeds[index]
		var at: Vector2 = seed_data["position"]
		seed_data["age"] = float(seed_data["age"]) + delta
		var age: float = seed_data["age"]
		if not seed_data["landed"] and age < SEED_FLOAT_TIME:
			seed_data["position"] = at + seed_data["drift"] * SEED_FLOAT_SPEED * delta * (1.0 - age / SEED_FLOAT_TIME)
			continue
		var reach := SEED_WAKE_RANGE if seed_data["landed"] else SEED_RANGE
		var target := _seed_target(at, reach, bugs, taken)
		if seed_data["landed"]:
			if target == null:
				continue
			seed_data["landed"] = false
			seed_data["age"] = SEED_FLOAT_TIME
		elif target == null or age > SEED_FLOAT_TIME + SEED_CHASE_TIME:
			_land_or_fade(index)
			continue
		taken.append(target)
		at = at.move_toward(target.nearest_hit_spot(at), SEED_SPEED * delta)
		seed_data["position"] = at
		if _is_near(target, at, SEED_HIT_MARGIN):
			seeds.remove_at(index)
			player.hurt(target, _damage(SEED_DAMAGE))


func _seed_target(
	from: Vector2, reach: float, bugs: Array[PrototypeEnemy], taken: Array[PrototypeEnemy]
) -> PrototypeEnemy:
	var best: PrototypeEnemy = null
	var best_distance := INF
	for bug in bugs:
		if not _is_live(bug) or not _is_near(bug, from, reach):
			continue
		var distance := bug.nearest_hit_spot(from).distance_to(from)
		if taken.has(bug):
			distance += SEED_RANGE * 2.0
		if distance < best_distance:
			best = bug
			best_distance = distance
	return best


func _land_or_fade(index: int) -> void:
	if _tier("dandelion") < 2:
		seeds.remove_at(index)
		return
	seeds[index]["landed"] = true
	var landed := seeds.filter(func(other: Dictionary) -> bool: return other["landed"])
	if landed.size() > MAX_LANDED_SEEDS:
		seeds.erase(landed[0])


# Drawing ----------------------------------------------------------------

func _draw_traps() -> void:
	for trap in traps:
		if float(trap["shut_time"]) >= 0.0:
			continue
		var at: Vector2 = trap["position"]
		var grown := clampf(float(trap["age"]) / TRAP_GROW_TIME, 0.0, 1.0)
		if grown >= 1.0:
			ground.draw_circle(at, TRAP_REACH, Color(TRAP_COLOR, 0.1))
			ground.draw_arc(at, TRAP_REACH, 0.0, TAU, ORBIT_ARC_POINTS, Color(TRAP_COLOR, 0.3), 1.0)
		BugSprites.flytrap_open.draw(ground, TRAP_COLOR, at, lerpf(0.4, SPRITE_PIXEL, grown), SPRITE_OUTLINE, false)


# A trap that bites closes over the bug, a little too big at first, then sinks away.
func _draw_shut_traps() -> void:
	for trap in traps:
		var shut_time: float = trap["shut_time"]
		if shut_time < 0.0:
			continue
		var left := 1.0 - shut_time / TRAP_SHUT_TIME
		var pixel := SPRITE_PIXEL * (1.4 if shut_time < 0.1 else minf(1.1, left * 2.5))
		BugSprites.flytrap_shut.draw(self, TRAP_COLOR, trap["position"], maxf(0.2, pixel), SPRITE_OUTLINE, false)


func _draw_seeds() -> void:
	for seed_data in seeds:
		var at: Vector2 = seed_data["position"]
		if not seed_data["landed"]:
			at.y += sin(_clock * 7.0 + at.x * 0.05) * 2.0
		BugSprites.dandelion_seed.draw(self, SEED_COLOR, at, SPRITE_PIXEL, SPRITE_OUTLINE, false)



func _draw_hover_blades() -> void:
	for index in range(hover_blades):
		var offset := _hover_offset(index, hover_blades)
		_draw_blade(player.player_position + offset, offset.angle())


func _draw_flying_blades() -> void:
	for blade in flying_blades:
		var at: Vector2 = blade["position"]
		var angle := float(blade["angle"])
		var direction := Vector2.from_angle(angle)
		var fade := 1.0 - float(blade["age"]) / BLADE_LIFETIME
		draw_line(at - direction * BLADE_TRAIL_LENGTH, at, Color(BLADE_COLOR, 0.5 * fade), 2.0)
		_draw_blade(at, angle)


func _draw_blade(at: Vector2, angle: float) -> void:
	draw_set_transform(at, angle)
	BugSprites.thorn_blade.draw(self, BLADE_COLOR, Vector2.ZERO, SPRITE_PIXEL, SPRITE_OUTLINE, false)
	draw_set_transform(Vector2.ZERO, 0.0)


func _draw_moons() -> void:
	var moon_count := _tier("moonseed")
	for index in range(moon_count):
		var radius := MOON_INNER_RADIUS if index == 0 else MOON_OUTER_RADIUS
		var moon := _moon_position(index)
		draw_arc(player.player_position, radius, 0.0, TAU, ORBIT_ARC_POINTS, Color(MOON_COLOR, MOON_ORBIT_ALPHA), 1.0)
		draw_circle(moon, MOON_GLOW_RADIUS, Color(MOON_COLOR, MOON_GLOW_ALPHA))
		BugSprites.moon.draw(self, MOON_COLOR, moon, SPRITE_PIXEL, SPRITE_OUTLINE, false)


func _draw_frost_and_ice() -> void:
	for id in frost_counts.keys():
		var bug := instance_from_id(id) as PrototypeEnemy
		if bug == null:
			continue
		var frost := int(frost_counts[id])
		for flake in range(frost):
			var x := bug.position.x + (float(flake) - float(frost - 1) * 0.5) * FROST_FLAKE_SPACING
			_draw_flake(Vector2(x, bug.position.y + FROST_FLAKE_DROP))
	for id in frozen_ids.keys():
		var bug := instance_from_id(id) as PrototypeEnemy
		if bug == null:
			continue
		var size := bug.hit_radius * ICE_SIZE_FACTOR
		var block := Rect2(bug.position - Vector2(size, size) * 0.5, Vector2(size, size))
		draw_rect(block, ICE_FILL)
		draw_rect(block, ICE_EDGE, false, ICE_BORDER_WIDTH)
		var corner := block.position
		draw_line(corner + Vector2(size * 0.2, size * 0.75), corner + Vector2(size * 0.45, size * 0.3), Color.WHITE, 1.5)
		draw_line(corner + Vector2(size * 0.6, size * 0.85), corner + Vector2(size * 0.8, size * 0.6), Color.WHITE, 1.5)


func _draw_flake(center: Vector2) -> void:
	draw_line(center - Vector2(FROST_FLAKE_ARM, 0.0), center + Vector2(FROST_FLAKE_ARM, 0.0), FROST_COLOR, 1.5)
	draw_line(center - Vector2(0.0, FROST_FLAKE_ARM), center + Vector2(0.0, FROST_FLAKE_ARM), FROST_COLOR, 1.5)


func _draw_mushrooms() -> void:
	for mushroom in mushrooms:
		var center: Vector2 = mushroom["position"]
		var burst_time: float = mushroom["burst_time"]
		if burst_time < 0.0:
			var grow := clampf(float(mushroom["age"]) / MUSHROOM_GROW_TIME, 0.0, 1.0)
			var pixel := lerpf(MUSHROOM_PIXEL_START, MUSHROOM_PIXEL_END, grow)
			for index in range(MUSHROOM_COUNT):
				var spot := center + Vector2.from_angle(TAU * float(index) / float(MUSHROOM_COUNT)) * MUSHROOM_RING_RADIUS
				BugSprites.mushroom.draw(self, FAIRY_COLOR, spot, pixel, SPRITE_OUTLINE, false)
		else:
			var t := clampf(burst_time / BURST_DISPLAY_TIME, 0.0, 1.0)
			var radius := BURST_RADIUS * t
			var fade := 1.0 - t
			draw_circle(center, radius, Color(FAIRY_COLOR, 0.25 * fade))
			draw_arc(center, radius, 0.0, TAU, ORBIT_ARC_POINTS, Color(FAIRY_COLOR, 0.9 * fade), 3.0)
			for spore in range(BURST_SPORE_COUNT):
				var spot := center + Vector2.from_angle(TAU * float(spore) / float(BURST_SPORE_COUNT)) * radius * 0.9
				draw_rect(Rect2(spot - Vector2.ONE * BURST_SPORE_SIZE * 0.5, Vector2.ONE * BURST_SPORE_SIZE), Color(FAIRY_COLOR, fade))
