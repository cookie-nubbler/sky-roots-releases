extends CanvasLayer

# The screen shown when a run ends: a death, a victory, or a run the player left.

signal again_requested
signal tree_requested

const MenuKit := preload("res://scripts/menu_kit.gd")
const MenuIcons := preload("res://scripts/menu_icons.gd")
const RunEndArt := preload("res://scripts/run_end_art.gd")

const TITLES := {
	"death": "THE LEAF HAS FALLEN",
	"victory": "THE TREE IS SAFE",
	"abandoned": "THE LEAF CAME HOME",
}
const OUTLINE := Color("#08110f")
const TITLE_TIME := 0.35
const STAT_GAP := 0.09
const ENTRY_GAP := 0.22
const FADE := 0.25
const COUNT_TIME := 0.7
const TREE_FADE := 0.3
const BUTTON_FADE := 0.25
const SKIP_DELAY_MS := 600

var revealing := false
var again_button: Button
var tree_button: Button
var picture: Control

var _outcome := "death"
var _tree: Dictionary = {}
var _total := 0
var _opened_at := 0
var _choice_made := false
var _tween: Tween
var _total_label: Label
var _column: VBoxContainer
# Why another leaf cannot be sent now, shown on its button. Empty when it can.
var _again_note := ""
var _fading: Array[Control] = []
var _stat_rows: Array[Control] = []
var _fert_rows: Array[Control] = []


func _init() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func open(result: Dictionary) -> void:
	_clear()
	_outcome = str(result.get("outcome", "death"))
	_tree = result.get("tree", {})
	_total = int(result.get("total", 0))
	_choice_made = false
	_again_note = ""
	_opened_at = Time.get_ticks_msec()
	_tween = create_tween()
	_tween.set_ignore_time_scale(true)
	_tween.set_parallel(true)
	_build(result)
	revealing = true
	visible = true


func close() -> void:
	_kill_tween()
	revealing = false
	visible = false


func skip_reveal() -> void:
	if not revealing:
		return
	_kill_tween()
	for node in _fading:
		node.modulate.a = 1.0
	if _total_label != null:
		_total_label.text = str(_total)
	_finish_reveal()


