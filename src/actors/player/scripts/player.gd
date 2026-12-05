extends CharacterBody3D

# Explicit CJK font avoids expensive platform font discovery on the first hint.
const HINT_FONT: Font = preload("res://assets/fonts/WenJinMinchoP2-Regular.ttf")
var _hints_ready := false
var _hint_viewport: SubViewport


# --- 基础配置 ---
@export_group("Movement")
@export var walk_speed := 2.5          
@export var run_speed := 5.0           
@export var sneak_speed := 1.8         
@export var crouch_speed := 1.5        
@export var acceleration := 8.0        
@export var friction := 10.0           
@export var rotation_speed := 15.0     
@export var base_jump_velocity := 3.5  

@export_group("Stamina System")
@export var max_stamina := 100.0       
@export var run_cost := 20.0         
@export var jump_cost := 15.0          
@export var recover_rate := 15.0       
@export var rest_time := 2.5           

@export_group("Audio")
@export var step_sounds: Array[AudioStream] 
@export var land_sound: Array[AudioStream]         
@export var step_interval_walk := 0.57      
@export var step_interval_run := 0.28     

# --- 节点引用 ---
@onready var animation_controller = $AnimationController
@onready var joystick = $CanvasLayer/Joystick
@onready var mesh = $figure
@onready var head_node = $figure/base/Root/MAllBody/AllBody/MUpBody/UpBody7/UpperBody43/AllHead
@onready var camera_rig = $"../CameraRig"
@onready var sfx_player: AudioStreamPlayer3D = $FootstepPlayer 
@onready var interaction_label = $CanvasLayer/Hud/InteractionHint 
@onready var world_text_node = $CanvasLayer/Hud/WorldText
@onready var col_shape: CollisionShape3D = $CollisionShape3D
@onready var ceiling_cast: ShapeCast3D = $DuckCast 

# --- 内部状态变量 ---

var stamina := 100.0
var current_max_speed := 2.5
var is_running := false
var is_exhausted := false

var wants_to_crouch := false 
var wants_to_sneak := false  
var is_crouching := false    
var is_sneaking := false    

var exhaustion_timer := 0.0
var step_timer := 0.0
var last_target: Interactable = null 

var stand_height: float = 2.0
var crouch_height: float = 1.0
var sneak_height: float = 1.5

func _ready():
	stamina = max_stamina
	add_to_group("root_player") # 自动注册组，确保准星脚本能稳定获取实例
	
	if col_shape and col_shape.shape is CapsuleShape3D:
		stand_height = col_shape.shape.height
		crouch_height = stand_height * 0.5
		sneak_height = stand_height * 0.75
	
	_setup_ui_signals()
	get_node("/root/game_settings").changed.connect(func(): last_target = null)
	for label in [interaction_label, world_text_node]:
		label.add_theme_font_override("font", HINT_FONT)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.hide()
	_warm_up_interaction_hints.call_deferred()

# Hidden controls do not draw. Render the actual hint glyphs offscreen before
# allowing the first target to show a hint (including the post-interaction text).
func _warm_up_interaction_hints() -> void:
	var characters := "[E] 使用 物体 使用过了!"
	for target in get_tree().get_nodes_in_group("interactables"):
		if target is Interactable:
			characters += target.get_hint_warmup_text()
	var unique_characters := ""
	for index in range(characters.length()):
		var character := characters.substr(index, 1)
		if not unique_characters.contains(character):
			unique_characters += character
	_hint_viewport = SubViewport.new()
	_hint_viewport.size = Vector2i(1024, 256)
	_hint_viewport.disable_3d = true
	_hint_viewport.transparent_bg = true
	_hint_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_hint_viewport)
	for source in [interaction_label, world_text_node]:
		# Overlap glyphs in an unseen render target so every glyph is drawn,
		# without delaying hint availability by one frame per character.
		for index in range(unique_characters.length()):
			var warm_label := Label.new()
			warm_label.add_theme_font_override("font", HINT_FONT)
			warm_label.add_theme_font_size_override("font_size", source.get_theme_font_size("font_size"))
			warm_label.text = unique_characters.substr(index, 1)
			_hint_viewport.add_child(warm_label)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_hint_viewport.queue_free()
	_hint_viewport = null
	_hints_ready = true

