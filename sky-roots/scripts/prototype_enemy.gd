class_name PrototypeEnemy
extends Node2D

signal defeated
# Something every player's copy of this bug does at the same moment. See _act.
signal acted(method: StringName, args: Array)

const PLAYER_HIT_RADIUS := 16.0
const SILK_HIT_RADIUS := 7.0
const WOODLOUSE_BODY_RADIUS := 15.0
const MAX_SILK_TRAVEL := 2000.0
const KNOCKBACK_FRICTION := 2200.0
const STAGGER_DURATION := 0.1
const INTERRUPT_STAGGER_DURATION := 0.25
const PATCH_RADIUS := 46.0
const PATCH_ARM_TIME := 0.7
const PATCH_LIFETIME := 4.0
const PixelArt := preload("res://scripts/pixel_art.gd")
# Everything _act is used for, which is all that a partner's game may ask of a bug.
const SHARED_ACTS: Array[StringName] = [
	&"_play_sound", &"_bite", &"_drop_patch", &"_throw_silk", &"_close_jaws", &"_sing",
	&"_lash", &"_slam", &"_break_ground", &"_drop_stone", &"_hit_ground",
]
# A copy that is farther off than this jumps instead of gliding.
const PUPPET_SNAP_DISTANCE := 160.0
const PUPPET_FREEZE_HOLD := 0.35

class SilkShot extends RefCounted:
	var position: Vector2
	var direction: Vector2
	var distance_travelled := 0.0

	func _init(start_position: Vector2, shot_direction: Vector2) -> void:
		position = start_position
		direction = shot_direction


class RotPatch extends RefCounted:
	var position: Vector2
	var age := 0.0

	func _init(patch_position: Vector2) -> void:
		position = patch_position


@export var base_stats: EnemyStats

# Pixel sprites facing right.
const ROT_SLUG: Array[String] = [
	"...............w.w",
	"...............a.a",
	"......llll.....a.a",
	"....llllllm...llla",
	"...lmdlllmmm.lllll",
	"..lmmmlmdmmmmllell",
	".mmmmmmmmmmmmmmmmm",
	"mmmmmmmmmmmmmmmmm.",
	".dddddddddddddddd.",
]
const WOODLOUSE_SHELL: Array[String] = [
	"......lldl........",
	"....ldlldlld......",
	"...ldllmdllmd.....",
	"..mdmlmdmlmdml...a",
	".mmdmmmdmmmdmhhha.",
	".mmdmmmdmmmdhhehh.",
	".mmdmmmdmmmdhhhhh.",
	"..dddddddddd.hhh..",
]
const WOODLOUSE_LEGS_A: Array[String] = [
	"..f..f..f..f......",
	".ff.ff.ff.ff......",
]
const WOODLOUSE_LEGS_B: Array[String] = [
	"..f..f..f..f......",
	"..ff.ff.ff.ff.....",
]
const CATERPILLAR_SEGMENT: Array[String] = [
	"..llll..",
	".lllllm.",
	"llllmmmm",
	"llmmmmmm",
	"lmmmmmmm",
	"mmmmmmmm",
	".mmmmmm.",
	"..f..f..",
]
const CATERPILLAR_HEAD: Array[String] = [
	".a....a.",
	"..a..a..",
	"..llll..",
	".llllll.",
	"llellelm",
	"llellelm",
	"lmmmmmmm",
	".mmmmmm.",
	"..mmmm..",
]

# Shared by every enemy, so each sprite's geometry is built once per game.
static var woodlouse_shell := PixelArt.Sprite.new(WOODLOUSE_SHELL, _woodlouse_palette)
static var woodlouse_legs_a := PixelArt.Sprite.new(WOODLOUSE_LEGS_A, _woodlouse_palette)
static var woodlouse_legs_b := PixelArt.Sprite.new(WOODLOUSE_LEGS_B, _woodlouse_palette)
static var caterpillar_segment := PixelArt.Sprite.new(CATERPILLAR_SEGMENT, _caterpillar_palette)
static var caterpillar_head := PixelArt.Sprite.new(CATERPILLAR_HEAD, _caterpillar_palette)
static var rot_slug := PixelArt.Sprite.new(ROT_SLUG, _rot_slug_palette)
# Keyed by whether the patch has armed.
static var rot_patch_meshes := {}

var hit_radius := 18.0
# While true, the sword and Root Whip pass over it.
var untouchable := false
# Bosses cannot be frozen.
var heavy := false
var frozen_timer := 0.0
# Where its centre may go. Without an area, it is not limited.
var arena := Rect2()
var stagger_timer := 0.0
var knockback_velocity := Vector2.ZERO
var rot_patches: Array[RotPatch] = []

