extends Reference
# Tests for hex-crawl/main.gd against stand-ins for Wonderdraft's objects.

const Main = preload("res://hex-crawl/main.gd")
const Store = preload("res://hex-crawl/store.gd")
const FakeTool = preload("res://tests/fake_tool.gd")

const MAP = "user://test-map.wonderdraft_map"
const OTHER = "user://test-other.wonderdraft_map"


class FakeCanvas:
	extends Node
	var grid = Node2D.new()
	var grid_tool = FakeTool.new()

	func _init():
		add_child(grid)
		grid_tool.grid = Node2D.new()
		grid.add_child(grid_tool.grid)


class FakeEditor:
	extends Label
	var loading_bar = Control.new()

	func _init():
		loading_bar.hide()
		add_child(loading_bar)


class FakeGlobal:
	extends Node
	var canvas = null
	var editor = null
	var map_file_path = null
	var is_saving = false
	var is_modified = false
	var is_backup_queued = false

	func set_modified():
		is_modified = true


class World:
	extends Reference
	var cartouche
	var panel
	var global
	var main

	func _init(data_dir = ""):
		var root = Engine.get_main_loop().get_root()
		cartouche = root.get_node("Cartouche")
		panel = cartouche.Panel.new()
		cartouche.panel = panel
		root.add_child(panel)
		global = FakeGlobal.new()
		global.name = "global"
		global.editor = FakeEditor.new()
		global.add_child(global.editor)
		root.add_child(global)
		main = Main.new()
		main._cartouche_init({"data_dir": data_dir})
		root.add_child(main)

	func open(path):
		if global.canvas != null:
			global.canvas.free()
		global.canvas = FakeCanvas.new()
		global.add_child(global.canvas)
		global.map_file_path = path
		global.is_modified = false
		main._process(0.0)

	func set(key, value):
		var c = main._controls[key]
		if c is OptionButton:
			c.select(value)
			c.emit_signal("item_selected", value)
		elif c is ColorPickerButton:
			c.color = value
			c.emit_signal("color_changed", value)
		elif c is Range:
			c.value = value
		else:
			c.pressed = value
			c.emit_signal("toggled", value)  # as a click does
		main._process(0.0)

	# How a save of the user's own looks to the mod: the path and the flags, for a while.
	func save(path):
		global.is_saving = true
		global.map_file_path = path
		global.is_modified = false
		main._process(0.0)
		global.is_saving = false
		main._process(0.0)

	func drawn():
		var n = 0
		for chunk in main._overlay.chunks():
			n += chunk.texts.size()
		return n

	func close():
		main.free()
		global.free()
		cartouche.panel = null
		panel.free()


func _clear():
	var d = Directory.new()
	for p in [Store.path_for(MAP), Store.path_for(OTHER), "user://last-used.json"]:
		if d.file_exists(p):
			d.remove(p)


func test_off_until_asked(t):
	_clear()
	var w = World.new()
	w.open(null)
	t.eq(w.drawn(), 0, "no numbers")
	t.eq(w.global.is_modified, false, "the map isn't touched")
	t.eq(w.main._status.text, "", "nothing to say")
	t.ok(w.main._controls.style.disabled and not w.main._controls.size.editable, "nothing else to use")
	t.ok(not w.main._controls.show.disabled, "but the switch")
	w.set("show", true)
	t.ok(w.drawn() > 50, "numbers")
	t.eq(w.global.is_modified, true, "the map has something to save")
	t.eq(w.main._status.text, "%d hexes numbered." % w.drawn(), "says so")
	t.ok(not w.main._controls.style.disabled and w.main._controls.size.editable, "the rest is in use")
	w.set("show", false)
	t.eq(w.drawn(), 0, "gone again")
	w.close()


