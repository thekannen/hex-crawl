extends Reference
# The cells of the grid Wonderdraft draws: where each one's middle is, and its
# column and row counted from the top left of the map.
#
# Lines are drawn outwards from the middle of the map, moved by the grid's own
# offset. A square grid has a corner there. A hex grid has the point where three
# lines meet there: the middle of a hex is one side's length away from it.

const SQUARE = 1
const FLAT_HEX = 2
const POINTED_HEX = 3

const HALF_HEX = 0.8660254  # half a hex, flat side to flat side, for a side of 1
const SIDE = 0.57735027  # a side, for a hex 1 across from flat side to flat side
const ROOT_3 = 1.7320508
const MOST = 20000  # cells; more would be too small to read, and slow
const LIVE = 2000  # cells; with more, all waits until a change of the grid is over,
const PAUSE_MS = 150  # which is when it rested this long
const EDGE = 0.01  # a middle right on the map's edge counts, whatever the rounding


# Everything the cells depend on; null when there is no grid with cells.
static func signature(tool_):
	if tool_ == null or tool_.grid == null or tool_.half_width == null:
		return null
	if not tool_.pattern in [SQUARE, FLAT_HEX, POINTED_HEX] or tool_.size < 1:
		return null
	# A hex grid is as large as its sides say.
	var size = tool_.size if tool_.pattern == SQUARE else tool_.hex_size * 2 * HALF_HEX
	if size < 1:
		return null
	return [tool_.pattern, float(size), tool_.grid.position,
			Vector2(tool_.half_width, tool_.half_height) * 2]


# The same grid, or none both times?
static func same(a, b):
	return typeof(a) == typeof(b) and a == b


# About how many cells that is, without making them.
static func estimate(sig):
	var area = sig[1] * sig[1] * (1.0 if sig[0] == SQUARE else HALF_HEX)
	return int(sig[3].x * sig[3].y / area)


# `line` runs across the lines of cells (columns; rows for pointed hexes), `along`
# within one. Both are counted from the middle of the map. Lines are this far apart:
static func _step(sig):
	return sig[1] if sig[0] == SQUARE else sig[1] / (2 * HALF_HEX) * 1.5


# The middle of cell 0, 0: x across the lines, y along them.
static func _first(sig):
	var origin = sig[3] / 2 + sig[2]
	var side = sig[1] / (2 * HALF_HEX)
	if sig[0] == SQUARE:
		return origin + Vector2(sig[1], sig[1]) / 2
	if sig[0] == POINTED_HEX:
		return Vector2(origin.y + side, origin.x)
	return Vector2(origin.x - side, origin.y)


# Along a line, the middle of its cell 0. In a hex grid every other line is half a
# cell further on.
static func _start(sig, line):
	return _first(sig).y + (sig[1] / 2 if sig[0] != SQUARE and int(line) % 2 != 0 else 0.0)


static func middle(sig, line, along):
	var at = Vector2(_first(sig).x + line * _step(sig), _start(sig, line) + along * sig[1])
	return Vector2(at.y, at.x) if sig[0] == POINTED_HEX else at


# The cell a point of the map is in, as Vector2(line, along): the one with the
# nearest middle.
static func cell_at(sig, point):
	var at = Vector2(point.y, point.x) if sig[0] == POINTED_HEX else point
	var guess = int(round((at.x - _first(sig).x) / _step(sig)))
	var best = null
	var nearest = 0.0
	for line in range(guess - 1, guess + 2):
		var along = int(round((at.y - _start(sig, line)) / sig[1]))
		var away = point.distance_squared_to(middle(sig, line, along))
		if best == null or away < nearest:
			best = Vector2(line, along)
			nearest = away
	return best


# The outline of a cell around its middle, moved out by `grow`.
static func outline(sig, grow):
	var out = []
	if sig[0] == SQUARE:
		var half = sig[1] / 2 + grow
		return [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]
	var reach = (sig[1] / 2 + grow) / HALF_HEX
	for i in range(6):
		out.append(Vector2(reach, 0).rotated(PI / 3 * i + (PI / 6 if sig[0] == POINTED_HEX else 0.0)))
	return out


# Every cell with any part on the map, also those with their middle off it: together
# they cover all of it. {line: [along, ...]}
static func covering(sig):
	var out = {}
	var turned = sig[0] == POINTED_HEX
	var size = sig[1]
	var limit = Vector2(sig[3].y, sig[3].x) if turned else sig[3]
	var first = _first(sig)
	var step = _step(sig)
	var reach = size / 2 if sig[0] == SQUARE else size / (2 * HALF_HEX)
	for line in range(int(floor((-reach - first.x) / step)), int(ceil((limit.x + reach - first.x) / step)) + 1):
		var start = _start(sig, line)
		var x = first.x + line * step
		for along in range(int(floor((-size / 2 - start) / size)), int(ceil((limit.y + size / 2 - start) / size)) + 1):
			if _touches(sig[0], size, reach, Vector2(x, start + along * size) - limit / 2, limit / 2):
				if not out.has(line):
					out[line] = []
				out[line].append(along)
	return out


# Does a cell with its middle at `from`, seen from the middle of the map, reach the
# map? Only if no side of either has the other wholly beyond it.
static func _touches(pattern, size, reach, from, half):
	from = from.abs()
	if from.x > half.x + reach - EDGE or from.y > half.y + size / 2 - EDGE:
		return false
	return pattern == SQUARE or from.x * HALF_HEX + from.y / 2 < half.x * HALF_HEX + half.y / 2 + size / 2 - EDGE


# {columns, rows, by_row, counts, cells: [[middle, column, row], ...]}, columns and
# rows counted from 0. Only cells whose middle is on the map. Cells stand in lines:
# columns, or rows for pointed hexes (by_row). Each line counts its own cells, and
# `counts` says how many it has: in a hex grid they can differ by one.
static func find(sig):
	var size = sig[1]
	var turned = sig[0] == POINTED_HEX
	var limit = Vector2(sig[3].y, sig[3].x) if turned else sig[3]
	var found = {"columns": 0, "rows": 0, "by_row": turned, "counts": [], "cells": []}
	var step = _step(sig)
	var first = _first(sig)
	var line = int(ceil((-EDGE - first.x) / step))
	var lines = 0
	var longest = 0
	while first.x + line * step <= limit.x + EDGE:
		var start = _start(sig, line)
		var along = int(ceil((-EDGE - start) / size))
		var count = 0
		while start + along * size <= limit.y + EDGE:
			var at = Vector2(first.x + line * step, start + along * size)
			if turned:
				found.cells.append([Vector2(at.y, at.x), count, lines])
			else:
				found.cells.append([at, lines, count])
			count += 1
			along += 1
		longest = int(max(longest, count))
		found.counts.append(count)
		lines += 1
		line += 1
	found.columns = longest if turned else lines
	found.rows = lines if turned else longest
	return found


# From the middle line of a cell to its side, this far above or below the middle.
static func half_width(pattern, size, away):
	var side = size * SIDE
	if pattern == FLAT_HEX:
		return max(0.0, side - away * SIDE)
	if pattern == POINTED_HEX:
		return clamp((side - away) * ROOT_3, 0.0, size / 2)
	return size / 2
