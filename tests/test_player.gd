extends Reference
# Tests for hex-crawl/player.gd and fog.gd: marking on a made-up map, and the export
# with Wonderdraft's window played by a stand-in. What is covered is looked up in the
# triangles that are drawn.

const World = preload("res://tests/world.gd")
const Store = preload("res://hex-crawl/store.gd")
const Cells = preload("res://hex-crawl/cells.gd")
const Player = preload("res://hex-crawl/player.gd")
const Fog = preload("res://hex-crawl/fog.gd")

const MAP = "user://test-player.wonderdraft_map"
const OTHER = "user://test-player-2.wonderdraft_map"


func _clear():
	var d = Directory.new()
	for path in [Store.path_for(MAP), Store.path_for(MAP) + ".unreadable", Store.path_for(OTHER)]:
		if d.file_exists(path):
			d.remove(path)


func _open(on = true, path = null):
	var w = World.new()
	w.open(path)
	if on:
		_switch(w, true)
	return w


func _switch(w, on):
	_toggle(w.main._player._switch, on)
	w.main._process(0.0)


# As a click does: set from code, a button tells nobody.
func _toggle(button, down):
	button.pressed = down
	button.emit_signal("toggled", down)


func _press(w, button):
	button.emit_signal("pressed")
	w.main._process(0.0)


func _take(w, which, down = true):
	_toggle(w.main._player.get(which), down)  # gd30-ok: Object.get
	w.main._process(0.0)


# The mouse on the map, which stands at the window's top left in its own size.
func _button(w, at, down, index = BUTTON_LEFT):
	var e = InputEventMouseButton.new()
	e.button_index = index
	e.pressed = down
	e.position = at
	w.main._player._on_map_input(e)
	w.main._process(0.0)


func _move(w, at):
	var e = InputEventMouseMotion.new()
	e.position = at
	w.main._player._on_map_input(e)


func _click(w, at):
	_button(w, at, true)
	_button(w, at, false)


# Is this point of the map under one of the triangles?
func _covered(fog, p):
	for strip in fog._strips.values():
		for part in strip.parts:
			for i in range(0, part[0].size(), 3):
				var a = part[1][part[0][i]]
				var b = part[1][part[0][i + 1]]
				var c = part[1][part[0][i + 2]]
				var s = [(b - a).dot((p - a).tangent()), (c - b).dot((p - b).tangent()), (a - c).dot((p - c).tangent())]
				if (s[0] >= 0 and s[1] >= 0 and s[2] >= 0) or (s[0] <= 0 and s[1] <= 0 and s[2] <= 0):
					return true
	return false


func _sig(w):
	return Cells.signature(w.global.canvas.grid_tool)


func _count(w):
	return w.main._player._cells.size()


func test_off_until_asked(t):
	_clear()
	var w = _open(false, MAP)
	var p = w.main._player
	t.eq(p.data(), null, "nothing to save")
	t.eq(w.global.is_modified, false, "the map isn't touched")
	t.eq([p._shade.visible, p._fog.visible, p._catcher], [false, false, null], "nothing on the map")
	t.ok(p._reveal.disabled and p._others.export.disabled, "nothing to use but the switch")
	t.eq(w.global.editor.export_options_dialog.is_connected("about_to_show", p, "_on_dialog"), false, "Wonderdraft's window is left alone")
	w.set("show", true)
	w.save(MAP)
	t.ok(not Store.read(Store.path_for(MAP)).data.has("explored"), "and nothing in the file")
	_switch(w, true)
	t.eq(w.global.is_modified, true, "something to save")
	t.ok(not p._reveal.disabled and not p._others.export.disabled, "in use")
	t.eq(p._note.text.begins_with("0 of "), true, "none explored: " + p._note.text)
	w.close()
	_clear()


