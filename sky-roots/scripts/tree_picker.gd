extends Control

# The lobby's tree picker. Collapsed, it shows the tree that is growing. Opened, it shows
# one tree at a time with its stats, weapon, trait, ability and stat zone, and a button
# to grow it, buy it, or say what it needs. All sizes and text positions come from
# _layout(), so drawing and clicks always agree.

const TreeTypes := preload("res://scripts/tree_types.gd")
const Weapons := preload("res://scripts/weapons.gd")
const HudArt := preload("res://scripts/hud_art.gd")

# Narrow enough to leave the leftmost bud of the tree clickable.
const CLOSED_SIZE := Vector2(190.0, 46.0)
const OPEN_WIDTH := 252.0
const MAX_HEIGHT := 520.0

const FILL := Color("#1a2524")
const BORDER := Color("#4a3a2b")
const BUTTON_FILL := Color("#33281e")
const BUTTON_BORDER := Color("#d9ae74")
const DISABLED_FILL := Color("#1b2120")
const DISABLED_BORDER := Color("#3d4a47")
const TITLE_COLOR := Color("#fff1bc")
const LABEL_COLOR := Color("#e8cf82")
const TEXT_COLOR := Color("#d5e2d8")
const SOFT_COLOR := Color("#8fa39a")
const STATUS_COLOR := Color("#b5d35c")
const LOCKED_RING := Color("#5d6b67")

# The root system node. The lobby sets it before adding this picker.
var root_system: Node
# The tree on the open card. Starts at the growing tree in _ready.
var shown_index := 0
var open := false

var _hover := ""
var _drawn_state := 0


func _ready() -> void:
	# Take clicks inside the card only, so the map behind still gets clicks outside it.
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(_on_mouse_exited)
	shown_index = maxi(TreeTypes.TREE_IDS.find(_selected_id()), 0)
	_refresh()


func _process(_delta: float) -> void:
	# The root system changes outside this node, so check for changes each frame.
	if _state_hash() != _drawn_state:
		_refresh()


# Public for tests: opens the card on one tree.
func show_tree(tree_id: String) -> void:
	var index := TreeTypes.TREE_IDS.find(tree_id)
	if index < 0:
		return
	shown_index = index
	open = true
	_refresh()


# Public for tests: does what the bottom button does. Returns whether it worked.
func press_action() -> bool:
	var tree_id := _shown_id()
	var worked := false
	if tree_id == _selected_id():
		worked = false
	elif _unlocked(tree_id):
		worked = bool(root_system.call("select_tree", tree_id))
	else:
		var unlock: Dictionary = TreeTypes.tree(tree_id).get("unlock", {})
		if unlock.has("fertilizer") and _points() >= int(unlock["fertilizer"]):
			worked = bool(root_system.call("buy_tree", tree_id))
	_refresh()
	return worked


func _input(event: InputEvent) -> void:
	# Keys are read before the GUI so the arrows work even when a lobby button has focus.
	if not open or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_LEFT:
		_step(-1)
	elif key.keycode == KEY_RIGHT:
		_step(1)
	elif key.keycode == KEY_ESCAPE:
		open = false
		_refresh()
	else:
		return
	get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		# Only redraw when the hovered part changes.
		var motion := event as InputEventMouseMotion
		var hot := _hit_at(motion.position)
		if hot != _hover:
			_hover = hot
			queue_redraw()
		return
	# Only the left button counts, so the mouse wheel is left for the map.
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
			accept_event()
			_handle_click(button.position)


func _on_mouse_exited() -> void:
	_hover = ""
	queue_redraw()


func _handle_click(point: Vector2) -> void:
	var hit := _hit_at(point)
	if not open:
		if hit == "card":
			show_tree(_selected_id())
		return
	var count := TreeTypes.TREE_IDS.size()
	match hit:
		"close":
			open = false
		"prev":
			shown_index = posmod(shown_index - 1, count)
		"next":
			shown_index = posmod(shown_index + 1, count)
		"action":
			press_action()
	_refresh()


func _step(direction: int) -> void:
	shown_index = posmod(shown_index + direction, TreeTypes.TREE_IDS.size())
	_refresh()


# Sets the size to the current card and asks for a redraw.
func _refresh() -> void:
	_drawn_state = _state_hash()
	var layout: Dictionary = _layout()
	size = layout["size"]
	queue_redraw()


func _hit_at(point: Vector2) -> String:
	var layout: Dictionary = _layout()
	var hits: Dictionary = layout["hits"]
	for id in hits:
		if (hits[id] as Rect2).has_point(point):
			return id
	return ""


