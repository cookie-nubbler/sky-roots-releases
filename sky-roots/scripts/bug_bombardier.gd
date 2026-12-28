extends PrototypeEnemy

enum State { WALKING, AIMING, SPRAYING, RESTING }

const BugSprites := preload("res://scripts/bug_sprites.gd")
const WALK_STOP_DISTANCE := 100.0
const TURN_SPEED := 1.7
const FIRE_ANGLE_DEGREES := 25.0
const SPRAY_HALF_ANGLE_DEGREES := 34.0
const SPRAY_LENGTH := 175.0
const SPRAY_CLOSE_RANGE := 24.0
const SPRAY_DURATION := 0.55
const REST_DURATION := 1.2
const CONE_STEPS := 16
const CONE_ALPHA_MIN := 0.12
const CONE_ALPHA_MAX := 0.35
const ARC_WIDTH := 2.0
const MARKER_DISTANCE := 30.0
const MARKER_SPREAD := 3.0
const MARKER_RADIUS := 2.0
const MARKER_COLOR := Color("#fff4dc")
const PUFF_COUNT := 56
const PUFF_SIZE := 6.0
const SPRAY_COLOR := Color("#ff8a3d", 0.22)
const PUFF_SPREAD := 0.8
const NOISE_RATE_LIFE := 12.9898
const NOISE_RATE_SPREAD := 78.233
const NOISE_SCALE := 43758.5453
const SAFE_COLOR := Color("#f6d875")
const DANGER_COLOR := Color("#f5735a")
const FLASH_SHARE := 0.65
const SHADOW_OFFSET := Vector2(0.0, 10.0)
const SHADOW_RADIUS := 16.0
const SPRITE_OFFSET := Vector2(0.0, -4.0)
const SPRITE_PIXEL := 2.0

var state := State.WALKING
var state_time := 0.0
var heading := Vector2.RIGHT
# True once the leaf has taken this spray's hit.
var spray_hit_spent := false


func _init() -> void:
	hit_radius = 20.0


func take_damage(amount: int, knockback := Vector2.ZERO, interrupt := false) -> void:
	super.take_damage(amount, knockback, interrupt)
	# An interrupt cancels the aim, so it starts again after a full cooldown.
	if state == State.AIMING and not windup_active:
		_go_walking()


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
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
	else:
		state_time += delta
		match state:
			State.WALKING:
				_walk(delta)
			State.AIMING:
				_aim(delta)
			State.SPRAYING:
				_spray()
			State.RESTING:
				if state_time >= REST_DURATION:
					_finish_rest()
	position = _inside_arena(position)
	queue_redraw()


func _enter(next_state: State) -> void:
	state = next_state
	state_time = 0.0


func _go_walking() -> void:
	_enter(State.WALKING)
	attack_cooldown = stats.attack_interval


func _finish_rest() -> void:
	_enter(State.WALKING)
	attack_cooldown = stats.attack_interval - REST_DURATION


func _walk(delta: float) -> void:
	var to_player := player.player_position - position
	var distance := to_player.length()
	heading = heading.rotated(clampf(heading.angle_to(to_player), -TURN_SPEED * delta, TURN_SPEED * delta))
	if attack_cooldown == 0.0 and distance <= stats.attack_range and _leaf_in_front_angle(to_player):
		_start_aim()
	elif distance > WALK_STOP_DISTANCE:
		position += heading * stats.movement_speed * delta


func _leaf_in_front_angle(to_player: Vector2) -> bool:
	return absf(heading.angle_to(to_player)) < deg_to_rad(FIRE_ANGLE_DEGREES)


func _start_aim() -> void:
	_enter(State.AIMING)
	windup_active = true
	windup_timer = stats.windup_duration
	windup_progress = 0.0


func _aim(delta: float) -> void:
	windup_timer = maxf(0.0, windup_timer - delta)
	windup_progress = 1.0 - windup_timer / stats.windup_duration
	if windup_timer == 0.0:
		windup_active = false
		windup_progress = 0.0
		spray_hit_spent = false
		_enter(State.SPRAYING)


func _spray() -> void:
	_spray_leaf()
	if state_time >= SPRAY_DURATION:
		_enter(State.RESTING)


