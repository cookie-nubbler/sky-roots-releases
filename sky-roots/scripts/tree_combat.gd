extends Node2D

# What the chosen tree adds to a fight besides swinging its weapon: things it throws, slams and rings,
# traits, abilities and what its own stat zone gives. Numbers come from tree_types.gd and
# weapons.gd. It is a child of the leaf's scene, so its drawing uses room coordinates.

const WeaponArt := preload("res://scripts/weapon_art.gd")

const SAP_PER_POINT := 0.2
const SAP_CAP := 1.0
# How much each point of a tree's own zone gives, and the most it can give.
const ZONE_BONUSES := {
	"NEEDLES": Vector2(0.04, 0.2),
	"AUTUMN": Vector2(0.04, 0.2),
	"HEARTWOOD": Vector2(0.04, 0.2),
	"SLOE": Vector2(0.05, 0.25),
	"SILVER": Vector2(0.05, 0.25),
	"SHORE": Vector2(0.04, 0.2),
	"AGES": Vector2(0.05, 0.25),
}
# NEEDLES counts bugs from here on as far away.
const FAR_DISTANCE := 140.0
# SILVER lasts this long after a dash.
const AFTER_DASH_TIME := 1.0
# SHORE needs this many bugs this close.
const CROWD_SIZE := 3
const CROWD_DISTANCE := 160.0
const BURST_KNOCKBACK := 520.0
const PRICKLES_KNOCKBACK := 260.0
const SKEWER_KNOCKBACK := 260.0
const BARK_KNOCKBACK := 380.0
const COCONUT_KNOCKBACK := 200.0
const EFFECT_TIME := 0.35
const TOLL_TIME := 0.6
const BARK_RADIUS := 27.0
# The last part of a shot's flight, over which it thins out.
const SHOT_FADE_SHARE := 0.35

var player: TopDownPlayer
var tree: Dictionary = {}
var ability_cooldown := 0.0
# Each shot: position, direction, travelled, age, data (from weapons.gd), swing, weapon_hit,
# finisher, returning, hit (ids of bugs already struck).
var shots: Array[Dictionary] = []
# Each effect: look, center, radius, age, time.
var effects: Array[Dictionary] = []
# Things that go off where they are when their time is up: look, burst (the effect it ends in),
# center, radius, damage, knockback, left, time.
var fuses: Array[Dictionary] = []
# Bugs the current dash has already cut.
var dash_victims: Array[int] = []
var skewering := false
var bark_timer := 0.0
# Quick Cuts: hits in a row, and how long the row still lasts.
var streak := 0
var streak_timer := 0.0
var after_dash_timer := 0.0
# Part of a health point that has not been healed yet.
var sap := 0.0
var _was_active := false


func _ready() -> void:
	player.child_entered_tree.connect(_on_child_entered)
	player.damaged.connect(_on_player_damaged)
	for child in player.get_children():
		_on_child_entered(child)


func set_tree(next_tree: Dictionary) -> void:
	tree = next_tree
	ability_cooldown = 0.0
	bark_timer = 0.0
	sap = 0.0
	clear_effects()


# The ability keeps recharging between rooms, so changing rooms is no way to get it back.
func clear_effects() -> void:
	shots.clear()
	effects.clear()
	fuses.clear()
	dash_victims.clear()
	skewering = false
	streak = 0
	after_dash_timer = 0.0
	queue_redraw()


func _physics_process(delta: float) -> void:
	ability_cooldown = maxf(0.0, ability_cooldown - delta * (1.0 + _zone_bonus("AGES")))
	bark_timer = maxf(0.0, bark_timer - delta)
	after_dash_timer = maxf(0.0, after_dash_timer - delta)
	streak_timer = maxf(0.0, streak_timer - delta)
	if streak_timer == 0.0:
		streak = 0
	for index in range(effects.size() - 1, -1, -1):
		effects[index]["age"] += delta
		if effects[index]["age"] >= effects[index]["time"]:
			effects.remove_at(index)
	_update_shots(delta)
	_update_fuses(delta)
	var active := (
		not shots.is_empty() or not effects.is_empty() or not fuses.is_empty() or bark_timer > 0.0 or streak > 0
	)
	if active or _was_active:
		queue_redraw()
	_was_active = active