func _state_hash() -> int:
	var flags: Array = []
	for tree_id in TreeTypes.TREE_IDS:
		flags.append(_unlocked(tree_id))
	return hash([open, shown_index, _selected_id(), _points(), flags])


# Every position and size the picker uses, for both drawing and clicks.
# Text positions are the top of each line; _text turns them into baselines.
func _layout() -> Dictionary:
	var font := ThemeDB.fallback_font
	if not open:
		var growing: Dictionary = TreeTypes.tree(_selected_id())
		return {
			"size": CLOSED_SIZE,
			"boxes": [{"id": "card", "kind": "card", "rect": Rect2(Vector2.ZERO, CLOSED_SIZE)}],
			"hits": {"card": Rect2(Vector2.ZERO, CLOSED_SIZE)},
			"texts": [
				_text(Vector2(38.0, 8.0), "Your tree", 11, SOFT_COLOR, -1.0, HORIZONTAL_ALIGNMENT_LEFT),
				_text(Vector2(38.0, 21.0), str(growing["name"]), 13, TITLE_COLOR, 144.0, HORIZONTAL_ALIGNMENT_LEFT),
				_text(Vector2(CLOSED_SIZE.x - 78.0, 8.0), "change", 11, LABEL_COLOR, 64.0, HORIZONTAL_ALIGNMENT_RIGHT),
			],
			"dots": [],
			"leaves": [{"center": Vector2(20.0, 23.0), "color": growing["leaf_color"]}],
		}

	var tree: Dictionary = TreeTypes.tree(_shown_id())
	var width := OPEN_WIDTH
	var inner := width - 28.0
	var texts: Array = []
	var boxes: Array = [{"id": "card", "kind": "card", "rect": Rect2()}]
	var hits := {}
	var dots: Array = []

	# Top band: a caption and the close cross.
	texts.append(_text(Vector2(14.0, 8.0), "Your tree", 11, SOFT_COLOR, -1.0, HORIZONTAL_ALIGNMENT_LEFT))
	var close_rect := Rect2(width - 30.0, 6.0, 22.0, 22.0)
	boxes.append({"id": "close", "kind": "button", "rect": close_rect})
	hits["close"] = close_rect

	# Arrow row with the tree's name between the arrows.
	var row_top := 36.0
	var prev_rect := Rect2(12.0, row_top, 26.0, 26.0)
	var next_rect := Rect2(width - 38.0, row_top, 26.0, 26.0)
	boxes.append({"id": "prev", "kind": "button", "rect": prev_rect})
	boxes.append({"id": "next", "kind": "button", "rect": next_rect})
	hits["prev"] = prev_rect
	hits["next"] = next_rect
	var title_top := row_top + (26.0 - font.get_height(17)) * 0.5
	texts.append(_text(Vector2(42.0, title_top), str(tree["name"]), 17, TITLE_COLOR, width - 84.0, HORIZONTAL_ALIGNMENT_CENTER))

	# One dot per tree. The dot for the tree on the card is bigger.
	var count := TreeTypes.TREE_IDS.size()
	for i in count:
		var dot_id: String = TreeTypes.TREE_IDS[i]
		var dot_tree: Dictionary = TreeTypes.tree(dot_id)
		dots.append({
			"center": Vector2(width * 0.5 + (i - (count - 1) * 0.5) * 14.0, 75.0),
			"radius": 5.0 if i == shown_index else 3.5,
			"unlocked": _unlocked(dot_id),
			"color": dot_tree["leaf_color"],
		})

	var y := 88.0
	var summary := _text(Vector2(14.0, y), str(tree["summary"]), 13, TEXT_COLOR, inner, HORIZONTAL_ALIGNMENT_LEFT, true)
	texts.append(summary)
	y += float(summary["height"]) + 12.0

	# Labelled lines. Each one is left out when the tree does not have it.
	var blocks: Array = []
	blocks.append({"label": "Stats", "lead": "", "lead_color": TEXT_COLOR, "body": str(tree["stat_text"])})
	var weapon: Dictionary = Weapons.weapon(str(tree["weapon"]))
	blocks.append({"label": "Weapon", "lead": str(weapon["name"]), "lead_color": TITLE_COLOR, "body": str(weapon["description"])})
	if tree.has("trait"):
		var trait_data: Dictionary = tree["trait"]
		blocks.append({"label": "Trait", "lead": str(trait_data["name"]), "lead_color": TITLE_COLOR, "body": str(trait_data["description"])})
	if tree.has("ability"):
		var ability: Dictionary = tree["ability"]
		blocks.append({
			"label": "Q", "lead": str(ability["name"]), "lead_color": TITLE_COLOR,
			"body": "%s Every %d s." % [str(ability["description"]), int(ability["cooldown"])],
		})
	if tree.has("zone"):
		var zone: Dictionary = tree["zone"]
		blocks.append({"label": "Own zone", "lead": str(zone["stat"]), "lead_color": zone["color"], "body": str(zone["description"])})

	# The label and the name share one line, so the card stays under its height cap.
	for block: Dictionary in blocks:
		var label := str(block["label"])
		var lead_text := str(block["lead"])
		var label_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11).x
		var label_top := y
		var line_height := font.get_height(11)
		if lead_text != "":
			# Both lines sit on one baseline, so the 11 px label lines up with the 13 px name.
			label_top = y + font.get_ascent(13) - font.get_ascent(11)
			var lead_x := 14.0 + label_width + 6.0
			texts.append(_text(Vector2(lead_x, y), lead_text, 13, block["lead_color"], inner - label_width - 6.0, HORIZONTAL_ALIGNMENT_LEFT))
			line_height = font.get_height(13)
		texts.append(_text(Vector2(14.0, label_top), label, 11, LABEL_COLOR, -1.0, HORIZONTAL_ALIGNMENT_LEFT))
		y += line_height
		var body := _text(Vector2(14.0, y), str(block["body"]), 13, TEXT_COLOR, inner, HORIZONTAL_ALIGNMENT_LEFT, true)
		texts.append(body)
		y += float(body["height"]) + 8.0

	# Bottom: one button, a status line, or a padlock with what it needs.
	y += 4.0
	var row_height := 34.0
	var action_rect := Rect2(14.0, y, inner, row_height)
	var text_top := y + (row_height - font.get_height(13)) * 0.5
	var tree_id := _shown_id()
	var unlock: Dictionary = tree.get("unlock", {})
	var extra := {}
	if tree_id == _selected_id():
		texts.append(_text(Vector2(14.0, text_top), "Growing now", 13, STATUS_COLOR, inner, HORIZONTAL_ALIGNMENT_CENTER))
	elif _unlocked(tree_id):
		boxes.append({"id": "action", "kind": "button", "rect": action_rect, "enabled": true})
		hits["action"] = action_rect
		texts.append(_text(Vector2(14.0, text_top), "Grow this tree", 13, TITLE_COLOR, inner, HORIZONTAL_ALIGNMENT_CENTER))
	elif unlock.has("fertilizer"):
		var cost := int(unlock["fertilizer"])
		var can_afford := _points() >= cost
		var label := ("Buy for %d fertilizer" % cost) if can_afford else ("Needs %d fertilizer" % cost)
		boxes.append({"id": "action", "kind": "button", "rect": action_rect, "enabled": can_afford})
		if can_afford:
			hits["action"] = action_rect
		texts.append(_text(Vector2(14.0, text_top), label, 13, TITLE_COLOR if can_afford else SOFT_COLOR, inner, HORIZONTAL_ALIGNMENT_CENTER))
	elif unlock.has("feat"):
		# Wrapped text sits to the right of a small padlock.
		var feat_text := "%s to unlock" % str(TreeTypes.FEATS[unlock["feat"]])
		var feat := _text(Vector2(36.0, y + 2.0), feat_text, 13, TEXT_COLOR, inner - 22.0, HORIZONTAL_ALIGNMENT_LEFT, true)
		texts.append(feat)
		row_height = maxf(row_height, float(feat["height"]) + 4.0)
		extra["padlock"] = Vector2(14.0, y + 4.0)
	else:
		texts.append(_text(Vector2(14.0, text_top), "Not available yet", 13, SOFT_COLOR, inner, HORIZONTAL_ALIGNMENT_CENTER))
	y += row_height

	# Fit the height to the content, but never past the screen budget.
	var height := minf(y + 14.0, MAX_HEIGHT)
	boxes[0]["rect"] = Rect2(Vector2.ZERO, Vector2(width, height))
	var layout := {
		"size": Vector2(width, height),
		"boxes": boxes,
		"hits": hits,
		"texts": texts,
		"dots": dots,
		"leaves": [],
	}
	layout.merge(extra)
	return layout


