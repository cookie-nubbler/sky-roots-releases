extends PrototypeEnemy

## The Centipede: boss of the third floor. Its armoured body follows the path of its head
## and only the head and the tail can be hurt. Sidestep the lunge, then strike the head
## while it recovers. Standing behind the tail invites a lash. At half health it sheds
## the back of its body, crawls faster and lunges twice in a row.

enum State { EMERGING, CRAWLING, WINDUP, LUNGING, RECOVERING }

const BugSprites := preload("res://scripts/bug_sprites.gd")
const EMERGE_DURATION := 1.0
const FULL_LENGTH := 14
const SHED_LENGTH := 8
const SPACING := 21.0
const TURN_SPEED := 2.6
# It winds from side to side instead of crawling straight at the leaf.
const WEAVE_ANGLE := 0.75
const WEAVE_SPEED := 2.4
const SHED_SPEED_BONUS := 1.3
const BODY_DAMAGE := 8
const BODY_RADIUS := 11.0
const LUNGE_DISTANCE := 270.0
const LUNGE_SPEED := 580.0
const LUNGE_RADIUS := 24.0
# The lunge follows the leaf for this share of its wind-up, then holds its line.
const LUNGE_AIM_LOCK := 0.55
const SECOND_LUNGE_WINDUP := 0.45
const LASH_REACH := 105.0
const LASH_RADIUS := 78.0
const RECOVERY := 1.0
const SHED_FADE := 1.4
const BODY_PIXEL := 2.3
const SAFE_COLOR := Color("#f6d875")
const DANGER_COLOR := Color("#f5735a")

var state := State.EMERGING
var state_time := 0.0
var attack := "lunge"
var windup_length := 1.0
var heading := Vector2.RIGHT
# Room positions from the head to the tail.
var segments: Array[Vector2] = []
var crawl_time := 0.0
var lunge_remaining := 0.0
var lunge_hit := false
var lunging_again := false
var has_shed := false
# Pieces of its back half that are crumbling away.
var shed_pieces: Array[Vector2] = []
var shed_time := 0.0


func _init() -> void:
	hit_radius = 22.0
	heavy = true


func _ready() -> void:
	super()
	# It climbs out of the ground coiled up.
	for index in range(FULL_LENGTH):
		segments.append(position + Vector2.RIGHT.rotated(index * 0.75) * index * 5.0)


func _physics_process(delta: float) -> void:
	if puppet:
		_follow_host(delta)
		return
	if player == null:
		return
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	shed_time += delta
	state_time += delta
	match state:
		State.EMERGING:
			if state_time >= EMERGE_DURATION:
				_enter(State.CRAWLING)
		State.CRAWLING:
			_crawl(delta)
		State.WINDUP:
			_wind_up(delta)
		State.LUNGING:
			_lunge(delta)
		State.RECOVERING:
			if state_time >= RECOVERY:
				_enter(State.CRAWLING)
	_pull_body()
	if state in [State.CRAWLING, State.LUNGING]:
		_touch_leaf()
	queue_redraw()


func hit_spots() -> Array[Vector2]:
	return [segments[0], segments[-1]]


func take_damage(amount: int, _knockback := Vector2.ZERO, _interrupt := false) -> void:
	# Too long to shove or interrupt.
	super.take_damage(amount)
	if not has_shed and current_health > 0 and current_health * 2 <= stats.max_health:
		has_shed = true
		shed_time = 0.0
		shed_pieces = segments.slice(SHED_LENGTH)
		segments.resize(SHED_LENGTH)
		_act(&"_play_sound", ["roar"])
		if state == State.WINDUP and attack == "lash":
			# The tail has moved, so a lash already under way would land without warning.
			windup_active = false
			windup_progress = 0.0
			attack_cooldown = SHED_FADE
			_enter(State.CRAWLING)


func _enter(next_state: State) -> void:
	state = next_state
	state_time = 0.0


func _direction_to_player() -> Vector2:
	var direction := (player.player_position - position).normalized()
	return direction if direction != Vector2.ZERO else heading


