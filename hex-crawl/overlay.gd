extends Node2D
# Draws the numbers. It hangs in the map's grid layer, so it hides and exports with
# it, and is no part of what Wonderdraft saves. It keeps that layer's place: over
# symbols, under labels. (The grid's own lines are lifted over both.)

const Cells = preload("cells.gd")

const TOP = 0
const MIDDLE = 1
const BOTTOM = 2
const PLACES = ["Top", "Middle", "Bottom"]

const CHUNK = 512  # map pixels: only the parts in view are drawn
const SHARP = 2.0  # letters are made this much larger than drawn, for zooming in
const CAPITAL = 0.7  # a digit's height, of the font's size
const FILL = 0.9  # the widest number may fill this much of a cell


# One piece of the map with its numbers. Letter by letter until there is a sheet of
# letters, then all at once: thousands of numbers would slow the editor down.
class Chunk:
	extends Node2D
	var look
	var sheet = null  # {texture, spots, cell, up, columns, rows}
	var texts = []  # [lower left corner, text, scale]
	const MOST = 4000  # points: Godot takes no more than 4096 at once

	func _draw():
		if sheet != null:
			_draw_sheet()
			return
		for item in texts:
			draw_set_transform(item[0], 0, Vector2(item[2], item[2]))
			draw_string(look.font, Vector2(0, 0), item[1], look.color)

	func _draw_sheet():
		for part in parts(texts, sheet):
			VisualServer.canvas_item_add_triangle_array(get_canvas_item(), part.corners, part.points,
					PoolColorArray([Color(1, 1, 1)]), part.places, sheet.texture.get_rid())

	# The letters as triangles, two for each.
	static func parts(texts, sheet):
		var out = []
		var points = PoolVector2Array()
		var places = PoolVector2Array()
		var corners = PoolIntArray()
		for item in texts:
			var x = 0.0
			for letter in item[1]:
				if points.size() + 4 > MOST:
					out.append({"points": points, "places": places, "corners": corners})
					points = PoolVector2Array()
					places = PoolVector2Array()
					corners = PoolIntArray()
				var spot = sheet.spots[letter]
				var n = points.size()
				for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					points.append(item[0] + (Vector2(x - sheet.pad, -sheet.up) + c * sheet.cell) * item[2])
					places.append((spot[0] + c) / sheet.grid)
				for k in [0, 1, 2, 0, 2, 3]:
					corners.append(n + k)
				x += spot[1]
		if points.size() > 0:
			out.append({"points": points, "places": places, "corners": corners})
		return out


# Every letter in use, once.
class Letters:
	extends Node2D
	var look
	var sheet

	func _draw():
		for letter in sheet.spots:
			draw_string(look.font, sheet.spots[letter][0] * sheet.cell + Vector2(sheet.pad, sheet.up), letter, look.color)


var _view = null  # where the sheet is being drawn
var _sheet = null
var _since = 0  # frames drawn when that began


func _init():
	name = "Hex_Crawl"


# Not in _init: Godot turns it on by itself when a node with _process is ready.
func _ready():
	set_process(_view != null)


func clear():
	set_process(false)
	_view = null
	for child in get_children():
		child.free()


func chunks():
	var out = []
	for child in get_children():
		if child is Chunk:
			out.append(child)
	return out


# The letters are drawn with their colors on nothing, as they will be on the map.
func _start_sheet(look, letters):
	_sheet = lay_out(letters, look.font)
	_view = Viewport.new()
	_view.size = _sheet.grid * _sheet.cell
	_view.usage = Viewport.USAGE_2D
	_view.transparent_bg = true
	_view.render_target_v_flip = true
	_view.render_target_update_mode = Viewport.UPDATE_ALWAYS
	var node = Letters.new()
	node.look = look
	node.sheet = _sheet
	_view.add_child(node)
	add_child(_view)
	_since = Engine.get_frames_drawn()
	set_process(true)


# {spots: letter -> [column and row, width], grid, cell, pad, up}
static func lay_out(letters, font):
	var across = int(ceil(sqrt(letters.size())))
	var sheet = {"spots": {}, "grid": Vector2(across, ceil(letters.size() / float(across)))}
	sheet.pad = int(ceil(font.size * 0.25))
	sheet.up = int(ceil(font.size * 1.15))
	sheet.cell = int(ceil(font.size * 1.5))
	for i in range(letters.size()):
		sheet.spots[letters[i]] = [Vector2(i % across, i / across), font.get_string_size(letters[i]).x]
	return sheet


