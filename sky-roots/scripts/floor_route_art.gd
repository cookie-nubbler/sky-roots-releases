extends RefCounted

# Draws the choice of the next floor as a cut through the soil, with one icon per floor.
# It knows no game rules: underground_rooms_prototype.gd hands it everything in one view:
#
#   area      Rect2 to fill          unit    size of one screen pixel
#   rows      the height of each floor, top to bottom
#   nodes     {rect, icon, extra, state, key, lit, title, text}
#             state is "past", "here", "next" or "later". extra is a second, small icon.
#   edges     {from, to, seed, state, lit}   state is "dug", "next" or "later"
#   legend    {icon, label} for each kind of floor
#   hovered   index of the node under the pointer, or -1
#   tree      the leaf's tree         leaf_at  where the leaf stands
#   digging   {edge, progress} while the leaf is on its way, otherwise empty

const RootArt := preload("res://scripts/root_art.gd")
const HudArt := preload("res://scripts/hud_art.gd")
const MenuIcons := preload("res://scripts/menu_icons.gd")

const BANDS := [
	Color("#4b3524"), Color("#402d1f"), Color("#35261c"), Color("#2b201b"), Color("#221a1a"), Color("#1b1316"),
]
const SKY_TOP := Color("#16303a")
const SKY_LOW := Color("#4f8076")
const GRASS := Color("#6fa04a")
const TUNNEL_RIM := Color("#7a5a3a")
const TUNNEL := Color("#150e0a")
const GOLD := Color("#e8c98c")
const CREAM := Color("#fff1bc")
const TEXT := Color("#d5e2d8")
const SOFT := Color("#b3a48f")
const DANGER := Color("#c4443a")
const BOSS_ICONS := ["centipede", "borer"]
const PEBBLES := 70
const EDGE_PIECES := 14


static func draw(canvas: CanvasItem, view: Dictionary) -> void:
	var area: Rect2 = view["area"]
	var unit: float = view["unit"]
	var rows: Array = view["rows"]
	var nodes: Array = view["nodes"]
	var digging: Dictionary = view["digging"]
	_draw_ground(canvas, area, unit, rows)
	for index in range(view["edges"].size()):
		var edge: Dictionary = view["edges"][index]
		_draw_edge(canvas, edge, unit)
		if digging.get("edge", -1) == index:
			_draw_tunnel(canvas, _part(edge_path(edge, unit), digging["progress"]), unit)
	for node: Dictionary in nodes:
		_draw_node(canvas, node, unit)
	var bob := sin(Time.get_ticks_msec() * 0.005) * 2.0 * unit
	MenuIcons.draw_leaf(canvas, view["tree"], view["leaf_at"] + Vector2(0.0, bob - 4.0 * unit), 42.0 * unit)
	_text(canvas, Vector2(area.position.x, area.position.y + 31.0 * unit), "DIG DEEPER", area.size.x, 22, CREAM, unit)
	_draw_legend(canvas, area, unit, view["legend"])
	if view["hovered"] >= 0 and digging.is_empty():
		_draw_note(canvas, area, nodes[view["hovered"]], unit)


# The way between two floors. The leaf walks along the same points.
static func edge_path(edge: Dictionary, unit: float) -> PackedVector2Array:
	var from: Vector2 = edge["from"]
	var to: Vector2 = edge["to"]
	var bend := Vector2(RootArt.noise(edge["seed"], 1) * 16.0, 0.0) * unit
	return RootArt.wobble(
		RootArt.curve(from, from.lerp(to, 0.5) + bend, to, EDGE_PIECES), edge["seed"], 1.6 * unit
	)


static func point_along(path: PackedVector2Array, progress: float) -> Vector2:
	var place := clampf(progress, 0.0, 1.0) * (path.size() - 1)
	var index := mini(int(place), path.size() - 2)
	return path[index].lerp(path[index + 1], place - index)


static func _part(path: PackedVector2Array, progress: float) -> PackedVector2Array:
	var part := path.slice(0, maxi(1, ceili(progress * (path.size() - 1))))
	part.append(point_along(path, progress))
	return part


