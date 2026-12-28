extends SceneTree


func _initialize() -> void:
	var scene := load("res://scenes/root_rooms_prototype.tscn") as PackedScene
	var prototype := scene.instantiate()
	root.add_child(prototype)
	call_deferred("_run_checks", prototype)


func _run_checks(prototype: Node) -> void:
	await process_frame
	var roots: Node = prototype.get_node("RootView/RootViewport/RootSystemPrototype")
	var rooms: Node = prototype.get_node("RoomsView/RoomsViewport/UndergroundRoomsPrototype")
	var panel: CanvasLayer = prototype.get("level_up_panel")

	var enemy: PrototypeEnemy
	for child in rooms.get_children():
		if child is PrototypeEnemy:
			enemy = child
			break
	if not _expect(enemy != null, "The first room should have an enemy."):
		return
	enemy.take_damage(9999)
	enemy.take_damage(9999)
	var experience: RunExperience = prototype.get("run_experience")
	if not _expect(experience.experience == 10.0, "A kill should give experience once."):
		return

	for _kill in range(4):
		rooms.emit_signal("enemy_defeated")
	await process_frame
	if not _expect(not panel.visible, "A level-up should wait for the room to be cleared."):
		return
	rooms.emit_signal("room_cleared")
	await process_frame
	if not _expect(paused and panel.visible, "A level-up should pause and show choices."):
		return
	var map_view: Node = prototype.get_node("RootView")
	if not _expect(map_view.process_mode == Node.PROCESS_MODE_ALWAYS, "The map should stay usable while choosing."):
		return
	var options: Array = panel.get("option_ids")
	if not _expect(options.size() == 3, "A level-up should offer three roots."):
		return
	var picked: String = options[1]
	var before: int = roots.get("part_stock")[picked]
	panel.call("choose", 1)
	if not _expect(
		not paused and not panel.visible and roots.get("part_stock")[picked] == before + 1,
		"Picking a root should add it to stock and resume."
	):
		return

	var first_option: Dictionary = roots.call("roll_part_options", 1)[0]
	if not _expect(
		first_option["body"].size() > 0 and first_option["color"] is Color,
		"Root options should carry a body and a colour."
	):
		return
	if not _expect(map_view.process_mode == Node.PROCESS_MODE_INHERIT, "The map should go back to normal after choosing."):
		return

	# Skipping heals a tenth of max health and adds no root.
	prototype.set("pending_level_ups", 1)
	rooms.set("current_health", 20)
	var stock_before_skip: int = roots.call("_total_part_stock")
	prototype.call("_offer_choice")
	await process_frame
	panel.call("skip")
	var max_health: int = rooms.get("stats").max_health
	if not _expect(
		rooms.get("current_health") == mini(max_health, 20 + ceili(max_health * 0.1))
		and roots.call("_total_part_stock") == stock_before_skip
		and not paused and not panel.visible,
		"Skipping should heal 10% of max health, add no root and resume."
	):
		return

	# A challenge win offers three roots, and picking one adds it to stock.
	rooms.emit_signal("challenge_room_cleared", 1)
	rooms.emit_signal("room_cleared")
	await process_frame
	var challenge_options: Array = panel.get("option_ids")
	if not _expect(paused and panel.visible and challenge_options.size() == 3, "A challenge win should offer three roots."):
		return
	var challenge_pick: String = challenge_options[0]
	var stock_before_pick: int = roots.get("part_stock")[challenge_pick]
	panel.call("choose", 0)
	if not _expect(
		not paused and roots.get("part_stock")[challenge_pick] == stock_before_pick + 1,
		"Picking a challenge root should add it to stock."
	):
		return

	# Second Look gives one reroll: it shows new roots, and only works once.
	var saved_nodes: Array = roots.get("unlocked_meta_nodes").duplicate()
	var with_look: Array[String] = [
		"seed", "trunk", "silk_guard", "waxy_cuticle", "second_leaf", "extra_shoot", "forked_start", "second_look"
	]
	roots.set("unlocked_meta_nodes", with_look)
	if not _expect(is_equal_approx(roots.call("get_meta_effect", "rerolls"), 1.0), "Second Look should give one reroll."):
		return
	prototype.set("pending_level_ups", 1)
	prototype.set("rerolls_left", 1)
	prototype.call("_offer_choice")
	await process_frame
	var first_offer: Array = panel.get("option_ids").duplicate()
	panel.call("reroll")
	await process_frame
	var second_offer: Array = panel.get("option_ids").duplicate()
	var overlap := false
	for part_id in second_offer:
		if first_offer.has(part_id):
			overlap = true
	if not _expect(
		second_offer.size() == 3 and not overlap and prototype.get("rerolls_left") == 0,
		"A reroll should show three new roots and use up Second Look."
	):
		return
	panel.call("reroll")
	if not _expect(
		panel.get("option_ids") == second_offer and prototype.get("rerolls_left") == 0,
		"A second reroll should do nothing."
	):
		return
	panel.call("choose", 0)
	roots.set("unlocked_meta_nodes", saved_nodes)

	# The Centipede's reward waits in line and then opens like any other choice.
	rooms.emit_signal("mid_boss_cleared")
	prototype.call("_offer_choice")
	if not _expect(
		panel.visible and paused and panel.get("title_label").text == "CENTIPEDE DEFEATED",
		"Beating the Centipede should offer a root."
	):
		return
	panel.call("choose", 0)
	await process_frame
	if not _expect(not panel.visible and not paused, "The reward should be offered once."):
		return

	# Feats: the Centipede is recorded, and the counted ones only at their goal.
	var feats: Array = roots.get("feats")
	if not _expect(feats.has("centipede"), "Beating the Centipede should be recorded as a feat."):
		return
	prototype.set("bugs_this_run", 98)
	prototype.call("_on_enemy_defeated")
	if not _expect(not feats.has("hundred_bugs"), "99 bugs should not be enough for the Maple."):
		return
	prototype.call("_on_enemy_defeated")
	if not _expect(
		feats.has("hundred_bugs") and rooms.get("new_trees").has("Maple"), "The hundredth bug should unlock the Maple."
	):
		return
	prototype.set("fights_unhurt", 0)
	for _fight in range(3):
		prototype.call("_on_room_cleared")
	prototype.call("_on_leaf_damaged")
	prototype.call("_on_room_cleared")
	if not _expect(not feats.has("untouched"), "Being hurt should start the row of fights again."):
		return
	for _fight in range(3):
		prototype.call("_on_room_cleared")
	if not _expect(feats.has("untouched"), "Four fights without being hurt should unlock the Blackthorn."):
		return
	var long_ago := Time.get_ticks_msec() - 10000
	prototype.set("beaten_msec", [long_ago, long_ago, long_ago] as Array[int])
	feats.erase("four_at_once")
	prototype.call("_on_enemy_defeated")
	if not _expect(not feats.has("four_at_once"), "Bugs beaten long ago should not count for the Palm."):
		return
	for _bug in range(3):
		prototype.call("_on_enemy_defeated")
	if not _expect(feats.has("four_at_once"), "Four bugs in two seconds should unlock the Palm."):
		return
	roots.emit_signal("root_families_changed", {"bramble": 3, "moonseed": 1, "hoarfrost": 1, "flytrap": 1, "dandelion": 0})
	if not _expect(not feats.has("five_families"), "Four families should not be enough for the Birch."):
		return
	roots.emit_signal("root_families_changed", {"bramble": 3, "moonseed": 1, "hoarfrost": 1, "flytrap": 1, "dandelion": 1})
	if not _expect(feats.has("five_families"), "Five families should unlock the Birch."):
		return
	rooms.call("apply_root_families", roots.call("count_families"))
	prototype.set("pending_level_ups", 0)
	await process_frame
	if not _expect(
		rooms.get("family_combat").counts == roots.call("count_families"),
		"The leaf should know how many roots of each family are joined."
	):
		return

	var taxed := RunExperience.new()
	taxed.add_kill(1)
	if not _expect(taxed.experience == 8.0, "A tuber should take 20% of experience."):
		return
	var nodes: Array[String] = [
		"seed", "trunk", "silk_guard", "waxy_cuticle", "second_leaf",
		"extra_shoot", "forked_start"
	]
	roots.set("unlocked_meta_nodes", nodes)
	var stock: Dictionary = roots.call("_random_starting_stock")
	var total := 0
	for count in stock.values():
		total += count
	if not _expect(total == 4 and stock["fork"] == 1, "Upgrades should give four roots and a Fork."):
		return
	rooms.call("apply_meta_combat_effects", roots.call("get_meta_combat_effects"))
	rooms.set("shield_ready", true)
	rooms.call("reset_combat_motion")
	if not _expect(not rooms.call("take_damage", 9999), "Waxy Cuticle should block a hit."):
		return
	rooms.call("reset_combat_motion")
	rooms.call("take_damage", 9999)
	if not _expect(rooms.get("current_health") > 0, "Second Leaf should prevent one death."):
		return
	rooms.call("reset_combat_motion")
	rooms.call("take_damage", 9999)
	if not _expect(rooms.get("current_health") == 0, "Second Leaf should only work once."):
		return
	nodes.append_array(["buried_cache", "root_hairs", "sap_flow"])
	roots.set("unlocked_meta_nodes", nodes)
	rooms.call("apply_meta_combat_effects", roots.call("get_meta_combat_effects"))
	rooms.set("current_health", 20)
	var floor_option := {"seed": rooms.get("run_seed"), "rooms": rooms.get("rooms").duplicate(true)}
	rooms.call("_load_floor_option", floor_option)
	var healed: int = 20 + ceili(rooms.get("stats").max_health * 0.1)
	if not _expect(rooms.get("current_health") == healed, "Sap Flow should heal on a new floor."):
		return
	if not _expect(
		is_equal_approx(roots.call("get_meta_effect", "skill_reach"), 0.15),
		"Root Hairs should widen skill spots."
	):
		return
	roots.set("meta_save_path", "user://experience_prototype_test.cfg")
	# Thicker Bark needs Silk Guard, and Deeper Reach needs Extra Shoot. Growing those
	# two branches costs 1 each, so 27 of the 30 points remain.
	var grown: Array[String] = ["seed", "trunk", "silk_guard", "extra_shoot"]
	roots.set("unlocked_meta_nodes", grown)
	roots.set("meta_total_fertilizer", 30)
	roots.set("meta_skill_points", 27)
	var upgrades: Array = roots.get_script().get_script_constant_map()["REPEAT_UPGRADES"]
	for _purchase in range(6):
		roots.call("_buy_repeat_upgrade", upgrades[0])
	if not _expect(
		roots.get("meta_skill_points") == 12
		and is_equal_approx(roots.call("get_meta_effect", "health_bonus"), 0.1),
		"Thicker Bark should cost 1 to 5 and stop at five levels."
	):
		return
	roots.call("_buy_repeat_upgrade", upgrades[2])
	roots.set("repeat_levels", {})
	roots.call("_load_meta_progression")
	if not _expect(
		roots.get("meta_skill_points") == 11
		and is_equal_approx(roots.call("_get_meta_root_stat_bonus")["DAMAGE"], 0.1),
		"Repeatable levels should persist."
	):
		return
	# Supple Stem (index 1) hangs off Silk Guard, which is owned here.
	var bark_screen: Vector2 = (
		upgrades[1]["position"] + roots.get("camera_offset")
	) * float(roots.get("camera_zoom"))
	roots.call("_handle_meta_tree_click", bark_screen)
	if not _expect(
		int(roots.get("repeat_levels").get(upgrades[1]["id"], 0)) == 1,
		"Clicking a repeatable on the tree should buy a level."
	):
		return
	roots.call("_handle_meta_tree_reset_click")
	roots.call("_handle_meta_tree_reset_click")
	if not _expect(
		roots.get("meta_skill_points") == 30 and roots.get("repeat_levels").is_empty(),
		"Reset should refund repeatable upgrades."
	):
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://experience_prototype_test.cfg"))
	print("Experience checks passed.")
	quit()


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
