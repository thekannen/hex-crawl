extends Node2D
# Covers cells of the map. It hangs on the map itself, over everything on it: hiding
# the grid or any other layer doesn't hide this.

const Cells = preload("cells.gd")

const TOP = 4096  # the highest there is; at the same height, the last one added wins


# Some cells in one color, all at once.
class Strip:
	extends Node2D
	var parts = []  # [corners, points]
	var color
	const MOST = 4000  # points: Godot takes no more than 4096 at once

	func fill(middles, outline, orders):
		var most = int(MOST / outline.size())
		for from in range(0, middles.size(), most):
			var count = int(min(most, middles.size() - from))
			var points = PoolVector2Array()
			for i in range(from, from + count):
				for corner in outline:
					points.append(middles[i] + corner)
			parts.append([_order(count, outline.size(), orders), points])

	# Which points make the triangles: the same for as many cells of the same shape.
	func _order(count, sides, orders):
		var key = Vector2(count, sides)
		if not orders.has(key):
			var corners = PoolIntArray()
			for n in range(0, count * sides, sides):
				for k in range(1, sides - 1):
					corners.append(n)
					corners.append(n + k)
					corners.append(n + k + 1)
			orders[key] = corners
		return orders[key]

	func _draw():
		for part in parts:
			VisualServer.canvas_item_add_triangle_array(get_canvas_item(), part[0], part[1], PoolColorArray([color]))


var _strips = {}
var _orders = {}  # shared by the strips


func _init():
	name = "Hex_Crawl_Fog"
	z_index = TOP
	z_as_relative = false
	hide()


func clear():
	for strip in _strips.values():
		strip.free()
	_strips = {}


# Covers these cells of one line, and no others of it. `grow` pixels more, so that not
# a hair of a covered cell shows at its edge.
func cover_line(sig, line, alongs, color, grow):
	if _strips.has(line):
		_strips[line].free()
		_strips.erase(line)
	if alongs.empty():
		return
	var first = Cells.middle(sig, line, 0)
	var step = Cells.middle(sig, line, 1) - first
	var middles = []
	for along in alongs:
		middles.append(first + step * along)
	_add(line, middles, Cells.outline(sig, grow), color)


# Everything, when there is no telling the cells apart.
func cover_all(map, color):
	clear()
	_add("all", [map / 2], Cells.outline([Cells.SQUARE, max(map.x, map.y)], map.length()), color)


func _add(key, middles, outline, color):
	var strip = Strip.new()
	strip.color = color
	strip.fill(middles, outline, _orders)
	_strips[key] = strip
	add_child(strip)
