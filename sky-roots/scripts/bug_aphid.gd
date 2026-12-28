extends PrototypeEnemy

# Hides at the back and heals the other bugs, so the leaf has to chase it.
const BugSprites := preload("res://scripts/bug_sprites.gd")

enum State { ROAMING, HEALING }

const FLEE_RANGE := 250.0
const FAR_RANGE := 330.0
const DRIFT_SPEED_SCALE := 0.35
const BLOCKED_FRACTION := 0.5
const FACE_EPSILON := 0.01
const HEAL_AMOUNT := 12
const HEAL_PLUS_TIME := 0.4
const HEAL_DOT_COUNT := 6
const HEAL_DOT_SPEED := 0.8
const HEAL_DOT_SIZE := 3.0
const HEAL_DOT_HALF := 1.5
const HONEY_COLOR := Color("#f2d16b")
const PLUS_COLOR := Color("#a7db88")
const PLUS_HEIGHT := -50.0
const PLUS_ARM := 4.0
const PLUS_WIDTH := 2.0
const APHID_PIXEL := 2.0
const APHID_SHADOW_HEIGHT := 8.0
const APHID_SHADOW_RADIUS := 9.0
const FLASH_AMOUNT := 0.65
const TREMBLE_SPEED := 30.0
const TREMBLE_OFFSET := 1.5

var state := State.ROAMING
var heal_target: PrototypeEnemy
var show_plus_timer := 0.0
var facing_x := 1.0
var clock := 0.0


func _physics_process(delta: float) -> void:
	if puppet:
		_follow_host(delta)
		return
	if player == null or _stay_frozen(delta):
		return
	clock += delta
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	show_plus_timer = maxf(0.0, show_plus_timer - delta)
	position = _inside_arena(position + knockback_velocity * delta)
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, KNOCKBACK_FRICTION * delta)
	if stagger_timer > 0.0:
		stagger_timer = maxf(0.0, stagger_timer - delta)
	elif state == State.HEALING:
		_heal(delta)
	else:
		_roam(delta)
	queue_redraw()


func _roam(delta: float) -> void:
	if _is_alone():
		return
	if attack_cooldown <= 0.0 and _try_start_heal():
		return
	var to_leaf: Vector2 = player.player_position - position
	var distance := to_leaf.length()
	if distance < FLEE_RANGE:
		_flee(delta)
	elif distance > FAR_RANGE:
		var drift := to_leaf.normalized() * stats.movement_speed * DRIFT_SPEED_SCALE * delta
		_move_to(_inside_arena(position + drift))


func _flee(delta: float) -> void:
	var step := stats.movement_speed * delta
	var threat: Vector2 = player.player_position
	var away := (position - threat).normalized()
	var wanted := _inside_arena(position + away * step)
	if wanted.distance_to(position) < step * BLOCKED_FRACTION:
		# Against a wall: slide along it, towards the side that gets farther from the leaf.
		var tangent := away.orthogonal()
		var left := _inside_arena(position + tangent * step)
		var right := _inside_arena(position - tangent * step)
		wanted = left if left.distance_squared_to(threat) >= right.distance_squared_to(threat) else right
	_move_to(wanted)


func _move_to(target: Vector2) -> void:
	_face(target.x - position.x)
	position = target


func _face(step_x: float) -> void:
	if absf(step_x) > FACE_EPSILON:
		facing_x = signf(step_x)


# Starts a heal on the most hurt bug in range. Returns false when there is none.
func _try_start_heal() -> bool:
	var target: PrototypeEnemy = _pick_heal_target()
	if target == null:
		attack_cooldown = stats.attack_interval
		return false
	heal_target = target
	state = State.HEALING
	windup_active = true
	windup_timer = stats.windup_duration
	windup_progress = 0.0
	attack_cooldown = stats.attack_interval
	return true


func _pick_heal_target() -> PrototypeEnemy:
	var best: PrototypeEnemy = null
	var best_share := INF
	for child in leaf.get_children():
		var bug := child as PrototypeEnemy
		if bug == null or bug == self or not _is_live(bug) or bug.heavy:
			continue
		if bug.base_stats.behavior == base_stats.behavior:
			continue
		if bug.current_health >= bug.stats.max_health:
			continue
		if position.distance_to(bug.position) > stats.attack_range:
			continue
		var share := float(bug.current_health) / bug.stats.max_health
		if share < best_share:
			best = bug
			best_share = share
	return best


