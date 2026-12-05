extends Node3D

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D.get_child(0)

# --- 基础配置 ---
@export_group("Sensitivity")
@export var horizontal_sensitivity := 0.005 
@export var vertical_sensitivity := 0.004   
@export var rotation_damping := 25.0        
@export var vertical_clamp := Vector2(-1.2, 1.45) 

@export_group("Follow & Heights")
@export var move_damping := 20.0            
@export var player: CharacterBody3D
@export var height_1p := 1.35          
@export var height_3p := 1.25          
@export var forward_offset_1p := 0.12   

@export var transition_speed := 12.0 # 提高参数配合指数级插值解算
@export var crouch_height_drop := 0.6  
@export var sneak_height_drop := 0.3   

@export_group("1P Effects")
@export var base_fov := 95.0
@export var fov_stretch := 8.0        
@export var bob_freq := 4.0          
@export var bob_amp := 0.04           
@export var lean_amount := 0.006       
@export var land_dip_strength := 5.15      
@export var land_dip_speed := 15.0        

@export_group("Zoom")
@export var min_spring_length := 0.0
@export var max_spring_length := 5.0
@export var zoom_smoothing := 15.0

# --- 内部变量 ---
var target_y_rot := 0.0
var target_x_rot := 0.0
var target_spring_length := 3.5
var current_height := 1.25
var current_forward_offset := 0.0
var is_first_person := false
var bob_time := 0.0
var land_offset := 0.0
var was_on_floor_last_frame := true
var vertical_momentum := 0.0 
var stance_height_offset := 0.0 

@export var interact_range := 2.5 

var touch_points: Dictionary = {} 
var rotation_touch_index: int = -1 
var zoom_touch_indices: Array = [] 
var last_pinch_distance: float = 0.0

func _ready():
	top_level = true 
	target_y_rot = rotation.y
	target_x_rot = spring_arm.rotation.x
	target_spring_length = spring_arm.spring_length
	if player:
		spring_arm.add_excluded_object(player.get_rid())
		current_height = height_3p
		global_position = player.global_position + Vector3.UP * current_height
	_apply_camera_mode(target_spring_length <= 0.2)
	var settings = get_node("/root/game_settings")
	settings.changed.connect(_apply_settings)
	_apply_settings()

func _apply_settings() -> void:
	var settings = get_node("/root/game_settings")
	base_fov = settings.values.fov
	horizontal_sensitivity = 0.005 * settings.values.horizontal
	vertical_sensitivity = 0.004 * settings.values.vertical
	camera.fov = base_fov

func set_camera_mode(fp: bool):
	target_spring_length = 0.0 if fp else 3.5
	_apply_camera_mode(fp)

func _apply_camera_mode(fp: bool) -> void:
	is_first_person = fp
	if fp:
		spring_arm.spring_length = 0.0
	if player and player.has_method("update_mesh_visibility"): 
		player.update_mesh_visibility(fp)

func set_stance_offset(offset: float):
	stance_height_offset = offset

func _physics_process(delta):
	if !player: return
	
	var base_target_h = height_1p if is_first_person else height_3p
	var target_h = base_target_h - stance_height_offset
	var target_f = forward_offset_1p if is_first_person else 0.0
	
	# 统一使用 1.0 - exp(-rate * delta) 实现完美的帧率无关性
	var t_weight = 1.0 - exp(-transition_speed * delta)
	current_height = lerp(current_height, target_h, t_weight)
	current_forward_offset = lerp(current_forward_offset, target_f, t_weight)
	
	_handle_impact_logic(delta)
	
	var forward_dir = Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	var offset_vector = Vector3(0, current_height - land_offset, 0) + (forward_dir * current_forward_offset)
	var target_pos = player.global_position + offset_vector
	
	if is_first_person:
		global_position = target_pos 
		var speed = Vector2(player.velocity.x, player.velocity.z).length()
		camera.fov = lerp(camera.fov, base_fov + (speed / 5.0) * fov_stretch, 1.0 - exp(-4.0 * delta))
		
		if player.is_on_floor() and speed > 0.2:
			bob_time += delta * speed * bob_freq
			global_position.y += sin(bob_time) * bob_amp
			
		var local_vel = global_transform.basis.inverse() * player.velocity
		rotation.z = lerp_angle(rotation.z, -local_vel.x * lean_amount, 1.0 - exp(-10.0 * delta))
	else:
		global_position = global_position.lerp(target_pos, 1.0 - exp(-move_damping * delta))
		rotation.z = lerp_angle(rotation.z, 0.0, 1.0 - exp(-10.0 * delta))
		camera.fov = lerp(camera.fov, base_fov, 1.0 - exp(-5.0 * delta))

	var rot_weight = 1.0 - exp(-rotation_damping * delta)
	rotation.y = lerp_angle(rotation.y, target_y_rot, rot_weight)
	
	var pitch_impact = clamp(land_offset * 0.5, -0.1, 0.2)
	spring_arm.rotation.x = lerp(spring_arm.rotation.x, target_x_rot + pitch_impact, rot_weight)
	spring_arm.spring_length = 0.0 if is_first_person else lerp(spring_arm.spring_length, target_spring_length, 1.0 - exp(-zoom_smoothing * delta))
	
	# 视角单/三人称自动无缝过界切换
	if !is_first_person and target_spring_length <= 0.2 and spring_arm.spring_length < 0.2:
		_apply_camera_mode(true)
	elif is_first_person and target_spring_length > 0.4: 
		_apply_camera_mode(false)

