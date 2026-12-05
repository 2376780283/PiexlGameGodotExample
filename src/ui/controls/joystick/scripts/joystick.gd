extends Control

@onready var background = $Background
@onready var handle = $Handle

var max_radius := 64.0
var input_vector := Vector2.ZERO
var active_touch_index := -1

func _ready():
	visible = false
	background.pivot_offset = background.size / 2
	handle.pivot_offset = handle.size / 2
	
# Shared with the camera so touch ownership does not depend on input order.
func is_in_activation_area(point: Vector2) -> bool:
	var viewport_size := get_viewport_rect().size
	return point.x < viewport_size.x / 3.5 and point.y >= viewport_size.y * 0.4

func _input(event: InputEvent):
	if event is InputEventScreenTouch:
		if event.pressed:
			var pause_menu := get_tree().current_scene.get_node_or_null("PauseMenu")
			if pause_menu and pause_menu.blocks_touch(event.position):
				return
			var hud := get_parent().get_node_or_null("Hud")
			if hud and hud.is_touch_over_button(event.position):
				return
			if active_touch_index == -1 and is_in_activation_area(event.position):
				visible = true
				active_touch_index = event.index
				background.global_position = event.position - background.size/2
				handle.global_position = event.position - handle.size/2
				get_viewport().set_input_as_handled()
		elif event.index == active_touch_index:
			_reset_joystick()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == active_touch_index:
		visible = true
		var center = background.global_position + background.size/2
		var drag_vector = (event.position - center).limit_length(max_radius)
		handle.global_position = center + drag_vector - handle.size/2
		input_vector = drag_vector / max_radius
		get_viewport().set_input_as_handled()
		
func _reset_joystick():
	handle.global_position = background.global_position + (background.size - handle.size)/2
	input_vector = Vector2.ZERO
	visible = false
	active_touch_index = -1