func _crawl(delta: float) -> void:
	crawl_time += delta
	var wanted := _direction_to_player().rotated(sin(crawl_time * WEAVE_SPEED) * WEAVE_ANGLE)
	var turn := TURN_SPEED * delta
	heading = heading.rotated(clampf(heading.angle_to(wanted), -turn, turn))
	var speed := stats.movement_speed * (SHED_SPEED_BONUS if has_shed else 1.0)
	var target := position + heading * speed * delta
	position = _inside_arena(target)
	if position != target:
		# Turn back into the room rather than push along the wall.
		heading = heading.rotated(clampf(heading.angle_to(_direction_to_player()), -turn, turn) * 2.0)
	if attack_cooldown > 0.0:
		return
	var to_tail := player.player_position.distance_to(segments[-1])
	var to_head := player.player_position.distance_to(position)
	if to_tail < LASH_REACH and to_tail < to_head:
		attack = "lash"
		_start_windup(stats.windup_duration)
	elif to_head <= stats.attack_range:
		attack = "lunge"
		lunging_again = false
		_start_windup(stats.windup_duration)


func _start_windup(duration: float) -> void:
	windup_active = true
	windup_length = duration
	windup_timer = duration
	windup_progress = 0.0
	attack_cooldown = stats.attack_interval
	_enter(State.WINDUP)


func _wind_up(delta: float) -> void:
	windup_timer = maxf(0.0, windup_timer - delta)
	windup_progress = 1.0 - windup_timer / windup_length
	if attack == "lunge" and windup_progress < LUNGE_AIM_LOCK:
		heading = _direction_to_player()
	if windup_timer == 0.0:
		windup_active = false
		windup_progress = 0.0
		_perform_attack()


func _perform_attack() -> void:
	if attack == "lunge":
		lunge_remaining = LUNGE_DISTANCE
		lunge_hit = false
		_act(&"_play_sound", ["dash"])
		_enter(State.LUNGING)
		return
	_act(&"_lash", [segments[-1]])
	_enter(State.CRAWLING)


func _lash(at: Vector2) -> void:
	_play_sound("slam")
	leaf.shake(3.0)
	if leaf.player_position.distance_to(at) <= LASH_RADIUS + PLAYER_HIT_RADIUS:
		if not leaf.try_parry():
			leaf.take_damage(stats.attack_damage, at)


func _lunge(delta: float) -> void:
	var step := minf(LUNGE_SPEED * delta, lunge_remaining)
	lunge_remaining -= step
	position = _inside_arena(position + heading * step)
	_lunge_into_leaf()
	if lunge_remaining > 0.0:
		return
	if has_shed and not lunging_again:
		lunging_again = true
		_start_windup(SECOND_LUNGE_WINDUP)
	else:
		_enter(State.RECOVERING)


func _lunge_into_leaf() -> void:
	if not lunge_hit and position.distance_to(leaf.player_position) <= LUNGE_RADIUS + PLAYER_HIT_RADIUS:
		lunge_hit = true
		if not leaf.try_parry():
			leaf.take_damage(stats.attack_damage, position)


func net_fields() -> Array[StringName]:
	return super() + ([
		&"state", &"state_time", &"attack", &"heading", &"has_shed", &"shed_time", &"shed_pieces", &"segments",
	] as Array[StringName])


func _update_puppet(delta: float) -> void:
	state_time += delta
	shed_time += delta
	# Between snapshots the body follows the gliding head.
	_pull_body()
	if state == State.LUNGING:
		_lunge_into_leaf()
	else:
		lunge_hit = false
	if state in [State.CRAWLING, State.LUNGING]:
		_touch_leaf()


# Each segment is dragged by the one in front, so the body follows the head's path.
func _pull_body() -> void:
	segments[0] = position
	for index in range(1, segments.size()):
		var offset := segments[index] - segments[index - 1]
		if offset.length() > SPACING:
			segments[index] = segments[index - 1] + offset.normalized() * SPACING


func _touch_leaf() -> void:
	for index in range(1, segments.size()):
		if segments[index].distance_to(leaf.player_position) <= BODY_RADIUS + PLAYER_HIT_RADIUS:
			leaf.take_damage(BODY_DAMAGE, segments[index])
			return