func _draw() -> void:
	var layout: Dictionary = _layout()
	var font := ThemeDB.fallback_font

	for box: Dictionary in layout["boxes"]:
		var id: String = box["id"]
		var rect: Rect2 = box["rect"]
		var enabled: bool = box.get("enabled", true)
		var hot := enabled and _hover == id
		if box["kind"] == "card":
			HudArt.card(self, rect, FILL, BUTTON_BORDER if hot else BORDER)
		elif not enabled:
			HudArt.card(self, rect, DISABLED_FILL, DISABLED_BORDER, 2.0, 1.0, 2.0)
		else:
			HudArt.card(self, rect, BUTTON_FILL.lightened(0.12) if hot else BUTTON_FILL, BUTTON_BORDER, 2.0, 1.0, 2.0)
		if box["kind"] != "button":
			continue
		var ink := TITLE_COLOR if hot else TEXT_COLOR
		var center := rect.get_center()
		if id == "prev":
			draw_colored_polygon(PackedVector2Array([center + Vector2(4.0, -6.0), center + Vector2(4.0, 6.0), center + Vector2(-5.0, 0.0)]), ink)
		elif id == "next":
			draw_colored_polygon(PackedVector2Array([center + Vector2(-4.0, -6.0), center + Vector2(-4.0, 6.0), center + Vector2(5.0, 0.0)]), ink)
		elif id == "close":
			draw_line(rect.position + Vector2(7.0, 7.0), rect.end - Vector2(7.0, 7.0), ink, 2.0)
			draw_line(Vector2(rect.end.x - 7.0, rect.position.y + 7.0), Vector2(rect.position.x + 7.0, rect.end.y - 7.0), ink, 2.0)

	for item: Dictionary in layout["texts"]:
		if item["multi"]:
			draw_multiline_string(font, item["pos"], item["text"], item["align"], item["width"], item["size"], -1, item["color"])
		else:
			draw_string(font, item["pos"], item["text"], item["align"], item["width"], item["size"], item["color"])

	for dot: Dictionary in layout["dots"]:
		if dot["unlocked"]:
			draw_circle(dot["center"], dot["radius"], dot["color"])
		else:
			draw_arc(dot["center"], dot["radius"], 0.0, TAU, 16, LOCKED_RING, 1.5)

	for leaf: Dictionary in layout["leaves"]:
		_draw_leaf(leaf["center"], 16.0, leaf["color"])

	if layout.has("padlock"):
		var lock: Vector2 = layout["padlock"]
		draw_arc(Vector2(lock.x + 5.5, lock.y + 3.0), 3.5, PI, TAU, 10, SOFT_COLOR, 1.6)
		draw_rect(Rect2(lock.x, lock.y + 3.0, 11.0, 8.0), SOFT_COLOR)


