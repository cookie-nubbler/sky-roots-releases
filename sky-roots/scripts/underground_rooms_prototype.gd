extends "res://scripts/top_down_prototype.gd"

signal run_started(continues_deeper: bool)
signal enemy_defeated
signal room_cleared
signal mid_boss_cleared
signal treasure_room_cleared(room_index: int)
signal challenge_room_cleared(room_index: int)
signal run_ended(outcome: String, floors_descended: int)

const MIN_ROOM_COUNT := 5
const MAX_ROOM_COUNT := 7
const RUN_FLOOR_COUNT := 6
const FLOOR_NODE_COUNTS := [1, 2, 3, 4, 5, 1]
# What the floor map says about each kind of floor. The key is also the icon's name.
const FLOOR_NOTES := {
	"start": {"title": "Start", "text": "Where the leaf went down.", "legend": ""},
	"burrow": {"title": "Quiet burrow", "text": "Bugs, and no extra reward.", "legend": "Bugs only"},
	"treasure": {"title": "Treasure", "text": "Clear one special room to get a random root.", "legend": "Free root"},
	"challenge": {"title": "Challenge", "text": "One room sends an extra wave. Win there to pick a root from three.", "legend": "Fight for a root"},
	"centipede": {"title": "The Centipede", "text": "It guards the stairs. Beat it to pick a root from three.", "legend": "Boss"},
	"borer": {"title": "The Borer", "text": "It guards the last way out. Beat it to win the run.", "legend": "Last boss"},
}
const DIG_TIME := 0.7
const ROOM_WIPE_TIME := 0.26
const DOOR_REACH := 78.0
const DOOR_GAP_HALF_WIDTH := 52.0
const RootArt := preload("res://scripts/root_art.gd")
const HudArt := preload("res://scripts/hud_art.gd")
const FloorRouteArt := preload("res://scripts/floor_route_art.gd")
const ScreenTransition := preload("res://scripts/screen_transition.gd")
# The HUD's rootlets sway slowly, so they do not need a redraw every tick.
const HUD_REDRAW_MSEC := 100
# The far wall shows its front face; the others show only their tops.
const WALL_FACE_HEIGHT := 56.0
const WALL_TOP_WIDTH := 22.0
const WALL_TOP_COLOR := Color("#4a3a2b")
const WALL_RIM_COLOR := Color("#7a6043")
const WALL_OUTLINE_COLOR := Color("#08110f")
const MAX_ROOM_CONNECTIONS := 4
const MAX_ROOM_DOORS_PER_WALL := 2
const MAP_BASE_ROOM_SIZE := Vector2(880.0, 500.0)
const MAP_COMPACT_SCALE := 0.72
const EXIT_INTERACTION_RADIUS := 72.0
const DEW_DROP_HEAL := 0.03
const ENEMY_INDICATOR_MARGIN := 24.0
const ENEMY_INDICATOR_LENGTH := 10.0
const ENEMY_INDICATOR_HALF_WIDTH := 5.0
const ROOM_LAYOUT_STEPS := [
	Vector2i(0, -1),
	Vector2i(1, -1),
	Vector2i(1, 0),
	Vector2i(1, 1),
	Vector2i(0, 1),
	Vector2i(-1, 1),
	Vector2i(-1, 0),
	Vector2i(-1, -1)
]
const ROOM_DIRECTIONS := {
	"N": Vector2i(0, -1),
	"E": Vector2i(1, 0),
	"S": Vector2i(0, 1),
	"W": Vector2i(-1, 0)
}
const DIRECTION_VECTORS := {
	"N": Vector2(0.0, -1.0),
	"E": Vector2(1.0, 0.0),
	"S": Vector2(0.0, 1.0),
	"W": Vector2(-1.0, 0.0)
}
const ROOM_NAMES := ["ROOT BURROW", "MUSHROOM HOLLOW", "STONE CHAMBER", "WET TUNNEL"]

@export var woodlouse_stats: EnemyStats
@export var caterpillar_stats: EnemyStats

const ROT_SLUG_STATS := preload("res://resources/rot_slug_stats.tres")
const APHID_STATS := preload("res://resources/aphid_stats.tres")
const PILL_BUG_STATS := preload("res://resources/pill_bug_stats.tres")
const ANTLION_STATS := preload("res://resources/antlion_stats.tres")
const BOMBARDIER_STATS := preload("res://resources/bombardier_stats.tres")
const CICADA_STATS := preload("res://resources/cicada_stats.tres")
# Bugs met from a given floor on, and how many may share a room.
const DEEPER_BUGS := [
	{"stats": APHID_STATS, "floor": 2, "limit": 1},
	{"stats": PILL_BUG_STATS, "floor": 2, "limit": 2},
	{"stats": ANTLION_STATS, "floor": 3, "limit": 2},
	{"stats": BOMBARDIER_STATS, "floor": 3, "limit": 2},
	{"stats": CICADA_STATS, "floor": 4, "limit": 1}
]
const DEEPER_BUG_CHANCE := 0.35
# Each boss waits in the exit room of its floor.
const BOSSES := {
	"centipede": preload("res://resources/centipede_stats.tres"),
	"borer": preload("res://resources/borer_stats.tres")
}
const MID_BOSS_FLOOR := 3
const BUG_WALL_MARGIN := 28.0
const ROT_SLUG_CHANCE := 0.18
const CHALLENGE_EXTRA_WAVES := 1
# Added per floor below the first. The boss is tuned directly instead.
const BOSS_WALL_MARGIN := 50.0
const FLOOR_HEALTH_SCALING := 0.1
const FLOOR_DAMAGE_SCALING := 0.05
# In co-op every leaf after the first adds this share to the health of all bugs, and this
# many bugs to each wave.
const COOP_HEALTH := 0.6
const COOP_EXTRA_BUGS := 1

var rooms: Array[Dictionary] = []
var current_room_index := 0
var run_seed := 0
# The floor being laid out, which decides its bugs.
var generating_floor := 1
var floor_number := 1
# Names of trees this run has unlocked, for the end screen.
var new_trees: Array[String] = []
var prepared_floor_options: Array = []
var floor_path: Array[Dictionary] = []
var floor_choice_pending := false
var run_complete := false
var run_outcome := ""
var run_ending_emitted := false
var map_expanded := false
var room_rng := RandomNumberGenerator.new()
var next_connection_id := 0
var debug_doors_unlocked := false
# The option the leaf is digging towards on the floor map, or -1.
var digging_option := -1
var digging_progress := 0.0
# Darkness that slides off the room after going through a door.
var room_wipe := 0.0
var room_wipe_direction := Vector2.RIGHT
var wipe_layer: Node2D
var backdrop: Node2D
var doors_layer: Node2D
var hud_layer: Node2D
var overlay_layer: Node2D
var backdrop_key: Array = []
var doors_key: Array = []
var hud_key: Array = []
var active_boss: PrototypeEnemy
# How many leaves the floors are made for. All players of a shared run need the same number
# when a floor is generated, so it only changes between floors.
var party_size := 1
# coop_room.gd in a shared run, otherwise null.
var coop: Node


func _ready() -> void:
	super._ready()
	backdrop = _add_layer(_draw_backdrop, true)
	doors_layer = _add_layer(_draw_doors, true)
	wipe_layer = _add_layer(_draw_room_wipe, false)
	hud_layer = _add_layer(_draw_room_hud, false)
	overlay_layer = _add_layer(_draw_overlay, false)
	# Traps lie on the floor that was just added, still behind the leaf.
	move_child(family_combat.ground, -1)
	wipe_layer.z_index = 2
	hud_layer.z_index = 2
	overlay_layer.z_index = 3
	if Coop.shares_run():
		_join_forces()
		_start_run(Coop.run_seed)
	else:
		_start_run(randi())


# Loaded here and not at the top, because the two scripts know each other.
func _join_forces() -> void:
	party_size = Coop.run_size
	hit_stop_allowed = false
	coop = load("res://scripts/coop_room.gd").new()
	coop.name = "CoopRoom"
	coop.rooms = self
	add_child(coop)
	coop.set_up()


# Everyone else has left. A host keeps the room and its bugs.
func go_on_alone() -> void:
	coop = null
	party_size = 1
	hit_stop_allowed = true
	fallen = false
	_set_combat_helpers(true)
	for child in get_children():
		if child is PrototypeEnemy:
			child.player = self


# Layers are added before any enemy, so enemies still draw on top of them.
func _add_layer(painter: Callable, behind_player: bool) -> Node2D:
	var layer := Node2D.new()
	layer.show_behind_parent = behind_player
	layer.draw.connect(painter)
	add_child(layer)
	return layer


func _physics_process(delta: float) -> void:
	if floor_choice_pending or run_complete:
		queue_redraw()
		return
	room_wipe = maxf(0.0, room_wipe - delta)
	if fallen:
		camera.position = coop.watched_position()
		queue_redraw()
	else:
		super._physics_process(delta)
	if current_health <= 0 and not fallen:
		if coop == null:
			_finish_run("death")
			return
		coop.fall()
	var room_size: Vector2 = rooms[current_room_index]["size"]
	var room_limits := room_size * 0.5 - Vector2(28.0, 28.0)
	player_position.x = clampf(player_position.x, -room_limits.x, room_limits.x)
	player_position.y = clampf(player_position.y, -room_limits.y, room_limits.y)
	if not fallen:
		camera.position = player_position
	for child in get_children():
		if child is PrototypeEnemy and not child.is_queued_for_deletion() and not child.puppet:
			child.position.x = clampf(child.position.x, -room_limits.x, room_limits.x)
			child.position.y = clampf(child.position.y, -room_limits.y, room_limits.y)
	_refresh_room_clear_state()


# Falling in co-op ---------------------------------------------------------

func lie_down() -> void:
	fallen = true
	if swing_tween != null:
		swing_tween.kill()
	_finish_swing()
	_set_combat_helpers(false)


func stand_up(spot: Vector2, health_share: float, safe_time: float) -> void:
	fallen = false
	var walls := room_bounds().grow(-28.0)
	player_position = spot.clamp(walls.position, walls.end)
	player_velocity = Vector2.ZERO
	current_health = ceili(stats.max_health * health_share)
	_set_combat_helpers(true)
	reset_combat_motion()
	invulnerable_timer = safe_time


# A fallen leaf's moons, blades and shots rest with it.
func _set_combat_helpers(on: bool) -> void:
	for helper: Node2D in [family_combat, tree_combat]:
		helper.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		helper.visible = on
	family_combat.ground.visible = on


