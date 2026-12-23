extends Reference
# Tests for hex-crawl/store.gd, on real files in the test's own folder.

const Store = preload("res://hex-crawl/store.gd")

const PATH = "user://test.hex-crawl.json"


func _clear():
	var d = Directory.new()
	for end in ["", ".tmp", ".unreadable", ".unreadable-2"]:
		if d.file_exists(PATH + end):
			d.remove(PATH + end)


func _put(path, text):
	var f = File.new()
	f.open(path, File.WRITE)
	f.store_string(text)
	f.close()


func _text(path):
	var f = File.new()
	if f.open(path, File.READ) != OK:
		return null
	var text = f.get_as_text()
	f.close()
	return text


func test_path(t):
	t.eq(Store.path_for("/maps/The North.wonderdraft_map"), "/maps/The North.hex-crawl.json", "beside the map")


func test_clean(t):
	t.eq(Store.clean(null).show, false, "off at first")
	t.eq(Store.clean("x").size, 20, "nonsense")
	var got = Store.clean({"show": true, "style": 2.0, "corner": 77, "first_row": -3, "size": "big",
			"color": "zz", "outline": 1, "place": 1.0, "other": 5})
	t.eq(got.show, true, "kept")
	t.eq(got.style, 2, "whole again: JSON has no whole numbers")
	t.eq(got.corner, 3, "too high")
	t.eq(got.first_row, 0, "too low")
	t.eq(got.size, 20, "wrong kind")
	t.eq(got.color, "ff000000", "no color")
	t.eq(got.outline, true, "wrong kind of switch")
	t.ok(not got.has("other"), "nothing else")
	t.eq(Store.clean({"color": "80ff0000"}).color, "80ff0000", "a color")
	got.show = false
	t.eq(Store.DEFAULTS.outline, true, "the defaults stay")


func test_write_and_read(t):
	_clear()
	t.eq(Store.read(PATH).found, false, "nothing yet")
	var settings = Store.clean({"show": true, "size": 33})
	t.eq(Store.write(PATH, {}, settings), OK, "written")
	var got = Store.read(PATH)
	t.eq([got.found, got.broken], [true, false], "read")
	t.eq(Store.clean(got.data.numbers).size, 33, "the same")
	t.eq(int(got.data.format), 1, "its format")
	settings.size = 12
	t.eq(Store.write(PATH, got.data, settings), OK, "written over")
	t.eq(Store.clean(Store.read(PATH).data.numbers).size, 12, "the new one")
	t.eq(_text(PATH + ".tmp"), null, "nothing left behind")
	_clear()


func test_keeps_what_it_does_not_know(t):
	_clear()
	_put(PATH, '{"format": 2, "fog": [1, 2], "numbers": {"show": true}}')
	var got = Store.read(PATH)
	Store.write(PATH, got.data, Store.clean(got.data.numbers))
	var again = Store.read(PATH).data
	t.eq(int(again.format), 2, "a later format")
	t.eq(again.fog.size(), 2, "and its parts")
	_clear()


func test_never_overwrites_a_broken_file(t):
	for text in ["not json", "[1]", '{"numbers": 3}', ""]:
		_clear()
		_put(PATH, text)
		t.eq(Store.read(PATH).broken, true, "broken: " + text)
		t.eq(Store.write(PATH, {}, Store.clean(null)), OK, "written")
		t.eq(_text(PATH + ".unreadable"), text, "the old one is kept")
		t.eq(Store.read(PATH).broken, false, "the new one is fine")
	_put(PATH, "again")
	Store.write(PATH, {}, Store.clean(null))
	t.eq(_text(PATH + ".unreadable-2"), "again", "under another name")
	_clear()


func test_a_write_cut_short(t):
	_clear()
	Store.write(PATH, {}, Store.clean({"size": 25}))
	Directory.new().rename(PATH, PATH + ".tmp")
	t.eq(Store.clean(Store.read(PATH).data.numbers).size, 25, "the whole new file counts")
	_put(PATH + ".tmp", '{"numbers": {"si')
	t.eq(Store.read(PATH).found, false, "half a file doesn't")
	_clear()


func test_cannot_write(t):
	t.ok(Store.write("user://no/such/folder/x.json", {}, {}) != OK, "says so")


