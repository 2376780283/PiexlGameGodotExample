extends Node

const PauseMenu = preload("res://src/ui/pause_menu.gd")

func _ready() -> void:
	var pause_menu := PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