# A small leaf tilted to the left, with a vein down the middle.
func _draw_leaf(center: Vector2, length: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 12:
		var angle := TAU * i / 12.0
		points.append(center + Vector2(cos(angle) * length * 0.5, sin(angle) * length * 0.28).rotated(-0.7))
	draw_colored_polygon(points, color)
	var vein := Vector2(length * 0.45, 0.0).rotated(-0.7)
	draw_line(center - vein, center + vein, Color(0.0, 0.0, 0.0, 0.25), 1.0)


# A text item with its top at top. Multi-line items wrap to width and measure their height.
func _text(
	top: Vector2, text: String, font_size: int, color: Color, width: float,
	align: HorizontalAlignment, multi := false
) -> Dictionary:
	var font := ThemeDB.fallback_font
	var height := font.get_height(font_size)
	if multi:
		height = font.get_multiline_string_size(text, align, width, font_size).y
	return {
		"pos": Vector2(top.x, top.y + font.get_ascent(font_size)),
		"text": text, "size": font_size, "color": color, "width": width,
		"align": align, "multi": multi, "height": height,
	}


func _root_value(property: String, fallback: Variant) -> Variant:
	if root_system == null:
		return fallback
	var value: Variant = root_system.get(property)
	return fallback if value == null else value


func _root_has(method: String) -> bool:
	return root_system != null and root_system.has_method(method)


func _selected_id() -> String:
	return str(_root_value("selected_tree", TreeTypes.DEFAULT_TREE))


func _points() -> int:
	return int(_root_value("meta_skill_points", 0))


func _unlocked(tree_id: String) -> bool:
	if not _root_has("is_tree_unlocked"):
		return false
	return bool(root_system.call("is_tree_unlocked", tree_id))


func _shown_id() -> String:
	return TreeTypes.TREE_IDS[shown_index]