# Shots, slams and rings ---------------------------------------------------

# weapon_hit is false for an ability's shots, which do not count as swings of the weapon.
func throw_shot(swing: Dictionary, direction: Vector2, finisher: bool, weapon_hit := true) -> void:
	shots.append({
		"position": player.player_position, "direction": direction, "travelled": 0.0, "age": 0.0,
		"data": swing["shot"], "swing": swing, "weapon_hit": weapon_hit, "finisher": finisher,
		"returning": false, "hit": [],
	})


func _update_shots(delta: float) -> void:
	for index in range(shots.size() - 1, -1, -1):
		if _move_shot(shots[index], delta):
			shots.remove_at(index)


# Moves one shot and hits what it touches. Returns true when it is finished.
func _move_shot(shot: Dictionary, delta: float) -> bool:
	var data: Dictionary = shot["data"]
	var from: Vector2 = shot["position"]
	var step := float(data["speed"]) * delta
	var to: Vector2
	var done := false
	shot["age"] += delta
	if shot["returning"]:
		to = from.move_toward(player.player_position, step)
		done = to.is_equal_approx(player.player_position)
	else:
		step = minf(step, float(data["range"]) - float(shot["travelled"]))
		to = from + shot["direction"] * step
		shot["travelled"] += step
		var walls := player.room_bounds()
		done = (
			float(shot["travelled"]) >= float(data["range"]) - 0.01
			or (walls.has_area() and not walls.has_point(to))
		)
	shot["position"] = to
	for bug in _bugs_along(from, to, data["radius"]):
		if shot["hit"].has(bug.get_instance_id()):
			continue
		shot["hit"].append(bug.get_instance_id())
		# Coming back, a shot still pushes bugs away from the leaf.
		var push: Vector2 = (
			(bug.position - player.player_position).normalized() if shot["returning"] else shot["direction"]
		)
		if shot["weapon_hit"]:
			player.strike(bug, shot["swing"], shot["finisher"], push)
		else:
			player.hurt(bug, _damage(shot["swing"]["damage"]), push * float(shot["swing"]["knockback"]))
		if not data["pierces"]:
			return not _bounce(shot)
	if done and data.get("returns", false) and not shot["returning"]:
		shot["returning"] = true
		shot["hit"].clear()
		return false
	return done


# Sends a shot that hit a bug on to the nearest one it has not hit yet. Returns false when it
# has no leaps or no bugs left.
func _bounce(shot: Dictionary) -> bool:
	var data: Dictionary = shot["data"]
	if shot["hit"].size() > int(data.get("bounces", 0)):
		return false
	var from: Vector2 = shot["position"]
	var target := Vector2.INF
	for bug in _bugs_along(from, from, data["bounce_range"]):
		var spot := bug.nearest_hit_spot(from)
		if not shot["hit"].has(bug.get_instance_id()) and spot.distance_to(from) < target.distance_to(from):
			target = spot
	if target == Vector2.INF:
		return false
	shot["direction"] = from.direction_to(target)
	shot["travelled"] = 0.0
	return true


# Hits every bug around a point ahead of the leaf.
func slam(swing: Dictionary, direction: Vector2, finisher: bool) -> void:
	var data: Dictionary = swing["slam"]
	var center: Vector2 = player.player_position + direction * player.weapon_reach(data["distance"])
	for bug in _bugs_along(center, center, data["radius"]):
		player.strike(bug, swing, finisher, (bug.position - player.player_position).normalized())
	_add_effect("slam", center, data["radius"])
	player.play_sound("finisher")
	player.shake(5.0)


# Stuns the bugs around the leaf. Bosses shrug it off.
func ring(radius: float, duration: float) -> void:
	var center := player.player_position
	for bug in _bugs_along(center, center, radius):
		player.stun(bug, duration)
	_add_effect("toll", center, radius, TOLL_TIME)
	player.play_sound("bell")