var stats: EnemyStats
# The leaf it hunts. In co-op this can be the partner's.
var player: TopDownPlayer
# The leaf of this computer, whose scene the bug lives in. Every hit is checked against it
# and only it: each player's own game decides whether that player was hit.
var leaf: TopDownPlayer
# In co-op the host moves the bugs. The joined player sees puppets, which follow the host's
# snapshots but still hit the leaf by themselves.
var puppet := false
var net_id := 0
var puppet_from := Vector2.ZERO
var puppet_to := Vector2.ZERO
var puppet_glide := 0.0
var puppet_glide_time := 0.05
# While this runs, a freeze or thaw made here is not overwritten by an older snapshot.
var puppet_freeze_hold := 0.0
var current_health := 0
var attack_cooldown := 0.0
var hit_flash_timer := 0.0
var windup_active := false
var windup_timer := 0.0
var windup_progress := 0.0
var dash_active := false
var attack_aim_direction := Vector2.RIGHT
var silk_shots: Array[SilkShot] = []


func _ready() -> void:
	stats = base_stats.duplicate(true) as EnemyStats
	current_health = stats.max_health
	attack_cooldown = stats.attack_interval
	puppet_from = position
	puppet_to = position
	leaf = get_parent() as TopDownPlayer
	player = leaf
	if leaf == null:
		push_error("%s requires a TopDownPlayer parent." % name)
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	if puppet:
		_follow_host(delta)
		return
	if player == null or _stay_frozen(delta):
		return

	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	hit_flash_timer = maxf(0.0, hit_flash_timer - delta)

	position += knockback_velocity * delta
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, KNOCKBACK_FRICTION * delta)
	var to_player := player.player_position - position
	var distance_to_player := to_player.length()
	var direction := to_player.normalized()
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
	elif windup_active:
		if stats.attack_style == EnemyStats.AttackStyle.SILK:
			attack_aim_direction = _get_predicted_aim()
		windup_timer = maxf(0.0, windup_timer - delta)
		windup_progress = 1.0 - windup_timer / stats.windup_duration
		if windup_timer == 0.0:
			windup_active = false
			windup_progress = 0.0
			_perform_attack()
	elif dash_active:
		pass
	elif distance_to_player > stats.attack_range:
		var approach_distance := minf(
			stats.movement_speed * delta,
			distance_to_player - stats.attack_range
		)
		position += direction * approach_distance
	elif attack_cooldown == 0.0:
		windup_active = true
		windup_timer = stats.windup_duration
		attack_cooldown = stats.attack_interval
		if stats.attack_style == EnemyStats.AttackStyle.SILK:
			attack_aim_direction = _get_predicted_aim()

	_update_silk_shots(delta)
	_update_rot_patches(delta)
	queue_redraw()


# Counts down a freeze. Every kind of bug asks this first and does nothing while it is true.
func _stay_frozen(delta: float) -> bool:
	if frozen_timer <= 0.0:
		return false
	frozen_timer -= delta
	hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	_update_silk_shots(delta)
	_update_rot_patches(delta)
	queue_redraw()
	return true


func freeze(duration: float) -> bool:
	if heavy or untouchable or current_health == 0:
		return false
	frozen_timer = maxf(frozen_timer, duration)
	return true


# Holds the bug still for a moment. Bosses shrug it off.
func stun(duration: float) -> void:
	if heavy or untouchable or current_health == 0:
		return
	stagger_timer = maxf(stagger_timer, duration)


# The points a sword can hit, in room coordinates. hit_radius applies to each.
func hit_spots() -> Array[Vector2]:
	return [position]


func nearest_hit_spot(from: Vector2) -> Vector2:
	var nearest := position
	var nearest_distance := INF
	for spot in hit_spots():
		var distance := spot.distance_to(from)
		if distance < nearest_distance:
			nearest = spot
			nearest_distance = distance
	return nearest


func _inside_arena(point: Vector2) -> Vector2:
	return point.clamp(arena.position, arena.end) if arena.has_area() else point


func take_damage(amount: int, knockback := Vector2.ZERO, interrupt := false) -> void:
	if current_health == 0:
		return
	current_health = maxi(0, current_health - amount)
	hit_flash_timer = 0.16
	if knockback != Vector2.ZERO:
		knockback_velocity = knockback
		# A light hit must not cut a longer stun short.
		stagger_timer = maxf(stagger_timer, INTERRUPT_STAGGER_DURATION if interrupt else STAGGER_DURATION)
	if interrupt and windup_active:
		windup_active = false
		windup_progress = 0.0
	if current_health == 0:
		_play_sound("defeat")
		defeated.emit()
		queue_free()