func test_reveal_and_hide_by_clicks(t):
	for pattern in [1, 2, 3]:
		var w = _open()
		var p = w.main._player
		w.global.canvas.grid_tool.pattern = pattern
		w.main._process(0.0)
		_take(w, "_reveal")
		var at = Cells.middle(_sig(w), 1, 1) + Vector2(20, 20)
		t.eq(_covered(p._shade, at), true, "darker before")
		_click(w, at)
		t.eq(_count(w), 1, "one cell")
		t.ok(p._cells.has(Vector2(1, 1)), "that one")
		t.eq(_covered(p._shade, at), false, "no longer dark")
		t.eq(_covered(p._shade, at + Vector2(128, 0)), true, "its neighbour is")
		_click(w, at)
		t.eq(_count(w), 1, "again: no change")
		_take(w, "_hide")
		t.eq([p._reveal.pressed, p._hide.pressed], [false, true], "one of the two")
		_click(w, at)
		t.eq([_count(w), _covered(p._shade, at)], [0, true], "hidden again")
		w.close()


func test_a_quick_drag_skips_no_cell(t):
	var w = _open()
	_take(w, "_reveal")
	w.global.is_modified = false
	_button(w, Vector2(10, 384), true)
	_move(w, Vector2(1000, 384))
	var n = _count(w)
	t.ok(n >= 9, "all on the way: %d" % n)
	t.eq(w.global.is_modified, true, "something to save")
	_button(w, Vector2(1000, 384), false)
	_move(w, Vector2(1000, 10))
	t.eq(_count(w), n, "none after the button is up")
	_click(w, Vector2(-50, 100))
	_click(w, Vector2(500, -50))
	_click(w, Vector2(1030, 384))
	t.eq(_count(w), n, "none off the map")
	_button(w, Vector2(500, 100), true, BUTTON_RIGHT)
	t.eq(_count(w), n, "only the left button")
	w.close()


func test_where_the_map_is_moved_and_zoomed(t):
	var w = _open()
	_take(w, "_reveal")
	var view = w.global.editor.map_container.viewport
	view.canvas_transform = Transform2D(0, Vector2(300, 200)).scaled(Vector2(0.5, 0.5))
	var at = Cells.middle(_sig(w), -2, 0)
	_click(w, view.canvas_transform.xform(at))
	t.eq(w.main._player._cells.keys(), [Vector2(-2, 0)], "the cell under the mouse")
	w.close()


func test_marking_ends(t):
	var w = _open()
	var p = w.main._player
	var canvas = w.global.canvas
	var tool_ = Node2D.new()
	canvas.current_tool = tool_
	var bar = Button.new()
	w.global.editor.toolbar_group.pressed = bar
	bar.connect("pressed", canvas, "set", ["current_tool", tool_])
	_take(w, "_reveal")
	t.eq(canvas.current_tool, null, "Wonderdraft's tool is laid down")
	var catcher = p._catcher
	t.eq(catcher.get_parent(), w.global.editor.map_container, "clicks are taken on the map only")
	t.eq(catcher.mouse_filter, Control.MOUSE_FILTER_PASS, "and the rest goes on")
	_take(w, "_reveal", false)
	t.eq(canvas.current_tool, tool_, "pressed again: the tool is back")
	t.eq([p._hand, p._catcher, catcher.is_queued_for_deletion(), p._shade.visible], [Player.NOTHING, null, true, false], "and nothing is left")
	_take(w, "_hide")
	var other = Node2D.new()
	canvas.current_tool = other
	w.main._process(0.0)
	t.eq([p._hand, canvas.current_tool, p._hide.pressed], [Player.NOTHING, other, false], "another tool was picked: it stays")
	_take(w, "_reveal")
	w.panel.hide()
	w.main._process(0.0)
	t.eq(p._hand, Player.NOTHING, "the panel was closed")
	w.panel.show()
	_take(w, "_reveal")
	_switch(w, false)
	t.eq([p._hand, p._reveal.pressed], [Player.NOTHING, false], "switched off")
	_switch(w, true)
	_take(w, "_reveal")
	w.global.canvas.grid_tool.size = 90
	w.main._process(0.0)
	t.eq(p._hand, Player.NOTHING, "another grid")
	_take(w, "_reveal")
	w.open(null)
	t.eq([p._hand, p._catcher, p._reveal.pressed], [Player.NOTHING, null, false], "another map")
	w.close()
	for thing in [tool_, other, bar]:
		thing.free()


