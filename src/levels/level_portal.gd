extends "res://src/interactions/interactable.gd"

@export_file("*.tscn") var destination: String
var pending := false

func interact(player):
	if pending or destination.is_empty():
		return
	var loader := get_node_or_null("/root/scene_loader")
	if loader and (loader.is_loading or loader.transitioning):
		return
	if not ResourceLoader.exists(destination):
		push_error("关卡资源不存在：%s" % destination)
		return
	pending = true
	interacted.emit(player)
	_travel.call_deferred()

func _travel() -> void:
	var tree := get_tree()
	var pause_menu := tree.current_scene.get_node_or_null("PauseMenu")
	if pause_menu and pause_menu.has_method("_reset_controls"):
		pause_menu._reset_controls()
	tree.paused = false
	var loader := get_node_or_null("/root/scene_loader")
	if loader:
		loader.load_scene(destination)
	else:
		var error := tree.change_scene_to_file(destination)
		if error != OK:
			pending = false
			push_error("无法进入关卡：%s" % destination)