# Once the sheet is drawn, every piece uses it. A window that is hidden draws
# nothing: then this waits, and the numbers stay as they are.
func _process(delta):
	if _view == null or Engine.get_frames_drawn() < _since + 3:
		return
	set_process(false)
	var image = _view.get_texture().get_data()
	_view.queue_free()
	_view = null
	if image == null or image.is_empty() or image.is_invisible():
		return
	_use_sheet(image)


func _use_sheet(image):
	_sheet.texture = ImageTexture.new()
	_sheet.texture.create_from_image(image, Texture.FLAG_FILTER | Texture.FLAG_MIPMAPS)
	# What was drawn on nothing is already multiplied by how see-through it is.
	var material = CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	for chunk in chunks():
		chunk.material = material
		chunk.sheet = _sheet
		chunk.update()


# texts: [[middle of the cell, text], ...]. settings: size (percent of a cell),
# place, color, outline. font_data: the letters to use.
func show_texts(texts, pattern, cell, map, settings, font_data):
	clear()
	if texts.empty():
		return
	var height = cell * settings.size / 100.0
	var font = DynamicFont.new()
	font.font_data = font_data
	font.size = int(clamp(round(height * SHARP), 8, 256))
	font.use_filter = true
	font.use_mipmaps = true
	var widest = 0
	var widths = {}
	for item in texts:
		var width = font.get_string_size(item[1]).x
		widths[item[1]] = width
		widest = max(widest, width)
	var scale = height / font.size
	if widest * scale > cell * FILL:
		scale = cell * FILL / widest
	var tall = font.size * scale * CAPITAL
	var color = settings.color
	var look = {"font": font, "color": color}
	if settings.outline:
		font.set("outline_size", int(max(1, round(font.size * 0.08))))
		font.set("outline_color", halo(color))
	var down = middle_of(settings.place, pattern, cell, widest * scale, tall)
	var pieces = {}
	var letters = {}
	for item in texts:
		var spot = fit(item[0], down, widths[item[1]] * scale, tall, pattern, cell, map)
		var at = Vector2(spot.x, spot.y)
		var key = (at / CHUNK).floor()
		if not pieces.has(key):
			pieces[key] = Chunk.new()
			pieces[key].look = look
			add_child(pieces[key])
		pieces[key].texts.append([at, item[1], scale * spot.z])
		for letter in item[1]:
			letters[letter] = true
	_start_sheet(look, letters.keys())


# Light around dark letters, dark around light ones, and as see-through.
static func halo(color):
	return Color(1, 1, 1, color.a) if color.gray() < 0.5 else Color(0, 0, 0, color.a)


# How far below the middle of a cell the middle of its number is: as near the edge
# as the widest number fits, with some room left.
static func middle_of(place, pattern, cell, width, tall):
	if place == MIDDLE:
		return 0.0
	var room = tall * 0.5
	var side = cell * Cells.SIDE
	var reach = cell / 2 - room
	if pattern == Cells.FLAT_HEX:
		reach = min(reach, (side - width / 2 - room) * Cells.ROOT_3)
	elif pattern != Cells.SQUARE:
		reach = min(side - room, side * (1 - (width / 2 + room) / cell))
	var down = max(0.0, reach - tall / 2)
	return -down if place == TOP else down


# Where a number `wide` and `tall` starts, its lower left corner, and in z how much
# of its size it keeps. A cell cut off by the map's edge keeps its number on the map
# and out of the next cell: moved, and made smaller if it must be.
static func fit(middle, down, wide, tall, pattern, cell, map):
	var margin = tall * 0.2
	var y = clamp(middle.y + down, tall / 2 + margin, max(tall / 2 + margin, map.y - tall / 2 - margin))
	var reach = Cells.half_width(pattern, cell, abs(y - middle.y) + tall / 2)
	var left = middle.x - reach
	var right = middle.x + reach
	if left < 0:
		left = margin
		right -= margin
	if right > map.x:
		left += margin
		right = map.x - margin
	var kept = clamp((right - left) / max(wide, 1), 0.1, 1.0)
	var x = clamp(middle.x, left + wide * kept / 2, right - wide * kept / 2)
	if kept < 1 and down != 0:
		# Often more room in the widest part of the cell.
		var other = fit(middle, 0, wide, tall, pattern, cell, map)
		if other.z > kept:
			return other
	return Vector3(x - wide * kept / 2, y + tall * kept / 2, kept)
