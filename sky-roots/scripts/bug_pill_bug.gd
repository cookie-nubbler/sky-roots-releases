extends PrototypeEnemy

enum State { WALKING, CURLING, ROLLING, DIZZY }

const BugSprites := preload("res://scripts/bug_sprites.gd")
const WALK_STOP_DISTANCE := 60.0
const CURL_AIM_SHARE := 0.5
const CURL_SWAP_SHARE := 0.5
const CURL_SHAKE_SPEED := 60.0
const CURL_SHAKE_AMOUNT := 1.5
const ROLL_SPEED := 430.0
const ROLL_MAX_TIME := 2.2
const ROLL_MAX_WALLS := 3
const ROLL_HIT_RADIUS := 15.0
const ROLL_SPIN_DISTANCE := 12.0
const ROLLING_DAMAGE_SHARE := 0.5
const DIZZY_DURATION := 1.3
const WARN_CHEVRON_STEP := 24.0
const WARN_BOUNCE_LENGTH := 90.0
const WARN_OPEN_LENGTH := 1200.0
const WARN_CHEVRON_SIZE := 4.0
const WARN_LINE_WIDTH := 2.0
const SAFE_COLOR := Color("#f6d875")
const DANGER_COLOR := Color("#f5735a")
const FLASH_SHARE := 0.65
const SHADOW_OFFSET := Vector2(0.0, 8.0)
const SHADOW_RADIUS := 12.0
const SPRITE_OFFSET := Vector2(0.0, -4.0)
const SPRITE_PIXEL := 2.0
const DUST_COUNT := 3
const DUST_SPACING := 14.0
const DUST_SIZE := 4.0
const DUST_ALPHA := 0.45
const DUST_LIGHTEN := 0.3
const STAR_COUNT := 2
const STAR_SPEED := 4.0
const STAR_ORBIT_X := 12.0
const STAR_ORBIT_Y := 4.0
const STAR_HEIGHT := -36.0
const STAR_SIZE := 4.0

var state := State.WALKING
var state_time := 0.0
var facing := Vector2.RIGHT
var roll_direction := Vector2.RIGHT
var roll_distance := 0.0
var roll_walls := 0
# True after the leaf is hit, until the next wall touch.
var roll_hit_spent := false


func take_damage(amount: int, knockback := Vector2.ZERO, interrupt := false) -> void:
	if state == State.ROLLING:
		amount = maxi(1, roundi(amount * ROLLING_DAMAGE_SHARE))
		knockback = Vector2.ZERO
		interrupt = false
	super.take_damage(amount, knockback, interrupt)
	# An interrupt cancels the curl, so it starts again after a full cooldown.
	if state == State.CURLING and not windup_active:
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
			State.CURLING:
				_curl(delta)
			State.ROLLING:
				_roll(delta)
			State.DIZZY:
				if state_time >= DIZZY_DURATION:
					_go_walking()
	position = _inside_arena(position)
	queue_redraw()


func _enter(next_state: State) -> void:
	state = next_state
	state_time = 0.0


func _go_walking() -> void:
	_enter(State.WALKING)
	attack_cooldown = stats.attack_interval


func _walk(delta: float) -> void:
	var to_player := player.player_position - position
	var distance := to_player.length()
	var direction := to_player.normalized()
	if direction != Vector2.ZERO:
		facing = direction
	if attack_cooldown == 0.0 and distance <= stats.attack_range:
		_start_curl()
	elif distance > WALK_STOP_DISTANCE:
		var step := minf(stats.movement_speed * delta, distance - WALK_STOP_DISTANCE)
		position += facing * step


func _start_curl() -> void:
	_enter(State.CURLING)
	windup_active = true
	windup_timer = stats.windup_duration
	windup_progress = 0.0
	attack_aim_direction = facing


func _curl(delta: float) -> void:
	windup_timer = maxf(0.0, windup_timer - delta)
	windup_progress = 1.0 - windup_timer / stats.windup_duration
	if windup_progress < CURL_AIM_SHARE:
		var to_player := player.player_position - position
		if to_player != Vector2.ZERO:
			attack_aim_direction = to_player.normalized()
	if windup_timer == 0.0:
		windup_active = false
		windup_progress = 0.0
		_start_roll()


func _start_roll() -> void:
	_enter(State.ROLLING)
	roll_direction = attack_aim_direction
	roll_distance = 0.0
	roll_walls = 0
	roll_hit_spent = false


func _roll(delta: float) -> void:
	var step := ROLL_SPEED * delta
	var target := position + roll_direction * step
	var clamped := _inside_arena(target)
	position = clamped
	roll_distance += step
	var hit_wall := false
	if clamped.x != target.x:
		roll_direction.x = -roll_direction.x
		hit_wall = true
	if clamped.y != target.y:
		roll_direction.y = -roll_direction.y
		hit_wall = true
	if hit_wall:
		roll_walls += 1
		roll_hit_spent = false
		if roll_walls >= ROLL_MAX_WALLS:
			_enter(State.DIZZY)
			return
	_roll_into_leaf()
	if state == State.ROLLING and state_time >= ROLL_MAX_TIME:
		_enter(State.DIZZY)


func _roll_into_leaf() -> void:
	if roll_hit_spent or position.distance_to(leaf.player_position) > ROLL_HIT_RADIUS + PLAYER_HIT_RADIUS:
		return
	roll_hit_spent = true
	if leaf.try_parry():
		leaf.tell_parried(self)
	else:
		leaf.take_damage(stats.attack_damage, position)


# A rolling bug cannot be stopped this way; a parry makes it dizzy instead.
func stun(duration: float) -> void:
	if state != State.ROLLING:
		super(duration)