func _play_sound(sound_name: String) -> void:
	if leaf != null:
		leaf.play_sound(sound_name)


func _update_rot_patches(delta: float) -> void:
	for index in range(rot_patches.size() - 1, -1, -1):
		var patch := rot_patches[index]
		patch.age += delta
		if patch.age >= PATCH_LIFETIME:
			rot_patches.remove_at(index)
		elif (
			patch.age >= PATCH_ARM_TIME
			and patch.position.distance_to(leaf.player_position) <= PATCH_RADIUS
		):
			leaf.take_damage(stats.attack_damage)


func _perform_attack() -> void:
	var to_player := player.player_position - position
	if stats.attack_style == EnemyStats.AttackStyle.MELEE:
		var direction := to_player.normalized()
		var dash_distance := minf(
			stats.dash_distance,
			maxf(0.0, to_player.length() - PLAYER_HIT_RADIUS - WOODLOUSE_BODY_RADIUS)
		)
		if dash_distance > 0.0:
			dash_active = true
			var dash_tween := create_tween()
			var dash := dash_tween.tween_property(
				self, "position", position + direction * dash_distance, 0.13
			)
			dash.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			dash_tween.tween_callback(_finish_melee_dash)
		else:
			_finish_melee_dash()
	elif stats.attack_style == EnemyStats.AttackStyle.ROT:
		_act(&"_drop_patch", [player.player_position])
	else:
		_act(&"_throw_silk", [position + attack_aim_direction * 18.0, attack_aim_direction])


func _get_predicted_aim() -> Vector2:
	var aim_direction := (player.player_position - position).normalized()
	var intercept_time := (player.player_position - position).length() / stats.projectile_speed
	for iteration in range(10):
		var projectile_origin := position + aim_direction * 18.0
		var predicted_target := player.predict_movement_position(
			intercept_time * stats.prediction_strength
		)
		intercept_time = projectile_origin.distance_to(predicted_target) / stats.projectile_speed
		aim_direction = (predicted_target - position).normalized()
	return aim_direction


func _finish_melee_dash() -> void:
	dash_active = false
	_act(&"_bite", [position])


func _bite(from: Vector2) -> void:
	if from.distance_to(leaf.player_position) <= stats.attack_range:
		if not leaf.try_parry():
			leaf.take_damage(stats.attack_damage, from)


func _drop_patch(at: Vector2) -> void:
	rot_patches.append(RotPatch.new(at))


func _throw_silk(from: Vector2, direction: Vector2) -> void:
	silk_shots.append(SilkShot.new(from, direction))


# Does something here and on the partner's computer.
func _act(method: StringName, args: Array = []) -> void:
	callv(method, args)
	acted.emit(method, args)


# Co-op puppets -----------------------------------------------------------

# What the host's snapshots carry besides the position. Bugs with more to show add to it.
func net_fields() -> Array[StringName]:
	return [
		&"current_health", &"frozen_timer", &"untouchable", &"dash_active",
		&"windup_active", &"windup_progress", &"attack_aim_direction",
	]


func net_state() -> Array:
	return net_fields().map(func(field: StringName) -> Variant: return get(field))


func apply_net_state(at: Vector2, values: Array, interval: float) -> void:
	puppet_from = position
	puppet_to = at
	puppet_glide = 0.0
	puppet_glide_time = interval
	if position.distance_to(at) > PUPPET_SNAP_DISTANCE:
		position = at
		puppet_from = at
	var fields := net_fields()
	if values.size() != fields.size():
		return
	for index in range(fields.size()):
		var field := fields[index]
		if field == &"frozen_timer" and puppet_freeze_hold > 0.0:
			continue
		if field == &"current_health" and int(values[index]) < current_health:
			hit_flash_timer = 0.16
		var held: Variant = get(field)
		if held is Array:
			held.assign(values[index])
		else:
			set(field, values[index])


func _follow_host(delta: float) -> void:
	hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	frozen_timer = maxf(0.0, frozen_timer - delta)
	puppet_freeze_hold = maxf(0.0, puppet_freeze_hold - delta)
	puppet_glide = minf(puppet_glide + delta, puppet_glide_time)
	position = puppet_from.lerp(puppet_to, puppet_glide / puppet_glide_time)
	_update_puppet(delta)
	queue_redraw()