func test_the_space_bar_still_moves_the_map(t):
	var w = _open()
	_take(w, "_reveal")
	InputMap.add_action("pan")
	Input.action_press("pan")
	_button(w, Vector2(300, 300), true)
	_move(w, Vector2(500, 300))
	t.eq(_count(w), 0, "no cell")
	Input.action_release("pan")
	InputMap.erase_action("pan")
	_click(w, Vector2(300, 300))
	t.eq(_count(w), 1, "a cell")
	w.close()


func test_nothing_darker_in_a_picture(t):
	var w = _open()
	_take(w, "_reveal")
	t.eq(w.main._player._shade.visible, true, "while marking")
	w.global.is_exporting = true
	w.main._process(0.0)
	t.eq([w.main._player._shade.visible, w.main._player._fog.visible], [false, false], "a full export has none of it")
	w.global.is_exporting = false
	w.main._process(0.0)
	t.eq(w.main._player._shade.visible, true, "back")
	w.close()


func test_all_and_none(t):
	var w = _open()
	var p = w.main._player
	_press(w, p._others.all)
	var n = _count(w)
	t.ok(p._note.text.begins_with("%d of %d hexes explored." % [n, n]), "all: " + p._note.text)
	_take(w, "_reveal")
	t.eq(p._shade._strips.size(), 0, "nothing dark")
	_press(w, p._others.none)
	t.eq(_count(w), 0, "none")
	t.ok(p._shade._strips.size() > 0, "all dark")
	w.close()


func test_saved_and_opened(t):
	_clear()
	var w = _open(true, MAP)
	_take(w, "_reveal")
	_click(w, Vector2(300, 300))
	_click(w, Vector2(700, 500))
	w.main._player._others.color.color = Color(1, 0, 0)
	w.main._player._others.color.emit_signal("color_changed", Color(1, 0, 0, 0.5))
	t.eq(w.main._player._color, Color(1, 0, 0), "never see-through")
	var was = w.main._player._cells.keys()
	w.save(MAP)
	t.eq(w.main.settings.show, false, "without numbers")
	w.open(null)
	t.eq([_count(w), w.main._player._on], [0, false], "a new map has none")
	w.open(MAP)
	var p = w.main._player
	t.eq([p._cells.keys(), p._on, p._color], [was, true, Color(1, 0, 0)], "as it was")
	t.eq(p._fits(), true, "in the same grid")
	t.eq(w.global.is_modified, false, "nothing to save")
	w.set("size", 31)
	w.save(MAP)
	t.eq(Store.explored_in(Store.read(Store.path_for(MAP)).data).cells.size(), 4, "still there after numbers changed")
	w.open(MAP)
	w.save(OTHER)
	t.eq(Store.explored_in(Store.read(Store.path_for(OTHER)).data).cells.size(), 4, "saved under another name")
	w.close()
	_clear()


func test_a_broken_file_shows_nothing(t):
	_clear()
	var f = File.new()
	f.open(Store.path_for(MAP), File.WRITE)
	f.store_string('{"explored": {"on": true, "cells": [0, 0')
	f.close()
	var w = _open(false, MAP)
	t.ok("no explored cells" in w.main._status.text, "says so: " + w.main._status.text)
	t.eq(w.main._player._others.export.disabled, true, "no player map")
	_switch(w, true)
	_start_export(w)
	t.eq(_covered(w.main._player._fog, Vector2(512, 384)), true, "switched on: all is covered")
	w.close()
	_clear()


