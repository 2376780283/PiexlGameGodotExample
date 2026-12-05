extends Label

func _process(_delta: float) -> void:
	text = "FPS: %-4d" % Engine.get_frames_per_second()
