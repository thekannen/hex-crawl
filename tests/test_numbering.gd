extends Reference
# Tests for hex-crawl/numbering.gd.

const Numbering = preload("res://hex-crawl/numbering.gd")
const Cells = preload("res://hex-crawl/cells.gd")

# Three columns of flat hexes, the middle one shorter: middles are (column, row).
var uneven = {"columns": 3, "rows": 3, "by_row": false, "counts": [3, 2, 3], "cells": [
	[Vector2(0, 0), 0, 0], [Vector2(0, 1), 0, 1], [Vector2(0, 2), 0, 2],
	[Vector2(1, 0), 1, 0], [Vector2(1, 1), 1, 1],
	[Vector2(2, 0), 2, 0], [Vector2(2, 1), 2, 1], [Vector2(2, 2), 2, 2]]}
# The same lying down: three rows of pointed hexes.
var lying = {"columns": 3, "rows": 3, "by_row": true, "counts": [3, 2, 3], "cells": [
	[Vector2(0, 0), 0, 0], [Vector2(1, 0), 1, 0], [Vector2(2, 0), 2, 0],
	[Vector2(0, 1), 0, 1], [Vector2(1, 1), 1, 1],
	[Vector2(0, 2), 0, 2], [Vector2(1, 2), 1, 2], [Vector2(2, 2), 2, 2]]}


func _at(found, x, y, style = 0, corner = 0, column = 1, row = 1):
	for item in Numbering.texts(found, style, corner, column, row):
		if item[0] == Vector2(x, y):
			return item[1]
	return null


func test_styles(t):
	t.eq(_at(uneven, 0, 0), "0101", "column, row")
	t.eq(_at(uneven, 2, 1), "0302", "column first")
	t.eq(_at(uneven, 2, 1, 1), "03.02", "with a dot")
	t.eq(_at(uneven, 2, 1, 2), "C2", "a letter")
	t.eq(Numbering.texts(uneven, 0, 0, 1, 1).size(), 8, "one for each cell")


func test_corners_of_uneven_columns(t):
	t.eq(_at(uneven, 2, 0, 0, 1), "0101", "top right")
	t.eq(_at(uneven, 0, 2, 0, 2), "0101", "bottom left")
	t.eq(_at(uneven, 1, 1, 0, 2), "0201", "the short column starts at its own end")
	t.eq(_at(uneven, 2, 2, 0, 3), "0101", "bottom right")
	t.eq(_at(uneven, 0, 0, 0, 3), "0303", "and ends at the other")


func test_corners_of_uneven_rows(t):
	t.eq(_at(lying, 2, 0, 0, 1), "0101", "top right")
	t.eq(_at(lying, 1, 1, 0, 1), "0102", "the short row starts at its own end")
	t.eq(_at(lying, 0, 2, 0, 2), "0101", "bottom left")
	t.eq(_at(lying, 1, 1, 0, 2), "0202", "rows from below")


func test_first_numbers(t):
	t.eq(_at(uneven, 0, 0, 0, 0, 0, 0), "0000", "from 0")
	t.eq(_at(uneven, 1, 1, 0, 0, 21, 40), "2241", "from the next map's")
	t.eq(_at(uneven, 0, 0, 2, 0, 0, 0), "A0", "no letter for 0")
	t.eq(_at(uneven, 2, 0, 2, 0, 26, 1), "AB1", "after Z")


func test_as_long(t):
	t.eq(_at(uneven, 0, 0, 0, 0, 98, 1), "09801", "three digits once one needs them")
	t.eq(_at(uneven, 0, 0, 0, 0, 97, 1), "9701", "not before")
	t.eq(_at(uneven, 0, 0, 0, 0, 1, 98), "01098", "rows too")


func test_count(t):
	var want = {Vector2(0, 0): "5", Vector2(1, 0): "6", Vector2(2, 0): "7", Vector2(0, 1): "8",
			Vector2(1, 1): "9", Vector2(2, 1): "10", Vector2(0, 2): "11", Vector2(2, 2): "12"}
	var got = Numbering.texts(uneven, 3, 0, 5, 99)
	t.eq(got.size(), 8, "every cell")
	for item in got:
		t.eq(item[1], want[item[0]], "along the rows, no gap at %s" % str(item[0]))
	t.eq(_at(lying, 1, 1, 3, 1), "4", "from the top right")


func test_letters(t):
	for pair in [[1, "A"], [26, "Z"], [27, "AA"], [52, "AZ"], [53, "BA"], [702, "ZZ"], [703, "AAA"]]:
		t.eq(Numbering.letters(pair[0]), pair[1], str(pair[0]))


func test_no_number_twice(t):
	for pattern in [1, 2, 3]:
		var found = Cells.find([pattern, 60.0, Vector2(13, -8), Vector2(900, 700)])
		for style in range(4):
			for corner in range(4):
				var seen = {}
				for item in Numbering.texts(found, style, corner, 1, 1):
					seen[item[1]] = true
				t.eq(seen.size(), found.cells.size(), "grid %d style %d corner %d" % [pattern, style, corner])
