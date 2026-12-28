extends Node

# The menus around a run: the pause menu with its debug tools, and the screen at the end.
# A child of root_rooms_prototype.gd, which pays the fertilizer and hands over the result.

const GameSettings := preload("res://scripts/game_settings.gd")
const PauseMenu := preload("res://scripts/pause_menu.gd")
const RunEndScreen := preload("res://scripts/run_end_screen.gd")
const ScreenTransition := preload("res://scripts/screen_transition.gd")
const RootFamilies := preload("res://scripts/root_families.gd")
const TreeTypes := preload("res://scripts/tree_types.gd")
const RootSystem := preload("res://scripts/root_system_prototype.gd")
const Rooms := preload("res://scripts/underground_rooms_prototype.gd")
const LOBBY_SCENE_PATH := "res://scenes/lobby_prototype.tscn"
const FRAME_RATE_INTERVAL := 0.25

# root_rooms_prototype.gd, which knows about level-ups, bugs and fertilizer.
var run: Control
var roots: RootSystem
var rooms: Rooms
var pause_menu: PauseMenu
var end_screen: RunEndScreen
var frame_rate_label: Label
var frame_rate_wait := 0.0
var run_time := 0.0
var rooms_cleared := 0
# Set while the end screen is only being looked at from the debug tab.
var previewing := false


func _ready() -> void:
	pause_menu = PauseMenu.new()
	pause_menu.can_open = _can_pause
	pause_menu.get_run_info = get_run_info
	pause_menu.restart_requested.connect(restart)
	pause_menu.leave_requested.connect(_on_leave)
	pause_menu.setting_changed.connect(_on_setting_changed)
	pause_menu.debug_toggled.connect(_on_debug_toggled)
	pause_menu.debug_command.connect(run_debug_command)
	pause_menu.game_speed_changed.connect(func(speed: float) -> void: rooms.set_game_speed(speed))
	add_child(pause_menu)
	end_screen = RunEndScreen.new()
	end_screen.again_requested.connect(_on_again)
	end_screen.tree_requested.connect(_on_back_to_tree)
	add_child(end_screen)
	rooms.room_cleared.connect(_on_room_cleared)
	rooms.run_started.connect(_on_run_started)
	if rooms.coop != null:
		rooms.coop.menus = self
	_add_frame_rate()


func _process(delta: float) -> void:
	if frame_rate_label.visible:
		frame_rate_wait -= delta
		if frame_rate_wait <= 0.0:
			frame_rate_wait = FRAME_RATE_INTERVAL
			frame_rate_label.text = "%d fps" % Engine.get_frames_per_second()
	if not rooms.run_complete:
		# Slow motion must not stretch the time shown to the player.
		run_time += delta / maxf(0.01, Engine.time_scale)


func _can_pause() -> bool:
	pause_menu.debug_state["doors"] = rooms.debug_doors_unlocked
	return not (rooms.run_complete or end_screen.visible or ScreenTransition.is_covering())


func _on_run_started(continues_deeper: bool) -> void:
	if not continues_deeper:
		run_time = 0.0
		rooms_cleared = 0


func _on_room_cleared() -> void:
	if int(rooms.rooms[rooms.current_room_index]["starting_enemy_count"]) > 0:
		rooms_cleared += 1


func _on_setting_changed(id: String) -> void:
	if id == "aim_mode":
		rooms.attack_aim_mode = GameSettings.value("aim_mode")


# Run screen ----------------------------------------------------------------

func get_run_info() -> Dictionary:
	var tree := TreeTypes.tree(roots.selected_tree)
	var subtitle: String = rooms.weapon["name"]
	if tree.has("ability"):
		subtitle += ", %s" % tree["ability"]["name"]
	var families: Array[Dictionary] = []
	for family_id: String in roots.family_counts:
		var joined: int = roots.family_counts[family_id]
		var gifts := RootFamilies.tier(joined)
		if gifts > 0:
			var family: Dictionary = RootFamilies.FAMILIES[family_id]
			families.append({
				"name": family["name"], "color": family["color"],
				"text": "%d joined. %s" % [joined, family["gifts"][gifts - 1]],
			})
	var skills: Array[String] = []
	for skill_id in rooms.unlocked_root_skills:
		skills.append(skill_id.capitalize())
	var stats := _shared_stats()
	stats.append_array([
		{"icon": "heart", "value": "%d / %d" % [rooms.current_health, rooms.stats.max_health], "caption": "Health"},
		{"icon": "sword", "value": str(rooms.get_attack_damage()), "caption": "Damage of a hit"},
		{"icon": "leaf", "value": str(roundi(rooms.stats.movement_speed)), "caption": "Speed"},
	])
	return {
		"tree": tree, "title": tree["name"], "subtitle": subtitle,
		"stats": stats, "families": families, "skills": skills,
	}


func _shared_stats() -> Array[Dictionary]:
	var seconds := int(run_time)
	@warning_ignore("integer_division")
	var minutes := seconds / 60
	return [
		{"icon": "stairs", "value": "%d / %d" % [rooms.floor_number, Rooms.RUN_FLOOR_COUNT], "caption": "Floor"},
		{"icon": "clock", "value": "%d:%02d" % [minutes, seconds % 60], "caption": "Time"},
		{"icon": "bug", "value": str(run.get("bugs_this_run")), "caption": "Bugs defeated"},
		{"icon": "door", "value": str(rooms_cleared), "caption": "Rooms cleared"},
		{"icon": "star", "value": str(run.get("run_experience").level), "caption": "Level"},
		# The origin is not a root that the player placed.
		{"icon": "root", "value": str(roots.sections.size() - 1), "caption": "Roots grown"},
	]


