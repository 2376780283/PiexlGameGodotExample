extends CanvasLayer

@export_group("UI Nodes")
@export var progress_label: Label
@export var progress_bar: ProgressBar
@export var fade_animation: AnimationPlayer

@export_group("Settings")
@export var min_display_time: float = 0.5  # 稍微增加一点，防止闪烁
@export var smoothing_speed: float = 10.0  # 进度条平滑移动速度

var target_scene_path: String = ""
var is_loading: bool = false
var start_time: float = 0.0
var display_progress: float = 0.0  # 用于显示的平滑进度

func _ready():
	layer = 100
	visible = false

## 外部调用的主入口
func load_scene(path: String) -> void:
	if is_loading or path.is_empty(): return
	if not ResourceLoader.exists(path):
		push_error("加载失败：路径不存在 -> " + path)
		return

	# 初始化状态
	target_scene_path = path
	is_loading = true
	display_progress = 0.0
	start_time = Time.get_ticks_msec() / 1000.0
	
	# 重置UI
	progress_bar.value = 0
	progress_label.text = "0%"
	visible = true
	
	if fade_animation:
		fade_animation.play("fade_in") # 播放进入加载页的动画

	# 开启线程加载
	ResourceLoader.load_threaded_request(target_scene_path)

func _process(delta: float):
	if not is_loading: return

	var progress_array: Array = []
	var status = ResourceLoader.load_threaded_get_status(target_scene_path, progress_array)
	var raw_progress = progress_array[0] if progress_array.size() > 0 else 0.0

	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_smooth_update_ui(raw_progress, delta)
		ResourceLoader.THREAD_LOAD_LOADED:
			_smooth_update_ui(1.0, delta)
			# 当进度条视觉上真的“跑完”了，再执行切换
			if display_progress >= 0.99:
				_finish_loading()
		ResourceLoader.THREAD_LOAD_FAILED:
			_handle_error("资源加载失败")

## 平滑更新进度条显示
func _smooth_update_ui(target_value: float, delta: float):
	# 使用指数衰减插值，让进度条移动更丝滑
	display_progress = lerp(display_progress, target_value, delta * smoothing_speed)
	
	# 物理数值更新
	progress_bar.value = display_progress
	progress_label.text = "%d%%" % (display_progress * 100)

func _finish_loading():
	# 确保满足最小展示时间
	var current_time = Time.get_ticks_msec() / 1000.0
	var elapsed = current_time - start_time
	if elapsed < min_display_time:
		return # 继续等待下一帧

	# 获取加载好的场景
	var packed_scene = ResourceLoader.load_threaded_get(target_scene_path)
	if packed_scene:
		_transition_to_scene(packed_scene)
	else:
		_handle_error("获取场景资源失败")

## 核心切换逻辑
func _transition_to_scene(new_packed_scene: PackedScene):
	# 1. 播放淡出动画
	if fade_animation:
		_reset()
		get_tree().change_scene_to_packed(new_packed_scene)		
		fade_animation.play("fade_out")
		await fade_animation.animation_finished
	
func _handle_error(msg: String):
	printerr(msg)
	_reset()

func _reset():
	is_loading = false
	visible = false
	target_scene_path = ""
