class_name TopDownPlayer
extends Node2D

signal damaged
# Something this leaf did that its partner's screen should show too. See partner_leaf.gd.
signal acted(action: StringName, args: Array)

var meta_leaf_shield := false
var meta_parry_projectiles := false
var shield_ready := true
var meta_revive := false
var revive_used := false
var meta_floor_heal := 0.0
var meta_health_bonus := 0.0
var meta_dash_charges := 0
var meta_slow_resistance := 0.0
# Share of health that winning a fight heals when the leaf is almost beaten.
var meta_low_health_heal := 0.0
var meta_perfect_guard := false
# Damage per bug beaten since the leaf was last hurt.
var meta_unbroken := 0.0
# How much longer a finisher stuns a bug whose wind-up it interrupts.
var meta_clean_cut := 0.0
# Extra damage on the hit after dashing through an attack.
var meta_close_call := 0.0
var meta_dash_ends_slow := false

const CombatSfx := preload("res://scripts/combat_sfx.gd")
const PixelArt := preload("res://scripts/pixel_art.gd")
const FamilyCombat := preload("res://scripts/family_combat.gd")
const TreeCombat := preload("res://scripts/tree_combat.gd")
const TreeTypes := preload("res://scripts/tree_types.gd")
const Weapons := preload("res://scripts/weapons.gd")
const WeaponArt := preload("res://scripts/weapon_art.gd")
const LeafSprites := preload("res://scripts/leaf_sprites.gd")
const GameSettings := preload("res://scripts/game_settings.gd")

const LAST_MOVED_MOUSE_LEAN := 0.35  # radians (about 20 degrees) toward the pointer while moving
const DASH_SPEED := 720.0
const DASH_DURATION := 0.16
const DASH_COOLDOWN := 1.15
const DASH_INVULNERABILITY := 0.22
const HIT_INVULNERABILITY := 0.6
const PERFECT_GUARD_WINDOW := 0.15
const PERFECT_GUARD_RADIUS := 110.0
const PERFECT_GUARD_STUN := 0.8
const UNBROKEN_MAX_KILLS := 10
const LOW_HEALTH_SHARE := 0.3
const PLAYER_KNOCKBACK := 320.0
const KNOCKBACK_FRICTION := 2000.0
const ENEMY_KNOCKBACK := 300.0
const HIT_STOP_DURATION := 0.045
const FINISHER_HIT_STOP_DURATION := 0.08
const HIT_STOP_TIME_SCALE := 0.05
const SHAKE_DURATION := 0.12

const PLAYER_RADIUS := 16.0
const LEAF_PIXEL := 2.0
const SWOOSH_SAMPLES := 7
# The sword must turn at least this far in one tick to stir the air.
const SWOOSH_MIN_TURN := 0.08
# Each streak: distance in from the blade tip, size, opacity.
const SWOOSH_STREAKS: Array[Vector3] = [
	Vector3(0.0, 6.0, 0.95), Vector3(7.0, 4.0, 0.7), Vector3(14.0, 4.0, 0.45), Vector3(21.0, 2.0, 0.3)
]
const DUMMY_RADIUS := 24.0
const ENEMY_HIT_RADIUS := 18.0
const MAX_MOVEMENT_SPEED_MULTIPLIER := 1.6
const SWORD_ROTATION_SPEED := 22.0
const SWORD_RECOVERY_ROTATION_FACTOR := 1.25
const SWORD_MOUSE_OFFSET := -0.95  # resting angle to the side of the aim
const SECONDARY_GUARD_DURATION := 0.3
const SECONDARY_GUARD_COOLDOWN := 1.2
const SECONDARY_GUARD_RADIUS := 30.0
const GUARD_POSE_DISTANCE := 26.0  # how far in front of the leaf the blade is held
const SWORD_MIDDLE := 32.0  # halfway between the grip and the blade tip
const SECONDARY_ATTACK_RADIUS := 110.0
const CRITICAL_HIT_CHANCE := 0.1
const CRITICAL_DAMAGE_MULTIPLIER := 1.75
# The stats that Deep Roots adds to. Matches RootSystemPrototype.CORE_STAT_NAMES.
const CORE_STAT_NAMES := ["DAMAGE", "MOVEMENT", "ATTACK SPEED", "HEALTH"]
# EVASION: each point is one dodge in a shuffled bag of DODGE_BAG_SIZE hits.
const DODGE_BAG_SIZE := 20
const MAX_DODGE_POINTS := 4
# MOMENTUM: attack damage gain per point while the leaf is moving, capped.
const MOMENTUM_PER_POINT := 0.04
const MOMENTUM_CAP := 0.2
const MOVEMENT_DAMAGE_DIVISOR := 3.0
const ALL_STATS_SKILL_BONUS := 0.5
const ROOT_SKILL_IDS := [
	"root_whip",
	"critical_bloom",
	"swift_thorn",
	"deep_roots",
	"mycorrhizal_bridge",
	"second_wind",
	"dew_drop",
	"light_step",
	"long_stem"
]
const LIGHT_STEP_COOLDOWN_MULTIPLIER := 0.9
const LONG_STEM_REACH_MULTIPLIER := 1.06
const GUARD_POSE_RAISE_TIME := 0.075
const GUARD_POSE_HOLD_TIME := 0.15
const GUARD_POSE_LOWER_TIME := 0.075
const POST_ATTACK_TURN_ANGLE := 0.12
const POST_ATTACK_TURN_TIME := 0.12
const COMBO_WINDOW := 0.75
const COMBO_PAUSE := 0.15
const COMBO_BUFFERED_PAUSE := 0.03
const SWING_WINDUP := 0.07
const SWING_DURATION := 0.17
const SWING_RECOVERY := 0.3
const SWING_OVERSHOOT := 0.15
const SWING_OVERSHOOT_TIME := 0.07
const SWING_SETTLE_TIME := 0.08
const DUMMY_RESPAWN_TIME := 1.2
const GRID_SPACING := 48
const ROOT_STAT_GAIN_PER_POINT := 0.1
# Damage grows more slowly than the other stats to keep the leaf from snowballing.
const DAMAGE_GAIN_PER_POINT := 0.05
# The Cherry Blossom's own zone. Adds to Critical Bloom's chance.
const BLOSSOM_PER_POINT := 0.05
const BLOSSOM_CAP := 0.25
# How quickly a soft weapon catches up with its own swing.
const WEAPON_BEND_RATE := 16.0
const WEAPON_TIP_PULL := 520.0
const WEAPON_TIP_DRAG := 9.0
const WHIP_COCK := 2.6
const WHIP_ROLL := 6.0
const WHIP_ROLL_TIME := 0.13
const WHIP_UNROLL_TIME := 0.3
const WEAPON_OPEN_TIME := 0.07
const WEAPON_LIFT_HEIGHT := 24.0
const FINISHER_FLOURISH_TIME := 0.42
const WEAPON_BEND_FULL_TURN := 9.0  # radians a second

enum AttackAimMode { MOUSE, LAST_MOVED, TANK_CONTROLS }

# The upper body bobs while the feet stay planted, so they are separate sprites.
@export var base_stats: PlayerStats
@export var attack_aim_mode: AttackAimMode = AttackAimMode.MOUSE

@onready var camera: Camera2D = $Camera2D