# Leaves something at a place that bursts there after a while.
func _light_fuse(look: String, burst: String, center: Vector2, source: Dictionary, knockback: float, time: float) -> void:
	fuses.append({
		"look": look, "burst": burst, "center": center, "radius": source["radius"],
		"damage": source["damage"], "knockback": knockback, "left": time, "time": time,
	})


func _update_fuses(delta: float) -> void:
	for index in range(fuses.size() - 1, -1, -1):
		var fuse := fuses[index]
		fuse["left"] -= delta
		if fuse["left"] > 0.0:
			continue
		# Taken out first, because a bug that it beats can drop the next one.
		fuses.remove_at(index)
		var center: Vector2 = fuse["center"]
		for bug in _bugs_along(center, center, fuse["radius"]):
			player.hurt(bug, _damage(fuse["damage"]), center.direction_to(bug.position) * float(fuse["knockback"]))
		_add_effect(fuse["burst"], center, fuse["radius"])
		player.play_sound("hit")
		player.shake(2.0)


# Traits ------------------------------------------------------------------

func _has_trait(trait_id: String) -> bool:
	return tree.get("trait", {}).get("id", "") == trait_id


# Autumn Fire: more damage below half health. Quick Cuts: more for every hit in a row.
func attack_multiplier() -> float:
	if _has_trait("autumn_fire") and player.current_health * 2 < player.stats.max_health:
		return 1.0 + float(tree["trait"]["damage"])
	if _has_trait("quick_cuts"):
		return 1.0 + float(tree["trait"]["damage"]) * streak
	return 1.0


# Called after a swing that hit something. One that hits several bugs counts once.
func on_swing_landed() -> void:
	if _has_trait("quick_cuts"):
		streak = mini(streak + 1, int(tree["trait"]["most"]))
		streak_timer = tree["trait"]["window"]


func on_dash_started() -> void:
	dash_victims.clear()
	skewering = false


# Skewer and Petal Step hurt each bug the dash passes through, once per dash.
func on_dash_moved(from: Vector2, to: Vector2) -> void:
	after_dash_timer = AFTER_DASH_TIME
	if not skewering and not _has_trait("petal_step"):
		return
	var share: float = tree["ability"]["damage"] if skewering else tree["trait"]["damage"]
	for bug in _bugs_along(from, to, TopDownPlayer.PLAYER_RADIUS):
		if dash_victims.has(bug.get_instance_id()):
			continue
		dash_victims.append(bug.get_instance_id())
		var push := (bug.position - from).normalized() * SKEWER_KNOCKBACK if skewering else Vector2.ZERO
		player.hurt(bug, _damage(share), push, skewering)
		player.play_sound("hit")


# Prickles: thorns shoot out when the leaf is hurt.
func _on_player_damaged() -> void:
	if not _has_trait("prickles"):
		return
	var center := player.player_position
	var radius: float = tree["trait"]["radius"]
	for bug in _bugs_along(center, center, radius):
		player.hurt(bug, _damage(tree["trait"]["damage"]), (bug.position - center).normalized() * PRICKLES_KNOCKBACK)
	_add_effect("prickles", center, radius)


# Abilities ---------------------------------------------------------------

func has_ability() -> bool:
	return tree.has("ability")


# 0 just after use, 1 when ready.
func ability_charge() -> float:
	return 1.0 - ability_cooldown / float(tree["ability"]["cooldown"]) if has_ability() else 0.0


func try_ability() -> bool:
	if not has_ability() or ability_cooldown > 0.0:
		return false
	var ability: Dictionary = tree["ability"]
	if ability["id"] in ["skewer", "shed_bark"] and player.dash_timer > 0.0:
		return false
	ability_cooldown = ability["cooldown"]
	match ability["id"]:
		"petal_burst":
			_petal_burst(ability)
			player.start_flourish(0.6, 2.0)
		"gather":
			_gather(ability)
			player.weapon_tip_speed += 40.0
		"needle_ring":
			for index in range(int(ability["count"])):
				var swing := {"damage": ability["damage"], "knockback": 160.0, "shot": ability["shot"]}
				throw_shot(swing, Vector2.from_angle(TAU * index / int(ability["count"])), false, false)
		"bark_up":
			bark_timer = ability["duration"]
		"skewer":
			player.charge(player.get_aim(), ability["duration"])
			dash_victims.clear()
			skewering = true
			player.start_flourish(ability["duration"], 0.0)
		"shed_bark":
			_light_fuse("bark_curl", "bark_burst", player.player_position, ability, BARK_KNOCKBACK, ability["fuse"])
			on_dash_started()
			player.charge(-player.get_aim(), ability["duration"])
		"great_toll":
			_great_toll(ability)
			player.start_flourish(0.6, 0.0)
	player.play_sound("parry" if ability["id"] == "bark_up" else "finisher")
	player.acted.emit(&"ability", [player.get_aim()])
	player.shake(3.0)
	queue_redraw()
	return true


