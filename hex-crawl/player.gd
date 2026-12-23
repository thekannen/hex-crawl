extends Node
# The player map: which cells the party has explored, marking them on the map, and an
# export that covers all others.
#
# The maker sees the whole map. Only while marking are the others a little darker, and
# only from "Export player map" until that export is over are they covered. They are
# covered, and that is on screen, before Wonderdraft's export window opens. So an
# export that starts from there can't come out uncovered.

const Cells = preload("cells.gd")
const Fog = preload("fog.gd")
const Store = preload("store.gd")

const GROW = 1.0  # map pixels
const SHADE = Color(0, 0, 0, 0.35)
const SETTLED = 10  # frames without a window or an export
const UVTT = "Universal VTT"  # what the mod UVTT Export calls its kind of export
const DRAWN = 3  # frames on screen before the export window opens

enum {NOTHING, REVEAL, HIDE}

# The export. From COVERING on the map is covered. PENDING: it seems to be called off, so
# the maker sees the map again, but an export that comes all the same is a player map.
enum {IDLE, PENDING, COVERING, CHOOSING, EXPORTING}

signal changed  # what is explored

var _on = false
var _color = Color(Store.EXPLORED.color)
var _grid = []  # the grid the cells were marked in
var _cells = {}  # Vector2(line, along) -> true: explored
var _used = false  # there is something to save

var _switch = null
var _note = null
var _reveal = null
var _hide = null
var _others = {}  # name -> control
var _color_label = null
var _filling = false

var _global = null
var _canvas = null
var _sig = null  # the grid now, null for none
var _map = Vector2(0, 0)
var _lines = null  # Cells.covering, once it is needed
var _all = 0  # cells
var _known = -1  # explored ones of them; -1: to be counted
var _due = 0
var _hand = NOTHING
var _catcher = null  # takes the clicks on the map while marking
var _last = null  # where a drag is
var _shade = null
var _fog = null
var _covered = []  # what the fog was made from
var _stage = IDLE
var _since = 0
var _dialog = null  # Wonderdraft's window with the kinds of export
var _opening = false  # it, from here
var _barred = []  # kinds of export that were switched off there
var _touched = false  # mouse or keyboard were used since its last window closed
var _unseen = false  # the window was hidden during the export
var _title = ""
var _was_type = -1  # the kind that was picked there, if it had to be changed
var _settled = false  # the map has been seen in the size the cells were marked in
var _resized = false  # and in another one since
var _said = ""
var _told = []  # what the panel was last made from


# --- The panel ---

func build(panel):
	_switch = CheckButton.new()
	_switch.text = "Track explored cells"
	_switch.connect("toggled", self, "_on_switch")
	panel.AddControl(_switch)
	_note = panel.CreateNote("")
	_reveal = _button("Reveal", "_on_hand", [REVEAL], "Click or drag over the map to reveal cells")
	_hide = _button("Hide", "_on_hand", [HIDE], "Click or drag over the map to hide cells again")
	for button in [_reveal, _hide]:
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE  # the space bar moves the map
	_pair(panel, _reveal, _hide)
	_others.all = _button("Reveal all", "_on_all", [true], "")
	_others.none = _button("Hide all", "_on_all", [false], "")
	_pair(panel, _others.all, _others.none)
	_others.color = ColorPickerButton.new()
	_others.color.edit_alpha = false
	_others.color.rect_min_size = Vector2(0, 28)
	_others.color.connect("color_changed", self, "_on_color")
	_color_label = get_parent().labelled(panel, "Fog color", _others.color)
	_others.export = _button("Export player map...", "_on_export", [], "Export with every cell covered that isn't explored")
	panel.AddControl(_others.export)
	_show_state()


func _button(text, method, binds, hint):
	var button = Button.new()
	button.text = text
	button.hint_tooltip = hint
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.connect("toggled" if method == "_on_hand" else "pressed", self, method, binds)
	return button


func _pair(panel, one, other):
	var row = HBoxContainer.new()
	row.add_child(one)
	row.add_child(other)
	panel.AddControl(row)


# Those that can hold the keyboard.
func controls():
	return [] if _switch == null else [_switch] + _others.values()


func _on_switch(on):
	if _filling:
		return
	_on = on
	_said = ""
	_put_down()
	_changed()


func _on_color(color):
	if _filling:
		return
	_color = Color(color.r, color.g, color.b)
	_changed()


func _changed():
	_used = true
	_covered = []
	emit_signal("changed")
	_show_state()


# Can cells be told apart?
func _usable():
	return _on and _sig != null and Cells.estimate(_sig) <= Cells.MOST