var stats: PlayerStats
var player_position := Vector2.ZERO
var player_velocity := Vector2.ZERO
var movement_target_velocity := Vector2.ZERO
var player_facing_direction := Vector2.RIGHT
var last_moved_direction := Vector2.RIGHT
var player_is_moving := false
# Visual only: how far through its walk cycle the leaf is.
var leaf_step := 0.0
# Visual only: recent sword angles during a slash, oldest first.
var swoosh_angles: Array[float] = []
var dummy_position := Vector2.ZERO
var dummy_health := 100
var dummy_respawn_timer := 0.0
var current_health := 0
var attack_cooldown := 0.0
var slow_timer := 0.0
var slow_multiplier := 1.0
var hit_flash_timer := 0.0
var swing_direction := Vector2.RIGHT
var sword_swing_angle := 0.0
var sword_facing_angle := SWORD_MOUSE_OFFSET
var post_attack_turn_tween: Tween
var swing_active := false
var swing_animating := false
var sword_returning_to_aim := false
# The chosen character. See tree_types.gd and weapons.gd.
var tree: Dictionary = TreeTypes.tree(TreeTypes.DEFAULT_TREE)
var weapon: Dictionary = Weapons.weapon(tree["weapon"])
var tree_combat: Node2D
# How far the weapon trails behind its turn, from -1 to 1.
var weapon_bend := 0.0
# The end of a whip follows the bend on a loose spring, so it flops past and back.
var weapon_tip := 0.0
var weapon_tip_speed := 0.0
# How far the end of a whip is rolled up, in radians. Positive is clockwise.
var whip_curl := 0.0
var whip_curl_tween: Tween
# 1 for a finisher or an ability: a fan is open and a lance is held by its end.
var weapon_open := 0.0
# 1 while a heavy weapon is held straight up over the leaf's head.
var weapon_lift := 0.0
var flourish_timer := 0.0
var flourish_length := 1.0
var flourish_turns := 0.0
# Runs from below 0 (drawn back) to 1 (fully out) and back to 0 during a swing.
var swing_reach := 0.0
var last_weapon_angle := 0.0
# 0 idle, 1 while the combo can go on, 2 from the finisher until the weapon is back.
var combo_stage := 0
# Which swing of the weapon the combo has reached.
var combo_step := 0
var combo_window_timer := 0.0
var combo_pause_timer := 0.0
var combo_requested := false
var secondary_guard_timer := 0.0
var secondary_cooldown_timer := 0.0
var guard_pose_progress := 0.0
var guard_pose_angle := 0.0
var dash_timer := 0.0
var dash_cooldown_timer := 0.0  # time until the next charge returns
var max_dash_charges := 1
var dash_charges := 1
# Set when a click was used by the interface, until the button is released.
var attack_blocked := false
var dash_direction := Vector2.RIGHT
var invulnerable_timer := 0.0
# Runs only while a dash is what keeps the leaf safe.
var dash_safe_timer := 0.0
# Set by dashing through an attack and spent by the next weapon hit.
var close_call_ready := false
var unbroken_kills := 0
var hurt_this_fight := false
var knockback_velocity := Vector2.ZERO
var shake_timer := 0.0
var shake_strength := 0.0
var hit_stop_id := 0
# Off in co-op, where slowing one game down would pull the two apart.
var hit_stop_allowed := true
# Out of the fight until the partner clears the room. Only happens in co-op.
var fallen := false
# The tween of the swing or recovery being shown.
var swing_tween: Tween
# Changed only from the debug tab of the pause menu.
var game_speed := 1.0
var debug_invincible := false
var sfx: Node
var family_combat: Node2D
var combat_rng := RandomNumberGenerator.new()
var unlocked_root_skills: Array[String] = []
var meta_parry_unlocked := false
var base_root_stat_totals := {
	"DAMAGE": 0.0,
	"MOVEMENT": 0.0,
	"ATTACK SPEED": 0.0,
	"HEALTH": 0.0,
	"EVASION": 0.0,
	"MOMENTUM": 0.0
}
var root_stat_totals := {
	"DAMAGE": 0.0,
	"MOVEMENT": 0.0,
	"ATTACK SPEED": 0.0,
	"HEALTH": 0.0,
	"EVASION": 0.0,
	"MOMENTUM": 0.0
}
var meta_parry_duration_bonus := 0.0
# Dodge bag. Draws not yet used in the current cycle sit at the back.
var dodge_bag: Array[bool] = []
var dodge_points := 0
var dodge_cycle_draws := 0
var dodge_cycle_dodges := 0


func _ready() -> void:
	var saved_aim_mode: int = GameSettings.value("aim_mode")
	if AttackAimMode.values().has(saved_aim_mode):
		attack_aim_mode = saved_aim_mode
	stats = base_stats.duplicate(true) as PlayerStats
	current_health = stats.max_health
	var viewport_size := get_viewport_rect().size
	player_position = viewport_size * 0.5
	dummy_position = Vector2(viewport_size.x * 0.7, viewport_size.y * 0.5)
	camera.position = player_position
	sword_facing_angle = SWORD_MOUSE_OFFSET
	combat_rng.randomize()
	sfx = CombatSfx.new()
	add_child(sfx)
	family_combat = FamilyCombat.new()
	family_combat.player = self
	# Above the bugs, and below the HUD.
	family_combat.z_index = 1
	add_child(family_combat)
	add_child(family_combat.ground)
	tree_combat = TreeCombat.new()
	tree_combat.player = self
	tree_combat.tree = tree
	tree_combat.z_index = 1
	add_child(tree_combat)


func _exit_tree() -> void:
	if hit_stop_id > 0 or game_speed != 1.0:
		Engine.time_scale = 1.0


func _physics_process(delta: float) -> void:
	var movement_input := Vector2(
		float(Input.is_action_pressed("move_right")) - float(Input.is_action_pressed("move_left")),
		float(Input.is_action_pressed("move_down")) - float(Input.is_action_pressed("move_up"))
	)
	var movement := movement_input.normalized()
	player_is_moving = movement_input != Vector2.ZERO
	if attack_aim_mode == AttackAimMode.TANK_CONTROLS:
		var turn_input := float(Input.is_action_pressed("move_right")) - float(Input.is_action_pressed("move_left"))
		player_facing_direction = player_facing_direction.rotated(turn_input * 3.2 * delta)
		var drive_input := float(Input.is_action_pressed("move_up")) - float(Input.is_action_pressed("move_down"))
		movement = player_facing_direction * drive_input
	elif movement != Vector2.ZERO:
		player_facing_direction = movement
		last_moved_direction = movement

	slow_timer = maxf(0.0, slow_timer - delta)
	hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	secondary_guard_timer = maxf(0.0, secondary_guard_timer - delta)
	secondary_cooldown_timer = maxf(0.0, secondary_cooldown_timer - delta)
	if slow_timer == 0.0:
		slow_multiplier = 1.0
	movement_target_velocity = movement * stats.movement_speed * slow_multiplier
	if swing_animating:
		movement_target_velocity *= float(weapon.get("swing_speed", 1.0))
	if movement == Vector2.ZERO:
		player_velocity = player_velocity.move_toward(Vector2.ZERO, stats.movement_friction * delta)
	else:
		player_velocity = player_velocity.move_toward(
			movement_target_velocity,
			stats.movement_acceleration * delta
		)
	invulnerable_timer = maxf(0.0, invulnerable_timer - delta)
	dash_safe_timer = maxf(0.0, dash_safe_timer - delta)
	_recharge_dash(delta)
	if dash_timer > 0.0:
		var dash_step := minf(delta, dash_timer)
		dash_timer -= dash_step
		var dash_from := player_position
		player_position += dash_direction * DASH_SPEED * dash_step
		tree_combat.on_dash_moved(dash_from, player_position)
		player_velocity = dash_direction * stats.movement_speed
	else:
		player_position += (player_velocity + knockback_velocity) * delta
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, KNOCKBACK_FRICTION * delta)
	var speed := player_velocity.length()
	if speed > 20.0:
		leaf_step += speed * delta * 0.05
	else:
		leaf_step = 0.0
	camera.position = player_position
	shake_timer = maxf(0.0, shake_timer - delta)
	camera.offset = (
		Vector2(combat_rng.randf_range(-1.0, 1.0), combat_rng.randf_range(-1.0, 1.0)) * shake_strength
		if shake_timer > 0.0
		else Vector2.ZERO
	)

	if swing_active:
		_aim_between_swings(delta)
		sword_facing_angle = swing_direction.angle() + sword_swing_angle
	else:
		var target_direction := _get_attack_direction()
		var target_angle := target_direction.angle() + _rest_angle()
		var angle_delta := wrapf(target_angle - sword_facing_angle, -PI, PI)
		var rotation_speed := SWORD_ROTATION_SPEED
		if sword_returning_to_aim:
			rotation_speed /= SWORD_RECOVERY_ROTATION_FACTOR
		sword_facing_angle += clampf(
			angle_delta,
			-rotation_speed * delta,
			rotation_speed * delta
		)
		if absf(angle_delta) <= rotation_speed * delta:
			sword_facing_angle = target_angle
			sword_returning_to_aim = false

	_update_swoosh()
	_update_weapon_bend(delta)
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	var mouse_held := Input.is_action_pressed("attack")
	attack_blocked = attack_blocked and mouse_held
	var holding_attack := mouse_held and not attack_blocked
	if combo_stage == 1:
		if combo_window_timer > 0.0:
			combo_window_timer = maxf(0.0, combo_window_timer - delta)
		if combo_pause_timer > 0.0:
			combo_pause_timer = maxf(0.0, combo_pause_timer - delta)
		if (
			not swing_animating
			and attack_cooldown == 0.0
			and combo_pause_timer == 0.0
			and (combo_requested or holding_attack)
		):
			_start_combo_swing(false)
		elif combo_window_timer == 0.0 and not combo_requested and not holding_attack and not swing_animating:
			_begin_recovery()
	elif combo_stage == 0 and holding_attack and attack_cooldown == 0.0:
		_start_combo_swing(true)

	if dummy_health <= 0:
		dummy_respawn_timer -= delta
		if dummy_respawn_timer <= 0.0:
			dummy_health = 100

	queue_redraw()


