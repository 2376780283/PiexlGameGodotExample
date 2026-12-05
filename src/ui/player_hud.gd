extends Control

const Design = preload("res://src/ui/material_dark.gd")
var player
var stamina_bar: ProgressBar
var status: Label
var first: Button
var third: Button
var run_button: Button
var sneak_button: Button
var crouch_button: Button
var actions: GridContainer

func _ready() -> void:
	player = get_parent().get_parent()
	theme = Design.make_theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Preserve the label paths consumed by player.gd and its glyph warmup.
	for label in [$WorldText, $InteractionHint]:
		label.add_theme_stylebox_override("normal", Design.box(Color("27232eee"), 16))
		label.add_theme_color_override("font_color", Design.TEXT)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$WorldText.text = ""
	$WorldText.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	$InteractionHint.text = ""
	$InteractionHint.custom_minimum_size = Vector2(0, 0)
	Design.place($InteractionHint, Vector4(0.5, 0.65, 0.5, 0.65), Vector4(-150, 0, 150, 52))
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	Design.place(card, Vector4.ZERO, Vector4(24, 24, 254, 112))
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(stack)
	status = Label.new()
	status.text = "体力 / 就绪"
	status.add_theme_font_size_override("font_size", 16)
	stack.add_child(status)
	stamina_bar = ProgressBar.new()
	stamina_bar.custom_minimum_size.y = 8
	stamina_bar.show_percentage = false
	stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(stamina_bar)
	var cameras := HBoxContainer.new()
	cameras.add_theme_constant_override("separation", 8)
	add_child(cameras)
	Design.place(cameras, Vector4(1, 0, 1, 0), Vector4(-254, 24, -24, 76))
	first = _button("第一人称")
	third = _button("第三人称")
	cameras.add_child(first)
	cameras.add_child(third)
	first.pressed.connect(func(): player.camera_rig.set_camera_mode(true))
	third.pressed.connect(func(): player.camera_rig.set_camera_mode(false))
	actions = GridContainer.new()
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", 12)
	actions.add_theme_constant_override("v_separation", 12)
	add_child(actions)
	Design.place(actions, Vector4(1, 1, 1, 1), Vector4(-252, -236, -24, -24))
	var use_button := _button("交互")
	Design.primary(use_button)
	actions.add_child(use_button)
	use_button.pressed.connect(func(): player._interact_action())
	var jump_button := _button("跳跃")
	actions.add_child(jump_button)
	jump_button.button_down.connect(func(): player._on_jump_pressed())
	run_button = _button("奔跑")
	actions.add_child(run_button)
	run_button.button_down.connect(func(): player.is_running = not player.is_exhausted)
	run_button.button_up.connect(func(): player.is_running = false)
	sneak_button = _button("潜行")
	actions.add_child(sneak_button)
	sneak_button.button_down.connect(func(): player.wants_to_sneak = true; player.wants_to_crouch = false)
	sneak_button.button_up.connect(func(): player.wants_to_sneak = false)
	crouch_button = _button("下蹲")
	actions.add_child(crouch_button)
	crouch_button.button_down.connect(func(): player.wants_to_crouch = true; player.wants_to_sneak = false)
	crouch_button.button_up.connect(func(): player.wants_to_crouch = false)
	var hint := Label.new()
	hint.text = "左侧拖动 · 移动"
	hint.add_theme_color_override("font_color", Design.MUTED)
	hint.add_theme_font_size_override("font_size", 14)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	Design.place(hint, Vector4(0, 1, 0, 1), Vector4(32, -38, 220, -14))
	get_node("/root/game_settings").changed.connect(_apply_touch_settings)
	resized.connect(_apply_touch_settings)
	_apply_touch_settings()

func _apply_touch_settings() -> void:
	var values: Dictionary = get_node("/root/game_settings").values
	var factor: float = values.touch_scale
	var width := 216.0 * factor + 12.0
	var height := 168.0 * factor + 24.0
	var shift_x := minf(values.touch_x, maxf(0, size.x - width - 48))
	var shift_y := minf(values.touch_y, maxf(0, size.y - height - 112))
	for button in actions.get_children():
		button.custom_minimum_size = Vector2(108, 56) * factor
	Design.place(actions, Vector4(1, 1, 1, 1), Vector4(-24 - shift_x - width, -24 - shift_y - height, -24 - shift_x, -24 - shift_y))

func _button(value: String) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(108, 56)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 16)
	return button

func _process(_delta: float) -> void:
	if not is_instance_valid(player): return
	stamina_bar.max_value = player.max_stamina
	stamina_bar.value = player.stamina
	var next_status: String = "体力 / 恢复中" if player.is_exhausted else "体力 / %d%%" % roundi(player.stamina / maxf(player.max_stamina, 1.0) * 100.0)
	if status.text != next_status: status.text = next_status
	first.modulate = Design.PRIMARY if player.camera_rig.is_first_person else Color.WHITE
	third.modulate = Color.WHITE if player.camera_rig.is_first_person else Design.PRIMARY
	run_button.modulate = Design.PRIMARY if player.is_running else Color.WHITE
	sneak_button.modulate = Design.PRIMARY if player.is_sneaking else Color.WHITE
	crouch_button.modulate = Design.PRIMARY if player.is_crouching else Color.WHITE

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(player):
		player.is_running = false
		player.wants_to_sneak = false
		player.wants_to_crouch = false
func is_touch_over_button(screen_position: Vector2) -> bool:
	for node in find_children("*", "Button", true, false):
		if node.is_visible_in_tree() and node.get_global_rect().has_point(screen_position):
			return true
	return false