func _petal_burst(ability: Dictionary) -> void:
	var center := player.player_position
	for bug in _bugs_along(center, center, ability["radius"]):
		player.hurt(bug, _damage(ability["damage"]), (bug.position - center).normalized() * BURST_KNOCKBACK, true)
	_add_effect("petal_burst", center, ability["radius"])


# The hits have no push, so the bugs stay where the bell found them.
func _great_toll(ability: Dictionary) -> void:
	var center := player.player_position
	for bug in _bugs_along(center, center, ability["radius"]):
		player.hurt(bug, _damage(ability["damage"]), Vector2.ZERO, true)
	ring(ability["radius"], ability["stun"])


func _gather(ability: Dictionary) -> void:
	var center := player.player_position
	for bug in _bugs_along(center, center, ability["radius"]):
		player.hurt(bug, _damage(ability["damage"]), _pull_to_tip(bug))
	_add_effect("gather", center, ability["radius"])


# Bark Up: whether the bark takes this hit. It breaks when it does.
func block_hit() -> bool:
	if bark_timer <= 0.0:
		return false
	bark_timer = 0.0
	_add_effect("slam", player.player_position, BARK_RADIUS * 1.6)
	return true


# The push that slides a bug to where the whip's tip lands, whether it is too far or too close.
func _pull_to_tip(bug: PrototypeEnemy) -> Vector2:
	var to_bug := bug.position - player.player_position
	var gap := _tip_distance() - to_bug.length()
	# A shove of speed v slides v * v / (2 * friction) before it stops.
	return to_bug.normalized() * signf(gap) * sqrt(2.0 * PrototypeEnemy.KNOCKBACK_FRICTION * absf(gap))


# The middle of the band that counts as the weapon's tip.
func _tip_distance() -> float:
	var weapon := player.weapon
	return player.weapon_reach((float(weapon.get("tip_from", weapon["reach"])) + float(weapon["reach"])) * 0.5)


# Own stat zones ----------------------------------------------------------

func _zone_bonus(stat: String) -> float:
	var bonus: Vector2 = ZONE_BONUSES[stat]
	return minf(float(player.root_stat_totals.get(stat, 0.0)) * bonus.x, bonus.y)


# NEEDLES, AUTUMN, SLOE, SILVER and SHORE each strengthen some weapon hits.
func hit_multiplier(bug: PrototypeEnemy, finisher: bool) -> float:
	var leaf := player.player_position
	var bonus := 0.0
	if bug.nearest_hit_spot(leaf).distance_to(leaf) >= FAR_DISTANCE:
		bonus += _zone_bonus("NEEDLES")
	if bug.current_health * 2 < bug.stats.max_health:
		bonus += _zone_bonus("AUTUMN")
	if finisher:
		bonus += _zone_bonus("SLOE")
	if after_dash_timer > 0.0:
		bonus += _zone_bonus("SILVER")
	var shore := _zone_bonus("SHORE")
	if shore > 0.0 and _bugs_along(leaf, leaf, CROWD_DISTANCE).size() >= CROWD_SIZE:
		bonus += shore
	return 1.0 + bonus


# HEARTWOOD: how much of a hit gets through.
func soften(amount: int) -> int:
	return maxi(mini(amount, 1), roundi(amount * (1.0 - _zone_bonus("HEARTWOOD"))))