# In the pause between combo swings the weapon turns with the aim. A bow always does.
func _aim_between_swings(delta: float) -> void:
	if (combo_stage != 1 or swing_animating) and not weapon.get("ranged", false):
		return
	var turn := wrapf(_get_attack_direction().angle() - swing_direction.angle(), -PI, PI)
	var step := SWORD_ROTATION_SPEED * delta
	swing_direction = swing_direction.rotated(clampf(turn, -step, step))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("dash"):
		try_dash()
		return
	if event.is_action_pressed("ability"):
		tree_combat.try_ability()
		return
	if event.is_action_pressed("parry"):
		if secondary_cooldown_timer == 0.0:
			_start_secondary_guard()
		return
	if not event.is_action_pressed("attack"):
		return
	if combo_stage == 0 and attack_cooldown == 0.0:
		_start_combo_swing(true)
	elif combo_stage == 1 and (swing_active or combo_window_timer > 0.0):
		combo_requested = true
		if not swing_animating:
			combo_pause_timer = 0.0


func get_aim() -> Vector2:
	return _get_attack_direction()


# The walls around the leaf. An empty rect means there are none.
func room_bounds() -> Rect2:
	return Rect2()


# Where the weapon is held between swings, beside the aim.
func _rest_angle() -> float:
	return weapon.get("rest", SWORD_MOUSE_OFFSET)


func _get_attack_direction() -> Vector2:
	match attack_aim_mode:
		AttackAimMode.LAST_MOVED:
			var mouse_aim := _get_mouse_aim_direction()
			if not player_is_moving:
				return mouse_aim
			# While moving, keep the last moved direction but lean slightly toward the pointer.
			var lean := clampf(
				wrapf(mouse_aim.angle() - last_moved_direction.angle(), -PI, PI),
				-LAST_MOVED_MOUSE_LEAN,
				LAST_MOVED_MOUSE_LEAN
			)
			return last_moved_direction.rotated(lean)
		AttackAimMode.TANK_CONTROLS:
			return player_facing_direction
		_:
			return _get_mouse_aim_direction()


func _get_mouse_aim_direction() -> Vector2:
	var mouse_direction := get_global_mouse_position() - player_position
	return mouse_direction.normalized() if mouse_direction.length_squared() > 0.0 else Vector2.RIGHT


func _start_secondary_guard() -> void:
	if not meta_parry_unlocked:
		return
	secondary_guard_timer = SECONDARY_GUARD_DURATION + meta_parry_duration_bonus
	secondary_cooldown_timer = SECONDARY_GUARD_COOLDOWN
	guard_pose_angle = _get_attack_direction().angle()
	if unlocked_root_skills.has("root_whip"):
		_hit_secondary_targets()

	_show_guard()
	acted.emit(&"guard", [guard_pose_angle])


func _show_guard() -> void:
	var guard_tween := create_tween()
	var raise := guard_tween.tween_property(
		self, "guard_pose_progress", 1.0, GUARD_POSE_RAISE_TIME
	)
	raise.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	guard_tween.tween_interval(GUARD_POSE_HOLD_TIME)
	var lower := guard_tween.tween_property(
		self, "guard_pose_progress", 0.0, GUARD_POSE_LOWER_TIME
	)
	lower.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func take_damage(amount: int, source_position := Vector2.INF) -> bool:
	if debug_invincible or is_invulnerable():
		notice_close_call(source_position)
		return false
	if _draw_dodge():
		queue_redraw()
		return false
	if tree_combat.block_hit():
		invulnerable_timer = HIT_INVULNERABILITY
		play_sound("parry")
		return false
	if meta_leaf_shield and shield_ready:
		shield_ready = false
		invulnerable_timer = HIT_INVULNERABILITY
		queue_redraw()
		return false
	current_health = maxi(0, current_health - tree_combat.soften(amount))
	hurt_this_fight = true
	unbroken_kills = 0
	if current_health == 0 and meta_revive and not revive_used:
		revive_used = true
		current_health = ceili(stats.max_health / 2.0)
	hit_flash_timer = 0.16
	invulnerable_timer = HIT_INVULNERABILITY
	if source_position != Vector2.INF:
		knockback_velocity = (player_position - source_position).normalized() * PLAYER_KNOCKBACK
	play_sound("hurt")
	shake(5.0)
	acted.emit(&"hurt", [])
	# Not on a lethal hit: a waking health bud must not revive the leaf.
	if current_health > 0:
		damaged.emit()
	queue_redraw()
	return true


# Close Call: an attack that would have landed passed through a dashing leaf. Puddles on the
# ground name no source and do not count.
func notice_close_call(source_position: Vector2) -> void:
	if fallen or meta_close_call <= 0.0 or dash_safe_timer <= 0.0 or source_position == Vector2.INF:
		return
	if not close_call_ready:
		close_call_ready = true
		play_sound("parry")
		queue_redraw()


# Unbroken: every bug beaten without being hurt adds a little damage.
func count_unbroken_kill() -> void:
	if not fallen and meta_unbroken > 0.0:
		unbroken_kills = mini(unbroken_kills + 1, UNBROKEN_MAX_KILLS)


# Last Drops: winning a fight heals a leaf that is almost beaten.
func heal_if_low() -> void:
	if meta_low_health_heal > 0.0 and current_health < stats.max_health * LOW_HEALTH_SHARE:
		heal(meta_low_health_heal)


func heal(fraction: float) -> void:
	current_health = mini(stats.max_health, current_health + ceili(stats.max_health * fraction))
	queue_redraw()


func gain_health(amount: int) -> void:
	current_health = mini(stats.max_health, current_health + amount)
	queue_redraw()


# Heals the leaf closest to a spot, which in a shared run may be a friend's.
func heal_nearest(_spot: Vector2, amount: int) -> void:
	gain_health(amount)


func is_invulnerable() -> bool:
	return fallen or invulnerable_timer > 0.0


func _set_dodge_points(points: int) -> void:
	var clamped := clampi(points, 0, MAX_DODGE_POINTS)
	if clamped == dodge_points:
		return
	dodge_points = clamped
	_rebuild_dodge_bag()


# Only the undrawn part of the cycle is rebuilt, and dodges already used this cycle
# count against the new size. Cutting and replanting therefore cannot reset the bag.
func _rebuild_dodge_bag() -> void:
	var remaining := DODGE_BAG_SIZE - dodge_cycle_draws
	var dodges_left := clampi(dodge_points - dodge_cycle_dodges, 0, remaining)
	dodge_bag.clear()
	for draw_index in range(remaining):
		dodge_bag.append(draw_index < dodges_left)
	for index in range(dodge_bag.size() - 1, 0, -1):
		var other := combat_rng.randi_range(0, index)
		var held := dodge_bag[index]
		dodge_bag[index] = dodge_bag[other]
		dodge_bag[other] = held


# Draws one outcome without replacement. Refills and reshuffles when the bag runs out.
func _draw_dodge() -> bool:
	if dodge_points <= 0:
		return false
	if dodge_bag.is_empty():
		dodge_cycle_draws = 0
		dodge_cycle_dodges = 0
		_rebuild_dodge_bag()
	var dodged: bool = dodge_bag.pop_back()
	dodge_cycle_draws += 1
	if dodged:
		dodge_cycle_dodges += 1
	return dodged