func test_every_control_counts(t):
	_clear()
	var w = World.new()
	w.open(null)
	w.set("show", true)
	var tries = {"style": 1, "corner": 2, "first_column": 7, "first_row": 8, "place": 1, "size": 31,
			"color": Color(1, 0, 0, 0.5), "outline": false}
	for key in tries:
		var before = w.main.settings[key]
		w.set(key, tries[key])
		t.ok(w.main.settings[key] != before, key)
	t.eq(w.main.settings.color.substr(2, 6), "ff0000", "the color")
	t.eq(w.main._labels.size.text, "Size: 31% of a cell", "the size in words")
	var texts = []
	for chunk in w.main._overlay.chunks():
		for item in chunk.texts:
			texts.append(item[1])
	t.ok(texts.has("07.08"), "they reach the numbers")
	var look = w.main._overlay.chunks()[0].look
	t.ok(look.color.r == 1 and look.color.g == 0, "with its color")
	t.ok(w.main._controls.first_row.editable, "the row is in use")
	w.set("style", 3)
	t.ok(not w.main._controls.first_row.editable, "not when counting")
	t.eq(w.main._labels.first_column.text, "First number", "one first number then")
	w.close()


func test_follows_the_grid(t):
	_clear()
	var w = World.new()
	w.open(null)
	w.set("show", true)
	var g = w.global.canvas.grid_tool
	var n = w.drawn()
	var kept = w.main._overlay.chunks()[0]
	w.main._process(0.0)
	t.ok(w.main._overlay.chunks()[0] == kept, "nothing drawn again without a change")
	g.size = 64
	w.main._process(0.0)
	t.ok(w.drawn() > n * 3, "a smaller grid")
	g.size = 128
	g.half_width = 1024.0
	w.main._process(0.0)
	t.ok(w.drawn() > n * 1.8, "a larger map")
	kept = w.main._overlay.chunks()[0].get_instance_id()
	g.grid.position = Vector2(10, 0)
	w.main._process(0.0)
	t.ok(w.main._overlay.chunks()[0].get_instance_id() != kept, "a moved grid")
	g.pattern = 1
	w.main._process(0.0)
	t.eq(w.main._status.text, "%d squares numbered." % w.drawn(), "squares")
	g.pattern = 0
	w.main._process(0.0)
	t.eq(w.drawn(), 0, "no grid")
	t.ok(w.main._status.text.begins_with("This map has no grid"), "says why")
	g.pattern = 2
	g.size = 2
	w.main._process(0.0)
	t.eq(w.drawn(), 0, "far too many")
	t.ok(w.main._status.text.begins_with("Too many"), "says so")
	w.close()


func test_saved_beside_the_map(t):
	_clear()
	var w = World.new()
	w.open(null)
	w.save(MAP)
	t.eq(Store.read(Store.path_for(MAP)).found, false, "no file for a map without numbers")
	w.set("show", true)
	w.set("size", 30)
	t.eq(Store.read(Store.path_for(MAP)).found, false, "not before the map is saved")
	w.global.is_modified = false  # as after undoing the last change
	w.main._process(0.0)
	t.eq(Store.read(Store.path_for(MAP)).found, false, "nor while nothing is being saved")
	w.global.is_modified = true
	w.global.is_saving = true  # a backup: the map is still changed
	w.main._process(0.0)
	t.eq(Store.read(Store.path_for(MAP)).found, false, "nor by a backup")
	w.global.is_saving = false
	w.save(MAP)
	t.eq(Store.read(Store.path_for(MAP)).data.numbers.show, true, "with it")
	w.save(OTHER)
	t.eq(Store.read(Store.path_for(OTHER)).data.numbers.show, true, "a copy gets its own")
	w.open(null)
	t.eq(w.drawn(), 0, "a new map has none")
	t.eq(w.main._status.text, "", "nothing said about the last one")
	t.eq(w.main._controls.show.pressed, false, "the switch says so")
	w.open(MAP)
	t.ok(w.drawn() > 0, "back with the map")
	t.ok(w.main._overlay.get_parent() == w.global.canvas.grid, "in the grid's layer")
	t.eq(w.main._controls.size.value, 30.0, "as it was")
	t.eq(w.global.is_modified, false, "opening changes nothing")
	w.set("show", false)
	w.save(MAP)
	t.eq(Store.read(Store.path_for(MAP)).data.numbers.show, false, "switched off is kept too")
	w.close()
	_clear()


