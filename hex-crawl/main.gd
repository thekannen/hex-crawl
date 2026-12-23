extends Node
# Hex Crawl: numbers the hexes or squares of the map's grid, and exports player maps
# that hide the ones not explored yet (player.gd).
#
# All is drawn over the map, not added to it. The settings belong to a map
# and are kept in a small file beside it, written when Wonderdraft saves the map.

const Cells = preload("cells.gd")
const Numbering = preload("numbering.gd")
const Overlay = preload("overlay.gd")
const Player = preload("player.gd")
const Store = preload("store.gd")

const HEADER = Color(0.93, 0.76, 0.45)
const LAST_USED = "last-used.json"
const CHOICES = ["style", "corner", "place"]  # settings with a dropdown
const NUMBERS = ["first_column", "first_row"]  # and with a box to type in
const REST_MS = 1000  # how long a setting must rest before it is kept as last used

var settings = Store.clean(null)

var _player = Player.new()
var _data_dir = ""
var _controls = {}  # setting -> its control
var _labels = {}  # setting -> the label that grays out with it
var _status = null
var _told = ""
var _before = {}  # number -> what it was before someone began to type
var _filling = false  # the controls are being set from the settings
var _canvas_id = 0
var _overlay = null
var _drawn = null  # what the numbers on the map were made from
var _changed = true  # the settings, since they were drawn
var _waiting = null  # the grid a large change waits with
var _due = 0  # and until when
var _unsaved = false  # settings or explored cells, since the file beside the map was written
var _kept_for = null  # path of the map that file belongs to
var _file = {}  # all that was in that file
var _trouble = ""  # what is wrong with that file, for the panel
var _backup = false  # what is being saved, or is next, is a backup
var _before_save = [null, false]  # the map's path, and whether it had changes
var _seen = false  # the save going on has been dealt with
var _keep_at = 0  # when to keep the settings as last used; 0 = nothing to keep


func _init():
	add_child(_player)
	_player.connect("changed", self, "_mark_unsaved")


func _cartouche_init(info):
	_data_dir = info["data_dir"]
	var panel = Cartouche.CreateModTool(self, "settings", "Hex Crawl", null)
	if panel != null:
		_build(panel)


func _ready():
	if not has_node("/root/global"):
		print("hex-crawl: Wonderdraft's globals are missing; not starting")
		set_process(false)


func _exit_tree():
	if _keep_at > 0:
		_keep_last_used()


# --- The panel ---

func _build(panel):
	var show = CheckButton.new()
	show.text = "Number the grid"
	show.connect("toggled", self, "_on_changed")
	_controls["show"] = panel.AddControl(show)
	_status = panel.CreateNote("")
	_gap(panel)
	_header(panel, "Numbers")
	_dropdown(panel, "style", "Style", Numbering.STYLES)
	_dropdown(panel, "corner", "Start at", Numbering.CORNERS)
	_number(panel, "first_column", "First column")
	_number(panel, "first_row", "First row")
	_gap(panel)
	_header(panel, "Look")
	_dropdown(panel, "place", "Place in cell", Overlay.PLACES)
	_labels["size"] = panel.CreateLabel("")
	var size = HSlider.new()
	size.min_value = Store.RANGES.size[0]
	size.max_value = Store.RANGES.size[1]
	size.connect("value_changed", self, "_on_changed")
	_controls["size"] = panel.AddControl(size)
	var color = ColorPickerButton.new()
	color.rect_min_size = Vector2(0, 28)
	color.connect("color_changed", self, "_on_changed")
	_row(panel, "color", "Color", color)
	var outline = CheckButton.new()
	outline.text = "Outline"
	outline.connect("toggled", self, "_on_changed")
	# Wonderdraft's own colour for this can hardly be read on its dark panels.
	outline.add_color_override("font_color_disabled", Color(1, 1, 1, 0.4))
	_controls["outline"] = panel.AddControl(outline)
	_gap(panel)
	_header(panel, "Player map")
	_player.build(panel)
	_fill()


func _gap(panel):
	panel.CreateSeparator().add_constant_override("separation", 20)


func _header(panel, text):
	panel.CreateLabel(text).add_color_override("font_color", HEADER)


func _dropdown(panel, key, text, options):
	var control = OptionButton.new()
	control.clip_text = true
	control.add_color_override("font_color_disabled", Color(1, 1, 1))  # dimmed with its row
	for option in options:
		control.add_item(option)
	control.connect("item_selected", self, "_on_changed")
	_row(panel, key, text, control)


