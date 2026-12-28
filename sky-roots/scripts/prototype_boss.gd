extends PrototypeEnemy

## The Borer: final-floor boss. Each of its three attacks has its own answer. Sidestep the
## charge, and it is dazed if it hits a wall. Back away from the slam. Keep moving while it
## is underground, then hit it when it surfaces. Below half health it calls two woodlice,
## charges twice in a row and brings stones down with every slam.

enum State { EMERGING, HUNTING, WINDUP, CHARGING, DAZED, BURROWED, ERUPTING }

const ATTACKS := ["charge", "slam", "burrow"]
const EMERGE_DURATION := 0.9
const SLAM_RADIUS := 130.0
# From the middle of the room it stops short of the side walls, so a daze has to be baited.
const CHARGE_DISTANCE := 380.0
const CHARGE_SPEED := 620.0
const CHARGE_CONTACT_RADIUS := 48.0
# The charge follows the leaf for this share of its wind-up, then holds its line.
const CHARGE_AIM_LOCK := 0.5
const SECOND_CHARGE_WINDUP := 0.6
# A shorter run into a wall does not daze it.
const MIN_DAZE_RUN := 80.0
const DAZE_DURATION := 1.6
const TUNNEL_SPEED := 270.0
const TUNNEL_MIN_DURATION := 0.5
const TUNNEL_MAX_DURATION := 2.0
const ERUPT_WARNING := 0.65
const ERUPT_RADIUS := 78.0
const ERUPT_RECOVERY := 1.5
const STONE_COUNT := 3
const STONE_DAMAGE := 10
const STONE_RADIUS := 36.0
const STONE_WARNING := 0.8
const STONE_FALL_TIME := 0.25
const BODY_PIXEL := 2.6
const SAFE_COLOR := Color("#f6d875")
const DANGER_COLOR := Color("#f5735a")

const BORER_BODY: Array[String] = [
	"............................j...........",
	"..........LLLLLLll.........j............",
	".......LLLLLLLlllllll.....jj.........a..",
	".....LLLLLLddddddllllll....j.......aa...",
	"....LLLddddllllllddddmmm.LLhhh....a.....",
	"...LdddLlllllllllllmmdddLLhhhhh..a......",
	"..LdLLlldllllllllmmmmmmdLLhhhhhha.......",
	".LLLldddddddddddddddddddLhhhhhhha...jj..",
	".Ldddlllllllmmmmmmmmmmmdhhhhhhhhhhhjjjj.",
	".lllllllllmmmmmmmmmmmmddhhhhhhhhhhhh..jj",
	".lddddddddddddddddddddddhhhhhhhhhewh...j",
	".lllllmmmmmmmmmmmmmmmmddkkkkkhhhheehh...",
	".lllmmmmmmmmmmmmmmmmmmmdkkkkkhhhhhhhh...",
	".lmmmmmmmmmmmmmmmmmmmmmdkkkkkkkkkkkk...j",
	".mmmmmmmmmmmmmmmmmmmmmmdddddddkkkkkk..jj",
	"..dddddddddddddddddddddddddddddkkkkjjjj.",
	"....................................jj..",
]
const BORER_LEGS_A: Array[String] = [
	".......ff.......ff........ff............",
	".......ff.......ff........ff............",
	".......ff......ff.........ff............",
	"........ff....ff..........ff............",
	"........ff....ff...........ff...........",
	".......fff..fff...........fff...........",
]
const BORER_LEGS_B: Array[String] = [
	".......ff.......ff........ff............",
	".......ff.......ff........ff............",
	"......ff........ff.......ff.............",
	"......ff........ff......ff..............",
	".....ff..........ff.....ff..............",
	"...fff..........fff...fff...............",
]
const MOUND: Array[String] = [
	"........ll..........",
	".....llllmm.l.......",
	"...lllmmmmmmmm......",
	"..llmmmdmmmmdmm.l...",
	".lmmmdmmmmmmmmmmmm..",
	"mmmmmmmmdmmmmdmmmmm.",
	"dmdddmmddddmmddddmdd",
]

signal summon_requested(boss_position: Vector2)

static var borer_body := PixelArt.Sprite.new(BORER_BODY, _borer_palette)
static var borer_legs_a := PixelArt.Sprite.new(BORER_LEGS_A, _borer_palette)
static var borer_legs_b := PixelArt.Sprite.new(BORER_LEGS_B, _borer_palette)
static var mound := PixelArt.Sprite.new(MOUND, _mound_palette)

var state := State.EMERGING
var state_time := 0.0
var attack := "charge"
var next_attack := 0
var windup_length := 1.0
var charge_remaining := 0.0
var charge_hit := false
var charging_again := false
var summoned := false
# Each stone is {"position", "time"}. The time starts below zero to stagger them.
var stones: Array[Dictionary] = []