func test_a_file_without_numbers_is_fine(t):
	_put(PATH, '{"format": 2, "fog": [1, 2]}')
	var got = Store.read(PATH)
	t.eq([got.found, got.broken], [true, false], "read")
	t.eq(Store.numbers_in(got.data).show, false, "no numbers")
	Store.write(PATH, got.data, Store.clean(null))
	t.ok(Store.read(PATH).data.has("fog"), "the rest is kept")


func test_explored(t):
	var none = Store.explored_in({})
	t.eq([none.on, none.cells, none.grid], [false, [], []], "nothing at first")
	var good = {"on": true, "color": "80112233", "grid": [2, 128.0, 0, 0, 1024, 768], "cells": [1, 2, -3, 4]}
	var got = Store.explored_in({"explored": good})
	t.eq([got.on, got.cells.size(), got.grid.size()], [true, 4, 6], "kept")
	t.eq(got.color, "ff112233", "never see-through")
	for bad in [{"cells": [1]}, {"cells": [1, "2"]}, {"cells": "all"}, {"grid": [2, 128]}, {"grid": null}, {"grid": [2, 1, 0, 0, null, 5]}]:
		var data = good.duplicate()
		for key in bad:
			data[key] = bad[key]
		t.eq(Store.explored_in({"explored": data}).cells, [], "nothing explored: %s" % str(bad))
	for text in ["1e999", "-1e999", "0e999"]:  # infinite, and not a number
		var data = parse_json('{"on": true, "grid": [2, %s, 0, 0, 1024, 768], "cells": [1, 2]}' % text)
		t.eq(Store.explored_in({"explored": data}).cells, [], "nothing explored: " + text)
		data = parse_json('{"grid": [2, 128, 0, 0, 1024, 768], "cells": [1, %s]}' % text)
		t.eq(Store.explored_in({"explored": data}).cells, [], "nor with such a cell")
		t.eq(Store.clean({"size": parse_json("[%s]" % text)[0]}).size, Store.DEFAULTS.size, "nor such a size")
	var many = good.duplicate()
	many.cells = []
	many.cells.resize(Store.MOST + 2)
	for i in range(many.cells.size()):
		many.cells[i] = 1
	t.eq(Store.explored_in({"explored": many}).cells, [], "more than any map has")
	t.eq(Store.explored_in({"explored": {"on": 1, "color": "no"}}).on, false, "wrong kinds")
	t.eq(Store.explored_in({"explored": {"color": "no"}}).color, Store.EXPLORED.color, "no color")


func test_a_huge_file_is_not_read(t):
	_clear()
	_put(PATH, '{"numbers": {}, "later": "x"}')
	t.eq(Store.read(PATH).broken, false, "a small one is")
	var f = File.new()
	f.open(PATH, File.WRITE)
	f.store_string('{"later": "')
	var part = PoolByteArray()
	part.resize(Store.LARGEST)
	for i in range(0, part.size(), 1000):
		part[i] = 65
	f.store_buffer(part)
	f.store_string('"}')
	f.close()
	t.eq(Store.read(PATH).broken, true, "not this one")
	_clear()


func test_explored_there_and_back(t):
	_clear()
	_put(PATH, '{"format": 1, "numbers": {"show": true}, "later": [1]}')
	var data = Store.read(PATH).data
	Store.write(PATH, data, Store.clean(null))
	t.ok(not Store.read(PATH).data.has("explored"), "nothing said about it")
	var explored = {"on": true, "color": "ff112233", "grid": [2, 128.5, 0.25, -3, 1024, 768], "cells": [-1, 2]}
	Store.write(PATH, data, Store.clean(null), explored)
	data = Store.read(PATH).data
	var got = Store.explored_in(data)
	t.eq([got.grid[1], got.grid[2], got.cells[0], got.cells[1]], [128.5, 0.25, -1.0, 2.0], "back again")
	t.ok(data.has("later"), "beside what a later version said")
	# As 0.1.0 does it, which knows nothing of this.
	Store.write(PATH, data, Store.clean({"size": 11}))
	t.eq(Store.explored_in(Store.read(PATH).data).cells.size(), 2, "kept by who doesn't know it")
	_put(PATH, '{"numbers": {}, "explored": [1, 2]}')
	t.eq(Store.read(PATH).broken, true, "not to be overwritten")
	_clear()