func _input(event: InputEvent) -> void:
	if not visible or not revealing:
		return
	var key := event as InputEventKey
	var mouse := event as InputEventMouseButton
	var pressed := (key != null and key.pressed and not key.echo) or (mouse != null and mouse.pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if Time.get_ticks_msec() - _opened_at >= SKIP_DELAY_MS:
		skip_reveal()


func _process(_delta: float) -> void:
	if visible and picture != null:
		picture.queue_redraw()


func _build(result: Dictionary) -> void:
	var stats: Array = result.get("stats", [])
	var entries: Array = result.get("fertilizer", [])
	var trees: Array = result.get("new_trees", [])
	var saved := bool(result.get("saved", true))

	picture = Control.new()
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_STOP
	picture.draw.connect(_draw_picture)
	add_child(picture)

	# The column sits in the lower part of the window, 28 px above the bottom edge.
	_column = VBoxContainer.new()
	_column.anchor_left = 0.0
	_column.anchor_right = 1.0
	_column.anchor_top = 1.0
	_column.anchor_bottom = 1.0
	_column.offset_left = 24.0
	_column.offset_right = -24.0
	_column.offset_top = -28.0
	_column.offset_bottom = -28.0
	_column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_theme_constant_override("separation", 10)
	add_child(_column)

	var title := _centred_label(TITLES.get(_outcome, ""), 40, MenuKit.TITLE, 8)
	var place := _centred_label(str(result.get("place", "")), 16, MenuKit.TEXT, 6)
	_column.add_child(title)
	_column.add_child(place)
	_reveal(title, 0.0, TITLE_TIME)
	_reveal(place, 0.0, TITLE_TIME)

	var stats_row := _centred_row(34)
	var stats_panel := _shrink_panel(stats_row)
	_column.add_child(stats_panel)
	_reveal(stats_panel, TITLE_TIME, FADE)
	for index in stats.size():
		var stat: Dictionary = stats[index]
		var row := MenuKit.stat(str(stat["icon"]), str(stat["value"]), str(stat["caption"]))
		stats_row.add_child(row)
		_stat_rows.append(row)
		_reveal(row, TITLE_TIME + index * STAT_GAP, FADE)
	var stats_end := TITLE_TIME + maxi(stats.size() - 1, 0) * STAT_GAP + FADE

	# Fertilizer: the entries, then "=" and the total, which counts up.
	var fert_start := stats_end
	var fert_box := VBoxContainer.new()
	fert_box.add_theme_constant_override("separation", 8)
	var fert_row := _centred_row(16)
	fert_box.add_child(fert_row)
	var fert_panel := _shrink_panel(fert_box)
	# New trees go beside the fertilizer, so the title stays below the picture.
	var pay_row := _centred_row(12)
	pay_row.add_child(fert_panel)
	_column.add_child(pay_row)
	_reveal(fert_panel, fert_start, FADE)
	if entries.is_empty():
		var none := MenuKit.label("No fertilizer this time.", 16, MenuKit.TEXT)
		fert_row.add_child(none)
		_fert_rows.append(none)
		_reveal(none, fert_start, FADE)
	for index in entries.size():
		var entry: Dictionary = entries[index]
		var row := MenuKit.stat(str(entry["icon"]), "+%d" % int(entry["amount"]), str(entry["caption"]))
		fert_row.add_child(row)
		_fert_rows.append(row)
		_reveal(row, fert_start + index * ENTRY_GAP, FADE)
	var entries_end := fert_start + maxi(entries.size() - 1, 0) * ENTRY_GAP + FADE
	var fert_end := entries_end
	if not entries.is_empty():
		var equals := MenuKit.label("=", 26, MenuKit.TITLE)
		var total_row := MenuKit.stat("fertilizer", "0", "fertilizer", 30)
		fert_row.add_child(equals)
		fert_row.add_child(total_row)
		_total_label = _value_label(total_row)
		_reveal(equals, entries_end, FADE)
		_reveal(total_row, entries_end, FADE)
		_tween.tween_method(_set_total, 0.0, float(_total), COUNT_TIME).set_delay(entries_end)
		fert_end = entries_end + COUNT_TIME
	if not saved and _total > 0:
		var warning := _centred_label("The fertilizer could not be saved.", 14, MenuKit.DANGER)
		fert_box.add_child(warning)
		_reveal(warning, entries_end, FADE)

	var trees_end := fert_end
	if not trees.is_empty():
		var trees_row := _centred_row(28)
		for tree: Dictionary in trees:
			var entry := HBoxContainer.new()
			entry.add_theme_constant_override("separation", 10)
			entry.add_child(_leaf_icon(tree))
			entry.add_child(MenuKit.label("New tree: %s" % str(tree["name"]), 18, MenuKit.GOOD))
			trees_row.add_child(entry)
		var trees_panel := _shrink_panel(trees_row)
		pay_row.add_child(trees_panel)
		_reveal(trees_panel, fert_end, TREE_FADE)
		trees_end = fert_end + TREE_FADE

	again_button = MenuKit.button("Send another leaf" if _again_note == "" else _again_note, "retry", true)
	again_button.custom_minimum_size = Vector2(230.0, 42.0)
	again_button.disabled = true
	again_button.pressed.connect(_choose.bind(again_requested))
	tree_button = MenuKit.button("Back to the tree", "tree")
	tree_button.custom_minimum_size = Vector2(230.0, 42.0)
	tree_button.disabled = true
	tree_button.pressed.connect(_choose.bind(tree_requested))
	var button_row := _centred_row(16)
	button_row.add_child(again_button)
	button_row.add_child(tree_button)
	_column.add_child(button_row)
	_reveal(button_row, trees_end, BUTTON_FADE)
	_tween.tween_callback(_finish_reveal).set_delay(trees_end + BUTTON_FADE)


# Hides a part and schedules its fade-in on the tween.
func _reveal(node: Control, start: float, length: float) -> void:
	node.modulate.a = 0.0
	_fading.append(node)
	_tween.tween_property(node, "modulate:a", 1.0, length).set_delay(start)


func _finish_reveal() -> void:
	revealing = false
	again_button.disabled = _again_note != ""
	tree_button.disabled = false
	(tree_button if again_button.disabled else again_button).grab_focus()


func _choose(chosen: Signal) -> void:
	if revealing or _choice_made:
		return
	_choice_made = true
	again_button.disabled = true
	tree_button.disabled = true
	chosen.emit()


# For co-op: someone has to answer, or went to the tree. The way to the tree stays open.
func block_again(note: String) -> void:
	_again_note = note
	if again_button == null or not visible:
		return
	again_button.text = note
	again_button.disabled = true
	_choice_made = false
	tree_button.disabled = revealing


func _set_total(value: float) -> void:
	if _total_label != null:
		_total_label.text = str(int(roundf(value)))


func _draw_picture() -> void:
	RunEndArt.draw(picture, _outcome, _tree, picture.size, _elapsed())


func _elapsed() -> float:
	return float(Time.get_ticks_msec() - _opened_at) / 1000.0


func _clear() -> void:
	_kill_tween()
	_fading.clear()
	_stat_rows.clear()
	_fert_rows.clear()
	_total_label = null
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _kill_tween() -> void:
	if _tween != null:
		_tween.kill()
	_tween = null


func _value_label(row: HBoxContainer) -> Label:
	return row.get_child(1).get_child(0) as Label


func _centred_label(text: String, font_size: int, color: Color, outline := 0) -> Label:
	var made := MenuKit.label(text, font_size, color)
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if outline > 0:
		made.add_theme_color_override("font_outline_color", OUTLINE)
		made.add_theme_constant_override("outline_size", outline)
	return made


func _centred_row(separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_theme_constant_override("separation", separation)
	return row


func _shrink_panel(content: Control) -> PanelContainer:
	var panel := MenuKit.panel()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_child(content)
	return panel


func _leaf_icon(tree: Dictionary) -> Control:
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(56.0, 56.0)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void:
		MenuIcons.draw_leaf(icon, tree, icon.size * 0.5, 48.0)
	)
	return icon
