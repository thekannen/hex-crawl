extends Reference
# Stands in for Wonderdraft's grid tool.

var pattern = 2
var size = 128 setget _set_size
var hex_size = 128 / sqrt(3)
var half_width = 512.0
var half_height = 384.0
var grid = null

func _set_size(value):
	size = value
	hex_size = value / sqrt(3)
