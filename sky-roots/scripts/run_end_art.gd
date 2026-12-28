extends RefCounted

# The pictures behind the end-of-run screen. The scene fills the upper part of the window
# and plain soil the rest, where the results are shown. Nothing here affects the game.

const RootArt := preload("res://scripts/root_art.gd")
const MenuIcons := preload("res://scripts/menu_icons.gd")
const TreeArt := preload("res://scripts/tree_art.gd")

const HORIZON := 0.40
const FALL_TIME := 2.0
const WITHER_TIME := 1.6
const WITHERED := Color("#8a5a32")
# Every new colour builds a sprite mesh, so the leaf withers in a few steps.
const WITHER_STEPS := 8
const DAWN: Array[Color] = [Color("#24556b"), Color("#6f9a94"), Color("#f2c981")]
const EVENING: Array[Color] = [Color("#1c2c45"), Color("#4a5876"), Color("#c98d6e")]
const GRASS := Color("#6fa04a")
const SOIL_TOP := Color("#3b2a1e")
const SOIL_DEEP := Color("#130e0c")
# A grown tree in the lobby's measures, where the ground is at y 300: some foliage
# stops at that height.
const TREE_GROUND := 300.0
const TREE_CROWN := Vector2(0.0, 226.0)
const TREE_LIMBS: Array[Vector2] = [
	Vector2(-84.0, 196.0), Vector2(-58.0, 152.0), Vector2(-14.0, 126.0), Vector2(36.0, 138.0), Vector2(80.0, 184.0),
]
const TREE_STAGE := 3


# time is in seconds since the screen opened.
static func draw(canvas: CanvasItem, outcome: String, tree: Dictionary, size: Vector2, time: float) -> void:
	if outcome == "death":
		_draw_burrow(canvas, tree, size, time)
	else:
		_draw_surface(canvas, tree, size, time, outcome == "victory")


static func _draw_burrow(canvas: CanvasItem, tree: Dictionary, size: Vector2, time: float) -> void:
	var unit := size.y / 720.0
	var ground := size.y * HORIZON
	_blend(canvas, Rect2(Vector2.ZERO, Vector2(size.x, ground + 12.0 * unit)), Color("#0c1110"), Color("#241a14"))
	# Faint light from the hole that the leaf fell through.
	var middle := size.x * 0.5
	for beam: Array in [[150.0, 0.05], [95.0, 0.06], [50.0, 0.07]]:
		var half: float = beam[0] * unit
		canvas.draw_colored_polygon(
			PackedVector2Array([
				Vector2(middle - half * 0.35, 0.0), Vector2(middle + half * 0.35, 0.0),
				Vector2(middle + half, ground + 6.0 * unit), Vector2(middle - half, ground + 6.0 * unit),
			]),
			Color(1.0, 0.93, 0.7, beam[1])
		)
	for index in range(26):
		var x := size.x * (index + 0.5) / 26.0 + RootArt.noise(41, index) * 16.0 * unit
		if absf(x - middle) > 70.0 * unit:
			RootArt.rootlet(
				canvas, Vector2(x, -4.0), Vector2.DOWN, (50.0 + 45.0 * absf(RootArt.noise(42, index))) * unit,
				500 + index, RootArt.BARK.darkened(0.45), index % 6 == 0
			)
	_draw_soil(canvas, size, ground, unit, false)

	var fallen := clampf(time / FALL_TIME, 0.0, 1.0)
	var withered := clampf((time - FALL_TIME) / WITHER_TIME, 0.0, 1.0)
	var sway := sin(fallen * TAU * 1.5) * (1.0 - fallen)
	var place := Vector2(middle + sway * 90.0 * unit, lerpf(-50.0 * unit, ground - 20.0 * unit, fallen))
	var tilt := lerpf(sway * 0.7, 1.35, smoothstep(0.8, 1.0, fallen))
	var dying := tree.duplicate()
	dying["leaf_color"] = (tree["leaf_color"] as Color).lerp(WITHERED, snappedf(withered, 1.0 / WITHER_STEPS))
	_draw_shadow(canvas, Vector2(middle, ground + 6.0 * unit), 44.0 * unit * fallen)
	canvas.draw_set_transform(place, tilt)
	MenuIcons.draw_leaf(canvas, dying, Vector2.ZERO, 76.0 * unit)
	canvas.draw_set_transform(Vector2.ZERO)
	# The tree is already growing the next one.
	var sprouted := smoothstep(FALL_TIME + WITHER_TIME, FALL_TIME + WITHER_TIME + 0.7, time)
	if sprouted > 0.0:
		var sprout := 40.0 * unit * sprouted
		MenuIcons.draw(canvas, "start", Vector2(middle + 78.0 * unit, ground + 4.0 * unit - sprout * 0.5), sprout)