func test_another_grid_hides_all(t):
	var w = _open()
	var p = w.main._player
	_take(w, "_reveal")
	var at = Cells.middle(_sig(w), 0, 0)
	_click(w, at)
	var grid = w.global.canvas.grid_tool
	for change in [["size", 100, 128], ["pattern", 3, 2]]:
		grid.set(change[0], change[1])
		w.main._process(0.0)
		t.ok(p._note.text.begins_with("The grid has changed"), "says so: " + p._note.text)
		_start_export(w)
		t.eq(_covered(p._fog, at), true, "covered")
		_call_off(w)
		grid.set(change[0], change[2])
		w.main._process(0.0)
		t.ok(p._note.text.begins_with("1 of"), "back with the old grid: " + p._note.text)
	grid.grid.position = Vector2(5, 0)
	w.main._process(0.0)
	_take(w, "_hide")
	_click(w, at)
	t.eq(_count(w), 1, "hiding a hidden cell changes nothing")
	_take(w, "_reveal")
	_click(w, at + Vector2(200, 0))
	t.eq([_count(w), p._cells.has(Vector2(0, 0))], [1, false], "new marks: the old ones are gone")
	w.close()


func test_another_size_forgets(t):
	var w = _open()
	var p = w.main._player
	_press(w, p._others.all)
	w.global.map_width = 1200
	w.main._process(0.0)
	t.ok(_count(w) > 0, "not while the map is still being opened")
	w.resize(1200, 768)
	t.eq(_count(w), 0, "forgotten")
	t.ok("size changed" in p._note.text, "says so: " + p._note.text)
	w.resize(1024, 768)
	t.eq(_count(w), 0, "also back in the old size: the map may have moved")
	w.close()


func test_another_size_forgets_after_another_grid_too(t):
	_clear()
	var w = _open(true, MAP)
	_press(w, w.main._player._others.all)
	w.global.canvas.grid_tool.size = 90
	w.main._process(0.0)
	w.save(MAP)
	w.open(MAP)
	w.global.canvas.grid_tool.size = 90
	w.main._process(0.0)
	t.ok(_count(w) > 0, "kept for the old grid")
	w.resize(1200, 768)
	t.eq([_count(w), w.global.is_modified], [0, true], "forgotten, and to be saved so")
	w.save(MAP)
	w.resize(1024, 768)
	w.open(MAP)
	t.eq(_count(w), 0, "for good")
	w.close()
	_clear()


func test_odd_sizes(t):
	var w = _open()
	w.resize(1025, 769)
	w.global.canvas.grid_tool.half_width = 512.0
	w.global.canvas.grid_tool.half_height = 384.0
	w.main._process(0.0)
	_press(w, w.main._player._others.all)
	w.main._process(0.0)
	t.ok(_count(w) > 0, "a pixel is no other size")
	_start_export(w)
	t.eq(w.main._player._fog._strips.size(), 0, "nor for the cover")
	w.close()


func test_no_grid_or_too_many(t):
	var w = _open()
	var p = w.main._player
	w.global.canvas.grid_tool.pattern = 0
	w.main._process(0.0)
	t.ok("no grid" in p._note.text, "says so")
	t.ok(p._others.export.disabled and p._reveal.disabled, "nothing to press")
	p._on_export()
	t.eq(p._stage, Player.IDLE, "no export")
	w.global.canvas.grid_tool.pattern = 2
	w.global.canvas.grid_tool.size = 5
	w.main._process(0.0)
	t.ok("Too many" in p._note.text, "says so")
	p._on_export()
	t.eq([p._stage, p._others.export.disabled], [Player.IDLE, true], "no export")
	w.close()


func _start_export(w):
	_press(w, w.main._player._others.export)


# The frames the cover needs on screen: none pass in here.
func _frames(w):
	w.main._player._since -= 100
	w.main._process(0.0)


func _call_off(w):
	_frames(w)
	w.global.editor.export_options_dialog.hide()
	_frames(w)
	_touch(w)


func _touch(w):
	w.main._player._input(InputEventMouseMotion.new())
	w.main._process(0.0)


