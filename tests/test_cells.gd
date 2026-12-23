extends Reference
# Tests for hex-crawl/cells.gd. What is right comes from the grid's lines: a
# middle is as far from all lines around it as the cell's shape says.

const Cells = preload("res://hex-crawl/cells.gd")
const FakeTool = preload("res://tests/fake_tool.gd")


func _sig(pattern, size = 128.0, offset = Vector2(0, 0), map = Vector2(1024, 768)):
	return [pattern, float(size), offset, map]


func _near(cells, p):
	for c in cells:
		if c[0].distance_to(p) < 0.02:
			return c
	return null


func test_signature(t):
	var tool_ = FakeTool.new()
	t.eq(Cells.signature(null), null, "no tool")
	t.eq(Cells.signature(tool_), null, "no grid yet")
	tool_.grid = Node2D.new()
	tool_.grid.position = Vector2(3, 4)
	var sig = Cells.signature(tool_)
	t.eq(sig[0], 2, "pattern")
	t.ok(abs(sig[1] - 128) < 0.001, "size, from a side")
	tool_.hex_size = 60.0
	t.ok(abs(Cells.signature(tool_)[1] - 60 * sqrt(3)) < 0.001, "from the side the lines have, also when `size` says otherwise")
	tool_.pattern = 1
	t.eq(Cells.signature(tool_)[1], 128.0, "size of a square")
	t.eq(sig[2], Vector2(3, 4), "offset")
	t.eq(sig[3], Vector2(1024, 768), "map")
	tool_.pattern = 0
	t.eq(Cells.signature(tool_), null, "pattern None")
	tool_.pattern = 3
	tool_.half_width = null
	t.eq(Cells.signature(tool_), null, "not measured yet")
	tool_.grid.free()


func test_squares(t):
	var found = Cells.find(_sig(1))
	t.eq([found.columns, found.rows, found.cells.size()], [8, 6, 48], "8 by 6")
	var first = _near(found.cells, Vector2(64, 64))
	t.ok(first != null and first[1] == 0 and first[2] == 0, "the top left one is 0, 0")
	var last = _near(found.cells, Vector2(960, 704))
	t.ok(last != null and last[1] == 7 and last[2] == 5, "the bottom right one is 7, 5")


func test_squares_moved(t):
	var found = Cells.find(_sig(1, 128, Vector2(-65, 0)))
	t.eq(found.columns, 8, "one middle left the map, another came in")
	var first = _near(found.cells, Vector2(127, 64))
	t.ok(first != null and first[1] == 0, "counted from the first one still on the map")


# The three lines of a hex grid meet at a corner in the middle of the map. Each of
# the hexes around that corner has its middle one side's length away.
func test_flat_hexes(t):
	var side = 128 / sqrt(3)
	var found = Cells.find(_sig(2))
	var corner = Vector2(512, 384)
	var around = [Vector2(-1, 0), Vector2(0.5, sqrt(3) / 2), Vector2(0.5, -sqrt(3) / 2)]
	for d in around:
		t.ok(_near(found.cells, corner + d * side) != null, "a middle at %s" % str(d))
	t.eq(_near(found.cells, corner), null, "none on the corner")
	_check_lattice(t, found, 128, Vector2(1024, 768))
	# Columns are 1.5 sides apart: 1024 / 110.85 leaves room for nine.
	t.eq(found.columns, 9, "nine columns")
	t.eq(found.by_row, false, "in columns")


func test_pointed_hexes(t):
	var side = 128 / sqrt(3)
	var found = Cells.find(_sig(3))
	var corner = Vector2(512, 384)
	for d in [Vector2(0, 1), Vector2(sqrt(3) / 2, -0.5), Vector2(-sqrt(3) / 2, -0.5)]:
		t.ok(_near(found.cells, corner + d * side) != null, "a middle at %s" % str(d))
	_check_lattice(t, found, 128, Vector2(1024, 768))
	t.eq(found.by_row, true, "in rows")


# Every cell has its neighbours one cell away unless they are off the map, no two
# share a middle or a number, and as many as the area holds.
func _check_lattice(t, found, size, map):
	var seen = {}
	var alone = 0
	var outside = 0
	for c in found.cells:
		var key = "%d,%d" % [c[1], c[2]]
		seen[key] = c[0]
		if c[0].x < -0.02 or c[0].y < -0.02 or c[0].x > map.x + 0.02 or c[0].y > map.y + 0.02:
			outside += 1
		var near = 0
		for o in found.cells:
			var d = c[0].distance_to(o[0])
			if d > 0 and d < size * 1.01:
				near += 1
				if d < size * 0.99:
					alone += 1
		if near < 2:
			alone += 1
	t.eq(outside, 0, "none off the map")
	t.eq(alone, 0, "all one cell apart")
	t.eq(seen.size(), found.cells.size(), "no number twice")
	var expected = map.x * map.y / (size * size * sqrt(3) / 2)
	t.ok(abs(found.cells.size() - expected) < expected * 0.15, "about %d cells: %d" % [expected, found.cells.size()])
	var counted = 0
	for n in found.counts:
		counted += n
	t.eq(counted, found.cells.size(), "the counts of the lines add up")


func test_all_offsets(t):
	for pattern in [2, 3]:
		for offset in [Vector2(37, -21), Vector2(-100, 60), Vector2(0.5, 64), Vector2(-55, -63)]:
			_check_lattice(t, Cells.find(_sig(pattern, 128, offset)), 128, Vector2(1024, 768))


# Rows are counted within each column: neighbours are never more than half a cell
# apart in height for the same number.
func test_same_row_side_by_side(t):
	for offset in [Vector2(0, 0), Vector2(0, 30), Vector2(20, -50)]:
		var tops = {}
		for c in Cells.find(_sig(2, 128, offset)).cells:
			if c[2] == 0:
				tops[c[1]] = c[0].y
		for column in range(1, tops.size()):
			t.ok(abs(abs(tops[column] - tops[column - 1]) - 64) < 0.02, "half a cell")
			t.ok(tops[column] < 128, "the first one on the map")


func test_estimate(t):
	for pattern in [1, 2, 3]:
		var sig = _sig(pattern, 32, Vector2(0, 0), Vector2(2048, 2048))
		var n = Cells.find(sig).cells.size()
		t.ok(abs(Cells.estimate(sig) - n) < n * 0.05, "%d is about %d" % [Cells.estimate(sig), n])
