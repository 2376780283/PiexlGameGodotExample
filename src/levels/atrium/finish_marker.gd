extends "res://src/interactions/interactable.gd"

const Design = preload("res://src/ui/material_dark.gd")
var notice: CanvasLayer
var remaining := 0.0

func get_hint_warmup_text() -> String:
	return super.get_hint_warmup_text() + " 回声已抵达 再次回望"

func interact(player):
	item_name = "再次回望"
	if not is_instance_valid(notice):
		notice = CanvasLayer.new()
		notice.layer = 30
		add_child(notice)
		var panel := PanelContainer.new()
		panel.theme = Design.make_theme()
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Design.place(panel, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-210, -65, 210, 65))
		notice.add_child(panel)
		var text := Label.new()
		text.text = "回声已抵达\nATRIUM 02 · 探索完成\n你可以继续停留，或沿入口返回静水回廊。"
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.add_theme_font_size_override("font_size", 18)
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(text)
	notice.show()
	remaining = 6.0
	interacted.emit(player)

func _process(delta: float) -> void:
	if remaining > 0.0:
		remaining -= delta
		if remaining <= 0.0 and is_instance_valid(notice):
			notice.hide()