func test_the_export(t):
	for pattern in [1, 2, 3]:
		var w = _open()
		var p = w.main._player
		w.global.canvas.grid_tool.pattern = pattern
		w.main._process(0.0)
		_take(w, "_reveal")
		var sig = _sig(w)
		var known = Cells.middle(sig, 0, 1)
		_click(w, known)
		var window = w.global.editor.export_options_dialog
		_start_export(w)
		t.eq([p._hand, p._fog.visible, window.visible], [Player.NOTHING, true, false], "covered first")
		w.main._process(0.0)
		t.eq(window.visible, false, "and waits until that is on screen")
		p._since -= 2
		w.main._process(0.0)
		t.eq(window.visible, false, "for some frames")
		t.ok(p._note.text.begins_with("Exporting"), "says so")
		_frames(w)
		t.eq(window.visible, true, "then the window")
		t.eq(window.window_title, "Export Options: player map", "it says which")
		_frames(w)
		_touch(w)
		t.eq(p._fog.visible, true, "covered as long as it is open")
		var wrong = 0
		for x in range(0, 1025, 16):
			for y in range(0, 769, 16):
				var at = Vector2(x, y)
				var away = known - at
				var inside = away.length() < 62
				var beyond = away.length() > 92
				if inside and _covered(p._fog, at) or beyond and not _covered(p._fog, at):
					wrong += 1
		t.eq(wrong, 0, "all is covered but that cell")
		for strip in p._fog._strips.values():
			t.eq(strip.color.a, 1.0, "fully")
		window.hide()
		w.global.is_exporting = true
		w.main._process(0.0)
		_frames(w)
		t.eq(p._fog.visible, true, "as long as it takes")
		w.global.is_exporting = false
		w.main._process(0.0)
		t.eq([p._fog.visible, p._fog._strips.size(), p._stage], [false, 0, Player.IDLE], "and gone")
		t.ok("is over" in p._note.text, "says so")
		window.popup_centered()
		t.eq(window.window_title, "Export Options: full map", "Wonderdraft's own button: the full map")
		w.global.is_exporting = true
		w.main._process(0.0)
		t.eq(p._fog.visible, false, "without a cover")
		w.close()


func test_called_off(t):
	var w = _open()
	var p = w.main._player
	var window = w.global.editor.export_options_dialog
	_start_export(w)
	_frames(w)
	window.hide()
	_touch(w)
	t.eq(p._fog.visible, true, "the click that closed the window doesn't count")
	_frames(w)
	_frames(w)
	t.eq(p._fog.visible, true, "the system's own window may be open")
	_touch(w)
	t.eq([p._stage, p._fog.visible], [Player.PENDING, false], "the mouse moved on the map: called off")
	_start_export(w)
	_frames(w)
	window.hide()
	w.global.editor.export_dialog.show()
	_frames(w)
	_touch(w)
	t.eq(p._fog.visible, true, "not while the file's name is asked for")
	w.global.editor.export_dialog.hide()
	_frames(w)
	_touch(w)
	var other = FileDialog.new()
	w.global.editor.add_child(other)
	_start_export(w)
	_frames(w)
	window.hide()
	other.show()
	_frames(w)
	_touch(w)
	t.eq(p._fog.visible, true, "nor in another mod's window")
	window.popup_centered()
	t.eq([p._fog.visible, window.window_title], [false, "Export Options: full map"], "the full export asked for instead")
	w.close()


# The system's window for the file's name may take any time.
func test_an_export_that_starts_late(t):
	var w = _open()
	var p = w.main._player
	_start_export(w)
	_call_off(w)
	t.eq(p._fog.visible, false, "seemed called off")
	w.global.is_exporting = true
	w.main._process(0.0)
	t.eq([p._fog.visible, _covered(p._fog, Vector2(500, 300))], [true, true], "still a player map")
	w.global.is_exporting = false
	w.main._process(0.0)
	t.eq([p._fog.visible, p._stage], [false, Player.IDLE], "over")
	w.global.is_exporting = true
	w.main._process(0.0)
	t.eq(p._fog.visible, false, "only that one")
	w.global.is_exporting = false
	w.main._process(0.0)
	_start_export(w)
	_call_off(w)
	w.global.editor.export_options_dialog.popup_centered()
	w.global.is_exporting = true
	w.main._process(0.0)
	t.eq(p._fog.visible, false, "nor when the full map was asked for since")
	w.close()


