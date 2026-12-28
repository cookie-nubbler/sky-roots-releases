extends TopDownPlayer

# Another player's leaf in a shared run. It moves by that player's snapshots and repeats
# what they do (swings, dashes, abilities), so it looks alive, but it never hurts a bug and
# is never hurt here: their own game decides both. A child of the room, like the bugs.

const GLIDE_TIME := 1.0 / 30.0
const SNAP_DISTANCE := 200.0
# One color for each place in the group, for the name and the arrow that points to the leaf.
const NAME_COLORS: Array[Color] = [Color("#cfe8b0"), Color("#9fd8ff"), Color("#ffd27a"), Color("#f0b4e2")]

var partner_name := ""
var name_color := NAME_COLORS[0]
var aim := Vector2.RIGHT
var glide_from := Vector2.ZERO
var glide_to := Vector2.ZERO
var glide := 0.0
var held_sword_angle := 0.0


func _init() -> void:
	# The leaf's script expects a camera. This one is never looked through.
	var unused_camera := Camera2D.new()
	unused_camera.name = "Camera2D"
	unused_camera.enabled = false
	add_child(unused_camera)


func _ready() -> void:
	super()
	hit_stop_allowed = false
	family_combat.echo = true
	place_at(Vector2.ZERO)


func place_at(spot: Vector2) -> void:
	player_position = spot
	glide_from = spot
	glide_to = spot
	player_velocity = Vector2.ZERO
	movement_target_velocity = Vector2.ZERO


# What the other player's game sends about their leaf, many times a second.
static func snapshot(from: TopDownPlayer) -> Array:
	return [
		from.player_position, from.player_velocity, from.movement_target_velocity, from.get_aim(),
		from.sword_facing_angle, from.current_health, from.invulnerable_timer,
		from.tree_combat.bark_timer, from.family_combat.hover_blades,
	]


func follow(data: Array) -> void:
	if data.size() != 9:
		return
	glide_from = player_position
	glide_to = data[0]
	glide = 0.0
	if player_position.distance_to(glide_to) > SNAP_DISTANCE:
		place_at(glide_to)
	player_velocity = data[1]
	movement_target_velocity = data[2]
	aim = data[3]
	held_sword_angle = data[4]
	current_health = data[5]
	invulnerable_timer = data[6]
	tree_combat.bark_timer = data[7]
	family_combat.hover_blades = data[8]


# What only changes when their roots do.
static func build_of(from: TopDownPlayer) -> Dictionary:
	return {
		"max_health": from.stats.max_health,
		"speed": from.stats.movement_speed,
		"acceleration": from.stats.movement_acceleration,
		"friction": from.stats.movement_friction,
		"families": from.family_combat.counts,
		"long_stem": from.unlocked_root_skills.has("long_stem"),
	}


func apply_build(build: Dictionary) -> void:
	stats.max_health = int(build.get("max_health", stats.max_health))
	stats.movement_speed = float(build.get("speed", stats.movement_speed))
	stats.movement_acceleration = float(build.get("acceleration", stats.movement_acceleration))
	stats.movement_friction = float(build.get("friction", stats.movement_friction))
	family_combat.set_counts(build.get("families", {}))
	unlocked_root_skills.assign(["long_stem"] if build.get("long_stem", false) else [])


func play_action(action: StringName, args: Array) -> void:
	match action:
		&"swing":
			aim = args[0]
			combo_step = int(args[1]) - 1
			_start_combo_swing(int(args[1]) == 0)
		&"recover":
			# After a finisher the weapon recovers by itself.
			if combo_stage == 1:
				_begin_recovery()
		&"dash":
			dash_direction = args[0]
			dash_timer = float(args[1])
			tree_combat.on_dash_started()
			family_combat.on_dash_started()
			play_sound("dash")
		&"trap":
			family_combat.plant_trap(args[0])
		&"guard":
			guard_pose_angle = float(args[0])
			_show_guard()
		&"ability":
			aim = args[0]
			tree_combat.ability_cooldown = 0.0
			tree_combat.try_ability()
		&"hurt":
			hit_flash_timer = 0.16
			play_sound("hurt")
			damaged.emit()


func _physics_process(delta: float) -> void:
	glide = minf(glide + delta, GLIDE_TIME)
	player_position = glide_from.lerp(glide_to, glide / GLIDE_TIME)
	dash_timer = maxf(0.0, dash_timer - delta)
	invulnerable_timer = maxf(0.0, invulnerable_timer - delta)
	hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	var speed := player_velocity.length()
	leaf_step = leaf_step + speed * delta * 0.05 if speed > 20.0 else 0.0
	if swing_active:
		_aim_between_swings(delta)
		sword_facing_angle = swing_direction.angle() + sword_swing_angle
	else:
		sword_facing_angle = rotate_toward(sword_facing_angle, held_sword_angle, SWORD_ROTATION_SPEED * delta)
	_update_swoosh()
	_update_weapon_bend(delta)
	queue_redraw()


func _unhandled_input(_event: InputEvent) -> void:
	pass


func get_aim() -> Vector2:
	return aim


func _get_attack_direction() -> Vector2:
	return aim


func bug_room() -> Node:
	return get_parent()


func room_bounds() -> Rect2:
	return get_parent().room_bounds()


# Their hits are counted in their own game.
func hurt(_bug: PrototypeEnemy, _amount: int, _push := Vector2.ZERO, _interrupt := false) -> void:
	pass


func heal_nearest(_spot: Vector2, _amount: int) -> void:
	pass


func strike(_enemy: PrototypeEnemy, _swing: Dictionary, _finisher: bool, _push: Vector2) -> void:
	pass


func _hit_with_swing(_swing: Dictionary, _finisher: bool) -> bool:
	return false


func chill(_bug: PrototypeEnemy, _duration: float) -> bool:
	return false


func stun(_bug: PrototypeEnemy, _duration: float) -> void:
	pass


func take_damage(_amount: int, _source_position := Vector2.INF) -> bool:
	return false


func shake(_strength: float) -> void:
	pass


func _draw() -> void:
	if fallen:
		_draw_fallen()
	else:
		_draw_player()


# A name and a health bar instead of the bars that only matter to its own player.
func _draw_pips() -> void:
	var font := ThemeDB.fallback_font
	var tag := player_position + Vector2(-60.0, -34.0)
	draw_string_outline(font, tag, partner_name, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 12, 4, Color("#08110f"))
	draw_string(font, tag, partner_name, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 12, name_color)
	var bar := Rect2(player_position + Vector2(-20.0, 26.0), Vector2(40.0, 5.0))
	draw_rect(bar, Color("#302a28"))
	bar.size.x *= clampf(float(current_health) / maxf(1.0, stats.max_health), 0.0, 1.0)
	draw_rect(bar, Color("#63c46c"))
