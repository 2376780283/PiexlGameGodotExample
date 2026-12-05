extends StaticBody3D 
class_name Interactable

@export var interact_text := "使用"
@export var item_name := "物体"
@export var is_single_shot := true

signal interacted(player)

func get_prompt() -> String:
	return "[E] " + interact_text + " " + item_name

func interact(player):
	print("交互触发: " + item_name) # 添加调试信息
	item_name = "使用过了!"
	interacted.emit(player)
	#if is_single_shot:
		#queue_free()