func on_parried() -> void:
	if state == State.ROLLING:
		_enter(State.DIZZY)


func net_fields() -> Array[StringName]:
	return super() + ([&"state", &"state_time", &"facing", &"roll_direction", &"roll_distance", &"roll_walls"] as Array[StringName])


func apply_net_state(at: Vector2, values: Array, interval: float) -> void:
	var walls_before := roll_walls
	super(at, values, interval)
	# Each wall lets the same roll hit again.
	if roll_walls != walls_before:
		roll_hit_spent = false


func _update_puppet(delta: float) -> void:
	state_time += delta
	if state == State.ROLLING:
		_roll_into_leaf()
	else:
		roll_hit_spent = false


# Distances along a direction to the arena edges on each axis. INF when moving away or no arena.
func _wall_distances(from: Vector2, direction: Vector2) -> Vector2:
	var distances := Vector2(INF, INF)
	if not arena.has_area():
		return distances
	if direction.x > 0.0:
		distances.x = (arena.end.x - from.x) / direction.x
	elif direction.x < 0.0:
		distances.x = (arena.position.x - from.x) / direction.x
	if direction.y > 0.0:
		distances.y = (arena.end.y - from.y) / direction.y
	elif direction.y < 0.0:
		distances.y = (arena.position.y - from.y) / direction.y
	return distances


# Chevron points, each with the direction it points: up to the first wall, then the bounce.
func _warning_chevrons() -> Array:
	var walls := _wall_distances(position, attack_aim_direction)
	var has_wall := minf(walls.x, walls.y) < INF
	var first_leg := minf(walls.x, walls.y) if has_wall else WARN_OPEN_LENGTH
	var bounce_length := WARN_BOUNCE_LENGTH if has_wall else 0.0
	var flip := Vector2(-1.0 if walls.x <= walls.y else 1.0, -1.0 if walls.y <= walls.x else 1.0)
	var legs := [[first_leg, attack_aim_direction], [bounce_length, attack_aim_direction * flip]]
	var chevrons: Array = []
	var start := position
	for leg in legs:
		var length: float = leg[0]
		var direction: Vector2 = leg[1]
		var count := int(length / WARN_CHEVRON_STEP)
		for index in range(1, count + 1):
			chevrons.append([start + direction * WARN_CHEVRON_STEP * index, direction])
		start += direction * length
	return chevrons


func _draw() -> void:
	var body_color := stats.body_color
	if hit_flash_timer > 0.0:
		body_color = stats.body_color.lerp(Color.WHITE, FLASH_SHARE)
	match state:
		State.CURLING:
			_draw_warning()
			_draw_curling(body_color)
		State.ROLLING:
			_draw_rolling(body_color)
		State.DIZZY:
			_draw_body(body_color, BugSprites.pill_bug, SPRITE_OFFSET)
			_draw_stars()
		_:
			_draw_body(body_color, BugSprites.pill_bug, SPRITE_OFFSET)
	_draw_health_bar()


func _draw_body(body_color: Color, sprite: PixelArt.Sprite, offset: Vector2) -> void:
	_draw_shadow(SHADOW_OFFSET, SHADOW_RADIUS)
	_draw_pixels(sprite, body_color, offset, SPRITE_PIXEL, facing.x < 0.0)


func _draw_warning() -> void:
	var colour := SAFE_COLOR if windup_progress < CURL_AIM_SHARE else DANGER_COLOR
	for chevron in _warning_chevrons():
		var point: Vector2 = chevron[0] - position
		var direction: Vector2 = chevron[1]
		var across := direction.orthogonal() * WARN_CHEVRON_SIZE
		var back := direction * WARN_CHEVRON_SIZE
		draw_line(point - back + across, point, colour, WARN_LINE_WIDTH)
		draw_line(point, point - back - across, colour, WARN_LINE_WIDTH)


func _draw_curling(body_color: Color) -> void:
	var shake := Vector2(sin(state_time * CURL_SHAKE_SPEED) * CURL_SHAKE_AMOUNT, 0.0)
	var sprite := BugSprites.pill_bug if windup_progress < CURL_SWAP_SHARE else BugSprites.pill_ball
	_draw_body(body_color, sprite, SPRITE_OFFSET + shake)


func _draw_rolling(body_color: Color) -> void:
	for index in range(DUST_COUNT):
		var fade := 1.0 - float(index + 1) / float(DUST_COUNT + 1)
		var colour := stats.body_color.lightened(DUST_LIGHTEN)
		colour.a = DUST_ALPHA * fade
		var dust := -roll_direction * DUST_SPACING * float(index + 1)
		draw_rect(Rect2(dust - Vector2.ONE * DUST_SIZE * 0.5, Vector2.ONE * DUST_SIZE), colour)
	_draw_shadow(SHADOW_OFFSET, SHADOW_RADIUS)
	draw_set_transform(SPRITE_OFFSET, roll_distance / ROLL_SPIN_DISTANCE, Vector2.ONE)
	_draw_pixels(BugSprites.pill_ball, body_color, Vector2.ZERO, SPRITE_PIXEL, false)
	draw_set_transform(Vector2.ZERO)


func _draw_stars() -> void:
	for index in range(STAR_COUNT):
		var angle := state_time * STAR_SPEED + float(index) * PI
		var center := Vector2(cos(angle) * STAR_ORBIT_X, STAR_HEIGHT + sin(angle) * STAR_ORBIT_Y)
		var points := PackedVector2Array([
			center + Vector2(0.0, -STAR_SIZE),
			center + Vector2(STAR_SIZE, 0.0),
			center + Vector2(0.0, STAR_SIZE),
			center + Vector2(-STAR_SIZE, 0.0),
		])
		draw_colored_polygon(points, SAFE_COLOR)