# Hits on bugs go to the host, who keeps their health.
func hurt(bug: PrototypeEnemy, amount: int, push := Vector2.ZERO, interrupt := false) -> void:
	if bug.puppet:
		coop.tell_hit(bug, amount, push, interrupt)
	else:
		super(bug, amount, push, interrupt)


func chill(bug: PrototypeEnemy, duration: float) -> bool:
	return coop.tell_freeze(bug, duration) if bug.puppet else super(bug, duration)


func stun(bug: PrototypeEnemy, duration: float) -> void:
	if bug.puppet:
		coop.tell_stun(bug, duration)
	else:
		super(bug, duration)


func thaw(bug: PrototypeEnemy) -> void:
	if bug.puppet:
		coop.tell_thaw(bug)
	else:
		super(bug)


func tell_parried(bug: PrototypeEnemy) -> void:
	if bug.puppet:
		coop.tell_parried(bug)
	else:
		super(bug)


func heal_nearest(spot: Vector2, amount: int) -> void:
	if coop != null:
		coop.heal_nearest(spot, amount)
	else:
		super(spot, amount)


func partner_stops(point: Vector2, radius: float) -> bool:
	return coop != null and coop.partner_stops(point, radius)


func room_bounds() -> Rect2:
	var room_size: Vector2 = rooms[current_room_index]["size"]
	return Rect2(room_size * -0.5, room_size)


func _unhandled_input(event: InputEvent) -> void:
	if run_complete:
		return
	if floor_choice_pending:
		if event is InputEventKey and event.pressed and not event.echo:
			var option_keys := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]
			var option_index: int = option_keys.find(event.keycode)
			if option_index in _floor_web_option_indices(floor_number):
				_choose_floor(option_index)
				get_viewport().set_input_as_handled()
		elif (
			event is InputEventMouseButton
			and event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT
		):
			for option_index in _floor_web_option_indices(floor_number):
				if _floor_web_node_rect(floor_number, option_index).has_point(get_global_mouse_position()):
					_choose_floor(option_index)
					get_viewport().set_input_as_handled()
					break
		return
	if fallen:
		return
	if event.is_action_pressed("interact"):
		_try_enter_door()
	elif event.is_action_pressed("debug_doors") and OS.is_debug_build() and coop == null:
		debug_doors_unlocked = not debug_doors_unlocked
		queue_redraw()
	elif event.is_action_pressed("room_map"):
		map_expanded = not map_expanded
		queue_redraw()
	if (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
		and room_is_safe()
	):
		var map_room := _map_room_at(get_global_mouse_position())
		if map_room >= 0:
			# The click belongs to the map, so it must not also swing the sword.
			attack_blocked = true
			_ask_to_travel("room", map_room)
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)


func _start_run(seed_value: int, continue_deeper: bool = false) -> void:
	if continue_deeper:
		if prepared_floor_options.is_empty() or floor_number >= RUN_FLOOR_COUNT:
			push_error("There is no pregenerated deeper floor available.")
			return
		var floor_pair: Array = prepared_floor_options[floor_number]
		var child_options := _floor_web_option_indices(floor_number)
		var selected_option: int = child_options[0]
		floor_path.append({"depth": floor_number, "option": selected_option})
		floor_number += 1
		_load_floor_option(floor_pair[selected_option])
		run_started.emit(true)
		return
	for child in get_children():
		if child is PrototypeEnemy:
			child.queue_free()
	floor_number = 1
	revive_used = false
	unbroken_kills = 0
	if fallen:
		fallen = false
		_set_combat_helpers(true)
	new_trees.clear()
	floor_choice_pending = false
	run_complete = false
	run_outcome = ""
	run_ending_emitted = false
	prepared_floor_options.clear()
	floor_path.clear()
	var floor_rng := RandomNumberGenerator.new()
	floor_rng.seed = seed_value
	generating_floor = 1
	prepared_floor_options.append(_generate_floor_option(seed_value))
	for _floor_index in range(1, RUN_FLOOR_COUNT):
		var floor_pair: Array[Dictionary] = []
		var depth := prepared_floor_options.size()
		generating_floor = depth + 1
		for _option_index in range(FLOOR_NODE_COUNTS[depth]):
			floor_pair.append(_generate_floor_option(floor_rng.randi()))
			floor_pair[-1]["boss"] = "centipede" if generating_floor == MID_BOSS_FLOOR else ""
		if depth == RUN_FLOOR_COUNT - 1:
			floor_pair[0]["content_type"] = "final_boss"
			floor_pair[0]["is_final_boss_floor"] = true
			floor_pair[0]["boss"] = "borer"
		prepared_floor_options.append(floor_pair)
	_load_floor_option(prepared_floor_options[0])
	floor_path.append({"depth": 0, "option": 0})
	current_room_index = 0
	player_position = _arrival_spot(Vector2.ZERO)
	player_velocity = Vector2.ZERO
	camera.position = player_position
	current_health = stats.max_health
	run_started.emit(false)
	queue_redraw()


func _generate_floor_option(seed_value: int) -> Dictionary:
	_generate_dungeon(seed_value)
	return {
		"seed": run_seed,
		"rooms": rooms.duplicate(true),
		"content_type": _floor_content_type()
	}


func _load_floor_option(floor_option: Dictionary) -> void:
	for child in get_children():
		if child is PrototypeEnemy:
			child.queue_free()
	rooms.clear()
	for room in floor_option["rooms"]:
		rooms.append(room.duplicate(true))
	if floor_option.get("boss", "") != "":
		for room in rooms:
			if room["special_type"] == "exit":
				room["has_boss"] = true
				room["boss"] = floor_option["boss"]
				room["reinforcement_wave_limit"] = 0
	reset_combat_motion()
	run_seed = floor_option["seed"]
	shield_ready = true
	current_health = mini(stats.max_health, current_health + ceili(stats.max_health * meta_floor_heal))
	current_room_index = 0
	rooms[0]["visited"] = true
	floor_choice_pending = false
	digging_option = -1
	run_complete = false
	player_position = _arrival_spot(Vector2.ZERO)
	player_velocity = Vector2.ZERO
	camera.position = player_position
	_spawn_room_enemies()
	queue_redraw()


# Two leaves stand side by side, across the way they came in.
func _arrival_spot(spot: Vector2, across := Vector2.RIGHT) -> Vector2:
	return spot + coop.side_step(across) if coop != null else spot


func _choose_floor(option_index: int) -> void:
	if coop != null:
		coop.choose_floor(option_index)
	else:
		_begin_descent(option_index)


# The leaf digs its way across the map, then the soil covers the change of floor.
func _begin_descent(option_index: int) -> void:
	if digging_option >= 0 or option_index not in _floor_web_option_indices(floor_number):
		return
	digging_option = option_index
	digging_progress = 0.0
	play_sound("dig")
	var tween := create_tween()
	tween.tween_property(self, "digging_progress", 1.0, 0.2 if GameSettings.value("quick_transitions") else DIG_TIME)
	tween.tween_callback(func() -> void:
		ScreenTransition.play(get_tree(), ScreenTransition.Kind.DIG, _select_floor_option.bind(option_index))
	)


func _select_floor_option(option_index: int) -> void:
	if (
		not floor_choice_pending
		or option_index < 0
		or option_index not in _floor_web_option_indices(floor_number)
	):
		return
	var floor_pair: Array = prepared_floor_options[floor_number]
	floor_path.append({"depth": floor_number, "option": option_index})
	floor_number += 1
	_load_floor_option(floor_pair[option_index])
	run_started.emit(true)


func _finish_run(outcome: String) -> void:
	if run_ending_emitted:
		return
	if outcome not in ["death", "victory", "abandoned"]:
		push_error("Unsupported run-ending outcome: %s." % outcome)
		return
	run_ending_emitted = true
	run_complete = true
	run_outcome = outcome
	# A leaf that is called home is paid only for the floors it finished.
	run_ended.emit(outcome, floor_number - 1 if outcome == "abandoned" else floor_number)
	queue_redraw()


func _floor_content_type() -> String:
	for room in rooms:
		if room["special_type"] == "challenge" or room["special_type"] == "treasure":
			return room["special_type"]
	return "none"