func _spray_leaf() -> void:
	if not spray_hit_spent and _leaf_in_spray():
		if leaf.take_damage(stats.attack_damage, position):
			spray_hit_spent = true


func net_fields() -> Array[StringName]:
	return super() + ([&"state", &"state_time", &"heading"] as Array[StringName])


func _update_puppet(delta: float) -> void:
	state_time += delta
	if state == State.SPRAYING:
		_spray_leaf()
	else:
		spray_hit_spent = false


func _leaf_in_spray() -> bool:
	var to_player := leaf.player_position - position
	var distance := to_player.length()
	if distance < SPRAY_CLOSE_RANGE:
		return true
	return (
		distance <= SPRAY_LENGTH + PLAYER_HIT_RADIUS
		and absf(heading.angle_to(to_player)) <= deg_to_rad(SPRAY_HALF_ANGLE_DEGREES)
	)


func _draw() -> void:
	var body_color := stats.body_color
	if hit_flash_timer > 0.0:
		body_color = stats.body_color.lerp(Color.WHITE, FLASH_SHARE)
	if state == State.AIMING:
		_draw_cone()
	elif state == State.SPRAYING:
		draw_colored_polygon(_cone_points(), SPRAY_COLOR)
	_draw_shadow(SHADOW_OFFSET, SHADOW_RADIUS)
	_draw_pixels(BugSprites.bombardier, body_color, SPRITE_OFFSET, SPRITE_PIXEL, heading.x < 0.0)
	_draw_marker()
	if state == State.SPRAYING:
		_draw_puffs()
	_draw_health_bar()


# Two dots out in front, so the way it points is readable.
func _draw_marker() -> void:
	var tip := heading * MARKER_DISTANCE
	var side := heading.orthogonal() * MARKER_SPREAD
	draw_circle(tip - side, MARKER_RADIUS, MARKER_COLOR)
	draw_circle(tip + side, MARKER_RADIUS, MARKER_COLOR)


func _draw_cone() -> void:
	var half := deg_to_rad(SPRAY_HALF_ANGLE_DEGREES)
	var colour := DANGER_COLOR
	colour.a = lerpf(CONE_ALPHA_MIN, CONE_ALPHA_MAX, windup_progress)
	draw_colored_polygon(_cone_points(), colour)
	# The amber arc sweeps outward as the aim finishes.
	draw_arc(
		Vector2.ZERO,
		SPRAY_LENGTH * windup_progress,
		heading.angle() - half,
		heading.angle() + half,
		CONE_STEPS,
		SAFE_COLOR,
		ARC_WIDTH
	)


func _cone_points() -> PackedVector2Array:
	var half := deg_to_rad(SPRAY_HALF_ANGLE_DEGREES)
	var points := PackedVector2Array([Vector2.ZERO])
	for index in range(CONE_STEPS + 1):
		var angle := heading.angle() - half + 2.0 * half * index / CONE_STEPS
		points.append(Vector2.RIGHT.rotated(angle) * SPRAY_LENGTH)
	return points


func _draw_puffs() -> void:
	var half := deg_to_rad(SPRAY_HALF_ANGLE_DEGREES)
	for index in range(PUFF_COUNT):
		var life := fposmod(state_time / SPRAY_DURATION + _noise(index, NOISE_RATE_LIFE), 1.0)
		var spread := (_noise(index, NOISE_RATE_SPREAD) * 2.0 - 1.0) * half * PUFF_SPREAD
		var puff := heading.rotated(spread) * SPRAY_LENGTH * life
		var colour := _puff_colour(index)
		colour.a = 1.0 - life
		draw_rect(Rect2(puff - Vector2.ONE * PUFF_SIZE * 0.5, Vector2.ONE * PUFF_SIZE), colour)


func _puff_colour(index: int) -> Color:
	match index % 3:
		0:
			return Color("#ff8a3d")
		1:
			return Color("#ffd36b")
	return Color("#fff4dc")


# Fixed pseudo-random value from 0 to 1 for a puff, so the puffs look the same every frame.
func _noise(index: int, rate: float) -> float:
	return fposmod(sin(float(index) * rate) * NOISE_SCALE, 1.0)
