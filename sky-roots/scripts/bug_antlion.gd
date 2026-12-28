extends PrototypeEnemy

# A trap. Its pit pulls the leaf in, and it can only be hit after it snaps.
const BugSprites := preload("res://scripts/bug_sprites.gd")

enum State { BURIED, SNAPPING, EXPOSED, BURYING }

const ANTLION_HIT_RADIUS := 22.0
const ANTLION_PIXEL := 2.4
const PIT_RADIUS := 120.0
const PULL_SPEED := 95.0
const PULL_BASE_SPEED := 25.0
const SNAP_REACH := 46.0
const PIT_TIME_LIMIT := 1.3
const SNAP_RADIUS := 58.0
const EXPOSED_DURATION := 2.0
const BURY_DURATION := 0.5
const BURIED_SQUASH := 0.35
const SHAKE_SPEED := 60.0
const SHAKE_OFFSET := 2.0
const FLASH_AMOUNT := 0.65
const PIT_RING_COUNT := 5
const PIT_RING_SHRINK := 0.18
const PIT_EDGE_ALPHA := 0.25
const OUTER_SAND := Color("#5b4630")
const INNER_SAND := Color("#2a1e14")
const GRAIN_COUNT := 12
const GRAIN_SPEED := 0.12
const GRAIN_RADIUS := 1.5
const GRAIN_ALPHA := 0.6
const GRAIN_COLOR := Color("#d8b77a")
const WARN_FILL_ALPHA := 0.12
const WARN_FILL_GROW := 0.18
const WARN_RING_ALPHA := 0.8
const WARN_RING_WIDTH := 2.0
const WARN_PROGRESS_WIDTH := 3.0
const WARN_SEGMENTS := 48
const DANGER_COLOR := Color("#f5735a")
const SAFE_COLOR := Color("#f6d875")

var state := State.BURIED
var state_time := 0.0
var pit_time := 0.0
var clock := 0.0


func _init() -> void:
	hit_radius = ANTLION_HIT_RADIUS
	untouchable = true
	# The pit is floor, so the leaf and the other bugs are drawn over it.
	show_behind_parent = true


func _physics_process(delta: float) -> void:
	if puppet:
		_follow_host(delta)
		return
	if player == null or _stay_frozen(delta):
		return
	clock += delta
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	stagger_timer = maxf(0.0, stagger_timer - delta)
	state_time += delta
	match state:
		State.BURIED:
			_wait_in_pit(delta)
			_pull_leaf(delta)
		State.SNAPPING:
			if state_time >= stats.windup_duration:
				_snap()
		State.EXPOSED:
			if state_time >= EXPOSED_DURATION:
				_enter(State.BURYING)
		State.BURYING:
			if state_time >= BURY_DURATION:
				_enter(State.BURIED)
	queue_redraw()


func _enter(next_state: State) -> void:
	state = next_state
	state_time = 0.0
	untouchable = next_state == State.BURIED or next_state == State.SNAPPING
	if next_state == State.BURIED:
		pit_time = 0.0


func _wait_in_pit(delta: float) -> void:
	var distance := position.distance_to(player.player_position)
	if distance > PIT_RADIUS:
		pit_time = 0.0
		return
	pit_time += delta
	if distance <= SNAP_REACH or pit_time >= PIT_TIME_LIMIT:
		_enter(State.SNAPPING)


func _pull_leaf(delta: float) -> void:
	var to_centre: Vector2 = position - leaf.player_position
	var distance := to_centre.length()
	if state != State.BURIED or distance > PIT_RADIUS or leaf.dash_timer > 0.0 or leaf.fallen:
		return
	var speed := PULL_SPEED * (1.0 - distance / PIT_RADIUS) + PULL_BASE_SPEED
	leaf.player_position += to_centre.normalized() * minf(speed * delta, distance)


func _snap() -> void:
	_act(&"_close_jaws", [position])
	_enter(State.EXPOSED)


func _close_jaws(at: Vector2) -> void:
	_play_sound("slam")
	if at.distance_to(leaf.player_position) <= SNAP_RADIUS + PLAYER_HIT_RADIUS and not leaf.try_parry():
		leaf.take_damage(stats.attack_damage, at)


func net_fields() -> Array[StringName]:
	return super() + ([&"state", &"state_time"] as Array[StringName])


func _update_puppet(delta: float) -> void:
	clock += delta
	state_time += delta
	_pull_leaf(delta)


func _draw() -> void:
	_draw_pit()
	var squash := BURIED_SQUASH
	var shake := 0.0
	match state:
		State.SNAPPING:
			var progress := state_time / stats.windup_duration
			_draw_warning_circle(SNAP_RADIUS, progress)
			squash = lerpf(BURIED_SQUASH, 1.0, progress)
			shake = sin(clock * SHAKE_SPEED) * SHAKE_OFFSET
		State.EXPOSED:
			squash = 1.0
		State.BURYING:
			squash = lerpf(1.0, BURIED_SQUASH, state_time / BURY_DURATION)
	var color := stats.body_color
	if hit_flash_timer > 0.0:
		color = stats.body_color.lerp(Color.WHITE, FLASH_AMOUNT)
	draw_set_transform(Vector2(shake, 0.0), 0.0, Vector2(1.0, squash))
	_draw_pixels(BugSprites.antlion, color, Vector2.ZERO, ANTLION_PIXEL, false)
	draw_set_transform(Vector2.ZERO)
	# Hidden while buried, so the pit reads as a trap rather than a named bug.
	if not untouchable:
		_draw_health_bar()


# Concentric rings of sand, darkest in the centre, with grains sliding inward.
func _draw_pit() -> void:
	for ring in range(PIT_RING_COUNT):
		var fraction := float(ring) / float(PIT_RING_COUNT - 1)
		var sand := OUTER_SAND.lerp(INNER_SAND, fraction)
		sand.a = lerpf(PIT_EDGE_ALPHA, 1.0, fraction)
		draw_circle(Vector2.ZERO, PIT_RADIUS * (1.0 - ring * PIT_RING_SHRINK), sand)
	var grain := GRAIN_COLOR
	grain.a = GRAIN_ALPHA
	for index in range(GRAIN_COUNT):
		var position_along := fposmod(float(index) / GRAIN_COUNT - clock * GRAIN_SPEED, 1.0)
		var angle := TAU * index / GRAIN_COUNT
		draw_circle(Vector2.RIGHT.rotated(angle) * PIT_RADIUS * position_along, GRAIN_RADIUS, grain)


func _draw_warning_circle(radius: float, progress: float) -> void:
	draw_circle(Vector2.ZERO, radius, Color(DANGER_COLOR, WARN_FILL_ALPHA + progress * WARN_FILL_GROW))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, WARN_SEGMENTS, Color(DANGER_COLOR, WARN_RING_ALPHA), WARN_RING_WIDTH)
	draw_arc(Vector2.ZERO, radius * progress, 0.0, TAU, WARN_SEGMENTS, SAFE_COLOR, WARN_PROGRESS_WIDTH)