# The part of a bug that every computer works out by itself: what it threw, and whether its
# body touches the leaf.
func _update_puppet(delta: float) -> void:
	_update_silk_shots(delta)
	_update_rot_patches(delta)


# The host says that this bug is beaten.
func die() -> void:
	if current_health == 0 and is_queued_for_deletion():
		return
	current_health = 0
	_play_sound("defeat")
	defeated.emit()
	queue_free()


# A parry that also stops the bug itself. Most bugs only lose their hit.
func on_parried() -> void:
	pass


func thaw() -> void:
	frozen_timer = 0.0


func _update_silk_shots(delta: float) -> void:
	for index in range(silk_shots.size() - 1, -1, -1):
		var shot := silk_shots[index]
		var travel_distance := stats.projectile_speed * delta
		shot.position += shot.direction * travel_distance
		shot.distance_travelled += travel_distance
		if shot.position.distance_to(leaf.player_position) <= PLAYER_HIT_RADIUS + SILK_HIT_RADIUS:
			# A dashing or freshly hit leaf lets silk pass through.
			if leaf.try_parry(true):
				silk_shots.remove_at(index)
			elif not leaf.is_invulnerable():
				if leaf.take_damage(stats.attack_damage, shot.position - shot.direction * 16.0):
					leaf.apply_slow(stats.slow_multiplier, stats.slow_duration)
				silk_shots.remove_at(index)
			else:
				leaf.notice_close_call(shot.position)
		elif leaf.partner_stops(shot.position, PLAYER_HIT_RADIUS + SILK_HIT_RADIUS):
			# The partner's own game deals the damage; here the silk only has to end.
			silk_shots.remove_at(index)
		elif shot.distance_travelled >= MAX_SILK_TRAVEL:
			silk_shots.remove_at(index)


func _draw() -> void:
	var facing := Vector2.RIGHT
	if player != null:
		facing = (player.player_position - position).normalized()
	# While winding up a shot, the head points where the silk will go.
	if windup_active and stats.attack_style == EnemyStats.AttackStyle.SILK:
		facing = attack_aim_direction
	if facing == Vector2.ZERO:
		facing = Vector2.RIGHT

	var body_color := stats.body_color
	if hit_flash_timer > 0.0:
		body_color = body_color.lerp(Color.WHITE, 0.65)

	if stats.attack_style == EnemyStats.AttackStyle.MELEE:
		_draw_woodlouse(facing, body_color)
	elif stats.attack_style == EnemyStats.AttackStyle.ROT:
		_draw_rot_patches()
		_draw_rot_slug(facing, body_color)
	else:
		_draw_caterpillar(facing, body_color)
	if windup_active:
		_draw_windup_tell()
	_draw_health_bar()
	_draw_silk_shots()


static func _woodlouse_palette(body_color: Color) -> Dictionary:
	return {
		"l": body_color.lightened(0.22), "m": body_color, "d": body_color.darkened(0.35),
		"h": body_color.darkened(0.15), "e": Color("#14100c"), "a": body_color.lightened(0.35),
		"f": body_color.darkened(0.5),
	}


static func _caterpillar_palette(body_color: Color) -> Dictionary:
	return {
		"l": body_color.lightened(0.22), "m": body_color.darkened(0.08), "f": body_color.darkened(0.45),
		"e": Color("#10180c"), "a": body_color.lightened(0.4),
	}


static func _rot_slug_palette(body_color: Color) -> Dictionary:
	return {
		"l": body_color.lightened(0.2), "m": body_color, "d": body_color.darkened(0.3),
		"a": body_color.lightened(0.3), "w": Color("#e8d9f0"), "e": Color("#1a1020"),
	}


func _draw_woodlouse(facing: Vector2, body_color: Color) -> void:
	var mirrored := facing.x < 0.0
	# The legs step as the louse covers ground.
	var legs := woodlouse_legs_a if sin((position.x + position.y) * 0.3) > 0.0 else woodlouse_legs_b
	_draw_shadow(Vector2(0.0, 10.0), 17.0)
	_draw_pixels(legs, body_color, Vector2(0.0, 7.0), 2.0, mirrored)
	# Winding up, the shell rears off its legs and swells.
	var lift := Vector2(0.0, -7.0 * windup_progress)
	_draw_pixels(woodlouse_shell, body_color, lift + Vector2(0.0, -1.0), 2.0 + windup_progress * 0.4, mirrored)