func test_the_window_opened_again_during_the_export(t):
	var w = _open()
	var p = w.main._player
	var window = w.global.editor.export_options_dialog
	_start_export(w)
	_frames(w)
	window.hide()
	w.global.is_exporting = true
	window.popup_centered()  # before the export was noticed
	w.main._process(0.0)
	t.eq(_covered(p._fog, Vector2(500, 300)), true, "still covered")
	window.popup_centered()
	w.main._process(0.0)
	t.eq([p._fog.visible, _covered(p._fog, Vector2(500, 300))], [true, true], "and again")
	w.global.is_exporting = false
	w.main._process(0.0)
	t.eq(window.window_title, "Export Options: player map", "it still says so")
	t.eq(p._fog.visible, true, "so what it exports next is one")
	window.hide()
	w.global.is_exporting = true
	w.main._process(0.0)
	t.eq(p._fog.visible, true, "as here")
	w.global.is_exporting = false
	w.main._process(0.0)
	t.eq([p._stage, p._fog.visible], [Player.IDLE, false], "over")
	window.popup_centered()
	t.eq(window.window_title, "Export Options: full map", "and the next is the full map")
	w.close()


func test_marking_waits_for_an_export(t):
	var w = _open()
	var p = w.main._player
	_toggle(p._reveal, true)
	_click(w, Vector2(300, 300))
	t.eq(_count(w), 1, "marked")
	w.global.is_exporting = true
	_click(w, Vector2(700, 500))
	t.eq(_count(w), 1, "not during an export")
	w.global.is_exporting = false
	_click(w, Vector2(700, 500))
	t.eq(_count(w), 2, "after it")
	w.close()


func test_the_count_keeps_up(t):
	for pattern in [1, 2, 3]:
		var w = _open()
		w.global.canvas.grid_tool.pattern = pattern
		w.main._process(0.0)
		var p = w.main._player
		_toggle(p._reveal, true)
		p._mark(Vector2(0, 0), Vector2(1024, 768))
		_toggle(p._hide, true)
		p._mark(Vector2(300, 0), Vector2(300, 768))
		var told = [p._known, p._all]
		p._count()
		t.eq(told, [p._known, p._all], "as counted anew")
		t.ok(p._known > 0 and p._note.text.begins_with("%d of %d " % told), "and told")
		w.close()


func test_the_count_in_another_grid(t):
	var w = _open()
	w.main._process(0.0)
	var before = w.main._player._note.text
	w.global.canvas.grid_tool.size = 64
	w.global.canvas.grid_tool.hex_size = 32
	w.main._process(0.0)
	t.ok(w.main._player._note.text.begins_with("0 of ") and w.main._player._note.text != before, "counted anew: " + w.main._player._note.text)
	w.close()


func test_kinds_that_were_off_stay_off(t):
	var w = _open()
	var type = w.global.editor.export_options_dialog.get_node("VBoxContainer/Type_OptionButton")
	type.set_item_disabled(3, true)
	_start_export(w)
	_call_off(w)
	t.eq([type.is_item_disabled(2), type.is_item_disabled(3)], [false, true], "as before")
	w.close()


# Godot leaves out what has more points than it takes, and all after a gap.
func test_long_lines_are_covered_whole(t):
	var fog = Fog.new()
	var alongs = range(-700, 800)
	var sig = [Cells.FLAT_HEX, 10.0, Vector2(0, 0), Vector2(100, 15000)]
	fog.cover_line(sig, 0, alongs, Color(0, 0, 0), 1.0)
	var points = 0
	var corners = 0
	for part in fog._strips[0].parts:
		t.ok(part[1].size() <= 4096, "not too many at once: %d" % part[1].size())
		points += part[1].size()
		corners += part[0].size()
	t.eq([points, corners], [1500 * 6, 1500 * 12], "all of them")
	t.eq([fog.z_index, fog.z_as_relative], [4096, false], "over everything")
	for along in [-700, -35, 0, 666, 799]:
		t.eq(_covered(fog, Cells.middle(sig, 0, along)), true, "one of them")
	fog.free()


func test_the_cover_is_the_last_thing_on_the_map(t):
	var w = _open()
	w.global.canvas.add_child(Node2D.new())  # another mod's
	_start_export(w)
	var children = w.global.canvas.get_children()
	t.eq(children[children.size() - 1], w.main._player._fog, "so over all others as high")
	w.close()