func _init() -> void:
	hit_radius = 38.0
	heavy = true


func _physics_process(delta: float) -> void:
	if puppet:
		_follow_host(delta)
		return
	if player == null:
		return
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	state_time += delta
	match state:
		State.EMERGING:
			if state_time >= EMERGE_DURATION:
				_enter(State.HUNTING)
		State.HUNTING:
			_hunt(delta)
		State.WINDUP:
			_wind_up(delta)
		State.CHARGING:
			_charge(delta)
		State.DAZED:
			if state_time >= DAZE_DURATION:
				_enter(State.HUNTING)
		State.BURROWED:
			_tunnel(delta)
		State.ERUPTING:
			if state_time >= ERUPT_WARNING:
				_erupt()
	_update_stones(delta)
	queue_redraw()


func take_damage(amount: int, _knockback := Vector2.ZERO, _interrupt := false) -> void:
	if untouchable:
		return
	# Too heavy to shove or interrupt.
	super.take_damage(amount)
	if not summoned and current_health > 0 and current_health * 2 <= stats.max_health:
		summoned = true
		_act(&"_play_sound", ["roar"])
		summon_requested.emit(position)


func _enter(next_state: State) -> void:
	state = next_state
	state_time = 0.0


func _hunt(delta: float) -> void:
	var to_player := player.player_position - position
	if attack_cooldown > 0.0:
		if to_player.length() > stats.attack_range:
			position = _inside_arena(position + to_player.normalized() * stats.movement_speed * delta)
		return
	attack = ATTACKS[next_attack]
	# A slam is no threat from afar, so it tunnels closer instead.
	if attack == "slam" and to_player.length() > SLAM_RADIUS * 1.6:
		attack = "burrow"
	next_attack = (ATTACKS.find(attack) + 1) % ATTACKS.size()
	_start_windup(stats.windup_duration)


func _start_windup(duration: float) -> void:
	windup_active = true
	windup_length = duration
	windup_timer = duration
	windup_progress = 0.0
	attack_cooldown = stats.attack_interval
	attack_aim_direction = _direction_to_player()
	_enter(State.WINDUP)


func _wind_up(delta: float) -> void:
	windup_timer = maxf(0.0, windup_timer - delta)
	windup_progress = 1.0 - windup_timer / windup_length
	if attack == "charge" and windup_progress < CHARGE_AIM_LOCK:
		attack_aim_direction = _direction_to_player()
	if windup_timer == 0.0:
		windup_active = false
		windup_progress = 0.0
		_perform_attack()


func _direction_to_player() -> Vector2:
	var direction := (player.player_position - position).normalized()
	return direction if direction != Vector2.ZERO else Vector2.RIGHT


func _perform_attack() -> void:
	match attack:
		"charge":
			charge_remaining = CHARGE_DISTANCE
			charge_hit = false
			_enter(State.CHARGING)
		"slam":
			_act(&"_slam", [position])
			if summoned:
				_drop_stones()
			_enter(State.HUNTING)
		"burrow":
			_act(&"_play_sound", ["dig"])
			untouchable = true
			_enter(State.BURROWED)


func _slam(at: Vector2) -> void:
	_play_sound("slam")
	leaf.shake(5.0)
	_hit_leaf_within(at, SLAM_RADIUS)


func _hit_leaf_within(at: Vector2, radius: float) -> void:
	if at.distance_to(leaf.player_position) <= radius + PLAYER_HIT_RADIUS:
		leaf.take_damage(stats.attack_damage, at)


func _charge(delta: float) -> void:
	var step := minf(CHARGE_SPEED * delta, charge_remaining)
	charge_remaining -= step
	var target := position + attack_aim_direction * step
	position = _inside_arena(target)
	_charge_into_leaf()
	# Brushing along a wall does not stop it; running into one does.
	var blocked := target - position
	if blocked != Vector2.ZERO and blocked.normalized().dot(attack_aim_direction) > 0.5:
		if CHARGE_DISTANCE - charge_remaining >= MIN_DAZE_RUN:
			_hit_wall()
			return
		charge_remaining = 0.0
	if charge_remaining > 0.0:
		return
	charging_again = summoned and not charging_again
	if charging_again:
		_start_windup(SECOND_CHARGE_WINDUP)
	else:
		_enter(State.HUNTING)


func _charge_into_leaf() -> void:
	if not charge_hit and position.distance_to(leaf.player_position) <= CHARGE_CONTACT_RADIUS:
		charge_hit = true
		if not leaf.try_parry():
			leaf.take_damage(stats.attack_damage, position)