static func _draw_surface(canvas: CanvasItem, tree: Dictionary, size: Vector2, time: float, won: bool) -> void:
	var unit := size.y / 720.0
	var ground := size.y * HORIZON
	var sky := DAWN if won else EVENING
	_blend(canvas, Rect2(0.0, 0.0, size.x, ground * 0.6), sky[0], sky[1])
	_blend(canvas, Rect2(0.0, ground * 0.6, size.x, ground * 0.4 + 12.0 * unit), sky[1], sky[2])
	var middle := size.x * 0.5
	var sun := Vector2(middle, ground - 60.0 * unit)
	if won:
		for ray in range(14):
			var angle := TAU * ray / 14.0 + time * 0.12
			var reach := size.x * 0.7
			canvas.draw_colored_polygon(
				PackedVector2Array([
					sun, sun + Vector2.RIGHT.rotated(angle - 0.08) * reach, sun + Vector2.RIGHT.rotated(angle + 0.08) * reach,
				]),
				Color(1.0, 0.95, 0.72, 0.13)
			)
	for ring in range(4):
		var glow := 0.16 if won else 0.06
		canvas.draw_circle(sun, (70.0 + ring * 34.0) * unit, Color(1.0, 0.93, 0.68, glow))
	_draw_soil(canvas, size, ground, unit, true)

	_draw_shadow(canvas, Vector2(middle - 40.0 * unit, ground + 4.0 * unit), 90.0 * unit)
	_draw_tree(canvas, tree, Vector2(middle - 40.0 * unit, ground + 4.0 * unit), 1.15 * unit)
	# The leaf climbs out of the ground beside the trunk and, after a win, hops for joy.
	var risen := smoothstep(0.2, 0.9, time)
	var hop := absf(sin(time * 5.0)) * 16.0 * unit if won and risen >= 1.0 else 0.0
	var leaf_size := 64.0 * unit
	var feet := Vector2(middle + 96.0 * unit, ground + 8.0 * unit)
	_draw_shadow(canvas, feet, 26.0 * unit * risen)
	var center := feet - Vector2(0.0, leaf_size * 0.5 * risen + hop)
	canvas.draw_set_transform(center, 0.0, Vector2(1.0, maxf(0.01, risen)))
	MenuIcons.draw_leaf(canvas, tree, Vector2.ZERO, leaf_size, true)
	canvas.draw_set_transform(Vector2.ZERO)
	if won and risen >= 1.0:
		MenuIcons.draw(canvas, "crown", center - Vector2(2.0 * unit, leaf_size * 0.5 + 10.0 * unit), 26.0 * unit)
	_draw_petals(canvas, tree, size, ground, unit, time, 34 if won else 7)