func test_only_kinds_that_can_be_covered(t):
	var w = _open()
	var window = w.global.editor.export_options_dialog
	window.type.add_item("Universal VTT")
	window.type.set_item_metadata(4, -1)
	window.type.add_item("Something else")
	window.type.set_item_metadata(5, -1)
	window.type.select(3)
	window.picked = []
	_start_export(w)
	w.global.is_saving = true
	_frames(w)
	t.eq(window.visible, false, "not during a backup")
	w.global.is_saving = false
	_frames(w)
	var off = []
	for i in range(6):
		off.append(window.type.is_item_disabled(i))
	t.eq(off, [false, false, true, true, false, true], "not by layers, nor the land's heights")
	t.eq([window.type.selected, window.picked], [0, [0]], "nor from last time, and the window knows")
	window.hide()
	_frames(w)
	_touch(w)
	t.eq(window.type.selected, 0, "an export may still come")
	window.popup_centered()
	t.eq([window.type.selected, window.picked], [3, [0, 3]], "for the full map it is as before")
	window.hide()
	for i in range(6):
		t.eq(window.type.is_item_disabled(i), false, "all back")
	w.close()


func test_a_kind_picked_since_stays(t):
	var w = _open()
	var window = w.global.editor.export_options_dialog
	window.type.select(2)
	_start_export(w)
	_frames(w)
	window.type.select(1)
	window.hide()
	_frames(w)
	_touch(w)
	window.popup_centered()
	t.eq(window.type.selected, 1, "not the one from before")
	window.hide()
	_start_export(w)
	window.picked = []
	_frames(w)
	t.eq([window.type.selected, window.picked], [1, []], "one that can be covered stays")
	w.close()


func test_a_hidden_window_is_told(t):
	var w = _open()
	var p = w.main._player
	for hidden in [true, false]:
		_start_export(w)
		_frames(w)
		w.global.editor.export_options_dialog.hide()
		w.global.is_exporting = true
		w.main._process(0.0)
		p._unseen = p._unseen or hidden
		w.main._process(0.0)
		w.global.is_exporting = false
		w.main._process(0.0)
		t.eq(p._note.text.find("Don't share") > 0, hidden, "says so: " + p._note.text)
		t.eq(p._note.text.find("is over") > 0, not hidden, "or that all is well")
	_toggle(p._reveal, true)
	_click(w, Vector2(300, 300))
	_toggle(p._reveal, false)
	w.global.canvas.grid_tool.size = 64
	w.global.canvas.grid_tool.hex_size = 37
	w.main._process(0.0)
	w.global.is_saving = true
	_start_export(w)
	t.ok(p._note.text.find("busy") > 0, "also with cells of another grid: " + p._note.text)
	w.global.is_saving = false
	w.close()


# Cut out and enlarged in one go, a map can end in the size it had.
func test_another_size_and_back_at_once(t):
	var w = _open()
	_press(w, w.main._player._others.all)
	t.ok(_count(w) > 0, "explored")
	w.global.canvas.rect_size = Vector2(512, 384)
	w.global.canvas.rect_size = Vector2(1024, 768)
	w.main._process(0.0)
	t.eq([_count(w), w.global.is_modified], [0, true], "forgotten")
	t.ok(w.main._player._note.text.find("size changed") > 0, "says so: " + w.main._player._note.text)
	_press(w, w.main._player._others.all)
	w.main._process(0.0)
	t.ok(_count(w) > 0, "new ones stay")
	w.close()