func _draw_caterpillar(facing: Vector2, body_color: Color) -> void:
	var spacing := lerpf(9.0, 5.0, windup_progress) if windup_active else 9.0
	var parts: Array = []
	for index in range(4, -1, -1):
		# A ripple runs down the body while it crawls.
		var ripple := absf(sin((position.x + position.y) * 0.15 + index * 1.3)) * 2.5
		# The head leads by the same gap that separates the other segments.
		var along := facing * spacing * (1.0 - index)
		var pixel := 2.3 - index * 0.12 + windup_progress * 0.3
		parts.append([along, ripple, pixel, index == 0])
		_draw_shadow(along + Vector2(0.0, 8.0), 8.0)
	# Parts lower on screen are nearer the camera, so they are drawn last.
	parts.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	for part in parts:
		var sprite := caterpillar_head if part[3] else caterpillar_segment
		_draw_pixels(sprite, body_color, part[0] - Vector2(0.0, part[1]), part[2], facing.x < 0.0)


func _draw_shadow(center: Vector2, radius: float) -> void:
	draw_set_transform(center, 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, radius, Color(0.0, 0.0, 0.0, 0.28))
	draw_set_transform(Vector2.ZERO)


# Draws a pixel sprite centred on a point, with a dark outline up to 2 units wide.
func _draw_pixels(sprite: PixelArt.Sprite, color: Color, center: Vector2, pixel: float, mirrored: bool) -> void:
	sprite.draw(self, color, center, pixel, minf(pixel, 2.0), mirrored)


func _draw_rot_patches() -> void:
	for patch in rot_patches:
		var armed := patch.age >= PATCH_ARM_TIME
		if not rot_patch_meshes.has(armed):
			rot_patch_meshes[armed] = _build_rot_patch(armed)
		draw_mesh(rot_patch_meshes[armed], null, Transform2D(0.0, (patch.position - position) / scale))


static func _build_rot_patch(armed: bool) -> ArrayMesh:
	var batch := PixelArt.RectBatch.new()
	var fill := Color(0.55, 0.3, 0.65, 0.45 if armed else 0.15)
	var rim := Color("#c49ad6", 1.0 if armed else 0.45)
	# Rows of blocks make a pixel puddle the size of the harmful circle.
	for y in range(int(-PATCH_RADIUS), int(PATCH_RADIUS), 4):
		var middle := y + 2.0
		var half := snappedf(sqrt(maxf(0.0, PATCH_RADIUS * PATCH_RADIUS - middle * middle)), 4.0)
		batch.rect(Rect2(-half, y, half * 2.0, 4.0), fill)
		for x: float in [-half, half - 4.0]:
			batch.rect(Rect2(x, y, 4.0, 4.0), rim)
	if armed:
		for bubble: Vector2 in [Vector2(-18.0, -8.0), Vector2(14.0, 10.0), Vector2(6.0, -22.0)]:
			batch.rect(Rect2(bubble, Vector2(6.0, 6.0)), rim)
	return batch.to_mesh()


func _draw_rot_slug(facing: Vector2, body_color: Color) -> void:
	_draw_shadow(Vector2(0.0, 10.0), 18.0)
	# It swells as it winds up.
	var pixel := 2.2 + windup_progress * 0.5
	_draw_pixels(rot_slug, body_color, Vector2(0.0, -2.0), pixel, facing.x < 0.0)


func _draw_windup_tell() -> void:
	draw_arc(Vector2.ZERO, 22.0 + windup_progress * 3.0, 0.0, TAU, 32, Color("#f6d875"), 2.0)
	var tell := "!" if stats.attack_style == EnemyStats.AttackStyle.MELEE else "..."
	draw_string(
		ThemeDB.fallback_font,
		Vector2(-5.0, -43.0),
		tell,
		HORIZONTAL_ALIGNMENT_CENTER,
		16.0,
		18,
		Color("#ffe28a")
	)


func _draw_health_bar() -> void:
	var bar_size := Vector2(42.0, 5.0)
	var bar_position := Vector2(-bar_size.x * 0.5, -31.0)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(-32.0, -35.0),
		stats.display_name,
		HORIZONTAL_ALIGNMENT_LEFT,
		64.0,
		11,
		Color("#e8f2e7")
	)
	draw_rect(Rect2(bar_position, bar_size), Color("#302a28"))
	draw_rect(
		Rect2(bar_position, Vector2(bar_size.x * float(current_health) / float(stats.max_health), bar_size.y)),
		Color("#a7db88")
	)


func _draw_silk_shots() -> void:
	for shot in silk_shots:
		var local_position := shot.position - position
		draw_line(
			local_position - shot.direction * 12.0,
			local_position,
			Color("#c7e9cf"),
			2.0
		)
		draw_circle(local_position, SILK_HIT_RADIUS, Color("#edf4d5"))
