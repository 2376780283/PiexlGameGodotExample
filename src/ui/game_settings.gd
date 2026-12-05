extends CanvasLayer

const Design = preload("res://src/ui/material_dark.gd")
const SAVE_PATH = "user://settings.cfg"
const ACTIONS = {"move_forward": "向前", "move_backward": "向后", "move_left": "向左", "move_right": "向右", "jump": "跳跃", "sprint": "奔跑", "sneak": "潜行", "crouch": "下蹲", "interact": "交互", "camera_toggle": "切换视角"}
const KEYS = {"move_forward": KEY_W, "move_backward": KEY_S, "move_left": KEY_A, "move_right": KEY_D, "jump": KEY_SPACE, "sprint": KEY_SHIFT, "sneak": KEY_ALT, "crouch": KEY_C, "interact": KEY_E, "camera_toggle": KEY_V}
const DEFAULTS = {"fov": 95.0, "horizontal": 1.0, "vertical": 1.0, "touch_scale": 1.0, "touch_x": 0.0, "touch_y": 0.0}
signal changed
var values: Dictionary = DEFAULTS.duplicate()
var bindings: Dictionary = KEYS.duplicate()
var panel: Control
var card: PanelContainer
var scroll: ScrollContainer
var body: VBoxContainer
var feedback: Label
var binding_buttons: Dictionary = {}
var sliders: Dictionary = {}
var capture_action := ""
var was_paused := false
var previous_back := true
var closed_frame: int = -1
var done_button: Button
var previous_focus: Control

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		for key in DEFAULTS:
			var saved = config.get_value("camera_and_touch", key, DEFAULTS[key])
			if saved is float or saved is int: values[key] = float(saved)
		for action in KEYS:
			var saved = config.get_value("bindings", action, KEYS[action])
			if saved is int and saved > 0 and saved != KEY_ESCAPE: bindings[action] = saved
	values.fov = clampf(values.fov, 60, 110)
	values.horizontal = clampf(values.horizontal, 0.2, 3.0)
	values.vertical = clampf(values.vertical, 0.2, 3.0)
	values.touch_scale = clampf(values.touch_scale, 0.7, 1.3)
	values.touch_x = clampf(values.touch_x, 0, 160)
	values.touch_y = clampf(values.touch_y, 0, 120)
	# Reject conflicting bindings in a hand-edited or older settings file.
	var used_keys: Array = []
	for action in bindings:
		if used_keys.has(bindings[action]):
			bindings = KEYS.duplicate()
			break
		used_keys.append(bindings[action])
	_apply_bindings()
	_build()
	panel.hide()

func _apply_bindings() -> void:
	for action in KEYS:
		if not InputMap.has_action(action): InputMap.add_action(action)
		for old in InputMap.action_get_events(action):
			if old is InputEventKey: InputMap.action_erase_event(action, old)
		var event := InputEventKey.new()
		event.physical_keycode = int(bindings[action])
		InputMap.action_add_event(action, event)

func _save() -> void:
	var config := ConfigFile.new()
	for key in values: config.set_value("camera_and_touch", key, values[key])
	for action in bindings: config.set_value("bindings", action, bindings[action])
	var error := config.save(SAVE_PATH)
	feedback.text = "已自动保存" if error == OK else "保存失败，本次运行仍然生效"
	changed.emit()

