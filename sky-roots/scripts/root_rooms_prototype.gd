extends Control

const LevelUpPanel := preload("res://scripts/level_up_panel.gd")
const HudArt := preload("res://scripts/hud_art.gd")
const TreeTypes := preload("res://scripts/tree_types.gd")
const RunMenus := preload("res://scripts/run_menus.gd")
const LEVEL_UP_OPTIONS := 3
const CHALLENGE_OPTIONS := 3
const SKIP_HEAL := 0.1
const BUGS_FOR_FEAT := 100
const UNHURT_FIGHTS_FOR_FEAT := 4
const FAMILIES_FOR_FEAT := 5
const BUGS_AT_ONCE_FOR_FEAT := 4
const AT_ONCE_MSEC := 2000
const WINNING_TREES_FOR_FEAT := 3
const EXPERIENCE_BAR_HEIGHT := 24.0

@onready var root_prototype: Node = $RootView/RootViewport/RootSystemPrototype
@onready var rooms_prototype: Node = $RoomsView/RoomsViewport/UndergroundRoomsPrototype

var run_menus: RunMenus
var end_transition_started := false
var run_experience := RunExperience.new()
var pending_level_ups := 0
var level_up_panel: CanvasLayer
var experience_label: Label
var experience_bar: Control
var seam: Control
# Titles of root picks won in rooms, waiting to be shown.
var pending_rewards: Array[String] = []
var rerolls_left := 0
# Counted for feats.
var bugs_this_run := 0
var fights_unhurt := 0
# When the last few bugs were beaten, oldest first.
var beaten_msec: Array[int] = []
var choosing_reward := false
var offered_ids: Array[String] = []


func _ready() -> void:
	root_prototype.connect(
		"stat_totals_changed",
		Callable(rooms_prototype, "apply_root_stat_totals")
	)
	root_prototype.connect(
		"unlocked_skills_changed",
		Callable(rooms_prototype, "apply_unlocked_root_skills")
	)
	root_prototype.connect(
		"meta_combat_effects_changed",
		Callable(rooms_prototype, "apply_meta_combat_effects")
	)
	root_prototype.connect(
		"root_families_changed",
		Callable(rooms_prototype, "apply_root_families")
	)
	root_prototype.connect("root_families_changed", _on_root_families_changed)
	rooms_prototype.connect("run_started", _on_run_started)
	rooms_prototype.connect("damaged", _on_leaf_damaged)
	level_up_panel = LevelUpPanel.new()
	add_child(level_up_panel)
	level_up_panel.connect("part_chosen", _on_level_up_part_chosen)
	level_up_panel.connect("skipped", _on_level_up_skipped)
	level_up_panel.connect("reroll_requested", _on_reroll_requested)
	_add_experience_bar()
	_add_seam()
	run_experience.experience = root_prototype.call("get_meta_effect", "starting_experience")
	rerolls_left = int(root_prototype.call("get_meta_effect", "rerolls"))
	_update_experience_label()
	rooms_prototype.connect("enemy_defeated", _on_enemy_defeated)
	rooms_prototype.connect("treasure_room_cleared", _on_treasure_room_cleared)
	rooms_prototype.connect("room_cleared", _on_room_cleared)
	rooms_prototype.connect("challenge_room_cleared", _on_challenge_room_cleared)
	rooms_prototype.connect("mid_boss_cleared", _on_mid_boss_cleared)
	rooms_prototype.connect("run_ended", _on_run_ended)
	rooms_prototype.call("apply_tree", root_prototype.get("selected_tree"))
	# Added last, so it hears keys before the panels and the map do.
	run_menus = RunMenus.new()
	run_menus.run = self
	run_menus.roots = root_prototype
	run_menus.rooms = rooms_prototype
	add_child(run_menus)
	rooms_prototype.call(
		"apply_root_stat_totals",
		root_prototype.call("get_stat_totals")
	)
	rooms_prototype.call(
		"apply_unlocked_root_skills",
		root_prototype.call("get_unlocked_skills")
	)
	rooms_prototype.call(
		"apply_meta_combat_effects",
		root_prototype.call("get_meta_combat_effects")
	)