func _number(panel, key, text):
	var control = SpinBox.new()
	control.min_value = Store.RANGES[key][0]
	control.max_value = Store.RANGES[key][1]
	# Godot's box hands over its number only at Return or when another control is
	# clicked, and turns other text into 0. This one's text counts as it is typed; the
	# arrows change the text too.
	var box = control.get_line_edit()
	box.max_length = str(Store.RANGES[key][1]).length()
	for old in [["text_entered", "_text_entered"], ["focus_exited", "_line_edit_focus_exit"]]:
		if box.is_connected(old[0], control, old[1]):
			box.disconnect(old[0], control, old[1])
	_row(panel, key, text, control)
	box.connect("focus_entered", self, "_show_number", [key])
	box.connect("text_changed", self, "_on_typed", [key])
	box.connect("text_entered", self, "_on_entered", [box])
	box.connect("focus_exited", self, "_show_number", [key])


func _row(panel, key, text, control):
	_controls[key] = control
	_labels[key] = labelled(panel, text, control)


static func labelled(panel, text, control):
	var row = HBoxContainer.new()
	var label = Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	panel.AddControl(row)
	return label


# Shows the settings in the controls.
func _fill():
	if _controls.empty():
		return
	_filling = true
	_controls.show.pressed = settings.show
	_controls.outline.pressed = settings.outline
	_controls.color.color = Color(settings.color)
	for key in CHOICES:
		_controls[key].select(settings[key])
	_controls.size.value = settings.size
	for key in NUMBERS:
		_show_number(key)
	_filling = false
	_gray_out()


# When a map opens, and when the box is entered or left.
func _show_number(key):
	_before[key] = settings[key]
	_controls[key].value = settings[key]
	var box = _controls[key].get_line_edit()
	if box.text != str(settings[key]):  # writing it moves the cursor
		box.text = str(settings[key])


# Takes a number while it is typed, and for anything else the one from before. The text
# under the cursor is left as it is; leaving the box shows the number in use.
func _on_typed(text, key):
	var number = int(text) if text.is_valid_integer() else -1
	if number < Store.RANGES[key][0] or number > Store.RANGES[key][1]:
		number = _before[key]
	if number == settings[key]:  # also when it was written from here
		return
	if _controls[key].value == number:  # by an arrow: they change that first
		_before[key] = number
	settings[key] = number
	var box = _controls[key].get_line_edit()
	var cursor = box.caret_position
	_controls[key].value = number  # so the arrows go on from it; writes the text again
	box.text = text
	box.caret_position = cursor
	_on_changed(number)


func _on_entered(text, box):
	box.release_focus()


# A click elsewhere takes the keyboard from the panel's control that has it. By itself
# Godot leaves it there after a click on the map, and shortcuts end up in a number.
# The click is only looked at.
func _input(event):
	if not (event is InputEventMouseButton and event.pressed):
		return
	for control in _controls.values() + _player.controls():
		var popup = null
		if control is SpinBox:
			control = control.get_line_edit()
			popup = control.get_menu()  # with Paste
		elif control is OptionButton or control is ColorPickerButton:
			popup = control.get_popup()
		if popup != null and popup.visible:
			if not popup.get_global_rect().has_point(event.position):
				# Not at once: Godot gives the keyboard back when the popup closes.
				control.call_deferred("release_focus")
		elif control.has_focus() and not control.get_global_rect().has_point(event.position):
			control.release_focus()


# The value is not used: every control is read again, but for the typed numbers.
func _on_changed(value):
	if _filling:
		return
	settings.show = _controls.show.pressed
	settings.outline = _controls.outline.pressed
	settings.color = _controls.color.color.to_html()
	for key in CHOICES:
		settings[key] = _controls[key].selected
	settings.size = int(_controls.size.value)
	_changed = true
	_waiting = null
	_keep_at = OS.get_ticks_msec() + REST_MS
	_gray_out()
	_mark_unsaved()


func _mark_unsaved():
	if _canvas_id != 0:
		_unsaved = true
		# So Wonderdraft asks to save before it closes the map.
		get_node("/root/global").set_modified()


# Only what does something can be used.
func _gray_out():
	var on = settings.show
	var counting = settings.style == Numbering.COUNT
	_labels.first_column.text = "First number" if counting else "First column"
	_labels.size.text = "Size: %d%% of a cell" % settings.size
	for key in _controls:
		if key == "show":
			continue
		var used = on and not (counting and key == "first_row")
		var control = _controls[key]
		if control is Range:
			control.editable = used
		else:
			control.disabled = not used
		if key != "outline":
			for part in [control, _labels[key]]:
				part.modulate.a = 1.0 if used else 0.4


# About the numbers: also said again after a passing message.
func _tell(text):
	_told = text
	_say(text)


func _say(text):
	if _status != null and _status.text != text:
		_status.text = text


# --- Every frame ---

func _process(delta):
	if _keep_at > 0 and OS.get_ticks_msec() >= _keep_at:
		_keep_last_used()
	_look(get_node("/root/global"))