func _generate_dungeon(seed_value: int) -> void:
	run_seed = seed_value
	room_rng.seed = seed_value
	rooms.clear()
	next_connection_id = 0
	var room_count := room_rng.randi_range(MIN_ROOM_COUNT, MAX_ROOM_COUNT)

	var positions: Array[Vector2i] = [
		Vector2i.ZERO,
		Vector2i(-1, -1),
		Vector2i(1, -1)
	]
	var growth_door_counts: Array[Dictionary] = [
		{"N": 2, "E": 0, "S": 0, "W": 0},
		{"N": 0, "E": 0, "S": 1, "W": 0},
		{"N": 0, "E": 0, "S": 1, "W": 0}
	]
	var occupied := {
		Vector2i.ZERO: true,
		Vector2i(-1, -1): true,
		Vector2i(1, -1): true
	}
	var spanning_connections: Array[Dictionary] = []
	spanning_connections.append({
		"from": 0,
		"to": 1,
		"from_direction": "N",
		"to_direction": "S"
	})
	spanning_connections.append({
		"from": 0,
		"to": 2,
		"from_direction": "N",
		"to_direction": "S"
	})
	for room_index in range(3, room_count):
		var candidate_parents: Dictionary = {}
		for parent_index in range(positions.size()):
			var position: Vector2i = positions[parent_index]
			for direction in ROOM_LAYOUT_STEPS:
				var candidate: Vector2i = position + direction
				if occupied.has(candidate):
					continue
				var direction_name := _direction_for_grid_delta(direction)
				if not _growth_can_add_door(growth_door_counts[parent_index], direction_name):
					continue
				if not candidate_parents.has(candidate):
					candidate_parents[candidate] = []
				candidate_parents[candidate].append(parent_index)
		var candidates: Array[Vector2i] = []
		for candidate in candidate_parents:
			candidates.append(candidate)
		var next_position: Vector2i = candidates[room_rng.randi_range(0, candidates.size() - 1)]
		var parents: Array = candidate_parents[next_position]
		var parent_index: int = parents[room_rng.randi_range(0, parents.size() - 1)]
		var direction_name := _direction_for_grid_delta(next_position - positions[parent_index])
		spanning_connections.append({
			"from": parent_index,
			"to": room_index,
			"from_direction": direction_name,
			"to_direction": _opposite_direction(direction_name)
		})
		growth_door_counts[parent_index][direction_name] += 1
		var child_door_counts: Dictionary = {"N": 0, "E": 0, "S": 0, "W": 0}
		child_door_counts[_opposite_direction(direction_name)] = 1
		growth_door_counts.append(child_door_counts)
		positions.append(next_position)
		occupied[next_position] = true

	for room_index in range(room_count):
		var room_size := Vector2(
			room_rng.randf_range(760.0, 1000.0),
			room_rng.randf_range(440.0, 560.0)
		)
		rooms.append({
			"index": room_index,
			"grid": positions[room_index],
			"base_size": room_size,
			"size": room_size,
			"doors": [],
			"cleared": false,
			"treasure_reward_claimed": false,
			"treasure_reward_part": "",
			"visited": false,
			"depth": -1,
			"special_type": "normal",
			"archetype": room_rng.randi_range(0, ROOM_NAMES.size() - 1),
			"enemy_types": [],
			"enemy_positions": [],
			"rubble": []
		})

	var connected_pairs: Dictionary = {}
	for connection in spanning_connections:
		_add_connection(
			connection["from"],
			connection["to"],
			connection["from_direction"],
			connection["to_direction"]
		)
		connected_pairs[_pair_key(connection["from"], connection["to"])] = true

	var touching_candidates: Array[Dictionary] = []
	for first_index in range(room_count):
		for second_index in range(first_index + 1, room_count):
			if first_index == room_count - 1 or second_index == room_count - 1:
				continue
			var delta: Vector2i = positions[second_index] - positions[first_index]
			var direction_name := _direction_for_grid_delta(delta)
			if (
				delta in ROOM_LAYOUT_STEPS
				and not connected_pairs.has(_pair_key(first_index, second_index))
				and _can_add_connection(first_index, second_index, direction_name)
			):
				touching_candidates.append({
					"from": first_index,
					"to": second_index,
					"direction": direction_name
				})
	_shuffle_with_run_seed(touching_candidates)
	if not touching_candidates.is_empty():
		var optional_touching_count := room_rng.randi_range(0, touching_candidates.size() - 1)
		for index in range(optional_touching_count):
			var connection: Dictionary = touching_candidates[index]
			var direction_name: String = connection["direction"]
			var first_index: int = connection["from"]
			var second_index: int = connection["to"]
			if _can_add_connection(first_index, second_index, direction_name):
				_add_connection(first_index, second_index, direction_name, _opposite_direction(direction_name))
				connected_pairs[_pair_key(first_index, second_index)] = true

	_assign_door_offsets()
	_resize_rooms_for_door_counts()

	_calculate_room_depths()
	_assign_special_rooms()
	_generate_enemy_placements()
	rooms[0]["visited"] = true


func _make_rubble(room_size: Vector2) -> Array[Vector2]:
	var rubble: Array[Vector2] = []
	for _index in range(18):
		rubble.append(Vector2(
			room_rng.randf_range(-room_size.x * 0.43, room_size.x * 0.43),
			room_rng.randf_range(-room_size.y * 0.4, room_size.y * 0.4)
		))
	return rubble


func _direction_for_grid_delta(delta: Vector2i) -> String:
	if absi(delta.y) >= absi(delta.x):
		return "N" if delta.y < 0 else "S"
	return "E" if delta.x > 0 else "W"


func _rooms_are_adjacent(first_grid: Vector2i, second_grid: Vector2i) -> bool:
	var delta := second_grid - first_grid
	return delta != Vector2i.ZERO and maxi(absi(delta.x), absi(delta.y)) == 1


func _growth_can_add_door(door_counts: Dictionary, direction_name: String) -> bool:
	var connection_count := 0
	for count in door_counts.values():
		connection_count += count
	return (
		connection_count < MAX_ROOM_CONNECTIONS
		and door_counts[direction_name] < MAX_ROOM_DOORS_PER_WALL
	)


func _opposite_direction(direction_name: String) -> String:
	match direction_name:
		"N":
			return "S"
		"E":
			return "W"
		"S":
			return "N"
		_:
			return "E"


func _pair_key(first_index: int, second_index: int) -> String:
	return "%d:%d" % [mini(first_index, second_index), maxi(first_index, second_index)]


func _add_connection(
	from_index: int,
	to_index: int,
	from_direction: String,
	to_direction: String
) -> void:
	if not _rooms_are_adjacent(rooms[from_index]["grid"], rooms[to_index]["grid"]):
		push_error("Generated doorways must connect orthogonally or diagonally adjacent rooms.")
		return
	if not _can_add_connection(from_index, to_index, from_direction):
		push_error("Generated room exceeded its doorway or connection limit.")
		return
	var connection_id := next_connection_id
	next_connection_id += 1
	rooms[from_index]["doors"].append({
		"target": to_index,
		"direction": from_direction,
		"offset": 0.0,
		"connection_id": connection_id
	})
	rooms[to_index]["doors"].append({
		"target": from_index,
		"direction": to_direction,
		"offset": 0.0,
		"connection_id": connection_id
	})


func _door_count(room_index: int, direction_name: String) -> int:
	var count := 0
	for door in rooms[room_index]["doors"]:
		if door["direction"] == direction_name:
			count += 1
	return count


func _can_add_connection(from_index: int, to_index: int, from_direction: String) -> bool:
	var to_direction := _opposite_direction(from_direction)
	return (
		rooms[from_index]["doors"].size() < MAX_ROOM_CONNECTIONS
		and rooms[to_index]["doors"].size() < MAX_ROOM_CONNECTIONS
		and _door_count(from_index, from_direction) < MAX_ROOM_DOORS_PER_WALL
		and _door_count(to_index, to_direction) < MAX_ROOM_DOORS_PER_WALL
	)


func _shuffle_with_run_seed(items: Array) -> void:
	for index in range(items.size() - 1, 0, -1):
		var swap_index := room_rng.randi_range(0, index)
		var item = items[index]
		items[index] = items[swap_index]
		items[swap_index] = item


func _assign_door_offsets() -> void:
	for room_index in range(rooms.size()):
		var room: Dictionary = rooms[room_index]
		for direction_name in ROOM_DIRECTIONS:
			var door_indices: Array[int] = []
			for index in range(room["doors"].size()):
				if room["doors"][index]["direction"] == direction_name:
					door_indices.append(index)
			door_indices.sort_custom(
				func(first_index: int, second_index: int) -> bool:
					var first_grid: Vector2i = rooms[room["doors"][first_index]["target"]]["grid"]
					var second_grid: Vector2i = rooms[room["doors"][second_index]["target"]]["grid"]
					if direction_name == "N" or direction_name == "S":
						return first_grid.x < second_grid.x
					return first_grid.y < second_grid.y
			)
			for index in range(door_indices.size()):
				var offset := 0.0
				if door_indices.size() > 1:
					offset = lerpf(-0.36, 0.36, float(index) / float(door_indices.size() - 1))
				room["doors"][door_indices[index]]["offset"] = offset
		rooms[room_index] = room


func _resize_rooms_for_door_counts() -> void:
	for room_index in range(rooms.size()):
		var room: Dictionary = rooms[room_index]
		var double_width := _door_count(room_index, "N") >= 2 or _door_count(room_index, "S") >= 2
		var double_height := _door_count(room_index, "E") >= 2 or _door_count(room_index, "W") >= 2
		var base_size: Vector2 = room["base_size"]
		room["size"] = Vector2(
			base_size.x * (2.0 if double_width else 1.0),
			base_size.y * (2.0 if double_height else 1.0)
		)
		room["rubble"] = _make_rubble(room["size"])
		rooms[room_index] = room


func _calculate_room_depths() -> void:
	rooms[0]["depth"] = 0
	var pending: Array[int] = [0]
	while not pending.is_empty():
		var room_index: int = pending.pop_front()
		var depth: int = rooms[room_index]["depth"]
		for door in rooms[room_index]["doors"]:
			var neighbor_index: int = door["target"]
			if rooms[neighbor_index]["depth"] < 0:
				rooms[neighbor_index]["depth"] = depth + 1
				pending.append(neighbor_index)


func _assign_special_rooms() -> void:
	var candidates: Array[int] = []
	for room_index in range(1, rooms.size()):
		candidates.append(room_index)
	candidates.sort_custom(
		func(first_index: int, second_index: int) -> bool:
			if rooms[first_index]["depth"] == rooms[second_index]["depth"]:
				return first_index < second_index
			return rooms[first_index]["depth"] > rooms[second_index]["depth"]
	)
	rooms[candidates[0]]["special_type"] = "exit"
	if candidates.size() > 1:
		var content_room_index: int = candidates[1]
		match room_rng.randi_range(0, 2):
			0:
				rooms[content_room_index]["special_type"] = "challenge"
			1:
				rooms[content_room_index]["special_type"] = "treasure"


func _generate_enemy_placements() -> void:
	for room_index in range(rooms.size()):
		var room: Dictionary = rooms[room_index]
		var enemy_count := mini(5, 2 + int(room["depth"]) / 2) * 2 + _extra_bugs()
		var enemy_types: Array[EnemyStats] = []
		var enemy_positions: Array[Vector2] = []
		var room_size: Vector2 = room["size"]
		for enemy_index in range(enemy_count):
			enemy_types.append(_roll_enemy_type(room["depth"], generating_floor, enemy_types))
			var spawn_position := _choose_enemy_position(enemy_positions, room_size)
			enemy_positions.append(spawn_position)
		room["enemy_types"] = enemy_types
		room["enemy_positions"] = enemy_positions
		room["starting_enemy_count"] = enemy_count
		room["encounter_stage"] = 0
		room["stage_enemy_count"] = enemy_count
		room["reinforcement_waves_spawned"] = 0
		room["reinforcement_wave_limit"] = room_rng.randi_range(1, 2)
		if room["special_type"] == "challenge":
			room["reinforcement_wave_limit"] += CHALLENGE_EXTRA_WAVES
		rooms[room_index] = room


func _extra_bugs() -> int:
	return COOP_EXTRA_BUGS * (party_size - 1)


# Counts the leaves that are here now, so bugs get easier as soon as someone leaves.
func _coop_toughness() -> float:
	return 1.0 + COOP_HEALTH * (coop.leaf_count() - 1) if coop != null else 1.0


