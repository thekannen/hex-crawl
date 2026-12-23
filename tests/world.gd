extends Reference
# The mod in a made-up Wonderdraft: stand-ins for its objects, a panel, and a map.

const Main = preload("res://hex-crawl/main.gd")
const FakeTool = preload("res://tests/fake_tool.gd")


class FakeCanvas:
	extends Control
	var grid = Node2D.new()
	var grid_tool = FakeTool.new()
	var current_tool = null

	func unset_tool():
		current_tool = null

	func _init():
		add_child(grid)
		grid_tool.grid = Node2D.new()
		grid.add_child(grid_tool.grid)


class FakeContainer:
	extends Control
	var viewport = Viewport.new()

	func _init():
		add_child(viewport)


class FakeGroup:
	extends Reference
	var pressed = null

	func get_pressed_button():
		return pressed


# Wonderdraft's window with the kinds of export.
class FakeOptions:
	extends ConfirmationDialog
	var type = OptionButton.new()
	var picked = []  # what it was told was picked

	func _on_picked(i):
		picked.append(i)

	func _init():
		window_title = "Export Options"
		var box = VBoxContainer.new()
		box.name = "VBoxContainer"
		type.name = "Type_OptionButton"
		add_child(box)
		box.add_child(type)
		type.connect("item_selected", self, "_on_picked")
		for i in range(4):
			type.add_item(["Normal", "2x Upscale", "Multiplane", "Heightmap"][i])
			type.set_item_metadata(i, i)


class FakeEditor:
	extends Label
	var loading_bar = Control.new()
	var export_dialog = FileDialog.new()
	var export_options_dialog = FakeOptions.new()
	var map_container = FakeContainer.new()
	var toolbar_group = FakeGroup.new()

	func _init():
		loading_bar.hide()
		for part in [loading_bar, export_dialog, export_options_dialog, map_container]:
			add_child(part)


class FakeGlobal:
	extends Node
	var canvas = null
	var editor = null
	var map_file_path = null
	var is_saving = false
	var is_modified = false
	var is_backup_queued = false
	var is_exporting = false
	var map_width = 1024
	var map_height = 768

	func is_busy():
		return is_saving or is_exporting

	func set_modified():
		is_modified = true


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
	global.canvas.rect_size = Vector2(global.map_width, global.map_height)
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

# Wonderdraft's own way to another size: everything follows.
func resize(width, height):
	global.map_width = width
	global.map_height = height
	global.canvas.rect_size = Vector2(width, height)
	global.canvas.grid_tool.half_width = width / 2.0
	global.canvas.grid_tool.half_height = height / 2.0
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
