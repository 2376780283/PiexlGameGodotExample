extends CanvasLayer

const Design = preload("res://src/ui/material_dark.gd")
@export var min_display_time: float = 0.5
@export var smoothing_speed: float = 10.0
var target_scene_path := ""
var is_loading := false
var transitioning := false
var start_time := 0.0
var display_progress := 0.0
var view: Control
var card: PanelContainer
var progress_bar: ProgressBar
var progress_label: Label
var status_label: Label
var title_label: Label
var menu_button: Button
var fade: Tween

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false

func _build_ui() -> void:
	view = Control.new()
	view.theme = Design.make_theme()
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	var background := ColorRect.new()
	background.color = Color("131116")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = PanelContainer.new()
	center.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 18)
	card.add_child(stack)
	var brand := _label("SERVAL  /  探索计划", 14, Design.PRIMARY)
	stack.add_child(brand)
	title_label = _label("准备启程", 28, Design.TEXT)
	stack.add_child(title_label)
	var header := HBoxContainer.new()
	stack.add_child(header)
	status_label = _label("正在加载场景", 16, Design.MUTED)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(status_label)
	progress_label = _label("0%", 16, Design.TEXT)
	progress_label.custom_minimum_size.x = 52
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(progress_label)
	progress_bar = ProgressBar.new()
	progress_bar.custom_minimum_size.y = 8
	progress_bar.max_value = 1.0
	progress_bar.step = 0.0
	progress_bar.show_percentage = false
	stack.add_child(progress_bar)
	stack.add_child(_label("稍候片刻，即将进入探索。", 14, Design.MUTED))
	menu_button = Button.new()
	menu_button.text = "返回主菜单"
	menu_button.custom_minimum_size.y = 56
	Design.primary(menu_button)
	menu_button.pressed.connect(_return_to_menu)
	stack.add_child(menu_button)
	menu_button.hide()
	view.resized.connect(_layout)
	_layout()

func _layout() -> void:
	card.custom_minimum_size.x = minf(420.0, maxf(280.0, view.size.x - 48.0))

func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func load_scene(path: String) -> void:
	if is_loading or transitioning or path.is_empty(): return
	if fade and fade.is_valid(): fade.kill()
	target_scene_path = path
	is_loading = true
	display_progress = 0.0
	start_time = Time.get_ticks_msec() / 1000.0
	progress_bar.value = 0.0
	progress_label.text = "0%"
	title_label.text = "准备启程"
	status_label.text = "正在加载场景"
	menu_button.hide()
	visible = true
	view.modulate.a = 0.0
	fade = create_tween()
	fade.tween_property(view, "modulate:a", 1.0, 0.2)
	if not ResourceLoader.exists(path):
		_handle_error("场景不存在")
		return
	var error := ResourceLoader.load_threaded_request(path)
	if error != OK: _handle_error("无法开始加载")

func _process(delta: float) -> void:
	if not is_loading or transitioning: return
	var progress: Array = []
	var state := ResourceLoader.load_threaded_get_status(target_scene_path, progress)
	match state:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_smooth_update_ui(float(progress[0]) if not progress.is_empty() else 0.0, delta)
		ResourceLoader.THREAD_LOAD_LOADED:
			_smooth_update_ui(1.0, delta)
			status_label.text = "即将进入场景"
			if display_progress >= 0.99 and Time.get_ticks_msec() / 1000.0 - start_time >= min_display_time:
				transitioning = true
				_finish_loading.call_deferred()
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_handle_error("场景加载失败")

func _smooth_update_ui(target: float, delta: float) -> void:
	display_progress = lerpf(display_progress, maxf(display_progress, clampf(target, 0.0, 1.0)), 1.0 - exp(-smoothing_speed * delta))
	progress_bar.value = display_progress
	progress_label.text = "%d%%" % mini(99, floori(display_progress * 100.0))

func _finish_loading() -> void:
	var packed_scene = ResourceLoader.load_threaded_get(target_scene_path)
	if not packed_scene is PackedScene:
		_handle_error("获取场景失败")
		return
	progress_bar.value = 1.0
	progress_label.text = "100%"
	# Draw the completed state before replacing the scene behind the overlay.
	await get_tree().process_frame
	get_tree().paused = false
	var error := get_tree().change_scene_to_packed(packed_scene)
	if error != OK:
		_handle_error("切换场景失败")
		return
	await get_tree().process_frame
	if fade and fade.is_valid(): fade.kill()
	fade = create_tween()
	fade.tween_property(view, "modulate:a", 0.0, 0.3)
	await fade.finished
	visible = false
	is_loading = false
	transitioning = false
	target_scene_path = ""

func _handle_error(message: String) -> void:
	push_error(message + "：" + target_scene_path)
	is_loading = false
	transitioning = false
	title_label.text = "暂时无法启程"
	status_label.text = message
	menu_button.show()

func _return_to_menu() -> void:
	menu_button.disabled = true
	_return_to_menu_deferred.call_deferred()

func _return_to_menu_deferred() -> void:
	get_tree().paused = false
	var error := get_tree().change_scene_to_file("res://src/ui/main_menu/main_menu.tscn")
	menu_button.disabled = false
	if error == OK:
		if fade and fade.is_valid(): fade.kill()
		visible = false
		target_scene_path = ""
	else:
		status_label.text = "返回失败，请重试"