func _handle_impact_logic(delta):
	if player.is_on_floor():
		if not was_on_floor_last_frame:
			land_offset = clamp(abs(vertical_momentum) * 0.05, 0.0, land_dip_strength)
		land_offset = lerp(land_offset, 0.0, 1.0 - exp(-land_dip_speed * delta))
	else:
		var air_dip = clamp(-player.velocity.y * 0.02, -0.1, 0.4)
		land_offset = lerp(land_offset, air_dip, 1.0 - exp(-5.0 * delta))
	vertical_momentum = player.velocity.y
	was_on_floor_last_frame = player.is_on_floor()

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			var pause_menu := get_tree().current_scene.get_node_or_null("PauseMenu")
			if pause_menu and pause_menu.blocks_touch(event.position):
				return
			# HUD buttons must not also start camera rotation or pinch zoom.
			var hud = player.get_node_or_null("CanvasLayer/Hud") if is_instance_valid(player) else null
			if hud and hud.is_touch_over_button(event.position):
				return
			if is_instance_valid(player):
				var joystick = player.joystick
				if event.index == joystick.active_touch_index or joystick.is_in_activation_area(event.position):
					return
			touch_points[event.index] = event.position
			if rotation_touch_index == -1 and event.position.x > (get_viewport().get_visible_rect().size.x * 0.3):
				rotation_touch_index = event.index
			_check_pinch_start()
		else:
			touch_points.erase(event.index)
			if event.index == rotation_touch_index: 
				rotation_touch_index = -1
			if event.index in zoom_touch_indices: 
				zoom_touch_indices.clear()
				last_pinch_distance = 0.0
			_check_pinch_start()
			
	elif event is InputEventScreenDrag:
		if touch_points.has(event.index):
			touch_points[event.index] = event.position
		if event.index == rotation_touch_index and zoom_touch_indices.size() < 2:
			target_y_rot -= event.relative.x * horizontal_sensitivity
			target_x_rot -= event.relative.y * vertical_sensitivity
			target_x_rot = clamp(target_x_rot, vertical_clamp.x, vertical_clamp.y)
		if zoom_touch_indices.size() == 2:
			var d = touch_points[zoom_touch_indices[0]].distance_to(touch_points[zoom_touch_indices[1]])
			if last_pinch_distance > 0.0: 
				target_spring_length = clamp(target_spring_length + (last_pinch_distance - d) * 0.01, min_spring_length, max_spring_length)
			last_pinch_distance = d

func _check_pinch_start():
	if touch_points.size() >= 2:
		var k = touch_points.keys()
		if zoom_touch_indices.size() != 2 or not touch_points.has(zoom_touch_indices[0]) or not touch_points.has(zoom_touch_indices[1]):
			zoom_touch_indices = [k[0], k[1]]
			last_pinch_distance = touch_points[k[0]].distance_to(touch_points[k[1]])
	else: 
		zoom_touch_indices.clear()
		last_pinch_distance = 0.0
	
func get_current_interactable() -> Interactable:
	var space_state = get_world_3d().direct_space_state
	var center = get_viewport().get_visible_rect().size / 2
	var from = camera.project_ray_origin(center)
	var to = from + camera.project_ray_normal(center) * interact_range
	
	var query = PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true 
	query.collide_with_bodies = true 
	if player: query.exclude = [player.get_rid()] 

	var result = space_state.intersect_ray(query)
	if result and result.collider is Interactable:
		return result.collider
	return null