func _show_state():
	if _switch == null:
		return
	_filling = true
	_switch.pressed = _on
	_others.color.color = _color
	_reveal.pressed = _hand == REVEAL
	_hide.pressed = _hand == HIDE
	var usable = _usable()
	for button in [_reveal, _hide] + _others.values():
		button.disabled = not usable or _is_covered()
	_color_label.modulate.a = 1.0 if usable else 0.4
	_others.color.modulate.a = _color_label.modulate.a
	var text = _state()
	if _note.text != text:
		_note.text = text
	_filling = false


func _state():
	if not _on:
		return ""
	if _sig == null:
		return "This map has no grid. Add one with Wonderdraft's Grid tool. Until then there is no player map to export."
	if Cells.estimate(_sig) > Cells.MOST:
		return "Too many cells for a player map. Make the grid larger."
	if _is_covered():
		return "Exporting the player map: only explored cells show."
	if not _cells.empty() and not _fits():
		return "The grid has changed since these cells were explored, so all are hidden. They come back with the old grid, unless you mark new ones." + _said
	if _lines == null:
		return _note.text
	if _known < 0:
		_count()
	var text = "%d of %d %s explored." % [_known, _all, "squares" if _sig[0] == Cells.SQUARE else "hexes"]
	if _hand != NOTHING:
		return text + " Click or drag over the map to %s. Pick any tool when done." % ("reveal" if _hand == REVEAL else "hide")
	return text + _said


func _count():
	_all = 0
	_known = 0
	for line in _lines:
		_all += _lines[line].size()
		for along in _lines[line]:
			_known += 1 if _cells.has(Vector2(line, along)) else 0


# --- The map ---

# A new map, or the same one opened again. What hung on the old one is gone with it.
func start(canvas, data):
	_canvas = canvas
	_on = data.on
	_color = Color(data.color)
	_grid = data.grid
	_cells = {}
	for i in range(0, data.cells.size(), 2):
		_cells[Vector2(round(data.cells[i]), round(data.cells[i + 1]))] = true
	_used = _on or not _cells.empty()
	_global = null
	_sig = null
	_lines = null
	_known = -1
	_hand = NOTHING
	_catcher = null
	_last = null
	_covered = []
	_stage = IDLE
	_dialog = null
	_barred = []
	_was_type = -1
	_settled = false
	_resized = false
	_said = ""
	_told = []
	canvas.connect("resized", self, "_on_resized", [canvas])
	_shade = Fog.new()
	canvas.add_child(_shade)
	_fog = Fog.new()
	canvas.add_child(_fog)
	_show_state()


# For the file beside the map; null if this was never used.
func data():
	if not _used:
		return null
	var cells = []
	for cell in _cells:
		cells.append(int(cell.x))
		cells.append(int(cell.y))
	return {"on": _on, "color": _color.to_html(), "grid": _grid, "cells": cells}


# Once a frame, before it is drawn.
func look(global, canvas):
	if _switch == null:
		return
	_global = global
	if _dialog == null and _on:
		_meet_dialog(global.editor)
	_map = Vector2(global.map_width, global.map_height)
	var sig = Cells.signature(canvas.grid_tool)
	if not Cells.same(sig, _sig):
		if _sig != null:
			_said = ""
		_sig = sig
		_lines = null
		_known = -1
		_due = OS.get_ticks_msec() + Cells.PAUSE_MS
		if _hand != NOTHING:
			_put_down()
	_follow_size(canvas)
	if _usable() and (Cells.estimate(_sig) <= Cells.LIVE or OS.get_ticks_msec() >= _due):
		_need_lines()
	if _hand != NOTHING and (canvas.current_tool != null or not _reveal.is_visible_in_tree()):
		_put_down()
	_shade.visible = _hand != NOTHING and not global.is_exporting
	_go_on_exporting()
	var now = [_usable(), _sig, _lines == null, _stage, _hand, _said]
	if now != _told:  # counting takes a while on a large map
		_told = now
		_show_state()


# In another size the map may have moved under its grid, and nobody can say which way:
# the cells that were explored are forgotten. Not before the map has settled in its size,
# as it does while it is opened.
func _follow_size(canvas):
	if _cells.empty():
		_settled = false
		_resized = false
		return
	var other = not _same_size(_map, Vector2(_grid[4], _grid[5]))
	if not _same_size(canvas.rect_size, _map):
		return
	if not other and not _resized:
		_settled = true
	else:
		_settled = false
		_resized = false
		_cells = {}
		_known = -1
		_said = " The map's size changed, so all are hidden again."
		_changed()