func _hit_wall() -> void:
	charging_again = false
	attack_cooldown = maxf(attack_cooldown, DAZE_DURATION + 0.5)
	_act(&"_hit_ground")
	_enter(State.DAZED)


func _hit_ground() -> void:
	_play_sound("slam")
	leaf.shake(6.0)


func net_fields() -> Array[StringName]:
	return super() + ([&"state", &"state_time", &"attack", &"summoned"] as Array[StringName])


func _update_puppet(delta: float) -> void:
	state_time += delta
	if state == State.CHARGING:
		_charge_into_leaf()
	else:
		charge_hit = false
	_update_stones(delta)


func _tunnel(delta: float) -> void:
	var target := _inside_arena(player.player_position)
	position = position.move_toward(target, TUNNEL_SPEED * delta)
	var arrived := position == target and state_time >= TUNNEL_MIN_DURATION
	if arrived or state_time >= TUNNEL_MAX_DURATION:
		_enter(State.ERUPTING)


func _erupt() -> void:
	untouchable = false
	attack_cooldown = ERUPT_RECOVERY
	_act(&"_break_ground", [position])
	_enter(State.HUNTING)


func _break_ground(at: Vector2) -> void:
	_play_sound("slam")
	leaf.shake(5.0)
	_hit_leaf_within(at, ERUPT_RADIUS)


# One stone falls where the leaf stands and the rest land around it.
func _drop_stones() -> void:
	for index in range(STONE_COUNT):
		var offset := Vector2.ZERO
		if index > 0:
			offset = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(80.0, 150.0)
		_act(&"_drop_stone", [_inside_arena(player.player_position + offset), -0.15 * index])


func _drop_stone(at: Vector2, time: float) -> void:
	stones.append({"position": at, "time": time})


func _update_stones(delta: float) -> void:
	for index in range(stones.size() - 1, -1, -1):
		var stone := stones[index]
		stone["time"] += delta
		if stone["time"] < STONE_WARNING:
			continue
		stones.remove_at(index)
		_play_sound("hit")
		if leaf.player_position.distance_to(stone["position"]) <= STONE_RADIUS + PLAYER_HIT_RADIUS:
			leaf.take_damage(STONE_DAMAGE, stone["position"])


static func _borer_palette(body_color: Color) -> Dictionary:
	return {
		"L": body_color.lightened(0.42), "l": body_color.lightened(0.18), "m": body_color,
		"d": body_color.darkened(0.45), "h": body_color.lightened(0.08), "k": body_color.darkened(0.25),
		"e": Color("#14100c"), "w": Color("#ffd36b"), "j": Color("#e5c39c"),
		"a": body_color.lightened(0.3), "f": body_color.darkened(0.6),
	}


static func _mound_palette(body_color: Color) -> Dictionary:
	return {"l": body_color.lightened(0.2), "m": body_color, "d": body_color.darkened(0.35)}


func _draw() -> void:
	_draw_stone_shadows()
	match state:
		State.WINDUP:
			_draw_warning()
		State.ERUPTING:
			_draw_warning_circle(ERUPT_RADIUS, state_time / ERUPT_WARNING)
	var buried := 0.0
	match state:
		State.EMERGING:
			buried = 1.0 - state_time / EMERGE_DURATION
		State.BURROWED, State.ERUPTING:
			buried = 1.0
		State.WINDUP:
			if attack == "burrow":
				buried = windup_progress
	if buried < 1.0:
		_draw_borer(buried)
	if buried > 0.0:
		_draw_mound(buried)
	if state == State.DAZED:
		_draw_daze()
	_draw_stones()


func _draw_borer(buried: float) -> void:
	var facing := attack_aim_direction
	if state in [State.EMERGING, State.HUNTING] and player != null:
		facing = _direction_to_player()
	var body := stats.body_color
	if summoned:
		body = body.lerp(Color("#b3261e"), 0.35)
	if state == State.DAZED:
		body = body.darkened(0.2)
	if hit_flash_timer > 0.0:
		body = body.lerp(Color.WHITE, 0.65)
	var mirrored := facing.x < 0.0
	var lift := Vector2.ZERO
	var hop := Vector2.ZERO
	var walk := (position.x + position.y) * 0.12
	if windup_active and attack == "charge":
		# It pulls back and stamps before it runs.
		lift = -facing * 12.0 * windup_progress
		walk = state_time * 26.0
	elif windup_active and attack == "slam":
		# It hops up, legs and all, to come down hard.
		hop = Vector2(0.0, -26.0 * windup_progress)
	elif state == State.CHARGING:
		lift = Vector2(0.0, -absf(sin(state_time * 30.0)) * 3.0)
	_draw_shadow(Vector2(0.0, 26.0), 46.0 * (1.0 - buried))
	# Sinking into the ground squashes it towards its feet.
	draw_set_transform(Vector2(0.0, 26.0 * buried), 0.0, Vector2(1.0, 1.0 - buried))
	var legs := borer_legs_a if sin(walk) > 0.0 else borer_legs_b
	_draw_pixels(legs, body, hop + Vector2(0.0, 24.0), BODY_PIXEL, mirrored)
	_draw_pixels(borer_body, body, hop + lift, BODY_PIXEL, mirrored)
	draw_set_transform(Vector2.ZERO)


