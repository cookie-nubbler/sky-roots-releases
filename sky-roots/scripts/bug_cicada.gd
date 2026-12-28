extends PrototypeEnemy

## Cicada: keeps its distance and sings. Each song is a ring that spreads over the floor.
## Dash through it, or outrun it until it fades.

const BugSprites := preload("res://scripts/bug_sprites.gd")
const RING_RANGE := 300.0
const RING_START := 14.0
const RING_COLOR := Color("#f2a65e")
const BODY_PIXEL := 2.0


class SongRing:
	extends RefCounted

	var center := Vector2.ZERO
	var radius := RING_START
	# Whether the ring has already swept over the leaf.
	var passed := false


var rings: Array[SongRing] = []


# Rings keep spreading while the singer is frozen.
func _stay_frozen(delta: float) -> bool:
	_update_rings(delta)
	return super(delta)


func _perform_attack() -> void:
	_act(&"_sing", [position])


func _sing(at: Vector2) -> void:
	var ring := SongRing.new()
	ring.center = at
	rings.append(ring)
	_play_sound("parry")


func _update_puppet(delta: float) -> void:
	_update_rings(delta)


func _update_rings(delta: float) -> void:
	for index in range(rings.size() - 1, -1, -1):
		var ring := rings[index]
		ring.radius += stats.projectile_speed * delta
		if not ring.passed and ring.center.distance_to(leaf.player_position) <= ring.radius:
			ring.passed = true
			# A dashing leaf is not hurt, so timing the dash is enough.
			if not leaf.try_parry(true):
				leaf.take_damage(stats.attack_damage, ring.center)
		if ring.radius >= RING_RANGE:
			rings.remove_at(index)


func _draw() -> void:
	for ring in rings:
		_draw_ring(ring)
	var color := stats.body_color
	if hit_flash_timer > 0.0:
		color = color.lerp(Color.WHITE, 0.65)
	var mirrored := player != null and player.player_position.x < position.x
	# It swells and shivers before it sings.
	var shiver := Vector2(sin(windup_progress * 90.0) * 2.0 * windup_progress, -4.0 * windup_progress)
	_draw_shadow(Vector2(0.0, 11.0), 17.0)
	_draw_pixels(BugSprites.cicada, color, shiver, BODY_PIXEL + windup_progress * 0.5, mirrored)
	if windup_active:
		for index in range(3):
			var spread := 24.0 + index * 9.0
			var strength := clampf(windup_progress * 3.0 - index, 0.0, 1.0)
			draw_arc(Vector2.ZERO, spread, 0.0, TAU, 32, Color(RING_COLOR, 0.7 * strength), 2.0)
	_draw_health_bar()


func _draw_ring(ring: SongRing) -> void:
	var fade := clampf((RING_RANGE - ring.radius) / 60.0, 0.0, 1.0)
	var center := ring.center - position
	draw_arc(center, ring.radius, 0.0, TAU, 72, Color(RING_COLOR, 0.95 * fade), 4.0)
	draw_arc(center, maxf(1.0, ring.radius - 9.0), 0.0, TAU, 72, Color(RING_COLOR, 0.35 * fade), 3.0)