# A map made from a part of this one is cut out and enlarged in one go. It can end in the
# size it had, so each step counts.
func _on_resized(canvas):
	if _settled and canvas == _canvas and not _same_size(canvas.rect_size, Vector2(_grid[4], _grid[5])):
		_resized = true


func _need_lines():
	if _lines == null:
		_lines = Cells.covering(_sig)


func _same_size(a, b):
	return abs(a.x - b.x) <= 1 and abs(a.y - b.y) <= 1


func _now():
	return [_sig[0], _sig[1], _sig[2].x, _sig[2].y, _sig[3].x, _sig[3].y]


# Is this the grid the cells were marked in?
func _fits():
	if _sig == null or _grid.size() != 6:
		return false
	var now = _now()
	for i in range(6):
		if not abs(now[i] - _grid[i]) <= 0.05:
			return false
	return true


func _hidden(line, fits):
	var out = []
	for along in _lines[line]:
		if not fits or not _cells.has(Vector2(line, along)):
			out.append(along)
	return out


# --- Marking ---

func _on_all(reveal):
	if not _usable():
		return
	_said = ""
	_grid = _now()
	_cells = {}
	_known = -1
	if reveal:
		_need_lines()
		for line in _lines:
			for along in _lines[line]:
				_cells[Vector2(line, along)] = true
	if _hand != NOTHING:
		_draw_shade()
	_changed()


func _on_hand(pressed, hand):
	if _filling:
		return
	if not pressed or not _usable():
		_put_down()
	elif _hand == NOTHING:
		_pick_up(hand)
	else:
		_hand = hand
	_show_state()


# Wonderdraft's tool is laid down meanwhile. A tool that is picked is then the sign to
# stop, and nothing of the old one shows at the mouse.
func _pick_up(hand):
	_hand = hand
	_said = ""
	_canvas.unset_tool()
	_need_lines()
	_draw_shade()
	_catcher = Control.new()
	_catcher.name = "Hex_Crawl_Marking"
	_catcher.mouse_filter = Control.MOUSE_FILTER_PASS  # what isn't taken here still moves the map
	_catcher.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_catcher.connect("gui_input", self, "_on_map_input")
	_global.editor.map_container.add_child(_catcher)
	_catcher.set_anchors_and_margins_preset(Control.PRESET_WIDE)


func _put_down():
	if _hand == NOTHING:
		return
	_hand = NOTHING
	_last = null
	_shade.hide()
	_shade.clear()
	_catcher.queue_free()
	_catcher.hide()
	_catcher = null
	if _canvas.current_tool == null:
		var button = _global.editor.toolbar_group.get_pressed_button()
		if button != null:
			button.emit_signal("pressed")  # the tool from before, as a click would


func _draw_shade():
	_shade.clear()
	var fits = _fits()
	for line in _lines:
		_shade.cover_line(_sig, line, _hidden(line, fits), SHADE, 0.0)


func _on_map_input(event):
	if _global.is_exporting:
		return
	if event is InputEventMouseButton and event.button_index == BUTTON_LEFT:
		if event.pressed and InputMap.has_action("pan") and Input.is_action_pressed("pan"):
			return
		if event.pressed:
			_last = _on_map(event.position)
			_mark(_last, _last)
		elif _last == null:
			return
		else:
			_last = null
		_catcher.accept_event()
	elif event is InputEventMouseMotion and _last != null:
		var at = _on_map(event.position)
		_mark(_last, at)
		_last = at
		_catcher.accept_event()


# From a place on the map's part of the window to a place on the map.
func _on_map(position):
	return _global.editor.map_container.viewport.canvas_transform.affine_inverse().xform(position)


# Every cell on the way: a quick drag comes in long steps.
func _mark(from, to):
	var steps = int(ceil(from.distance_to(to) / (_sig[1] / 4)))
	var lines = {}
	var fits = _fits()
	for i in range(steps + 1):
		var at = from if steps == 0 else from.linear_interpolate(to, float(i) / steps)
		if at.x < 0 or at.y < 0 or at.x > _sig[3].x or at.y > _sig[3].y:
			continue
		var cell = Cells.cell_at(_sig, at)
		if (fits and _cells.has(cell)) == (_hand == REVEAL):
			continue
		if not fits:
			_grid = _now()
			_cells = {}
			_known = -1
			fits = true
		if _hand == REVEAL:
			_cells[cell] = true
		else:
			_cells.erase(cell)
		if _known >= 0 and _lines.has(int(cell.x)) and _lines[int(cell.x)].has(int(cell.y)):
			_known += 1 if _hand == REVEAL else -1
		lines[int(cell.x)] = true
	if lines.empty():
		return
	for line in lines:
		if _lines.has(line):
			_shade.cover_line(_sig, line, _hidden(line, true), SHADE, 0.0)
	_changed()