func _on_child_entered(node: Node) -> void:
	var bug := node as PrototypeEnemy
	if bug != null:
		bug.defeated.connect(_on_bug_defeated.bind(bug))


# Windfall: a coconut falls where the bug was.
func _on_bug_defeated(bug: PrototypeEnemy) -> void:
	_drink_sap()
	if _has_trait("windfall") and player.current_health > 0:
		_light_fuse(
			"falling_coconut", "coconut_land", bug.position, tree["trait"], COCONUT_KNOCKBACK, tree["trait"]["fall"]
		)


func _drink_sap() -> void:
	var points := float(player.root_stat_totals.get("SAP", 0.0))
	if points <= 0.0 or player.current_health <= 0:
		return
	sap += minf(points * SAP_PER_POINT, SAP_CAP)
	# The nudge keeps five fifths from adding up to just under one.
	var whole := floori(sap + 0.001)
	sap = maxf(0.0, sap - whole)
	player.current_health = mini(player.stats.max_health, player.current_health + whole)


# Shared ------------------------------------------------------------------

func _damage(share: float) -> int:
	return roundi(player.roll_attack_damage() * share)


# Bugs that can be hit and touch a path of this half width.
func _bugs_along(from: Vector2, to: Vector2, radius: float) -> Array[PrototypeEnemy]:
	var bugs: Array[PrototypeEnemy] = []
	for child in player.bug_room().get_children():
		var bug := child as PrototypeEnemy
		if bug == null or bug.is_queued_for_deletion() or bug.untouchable or bug.current_health <= 0:
			continue
		for spot in bug.hit_spots():
			var nearest := Geometry2D.get_closest_point_to_segment(spot, from, to)
			if nearest.distance_to(spot) <= radius + bug.hit_radius:
				bugs.append(bug)
				break
	return bugs


# A ring that shows how far a stun reached.
func show_stun(center: Vector2, radius: float) -> void:
	_add_effect("stun", center, radius)


func _add_effect(look: String, center: Vector2, radius: float, time := EFFECT_TIME) -> void:
	effects.append({"look": look, "center": center, "radius": radius, "age": 0.0, "time": time})
	queue_redraw()


func _draw() -> void:
	for fuse in fuses:
		var left: float = fuse["left"] / fuse["time"]
		if fuse["look"] == "bark_curl":
			WeaponArt.bark_curl(self, fuse["center"], left)
		else:
			WeaponArt.falling_coconut(self, fuse["center"], fuse["radius"], 1.0 - left)
	for shot in shots:
		var data: Dictionary = shot["data"]
		var left := 1.0 - float(shot["travelled"]) / float(data["range"])
		# One that comes back or leaps on stays solid the whole way.
		var solid: bool = data.get("returns", false) or data.has("bounces")
		var fade := 1.0 if solid else clampf(left / SHOT_FADE_SHARE, 0.0, 1.0)
		WeaponArt.shot(self, data["look"], shot["position"], shot["direction"], shot["age"], data["radius"], fade)
	for effect in effects:
		var center: Vector2 = effect["center"]
		var radius: float = effect["radius"]
		var progress: float = effect["age"] / effect["time"]
		match effect["look"]:
			"petal_burst":
				WeaponArt.burst(self, center, radius, progress)
			"gather":
				WeaponArt.gather(self, center, radius, _tip_distance(), progress)
			"slam":
				WeaponArt.slam(self, center, radius, progress)
			"prickles":
				WeaponArt.thorns(self, center, radius, progress)
			"bark_burst":
				WeaponArt.bark_burst(self, center, radius, progress)
			"coconut_land":
				WeaponArt.coconut_land(self, center, radius, progress)
			"toll":
				WeaponArt.toll(self, center, radius, progress)
			"stun":
				draw_arc(center, radius * (0.4 + 0.6 * progress), 0.0, TAU, 40, Color("#89e4dc", 1.0 - progress), 3.0)
	if bark_timer > 0.0:
		WeaponArt.bark_shell(self, player.player_position, BARK_RADIUS, bark_timer)
	if streak > 0:
		WeaponArt.streak(self, player.player_position, streak, int(tree["trait"]["most"]))