static func _draw_ground(canvas: CanvasItem, area: Rect2, unit: float, rows: Array) -> void:
	var row_gap: float = rows[1] - rows[0]
	var surface: float = rows[0] - 54.0 * unit
	canvas.draw_rect(area, BANDS[-1])
	var sky := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y)])
	var horizon := PackedVector2Array([Vector2(area.position.x, surface + 8.0 * unit), Vector2(area.end.x, surface + 8.0 * unit)])
	RootArt.strip(canvas, sky, horizon, SKY_TOP, SKY_LOW)
	MenuIcons.draw(canvas, "tree", Vector2(area.position.x + area.size.x * 0.17, surface - 22.0 * unit), 48.0 * unit)
	for index in range(rows.size()):
		var top: float = surface if index == 0 else rows[index] - row_gap * 0.5
		var upper := _layer_line(area, top, unit, index)
		var lower := PackedVector2Array()
		var bottom: float = area.end.y if index == rows.size() - 1 else top + row_gap + 24.0 * unit
		for point in upper:
			lower.append(Vector2(point.x, bottom))
		RootArt.strip(canvas, upper, lower, BANDS[index].lightened(0.05), BANDS[index])
		if index == 0:
			canvas.draw_polyline(upper, GRASS.darkened(0.35), 9.0 * unit)
			canvas.draw_polyline(upper, GRASS, 4.0 * unit)
			_draw_grass(canvas, upper, unit)
		else:
			canvas.draw_polyline(upper, Color(BANDS[index].darkened(0.35), 0.7), 3.0 * unit)
	for index in range(PEBBLES):
		var place := Vector2(
			area.position.x + (RootArt.noise(71, index) * 0.5 + 0.5) * area.size.x,
			lerpf(surface + 20.0 * unit, area.end.y, RootArt.noise(72, index) * 0.5 + 0.5)
		)
		var width := (5.0 + 5.0 * absf(RootArt.noise(73, index))) * unit
		var tone := 0.16 if index % 3 == 0 else 0.07
		canvas.draw_rect(Rect2(place, Vector2(width, width * 0.6)), Color(1.0, 0.92, 0.8, tone))
		canvas.draw_rect(Rect2(place + Vector2(0.0, width * 0.6), Vector2(width, 2.0 * unit)), Color(0.0, 0.0, 0.0, 0.22))


static func _layer_line(area: Rect2, height: float, unit: float, seed_value: int) -> PackedVector2Array:
	var line := PackedVector2Array()
	var pieces := maxi(2, int(area.size.x / (30.0 * unit)))
	for index in range(pieces + 1):
		line.append(Vector2(
			area.position.x + area.size.x * index / pieces,
			height + RootArt.noise(seed_value + 300, index) * 5.0 * unit
		))
	return line


static func _draw_grass(canvas: CanvasItem, line: PackedVector2Array, unit: float) -> void:
	for index in range(line.size() * 3):
		var place := point_along(line, float(index) / (line.size() * 3))
		var lean := RootArt.noise(88, index) * 5.0
		var height := 7.0 + 5.0 * absf(RootArt.noise(89, index))
		canvas.draw_line(place, place + Vector2(lean, -height) * unit, GRASS.lightened(0.1 * (index % 3)), 2.0 * unit)


static func _draw_edge(canvas: CanvasItem, edge: Dictionary, unit: float) -> void:
	var path := edge_path(edge, unit)
	match edge["state"]:
		"dug":
			_draw_tunnel(canvas, path, unit)
		"next":
			# Dashes run down towards the floors that can be picked now.
			var color := CREAM if edge["lit"] else GOLD
			var shift := fposmod(Time.get_ticks_msec() * 0.0006, 1.0)
			for dash in range(6):
				var start := (dash + shift) / 6.0
				if start < 0.94:
					canvas.draw_line(
						point_along(path, start), point_along(path, start + 0.08), color,
						(5.0 if edge["lit"] else 3.5) * unit
					)
		_:
			var color := Color(GOLD, 0.75) if edge["lit"] else Color(SOFT, 0.3)
			canvas.draw_polyline(path, color, (3.0 if edge["lit"] else 2.0) * unit)


static func _draw_tunnel(canvas: CanvasItem, path: PackedVector2Array, unit: float) -> void:
	if path.size() < 2:
		return
	for look: Array in [[TUNNEL_RIM, 24.0], [TUNNEL, 16.0]]:
		canvas.draw_polyline(path, look[0], look[1] * unit)
		canvas.draw_circle(path[path.size() - 1], look[1] * 0.5 * unit, look[0])


