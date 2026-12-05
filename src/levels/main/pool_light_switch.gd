extends "res://src/interactions/interactable.gd"

var night_mode := false
var light_tween: Tween

func get_hint_warmup_text() -> String:
	return super.get_hint_warmup_text() + " 天光 · 白昼 天光 · 夜色"

func interact(player):
	night_mode = not night_mode
	item_name = "天光 · 夜色" if night_mode else "天光 · 白昼"
	if light_tween and light_tween.is_valid():
		light_tween.kill()
	light_tween = create_tween().set_parallel(true)
	for node in get_tree().get_nodes_in_group("pool_daylight"):
		var light := node as Light3D
		if light:
			light_tween.tween_property(light, "light_energy", 0.25 if night_mode else 1.15, 2.5)
			light_tween.tween_property(light, "light_color", Color("8baddb") if night_mode else Color("fff0d7"), 2.5)
	interacted.emit(player)