# others are the bugs already chosen for the same room.
func _roll_enemy_type(depth: int, on_floor: int, others: Array[EnemyStats]) -> EnemyStats:
	var deeper := DEEPER_BUGS.filter(
		func(bug: Dictionary) -> bool:
			return on_floor >= bug["floor"] and others.count(bug["stats"]) < bug["limit"]
	)
	if not deeper.is_empty() and room_rng.randf() < DEEPER_BUG_CHANCE:
		return deeper[room_rng.randi_range(0, deeper.size() - 1)]["stats"]
	var rot_chance := ROT_SLUG_CHANCE if depth > 0 else 0.0
	var roll := room_rng.randf()
	if roll < rot_chance:
		return ROT_SLUG_STATS
	if roll < rot_chance + 0.24 + float(depth) * 0.08:
		return caterpillar_stats
	return woodlouse_stats


func _spawn_boss() -> void:
	var boss_id: String = rooms[current_room_index].get("boss", "borer")
	var boss := _add_boss(boss_id)
	boss.stats.max_health = roundi(boss.stats.max_health * _coop_toughness())
	boss.current_health = boss.stats.max_health
	if coop != null:
		coop.on_bug_added(boss, _bug_kinds().find(BOSSES[boss_id]), boss.position, false, 0)


func _add_boss(boss_id: String, puppet_id := 0) -> PrototypeEnemy:
	var boss_stats: EnemyStats = BOSSES[boss_id]
	var boss: PrototypeEnemy = boss_stats.behavior.new()
	boss.name = boss_id.capitalize()
	boss.base_stats = boss_stats
	boss.set_meta("encounter_stage", 0)
	boss.defeated.connect(enemy_defeated.emit)
	boss.defeated.connect(count_unbroken_kill)
	if boss.has_signal("summon_requested"):
		boss.connect("summon_requested", _on_boss_summon)
	var room_size: Vector2 = rooms[current_room_index]["size"]
	boss.arena = Rect2(-room_size * 0.5, room_size).grow(-BOSS_WALL_MARGIN)
	boss.puppet = puppet_id > 0
	boss.net_id = puppet_id
	add_child(boss)
	active_boss = boss
	return boss


# Every bug there is, in an order both players share.
func _bug_kinds() -> Array[EnemyStats]:
	return [
		woodlouse_stats, caterpillar_stats, ROT_SLUG_STATS, APHID_STATS, PILL_BUG_STATS,
		ANTLION_STATS, BOMBARDIER_STATS, CICADA_STATS, BOSSES["centipede"], BOSSES["borer"],
	]


# A copy of a bug that lives on the host's computer. See coop_room.gd for the arguments.
func add_puppet(told: Array) -> PrototypeEnemy:
	var kinds := _bug_kinds()
	var kind := int(told[1])
	if kind < 0 or kind >= kinds.size():
		return null
	var bug: PrototypeEnemy
	if BOSSES.values().has(kinds[kind]):
		bug = _add_boss(BOSSES.find_key(kinds[kind]), int(told[0]))
	else:
		bug = _add_enemy(kinds[kind], told[2], bool(told[3]), int(told[4]), int(told[5]), int(told[0]))
	bug.stats.max_health = int(told[6])
	bug.stats.attack_damage = int(told[7])
	bug.current_health = bug.stats.max_health
	return bug


func _on_boss_summon(boss_position: Vector2) -> void:
	for index in range(2):
		var offset := Vector2(-90.0 if index == 0 else 90.0, 0.0)
		# Deferred: the summon happens while the sword is still walking the child list.
		_spawn_enemy.call_deferred(woodlouse_stats, boss_position + offset, true, index + 1, 0)


func _choose_enemy_position(
	existing_positions: Array[Vector2],
	room_size: Vector2
) -> Vector2:
	for _attempt in range(64):
		var candidate := Vector2(
			room_rng.randf_range(-room_size.x * 0.36, room_size.x * 0.36),
			room_rng.randf_range(-room_size.y * 0.32, room_size.y * 0.32)
		)
		if candidate.length() < 170.0:
			continue
		var separated := true
		for existing_position in existing_positions:
			if candidate.distance_to(existing_position) < 105.0:
				separated = false
				break
		if separated:
			return candidate
	return Vector2(room_size.x * 0.32, -room_size.y * 0.28)


func _spawn_room_enemies() -> void:
	hurt_this_fight = false
	if coop != null:
		# The host lets the bugs out once both leaves are here.
		coop.arrive()
	else:
		spawn_room_bugs()


func spawn_room_bugs() -> void:
	var room: Dictionary = rooms[current_room_index]
	if room["cleared"]:
		return
	room["encounter_stage"] = 0
	room["stage_enemy_count"] = room["starting_enemy_count"]
	room["reinforcement_waves_spawned"] = 0
	rooms[current_room_index] = room
	if room.get("has_boss", false):
		_spawn_boss()
		return
	var enemy_types: Array = room["enemy_types"]
	var enemy_positions: Array = room["enemy_positions"]
	for index in range(enemy_types.size()):
		_spawn_enemy(enemy_types[index], enemy_positions[index], false, index + 1, 0)


func _spawn_enemy(
	enemy_stats: EnemyStats,
	spawn_position: Vector2,
	falls_in: bool,
	number: int,
	encounter_stage: int
) -> void:
	falls_in = falls_in and not enemy_stats.arrives_buried
	var enemy := _add_enemy(enemy_stats, spawn_position, falls_in, number, encounter_stage)
	var floors_down := floor_number - 1
	var toughness := (1.0 + FLOOR_HEALTH_SCALING * floors_down) * _coop_toughness()
	enemy.stats.max_health = roundi(enemy.stats.max_health * toughness)
	enemy.stats.attack_damage = roundi(enemy.stats.attack_damage * (1.0 + FLOOR_DAMAGE_SCALING * floors_down))
	enemy.current_health = enemy.stats.max_health
	if coop != null:
		coop.on_bug_added(enemy, _bug_kinds().find(enemy_stats), spawn_position, falls_in, number)


func _add_enemy(
	enemy_stats: EnemyStats,
	spawn_position: Vector2,
	falls_in: bool,
	number: int,
	encounter_stage: int,
	puppet_id := 0
) -> PrototypeEnemy:
	var behavior: GDScript = enemy_stats.behavior if enemy_stats.behavior != null else PrototypeEnemy
	var enemy: PrototypeEnemy = behavior.new()
	var room_size: Vector2 = rooms[current_room_index]["size"]
	enemy.arena = Rect2(-room_size * 0.5, room_size).grow(-BUG_WALL_MARGIN)
	enemy.name = "%s_%d" % [enemy_stats.display_name, number]
	enemy.base_stats = enemy_stats
	enemy.position = spawn_position - Vector2(0.0, 100.0) if falls_in else spawn_position
	enemy.set_meta("encounter_stage", encounter_stage)
	if falls_in:
		enemy.scale = Vector2(0.72, 0.72)
	enemy.defeated.connect(enemy_defeated.emit)
	enemy.defeated.connect(count_unbroken_kill)
	enemy.puppet = puppet_id > 0
	enemy.net_id = puppet_id
	add_child(enemy)
	if falls_in:
		var landing := enemy.create_tween()
		if not enemy.puppet:
			var fall := landing.tween_property(enemy, "position", spawn_position, 0.32)
			fall.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		landing.parallel().tween_property(enemy, "scale", Vector2.ONE, 0.2)
	return enemy


func _active_enemy_count() -> int:
	var count := 0
	for child in get_children():
		if child is PrototypeEnemy and not child.is_queued_for_deletion():
			count += 1
	return count


func _active_enemy_count_for_stage(encounter_stage: int) -> int:
	var count := 0
	for child in get_children():
		if (
			child is PrototypeEnemy
			and not child.is_queued_for_deletion()
			and int(child.get_meta("encounter_stage", -1)) == encounter_stage
		):
			count += 1
	return count


# Alone, a room without bugs is won. In co-op the bugs may still be on their way.
func room_is_safe() -> bool:
	return bool(rooms[current_room_index]["cleared"]) if coop != null else _active_enemy_count() == 0


func _refresh_room_clear_state() -> void:
	if rooms.is_empty():
		return
	if coop != null and not coop.decides_room():
		queue_redraw()
		return
	var room: Dictionary = rooms[current_room_index]
	if room["reinforcement_waves_spawned"] < room["reinforcement_wave_limit"]:
		var encounter_stage: int = room["encounter_stage"]
		var stage_enemy_count: int = room["stage_enemy_count"]
		var defeated_count := stage_enemy_count - _active_enemy_count_for_stage(encounter_stage)
		var reinforcement_threshold := ceili(float(stage_enemy_count) * 2.0 / 3.0)
		if defeated_count >= reinforcement_threshold:
			_spawn_reinforcement_wave(room)
	if _active_enemy_count() == 0 and not room["cleared"]:
		if coop != null:
			coop.on_cleared()
		clear_current_room()
	queue_redraw()


# Rooms without bugs are cleared by walking in.
func is_fight(room: Dictionary) -> bool:
	return int(room["starting_enemy_count"]) > 0 or room.get("has_boss", false)


func clear_current_room() -> void:
	var room: Dictionary = rooms[current_room_index]
	if room["cleared"]:
		return
	room["cleared"] = true
	if fallen:
		coop.get_up()
	if is_fight(room):
		heal_if_low()
	if int(room["starting_enemy_count"]) > 0 and unlocked_root_skills.has("dew_drop"):
		current_health = mini(stats.max_health, current_health + ceili(stats.max_health * DEW_DROP_HEAL))
	if room["special_type"] == "treasure":
		room["treasure_reward_claimed"] = true
		treasure_room_cleared.emit(current_room_index)
	if room.get("boss", "") == "centipede":
		mid_boss_cleared.emit()
	if room["special_type"] == "challenge":
		challenge_room_cleared.emit(current_room_index)
	room_cleared.emit()


func record_treasure_reward(room_index: int, part_id: String) -> void:
	if (
		room_index < 0
		or room_index >= rooms.size()
		or rooms[room_index]["special_type"] != "treasure"
		or not rooms[room_index]["treasure_reward_claimed"]
		or part_id.is_empty()
	):
		push_error("Cannot record an invalid treasure-room root reward.")
		return
	rooms[room_index]["treasure_reward_part"] = part_id
	queue_redraw()