func _heal(delta: float) -> void:
	if not windup_active or not _is_live(heal_target):
		_end_heal(false)
		return
	_face(heal_target.position.x - position.x)
	windup_timer = maxf(0.0, windup_timer - delta)
	windup_progress = 1.0 - windup_timer / stats.windup_duration
	if windup_timer == 0.0:
		heal_target.current_health = mini(
			heal_target.stats.max_health, heal_target.current_health + HEAL_AMOUNT
		)
		_end_heal(true)


# A finisher or a dead target ends the heal early, with the full cooldown.
func _end_heal(healed: bool) -> void:
	windup_active = false
	windup_progress = 0.0
	state = State.ROAMING
	attack_cooldown = stats.attack_interval
	if healed:
		show_plus_timer = HEAL_PLUS_TIME


# Untyped, because the bug it was healing may already have been freed.
func _is_live(bug: Variant) -> bool:
	if not is_instance_valid(bug):
		return false
	var enemy := bug as PrototypeEnemy
	return enemy != null and not enemy.is_queued_for_deletion() and enemy.current_health > 0


func net_state() -> Array:
	var healed := heal_target.net_id if state == State.HEALING and _is_live(heal_target) else 0
	return super() + [state, facing_x, show_plus_timer, healed]


func apply_net_state(at: Vector2, values: Array, interval: float) -> void:
	if values.size() < 4:
		return
	var own := values.slice(-4)
	super(at, values.slice(0, -4), interval)
	state = own[0]
	facing_x = own[1]
	show_plus_timer = own[2]
	heal_target = null
	for child in leaf.get_children():
		var bug := child as PrototypeEnemy
		if bug != null and own[3] != 0 and bug.net_id == own[3]:
			heal_target = bug


func _update_puppet(delta: float) -> void:
	clock += delta


func _is_alone() -> bool:
	for child in leaf.get_children():
		var bug := child as PrototypeEnemy
		if bug != null and bug != self and not bug.is_queued_for_deletion():
			return false
	return true


func _draw() -> void:
	var tremble := Vector2.ZERO
	if _is_alone():
		tremble.x = sin(clock * TREMBLE_SPEED) * TREMBLE_OFFSET
	_draw_shadow(Vector2(0.0, APHID_SHADOW_HEIGHT), APHID_SHADOW_RADIUS)
	if state == State.HEALING and _is_live(heal_target):
		_draw_heal_line()
	var color := stats.body_color
	if hit_flash_timer > 0.0:
		color = stats.body_color.lerp(Color.WHITE, FLASH_AMOUNT)
	_draw_pixels(BugSprites.aphid, color, tremble, APHID_PIXEL, facing_x < 0.0)
	if _is_live(heal_target) and (state == State.HEALING or show_plus_timer > 0.0):
		_draw_plus(heal_target.position - position)
	_draw_health_bar()


# Honey squares slide from the aphid towards the bug it is healing.
func _draw_heal_line() -> void:
	var to_target: Vector2 = heal_target.position - position
	var square := Vector2.ONE * HEAL_DOT_SIZE
	for index in range(HEAL_DOT_COUNT):
		var fraction := fposmod(float(index) / HEAL_DOT_COUNT + clock * HEAL_DOT_SPEED, 1.0)
		draw_rect(Rect2(to_target * fraction - Vector2.ONE * HEAL_DOT_HALF, square), HONEY_COLOR)


func _draw_plus(target_offset: Vector2) -> void:
	var center := target_offset + Vector2(0.0, PLUS_HEIGHT)
	draw_line(center - Vector2(PLUS_ARM, 0.0), center + Vector2(PLUS_ARM, 0.0), PLUS_COLOR, PLUS_WIDTH)
	draw_line(center - Vector2(0.0, PLUS_ARM), center + Vector2(0.0, PLUS_ARM), PLUS_COLOR, PLUS_WIDTH)