# End of a run ----------------------------------------------------------------

# fertilizer lists what the run pays: {icon, amount, caption}. saved is false when the
# payment could not be written.
func show_end(outcome: String, fertilizer: Array[Dictionary], saved: bool) -> void:
	var kind := ScreenTransition.Kind.WILT if outcome == "death" else ScreenTransition.Kind.RISE
	var result := _end_result(outcome, fertilizer, saved)
	ScreenTransition.play(
		get_tree(), kind, func() -> void: end_screen.open(result), _leaf_place_in_window()
	)


func _end_result(outcome: String, fertilizer: Array[Dictionary], saved: bool) -> Dictionary:
	var place := "Floor %d of %d" % [rooms.floor_number, Rooms.RUN_FLOOR_COUNT]
	if previewing:
		place = "Only a preview. Nothing is paid."
	elif outcome == "victory":
		place = "All %d floors cleared" % Rooms.RUN_FLOOR_COUNT
	elif outcome == "death":
		var archetype := int(rooms.rooms[rooms.current_room_index]["archetype"])
		place = "Floor %d, %s" % [rooms.floor_number, Rooms.ROOM_NAMES[archetype].capitalize()]
	var total := 0
	for entry in fertilizer:
		total += int(entry["amount"])
	var new_trees: Array[Dictionary] = []
	for tree_id: String in TreeTypes.TREE_IDS:
		if TreeTypes.tree(tree_id)["name"] in rooms.new_trees:
			new_trees.append(TreeTypes.tree(tree_id))
	return {
		"outcome": outcome, "tree": TreeTypes.tree(roots.selected_tree), "place": place,
		"stats": _shared_stats(), "fertilizer": fertilizer, "total": total, "saved": saved,
		"new_trees": new_trees,
	}


func _leaf_place_in_window() -> Vector2:
	var view := rooms.get_viewport_rect().size
	var in_view := (rooms.player_position - rooms.camera.get_screen_center_position()) * rooms.camera.zoom + view * 0.5
	var container: Control = run.get_node("RoomsView")
	return (container.global_position + in_view) / run.get_viewport_rect().size


# Leaving in co-op ends the run for whoever leaves. Without the host it ends for everyone.
func _on_leave() -> void:
	if rooms.coop != null:
		Coop.leave()
	rooms.call("_finish_run", "abandoned")


func _on_again() -> void:
	if previewing:
		_close_preview()
	elif rooms.coop != null:
		rooms.coop.ask_again()
	else:
		restart()


func _on_back_to_tree() -> void:
	if previewing:
		_close_preview()
		return
	ScreenTransition.play(get_tree(), ScreenTransition.Kind.RISE, func() -> void:
		var change_error := get_tree().change_scene_to_file(LOBBY_SCENE_PATH)
		if change_error != OK:
			push_error("Could not return to the lobby (error %d)." % change_error)
			# Gives the buttons back, so the player is not stuck.
			end_screen.skip_reveal()
	)


# A fresh run in the same soil. The room holds still until the screen is covered.
func restart(seed_value := randi()) -> void:
	get_tree().paused = true
	ScreenTransition.play(get_tree(), ScreenTransition.Kind.DIG, func() -> void:
		end_screen.close()
		run.call("drop_choices")
		get_tree().paused = false
		rooms.call("_start_run", seed_value)
	)


# Debug tools -----------------------------------------------------------------

func _on_debug_toggled(id: String, on: bool) -> void:
	match id:
		"doors":
			rooms.debug_doors_unlocked = on
		"invincible":
			rooms.debug_invincible = on
		"frame_rate":
			frame_rate_label.visible = on


func run_debug_command(id: String) -> void:
	match id:
		"clear_room":
			_clear_room()
		"heal":
			rooms.current_health = rooms.stats.max_health
		"level_up":
			run.call("gain_level")
		"random_root":
			roots.grant_random_section()
		"next_floor":
			if rooms.floor_number < Rooms.RUN_FLOOR_COUNT:
				rooms.floor_choice_pending = true
		"new_layout":
			restart()
		"show_death", "show_victory":
			previewing = true
			var outcome := id.trim_prefix("show_")
			get_tree().paused = true
			show_end(outcome, run.call("fertilizer_entries", outcome, rooms.floor_number), true)


func _close_preview() -> void:
	previewing = false
	end_screen.close()
	get_tree().paused = false


# Counts as beating every bug here, waves that have not come yet included.
func _clear_room() -> void:
	var room: Dictionary = rooms.rooms[rooms.current_room_index]
	room["reinforcement_waves_spawned"] = room["reinforcement_wave_limit"]
	for child in rooms.get_children():
		if child is PrototypeEnemy and not child.is_queued_for_deletion():
			child.defeated.emit()
			child.queue_free()


func _add_frame_rate() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 95
	add_child(layer)
	frame_rate_label = Label.new()
	frame_rate_label.visible = false
	frame_rate_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	frame_rate_label.offset_top = 4.0
	frame_rate_label.add_theme_font_size_override("font_size", 14)
	frame_rate_label.add_theme_constant_override("outline_size", 5)
	frame_rate_label.add_theme_color_override("font_outline_color", Color("#08110f"))
	layer.add_child(frame_rate_label)