func _setup_ui_signals():
	if has_node("%First"): %First.pressed.connect(func(): camera_rig.set_camera_mode(true))
	if has_node("%Second"): %Second.pressed.connect(func(): camera_rig.set_camera_mode(false))
	if has_node("%Jump"): get_node("%Jump").gui_input.connect(_on_jump_gui_input)
	if has_node("%run"): get_node("%run").gui_input.connect(_on_run_gui_input)
	if has_node("%use"): get_node("%use").gui_input.connect(_on_use_gui_input)
	if has_node("%duck"): get_node("%duck").gui_input.connect(_on_duck_gui_input)
	if has_node("%shift"): get_node("%shift").gui_input.connect(_on_shift_gui_input)

# --- 输入事件代理 ---
func _on_use_gui_input(event: InputEvent):
	if event is InputEventScreenTouch and event.pressed:
		_interact_action()

func _on_run_gui_input(event: InputEvent):
	if event is InputEventScreenTouch:
		is_running = event.pressed and !is_exhausted

func _on_shift_gui_input(event: InputEvent):
	if event is InputEventScreenTouch:
		wants_to_sneak = event.pressed
		if wants_to_sneak: wants_to_crouch = false

func _on_duck_gui_input(event: InputEvent):
	if event is InputEventScreenTouch:
		wants_to_crouch = event.pressed
		if wants_to_crouch: wants_to_sneak = false

func _on_jump_gui_input(event: InputEvent):
	if event is InputEventScreenTouch and event.pressed:
		_on_jump_pressed()

func _interact_action():
	var target = camera_rig.get_current_interactable()
	if target:
		target.interact(self)
		last_target = null 

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_echo(): return
	if event.is_action_pressed("jump"): _on_jump_pressed()
	if event.is_action_pressed("interact"): _interact_action()
	if event.is_action_pressed("camera_toggle"): camera_rig.set_camera_mode(not camera_rig.is_first_person)
	if event.is_action("sprint"): is_running = event.is_pressed() and not is_exhausted
	if event.is_action("sneak"):
		wants_to_sneak = event.is_pressed()
		if wants_to_sneak: wants_to_crouch = false
	if event.is_action("crouch"):
		wants_to_crouch = event.is_pressed()
		if wants_to_crouch: wants_to_sneak = false

# --- 主物理循环 ---
func _physics_process(delta):
	_handle_interaction_system()
	_update_stance_logic(delta) 
	_update_stamina_system(delta)
	_handle_footstep_audio(delta)
	
	# 物理速度计算
	if is_crouching: current_max_speed = crouch_speed
	elif is_sneaking: current_max_speed = sneak_speed
	elif is_running and !is_exhausted: current_max_speed = run_speed
	else: current_max_speed = walk_speed
		
	var keyboard_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var input_dir = keyboard_dir if keyboard_dir.length() > 0.05 else joystick.input_vector
	var target_dir = Vector3.ZERO
	var horizontal_vel = Vector3(velocity.x, 0, velocity.z)
	
	if input_dir.length() > 0.05:
		var cam_basis = camera_rig.global_transform.basis
		var forward = Vector3(-cam_basis.z.x, 0, -cam_basis.z.z).normalized()
		var right = Vector3(cam_basis.x.x, 0, cam_basis.x.z).normalized()
		target_dir = (right * input_dir.x - forward * input_dir.y).limit_length(1.0)
		
		if camera_rig.is_first_person: 
			mesh.rotation.y = camera_rig.rotation.y + PI
		else: 
			_rotate_mesh_towards(target_dir, delta)
	elif camera_rig.is_first_person:
		mesh.rotation.y = camera_rig.rotation.y + PI

	# 应用运动平滑插值（帧率无关形式）
	var curr_accel = acceleration if target_dir.length() > 0 else friction
	var air_control = 1.0 if is_on_floor() else 0.3
	horizontal_vel = horizontal_vel.lerp(target_dir * current_max_speed, 1.0 - exp(-curr_accel * air_control * delta))
	
	velocity.x = horizontal_vel.x
	velocity.z = horizontal_vel.z
	if not is_on_floor(): velocity += get_gravity() * delta
	
	var was_grounded := is_on_floor()
	move_and_slide()
	animation_controller.update_locomotion(
		is_on_floor(), get_real_velocity(), is_crouching, is_sneaking,
		is_running and not is_exhausted
	)
	# 使用本次移动后的地面状态，避免落地检测被上一帧缓存吞掉。
	if is_on_floor() and not was_grounded:
		if land_sound.size() > 0: _play_sfx(land_sound.pick_random(), -2.0, 0.9)

# --- 内部核心逻辑模块 ---

