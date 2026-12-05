extends CanvasLayer

@onready var label: Label = $Label
@onready var start_game_button: Button = $%StartGameButton
@onready var quit_game_button: Button = $%QuitButton  # 新增退出按钮
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var is_transitioning := false # 状态锁：防止转场时重复点击任何按钮

func _ready() -> void:
	label.visible = false
	
	# 绑定信号
	start_game_button.pressed.connect(_on_start_pressed)
	quit_game_button.pressed.connect(_on_quit_pressed)

# --- 开始游戏逻辑 ---
func _on_start_pressed() -> void:
	if is_transitioning: return
	
	is_transitioning = true # 锁定所有操作
	
	# 播放淡出动画
	if animation_player.has_animation("fade_out"):
		animation_player.play("fade_out")
		await animation_player.animation_finished
	
	label.visible = false
	
	# 场景跳转
	# 注意：确保你的 scene_loader 已经注册为全局单例
	if typeof(scene_loader) != TYPE_NIL:
		scene_loader.load_scene("res://src/levels/main/level.tscn")
	else:
		get_tree().change_scene_to_file("res://src/levels/main/level.tscn")

# --- 退出游戏逻辑 ---
func _on_quit_pressed() -> void:
	if is_transitioning: return
	
	is_transitioning = true # 锁定操作，防止退出前又点了开始
	
	# 可选：退出前也播一个简短的动画
	await get_tree().create_timer(0.2).timeout 
	
#	print("退出游戏")
	get_tree().quit()

# --- 动画处理 ---
func _on_animation_player_animation_finished(anim_name: StringName) -> void:
	if anim_name == "start the animation":
		label.visible = true