# The player's own tree, drawn with the lobby's art.
static func _draw_tree(canvas: CanvasItem, tree: Dictionary, base: Vector2, zoom: float) -> void:
	var lobby_look := TreeArt.look
	TreeArt.look = tree["look"]
	canvas.draw_set_transform(base - Vector2(0.0, TREE_GROUND * zoom), 0.0, Vector2(zoom, zoom))
	var limbs: Array = []
	var sprays: Array[Dictionary] = []
	for index in range(TREE_LIMBS.size()):
		var tip := TREE_LIMBS[index]
		var path := TreeArt.branch_path(TREE_CROWN, tip, 200 + index)
		limbs.append([path, 11.0])
		TreeArt.branch(canvas, TREE_CROWN, tip, 11.0, 4.0, 1.0, 200 + index)
		for step in range(9):
			var root := path[mini(path.size() - 1, 2 + step)]
			var side := 1.0 if step % 2 == 0 else -1.0
			var heading := (tip - TREE_CROWN).normalized().rotated(side * (0.5 + 0.35 * RootArt.noise(300 + index, step)))
			sprays.append({
				"seed": 400 + index * 20 + step, "size": 13.0, "root": root,
				"at": root + heading * (12.0 + 5.0 * RootArt.noise(310 + index, step)), "angle": heading.angle(),
			})
	TreeArt.trunk(canvas, Vector2(0.0, TREE_GROUND), TREE_CROWN, TREE_STAGE, 7, limbs)
	TreeArt.leaf_sprays(canvas, sprays)
	canvas.draw_set_transform(Vector2.ZERO)
	TreeArt.look = lobby_look


static func _draw_petals(
	canvas: CanvasItem, tree: Dictionary, size: Vector2, ground: float, unit: float, time: float, count: int
) -> void:
	var look: Dictionary = tree["look"]
	var colours: Array[Color] = [look["leaf_mid"], look["leaf_young"], look["leaf_deep"]]
	for index in range(count):
		var speed := 30.0 + 26.0 * absf(RootArt.noise(61, index))
		var travel := fposmod(time * speed + (RootArt.noise(62, index) + 1.0) * 200.0, ground / unit + 20.0)
		var x := (RootArt.noise(63, index) * 0.5 + 0.5) * size.x + sin(time * 1.4 + index) * 22.0 * unit
		var block := (4.0 + float(index % 3)) * unit
		canvas.draw_set_transform(Vector2(x, travel * unit - 10.0 * unit), time * 1.6 + index)
		canvas.draw_rect(Rect2(-block, -block * 0.5, block * 2.0, block), colours[index % colours.size()])
	canvas.draw_set_transform(Vector2.ZERO)


static func _draw_soil(canvas: CanvasItem, size: Vector2, ground: float, unit: float, grassy: bool) -> void:
	var line := PackedVector2Array()
	var base := PackedVector2Array()
	var pieces := maxi(8, int(size.x / (34.0 * unit)))
	for index in range(pieces + 1):
		var x := size.x * index / pieces
		line.append(Vector2(x, ground + RootArt.noise(51, index) * 5.0 * unit))
		base.append(Vector2(x, size.y))
	RootArt.strip(canvas, line, base, SOIL_TOP, SOIL_DEEP)
	canvas.draw_polyline(line, GRASS.darkened(0.35) if grassy else Color("#6b4d33"), 10.0 * unit)
	canvas.draw_polyline(line, GRASS if grassy else Color("#8c6a48"), 4.0 * unit)
	for index in range(60):
		var place := Vector2(
			(RootArt.noise(52, index) * 0.5 + 0.5) * size.x,
			lerpf(ground + 18.0 * unit, size.y, RootArt.noise(53, index) * 0.5 + 0.5)
		)
		var width := (6.0 + 6.0 * absf(RootArt.noise(54, index))) * unit
		canvas.draw_rect(Rect2(place, Vector2(width, width * 0.6)), Color(1.0, 0.92, 0.8, 0.07))


static func _draw_shadow(canvas: CanvasItem, center: Vector2, width: float) -> void:
	if width < 1.0:
		return
	canvas.draw_set_transform(center, 0.0, Vector2(1.0, 0.28))
	canvas.draw_circle(Vector2.ZERO, width, Color(0.0, 0.0, 0.0, 0.3))
	canvas.draw_set_transform(Vector2.ZERO)


static func _blend(canvas: CanvasItem, area: Rect2, upper: Color, lower: Color) -> void:
	RootArt.strip(
		canvas,
		PackedVector2Array([area.position, Vector2(area.end.x, area.position.y)]),
		PackedVector2Array([Vector2(area.position.x, area.end.y), area.end]),
		upper, lower
	)
