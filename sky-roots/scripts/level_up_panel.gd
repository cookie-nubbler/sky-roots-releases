extends CanvasLayer

signal part_chosen(part_id: String)
signal skipped
signal reroll_requested

const RootPieceView := preload("res://scripts/root_piece_view.gd")
const RootFamilies := preload("res://scripts/root_families.gd")
const HudArt := preload("res://scripts/hud_art.gd")
const INPUT_GUARD_SECONDS := 0.35
const CARD_SIZE := Vector2(188.0, 344.0)
const PICTURE_AREA := Rect2(14.0, 26.0, 160.0, 84.0)
const BUTTON_SIZE := Vector2(250.0, 38.0)
const BORDER_COLOR := Color("#4a3a2b")
const CARD_COLOR := Color("#1a2524")
const CARD_HOVER_COLOR := Color("#26352f")
const CARD_PRESSED_COLOR := Color("#30443c")
const SWAY_INTERVAL := 0.1
const JOINT_NAMES := ["no joints", "one joint", "two joints", "three joints"]

var option_ids: Array[String] = []
var cards: Array[Button] = []
var rerolls_remaining := 0
var open_time_ms := 0
var sway_time := 0.0
var title_label: Label
var cards_row: HBoxContainer
var skip_button: Button
# What skipping gives. Read when the panel opens.
var skip_text := "Skip and heal 10%"
var reroll_button: Button


func _ready() -> void:
	layer = 50
	# Must keep responding while the rest of the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	# Only the right two thirds, so the root map on the left stays usable.
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.04, 0.82)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.anchor_left = 1.0 / 3.0
	shade.anchor_right = 1.0
	shade.anchor_top = 0.0
	shade.anchor_bottom = 1.0
	shade.offset_bottom = -24.0
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	center.add_child(column)
	title_label = _make_label(26, Color("#fff1bc"))
	column.add_child(title_label)
	column.add_child(_make_label(14, Color("#afc3b9"),
		"Pick a root. The map on the left still works, so look before you choose."))
	cards_row = HBoxContainer.new()
	cards_row.add_theme_constant_override("separation", 12)
	cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(cards_row)
	var buttons_row := HBoxContainer.new()
	buttons_row.add_theme_constant_override("separation", 12)
	buttons_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(buttons_row)
	skip_button = _make_button("%s   [Backspace]" % skip_text)
	skip_button.pressed.connect(_on_skip_pressed)
	buttons_row.add_child(skip_button)
	reroll_button = _make_button("Reroll")
	reroll_button.pressed.connect(_on_reroll_pressed)
	buttons_row.add_child(reroll_button)


func _process(delta: float) -> void:
	if not visible:
		return
	sway_time += delta
	if sway_time < SWAY_INTERVAL:
		return
	sway_time = 0.0
	for card in cards:
		card.queue_redraw()


# Each option is {"id", "name", "effect", "color", "body", "joints", "stock",
# "family", "joined"}. joined is the size of the family's largest joined group.
func open(title: String, options: Array[Dictionary], rerolls_left: int) -> void:
	for card in cards:
		cards_row.remove_child(card)
		card.queue_free()
	cards.clear()
	option_ids.clear()
	title_label.text = title
	for index in range(options.size()):
		option_ids.append(options[index]["id"])
		var card := _make_card(index, options[index])
		cards.append(card)
		cards_row.add_child(card)
	rerolls_remaining = rerolls_left
	skip_button.text = "%s   [Backspace]" % skip_text
	reroll_button.visible = rerolls_left > 0
	reroll_button.text = "Reroll, %d left   [Q]" % rerolls_left
	open_time_ms = Time.get_ticks_msec()
	visible = true


func choose(index: int) -> void:
	if not visible or index < 0 or index >= option_ids.size():
		return
	visible = false
	part_chosen.emit(option_ids[index])


func skip() -> void:
	if not visible:
		return
	visible = false
	skipped.emit()


# Leaves the panel open: the owner opens it again with the new options.
func reroll() -> void:
	if not visible or rerolls_remaining <= 0:
		return
	reroll_requested.emit()


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	var index: int = [KEY_1, KEY_2, KEY_3, KEY_4].find(key)
	if index < 0 and key != KEY_BACKSPACE and key != KEY_Q:
		return
	# The map must not react to these keys while the panel is open.
	get_viewport().set_input_as_handled()
	if _input_locked():
		return
	if index >= 0:
		choose(index)
	elif key == KEY_BACKSPACE:
		skip()
	else:
		reroll()


