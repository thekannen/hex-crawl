extends Reference
# The mod's settings for one map, and the small file beside the map that keeps them.
# A broken or foreign file is reported, never fatal, and never overwritten.

const FORMAT = 1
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
			if typeof(value) == TYPE_REAL or typeof(value) == TYPE_INT:
				out[key] = int(clamp(value, RANGES[key][0], RANGES[key][1]))
		elif key == "color":
			if typeof(value) == TYPE_STRING and value.length() == 8 and value.is_valid_html_color():
				out[key] = value
		elif typeof(value) == TYPE_BOOL:
			out[key] = value
	return out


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
	var text = f.get_as_text()
	f.close()
	var data = parse_json(text)
	if typeof(data) != TYPE_DICTIONARY or (data.has("numbers") and typeof(data.numbers) != TYPE_DICTIONARY):
		return broken
	return {"found": true, "broken": false, "data": data}


# Writes beside the target and swaps, so a crash never leaves half a file.
# Returns OK or an error code.
static func write(path, data, settings):
	var out = data.duplicate()
	if not out.has("format"):
		out["format"] = FORMAT
	out["numbers"] = settings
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
