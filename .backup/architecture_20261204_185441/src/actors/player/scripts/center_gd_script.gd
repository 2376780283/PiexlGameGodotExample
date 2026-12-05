extends TextureRect

@export var idle_size := Vector2(1.0, 1.0)
@export var walk_size := Vector2(1.25, 1.25)
@export var run_size := Vector2(1.65, 1.65)
@export var crouch_size := Vector2(0.75, 0.75)
@export var transition_speed := 12.0

@onready var player = get_tree().get_first_node_in_group("root_player")

func _ready():
	# 确保缩放以准星正中心为轴心
	pivot_offset = size / 2.0

func _process(delta):
	if !player or !is_instance_valid(player):
		player = get_tree().get_first_node_in_group("root_player")
		return
		
	var target_scale = idle_size
	var speed_length = Vector2(player.velocity.x, player.velocity.z).length()
	
	# 根据物理运动状态匹配最精确的 UI 阻尼反馈
	if player.is_crouching or player.is_sneaking:
		target_scale = crouch_size
	elif speed_length > player.walk_speed + 0.5:
		target_scale = run_size
	elif speed_length > 0.2:
		target_scale = walk_size
	else:
		target_scale = idle_size
		
	# 帧率无关平滑缩放
	scale = scale.lerp(target_scale, 1.0 - exp(-transition_speed * delta))