func get_dodge_bag_state() -> Dictionary:
	return {
		"points": dodge_points,
		"remaining": dodge_bag.size(),
		"cycle_draws": dodge_cycle_draws,
		"cycle_dodges": dodge_cycle_dodges
	}


func try_dash() -> bool:
	if dash_charges <= 0 or dash_timer > 0.0:
		return false
	var direction := movement_target_velocity.normalized()
	if direction == Vector2.ZERO:
		direction = _get_attack_direction()
	dash_direction = direction
	dash_timer = DASH_DURATION
	tree_combat.on_dash_started()
	family_combat.on_dash_started()
	dash_charges -= 1
	if dash_cooldown_timer == 0.0:
		dash_cooldown_timer = _dash_cooldown()
	invulnerable_timer = maxf(invulnerable_timer, DASH_INVULNERABILITY)
	dash_safe_timer = DASH_INVULNERABILITY
	if meta_dash_ends_slow:
		slow_timer = 0.0
		slow_multiplier = 1.0
	knockback_velocity = Vector2.ZERO
	play_sound("dash")
	acted.emit(&"dash", [dash_direction, dash_timer])
	queue_redraw()
	return true


# A longer dash that does not use a charge.
func charge(direction: Vector2, duration: float) -> void:
	dash_direction = direction
	dash_timer = duration
	invulnerable_timer = maxf(invulnerable_timer, duration + DASH_INVULNERABILITY - DASH_DURATION)
	knockback_velocity = Vector2.ZERO
	play_sound("dash")


func _dash_cooldown() -> float:
	if unlocked_root_skills.has("light_step"):
		return DASH_COOLDOWN * LIGHT_STEP_COOLDOWN_MULTIPLIER
	return DASH_COOLDOWN


# Charges return one at a time.
func _recharge_dash(delta: float) -> void:
	if dash_charges >= max_dash_charges:
		return
	dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - delta)
	if dash_cooldown_timer == 0.0:
		dash_charges += 1
		if dash_charges < max_dash_charges:
			dash_cooldown_timer = _dash_cooldown()


# Quickstep and Second Wind both add charges. Losing one trims charges, never refills them.
func _update_max_dash_charges() -> void:
	var new_max_dash_charges := 1 + meta_dash_charges
	if unlocked_root_skills.has("second_wind"):
		new_max_dash_charges += 1
	dash_charges = clampi(dash_charges + new_max_dash_charges - max_dash_charges, 0, new_max_dash_charges)
	max_dash_charges = new_max_dash_charges


func reset_combat_motion() -> void:
	family_combat.clear_effects()
	tree_combat.clear_effects()
	dash_timer = 0.0
	dash_cooldown_timer = 0.0
	dash_charges = max_dash_charges
	invulnerable_timer = 0.0
	dash_safe_timer = 0.0
	close_call_ready = false
	knockback_velocity = Vector2.ZERO


func try_parry(projectile := false) -> bool:
	if fallen or not meta_parry_unlocked or secondary_guard_timer <= 0.0:
		return false
	if projectile and not meta_parry_projectiles:
		return false
	var guarded_for := SECONDARY_GUARD_DURATION + meta_parry_duration_bonus - secondary_guard_timer
	secondary_guard_timer = 0.0
	play_sound("parry")
	if meta_perfect_guard and guarded_for <= PERFECT_GUARD_WINDOW:
		_reward_perfect_guard()
	queue_redraw()
	return true


# Perfect Guard: a parry made at the last moment stuns bugs close by and returns a dash.
func _reward_perfect_guard() -> void:
	dash_charges = mini(dash_charges + 1, max_dash_charges)
	if dash_charges == max_dash_charges:
		dash_cooldown_timer = 0.0
	tree_combat.show_stun(player_position, PERFECT_GUARD_RADIUS)
	for child in bug_room().get_children():
		var bug := child as PrototypeEnemy
		if bug == null or bug.is_queued_for_deletion():
			continue
		if bug.nearest_hit_spot(player_position).distance_to(player_position) <= PERFECT_GUARD_RADIUS + bug.hit_radius:
			stun(bug, PERFECT_GUARD_STUN)


func play_sound(sound_name: String) -> void:
	if sfx != null:
		sfx.play(sound_name)


func shake(strength: float) -> void:
	shake_strength = strength * float(GameSettings.value("shake"))
	shake_timer = SHAKE_DURATION


func set_game_speed(speed: float) -> void:
	game_speed = speed
	Engine.time_scale = speed


func _hit_stop(duration: float) -> void:
	if not hit_stop_allowed or not GameSettings.value("hit_pause"):
		return
	hit_stop_id += 1
	var this_stop := hit_stop_id
	Engine.time_scale = HIT_STOP_TIME_SCALE * game_speed
	# Runs on real time so the slowdown cannot stretch its own timer.
	get_tree().create_timer(duration, true, false, true).timeout.connect(
		func() -> void:
			if this_stop == hit_stop_id:
				Engine.time_scale = game_speed
	)


# Where the leaf will be if it keeps steering the same way. Matches stepping the movement
# at 60 ticks a second, worked out directly because enemies ask for it many times a tick.
func predict_movement_position(time: float) -> Vector2:
	const STEP := 1.0 / 60.0
	var time_remaining := maxf(0.0, time)
	var rate := (
		stats.movement_friction
		if movement_target_velocity == Vector2.ZERO
		else stats.movement_acceleration
	)
	var whole_steps := floori(time_remaining / STEP)
	var last_step := time_remaining - whole_steps * STEP
	var gap := movement_target_velocity - player_velocity
	# Full steps spent still changing speed; after these the target speed is reached.
	var ramp_steps := mini(whole_steps, floori(gap.length() / (rate * STEP)))
	var change := gap.normalized() * rate * STEP
	var predicted_position := player_position + (
		player_velocity * ramp_steps + change * (ramp_steps * (ramp_steps + 1) * 0.5)
	) * STEP
	predicted_position += movement_target_velocity * (whole_steps - ramp_steps) * STEP
	if last_step > 0.0:
		var velocity := player_velocity + change * ramp_steps
		if whole_steps > ramp_steps:
			velocity = movement_target_velocity
		predicted_position += velocity.move_toward(movement_target_velocity, rate * last_step) * last_step
	return predicted_position


func apply_slow(multiplier: float, duration: float) -> void:
	var resisted_multiplier := 1.0 - (1.0 - multiplier) * (1.0 - meta_slow_resistance)
	slow_multiplier = minf(slow_multiplier, resisted_multiplier)
	slow_timer = maxf(slow_timer, duration)
	queue_redraw()


# Turns the leaf into the given tree's character. Meant for the start of a run.
func apply_tree(tree_id: String) -> void:
	tree = TreeTypes.tree(tree_id)
	weapon = Weapons.weapon(tree["weapon"])
	base_stats = tree["base_stats"]
	tree_combat.set_tree(tree)
	_refresh_stats_from_roots()


func apply_root_stat_totals(totals: Dictionary) -> void:
	base_root_stat_totals = totals.duplicate(true)
	_refresh_stats_from_roots()


func apply_root_families(counts: Dictionary) -> void:
	family_combat.set_counts(counts)


func apply_unlocked_root_skills(skill_ids: Array) -> void:
	var validated_ids: Array[String] = []
	for skill_id in skill_ids:
		if typeof(skill_id) != TYPE_STRING or not ROOT_SKILL_IDS.has(skill_id):
			push_error("Received an invalid root skill ID: %s." % str(skill_id))
			return
		if not validated_ids.has(skill_id):
			validated_ids.append(skill_id)
	unlocked_root_skills = validated_ids
	_update_max_dash_charges()
	_refresh_stats_from_roots()