func _exit_tree() -> void:
	if level_up_panel != null and level_up_panel.visible:
		get_tree().paused = false


func _on_enemy_defeated() -> void:
	bugs_this_run += 1
	root_prototype.call("count_beaten_bug")
	if bugs_this_run == BUGS_FOR_FEAT:
		_record_feat("hundred_bugs")
	beaten_msec.append(Time.get_ticks_msec())
	if beaten_msec.size() >= BUGS_AT_ONCE_FOR_FEAT:
		if beaten_msec[-1] - beaten_msec[-BUGS_AT_ONCE_FOR_FEAT] <= AT_ONCE_MSEC:
			_record_feat("four_at_once")
		beaten_msec.pop_front()
	_gain_experience(RunExperience.PER_KILL)


# Tubers and experience upgrades change experience from every source alike.
func _gain_experience(amount: float) -> void:
	if amount <= 0.0:
		return
	pending_level_ups += run_experience.add(
		amount,
		root_prototype.call("get_tuber_count"),
		root_prototype.call("get_meta_effect", "experience_bonus")
	)
	_update_experience_label()


func _on_room_cleared() -> void:
	# Rooms without bugs are cleared by walking in, so they do not count.
	var room: Dictionary = rooms_prototype.get("rooms")[rooms_prototype.get("current_room_index")]
	if int(room["starting_enemy_count"]) > 0:
		fights_unhurt += 1
		if fights_unhurt == UNHURT_FIGHTS_FOR_FEAT:
			_record_feat("untouched")
	if rooms_prototype.call("is_fight", room) and not rooms_prototype.get("hurt_this_fight"):
		_gain_experience(root_prototype.call("get_meta_effect", "unhurt_experience"))
	# Deferred so the attack that made the last kill finishes before pausing.
	_offer_choice.call_deferred()


func _on_challenge_room_cleared(_room_index: int) -> void:
	pending_rewards.append("CHALLENGE WON")
	_gain_experience(root_prototype.call("get_meta_effect", "challenge_experience"))


func _on_mid_boss_cleared() -> void:
	pending_rewards.append("CENTIPEDE DEFEATED")
	rooms_prototype.call("heal", root_prototype.call("get_meta_effect", "centipede_heal"))
	_record_feat("centipede")


func _on_root_families_changed(joined: Dictionary) -> void:
	var families := joined.values().filter(func(roots: int) -> bool: return roots > 0)
	if families.size() >= FAMILIES_FOR_FEAT:
		_record_feat("five_families")


# Feats are saved at once, so a run that is quit later still counts.
func _record_feat(feat_id: String) -> void:
	if not root_prototype.call("record_feat", feat_id):
		return
	for tree_id: String in TreeTypes.TREE_IDS:
		if TreeTypes.tree(tree_id)["unlock"].get("feat", "") == feat_id:
			rooms_prototype.get("new_trees").append(TreeTypes.tree(tree_id)["name"])


# Level-ups are offered first, then rewards won in rooms.
func _offer_choice() -> void:
	if level_up_panel.visible or rooms_prototype.get("run_complete"):
		return
	if pending_level_ups <= 0 and pending_rewards.is_empty():
		return
	choosing_reward = pending_level_ups <= 0
	get_tree().paused = true
	# The map stays usable while choosing, so the player can look before picking.
	$RootView.process_mode = Node.PROCESS_MODE_ALWAYS
	_present_choice()


func _present_choice(avoid: Array = []) -> void:
	var title := ""
	var count := CHALLENGE_OPTIONS
	if choosing_reward:
		title = pending_rewards[0]
	else:
		title = "LEVEL %d" % (run_experience.level - pending_level_ups + 1)
		count = LEVEL_UP_OPTIONS + int(root_prototype.call("get_meta_effect", "level_options"))
	var options: Array[Dictionary] = root_prototype.call("roll_part_options", count, avoid)
	offered_ids.clear()
	for option in options:
		offered_ids.append(option["id"])
	level_up_panel.set("skip_text", _skip_text())
	level_up_panel.call("open", title, options, rerolls_left)