func _input_locked() -> bool:
	return float(Time.get_ticks_msec() - open_time_ms) < INPUT_GUARD_SECONDS * 1000.0


func _on_card_pressed(index: int) -> void:
	if not _input_locked():
		choose(index)


func _on_skip_pressed() -> void:
	if not _input_locked():
		skip()


func _on_reroll_pressed() -> void:
	if not _input_locked():
		reroll()


func _make_card(index: int, option: Dictionary) -> Button:
	var color: Color = option["color"]
	var card := Button.new()
	card.custom_minimum_size = CARD_SIZE
	card.focus_mode = Control.FOCUS_NONE
	card.add_theme_stylebox_override("normal", HudArt.box(CARD_COLOR, BORDER_COLOR))
	card.add_theme_stylebox_override("hover", HudArt.box(CARD_HOVER_COLOR, color))
	card.add_theme_stylebox_override("pressed", HudArt.box(CARD_PRESSED_COLOR, color))
	card.draw.connect(_draw_card.bind(card, index, option))
	card.pressed.connect(_on_card_pressed.bind(index))
	return card


func _draw_card(card: Button, index: int, option: Dictionary) -> void:
	var font := ThemeDB.fallback_font
	var color: Color = option["color"]
	var joints: int = option["joints"]
	var stock: int = option["stock"]
	var joint_text: String = JOINT_NAMES[joints] if joints < JOINT_NAMES.size() else "%d joints" % joints
	card.draw_string(font, Vector2(10.0, 18.0), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#e8cf82"))
	RootPieceView.draw_icon(card, option["id"], option["family"], option["body"], color, PICTURE_AREA)
	card.draw_string(font, Vector2(0.0, 136.0), String(option["name"]).to_upper(),
		HORIZONTAL_ALIGNMENT_CENTER, CARD_SIZE.x, 18, color)
	card.draw_string(font, Vector2(0.0, 156.0), joint_text,
		HORIZONTAL_ALIGNMENT_CENTER, CARD_SIZE.x, 12, Color("#e8f2e7"))
	if stock > 0:
		card.draw_string(font, Vector2(0.0, 173.0), "in stock: %d" % stock,
			HORIZONTAL_ALIGNMENT_CENTER, CARD_SIZE.x, 12, Color("#afc3b9"))
	card.draw_multiline_string(font, Vector2(12.0, 200.0), option["effect"],
		HORIZONTAL_ALIGNMENT_CENTER, 164.0, 14, 4, Color("#d5e2d8"))
	_draw_family(card, font, option["family"], option["joined"])


# The family's name and progress, then the next gift that joining more roots would earn.
func _draw_family(card: Button, font: Font, family_id: String, joined: int) -> void:
	var family: Dictionary = RootFamilies.FAMILIES[family_id]
	var next_gift := RootFamilies.tier(joined)
	card.draw_line(Vector2(24.0, 264.0), Vector2(CARD_SIZE.x - 24.0, 264.0), Color(family["color"], 0.4), 1.0)
	card.draw_string(font, Vector2(0.0, 283.0), "%s  %s" % [family["name"], RootFamilies.progress_text(joined)],
		HORIZONTAL_ALIGNMENT_CENTER, CARD_SIZE.x, 14, family["color"])
	var text := "Both family gifts earned."
	if next_gift < RootFamilies.STEPS.size():
		text = "%d joined: %s" % [RootFamilies.STEPS[next_gift], family["gifts"][next_gift]]
	card.draw_multiline_string(font, Vector2(10.0, 299.0), text,
		HORIZONTAL_ALIGNMENT_CENTER, CARD_SIZE.x - 20.0, 11, 3, Color("#afc3b9"))


func _make_label(font_size: int, color: Color, text := "") -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON_SIZE
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override("normal", HudArt.box(CARD_COLOR, BORDER_COLOR))
	button.add_theme_stylebox_override("hover", HudArt.box(CARD_HOVER_COLOR, BORDER_COLOR))
	button.add_theme_stylebox_override("pressed", HudArt.box(CARD_PRESSED_COLOR, BORDER_COLOR))
	return button