# The map comes in its size first, and the grid a little later.
func test_another_size_while_the_mod_was_off(t):
	_clear()
	var w = _open(true, MAP)
	_press(w, w.main._player._others.all)
	w.save(MAP)
	w.global.map_width = 1200
	w.global.canvas.free()
	w.global.canvas = World.FakeCanvas.new()
	w.global.add_child(w.global.canvas)
	w.global.canvas.rect_size = Vector2(1200, 768)
	var pattern = w.global.canvas.grid_tool.pattern
	w.global.canvas.grid_tool.pattern = 0
	w.main._process(0.0)
	t.eq(_count(w), 0, "forgotten")
	w.global.canvas.grid_tool.pattern = pattern
	w.global.canvas.grid_tool.half_width = 600.0
	w.main._process(0.0)
	t.ok(w.main._player._note.text.find("size changed") > 0, "and still says why: " + w.main._player._note.text)
	w.close()
	_clear()


# A covered cell covers the line around it too, and hardly more.
func test_the_edge_is_covered(t):
	for pattern in [1, 2, 3]:
		var w = _open()
		var p = w.main._player
		w.global.canvas.grid_tool.pattern = pattern
		w.main._process(0.0)
		_toggle(p._reveal, true)
		_click(w, Vector2(500, 380))
		_toggle(p._reveal, false)
		_start_export(w)
		var cell = p._cells.keys()[0]
		var middle = Cells.middle(_sig(w), cell.x, cell.y)
		var outline = Cells.outline(_sig(w), 0.0)
		for i in range(outline.size()):
			var side = (outline[i] + outline[(i + 1) % outline.size()]) / 2
			t.eq(_covered(p._fog, middle + side - side.normalized() * 0.5), true, "its edge")
			t.eq(_covered(p._fog, middle + side - side.normalized() * 2), false, "not the cell")
		w.close()


# With thousands of cells the panel waits until the grid rests. The cover doesn't.
func test_many_cells(t):
	var w = _open()
	var p = w.main._player
	w.global.canvas.grid_tool.pattern = 1
	w.global.canvas.grid_tool.size = 16
	w.main._process(0.0)
	t.eq(p._lines, null, "not counted yet")
	_start_export(w)
	for at in [Vector2(1, 1), Vector2(1023, 767), Vector2(500, 300), Vector2(1, 767)]:
		t.eq(_covered(p._fog, at), true, "covered at once")
	w.close()


func test_a_change_while_the_window_is_open(t):
	var w = _open()
	var p = w.main._player
	_press(w, p._others.all)
	_start_export(w)
	_frames(w)
	t.eq(p._fog._strips.size(), 0, "all explored")
	w.global.map_width = 1100
	w.main._process(0.0)
	t.eq(_covered(p._fog, Vector2(1090, 300)), true, "the map is larger than its grid says: covered")
	w.global.map_width = 1024
	w.global.canvas.grid_tool.size = 77
	w.main._process(0.0)
	t.eq(_covered(p._fog, Vector2(500, 300)), true, "undone from the keyboard: covered")
	w.global.canvas.grid_tool.pattern = 0
	w.main._process(0.0)
	for at in [Vector2(0, 0), Vector2(1024, 0), Vector2(1024, 768), Vector2(500, 300)]:
		t.eq(_covered(p._fog, at), true, "no grid left: all covered")
	w.close()


func test_busy(t):
	var w = _open()
	w.global.is_saving = true
	_start_export(w)
	t.eq(w.main._player._stage, Player.IDLE, "not now")
	t.ok("busy" in w.main._player._note.text, "says so")
	w.close()


func test_another_map_during_an_export(t):
	var w = _open()
	_start_export(w)
	_frames(w)
	w.open(null)
	var p = w.main._player
	t.eq([p._stage, p._fog.visible, p._others.export.disabled], [Player.IDLE, false, true], "over")
	_switch(w, true)
	_start_export(w)
	_frames(w)
	t.eq(p._fog.visible, true, "and works on the new one")
	w.close()


func test_a_click_elsewhere_takes_the_keyboard(t):
	var w = _open()
	var toggle = w.main._player._switch
	toggle.grab_focus()
	var e = InputEventMouseButton.new()
	e.button_index = BUTTON_LEFT
	e.pressed = true
	e.position = Vector2(9000, 9000)
	w.main._input(e)
	t.eq(toggle.has_focus(), false, "so the space bar doesn't switch it")
	t.eq(w.main._player._reveal.focus_mode, Control.FOCUS_NONE, "never on these")
	w.close()