func _spawn_reinforcement_wave(room: Dictionary) -> void:
	var encounter_stage: int = room["encounter_stage"] + 1
	var enemy_count := room_rng.randi_range(2, 3) + _extra_bugs()
	room["encounter_stage"] = encounter_stage
	room["stage_enemy_count"] = enemy_count
	room["reinforcement_waves_spawned"] += 1
	rooms[current_room_index] = room
	if coop != null:
		coop.on_wave(room)
	var enemy_positions: Array[Vector2] = []
	var present: Array[EnemyStats] = []
	for child in get_children():
		if child is PrototypeEnemy and not child.is_queued_for_deletion():
			enemy_positions.append(child.position)
			present.append(child.base_stats)
	var room_size: Vector2 = room["size"]
	for index in range(enemy_count):
		var enemy_stats := _roll_enemy_type(room["depth"], floor_number, present)
		present.append(enemy_stats)
		var spawn_position := _choose_enemy_position(enemy_positions, room_size)
		enemy_positions.append(spawn_position)
		_spawn_enemy(enemy_stats, spawn_position, true, index + 1, encounter_stage)


func _try_enter_door() -> bool:
	if coop != null and coop.accept_wish():
		return true
	var room: Dictionary = rooms[current_room_index]
	if not room_is_safe() and not debug_doors_unlocked:
		queue_redraw()
		return false
	if (
		room["special_type"] == "exit"
		and player_position.distance_to(Vector2.ZERO) <= EXIT_INTERACTION_RADIUS
	):
		return _ask_to_travel("exit", 0)
	var nearest_door: Dictionary = {}
	var nearest_distance := DOOR_REACH
	for door in room["doors"]:
		var door_position := _door_position(door, room)
		var distance := player_position.distance_to(door_position)
		if distance <= nearest_distance:
			nearest_distance = distance
			nearest_door = door
	if nearest_door.is_empty():
		return false
	return _ask_to_travel("door", nearest_door["connection_id"])


# In co-op everyone has to agree first.
func _ask_to_travel(kind: String, id: int) -> bool:
	if coop != null:
		coop.wish(kind, id)
		return true
	return travel(kind, id)


# kind is "exit", "door" (id is its connection) or "room" (id is the room).
func travel(kind: String, id: int) -> bool:
	match kind:
		"exit":
			if floor_number >= RUN_FLOOR_COUNT:
				_finish_run("victory")
			else:
				floor_choice_pending = true
			queue_redraw()
			return true
		"door":
			return _go_through_door(id)
		"room":
			return _teleport_to_room(id)
	return false


func _go_through_door(connection_id: int) -> bool:
	var nearest_door: Dictionary = {}
	for door in rooms[current_room_index]["doors"]:
		if door["connection_id"] == connection_id:
			nearest_door = door
	if nearest_door.is_empty():
		return false
	var next_room_index: int = nearest_door["target"]
	var destination_door: Dictionary = {}
	for door in rooms[next_room_index]["doors"]:
		if door["connection_id"] == nearest_door["connection_id"]:
			destination_door = door
			break
	if destination_door.is_empty():
		push_error("Room connection is missing its matching doorway.")
		return false
	_clear_active_enemies()
	current_room_index = next_room_index
	rooms[current_room_index]["visited"] = true
	var destination_size: Vector2 = rooms[current_room_index]["size"]
	var destination_direction: String = destination_door["direction"]
	var direction: Vector2 = DIRECTION_VECTORS[destination_direction]
	player_position = _arrival_spot(
		_door_position(destination_door, rooms[current_room_index]) - direction * 76.0, direction.orthogonal().abs()
	)
	var room_limits := destination_size * 0.5 - Vector2(28.0, 28.0)
	player_position.x = clampf(player_position.x, -room_limits.x, room_limits.x)
	player_position.y = clampf(player_position.y, -room_limits.y, room_limits.y)
	player_velocity = Vector2.ZERO
	reset_combat_motion()
	camera.position = player_position
	room_wipe = ROOM_WIPE_TIME
	room_wipe_direction = DIRECTION_VECTORS[nearest_door["direction"]]
	_spawn_room_enemies()
	queue_redraw()
	return true


func _clear_active_enemies() -> void:
	for child in get_children():
		if child is PrototypeEnemy:
			child.queue_free()


func _door_position(door: Dictionary, room: Dictionary) -> Vector2:
	var size: Vector2 = room["size"]
	var direction_name: String = door["direction"]
	var direction: Vector2 = DIRECTION_VECTORS[direction_name]
	var offset: float = door["offset"]
	if direction_name == "N" or direction_name == "S":
		return Vector2(offset * size.x * 0.5, direction.y * size.y * 0.5)
	return Vector2(direction.x * size.x * 0.5, offset * size.y * 0.5)


func _draw() -> void:
	_refresh_layers()
	if fallen:
		_draw_fallen()
	else:
		_draw_player()
	_draw_offscreen_enemy_indicators()


# Each layer is repainted only when something it shows has changed.
func _refresh_layers() -> void:
	var room: Dictionary = rooms[current_room_index]
	var next_backdrop_key := [run_seed, current_room_index]
	if next_backdrop_key != backdrop_key:
		backdrop_key = next_backdrop_key
		backdrop.queue_redraw()
	var next_doors_key := [run_seed, current_room_index, room["cleared"]]
	if next_doors_key != doors_key:
		doors_key = next_doors_key
		doors_layer.queue_redraw()
	hud_layer.position = _hud_origin()
	@warning_ignore("integer_division")
	var hud_tick := Time.get_ticks_msec() / HUD_REDRAW_MSEC
	var next_hud_key := [
		run_seed,
		current_room_index,
		room["cleared"],
		_room_reward_text(),
		current_health,
		stats.max_health,
		debug_doors_unlocked,
		map_expanded,
		_active_enemy_count() == 0,
		_status_text(),
		get_viewport_rect().size,
		camera.zoom,
		hud_tick,
	]
	if next_hud_key != hud_key:
		hud_key = next_hud_key
		hud_layer.queue_redraw()
	wipe_layer.visible = room_wipe > 0.0
	if wipe_layer.visible:
		wipe_layer.position = _hud_origin()
		wipe_layer.queue_redraw()
	# With an owner listening, the owner shows how the run ended.
	overlay_layer.visible = floor_choice_pending or (run_complete and run_ended.get_connections().is_empty())
	if overlay_layer.visible:
		overlay_layer.queue_redraw()


func _hud_origin() -> Vector2:
	return camera.get_screen_center_position() - get_viewport_rect().size / camera.zoom * 0.5


func _draw_room_wipe() -> void:
	var area := get_viewport_rect().size / camera.zoom
	var reach := 150.0 / camera.zoom.x
	var along := room_wipe_direction
	var across := along.orthogonal().abs()
	var length := absf(area.dot(along))
	var gone := (1.0 - room_wipe / ROOM_WIPE_TIME) * (length + reach)
	# The dark side starts here, and the soft edge trails behind it.
	var edge := area * 0.5 + along * (gone - length * 0.5)
	var half_side := across * area.dot(across) * 0.5
	var far := along * (length + reach)
	wipe_layer.draw_colored_polygon(
		PackedVector2Array([edge - half_side, edge + half_side, edge + half_side + far, edge - half_side + far]),
		HudArt.SHADOW
	)
	HudArt.fade(wipe_layer, edge - half_side, edge + half_side, -along * reach, HudArt.SHADOW, 57)


func _draw_backdrop() -> void:
	var room: Dictionary = rooms[current_room_index]
	var room_size: Vector2 = room["size"]
	var half_size := room_size * 0.5
	var batch := PixelArt.RectBatch.new()
	batch.rect(Rect2(-room_size, room_size * 2.0), Color("#10191d"))
	var floor_color := _floor_color(int(room["archetype"]))
	batch.rect(Rect2(-half_size, room_size), floor_color)
	_draw_floor_detail(batch, half_size, floor_color)

	var rubble: Array = room["rubble"]
	for index in range(rubble.size()):
		_draw_stone(batch, rubble[index], 3.0 + float(index % 3) * 2.0)

	if room["special_type"] == "exit":
		batch.flush(backdrop)
		_draw_special_room_icon(backdrop, "exit", Vector2.ZERO, 1.0)

	for direction_name in ["N", "E", "S", "W"]:
		var door_offsets: Array[float] = []
		for door in room["doors"]:
			if door["direction"] == direction_name:
				door_offsets.append(door["offset"])
		_draw_room_wall(batch, direction_name, door_offsets, room_size)
	batch.flush(backdrop)


func _draw_doors() -> void:
	var room: Dictionary = rooms[current_room_index]
	for door in room["doors"]:
		_draw_burrow(doors_layer, door["direction"], _door_position(door, room), room["cleared"])


func _draw_offscreen_enemy_indicators() -> void:
	for child in get_children():
		if child is PrototypeEnemy and not child.is_queued_for_deletion():
			_point_offscreen(child.position, Color("#f06b68"))
	if coop != null:
		for partner in coop.partners.values():
			_point_offscreen(partner.player_position, partner.name_color)


# An arrow at the edge of the view towards something outside it.
func _point_offscreen(target: Vector2, color: Color) -> void:
	if not _is_enemy_offscreen(target):
		return
	var indicator_scale := 1.0 / camera.zoom.x
	var direction := (target - camera.get_screen_center_position()).normalized()
	var tip := _offscreen_indicator_position(target)
	var base := tip - direction * ENEMY_INDICATOR_LENGTH * indicator_scale
	var side := direction.orthogonal() * ENEMY_INDICATOR_HALF_WIDTH * indicator_scale
	draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), color)


func _is_enemy_offscreen(enemy_position: Vector2) -> bool:
	var visible_size := get_viewport_rect().size / camera.zoom
	var camera_center := camera.get_screen_center_position()
	var offset := enemy_position - camera_center
	return (
		absf(offset.x) > visible_size.x * 0.5
		or absf(offset.y) > visible_size.y * 0.5
	)


func _offscreen_indicator_position(enemy_position: Vector2) -> Vector2:
	var visible_size := get_viewport_rect().size / camera.zoom
	var camera_center := camera.get_screen_center_position()
	var direction := (enemy_position - camera_center).normalized()
	var edge := visible_size * 0.5 - Vector2(ENEMY_INDICATOR_MARGIN, ENEMY_INDICATOR_MARGIN) / camera.zoom.x
	var x_scale := edge.x / absf(direction.x) if not is_zero_approx(direction.x) else INF
	var y_scale := edge.y / absf(direction.y) if not is_zero_approx(direction.y) else INF
	return camera_center + direction * minf(x_scale, y_scale)


func _floor_color(archetype: int) -> Color:
	match archetype:
		0:
			return Color("#344238")
		1:
			return Color("#373d32")
		2:
			return Color("#353a3d")
		_:
			return Color("#303e3b")


# A repeatable scatter value for a spot, so details stay put between frames.
func _speck(x: int, y: int) -> int:
	return absi(hash(Vector2i(x, y)))