func _draw() -> void:
	if state == State.WINDUP:
		_draw_warning()
	_draw_shed_pieces()
	# The head and the tail are bright; the armour that no sword gets through is dull.
	var bright := stats.body_color
	if has_shed:
		bright = bright.lerp(Color("#d8321f"), 0.4)
	var armour := bright.lerp(Color("#3d3438"), 0.55)
	if hit_flash_timer > 0.0:
		bright = bright.lerp(Color.WHITE, 0.65)
	var shown := segments.size()
	if state == State.EMERGING:
		# A partner's copy may count a little past the end before the host says so.
		shown = mini(shown, ceili(shown * state_time / EMERGE_DURATION))
	for index in range(shown):
		_draw_shadow(segments[index] - position + Vector2(0.0, 7.0), 13.0)
	for index in range(shown - 1, -1, -1):
		var at := segments[index] - position
		if index == 0:
			_draw_head(at, bright)
			continue
		var angle := (segments[index - 1] - segments[index]).angle()
		if index == segments.size() - 1:
			if state == State.WINDUP and attack == "lash":
				angle += sin(state_time * 34.0) * 0.5 * windup_progress
			_draw_part(BugSprites.centipede_tail, bright, at, angle, BODY_PIXEL)
		else:
			# Legs ripple down the body while it crawls.
			var ripple := sin(crawl_time * 14.0 - index * 1.1) * 0.12
			_draw_part(BugSprites.centipede_segment, armour, at, angle + ripple, BODY_PIXEL)


func _draw_head(at: Vector2, color: Color) -> void:
	var pull := Vector2.ZERO
	if state == State.WINDUP and attack == "lunge":
		pull = -heading * 12.0 * windup_progress
	elif state == State.RECOVERING:
		pull = Vector2(0.0, sin(state_time * 9.0) * 1.5)
	_draw_part(BugSprites.centipede_head, color, at + pull, heading.angle(), BODY_PIXEL * 1.15)
	if state == State.RECOVERING:
		for index in range(2):
			var turn := state_time * 5.0 + index * PI
			var star := at + Vector2(cos(turn) * 20.0, -30.0 + sin(turn) * 6.0)
			draw_rect(Rect2(star - Vector2(4.0, 1.5), Vector2(8.0, 3.0)), SAFE_COLOR)
			draw_rect(Rect2(star - Vector2(1.5, 4.0), Vector2(3.0, 8.0)), SAFE_COLOR)


func _draw_part(sprite: RefCounted, color: Color, at: Vector2, angle: float, pixel: float) -> void:
	draw_set_transform(at, angle)
	_draw_pixels(sprite, color, Vector2.ZERO, pixel, false)
	draw_set_transform(Vector2.ZERO)


func _draw_warning() -> void:
	if attack == "lash":
		var center := segments[-1] - position
		draw_circle(center, LASH_RADIUS, Color(DANGER_COLOR, 0.12 + windup_progress * 0.18))
		draw_arc(center, LASH_RADIUS, 0.0, TAU, 40, Color(DANGER_COLOR, 0.8), 2.0)
		draw_arc(center, LASH_RADIUS * windup_progress, 0.0, TAU, 40, SAFE_COLOR, 3.0)
		return
	var color := DANGER_COLOR if windup_progress >= LUNGE_AIM_LOCK else SAFE_COLOR
	var length := position.distance_to(_inside_arena(position + heading * LUNGE_DISTANCE)) + LUNGE_RADIUS
	draw_set_transform(Vector2.ZERO, heading.angle())
	draw_rect(Rect2(0.0, -LUNGE_RADIUS, length, LUNGE_RADIUS * 2.0), Color(color, 0.1 + windup_progress * 0.18))
	for side: float in [-1.0, 1.0]:
		draw_line(Vector2(0.0, LUNGE_RADIUS * side), Vector2(length, LUNGE_RADIUS * side), Color(color, 0.7), 2.0)
	draw_set_transform(Vector2.ZERO)


func _draw_shed_pieces() -> void:
	if shed_time >= SHED_FADE:
		return
	var alpha := 1.0 - shed_time / SHED_FADE
	for index in range(shed_pieces.size()):
		var corner := shed_pieces[index] - position - BugSprites.centipede_segment.size * BODY_PIXEL * 0.5
		var drift := Vector2.RIGHT.rotated(index * 2.4) * shed_time * 14.0
		BugSprites.centipede_segment.draw_colours(self, Color("#5a4a44"), corner + drift, BODY_PIXEL, false, alpha)
