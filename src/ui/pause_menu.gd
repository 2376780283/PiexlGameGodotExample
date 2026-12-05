extends CanvasLayer

const Design = preload("res://src/ui/material_dark.gd")
const MAIN_MENU = "res://src/ui/main_menu/main_menu.tscn"
var overlay: Control
var pause_button: Button
var resume_button: Button
var message: Label
var returning := false
var previous_quit_on_back := true

func blocks_touch(position: Vector2) -> bool:
	return overlay.visible or (pause_button.visible and pause_button.get_global_rect().has_point(position))

func _exit_tree() -> void:
	get_tree().quit_on_go_back = previous_quit_on_back
	get_tree().paused = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	var root := Control.new()
	root.theme = Design.make_theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_button = _button("暂停", open_pause)
	root.add_child(pause_button)
	Design.place(pause_button, Vector4(0.5, 0, 0.5, 0), Vector4(-48, 24, 48, 80))
	overlay = Control.new()
	root.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color("08060bbd")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 360
	center.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 16)
	card.add_child(stack)
	var title := Label.new()
	title.text = "已暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	stack.add_child(title)
	message = Label.new()
	message.text = "歇一会儿，再继续探索。"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 16)
	message.add_theme_color_override("font_color", Design.MUTED)
	stack.add_child(message)
	resume_button = _button("继续游戏", resume)
	Design.primary(resume_button)
	stack.add_child(resume_button)
	stack.add_child(_button("设置", _open_settings))
	stack.add_child(_button("返回主菜单", _return_to_menu))
	overlay.hide()
	# The layer must also accept Android's system Back notification.
	previous_quit_on_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false

func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(96, 56)
	button.pressed.connect(action)
	return button

func _open_settings() -> void:
	if not returning:
		get_node("/root/game_settings").open()

func _input(event: InputEvent) -> void:
	if get_node("/root/game_settings").blocks_pause_input(): return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if not event.is_echo():
			if overlay.visible:
				resume()
			else:
				open_pause()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(overlay):
		if get_node("/root/game_settings").blocks_pause_input(): return
		if overlay.visible:
			resume()
		else:
			open_pause()

func open_pause() -> void:
	if returning or overlay.visible: return
	_reset_controls()
	overlay.show()
	pause_button.hide()
	get_tree().paused = true
	resume_button.grab_focus()

func resume() -> void:
	if returning: return
	_reset_controls()
	overlay.hide()
	pause_button.show()
	resume_button.release_focus()
	get_tree().paused = false

func _reset_controls() -> void:
	for player in get_tree().get_nodes_in_group("root_player"):
		player.is_running = false
		player.wants_to_sneak = false
		player.wants_to_crouch = false
		player.joystick._reset_joystick()
		player.camera_rig.touch_points.clear()
		player.camera_rig.rotation_touch_index = -1
		player.camera_rig.zoom_touch_indices.clear()
		player.camera_rig.last_pinch_distance = 0.0
		var hud := player.get_node_or_null("CanvasLayer/Hud")
		if hud:
			for button in hud.find_children("*", "Button", true, false):
				button.set_pressed_no_signal(false)

func _return_to_menu() -> void:
	if returning: return
	returning = true
	_reset_controls()
	# Change scenes outside the button's GUI callback. Unpause in the same
	# operation so the new main menu and its transition can process normally.
	_change_to_menu.call_deferred()

func _change_to_menu() -> void:
	get_tree().paused = false
	var error := get_tree().change_scene_to_file(MAIN_MENU)
	if error != OK:
		returning = false
		get_tree().paused = true
		message.text = "返回失败，请重试。"
		push_error("无法返回主菜单：%s" % error)