func _draw_floor_detail(batch: PixelArt.RectBatch, half_size: Vector2, floor_color: Color) -> void:
	for x in range(int(-half_size.x), int(half_size.x) - 40, 40):
		for y in range(int(-half_size.y), int(half_size.y) - 40, 40):
			var value := _speck(x, y)
			if value % 3 == 0:
				continue
			var spot := Vector2(x + value % 32, y + (value >> 6) % 32)
			var shade := floor_color.darkened(0.16) if value % 2 == 0 else floor_color.lightened(0.07)
			batch.rect(Rect2(spot, Vector2(6.0, 2.0)), shade)
			batch.rect(Rect2(spot + Vector2(2.0, 2.0), Vector2(2.0, 2.0)), shade)
	# Soft shade where the floor meets the walls.
	for band in range(3):
		var shadow := Color(0.0, 0.0, 0.0, 0.14)
		var depth := 10.0 * (band + 1)
		batch.rect(Rect2(-half_size.x, -half_size.y, half_size.x * 2.0, depth + 10.0), shadow)
		batch.rect(Rect2(-half_size.x, -half_size.y, depth, half_size.y * 2.0), shadow)
		batch.rect(Rect2(half_size.x - depth, -half_size.y, depth, half_size.y * 2.0), shadow)


func _draw_stone(batch: PixelArt.RectBatch, center: Vector2, size: float) -> void:
	var corner := center.snappedf(2.0) - Vector2(size, size * 0.5)
	batch.rect(Rect2(corner + Vector2(0.0, size), Vector2(size * 2.0 + 2.0, 4.0)), Color(0.0, 0.0, 0.0, 0.25))
	batch.rect(Rect2(corner - Vector2(0.0, 2.0), Vector2(size * 2.0, size + 4.0)), WALL_OUTLINE_COLOR)
	batch.rect(Rect2(corner - Vector2(2.0, 0.0), Vector2(size * 2.0 + 4.0, size)), WALL_OUTLINE_COLOR)
	batch.rect(Rect2(corner, Vector2(size * 2.0, size)), Color("#59665e"))
	batch.rect(Rect2(corner, Vector2(size, 2.0)), Color("#87968a"))


func _draw_room_wall(batch: PixelArt.RectBatch, direction_name: String, door_offsets: Array[float], room_size: Vector2) -> void:
	var half_size := room_size * 0.5
	var horizontal := direction_name == "N" or direction_name == "S"
	var half_tangent := half_size.x if horizontal else half_size.y
	var wall_centers: Array[float] = []
	for offset in door_offsets:
		wall_centers.append(offset * half_tangent)
	wall_centers.sort()
	# Side walls run up past the far wall's face to close the corners.
	var start := -half_tangent - (0.0 if horizontal else WALL_FACE_HEIGHT)
	for center in wall_centers:
		var gap_start := maxf(start, center - DOOR_GAP_HALF_WIDTH)
		var gap_end := minf(half_tangent, center + DOOR_GAP_HALF_WIDTH)
		_draw_wall_segment(batch, direction_name, start, gap_start, half_size)
		start = maxf(start, gap_end)
	_draw_wall_segment(batch, direction_name, start, half_tangent, half_size)


func _draw_wall_segment(batch: PixelArt.RectBatch, direction_name: String, start: float, finish: float, half_size: Vector2) -> void:
	if finish <= start:
		return
	match direction_name:
		"N":
			_draw_wall_face(batch, start, finish, -half_size.y)
		"S":
			var area := Rect2(start, half_size.y - 8.0, finish - start, WALL_TOP_WIDTH)
			batch.rect(area.grow(2.0), WALL_OUTLINE_COLOR)
			batch.rect(area, WALL_TOP_COLOR)
			batch.rect(Rect2(area.position, Vector2(area.size.x, 4.0)), WALL_RIM_COLOR)
		"E", "W":
			var x := half_size.x - 8.0 if direction_name == "E" else -half_size.x - 14.0
			var area := Rect2(x, start, WALL_TOP_WIDTH, finish - start)
			batch.rect(area.grow(2.0), WALL_OUTLINE_COLOR)
			batch.rect(area, WALL_TOP_COLOR)
			var rim_x := x if direction_name == "E" else x + WALL_TOP_WIDTH - 4.0
			batch.rect(Rect2(rim_x, start, 4.0, finish - start), WALL_RIM_COLOR)


# Layered soil seen from the front, with buried stones and dangling roots.
func _draw_wall_face(batch: PixelArt.RectBatch, start: float, finish: float, floor_edge: float) -> void:
	var top := floor_edge + 10.0 - WALL_FACE_HEIGHT
	var width := finish - start
	batch.rect(Rect2(start, top - 14.0, width, WALL_FACE_HEIGHT + 14.0).grow(2.0), WALL_OUTLINE_COLOR)
	batch.rect(Rect2(start, top, width, WALL_FACE_HEIGHT), Color("#3b2d22"))
	batch.rect(Rect2(start, top + 20.0, width, 18.0), Color("#33261d"))
	batch.rect(Rect2(start, top + 38.0, width, 18.0), Color("#281e18"))
	for x in range(int(start), int(finish) - 16, 24):
		var value := _speck(x, int(top))
		var stone := Vector2(x + value % 10, top + 12.0 + (value >> 5) % 34)
		if value % 3 == 0:
			batch.rect(Rect2(stone, Vector2(8.0, 6.0)), Color("#57493a"))
			batch.rect(Rect2(stone, Vector2(6.0, 2.0)), Color("#77664f"))
		elif value % 7 == 1:
			var length := 14 + (value >> 9) % 22
			for step in range(0, length, 4):
				var sway := 2.0 if (step >> 2) % 3 == 1 else 0.0
				batch.rect(Rect2(x + sway, top + step, 3.0, 4.0), Color("#a8835a"))
	# The lip of soil overhead.
	batch.rect(Rect2(start, top - 14.0, width, 14.0), WALL_TOP_COLOR)
	batch.rect(Rect2(start, top - 2.0, width, 4.0), WALL_RIM_COLOR)


# A dug tunnel mouth. Thorny roots bar it until the room is cleared.
func _draw_burrow(canvas: CanvasItem, direction_name: String, center: Vector2, cleared: bool) -> void:
	var signal_color := Color("#8abf87") if cleared else Color("#d3a66a")
	canvas.draw_set_transform(center, 0.0, Vector2(1.0, 0.55))
	canvas.draw_circle(Vector2.ZERO, 34.0, Color(signal_color, 0.2))
	canvas.draw_set_transform(Vector2.ZERO)
	var horizontal := direction_name == "N" or direction_name == "S"
	var across := Vector2.RIGHT if horizontal else Vector2.DOWN
	if direction_name == "N":
		var face := PixelArt.RectBatch.new()
		_draw_wall_face(face, center.x - DOOR_GAP_HALF_WIDTH, center.x + DOOR_GAP_HALF_WIDTH, center.y)
		face.flush(canvas)
		var base := center + Vector2(0.0, 10.0)
		# Stacked slabs give a stepped, pixel arch.
		var arch := [[52.0, 30.0], [46.0, 40.0], [38.0, 48.0], [26.0, 54.0]]
		for slab in arch:
			canvas.draw_rect(Rect2(base.x - slab[0], base.y - slab[1], slab[0] * 2.0, slab[1]), Color("#a8835a"))
		for slab in arch:
			var half: float = slab[0] - 8.0
			canvas.draw_rect(Rect2(base.x - half, base.y - slab[1] + 8.0, half * 2.0, slab[1] - 8.0), Color("#07100e"))
	else:
		var outward: Vector2 = DIRECTION_VECTORS[direction_name]
		var depth := Vector2(absf(outward.x), absf(outward.y)) * 26.0
		var mouth := Vector2(52.0, 14.0) if horizontal else Vector2(14.0, 52.0)
		canvas.draw_rect(Rect2(center + outward * 8.0 - mouth, mouth * 2.0).abs(), Color("#07100e"))
		for side in [-1.0, 1.0]:
			var post: Vector2 = center + across * 52.0 * side
			canvas.draw_rect(Rect2(post - Vector2(8.0, 8.0) - depth * 0.25, Vector2(16.0, 16.0) + depth * 0.5), Color("#a8835a"))
	if not cleared:
		for bar in [-24.0, 0.0, 24.0]:
			var foot: Vector2 = center + across * bar
			var reach := Vector2(0.0, -34.0) if direction_name == "N" else Vector2(-across.y, across.x) * 10.0
			var from := foot + (Vector2(0.0, 8.0) if direction_name == "N" else -reach)
			var to := foot + reach
			canvas.draw_line(from, to, WALL_OUTLINE_COLOR, 8.0)
			canvas.draw_line(from, to, Color("#8c5a3c"), 4.0)
			canvas.draw_rect(Rect2(from.lerp(to, 0.5) - Vector2(2.0, 2.0), Vector2(6.0, 4.0)), signal_color)


func _room_reward_text() -> String:
	var room: Dictionary = rooms[current_room_index]
	match room["special_type"]:
		"treasure":
			var reward_part: String = room["treasure_reward_part"]
			return (
				"ROOT SECTION EARNED: " + reward_part.capitalize()
				if not reward_part.is_empty()
				else "CLEAR THIS ROOM TO EARN A ROOT SECTION"
			)
		"challenge":
			if room["cleared"]:
				return "CHALLENGE WON"
			return "CHALLENGE, WAVE %d OF %d: WIN TO PICK A ROOT" % [
				int(room["reinforcement_waves_spawned"]) + 1,
				int(room["reinforcement_wave_limit"]) + 1,
			]
	return ""


# Painted in screen-corner coordinates; the layer itself follows the camera.
func _draw_room_hud() -> void:
	var font := ThemeDB.fallback_font
	var visible_size := get_viewport_rect().size / camera.zoom
	var room: Dictionary = rooms[current_room_index]
	var ui_scale := 1.25 / camera.zoom.x
	var unit := 1.0 / camera.zoom.x
	_draw_health_hud(Vector2(16.0, 16.0) * unit, unit)
	if tree_combat.has_ability():
		_draw_ability_hud(Rect2(Vector2(16.0, 62.0) / camera.zoom.x, Vector2(164.0, 22.0) * ui_scale), unit)
	var reward_text := _room_reward_text()
	if not reward_text.is_empty():
		var reward_position := Vector2(20.0, 112.0 if tree_combat.has_ability() else 78.0) / camera.zoom.x
		# Outlined because it can sit over a doorway.
		hud_layer.draw_string_outline(
			font, reward_position, reward_text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			roundi(10.0 * ui_scale), roundi(5.0 * unit), Color("#08110f")
		)
		hud_layer.draw_string(
			font,
			reward_position,
			reward_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			roundi(10.0 * ui_scale),
			Color("#e8c98c")
		)
	var status := _status_text()
	var viewport_size := get_viewport_rect().size
	var status_width := font.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(12.0 * ui_scale)).x
	RootArt.frame(hud_layer, Rect2(Vector2(12.0, viewport_size.y - 52.0) * unit, Vector2(status_width + 24.0 * unit, 36.0 * unit)), unit)
	hud_layer.draw_string(
		font,
		Vector2(24.0, viewport_size.y - 28.0) / camera.zoom.x,
		status,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		roundi(12.0 * ui_scale),
		Color("#e8c98c")
	)
	_draw_boss_bar(unit)
	_draw_room_map(visible_size)


