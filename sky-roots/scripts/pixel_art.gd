extends RefCounted

# Turns pixel art into ready-made geometry. Drawing a sprite cell by cell takes hundreds
# of draw calls from script every tick; a stored mesh takes one.


# Collects coloured rectangles in drawing order and sends them as one triangle list.
# Meant for layers that are redrawn rarely.
class RectBatch:
	var points := PackedVector2Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()

	func rect(area: Rect2, colour: Color) -> void:
		var first := points.size()
		var end := area.end
		points.append(area.position)
		points.append(Vector2(end.x, area.position.y))
		points.append(end)
		points.append(Vector2(area.position.x, end.y))
		for _corner in range(4):
			colours.append(colour)
		indices.append_array(PackedInt32Array([first, first + 1, first + 2, first, first + 2, first + 3]))

	func flush(canvas: CanvasItem) -> void:
		if not points.is_empty():
			RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, points, colours)
		points.clear()
		colours.clear()
		indices.clear()

	func to_mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


# One sprite made of rows of characters, where '.' is empty and any other character
# is looked up in a palette. Meshes are built on first use, in units of one cell.
class Sprite:
	const OUTLINE_COLOR := Color("#08110f")
	# Outline widths are rounded to this fraction of a cell so a growing sprite reuses meshes.
	const OUTLINE_STEPS := 64

	var rows: Array[String]
	var size: Vector2
	# Takes the sprite's main colour and returns {character: colour}.
	var make_palette: Callable
	var outline_meshes := {}
	var colour_meshes := {}

	func _init(sprite_rows: Array[String], palette_maker: Callable) -> void:
		rows = sprite_rows
		size = Vector2(rows[0].length(), rows.size())
		make_palette = palette_maker

	# Draws the sprite centred on a point with a dark outline, in canvas units.
	func draw(
		canvas: CanvasItem, color: Color, center: Vector2, pixel: float, outline: float, mirrored: bool
	) -> void:
		var corner := center - size * pixel * 0.5
		draw_outline(canvas, corner, pixel, outline, mirrored)
		draw_colours(canvas, color, corner, pixel, mirrored)

	func draw_outline(
		canvas: CanvasItem, corner: Vector2, pixel: float, outline: float, mirrored: bool, alpha := 1.0
	) -> void:
		var steps := roundi(outline / pixel * OUTLINE_STEPS)
		var mesh: ArrayMesh = outline_meshes.get(steps)
		if mesh == null:
			mesh = _build(func(_key: String) -> Color: return OUTLINE_COLOR, float(steps) / OUTLINE_STEPS)
			outline_meshes[steps] = mesh
		canvas.draw_mesh(mesh, null, _placement(corner, pixel, mirrored), Color(1.0, 1.0, 1.0, alpha))

	func draw_colours(
		canvas: CanvasItem, color: Color, corner: Vector2, pixel: float, mirrored: bool, alpha := 1.0
	) -> void:
		var mesh: ArrayMesh = colour_meshes.get(color)
		if mesh == null:
			var palette: Dictionary = make_palette.call(color)
			mesh = _build(func(key: String) -> Color: return palette[key], 0.0)
			colour_meshes[color] = mesh
		canvas.draw_mesh(mesh, null, _placement(corner, pixel, mirrored), Color(1.0, 1.0, 1.0, alpha))

	func _placement(corner: Vector2, pixel: float, mirrored: bool) -> Transform2D:
		if mirrored:
			return Transform2D(Vector2(-pixel, 0.0), Vector2(0.0, pixel), corner + Vector2(size.x * pixel, 0.0))
		return Transform2D(Vector2(pixel, 0.0), Vector2(0.0, pixel), corner)

	func _build(colour_of: Callable, grow: float) -> ArrayMesh:
		var batch := RectBatch.new()
		for row in range(rows.size()):
			for column in range(rows[row].length()):
				var key := rows[row][column]
				if key != ".":
					batch.rect(Rect2(column, row, 1.0, 1.0).grow(grow), colour_of.call(key))
		return batch.to_mesh()