func _on_reroll_requested() -> void:
	if rerolls_left <= 0:
		return
	rerolls_left -= 1
	_present_choice(offered_ids)


func _on_level_up_part_chosen(part_id: String) -> void:
	root_prototype.call("grant_section", part_id, _choice_source())
	_finish_choice()


func _on_level_up_skipped() -> void:
	if _skip_experience() > 0.0:
		_gain_experience(_skip_experience())
	else:
		rooms_prototype.call("heal", _skip_heal())
	_finish_choice()


func _skip_heal() -> float:
	return SKIP_HEAL + float(root_prototype.call("get_meta_effect", "skip_heal"))


# A bloomed Sweet Sap pays experience when there is nothing to heal.
func _skip_experience() -> float:
	if rooms_prototype.get("current_health") < rooms_prototype.get("stats").max_health:
		return 0.0
	return root_prototype.call("get_meta_effect", "full_health_skip_experience")


func _skip_text() -> String:
	if _skip_experience() > 0.0:
		return "Skip for %d exp" % roundi(_skip_experience())
	return "Skip and heal %d%%" % roundi(_skip_heal() * 100.0)


func _choice_source() -> String:
	return pending_rewards[0].capitalize() if choosing_reward else "Level up"


# Counts off the finished choice, then offers the next one or closes the panel.
func _finish_choice() -> void:
	if choosing_reward:
		pending_rewards.pop_front()
	else:
		pending_level_ups -= 1
	if (pending_level_ups > 0 or not pending_rewards.is_empty()) and not rooms_prototype.get("run_complete"):
		_offer_choice()
	else:
		_close_choice()


# Forgets every open or waiting choice, for a run that starts over.
func drop_choices() -> void:
	pending_level_ups = 0
	pending_rewards.clear()
	level_up_panel.visible = false
	_close_choice()


# A free level, from the debug tab.
func gain_level() -> void:
	run_experience.level += 1
	pending_level_ups += 1
	_update_experience_label()
	_offer_choice.call_deferred()


func _close_choice() -> void:
	$RootView.process_mode = Node.PROCESS_MODE_INHERIT
	get_tree().paused = false


# The bar spans the whole window, and both views make room above it.
func _add_experience_bar() -> void:
	$RootView.offset_bottom = -EXPERIENCE_BAR_HEIGHT
	$RoomsView.offset_bottom = -EXPERIENCE_BAR_HEIGHT
	experience_bar = Control.new()
	experience_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	experience_bar.offset_top = -EXPERIENCE_BAR_HEIGHT
	experience_bar.draw.connect(_draw_experience_bar)
	add_child(experience_bar)


# Roots grow along the join between the map and the room, and along the bar. The layer sits
# above the level-up panel, which shades only the room.
func _add_seam() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 51
	add_child(layer)
	seam = Control.new()
	seam.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seam.draw.connect(_draw_seam)
	layer.add_child(seam)
	# On the same layer, so no root covers the text.
	experience_label = Label.new()
	experience_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	experience_label.offset_top = 3.0 - EXPERIENCE_BAR_HEIGHT
	experience_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	experience_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	experience_label.add_theme_font_size_override("font_size", 13)
	experience_label.add_theme_color_override("font_outline_color", Color("#08110f"))
	experience_label.add_theme_constant_override("outline_size", 5)
	seam.add_child(experience_label)


func _draw_seam() -> void:
	var join: float = $RoomsView.position.x
	var floor_y := seam.size.y - EXPERIENCE_BAR_HEIGHT
	var shade := Color(HudArt.SHADOW, 0.8)
	HudArt.fade(seam, Vector2(join, 0.0), Vector2(join, floor_y), Vector2(-30.0, 0.0), shade, 91)
	HudArt.fade(seam, Vector2(join, 0.0), Vector2(join, floor_y), Vector2(38.0, 0.0), shade, 92)
	HudArt.fade(seam, Vector2(0.0, floor_y), Vector2(seam.size.x, floor_y), Vector2(0.0, -24.0), shade, 93)
	HudArt.twine(seam, Vector2(join, -12.0), Vector2(join, floor_y), 8.0, 17)
	HudArt.twine(seam, Vector2(-12.0, floor_y - 1.0), Vector2(seam.size.x + 12.0, floor_y - 1.0), 4.0, 29)