# A wide bar above the status line, with a notch where the boss changes its fight.
func _draw_boss_bar(unit: float) -> void:
	if not is_instance_valid(active_boss) or active_boss.is_queued_for_deletion():
		return
	var screen := get_viewport_rect().size
	var width := minf(460.0, screen.x - 40.0)
	var bar := Rect2(Vector2((screen.x - width) * 0.5, screen.y - 96.0) * unit, Vector2(width, 26.0) * unit)
	RootArt.frame(hud_layer, bar, unit)
	var inner := bar.grow(-6.0 * unit)
	var ratio := clampf(float(active_boss.current_health) / active_boss.stats.max_health, 0.0, 1.0)
	HudArt.meter(hud_layer, inner, ratio, Color("#2a1614"), Color("#c4443a"), unit)
	hud_layer.draw_rect(Rect2(inner.get_center().x - unit, inner.position.y, 2.0 * unit, inner.size.y), Color("#e8cf82"))
	var name_position := bar.position - Vector2(0.0, 8.0 * unit)
	var boss_name: String = active_boss.stats.display_name.to_upper()
	hud_layer.draw_string_outline(ThemeDB.fallback_font, name_position, boss_name, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, roundi(15.0 * unit), roundi(5.0 * unit), Color("#08110f"))
	hud_layer.draw_string(ThemeDB.fallback_font, name_position, boss_name, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, roundi(15.0 * unit), Color("#f3e3b3"))


func _status_text() -> String:
	var note: String = coop.status_note() if coop != null else ""
	if note != "":
		return note
	var room: Dictionary = rooms[current_room_index]
	var interact_key := GameSettings.binding_text("interact").to_upper()
	var status := "DEFEAT ALL THREATS TO OPEN THE DOORS" if not room_is_safe() else "DOORWAYS OPEN  -  WALK TO A GLOWING DOOR AND PRESS %s" % interact_key
	if debug_doors_unlocked:
		status = "DEBUG DOORS ENABLED  -  PRESS %s AT ANY CONNECTED DOOR" % interact_key
	elif room["special_type"] == "exit" and player_position.distance_to(Vector2.ZERO) <= EXIT_INTERACTION_RADIUS:
		status = "EXIT STAIRS  -  PRESS %s TO CONTINUE DEEPER" % interact_key
	elif _all_rooms_cleared():
		status = "ALL CHAMBERS CLEARED  -  FIND THE EXIT STAIRS"
	return status


func _draw_overlay() -> void:
	if floor_choice_pending:
		_draw_floor_choice_overlay()
	elif run_complete:
		_draw_run_complete_overlay()


func _draw_health_hud(corner: Vector2, unit: float) -> void:
	var bar := Rect2(corner, Vector2(300.0, 34.0) * unit)
	RootArt.frame(hud_layer, bar, unit)
	var inner := bar.grow(-6.0 * unit)
	var ratio := clampf(float(current_health) / maxf(1.0, stats.max_health), 0.0, 1.0)
	# Green when healthy, turning amber and then red.
	var fill := Color("#d9584c").lerp(Color("#e3b04b"), clampf(ratio * 2.0, 0.0, 1.0))
	fill = fill.lerp(Color("#63c46c"), clampf(ratio * 2.0 - 1.0, 0.0, 1.0))
	HudArt.meter(hud_layer, inner, ratio, Color("#1b2422"), fill, unit)
	var text := "%d / %d" % [current_health, stats.max_health]
	var text_position := inner.position + Vector2(0.0, 17.0) * unit
	hud_layer.draw_string_outline(ThemeDB.fallback_font, text_position, text, HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, roundi(15.0 * unit), roundi(5.0 * unit), Color("#08110f"))
	hud_layer.draw_string(ThemeDB.fallback_font, text_position, text, HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, roundi(15.0 * unit), Color.WHITE)


# The ability's key and name over a bar that fills as it recharges.
func _draw_ability_hud(area: Rect2, unit: float) -> void:
	var charge: float = tree_combat.ability_charge()
	var ready := charge >= 1.0
	HudArt.card(hud_layer, area, Color("#26332e"), Color("#c79af0") if ready else Color("#4a3a2b"), 1.0, unit)
	HudArt.meter(hud_layer, area.grow(-3.0 * unit), charge, Color("#1b2422"), Color("#7d5a94") if ready else Color("#4d3f59"), unit)
	var text := "[%s]  %s" % [GameSettings.binding_text("ability").to_upper(), str(tree["ability"]["name"]).to_upper()]
	if not ready:
		text += "  %ds" % ceili(tree_combat.ability_cooldown)
	hud_layer.draw_string(
		ThemeDB.fallback_font, area.position + Vector2(8.0, 18.5) * unit, text,
		HORIZONTAL_ALIGNMENT_LEFT, area.size.x - 12.0 * unit, roundi(12.5 * unit),
		Color.WHITE if ready else Color("#b9adc4")
	)


func _room_map_layout(hud_origin: Vector2, visible_size: Vector2) -> Dictionary:
	var ui_scale := _room_map_scale()
	var grid_min := Vector2i(99, 99)
	var grid_max := Vector2i(-99, -99)
	var max_room_map_size := Vector2.ZERO
	for room in rooms:
		var position: Vector2i = room["grid"]
		grid_min.x = mini(grid_min.x, position.x)
		grid_min.y = mini(grid_min.y, position.y)
		grid_max.x = maxi(grid_max.x, position.x)
		grid_max.y = maxi(grid_max.y, position.y)
		var room_map_size := _room_map_box_size(room, ui_scale)
		max_room_map_size.x = maxf(max_room_map_size.x, room_map_size.x)
		max_room_map_size.y = maxf(max_room_map_size.y, room_map_size.y)
	var map_spacing := 68.0 * ui_scale
	var map_size := (
		Vector2(grid_max - grid_min) * map_spacing
		+ max_room_map_size
		+ Vector2(24.0, 48.0) * ui_scale
	)
	var map_origin := (
		hud_origin
		+ Vector2(visible_size.x - map_size.x, 0.0)
		+ Vector2(-28.0, 26.0) / camera.zoom.x
	)
	var center_origin := (
		map_origin
		+ Vector2(max_room_map_size.x * 0.5 + 12.0 * ui_scale, 32.0 * ui_scale + max_room_map_size.y * 0.5)
	)
	var rects: Array[Rect2] = []
	for room in rooms:
		var center := center_origin + Vector2(room["grid"] - grid_min) * map_spacing
		var room_map_size := _room_map_box_size(room, ui_scale)
		rects.append(Rect2(center - room_map_size * 0.5, room_map_size))
	return {"origin": map_origin, "rects": rects}


func _draw_room_map(visible_size: Vector2) -> void:
	var ui_scale := _room_map_scale()
	var layout := _room_map_layout(Vector2.ZERO, visible_size)
	var map_origin: Vector2 = layout["origin"]
	var rects: Array[Rect2] = layout["rects"]
	var font := ThemeDB.fallback_font
	var map_key := GameSettings.binding_text("room_map").to_upper()
	var map_label := "ROOM MAP  [%s]" % map_key if map_expanded else "ROOM MAP  [%s: EXPAND]" % map_key
	if _active_enemy_count() == 0:
		map_label += "  CLICK TO TRAVEL"
	var bounds := Rect2(
		map_origin - Vector2(0.0, 12.0 * ui_scale),
		font.get_string_size(map_label, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(12.0 * ui_scale))
	)
	for rect in rects:
		bounds = bounds.merge(rect)
	RootArt.frame(hud_layer, bounds.grow(10.0 * ui_scale), 1.0 / camera.zoom.x)
	hud_layer.draw_string(font, map_origin, map_label, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(12.0 * ui_scale), Color("#c7d8c6"))
	for room in rooms:
		var center := rects[room["index"]].get_center()
		for door in room["doors"]:
			var neighbor_index: int = door["target"]
			if neighbor_index > room["index"]:
				var connection_points := _room_map_connection_points(center, rects[neighbor_index].get_center())
				for point_index in range(connection_points.size() - 1):
					hud_layer.draw_line(
						connection_points[point_index],
						connection_points[point_index + 1],
						Color("#74857a"),
						3.0 * ui_scale
					)
	for room in rooms:
		var map_rect := rects[room["index"]]
		var center := map_rect.get_center()
		var room_map_size := map_rect.size
		var room_color := Color("#e4bd76")
		if room["cleared"]:
			room_color = Color("#82bd91")
		elif not room["visited"]:
			room_color = Color("#56635c")
		HudArt.card(hud_layer, map_rect, room_color, room_color.lightened(0.3), 1.0, ui_scale * 0.6, 4.0)
		_draw_special_room_icon(hud_layer, room["special_type"], center, ui_scale)
		if int(room["index"]) == current_room_index:
			HudArt.card(hud_layer, map_rect.grow(3.0 * ui_scale), Color("#72d6bc", 0.0), Color("#72d6bc"), 2.0, ui_scale * 0.7, 0.0)
			var marker_position := center + Vector2(0.0, -room_map_size.y * 0.5 - 8.0 * ui_scale)
			hud_layer.draw_colored_polygon(
				PackedVector2Array([
					marker_position + Vector2(0.0, -5.0) * ui_scale,
					marker_position + Vector2(-4.0, 2.0) * ui_scale,
					marker_position + Vector2(4.0, 2.0) * ui_scale
				]),
				Color("#72d6bc")
			)


# Index of the room whose map box is under the point, or -1.
func _map_room_at(point: Vector2) -> int:
	var visible_size := get_viewport_rect().size / camera.zoom
	var rects: Array[Rect2] = _room_map_layout(_hud_origin(), visible_size)["rects"]
	for index in range(rects.size()):
		if rects[index].grow(3.0).has_point(point):
			return index
	return -1