func test_another_map_is_loading(t):
	_clear()
	var w = World.new()
	w.open(MAP)
	w.set("show", true)
	w.global.map_file_path = OTHER
	w.global.is_modified = false
	w.global.is_saving = true
	w.global.editor.loading_bar.show()
	w.main._process(0.0)
	t.eq(Store.read(Store.path_for(OTHER)).found, false, "its file is left alone")
	w.close()
	_clear()


func test_a_broken_file(t):
	_clear()
	var f = File.new()
	f.open(Store.path_for(MAP), File.WRITE)
	f.store_string("oops")
	f.close()
	var w = World.new()
	w.open(MAP)
	t.eq(w.drawn(), 0, "no numbers")
	t.ok(w.main._status.text.begins_with("Can't read test-map"), "says so")
	w.save(MAP)
	t.eq(Store.read(Store.path_for(MAP)).broken, true, "left alone")
	w.close()
	_clear()


func test_last_used(t):
	_clear()
	var w = World.new("user://")
	w.open(null)
	w.set("show", true)
	w.set("size", 35)
	w.set("first_column", 9)
	w.close()  # as Wonderdraft closes
	w = World.new("user://")
	w.open(null)
	t.eq(w.main.settings.size, 35, "the look is kept")
	t.eq(w.main.settings.show, false, "but no numbers")
	t.eq(w.main.settings.first_column, 1, "and the first ones are the map's own")
	w.main._keep_at = 1
	w.main.settings.size = 22
	w.main._process(0.0)
	t.eq(int(Store.read("user://last-used.json").data.numbers.size), 22, "also after a rest")
	t.eq(w.main._keep_at, 0, "once")
	w.close()
	_clear()


func test_stays_off_without_wonderdraft(t):
	var main = Main.new()
	Engine.get_main_loop().get_root().add_child(main)
	t.ok(not main.is_processing(), "no frames")
	main._cartouche_init({"data_dir": ""})
	t.eq(main._status, null, "no panel is fine")
	main.free()


func test_not_ready_yet(t):
	_clear()
	var w = World.new()
	w.main._process(0.0)
	w.global.canvas = Node.new()
	w.global.add_child(w.global.canvas)
	w.main._process(0.0)
	t.eq(w.main._canvas_id, 0, "waits for the grid's layer")
	w.close()


# Made at once, thousands of numbers would hold up every step of a slider.
func test_many_wait_for_a_moment_of_rest(t):
	_clear()
	var w = World.new()
	w.open(null)
	w.global.canvas.grid_tool.size = 16
	w.main._process(0.0)
	w.set("show", true)
	t.eq(w.drawn(), 0, "not yet")
	t.ok(w.main._changed, "but not forgotten")
	w.main._due = 0
	w.set("size", 30)
	t.eq(w.drawn(), 0, "each change starts the wait again")
	w.main._due = 0
	w.main._process(0.0)
	t.ok(w.drawn() > 2000, "then all")
	w.set("show", false)
	t.eq(w.drawn(), 0, "off at once")
	w.close()


# The path is the other map's, though this one is still open.
func test_another_map_failed_to_open(t):
	_clear()
	Store.write(Store.path_for(OTHER), {}, Store.clean({"size": 38}))
	var w = World.new()
	w.open(MAP)
	w.set("show", true)
	w.save(MAP)
	w.global.map_file_path = OTHER
	w.main._process(0.0)
	w.global.is_backup_queued = true
	w.main._process(0.0)
	w.global.is_saving = true
	w.main._process(0.0)
	w.global.is_backup_queued = false  # over before the save is
	w.main._process(0.0)
	w.global.is_saving = false
	w.main._process(0.0)
	t.eq(int(Store.read(Store.path_for(OTHER)).data.numbers.size), 38, "a backup leaves its settings alone")
	w.save(OTHER)
	t.eq(int(Store.read(Store.path_for(OTHER)).data.numbers.size), 20, "saved over by the user, they go with it")
	w.close()
	_clear()