func _draw_experience_bar() -> void:
	var area := Rect2(Vector2.ZERO, experience_bar.size)
	var ratio := clampf(run_experience.experience / run_experience.cost(), 0.0, 1.0)
	experience_bar.draw_rect(area, Color("#0b1312"))
	HudArt.meter(experience_bar, Rect2(6.0, 6.0, area.size.x - 12.0, area.size.y - 9.0), ratio, Color("#1a2824"), Color("#4f9d45"))


func _update_experience_label() -> void:
	experience_bar.queue_redraw()
	experience_label.text = "LEVEL %d   EXP %d / %d" % [
		run_experience.level, floori(run_experience.experience), run_experience.cost()
	]


func _on_leaf_damaged() -> void:
	fights_unhurt = 0
	if rooms_prototype.get("current_health") * 2 <= rooms_prototype.get("stats").max_health:
		root_prototype.call("set_sleeper_buds_awake", true)


func _on_run_started(continues_deeper: bool) -> void:
	root_prototype.call("set_sleeper_buds_awake", false)
	root_prototype.call("set_floors_survived", rooms_prototype.get("floor_number") - 1 if continues_deeper else 0)
	root_prototype.call("reset_prune_for_floor")
	if not continues_deeper:
		end_transition_started = false
		bugs_this_run = 0
		fights_unhurt = 0
		root_prototype.call("reset_for_new_run")
		run_experience = RunExperience.new(
			root_prototype.call("get_meta_effect", "starting_experience")
		)
		pending_level_ups = 0
		pending_rewards.clear()
		rerolls_left = int(root_prototype.call("get_meta_effect", "rerolls"))
		_update_experience_label()


func _on_treasure_room_cleared(room_index: int) -> void:
	var part_id: String = root_prototype.call("grant_random_section")
	if part_id.is_empty():
		return
	rooms_prototype.call("record_treasure_reward", room_index, part_id)
	for _extra in range(int(root_prototype.call("get_meta_effect", "treasure_roots"))):
		root_prototype.call("grant_random_section")


# What a run that ends now pays, one entry per source: {icon, amount, caption}.
func fertilizer_entries(outcome: String, floors_descended: int) -> Array[Dictionary]:
	var sources: Array[Dictionary] = [
		{"icon": "stairs", "amount": floors_descended, "caption": "floors"},
		{"icon": "rock", "amount": root_prototype.call("get_soil_fertilizer_bonus", floors_descended), "caption": "hard soil"},
		{"icon": "tuber", "amount": root_prototype.call("get_fertilizer_bonus", floors_descended), "caption": "Tubers"},
	]
	if outcome == "victory":
		sources.append({
			"icon": "basket", "amount": int(root_prototype.call("get_meta_effect", "victory_fertilizer")), "caption": "Harvest",
		})
	return sources.filter(func(source: Dictionary) -> bool: return int(source["amount"]) > 0)


func _on_run_ended(outcome: String, floors_descended: int) -> void:
	if end_transition_started:
		return
	end_transition_started = true
	if outcome == "victory":
		_record_feat("victory")
		if root_prototype.call("record_win") >= WINNING_TREES_FOR_FEAT:
			_record_feat("three_trees")
	var entries := fertilizer_entries(outcome, floors_descended)
	var total := 0
	for entry in entries:
		total += int(entry["amount"])
	# Paid at once, so closing the game on the end screen loses nothing.
	var saved: bool = total == 0 or root_prototype.call("award_fertilizer", total)
	if not saved:
		push_error("Could not save the fertilizer reward for this run.")
	run_menus.show_end(outcome, entries, saved)
