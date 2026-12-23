extends Node
# Stands in for Cartouche's autoload: main.gd names it, so it doesn't load
# without one.

class Panel:
	extends VBoxContainer

	func CreateLabel(text):
		var label = Label.new()
		label.text = text
		return AddControl(label)

	func CreateNote(text):
		return CreateLabel(text)

	func CreateSeparator():
		return AddControl(HSeparator.new())

	func AddControl(control):
		add_child(control)
		return control

var panel = null


func CreateModTool(mod, id, title, icon):
	return panel