func apply_meta_combat_effects(effects: Dictionary) -> void:
	var supplied_parry_unlocked: Variant = effects.get("parry_unlocked", false)
	var supplied_parry_bonus: Variant = effects.get("parry_duration_bonus", 0.0)
	if (
		typeof(supplied_parry_unlocked) != TYPE_BOOL
		or
		typeof(supplied_parry_bonus) not in [TYPE_INT, TYPE_FLOAT]
		or float(supplied_parry_bonus) < 0.0
	):
		push_error("Received invalid permanent combat upgrade effects.")
		return
	meta_leaf_shield = effects.get("leaf_shield", false)
	meta_parry_projectiles = effects.get("parry_projectiles", false)
	meta_dash_charges = int(effects.get("dash_charges", 0))
	meta_slow_resistance = float(effects.get("slow_resistance", 0.0))
	_update_max_dash_charges()
	meta_revive = effects.get("revive", false)
	meta_floor_heal = effects.get("floor_heal", 0.0)
	meta_health_bonus = effects.get("health_bonus", 0.0)
	meta_low_health_heal = effects.get("low_health_heal", 0.0)
	meta_perfect_guard = effects.get("perfect_guard", false)
	meta_unbroken = effects.get("unbroken", 0.0)
	meta_clean_cut = effects.get("clean_cut", 0.0)
	meta_close_call = effects.get("close_call", 0.0)
	meta_dash_ends_slow = effects.get("dash_ends_slow", false)
	meta_parry_unlocked = supplied_parry_unlocked
	meta_parry_duration_bonus = float(supplied_parry_bonus)
	if not meta_parry_unlocked:
		secondary_guard_timer = 0.0
		guard_pose_progress = 0.0
	_refresh_stats_from_roots()


func _refresh_stats_from_roots() -> void:
	root_stat_totals = base_root_stat_totals.duplicate(true)
	if unlocked_root_skills.has("deep_roots"):
		for stat_name in CORE_STAT_NAMES:
			root_stat_totals[stat_name] += ALL_STATS_SKILL_BONUS
	_set_dodge_points(floori(float(root_stat_totals.get("EVASION", 0.0))))

	var previous_max_health := stats.max_health
	var movement_multiplier := 1.0 + float(root_stat_totals["MOVEMENT"]) * ROOT_STAT_GAIN_PER_POINT
	var attack_speed_multiplier := (
		1.0 + float(root_stat_totals["ATTACK SPEED"]) * ROOT_STAT_GAIN_PER_POINT
	)
	var health_multiplier := 1.0 + float(root_stat_totals["HEALTH"]) * ROOT_STAT_GAIN_PER_POINT

	stats.attack_damage = roundi(
		float(base_stats.attack_damage)
		* (1.0 + float(root_stat_totals["DAMAGE"]) * DAMAGE_GAIN_PER_POINT)
	)
	stats.attack_cooldown = base_stats.attack_cooldown / attack_speed_multiplier
	stats.movement_speed = base_stats.movement_speed * movement_multiplier
	stats.movement_acceleration = base_stats.movement_acceleration * movement_multiplier
	stats.movement_friction = base_stats.movement_friction * movement_multiplier
	stats.max_health = roundi(
		float(base_stats.max_health) * health_multiplier * (1.0 + meta_health_bonus)
	)
	if stats.max_health > previous_max_health:
		current_health = mini(
			stats.max_health,
			current_health + stats.max_health - previous_max_health
		)
	elif stats.max_health < previous_max_health and current_health > 0:
		# Losing max health costs the same amount, so cutting and replanting cannot heal.
		current_health = clampi(current_health - (previous_max_health - stats.max_health), 1, stats.max_health)
	queue_redraw()


func get_attack_damage() -> int:
	var damage := stats.attack_damage
	if unlocked_root_skills.has("swift_thorn"):
		damage += floori(float(root_stat_totals["MOVEMENT"]) / MOVEMENT_DAMAGE_DIVISOR)
	if player_is_moving:
		damage = roundi(float(damage) * (1.0 + _momentum_bonus()))
	return roundi(damage * tree_combat.attack_multiplier() * (1.0 + meta_unbroken * unbroken_kills))


func _momentum_bonus() -> float:
	return minf(float(root_stat_totals.get("MOMENTUM", 0.0)) * MOMENTUM_PER_POINT, MOMENTUM_CAP)


func roll_attack_damage() -> int:
	return _damage_for_roll(get_attack_damage(), combat_rng.randf())


func _damage_for_roll(base_damage: int, roll: float) -> int:
	if roll < _critical_chance():
		return roundi(float(base_damage) * CRITICAL_DAMAGE_MULTIPLIER)
	return base_damage


func _critical_chance() -> float:
	var chance := minf(float(root_stat_totals.get("BLOSSOM", 0.0)) * BLOSSOM_PER_POINT, BLOSSOM_CAP)
	if unlocked_root_skills.has("critical_bloom"):
		chance += CRITICAL_HIT_CHANCE
	return chance


# The swing being made. The finisher is always the weapon's last one.
func _current_swing() -> Dictionary:
	var swings: Array = weapon["swings"]
	return swings[-1] if combo_stage == 2 else swings[mini(combo_step, swings.size() - 2)]


func _start_combo_swing(is_first_strike: bool) -> void:
	_stop_post_attack_turn()
	# Each swing takes the current aim, then holds it until the swing is over.
	swing_direction = _get_attack_direction()
	player_velocity += swing_direction * float(weapon["lunge"])
	player_velocity = player_velocity.limit_length(stats.movement_speed * MAX_MOVEMENT_SPEED_MULTIPLIER)
	# Quick weapons shorten the whole swing, so attack speed helps every weapon alike.
	var tempo: float = weapon["tempo"]
	attack_cooldown = stats.attack_cooldown * tempo
	swing_active = true
	swing_animating = true

	var swings: Array = weapon["swings"]
	combo_step = 0 if is_first_strike else mini(combo_step + 1, swings.size() - 1)
	var finisher := combo_step == swings.size() - 1
	combo_stage = 2 if finisher else 1
	flourish_timer = 0.0
	if finisher:
		start_flourish(FINISHER_FLOURISH_TIME, 1.0)
	var start_angle: float = swings[combo_step]["from"]
	var end_angle: float = swings[combo_step]["to"]
	combo_window_timer = 0.0
	combo_pause_timer = 0.0
	combo_requested = false
	play_sound("swing")
	# A longer wind-up shortens the slash, so the hit always lands at the same moment.
	var windup_time: float = swings[combo_step].get("windup", SWING_WINDUP)
	var slash_time := SWING_WINDUP + SWING_DURATION - windup_time
	var overhead: bool = swings[combo_step].get("overhead", false)
	if swing_tween != null:
		swing_tween.kill()
	if weapon.get("curls", false):
		_curl_whip(signf(end_angle - start_angle), windup_time * tempo, slash_time * tempo)
	var attack_tween := create_tween()
	swing_tween = attack_tween
	var windup := attack_tween.tween_property(self, "sword_swing_angle", start_angle, windup_time * tempo)
	windup.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	attack_tween.parallel().tween_property(self, "swing_reach", -0.3, windup_time * tempo)
	if overhead:
		var lift := attack_tween.parallel().tween_property(self, "weapon_lift", 1.0, windup_time * tempo * 0.7)
		lift.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var slash := attack_tween.tween_property(self, "sword_swing_angle", end_angle, slash_time * tempo)
	slash.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	attack_tween.parallel().tween_property(self, "swing_reach", 1.0, slash_time * tempo)
	if overhead:
		var drop := attack_tween.parallel().tween_property(self, "weapon_lift", 0.0, slash_time * tempo)
		drop.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	attack_tween.tween_callback(_hit_targets)
	if not finisher:
		var overshoot := SWING_OVERSHOOT * signf(end_angle - start_angle)
		var overslash := attack_tween.tween_property(
			self, "sword_swing_angle", end_angle + overshoot, SWING_OVERSHOOT_TIME * tempo
		)
		overslash.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		attack_tween.parallel().tween_property(self, "swing_reach", 0.0, SWING_OVERSHOOT_TIME * tempo)
		var settle := attack_tween.tween_property(
			self, "sword_swing_angle", end_angle, SWING_SETTLE_TIME * tempo
		)
		settle.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		attack_tween.tween_callback(_finish_down_swing)
	else:
		attack_tween.tween_callback(_begin_recovery)
	acted.emit(&"swing", [swing_direction, combo_step])


# Shows the weapon off for a moment: a fan opens and spins, a lance slides out to its full length.
func start_flourish(duration: float, turns: float) -> void:
	flourish_timer = duration
	flourish_length = duration
	flourish_turns = turns