# Travel to a cleared room, allowed only when nothing is attacking.
func _teleport_to_room(room_index: int) -> bool:
	if (
		not room_is_safe()
		or room_index < 0
		or room_index >= rooms.size()
		or room_index == current_room_index
		or not rooms[room_index]["cleared"]
	):
		return false
	_clear_active_enemies()
	current_room_index = room_index
	player_position = _arrival_spot(Vector2.ZERO)
	player_velocity = Vector2.ZERO
	reset_combat_motion()
	camera.position = player_position
	queue_redraw()
	return true


func _room_map_scale() -> float:
	var size_scale := 1.0 if map_expanded else MAP_COMPACT_SCALE
	return 1.25 / camera.zoom.x * size_scale


func _draw_special_room_icon(canvas: CanvasItem, special_type: String, center: Vector2, scale: float) -> void:
	match special_type:
		"treasure":
			var chest := Rect2(center + Vector2(-6.0, -3.0) * scale, Vector2(12.0, 9.0) * scale)
			canvas.draw_rect(chest, Color("#e6bc62"))
			canvas.draw_line(
				center + Vector2(-6.0, 0.0) * scale,
				center + Vector2(6.0, 0.0) * scale,
				Color("#fff0b0"),
				1.5 * scale
			)
			canvas.draw_line(
				center + Vector2(0.0, 0.0) * scale,
				center + Vector2(0.0, 4.0) * scale,
				Color("#67502a"),
				1.5 * scale
			)
		"challenge":
			canvas.draw_circle(center, 4.0 * scale, Color("#c76b65"))
			canvas.draw_line(
				center + Vector2(-3.0, -2.0) * scale,
				center + Vector2(-6.0, -7.0) * scale,
				Color("#f09a84"),
				2.0 * scale
			)
			canvas.draw_line(
				center + Vector2(3.0, -2.0) * scale,
				center + Vector2(6.0, -7.0) * scale,
				Color("#f09a84"),
				2.0 * scale
			)
		"exit":
			for step in range(3):
				var y := (float(step) - 1.0) * 4.0 * scale
				var half_width := (6.0 - float(step) * 1.5) * scale
				canvas.draw_line(
					center + Vector2(-half_width, y),
					center + Vector2(half_width, y),
					Color("#81d6ba"),
					2.0 * scale
				)


func _floor_web_node_rect(depth: int, option_index: int) -> Rect2:
	var unit := 1.0 / camera.zoom.x
	var screen := get_viewport_rect().size
	var row_gap := minf(98.0, (screen.y - 206.0) / float(RUN_FLOOR_COUNT - 1))
	var column_gap := minf(150.0, (screen.x - 150.0) / 4.0)
	var side := minf(62.0, row_gap * 0.66)
	var web_height := row_gap * (RUN_FLOOR_COUNT - 1)
	# The sky above the first floor needs more room than the legend below the last.
	var top := maxf(112.0, (screen.y - web_height) * 0.5 + 8.0)
	var place := Vector2(
		screen.x * 0.5 + (option_index - (FLOOR_NODE_COUNTS[depth] - 1) * 0.5) * column_gap,
		top + depth * row_gap
	)
	return Rect2(_hud_origin() + (place - Vector2(side, side) * 0.5) * unit, Vector2(side, side) * unit)


func _floor_web_option(depth: int, option_index: int) -> Dictionary:
	if depth == 0:
		return prepared_floor_options[0]
	return prepared_floor_options[depth][option_index]


func _floor_web_option_indices(depth: int) -> Array[int]:
	if depth == 0:
		return [0]
	if depth < floor_number:
		for selected in floor_path:
			if selected["depth"] == depth:
				return [selected["option"]]
		return []
	if depth == floor_number:
		var current_option := _floor_path_option(floor_number - 1)
		return _floor_web_child_indices(floor_number - 1, current_option)
	var option_indices: Array[int] = []
	for option_index in range(FLOOR_NODE_COUNTS[depth]):
		option_indices.append(option_index)
	return option_indices


func _floor_path_option(depth: int) -> int:
	for selected in floor_path:
		if selected["depth"] == depth:
			return selected["option"]
	return 0


func _floor_web_child_indices(depth: int, option_index: int) -> Array[int]:
	var children: Array[int] = []
	if depth < 0 or depth >= RUN_FLOOR_COUNT - 1:
		return children
	var child_count: int = FLOOR_NODE_COUNTS[depth + 1]
	if child_count == 1:
		return [0]
	children.append(option_index)
	if option_index + 1 < child_count:
		children.append(option_index + 1)
	return children


func _floor_web_hovered_node(mouse_position: Vector2) -> Dictionary:
	for depth in range(RUN_FLOOR_COUNT):
		for option_index in _floor_web_option_indices(depth):
			if _floor_web_node_rect(depth, option_index).has_point(mouse_position):
				return {"depth": depth, "option": option_index}
	return {}


func _draw_floor_choice_overlay() -> void:
	FloorRouteArt.draw(overlay_layer, _floor_route_view())


# The icon of a floor, and a second one when a boss floor also holds a special room.
func _floor_icons(depth: int, option_index: int) -> Array[String]:
	if depth == 0:
		return ["start", ""]
	var option := _floor_web_option(depth, option_index)
	var content: String = option["content_type"]
	var special := content if content in ["treasure", "challenge"] else ""
	if option.get("boss", "") != "":
		return [option["boss"], special]
	return [special if special != "" else "burrow", ""]


# Everything floor_route_art.gd needs to draw the choice of the next floor.
func _floor_route_view() -> Dictionary:
	var unit := 1.0 / camera.zoom.x
	var hovered := _floor_web_hovered_node(get_global_mouse_position()) if digging_option < 0 else {}
	var hovered_children: Array[int] = []
	if not hovered.is_empty():
		hovered_children = _floor_web_child_indices(hovered["depth"], hovered["option"])
	var rows: Array[float] = []
	var nodes: Array[Dictionary] = []
	var edges: Array[Dictionary] = []
	var seen_icons: Array[String] = []
	var hovered_index := -1
	var digging := {}
	for depth in range(RUN_FLOOR_COUNT):
		rows.append(_floor_web_node_rect(depth, 0).get_center().y)
		for option_index in _floor_web_option_indices(depth):
			var icons := _floor_icons(depth, option_index)
			for icon in icons:
				if icon != "" and icon not in seen_icons:
					seen_icons.append(icon)
			var state := "later"
			if depth == floor_number:
				state = "next"
			elif depth == floor_number - 1:
				state = "here"
			elif depth < floor_number:
				state = "past"
			var is_hovered: bool = hovered.get("depth", -1) == depth and hovered.get("option", -1) == option_index
			if is_hovered:
				hovered_index = nodes.size()
			var note: Dictionary = FLOOR_NOTES[icons[0]]
			var text: String = note["text"]
			if icons[1] != "":
				text += " " + str(FLOOR_NOTES[icons[1]]["text"])
			nodes.append({
				"rect": _floor_web_node_rect(depth, option_index), "icon": icons[0], "extra": icons[1],
				"state": state, "key": str(option_index + 1) if state == "next" else "",
				"lit": is_hovered or (hovered.get("depth", -9) == depth - 1 and option_index in hovered_children),
				"title": note["title"], "text": text,
			})
			for child_index in _floor_web_child_indices(depth, option_index):
				if child_index not in _floor_web_option_indices(depth + 1):
					continue
				if digging_option == child_index and depth == floor_number - 1:
					digging = {"edge": edges.size(), "progress": digging_progress}
				edges.append({
					"from": _floor_web_node_rect(depth, option_index).get_center(),
					"to": _floor_web_node_rect(depth + 1, child_index).get_center(),
					"seed": depth * 40 + option_index * 7 + child_index,
					"state": "dug" if depth < floor_number - 1 else ("next" if depth == floor_number - 1 else "later"),
					"lit": is_hovered or (
						depth == floor_number - 1 and hovered.get("depth", -1) == floor_number
						and hovered.get("option", -1) == child_index
					),
				})
	var legend: Array[Dictionary] = []
	for icon: String in FLOOR_NOTES:
		if icon in seen_icons and FLOOR_NOTES[icon]["legend"] != "":
			legend.append({"icon": icon, "label": FLOOR_NOTES[icon]["legend"]})
	var leaf_at := _floor_web_node_rect(floor_number - 1, _floor_path_option(floor_number - 1)).get_center()
	if not digging.is_empty():
		leaf_at = FloorRouteArt.point_along(FloorRouteArt.edge_path(edges[digging["edge"]], unit), digging_progress)
	return {
		"area": Rect2(_hud_origin(), get_viewport_rect().size * unit), "unit": unit,
		"rows": rows, "nodes": nodes, "edges": edges, "legend": legend,
		"hovered": hovered_index, "tree": tree, "leaf_at": leaf_at, "digging": digging,
	}


# Only seen when this scene runs on its own; a full run has run_end_screen.gd.
func _draw_run_complete_overlay() -> void:
	var visible_size := get_viewport_rect().size / camera.zoom
	overlay_layer.draw_rect(Rect2(_hud_origin(), visible_size), Color(0.04, 0.07, 0.06, 0.88))
	overlay_layer.draw_string(
		ThemeDB.fallback_font, _hud_origin() + Vector2(0.0, visible_size.y * 0.5),
		"ALL FLOORS CLEARED" if run_outcome == "victory" else "LEAF RETURNED TO THE TREE",
		HORIZONTAL_ALIGNMENT_CENTER, visible_size.x, roundi(24.0 / camera.zoom.x), Color("#e8f2e7")
	)


func _room_map_box_size(room: Dictionary, ui_scale: float) -> Vector2:
	var size: Vector2 = room["size"]
	return Vector2(
		30.0 * size.x / MAP_BASE_ROOM_SIZE.x,
		22.0 * size.y / MAP_BASE_ROOM_SIZE.y
	) * ui_scale


func _room_map_connection_points(start: Vector2, finish: Vector2) -> Array[Vector2]:
	var delta := finish - start
	if absf(delta.y) <= absf(delta.x) or is_zero_approx(delta.x):
		return [start, finish]
	var diagonal_start := Vector2(
		start.x,
		finish.y - signf(delta.y) * absf(delta.x)
	)
	return [start, diagonal_start, finish]


func _all_rooms_cleared() -> bool:
	for room in rooms:
		if not room["cleared"]:
			return false
	return true
