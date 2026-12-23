extends Reference
# The mod's settings for one map, and the small file beside the map that keeps them.
# A broken or foreign file is reported, never fatal, and never overwritten.

const FORMAT = 1
const LARGEST = 4000000  # bytes; far more than all cells take
const MOST = 160000  # numbers in the list of cells
const EXTENSION = ".hex-crawl.json"
const DEFAULTS = {
	"show": false,
	"style": 0,
	"corner": 0,
	"first_column": 1,
	"first_row": 1,
	"place": 0,
	"size": 20,
	"color": "ff000000",
	"outline": true,
}
# Whole numbers and the range each may have.
const RANGES = {
	"style": [0, 3],
	"corner": [0, 3],
	"first_column": [0, 9999],
	"first_row": [0, 9999],
	"place": [0, 2],
	"size": [10, 40],
}


# What is explored: cells as [line, along, line, along, ...] in the grid they were
# marked in, as [shape, size, offset x and y, map width and height].
const EXPLORED = {"on": false, "color": "ff000000", "grid": [], "cells": []}


static func path_for(map_path):
	return map_path.get_basename() + EXTENSION


# The settings in a whole file, or in none.
static func numbers_in(data):
	return clean(data.numbers if data.has("numbers") else null)


# Usable settings from anything: what is missing or wrong gets its default.
static func clean(data):
	var out = DEFAULTS.duplicate()
	if typeof(data) != TYPE_DICTIONARY:
		return out
	for key in DEFAULTS:
		if not data.has(key):
			continue
		var value = data[key]
		if RANGES.has(key):
			if _is_number(value):
				out[key] = int(clamp(value, RANGES[key][0], RANGES[key][1]))
		elif key == "color":
			if _is_color(value):
				out[key] = value
		elif typeof(value) == TYPE_BOOL:
			out[key] = value
	return out


# What is explored, from a whole file. What makes no sense is left out: a cell too few
# is hidden, one too many would be shown.
static func explored_in(data):
	var out = EXPLORED.duplicate()
	if not data.has("explored") or typeof(data.explored) != TYPE_DICTIONARY:
		return out
	var from = data.explored
	if from.has("on") and typeof(from.on) == TYPE_BOOL:
		out.on = from.on
	if from.has("color") and _is_color(from.color):
		out.color = "ff" + from.color.substr(2, 6)  # never see-through
	if from.has("grid") and _numbers(from.grid) and from.grid.size() == 6 \
			and from.has("cells") and _numbers(from.cells) and from.cells.size() % 2 == 0 \
			and from.cells.size() <= MOST:
		out.grid = from.grid
		out.cells = from.cells
	return out


static func _numbers(list):
	if typeof(list) != TYPE_ARRAY:
		return false
	for value in list:
		if not _is_number(value):
			return false
	return true


# Neither infinite nor "not a number", which a file can hold too.
static func _is_number(value):
	return (typeof(value) == TYPE_REAL or typeof(value) == TYPE_INT) and abs(value) < 1000000000


static func _is_color(value):
	return typeof(value) == TYPE_STRING and value.length() == 8 and value.is_valid_html_color()


# {found, broken, data}: data is the whole file, so that parts a later version put
# there are kept when it is written again.
static func read(path):
	var f = File.new()
	if not f.file_exists(path):
		# A write cut short between its last two steps left the new file whole.
		if f.file_exists(path + ".tmp"):
			var rest = _parse(path + ".tmp")
			if not rest.broken:
				return rest
		return {"found": false, "broken": false, "data": {}}
	return _parse(path)


static func _parse(path):
	var f = File.new()
	var broken = {"found": true, "broken": true, "data": {}}
	if f.open(path, File.READ) != OK:
		return broken
	if f.get_len() > LARGEST:
		f.close()
		return broken
	var text = f.get_as_text()
	f.close()
	var data = parse_json(text)
	if typeof(data) != TYPE_DICTIONARY:
		return broken
	for part in ["numbers", "explored"]:
		if data.has(part) and typeof(data[part]) != TYPE_DICTIONARY:
			return broken
	return {"found": true, "broken": false, "data": data}


# Writes beside the target and swaps, so a crash never leaves half a file. `explored`
# may be null: then nothing is said about it, or what the file said stays.
# Returns OK or an error code.
static func write(path, data, settings, explored = null):
	var out = data.duplicate()
	if not out.has("format"):
		out["format"] = FORMAT
	out["numbers"] = settings
	if explored != null:
		out["explored"] = explored
	var dir = Directory.new()
	if read(path).broken:
		var kept = path + ".unreadable"
		var n = 2
		while dir.file_exists(kept):
			kept = path + ".unreadable-" + str(n)
			n += 1
		var moved = dir.rename(path, kept)
		if moved != OK:
			return moved
	# What lies there may be a link to somewhere else: never write through it.
	if not dir.dir_exists(path + ".tmp") and dir.rename(path + ".tmp", path + ".old") == OK:
		dir.remove(path + ".old")
	var f = File.new()
	var err = f.open(path + ".tmp", File.WRITE)
	if err != OK:
		return err
	var text = to_json(out)
	f.store_string(text)
	f.close()
	if f.open(path + ".tmp", File.READ) != OK:
		return ERR_FILE_CANT_WRITE
	var whole = f.get_as_text() == text
	f.close()
	if not whole:
		dir.remove(path + ".tmp")
		return ERR_FILE_CANT_WRITE
	if dir.file_exists(path):
		err = dir.remove(path)
		if err != OK:
			return err
	return dir.rename(path + ".tmp", path)