# The end of the whip cocks back further than the rest, straightens as the hit lands, then
# flicks on ahead until it rolls up, and falls loose again.
func _curl_whip(side: float, windup_time: float, slash_time: float) -> void:
	if whip_curl_tween != null:
		whip_curl_tween.kill()
	whip_curl_tween = create_tween()
	whip_curl_tween.tween_property(self, "whip_curl", -side * WHIP_COCK, windup_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	whip_curl_tween.tween_property(self, "whip_curl", 0.0, slash_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	whip_curl_tween.tween_property(self, "whip_curl", side * WHIP_ROLL, WHIP_ROLL_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	whip_curl_tween.tween_property(self, "whip_curl", 0.0, WHIP_UNROLL_TIME) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN_OUT)


func _weapon_angle() -> float:
	if not swing_active:
		return sword_facing_angle
	return lerp_angle(swing_direction.angle() + sword_swing_angle, -PI * 0.5, weapon_lift)


func _hit_targets() -> void:
	if fallen:
		return
	var swing := _current_swing()
	var finisher := combo_stage == 2
	if swing.has("shot"):
		# The shot starts on the leaf and does all the hitting, so bugs close by are not hit twice.
		tree_combat.throw_shot(swing, swing_direction, finisher)
		swing_reach = 0.0
	elif swing.has("slam"):
		tree_combat.slam(swing, swing_direction, finisher)
	elif _hit_with_swing(swing, finisher):
		_feel_hit(finisher)
		tree_combat.on_swing_landed()
	if swing.has("ring"):
		tree_combat.ring(swing["ring"]["radius"], swing["ring"]["stun"])
	family_combat.on_swing_finished(finisher)


func _hit_with_swing(swing: Dictionary, finisher: bool) -> bool:
	var hit_any_target := false
	var to_dummy := dummy_position - player_position
	if (
		dummy_health > 0
		and to_dummy.length() <= _sword_hit_reach() + DUMMY_RADIUS
		and to_dummy.normalized().dot(swing_direction) >= float(weapon["arc_dot"])
	):
		dummy_health = maxi(0, dummy_health - roundi(roll_attack_damage() * float(swing["damage"])))
		hit_any_target = true
		if dummy_health == 0:
			dummy_respawn_timer = DUMMY_RESPAWN_TIME
	for child in get_children():
		if child is PrototypeEnemy and not child.is_queued_for_deletion() and not child.untouchable:
			for spot in child.hit_spots():
				var to_enemy: Vector2 = spot - player_position
				if not _is_enemy_in_sword_hit_area(to_enemy, child.hit_radius):
					continue
				_strike(child, swing, finisher, to_enemy.normalized(), _tip_multiplier(to_enemy.length()))
				hit_any_target = true
				break
	return hit_any_target


# A weapon hit that lands away from the weapon, such as a thrown one.
func strike(enemy: PrototypeEnemy, swing: Dictionary, finisher: bool, push: Vector2) -> void:
	_strike(enemy, swing, finisher, push, 1.0)
	_feel_hit(finisher)


func _strike(
	enemy: PrototypeEnemy, swing: Dictionary, finisher: bool, push: Vector2, multiplier: float
) -> void:
	multiplier *= family_combat.damage_multiplier(enemy, finisher) * tree_combat.hit_multiplier(enemy, finisher)
	if close_call_ready:
		close_call_ready = false
		multiplier *= 1.0 + meta_close_call
	var interrupts := finisher and enemy.windup_active and not enemy.heavy
	hurt(
		enemy,
		roundi(roll_attack_damage() * float(swing["damage"]) * multiplier),
		push * float(swing["knockback"]),
		finisher
	)
	if interrupts and meta_clean_cut > 0.0:
		stun(enemy, PrototypeEnemy.INTERRUPT_STAGGER_DURATION + meta_clean_cut)
		tree_combat.show_stun(enemy.position, enemy.hit_radius + 10.0)
	family_combat.on_sword_hit(enemy, finisher)


# All damage to bugs passes through here, because in co-op the host keeps their health.
func hurt(bug: PrototypeEnemy, amount: int, push := Vector2.ZERO, interrupt := false) -> void:
	bug.take_damage(amount, push, interrupt)


func chill(bug: PrototypeEnemy, duration: float) -> bool:
	return bug.freeze(duration)


func stun(bug: PrototypeEnemy, duration: float) -> void:
	bug.stun(duration)


func thaw(bug: PrototypeEnemy) -> void:
	bug.thaw()


func tell_parried(bug: PrototypeEnemy) -> void:
	bug.on_parried()


# The node that the bugs are children of.
func bug_room() -> Node:
	return self


# Whether something thrown at the leaf ends on the partner instead.
func partner_stops(_point: Vector2, _radius: float) -> bool:
	return false


func _feel_hit(finisher: bool) -> void:
	play_sound("finisher" if finisher else "hit")
	shake(4.0 if finisher else 2.0)
	_hit_stop(FINISHER_HIT_STOP_DURATION if finisher else HIT_STOP_DURATION)


# Some weapons hit harder with their far end.
func _tip_multiplier(distance: float) -> float:
	if weapon.has("tip_from") and distance >= weapon_reach(weapon["tip_from"]):
		return weapon["tip_damage"]
	return 1.0


func _sword_hit_reach() -> float:
	return weapon_reach(weapon["reach"])


# Long Stem lengthens every weapon.
func weapon_reach(base_reach: float) -> float:
	var reach := base_reach
	if unlocked_root_skills.has("long_stem"):
		reach *= LONG_STEM_REACH_MULTIPLIER
	return reach


func _is_enemy_in_sword_hit_area(to_enemy: Vector2, hit_radius := ENEMY_HIT_RADIUS) -> bool:
	var distance_to_enemy := to_enemy.length()
	if distance_to_enemy <= PLAYER_RADIUS + hit_radius:
		return true
	return (
		distance_to_enemy <= _sword_hit_reach() + hit_radius
		and to_enemy.normalized().dot(swing_direction) >= float(weapon["arc_dot"])
	)


func _hit_secondary_targets() -> void:
	var hit_any_target := false
	if (
		dummy_health > 0
		and dummy_position.distance_to(player_position) <= SECONDARY_ATTACK_RADIUS + DUMMY_RADIUS
	):
		dummy_health = maxi(0, dummy_health - roll_attack_damage())
		hit_any_target = true
		if dummy_health == 0:
			dummy_respawn_timer = DUMMY_RESPAWN_TIME
	for child in get_children():
		if (
			child is PrototypeEnemy
			and not child.is_queued_for_deletion()
			and not child.untouchable
			and child.nearest_hit_spot(player_position).distance_to(player_position)
			<= SECONDARY_ATTACK_RADIUS + child.hit_radius
		):
			hurt(
				child,
				roll_attack_damage(),
				(child.position - player_position).normalized() * ENEMY_KNOCKBACK
			)
			hit_any_target = true
	if hit_any_target:
		play_sound("hit")
		queue_redraw()


func _finish_down_swing() -> void:
	swing_animating = false
	combo_window_timer = COMBO_WINDOW
	combo_pause_timer = (COMBO_BUFFERED_PAUSE if combo_requested else COMBO_PAUSE) * float(weapon["tempo"])
	_start_post_attack_turn()
	queue_redraw()


func _start_post_attack_turn() -> void:
	_stop_post_attack_turn()
	var resting_angle := sword_swing_angle
	post_attack_turn_tween = create_tween()
	var turn_out := post_attack_turn_tween.tween_property(
		self,
		"sword_swing_angle",
		resting_angle + POST_ATTACK_TURN_ANGLE,
		POST_ATTACK_TURN_TIME
	)
	turn_out.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var turn_back := post_attack_turn_tween.tween_property(
		self,
		"sword_swing_angle",
		resting_angle,
		POST_ATTACK_TURN_TIME
	)
	turn_back.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _stop_post_attack_turn() -> void:
	if post_attack_turn_tween != null and post_attack_turn_tween.is_running():
		post_attack_turn_tween.kill()
	post_attack_turn_tween = null


func _begin_recovery() -> void:
	_stop_post_attack_turn()
	combo_stage = 2
	combo_window_timer = 0.0
	combo_pause_timer = 0.0
	combo_requested = false
	swing_active = true
	swing_animating = true
	acted.emit(&"recover", [])
	var recovery_tween := create_tween()
	swing_tween = recovery_tween
	var recovery := recovery_tween.tween_property(
		self, "sword_swing_angle", _rest_angle(), SWING_RECOVERY * float(weapon["tempo"])
	)
	recovery.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	recovery_tween.parallel().tween_property(self, "swing_reach", 0.0, SWING_OVERSHOOT_TIME * float(weapon["tempo"]))
	recovery_tween.tween_callback(_finish_swing)


func _finish_swing() -> void:
	sword_facing_angle = swing_direction.angle() + _rest_angle()
	swing_animating = false
	swing_active = false
	sword_returning_to_aim = true
	combo_stage = 0
	combo_window_timer = 0.0
	combo_pause_timer = 0.0
	queue_redraw()


func _draw() -> void:
	var viewport_size := get_viewport_rect().size
	var visible_size := viewport_size / camera.zoom
	var view_area := Rect2(
		camera.get_screen_center_position() - visible_size * 0.5,
		visible_size
	).grow(GRID_SPACING)
	draw_rect(view_area, Color("#172327"))

	var first_grid_x := floori(view_area.position.x / GRID_SPACING) * GRID_SPACING
	var last_grid_x := ceili(view_area.end.x / GRID_SPACING) * GRID_SPACING
	var first_grid_y := floori(view_area.position.y / GRID_SPACING) * GRID_SPACING
	var last_grid_y := ceili(view_area.end.y / GRID_SPACING) * GRID_SPACING
	for x in range(first_grid_x, last_grid_x + 1, GRID_SPACING):
		draw_line(Vector2(x, view_area.position.y), Vector2(x, view_area.end.y), Color("#243438"), 1.0)
	for y in range(first_grid_y, last_grid_y + 1, GRID_SPACING):
		draw_line(Vector2(view_area.position.x, y), Vector2(view_area.end.x, y), Color("#243438"), 1.0)

	_draw_dummy()
	_draw_player()
	_draw_hud()


# Full guard: the blade lies across the front of the leaf, side-on to the aim.
func _get_guard_pose() -> Dictionary:
	var forward := Vector2.RIGHT.rotated(guard_pose_angle)
	if weapon.get("guards_open", false):
		# An open fan or a bow is held out in front like a small shield.
		return {"origin": player_position + forward * 4.0, "angle": guard_pose_angle}
	var blade := forward.orthogonal()
	return {
		"origin": player_position + forward * GUARD_POSE_DISTANCE - blade * SWORD_MIDDLE,
		"angle": blade.angle()
	}


func _draw_player() -> void:
	var player_color: Color = tree["leaf_color"]
	if hit_flash_timer > 0.0:
		player_color = tree.get("hurt_color", Color("#f07b70"))
	elif invulnerable_timer > 0.0:
		player_color.a = 0.55
	_draw_pips()
	if close_call_ready:
		draw_arc(player_position, PLAYER_RADIUS + 7.0, 0.0, TAU, 28, Color("#fff1bc", 0.8), 2.0)
	_draw_leaf_and_weapon(player_color)


# The small bars under the leaf: dash charges, guard, ability and bugs beaten unhurt.
func _draw_pips() -> void:
	# One pip per dash charge; the next one fills as it recharges.
	var pip_width := (36.0 - 2.0 * (max_dash_charges - 1)) / max_dash_charges
	for charge in range(max_dash_charges):
		var fill := 1.0 if charge < dash_charges else 0.0
		if charge == dash_charges:
			fill = 1.0 - dash_cooldown_timer / _dash_cooldown()
		var pip := player_position + Vector2(-18.0 + charge * (pip_width + 2.0), 32.0)
		draw_rect(Rect2(pip, Vector2(pip_width, 3.0)), Color("#303a3b"))
		draw_rect(Rect2(pip, Vector2(pip_width * fill, 3.0)), Color("#e8c98c"))
	var guard_indicator_position := player_position + Vector2(0.0, 27.0)
	draw_rect(
		Rect2(guard_indicator_position - Vector2(18.0, 2.5), Vector2(36.0, 5.0)),
		Color("#303a3b")
	)
	var guard_progress := 1.0 - secondary_cooldown_timer / SECONDARY_GUARD_COOLDOWN
	if secondary_cooldown_timer == 0.0:
		guard_progress = 1.0
	var guard_color := Color("#89e4dc") if secondary_guard_timer > 0.0 else Color("#68a9a0")
	if guard_progress > 0.0:
		draw_rect(
			Rect2(
				guard_indicator_position - Vector2(18.0, 2.5),
				Vector2(36.0 * guard_progress, 5.0)
			),
			guard_color
		)
	if tree_combat.has_ability():
		var charge: float = tree_combat.ability_charge()
		var ability_pip := Rect2(player_position + Vector2(-18.0, 37.0), Vector2(36.0, 3.0))
		draw_rect(ability_pip, Color("#303a3b"))
		ability_pip.size.x *= charge
		draw_rect(ability_pip, Color("#f3c6ff") if charge >= 1.0 else Color("#8d6f9c"))
	if unbroken_kills > 0:
		var streak := Rect2(player_position + Vector2(-18.0, 42.0), Vector2(36.0, 3.0))
		draw_rect(streak, Color("#303a3b"))
		streak.size.x *= float(unbroken_kills) / UNBROKEN_MAX_KILLS
		draw_rect(streak, Color("#f2983d"))


func _draw_leaf_and_weapon(player_color: Color) -> void:
	var aim := _get_attack_direction()
	var facing_away := aim.y < -0.5
	if not facing_away:
		_draw_leaf_body(player_color, aim.x < 0.0, false)
	var sword_direction := Vector2.RIGHT.rotated(sword_facing_angle)
	var sword_origin := player_position + Vector2(0.0, 10.0)
	if swing_active:
		sword_direction = Vector2.from_angle(_weapon_angle())
		sword_origin.y -= WEAPON_LIFT_HEIGHT * weapon_lift
	elif guard_pose_progress > 0.0:
		var pose := _get_guard_pose()
		sword_origin = sword_origin.lerp(pose["origin"], guard_pose_progress)
		sword_direction = Vector2.RIGHT.rotated(
			lerp_angle(sword_facing_angle, pose["angle"], guard_pose_progress)
		)
	var visual_reach := weapon_reach(weapon["visual_reach"])
	if not swing_active:
		# A long whip is pulled in tight for a parry.
		visual_reach = lerpf(visual_reach, minf(visual_reach, SWORD_MIDDLE * 2.0), guard_pose_progress)
	_draw_swoosh(sword_origin, visual_reach)
	sword_origin += sword_direction * swing_reach * float(_current_swing().get("thrust", 0.0))
	WeaponArt.draw(
		self, tree["weapon"], sword_origin, sword_direction, visual_reach, player_color, weapon_bend,
		maxf(0.0, swing_reach), whip_curl - weapon_tip * 0.8, maxf(weapon_open, guard_pose_progress if tree["weapon"] == "lance" else 0.0),
		1.0 - flourish_timer / flourish_length, flourish_turns
	)
	if facing_away:
		_draw_leaf_body(player_color, aim.x < 0.0, true)


# A leaf that waits on the ground for its partner to win the room.
func _draw_fallen() -> void:
	draw_set_transform(player_position + Vector2(0.0, 12.0), PI * 0.5)
	var color: Color = tree["leaf_color"]
	_draw_leaf_sprite(color.darkened(0.45), 0.7, false, false, LeafSprites.feet["stand"], 0.0)
	draw_set_transform(Vector2.ZERO)


func _draw_leaf_body(color: Color, mirrored: bool, facing_away: bool) -> void:
	var walking := player_velocity.length() > 20.0
	var bob := -LEAF_PIXEL if walking and absf(sin(leaf_step)) > 0.7 else 0.0
	var feet: PixelArt.Sprite = LeafSprites.feet["stand"]
	if walking:
		feet = LeafSprites.feet["left" if sin(leaf_step) > 0.0 else "right"]
	var lean := 0.0
	if dash_timer > 0.0:
		lean = 0.3 * signf(dash_direction.x)
		for ghost in range(3, 0, -1):
			var ghost_position := player_position - dash_direction * 22.0 * ghost
			draw_set_transform(ghost_position, lean)
			_draw_leaf_sprite(color, color.a * (0.32 - 0.08 * ghost), mirrored, facing_away, feet, 0.0)

	# A flat shadow under the feet grounds the sprite.
	draw_set_transform(player_position + Vector2(0.0, 14.0), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 14.0, Color(0.0, 0.0, 0.0, 0.3 * color.a))
	draw_set_transform(player_position, lean)
	_draw_leaf_sprite(color, color.a, mirrored, facing_away, feet, bob)
	draw_set_transform(Vector2.ZERO)


func _draw_leaf_sprite(
	color: Color,
	alpha: float,
	mirrored: bool,
	facing_away: bool,
	feet: PixelArt.Sprite,
	bob: float
) -> void:
	var body := LeafSprites.body(tree["leaf"], facing_away)
	var opaque := Color(color, 1.0)
	var feet_corner := Vector2(-8.0, -10.0 + body.size.y) * LEAF_PIXEL
	var body_corner := Vector2(-8.0, -10.0) * LEAF_PIXEL + Vector2(0.0, bob)
	# Both outlines go down first, so neither covers the other part's colours.
	body.draw_outline(self, body_corner, LEAF_PIXEL, LEAF_PIXEL, mirrored, alpha)
	feet.draw_outline(self, feet_corner, LEAF_PIXEL, LEAF_PIXEL, mirrored, alpha)
	body.draw_colours(self, opaque, body_corner, LEAF_PIXEL, mirrored, alpha)
	feet.draw_colours(self, opaque, feet_corner, LEAF_PIXEL, mirrored, alpha)


func _update_swoosh() -> void:
	var angle := _weapon_angle() if swing_active else swing_direction.angle() + sword_swing_angle
	var previous: float = angle if swoosh_angles.is_empty() else swoosh_angles.back()
	if swing_active and not weapon.get("ranged", false) and (swoosh_angles.is_empty() or absf(angle_difference(previous, angle)) > SWOOSH_MIN_TURN):
		swoosh_angles.append(angle)
		if swoosh_angles.size() > SWOOSH_SAMPLES:
			swoosh_angles.pop_front()
	elif not swoosh_angles.is_empty():
		swoosh_angles.pop_front()


# Streaks of pixels along the blade's path, fading towards the oldest.
func _draw_swoosh(origin: Vector2, reach: float) -> void:
	for index in range(1, swoosh_angles.size()):
		var from := swoosh_angles[index - 1]
		var turn := angle_difference(from, swoosh_angles[index])
		# A larger turn is the first tick of a new swing, not a sweep to fill in.
		if absf(turn) < SWOOSH_MIN_TURN or absf(turn) > 2.0:
			continue
		var strength := float(index) / swoosh_angles.size()
		var steps := ceili(absf(turn) * reach / 3.0)
		for streak in SWOOSH_STREAKS:
			# The inner streaks are shorter, so the gust tapers.
			if strength < streak.x / 40.0:
				continue
			var size := Vector2.ONE * streak.y
			var tint := Color(0.85, 1.0, 0.95, streak.z * sqrt(strength))
			for step in range(steps):
				var direction := Vector2.RIGHT.rotated(from + turn * step / steps)
				var point := (origin + direction * (reach - streak.x)).snappedf(LEAF_PIXEL)
				draw_rect(Rect2(point - size * 0.5, size), tint)


func _update_weapon_bend(delta: float) -> void:
	var angle := _weapon_angle()
	var turn := angle_difference(last_weapon_angle, angle) / (delta * WEAPON_BEND_FULL_TURN)
	last_weapon_angle = angle
	weapon_bend = lerpf(weapon_bend, clampf(turn, -1.0, 1.0), minf(1.0, delta * WEAPON_BEND_RATE))
	weapon_tip_speed += ((weapon_bend - weapon_tip) * WEAPON_TIP_PULL - weapon_tip_speed * WEAPON_TIP_DRAG) * delta
	weapon_tip = clampf(weapon_tip + weapon_tip_speed * delta, -1.4, 1.4)
	flourish_timer = maxf(0.0, flourish_timer - delta)
	var open := combo_stage == 2 or flourish_timer > 0.0
	weapon_open = move_toward(weapon_open, 1.0 if open else 0.0, delta / WEAPON_OPEN_TIME)


func _draw_dummy() -> void:
	var dummy_color := Color("#df786a") if dummy_health > 0 else Color("#795b57")
	draw_circle(dummy_position, DUMMY_RADIUS, dummy_color)
	draw_arc(dummy_position, DUMMY_RADIUS, 0.0, TAU, 32, Color("#ffe0c0"), 2.0)
	draw_line(
		dummy_position + Vector2(-9.0, 0.0),
		dummy_position + Vector2(9.0, 0.0),
		Color("#392d30"),
		3.0
	)

	var bar_size := Vector2(64.0, 7.0)
	var bar_position := dummy_position + Vector2(-bar_size.x * 0.5, -DUMMY_RADIUS - 16.0)
	draw_rect(Rect2(bar_position, bar_size), Color("#392d30"))
	if dummy_health > 0:
		draw_rect(
			Rect2(bar_position, Vector2(bar_size.x * float(dummy_health) / 100.0, bar_size.y)),
			Color("#9ce08c")
		)


func _draw_hud() -> void:
	var font := ThemeDB.fallback_font
	var zoom := camera.zoom.x
	var visible_size := get_viewport_rect().size / camera.zoom
	var hud_origin := camera.get_screen_center_position() - visible_size * 0.5
	draw_string(font, hud_origin + Vector2(24.0, 36.0) / zoom, "TOP-DOWN PROTOTYPE", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(18.0 / zoom), Color("#e8f2e7"))
	draw_string(font, hud_origin + Vector2(24.0, 62.0) / zoom, "WASD move   |   Mouse aim   |   Hold to combo   |   Space dash", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(15.0 / zoom), Color("#b5c8bf"))
	draw_string(font, hud_origin + Vector2(24.0, 84.0) / zoom, "Woodlice hit up close; caterpillar silk slows you", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(13.0 / zoom), Color("#b5c8bf"))
	var secondary_instruction := "Right-click: parry locked (unlock Silk Guard)"
	if meta_parry_unlocked:
		secondary_instruction = (
			"Right-click: Root Whip + parry"
			if unlocked_root_skills.has("root_whip")
			else "Right-click: parry (Root Whip is a root skill)"
		)
	draw_string(font, hud_origin + Vector2(24.0, 106.0) / zoom, "%s   |   Aim: %s" % [secondary_instruction, AttackAimMode.keys()[attack_aim_mode]], HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(13.0 / zoom), Color("#b5c8bf"))
	draw_string(font, hud_origin + Vector2(24.0, 128.0) / zoom, "HEALTH  %d / %d" % [current_health, stats.max_health], HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(14.0 / zoom), Color("#b5c8bf"))
	draw_string(
		font,
		hud_origin + Vector2(24.0, 150.0) / zoom,
		"ROOTS  DMG +%.1f  MOVE +%.1f  SPEED +%.1f  HP +%.1f"
		% [
			root_stat_totals["DAMAGE"],
			root_stat_totals["MOVEMENT"],
			root_stat_totals["ATTACK SPEED"],
			root_stat_totals["HEALTH"]
		],
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		roundi(12.0 / zoom),
		Color("#c7e9cf")
	)
	draw_string(
		font,
		hud_origin + Vector2(24.0, 190.0) / zoom,
		"EVASION %d / %d dodges   MOMENTUM +%d%% while moving"
		% [
			dodge_points,
			DODGE_BAG_SIZE,
			roundi(_momentum_bonus() * 100.0)
		],
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		roundi(12.0 / zoom),
		Color("#c7e9cf")
	)
	if slow_timer > 0.0:
		draw_string(font, hud_origin + Vector2(24.0, 172.0) / zoom, "SLOWED", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(14.0 / zoom), Color("#c7e9cf"))
	var target_text := "DUMMY  %d / 100" % dummy_health if dummy_health > 0 else "DUMMY  RESPAWNING"
	draw_string(
		font,
		dummy_position + Vector2(-52.0, DUMMY_RADIUS + 25.0),
		target_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		140.0,
		roundi(13.0 / zoom),
		Color("#e8f2e7")
	)
