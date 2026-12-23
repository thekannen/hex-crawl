extends Reference
# Tests for hex-crawl/overlay.gd: where in a cell the numbers go.

const Overlay = preload("res://hex-crawl/overlay.gd")

const LOOK = {"size": 20, "place": 1, "color": Color(0, 0, 0), "outline": true}


func _show(texts):
	var o = Overlay.new()
	o.show_texts(texts, 2, 128.0, Vector2(1000, 1000), LOOK, null)
	return o


# Is this point in the cell, its middle at 0, 0?
func _inside(pattern, p):
	p = p.abs()
	if pattern == 1:
		return p.x <= 64 and p.y <= 64
	if pattern == 3:
		p = Vector2(p.y, p.x)
	return p.y <= 64 and p.y <= sqrt(3) * (128 / sqrt(3) - p.x)


func test_fits_in_the_cell(t):
	for pattern in [1, 2, 3]:
		for size in [[20, 10], [58, 18], [90, 30], [110, 28]]:
			for place in [0, 2]:
				var down = Overlay.middle_of(place, pattern, 128.0, size[0], size[1])
				t.ok(down <= 0 if place == 0 else down >= 0, "the right way")
				for x in [-0.5, 0.5]:
					for y in [-0.5, 0.5]:
						t.ok(_inside(pattern, Vector2(size[0] * x, down + size[1] * y)),
								"grid %d, %s, place %d" % [pattern, str(size), place])
	t.eq(Overlay.middle_of(1, 2, 128.0, 50, 20), 0.0, "the middle")
	t.ok(Overlay.middle_of(0, 1, 128.0, 50, 14) < -40, "near the edge of a square")
	t.ok(Overlay.middle_of(0, 2, 128.0, 50, 14) < -40, "and of a flat hex")
	t.ok(Overlay.middle_of(0, 3, 128.0, 50, 14) < -20, "as far as a pointed one lets it")


func test_chunks_and_clear(t):
	var o = _show([[Vector2(100, 100), "0101"], [Vector2(120, 300), "0102"], [Vector2(900, 100), "0201"]])
	t.eq(o.chunks().size(), 2, "near ones together")
	o.show_texts([[Vector2(100, 100), "1"]], 2, 128.0, Vector2(1000, 1000), LOOK, null)
	t.eq(o.chunks().size(), 1, "the old ones are gone")
	o.show_texts([], 2, 128.0, Vector2(1000, 1000), LOOK, null)
	t.eq(o.chunks().size(), 0, "none")
	o.free()


func test_halo(t):
	t.eq(Overlay.halo(Color(0, 0, 0)), Color(1, 1, 1), "light around dark")
	t.eq(Overlay.halo(Color(1, 1, 0.5, 0.5)), Color(0, 0, 0, 0.5), "dark around light, as see-through")


class FakeFont:
	extends Reference
	var size = 40

	func get_string_size(text):
		return Vector2(20, 40)


func test_sheet_has_room_for_every_letter(t):
	for n in [1, 2, 10, 11, 12, 37]:
		var letters = []
		for i in range(n):
			letters.append(char(48 + i))
		var sheet = Overlay.lay_out(letters, FakeFont.new())
		var taken = {}
		for letter in letters:
			var spot = sheet.spots[letter]
			taken[spot[0]] = true
			t.ok(spot[0].x < sheet.grid.x and spot[0].y < sheet.grid.y, "%d letters: on the sheet" % n)
			t.eq(spot[1], 20.0, "its width")
		t.eq(taken.size(), n, "%d letters: each its own place" % n)


func test_nothing_to_do_without_numbers(t):
	var o = Overlay.new()
	Engine.get_main_loop().get_root().add_child(o)
	t.ok(not o.is_processing(), "no frames")
	o._since = -100
	o._process(0.0)
	t.eq(o._view, null, "and none does harm")
	o.free()


func test_uses_the_sheet_once_drawn(t):
	var o = _show([[Vector2(100, 100), "0101"], [Vector2(900, 100), "A.7"]])
	Engine.get_main_loop().get_root().add_child(o)
	t.eq(o._sheet.spots.size(), 5, "the letters in use, once each")
	t.ok(o.is_processing(), "waits")
	t.eq(o.chunks()[0].sheet, null, "letter by letter until then")
	var image = Image.new()
	image.create(8, 8, false, Image.FORMAT_RGBA8)
	o._use_sheet(image)
	for chunk in o.chunks():
		t.ok(chunk.sheet != null and chunk.sheet.texture != null, "then the sheet")
	o.clear()
	t.ok(not o.is_processing(), "nothing to wait for")
	o.free()


# A cell at each edge and corner, half or a quarter of it on the map: its number
# stays on the map and in its own cell. In stock Godot there are no letters to
# measure, so the sizes are given.
func test_cut_off_cells(t):
	var map = Vector2(1000, 1000)
	for pattern in [1, 2, 3]:
		for place in [0, 1, 2]:
			for size in [[30, 10], [58, 18], [110, 34]]:
				var down = Overlay.middle_of(place, pattern, 128.0, size[0], size[1])
				for m in [Vector2(0, 500), Vector2(1000, 500), Vector2(500, 0), Vector2(500, 1000),
						Vector2(0, 0), Vector2(1000, 1000), Vector2(20, 990)]:
					var got = Overlay.fit(m, down, size[0], size[1], pattern, 128.0, map)
					var what = "grid %d, place %d, %s at %s" % [pattern, place, str(size), str(m)]
					t.ok(got.z > 0.2 and got.z <= 1, "not too small: " + what)
					for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, -1), Vector2(1, -1)]:
						var p = Vector2(got.x, got.y) + Vector2(size[0], size[1]) * corner * got.z
						t.ok(p.x >= 0 and p.y >= 0 and p.x <= 1000 and p.y <= 1000, "on the map: " + what)
						t.ok(_inside(pattern, p - m), "in its cell: " + what)


func test_whole_cells_keep_their_numbers_in_the_middle(t):
	var got = Overlay.fit(Vector2(500, 400), -30.0, 50.0, 14.0, 2, 128.0, Vector2(1000, 1000))
	t.eq(got, Vector3(475, 377, 1), "centred, as high as asked, full size")


func test_letters_as_triangles(t):
	var sheet = Overlay.lay_out(["0", "1"], FakeFont.new())
	var texts = []
	for i in range(1500):
		texts.append([Vector2(i, 100), "01", 0.5])
	var letters = 0
	for part in Overlay.Chunk.parts(texts, sheet):
		t.ok(part.points.size() <= 4096, "no more than Godot takes")
		t.eq([part.places.size(), part.corners.size()], [part.points.size(), part.points.size() / 4 * 6], "all of each")
		letters += part.points.size() / 4
		for corner in part.corners:
			if corner >= part.points.size():
				t.ok(false, "a corner that isn't there")
	t.eq(letters, 3000, "every letter once")
	var part = Overlay.Chunk.parts([[Vector2(200, 100), "01", 0.5]], sheet)[0]
	t.eq(part.points[0], Vector2(200 - sheet.pad * 0.5, 100 - sheet.up * 0.5), "the first starts where it is told")
	t.eq(part.points[4] - part.points[0], Vector2(10, 0), "the next one a letter's width on, scaled")