static func _draw_node(canvas: CanvasItem, node: Dictionary, unit: float) -> void:
	var rect: Rect2 = node["rect"]
	var center := rect.get_center()
	var state: String = node["state"]
	var icon: String = node["icon"]
	var boss := icon in BOSS_ICONS
	var radius := rect.size.x * 0.5
	var rim := TUNNEL_RIM
	var alpha := 1.0
	match state:
		"next":
			rim = DANGER.lightened(0.15) if boss else GOLD
			radius *= 1.0 + 0.04 * sin(Time.get_ticks_msec() * 0.004)
		"later":
			rim = DANGER.darkened(0.25) if boss else TUNNEL_RIM.darkened(0.3)
			alpha = 0.72
	if node["lit"]:
		rim = CREAM
		alpha = 1.0
	if node["lit"] or state == "next":
		for ring in range(3):
			canvas.draw_circle(center, radius + (4.0 + 4.0 * ring) * unit, Color(rim, 0.1))
	var hole := _hole(center, radius, int(center.x * 3.0 + center.y))
	canvas.draw_colored_polygon(hole, rim)
	canvas.draw_colored_polygon(_hole(center, radius - 5.0 * unit, int(center.x * 3.0 + center.y)), TUNNEL)
	if state == "here":
		return
	MenuIcons.draw(canvas, icon, center, rect.size.x * (0.74 if boss else 0.56), alpha)
	if node["extra"] != "":
		var corner := center + Vector2(radius, radius) * 0.72
		canvas.draw_circle(corner, 14.0 * unit, rim)
		canvas.draw_circle(corner, 11.0 * unit, TUNNEL)
		MenuIcons.draw(canvas, node["extra"], corner, 15.0 * unit, alpha)
	if node["key"] != "":
		var cap := Rect2(center + Vector2(-radius - 7.0 * unit, -radius - 5.0 * unit), Vector2(21.0, 21.0) * unit)
		HudArt.card(canvas, cap, Color("#d9ae74"), Color("#5a4632"), 1.0, unit, 2.0)
		canvas.draw_string(
			ThemeDB.fallback_font, cap.position + Vector2(0.0, 15.5) * unit, node["key"],
			HORIZONTAL_ALIGNMENT_CENTER, cap.size.x, roundi(14.0 * unit), Color("#2c1b10")
		)


# A round burrow with an uneven rim.
static func _hole(center: Vector2, radius: float, seed_value: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(22):
		var wander := 1.0 + 0.045 * RootArt.noise(seed_value, index)
		points.append(center + Vector2.RIGHT.rotated(TAU * index / 22.0) * radius * wander)
	return points


static func _draw_legend(canvas: CanvasItem, area: Rect2, unit: float, legend: Array) -> void:
	var font := ThemeDB.fallback_font
	var widths: Array[float] = []
	var total := 0.0
	for entry: Dictionary in legend:
		widths.append((44.0 + font.get_string_size(entry["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) * unit)
		total += widths[-1]
	var at := Vector2(area.get_center().x - total * 0.5, area.end.y - 20.0 * unit)
	for index in range(legend.size()):
		MenuIcons.draw(canvas, legend[index]["icon"], at + Vector2(12.0, 0.0) * unit, 19.0 * unit)
		canvas.draw_string(
			font, at + Vector2(27.0, 4.5) * unit, legend[index]["label"],
			HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(12.0 * unit), SOFT.lightened(0.25)
		)
		at.x += widths[index]


# A card beside the floor under the pointer, on whichever side has room.
static func _draw_note(canvas: CanvasItem, area: Rect2, node: Dictionary, unit: float) -> void:
	var font := ThemeDB.fallback_font
	var rect: Rect2 = node["rect"]
	var width := 212.0
	var text_height := font.get_multiline_string_size(node["text"], HORIZONTAL_ALIGNMENT_LEFT, width - 28.0, 13).y
	var size := Vector2(width, 46.0 + text_height) * unit
	var place := Vector2(rect.end.x + 16.0 * unit, rect.get_center().y - size.y * 0.5)
	if place.x + size.x > area.end.x - 8.0 * unit:
		place.x = rect.position.x - 16.0 * unit - size.x
	place.y = clampf(place.y, area.position.y + 8.0 * unit, area.end.y - size.y - 8.0 * unit)
	HudArt.card(canvas, Rect2(place, size), Color("#1a2524"), Color("#d9ae74"), 2.0, unit)
	canvas.draw_string(
		font, place + Vector2(14.0, 25.0) * unit, node["title"],
		HORIZONTAL_ALIGNMENT_LEFT, size.x - 28.0 * unit, roundi(16.0 * unit), CREAM
	)
	canvas.draw_multiline_string(
		font, place + Vector2(14.0, 45.0) * unit, node["text"],
		HORIZONTAL_ALIGNMENT_LEFT, size.x - 28.0 * unit, roundi(13.0 * unit), -1, TEXT
	)


static func _text(
	canvas: CanvasItem, at: Vector2, text: String, width: float, font_size: int, color: Color, unit: float
) -> void:
	var font := ThemeDB.fallback_font
	canvas.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, roundi(font_size * unit), roundi(6.0 * unit), Color("#08110f"))
	canvas.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, width, roundi(font_size * unit), color)
