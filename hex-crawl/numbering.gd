extends Reference
# What is written in each cell.

const PAIR = 0      # 0101: column, then row
const DOTTED = 1    # 01.01
const LETTER = 2    # A1
const COUNT = 3     # 1, 2, 3, along each row in turn
const STYLES = ["0101", "01.01", "A1", "1, 2, 3"]

const TOP_LEFT = 0
const TOP_RIGHT = 1
const BOTTOM_LEFT = 2
const BOTTOM_RIGHT = 3
const CORNERS = ["Top left", "Top right", "Bottom left", "Bottom right"]


# `found` is what cells.gd finds. Returns [[middle, text], ...].
static func texts(found, style, corner, first_column, first_row):
	var from_right = corner == TOP_RIGHT or corner == BOTTOM_RIGHT
	var from_bottom = corner == BOTTOM_LEFT or corner == BOTTOM_RIGHT
	var placed = {}
	for cell in found.cells:
		var column = cell[1]
		var row = cell[2]
		if from_right:
			column = (found.counts[row] if found.by_row else found.columns) - 1 - column
		if from_bottom:
			row = (found.rows if found.by_row else found.counts[cell[1]]) - 1 - row
		placed[Vector2(column, row)] = cell[0]
	var out = []
	if style == LETTER:
		first_column = int(max(first_column, 1))  # there is no letter for 0
	if style == COUNT:
		var n = first_column
		for row in range(found.rows):
			for column in range(found.columns):
				var key = Vector2(column, row)
				if placed.has(key):
					out.append([placed[key], str(n)])
					n += 1
		return out
	var wide_column = _digits(first_column + found.columns - 1)
	var wide_row = _digits(first_row + found.rows - 1)
	for key in placed:
		var column = first_column + int(key.x)
		var row = first_row + int(key.y)
		var text = ""
		if style == LETTER:
			text = letters(column) + str(row)
		else:
			text = str(column).pad_zeros(wide_column)
			if style == DOTTED:
				text += "."
			text += str(row).pad_zeros(wide_row)
		out.append([placed[key], text])
	return out


# At least two digits, and more when any number needs them, so all are as long.
static func _digits(highest):
	return int(max(2, str(highest).length()))


# 1 is A, 26 is Z, 27 is AA.
static func letters(n):
	var out = ""
	while n > 0:
		out = char(65 + (n - 1) % 26) + out
		n = (n - 1) / 26
	return out