func test_saves_once_and_only_what_changed(t):
	_clear()
	var w = World.new()
	w.open(MAP)
	w.set("show", true)
	w.save(MAP)
	Directory.new().remove(Store.path_for(MAP))
	w.save(MAP)
	t.eq(Store.read(Store.path_for(MAP)).found, false, "nothing changed, nothing written")
	w.close()
	_clear()


func test_tries_again_after_a_failed_write(t):
	_clear()
	var w = World.new()
	w.open(MAP)
	w.set("show", true)
	var said = w.main._status.text
	var d = Directory.new()
	var blocked = Store.path_for(MAP) + ".tmp"
	d.make_dir(blocked)  # a folder where the file must go
	w.save(MAP)
	t.eq(Store.read(Store.path_for(MAP)).found, false, "not written")
	t.ok(w.main._status.text.begins_with("Couldn't save"), "says so")
	d.remove(blocked)
	w.save(MAP)
	t.eq(Store.read(Store.path_for(MAP)).found, true, "with the next save")
	t.eq(w.main._status.text, said, "all is well again")
	w.close()
	_clear()


func test_says_so_when_the_next_map_has_no_grid(t):
	_clear()
	Store.write(Store.path_for(MAP), {}, Store.clean({"show": true}))
	var w = World.new()
	w.open(null)
	w.global.canvas.free()
	w.global.canvas = FakeCanvas.new()
	w.global.canvas.grid_tool.pattern = 0
	w.global.add_child(w.global.canvas)
	w.global.map_file_path = MAP
	w.main._process(0.0)
	t.ok(w.main._status.text.begins_with("This map has no grid"), "no grid")
	w.close()
	_clear()


func _click(main, at):
	for down in [true, false]:
		var e = InputEventMouseButton.new()
		e.button_index = BUTTON_LEFT
		e.pressed = down
		e.position = at
		main._input(e)


func test_a_number_counts_as_it_is_typed(t):
	_clear()
	var w = World.new()
	w.open(MAP)
	w.set("show", true)
	w.global.is_modified = false
	var box = w.main._controls.first_row.get_line_edit()
	box.grab_focus()
	for text in ["", "4", "40"]:
		box.text = text
		box.caret_position = text.length()
		t.eq(box.text, text, "'%s' stays as typed" % text)
	t.eq(w.main.settings.first_row, 40, "in use")
	t.eq(w.global.is_modified, true, "something to save")
	w.main._process(0.0)
	t.eq(_texts(w).has("0140"), true, "on the map")
	w.save(MAP)
	t.eq(int(Store.read(Store.path_for(MAP)).data.numbers.first_row), 40, "saved while still in the box")
	w.main._controls.first_row.value += 1  # as an arrow does
	t.eq([w.main.settings.first_row, box.text], [41, "41"], "the arrows go on from it")
	box.text = "x"
	t.eq(w.main.settings.first_row, 41, "and other text goes back to theirs")
	w.main._on_typed("99999", "first_row")
	t.eq(w.main.settings.first_row, 41, "nothing over the highest")
	w.close()
	_clear()


func test_the_cursor_stays(t):
	_clear()
	var w = World.new()
	w.open(null)
	w.set("show", true)
	var box = w.main._controls.first_column.get_line_edit()
	box.grab_focus()
	box.text = "23"
	box.caret_position = 0
	var e = InputEventKey.new()
	e.scancode = KEY_1
	e.unicode = 49
	e.pressed = true
	Engine.get_main_loop().get_root().input(e)
	t.eq([box.text, box.caret_position], ["123", 1], "after the new digit")
	box.text = "007"
	t.eq([box.text, w.main.settings.first_column], ["007", 7], "not tidied up yet")
	box.release_focus()
	t.eq(box.text, "7", "then it is")
	box.text = "123"
	box.caret_position = 2
	box.grab_focus()
	t.eq(box.caret_position, 2, "entering the box leaves the cursor")
	box.text = "7"
	w.global.is_modified = false
	box.text = "07"
	t.eq(w.global.is_modified, false, "the same number is no change")
	t.eq(box.max_length, 4, "no longer than the highest number")
	# Godot's own answers come a frame later and would turn other text into 0.
	for what in ["text_entered", "focus_exited"]:
		for to in box.get_signal_connection_list(what):
			t.ok(to.target == w.main, what + " is ours alone")
	w.close()


