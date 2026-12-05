extends RefCounted

const PRIMARY = Color("cbbcff")
const SURFACE = Color("211f27")
const TEXT = Color("e8e0ed")
const MUTED = Color("c7c0d0")
const FONT = preload("res://assets/fonts/WenJinMinchoP2-Regular.ttf")

static func box(color: Color, radius: int = 24, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	style.border_color = border
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style

static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", TEXT)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var color := SURFACE
		if state == "hover": color = Color("35303f")
		if state == "pressed": color = Color("4b405f")
		theme.set_stylebox(state, "Button", box(color, 28, Color("514959")))
		theme.set_color("font_color" if state == "normal" else "font_" + state + "_color", "Button", TEXT)
	theme.set_stylebox("focus", "Button", box(Color.TRANSPARENT, 28, PRIMARY))
	theme.set_stylebox("panel", "PanelContainer", box(SURFACE))
	for entry in ["background", "fill"]:
		var track := box(PRIMARY if entry == "fill" else Color("37313f"), 4)
		track.content_margin_left = 0
		track.content_margin_right = 0
		track.content_margin_top = 0
		track.content_margin_bottom = 0
		theme.set_stylebox(entry, "ProgressBar", track)
	for slider_type in ["HSlider", "VSlider"]:
		var track := box(Color("37313f"), 4)
		track.content_margin_left = 0
		track.content_margin_right = 0
		track.content_margin_top = 3
		track.content_margin_bottom = 3
		theme.set_stylebox("slider", slider_type, track)
		var fill := track.duplicate() as StyleBoxFlat
		fill.bg_color = PRIMARY
		theme.set_stylebox("grabber_area", slider_type, fill)
		theme.set_stylebox("grabber_area_highlight", slider_type, fill)
		theme.set_color("grabber_color", slider_type, PRIMARY)
	return theme

static func primary(button: Button) -> void:
	button.add_theme_stylebox_override("normal", box(PRIMARY, 28))
	button.add_theme_stylebox_override("hover", box(Color("dfd2ff"), 28))
	button.add_theme_stylebox_override("pressed", box(Color("b4a0ee"), 28))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Color("302344"))

static func place(control: Control, anchors: Vector4, offsets: Vector4) -> void:
	control.anchor_left = anchors.x
	control.anchor_top = anchors.y
	control.anchor_right = anchors.z
	control.anchor_bottom = anchors.w
	control.offset_left = offsets.x
	control.offset_top = offsets.y
	control.offset_right = offsets.z
	control.offset_bottom = offsets.w