func _draw_mound(buried: float) -> void:
	var shiver := 0.0
	if state == State.ERUPTING:
		shiver = sin(state_time * 70.0) * 3.0
	elif state == State.BURROWED:
		shiver = sin(state_time * 24.0) * 2.0
	var pixel := 2.0 + 2.0 * buried
	_draw_pixels(mound, Color("#7a5a3c"), Vector2(shiver, 18.0), pixel, false)


func _draw_warning() -> void:
	match attack:
		"charge":
			var locked := windup_progress >= CHARGE_AIM_LOCK
			var color := DANGER_COLOR if locked else SAFE_COLOR
			var length := _lane_length()
			draw_set_transform(Vector2.ZERO, attack_aim_direction.angle())
			var lane := Rect2(0.0, -CHARGE_CONTACT_RADIUS, length, CHARGE_CONTACT_RADIUS * 2.0)
			draw_rect(lane, Color(color, 0.1 + windup_progress * 0.16))
			for side: float in [-1.0, 1.0]:
				draw_line(Vector2(0.0, CHARGE_CONTACT_RADIUS * side), Vector2(length, CHARGE_CONTACT_RADIUS * side), Color(color, 0.7), 2.0)
			for along in range(70, int(length), 60):
				var tip := Vector2(along + 14.0, 0.0)
				draw_polyline(PackedVector2Array([tip + Vector2(-14.0, -18.0), tip, tip + Vector2(-14.0, 18.0)]), Color(color, 0.7), 4.0)
			draw_set_transform(Vector2.ZERO)
		"slam":
			_draw_warning_circle(SLAM_RADIUS, windup_progress)


func _draw_warning_circle(radius: float, progress: float) -> void:
	draw_circle(Vector2.ZERO, radius, Color(DANGER_COLOR, 0.12 + progress * 0.18))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(DANGER_COLOR, 0.8), 2.0)
	draw_arc(Vector2.ZERO, radius * progress, 0.0, TAU, 48, SAFE_COLOR, 3.0)


# How far a charge along the current aim runs before a wall stops it.
func _lane_length() -> float:
	var length := CHARGE_DISTANCE
	if not arena.has_area():
		return length
	for axis in range(2):
		var heading := attack_aim_direction[axis]
		if absf(heading) > 0.001:
			var wall := arena.end[axis] if heading > 0.0 else arena.position[axis]
			length = minf(length, maxf(0.0, (wall - position[axis]) / heading))
	return length + CHARGE_CONTACT_RADIUS


func _draw_daze() -> void:
	for index in range(3):
		var angle := state_time * 5.0 + index * TAU / 3.0
		var star := Vector2(cos(angle) * 34.0, -44.0 + sin(angle) * 9.0)
		draw_rect(Rect2(star - Vector2(6.0, 2.0), Vector2(12.0, 4.0)), SAFE_COLOR)
		draw_rect(Rect2(star - Vector2(2.0, 6.0), Vector2(4.0, 12.0)), SAFE_COLOR)


func _draw_stone_shadows() -> void:
	for stone in stones:
		var progress := clampf(stone["time"] / STONE_WARNING, 0.0, 1.0)
		var center: Vector2 = stone["position"] - position
		draw_circle(center, STONE_RADIUS, Color(DANGER_COLOR, 0.1 + progress * 0.2))
		draw_arc(center, STONE_RADIUS, 0.0, TAU, 32, Color(DANGER_COLOR, 0.8), 2.0)
		draw_circle(center, STONE_RADIUS * 0.6 * progress, Color(0.0, 0.0, 0.0, 0.35))


func _draw_stones() -> void:
	for stone in stones:
		var fall_left: float = (STONE_WARNING - stone["time"]) / STONE_FALL_TIME
		if fall_left < 1.0:
			var center: Vector2 = stone["position"] - position - Vector2(0.0, 260.0 * maxf(0.0, fall_left))
			draw_rect(Rect2(center - Vector2(16.0, 14.0), Vector2(32.0, 28.0)), Color("#08110f"))
			draw_rect(Rect2(center - Vector2(14.0, 12.0), Vector2(28.0, 24.0)), Color("#6c7471"))
			draw_rect(Rect2(center - Vector2(14.0, 12.0), Vector2(20.0, 8.0)), Color("#949d98"))
