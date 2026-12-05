extends StaticBody3D 
class_name Interactable

@export var interact_text := "使用"
@export var item_name := "物体"
@export var is_single_shot := true
signal interacted(player)

func _enter_tree() -> void:
	add_to_group("interactables")

# Include text that can first appear after using this object in the HUD warmup.
func get_hint_warmup_text() -> String:
	return get_prompt() + " " + item_name + " [E] " + interact_text + " 使用过了!"


func get_prompt() -> String:
	var settings := get_node_or_null("/root/game_settings")
	var key_name := "E"
	if settings:
		key_name = OS.get_keycode_string(int(settings.bindings["interact"]))
	return "[%s] %s %s" % [key_name, interact_text, item_name]

func interact(player):
	print("交互触发: " + item_name) # 添加调试信息
	item_name = "使用过了!"
	interacted.emit(player)
	#if is_single_shot:
		#queue_free()