func _update_stamina_system(delta: float):
	if is_exhausted:
		exhaustion_timer -= delta
		if exhaustion_timer <= 0: is_exhausted = false
	
	if is_running and !is_exhausted and velocity.length() > 0.5 and is_on_floor():
		stamina -= run_cost * delta
		if stamina <= 0: _enter_exhaustion()
	elif stamina < max_stamina:
		stamina += recover_rate * delta
	stamina = clamp(stamina, 0, max_stamina)

func _handle_footstep_audio(delta: float):
	var horizontal_vel = Vector3(velocity.x, 0, velocity.z)
	if is_on_floor() and horizontal_vel.length() > 0.5:
		step_timer -= delta
		if step_timer <= 0:
			if is_running: step_timer = step_interval_run
			elif is_sneaking or is_crouching: step_timer = step_interval_walk * 1.5
			else: step_timer = step_interval_walk
			
			var vol = -5.0 if !is_running else 0.0
			if is_sneaking or is_crouching: vol = -12.0
			if step_sounds.size() > 0: _play_sfx(step_sounds.pick_random(), vol, 1.0)

func _update_stance_logic(delta: float):
	var can_stand_up = !_is_ceiling_blocked(stand_height + 0.1)
	
	# 状态维持与物理锁死
	if !wants_to_crouch and is_crouching:
		is_crouching = !can_stand_up
	elif !wants_to_sneak and is_sneaking:
		is_sneaking = !can_stand_up
	else:
		is_crouching = wants_to_crouch
		is_sneaking = wants_to_sneak

	var target_h = stand_height
	if is_crouching: target_h = crouch_height
	elif is_sneaking: target_h = sneak_height
	
	# 碰撞体高度平滑解算（防止硬着陆或硬穿模）
	if col_shape and col_shape.shape is CapsuleShape3D:
		var next_h = lerp(col_shape.shape.height, target_h, 1.0 - exp(-12.0 * delta))
		if next_h > col_shape.shape.height and !can_stand_up:
			pass 
		else:
			col_shape.shape.height = next_h
			col_shape.position.y = next_h / 2.0 
		
	# 动态传参至弹簧臂相机
	var cam_offset = 0.0
	if is_crouching: cam_offset = camera_rig.crouch_height_drop
	elif is_sneaking: cam_offset = camera_rig.sneak_height_drop
	camera_rig.set_stance_offset(cam_offset)

func _is_ceiling_blocked(check_height: float) -> bool:
	if !ceiling_cast: return false
	ceiling_cast.force_shapecast_update()
	return ceiling_cast.is_colliding()

func _on_jump_pressed():
	if is_crouching or !is_on_floor() or is_exhausted: return
	if _is_ceiling_blocked(stand_height): return

	var jump_power = 1.0
	if stamina < 30: jump_power = 0.4 
	elif stamina < 60: jump_power = 0.7
	
	velocity.y = base_jump_velocity * jump_power
	stamina -= jump_cost
	
	if stamina <= 0: _enter_exhaustion()

func _enter_exhaustion():
	is_exhausted = true
	is_running = false
	exhaustion_timer = rest_time

func update_mesh_visibility(is_fp: bool):
	if !head_node: return
	var setting = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if is_fp else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if head_node is GeometryInstance3D:
		head_node.cast_shadow = setting
	else:
		for child in head_node.find_children("*", "GeometryInstance3D"):
			child.cast_shadow = setting

func _play_sfx(stream: AudioStream, vol: float, pitch: float):
	if stream:
		sfx_player.stream = stream
		sfx_player.volume_db = vol
		sfx_player.pitch_scale = pitch + randf_range(-0.05, 0.05)
		sfx_player.play()

func _rotate_mesh_towards(direction: Vector3, delta: float):
	var target_angle = atan2(direction.x, direction.z)
	mesh.rotation.y = lerp_angle(mesh.rotation.y, target_angle, 1.0 - exp(-rotation_speed * delta))

func _handle_interaction_system():
	if not _hints_ready:
		return
	var target = camera_rig.get_current_interactable()
	if target:
		if target != last_target:
			interaction_label.text = target.get_prompt()
			world_text_node.text = target.item_name
			interaction_label.visible = true
			last_target = target
		
		if camera_rig.camera.is_position_behind(target.global_position):
			world_text_node.visible = false 
		else:
			world_text_node.visible = true
			var screen_pos = camera_rig.camera.unproject_position(target.global_position)
			world_text_node.global_position = screen_pos - (world_text_node.size / 2)
	else:
		interaction_label.hide()
		world_text_node.hide()
		last_target = null