func test_other_text_brings_the_number_back(t):
	_clear()
	var w = World.new()
	w.open(null)
	w.set("show", true)
	w.set("first_row", 12)
	var box = w.main._controls.first_row.get_line_edit()
	for text in ["seat", "", "-5", "1.5e", "2.7"]:
		for how in ["return", "elsewhere"]:
			box.grab_focus()
			box.text = "1"  # one of two digits deleted
			box.text = text
			t.eq(w.main.settings.first_row, 12, "'%s' isn't used" % text)
			if how == "return":
				box.emit_signal("text_entered", text)
			else:
				_click(w.main, Vector2(9000, 9000))
			t.eq([box.has_focus(), box.text, w.main._controls.first_row.value, w.main.settings.first_row],
					[false, "12", 12.0, 12], "'%s', then %s" % [text, how])
	w.close()


func test_a_click_elsewhere_takes_the_keyboard(t):
	_clear()
	var w = World.new()
	w.open(null)
	w.set("show", true)
	for key in ["show", "style", "first_column", "first_row", "size", "color", "outline"]:
		var c = w.main._controls[key]
		if c is SpinBox:
			c = c.get_line_edit()
		c.rect_size = Vector2(100, 20)
		c.grab_focus()
		_click(w.main, c.get_global_rect().position + Vector2(5, 5))
		t.ok(c.has_focus(), key + " keeps it for a click on itself")
		var e = InputEventMouseMotion.new()
		e.position = Vector2(9000, 9000)
		w.main._input(e)
		t.ok(c.has_focus(), key + " keeps it while the mouse moves")
		_click(w.main, Vector2(9000, 9000))
		t.ok(not c.has_focus(), key + " lets go")
	var box = w.main._controls.first_row.get_line_edit()
	box.grab_focus()
	var menu = box.get_menu()
	menu.rect_global_position = Vector2(500, 500)
	menu.show()
	_click(w.main, Vector2(505, 505))
	t.ok(box.has_focus(), "but not for a click in the box's own menu")
	menu.hide()
	var up = InputEventMouseButton.new()
	up.button_index = BUTTON_LEFT
	up.position = Vector2(9000, 9000)
	w.main._input(up)
	t.ok(box.has_focus(), "nor when a drag ends elsewhere")
	var other = LineEdit.new()
	w.global.add_child(other)
	other.grab_focus()
	_click(w.main, Vector2(9000, 9000))
	t.ok(other.has_focus(), "only the panel's own")
	w.close()


func test_another_map_while_typing(t):
	_clear()
	Store.write(Store.path_for(OTHER), {}, Store.clean({"show": true, "first_row": 1}))
	var w = World.new()
	w.open(MAP)
	w.set("show", true)
	var box = w.main._controls.first_row.get_line_edit()
	box.grab_focus()
	box.text = "seat"
	w.open(OTHER)
	t.eq([box.text, w.main.settings.first_row], ["1", 1], "shows the new map's number")
	box.release_focus()
	t.eq(w.main.settings.first_row, 1, "and keeps it")
	t.eq(w.global.is_modified, false, "nothing changed on it")
	box.grab_focus()
	box.text = "30"
	w.panel.get_parent().remove_child(w.panel)  # as when Wonderdraft builds a new editor
	Engine.get_main_loop().get_root().add_child(w.panel)
	t.eq([box.text, w.main.settings.first_row], ["30", 30], "a panel put back shows what is in use")
	box.grab_focus()
	box.text = "40"
	w.panel.hide()  # takes the keyboard without a word
	w.panel.show()
	box.grab_focus()
	box.text = "x"
	t.eq(w.main.settings.first_row, 40, "and other text goes back to that")
	w.close()
	_clear()


func _texts(w):
	var out = []
	for chunk in w.main._overlay.chunks():
		for item in chunk.texts:
			out.append(item[1])
	return out
