extends SceneTree

# Checks the end-of-run screen: outcomes, reveal, input, buttons and reopening.

const TITLES := {
	"death": "THE LEAF HAS FALLEN",
	"victory": "THE TREE IS SAFE",
	"abandoned": "THE LEAF CAME HOME",
}


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	await process_frame
	var screen_script = load("res://scripts/run_end_screen.gd")
	var screen = screen_script.new()
	root.add_child(screen)
	var tree: Dictionary = load("res://scripts/tree_types.gd").tree("oak")
	var pine := {"name": "Pine", "leaf": tree["leaf"], "leaf_color": tree["leaf_color"]}
	var fir := {"name": "Fir", "leaf": tree["leaf"], "leaf_color": tree["leaf_color"]}
	var fert := [
		{"icon": "fertilizer", "amount": 2, "caption": "bug"},
		{"icon": "fertilizer", "amount": 3, "caption": "stone"},
	]

	for outcome in ["death", "victory", "abandoned"]:
		screen.open(_result(outcome, tree, [], 0, []))
		if not _expect(screen.visible, "The screen should be visible after open."):
			return
		if not _expect(_has_label(screen, TITLES[outcome]), "%s should show its title." % outcome):
			return
		screen.skip_reveal()

	screen.open(_result("death", tree, fert, 5, []))
	if not _expect(
		screen.revealing and screen.again_button.disabled and screen.tree_button.disabled,
		"Buttons should be disabled during the reveal."
	):
		return
	screen.skip_reveal()
	if not _expect(
		not screen.revealing and not screen.again_button.disabled and not screen.tree_button.disabled,
		"Buttons should be enabled after skip_reveal()."
	):
		return
	if not _expect(screen._total_label.text == "5", "The total should show 5 after skipping."):
		return

	screen.open(_result("victory", tree, fert, 5, []))
	var started := Time.get_ticks_msec()
	while screen.revealing and Time.get_ticks_msec() - started < 5000:
		await process_frame
	if not _expect(
		not screen.revealing and not screen.again_button.disabled,
		"The reveal should end by itself within 5 seconds."
	):
		return
	screen.skip_reveal()

	screen.open(_result("abandoned", tree, fert, 5, []))
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_SPACE
	screen._input(key)
	if not _expect(screen.revealing, "A key press before 0.6 s should not skip the reveal."):
		return
	await create_timer(0.7).timeout
	screen._input(key)
	if not _expect(not screen.revealing, "A key press after 0.6 s should skip the reveal."):
		return

	var counts := {"again": 0, "tree": 0}
	screen.again_requested.connect(func() -> void: counts["again"] += 1)
	screen.tree_requested.connect(func() -> void: counts["tree"] += 1)
	screen.open(_result("death", tree, fert, 5, []))
	screen.skip_reveal()
	screen.again_button.pressed.emit()
	screen.again_button.pressed.emit()
	if not _expect(counts["again"] == 1 and counts["tree"] == 0, "Send another should emit once."):
		return
	screen.open(_result("death", tree, fert, 5, []))
	screen.skip_reveal()
	screen.tree_button.pressed.emit()
	if not _expect(counts["tree"] == 1 and counts["again"] == 1, "Back to the tree should emit once."):
		return

	screen.open(_result("victory", tree, [], 0, [pine, fir]))
	if not _expect(_has_label(screen, "No fertilizer this time."), "An empty fertilizer list should say so."):
		return
	if not _expect(
		_has_label(screen, "New tree: Pine") and _has_label(screen, "New tree: Fir"),
		"Two new trees should each get a label."
	):
		return
	screen.skip_reveal()

	screen.open(_result("death", tree, fert, 5, [], false))
	screen.skip_reveal()
	if not _expect(_has_label(screen, "The fertilizer could not be saved."), "An unsaved fertilizer should be reported."):
		return

	screen.open(_result("death", tree, fert, 5, [pine]))
	screen.skip_reveal()
	var first_children: int = screen.get_child_count()
	var first_stats: int = screen._stat_rows.size()
	var first_fert: int = screen._fert_rows.size()
	screen.open(_result("death", tree, fert, 5, [pine]))
	screen.skip_reveal()
	if not _expect(
		screen.get_child_count() == first_children
		and screen._stat_rows.size() == first_stats
		and screen._fert_rows.size() == first_fert
		and first_stats == 3 and first_fert == 2,
		"Reopening should leave no controls from the first open."
	):
		return

	print("Run end screen checks passed.")
	quit(0)


func _result(
	outcome: String, tree: Dictionary, fertilizer: Array, total: int, new_trees: Array, saved := true
) -> Dictionary:
	return {
		"outcome": outcome,
		"tree": tree,
		"place": "Root Hollow",
		"stats": [
			{"icon": "heart", "value": "3", "caption": "hearts"},
			{"icon": "clock", "value": "4:12", "caption": "time"},
			{"icon": "bug", "value": "27", "caption": "bugs"},
		],
		"fertilizer": fertilizer,
		"total": total,
		"saved": saved,
		"new_trees": new_trees,
	}


func _has_label(node: Node, text: String) -> bool:
	for child in node.get_children():
		var label := child as Label
		if label != null and label.text == text:
			return true
		if _has_label(child, text):
			return true
	return false


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false
