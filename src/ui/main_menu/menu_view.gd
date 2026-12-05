extends Control

const Design = preload("res://src/ui/material_dark.gd")
var transitioning := false
var content: VBoxContainer
var card: PanelContainer
var title: Label
var help_panel: PanelContainer

func _ready() -> void:
	theme = Design.make_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color("131116")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = PanelContainer.new()
	center.add_child(card)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	scroll.add_child(content)
	var brand := _label("SERVAL  /  探索计划", 14, Design.PRIMARY)
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(brand)
	title = _label("走进未知", 32, Design.TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var subtitle := _label("保持好奇，也保持警觉。", 16, Design.MUTED)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(subtitle)
	var start := _button("开始探索   →", _start)
	start.name = "StartGameButton"
	Design.primary(start)
	content.add_child(start)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	content.add_child(actions)
	actions.add_child(_button("设置", _open_settings))
	content.add_child(_button("操作指南", _toggle_help))
	actions.add_child(_button("退出游戏", _quit))
	help_panel = PanelContainer.new()
	help_panel.visible = false
	content.add_child(help_panel)
	help_panel.add_child(_label("左下拖动移动 · 右侧拖动观察\n右下操作跳跃、奔跑与姿态\n看向物体后点击交互\n右上切换视角 · 暂停可返回菜单", 16, Design.MUTED))
	resized.connect(_layout)
	_layout()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)

func _layout() -> void:
	if not is_instance_valid(card): return
	var width := minf(460.0, maxf(300.0, size.x - 48.0))
	card.custom_minimum_size.x = width
	var scroll := card.get_child(0) as ScrollContainer
	scroll.custom_minimum_size = Vector2(width - 40.0, minf(290.0, maxf(180.0, size.y - 80.0)))

func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _button(value: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = Vector2(140, 56)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	return button

func _open_settings() -> void:
	if not transitioning:
		get_node("/root/game_settings").open()

func _toggle_help() -> void:
	if not transitioning:
		help_panel.visible = not help_panel.visible

func _start() -> void:
	if transitioning: return
	transitioning = true
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.22)
	await tween.finished
	var loader := get_node_or_null("/root/scene_loader")
	if loader:
		loader.load_scene("res://src/levels/main/level.tscn")
	else:
		get_tree().change_scene_to_file("res://src/levels/main/level.tscn")

func _quit() -> void:
	if not transitioning:
		get_tree().quit()
