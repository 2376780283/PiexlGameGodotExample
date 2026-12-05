extends "res://src/interactions/interactable.gd"

var warm := false
var transition: Tween

func get_hint_warmup_text() -> String:
	return super.get_hint_warmup_text() + " 天井 · 晨光 天井 · 暖照"

func interact(player):
	warm = not warm
	item_name = "天井 · 暖照" if warm else "天井 · 晨光"
	if transition and transition.is_valid():
		transition.kill()
	transition = create_tween().set_parallel(true)
	for node in get_tree().get_nodes_in_group("atrium_daylight"):
		var light := node as DirectionalLight3D
		if light:
			transition.tween_property(light, "light_color", Color("ffd59b") if warm else Color("e1f4ed"), 2.0)
			transition.tween_property(light, "light_energy", 1.3 if warm else 0.95, 2.0)
			transition.tween_property(light, "rotation_degrees", Vector3(-35, -35, 0) if warm else Vector3(-68, -20, 0), 2.0)
	interacted.emit(player)