func _build() -> void:
	panel = Control.new()
	panel.theme = Design.make_theme()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color("08060be8")
	panel.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = PanelContainer.new()
	center.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	card.add_child(stack)
	var heading := HBoxContainer.new()
	stack.add_child(heading)
	var title := Label.new()
	title.text = "设置"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 28)
	heading.add_child(title)
	done_button = _button("完成", close)
	heading.add_child(done_button)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
	_section("镜头")
	_slider("fov", "视野角度 FOV", 60, 110, 1)
	_slider("horizontal", "水平灵敏度", 0.2, 3.0, 0.05)
	_slider("vertical", "垂直灵敏度", 0.2, 3.0, 0.05)
	_section("触屏右下操作区")
	_slider("touch_scale", "按键大小", 0.7, 1.3, 0.05)
	_slider("touch_x", "向左移动", 0, 160, 4)
	_slider("touch_y", "向上移动", 0, 120, 4)
	_section("键盘键位 · 点击后按新按键，Esc 取消")
	for action in ACTIONS:
		var row := HBoxContainer.new()
		body.add_child(row)
		var label := Label.new()
		label.text = ACTIONS[action]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var button := _button(OS.get_keycode_string(int(bindings[action])), _capture.bind(action))
		button.custom_minimum_size.x = 140
		row.add_child(button)
		binding_buttons[action] = button
	body.add_child(_button("恢复全部默认设置", _reset))
	feedback = Label.new()
	feedback.text = "修改立即生效并自动保存"
	feedback.add_theme_font_size_override("font_size", 14)
	stack.add_child(feedback)
	panel.resized.connect(_layout)
	_layout()

func _layout() -> void:
	card.custom_minimum_size.x = minf(560, maxf(280, panel.size.x - 48))
	scroll.custom_minimum_size = Vector2(card.custom_minimum_size.x - 40, minf(320, maxf(100, panel.size.y - 160)))

func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 48
	button.pressed.connect(callback)
	return button

func _section(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Design.PRIMARY)
	body.add_child(label)

func _slider(key: String, caption: String, low: float, high: float, step_size: float) -> void:
	var label := Label.new()
	label.text = "%s  %.2f" % [caption, values[key]]
	body.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step_size
	slider.value = values[key]
	slider.custom_minimum_size.y = 40
	body.add_child(slider)
	sliders[key] = slider
	slider.value_changed.connect(func(value: float):
		values[key] = value
		label.text = "%s  %.2f" % [caption, value]
		_save()
	)

func open() -> void:
	if panel.visible: return
	previous_focus = get_viewport().gui_get_focus_owner()
	was_paused = get_tree().paused
	previous_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	get_tree().paused = true
	panel.show()
	done_button.grab_focus()

func is_open() -> bool:
	return is_instance_valid(panel) and panel.visible

func blocks_pause_input() -> bool:
	return is_open() or closed_frame == Engine.get_process_frames()

func close() -> void:
	if not is_open(): return
	closed_frame = Engine.get_process_frames()
	_cancel_capture()
	panel.hide()
	get_tree().paused = was_paused
	get_tree().quit_on_go_back = previous_back
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus()

func _capture(action: String) -> void:
	_cancel_capture()
	capture_action = action
	binding_buttons[action].text = "请按键…"
	feedback.text = "Esc 取消；重复键位会提示冲突"

func _cancel_capture() -> void:
	if not capture_action.is_empty():
		binding_buttons[capture_action].text = OS.get_keycode_string(int(bindings[capture_action]))
	capture_action = ""

func _input(event: InputEvent) -> void:
	if not is_open(): return
	if event is InputEventKey:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if event.pressed and not event.echo:
				if capture_action.is_empty(): close()
				else: _cancel_capture()
			return
		# Let Tab, arrows and Enter reach the settings controls normally.
		if capture_action.is_empty(): return
		get_viewport().set_input_as_handled()
		if not event.pressed or event.echo: return
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		for action in bindings:
			if action != capture_action and bindings[action] == code:
				feedback.text = "该键已用于“%s”，请换一个键" % ACTIONS[action]
				return
		bindings[capture_action] = code
		_cancel_capture()
		_apply_bindings()
		_save()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_open():
		if capture_action.is_empty(): close()
		else: _cancel_capture()

func _reset() -> void:
	_cancel_capture()
	bindings = KEYS.duplicate()
	for action in bindings: binding_buttons[action].text = OS.get_keycode_string(int(bindings[action]))
	for key in DEFAULTS:
		values[key] = DEFAULTS[key]
		sliders[key].value = values[key]
	_apply_bindings()
	_save()