# --- The export ---

func _meet_dialog(editor):
	_dialog = editor.export_options_dialog
	if not _dialog.is_connected("about_to_show", self, "_on_dialog"):
		_title = _dialog.window_title
		_dialog.connect("about_to_show", self, "_on_dialog")


# Wonderdraft's export window opens, by its own button or by ours.
func _on_dialog():
	if _opening:
		_dialog.window_title = _title + ": player map"
		return
	if _global.is_exporting and _stage != IDLE:
		return  # that one isn't over
	_enter(IDLE)
	_dialog.window_title = _title + (": full map" if _on else "")


func _on_export():
	_said = ""
	if not _usable() or _is_covered():
		return
	_put_down()
	if _global.is_busy():
		_said = " Wonderdraft is busy. Try again in a moment."
		return
	_enter(COVERING)
	_since = Engine.get_frames_drawn()
	_cover()
	_show_state()


# What isn't explored for certain is covered.
func _cover():
	_fog.show()
	_fog.raise()
	var now = [_sig, _map, _color, _fits()]
	if _covered == now:
		return
	_covered = now
	if not _usable() or not _same_size(_map, _sig[3]):
		_fog.cover_all(_map, _color)
		return
	_fog.clear()
	_need_lines()
	for line in _lines:
		_fog.cover_line(_sig, line, _hidden(line, now[3]), _color, GROW)


func _go_on_exporting():
	if _stage == IDLE or _stage == PENDING and not _global.is_exporting:
		return
	_cover()  # first of all: Wonderdraft takes its first picture after this frame
	if _stage == COVERING:
		if not OS.can_draw():
			_since = Engine.get_frames_drawn()
		elif Engine.get_frames_drawn() >= _since + DRAWN and not _global.is_busy():
			_open_dialog()
	elif _global.is_exporting:
		_enter(EXPORTING)
		if not OS.can_draw():  # hidden, nothing is drawn, and the picture is whatever was there
			VisualServer.call_deferred("force_draw", false)
		_unseen = _unseen or not OS.can_draw()
	elif _stage == EXPORTING:
		_said = (" Don't share this picture! Wonderdraft's window was hidden during the export, so hidden cells may show. Export again with it in view." if _unseen \
				else " The export of the player map is over.")
		if _is_choosing():  # opened again meanwhile: it still says player map
			_wait_for_export()
		else:
			_enter(IDLE)
	elif _is_choosing():
		_since = Engine.get_frames_drawn()
	elif _touched:
		_enter(PENDING)


# Called off, or is the system's own window for the file's name open? That one takes the
# mouse and keyboard, so once Wonderdraft has them again there is hardly an export to come.
func _input(event):
	if _stage == CHOOSING and (event is InputEventMouse or event is InputEventKey) \
			and Engine.get_frames_drawn() > _since + SETTLED:
		_touched = true


func _wait_for_export():
	_enter(CHOOSING)
	_unseen = false
	_touched = false
	_since = Engine.get_frames_drawn()


func _open_dialog():
	_wait_for_export()
	_bar_types()
	_opening = true
	_dialog.popup_centered()
	_opening = false


# Is a window open that can still start the export? Where the system has no window of
# its own for the file's name, a second one follows.
func _is_choosing():
	if _dialog.visible:
		return true
	for child in _global.editor.get_children():
		if child is FileDialog and child.visible:
			return true
	return false


# One picture, in one or two times the size, or UVTT Export's. The others are made of
# the map's layers or of the land itself, where nothing can be covered.
func _bar_types():
	var type = _types()
	for i in range(type.get_item_count()):
		if type.is_item_disabled(i) or type.get_item_metadata(i) in [0, 1] or type.get_item_text(i) == UVTT:
			continue
		_barred.append(i)
		type.set_item_disabled(i, true)
		if type.selected == i:
			_was_type = i
			_pick_type(0)


func _types():
	return _dialog.get_node("VBoxContainer/Type_OptionButton")


func _pick_type(i):
	_types().select(i)
	_types().emit_signal("item_selected", i)


func _is_covered():
	return _stage >= COVERING


func _enter(stage):
	_stage = stage
	if _is_covered():
		return
	for i in _barred:
		_types().set_item_disabled(i, false)
	if _stage == IDLE and _was_type >= 0:  # not while an export may still come
		if _types().selected == 0:
			_pick_type(_was_type)
		_was_type = -1
	_barred = []
	_covered = []
	_fog.hide()
	_fog.clear()