# `global` is Wonderdraft's global autoload, or a stand-in.
func _look(global):
	var canvas = global.get("canvas")  # gd30-ok: Object.get
	if canvas == null or canvas.get("grid") == null or canvas.get("grid_tool") == null:  # gd30-ok: Object.get
		return
	if canvas.get_instance_id() != _canvas_id:
		_start_map(canvas, global.map_file_path)
	_watch_saves(global)
	_draw(canvas)
	_player.look(global, canvas)


# Wonderdraft builds a new canvas for each map, and takes the old numbers with it.
func _start_map(canvas, map_path):
	_canvas_id = canvas.get_instance_id()
	_overlay = Overlay.new()
	canvas.grid.add_child(_overlay)
	_drawn = null
	_changed = true
	_unsaved = false
	_kept_for = map_path
	_file = {}
	_trouble = ""
	settings = _last_used()
	if map_path != null:
		var beside = Store.path_for(map_path)
		var read = Store.read(beside)
		if read.broken:
			_trouble = "Can't read %s, so this map has no numbers and no explored cells." % beside.get_file()
			print("hex-crawl: can't read %s; numbers are off for this map" % beside)
		elif read.found:
			_file = read.data
			settings = Store.numbers_in(_file)
	_fill()
	_player.start(canvas, Store.explored_in(_file))


func _draw(canvas):
	var sig = Cells.signature(canvas.grid_tool) if settings.show else null
	if not _changed and Cells.same(sig, _drawn):
		return
	var many = 0 if sig == null else Cells.estimate(sig)
	if many > Cells.LIVE and many <= Cells.MOST and not _rested(sig):
		return
	_make(sig)


func _make(sig):
	_changed = false
	_waiting = null
	_drawn = sig
	_overlay.clear()
	if sig == null:
		_tell("This map has no grid. Add one with Wonderdraft's Grid tool." if settings.show else _trouble)
		return
	if Cells.estimate(sig) > Cells.MOST:
		_tell("Too many cells to number. Make the grid larger.")
		return
	var texts = Numbering.texts(Cells.find(sig), settings.style, settings.corner,
			settings.first_column, settings.first_row)
	_tell("%d %s numbered." % [texts.size(), "squares" if sig[0] == Cells.SQUARE else "hexes"])
	var look = settings.duplicate()
	look.color = Color(settings.color)
	_overlay.show_texts(texts, sig[0], sig[1], sig[3], look, _letters())


# Nothing changed for a moment: thousands of numbers aren't made again at every step
# of a slider.
func _rested(sig):
	var now = OS.get_ticks_msec()
	if not Cells.same(sig, _waiting):
		_waiting = sig
		_due = now + Cells.PAUSE_MS
	return now >= _due


# The letters of Wonderdraft's own panels.
func _letters():
	var editor = get_node("/root/global").get("editor")  # gd30-ok: Object.get
	var font = null if editor == null else editor.get_font("font", "Label")
	return font.font_data if font != null and font is DynamicFont else null


# --- Files ---

# Follows a save of the user's own, once. A backup isn't one: after another map
# failed to open, it would put this map's settings beside that one. But a backup can be
# due when the user saves. Only their save changes the path, or that there are changes.
func _watch_saves(global):
	if not global.is_saving:
		_backup = global.get("is_backup_queued") == true  # gd30-ok: Object.get
		_seen = false
		_before_save = [global.map_file_path, global.is_modified]
		return
	var path = global.map_file_path
	if _seen or path == null or global.is_modified:
		return
	if _backup and path == _before_save[0] and not _before_save[1]:
		return
	if not _unsaved and path == _kept_for:
		return
	if global.editor == null or global.editor.loading_bar.visible:
		return
	_seen = true
	var beside = Store.path_for(path)
	var explored = _player.data()
	if settings.show or explored != null or Store.read(beside).found:  # an unused one needs no file
		var err = Store.write(beside, _file, settings, explored)
		if err != OK:  # still unsaved, so tried again with the next save
			_say("Couldn't save %s. Save the map again to retry." % beside.get_file())
			print("hex-crawl: can't write %s (error %d)" % [beside, err])
			global.set_modified()  # or it would close without a question
			return
		_say(_told)
	_unsaved = false
	_kept_for = path


# A new map starts with the look used last, but without numbers.
func _last_used():
	var last = {}
	if _data_dir != "":
		var read = Store.read(_data_dir.plus_file(LAST_USED))
		last = read.data  # nothing, if it can't be read
	last = Store.numbers_in(last)
	for key in ["show", "first_column", "first_row"]:
		last[key] = Store.DEFAULTS[key]
	return last


func _keep_last_used():
	_keep_at = 0
	if _data_dir != "":
		Store.write(_data_dir.plus_file(LAST_USED), {}, settings)
