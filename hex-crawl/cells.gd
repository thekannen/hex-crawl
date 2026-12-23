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
const EDGE = 0.01  # a middle right on the map's edge counts, whatever the rounding


# Everything the result of `find` depends on; null when there is no grid to number.
static func signature(tool_):
	if tool_ == null or tool_.grid == null or tool_.half_width == null:
		return null
	if not tool_.pattern in [SQUARE, FLAT_HEX, POINTED_HEX] or tool_.size < 1:
		return null
	# A hex grid is as large as its sides say.
	var size = tool_.size if tool_.pattern == SQUARE else tool_.hex_size * 2 * HALF_HEX
	return [tool_.pattern, float(size), tool_.grid.position,
			Vector2(tool_.half_width, tool_.half_height) * 2]


# About how many cells that is, without making them.
static func estimate(sig):
	var area = sig[1] * sig[1] * (1.0 if sig[0] == SQUARE else HALF_HEX)
	return int(sig[3].x * sig[3].y / area)


# {columns, rows, by_row, counts, cells: [[middle, column, row], ...]}, columns and
# rows counted from 0. Only cells whose middle is on the map. Cells stand in lines:
# columns, or rows for pointed hexes (by_row). In a hex grid every other line is half
# a cell further on, so each line counts its own cells, and `counts` says how many
# it has: they can differ by one.
static func find(sig):
	var size = sig[1]
	var map = sig[3]
	var origin = map / 2 + sig[2]
	var turned = sig[0] == POINTED_HEX
	var found = {"columns": 0, "rows": 0, "by_row": turned, "counts": [], "cells": []}
	var side = size / (2 * HALF_HEX)
	# `line` runs across the lines of cells (columns; rows for pointed hexes),
	# `along` within one.
	var step = side * 1.5
	var first = Vector2(origin.x - side, origin.y)
	var limit = map
	if turned:
		first = Vector2(origin.y + side, origin.x)
		limit = Vector2(map.y, map.x)
	elif sig[0] == SQUARE:
		step = size
		first = origin + Vector2(size, size) / 2
	var line = int(ceil((-EDGE - first.x) / step))
	var lines = 0
	var longest = 0
	while first.x + line * step <= limit.x + EDGE:
		var start = first.y
		if sig[0] != SQUARE and line % 2 != 0:
			start += size / 2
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
