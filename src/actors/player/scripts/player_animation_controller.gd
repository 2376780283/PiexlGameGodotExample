extends Node
## 只接收物理结果与有效姿态，不读取输入，也不修改玩家运动。
## 在 move_and_slide() 后调用 update_locomotion()。

signal state_changed(previous_state: StringName, next_state: StringName)

const IDLE: StringName = &"idle"
const WALK: StringName = &"walk"
const RUN: StringName = &"run"
const CROUCH_IDLE: StringName = &"crouch_idle"
const CROUCH_WALK: StringName = &"crouch_walk"
const SNEAK_IDLE: StringName = &"sneak_idle"
const SNEAK_WALK: StringName = &"sneak_walk"
const JUMP: StringName = &"jump"
const PLAYBACK_PATH: StringName = &"parameters/StateMachine/playback"

@export_node_path("AnimationTree") var animation_tree_path := NodePath("../AnimationTree")
## 使用不同的起步/停步阈值，避免低速时在移动和待机之间抖动。
@export_range(0.01, 1.0, 0.01) var move_start_speed: float = 0.15
@export_range(0.0, 1.0, 0.01) var move_stop_speed: float = 0.08

var current_state: StringName = &""
var _is_moving: bool = false
var _playback: AnimationNodeStateMachinePlayback

@onready var _animation_tree: AnimationTree = get_node_or_null(animation_tree_path) as AnimationTree


func _ready() -> void:
	if _animation_tree == null:
		push_error("PlayerAnimationController: 找不到 AnimationTree。")
		return
	_playback = _animation_tree.get(PLAYBACK_PATH) as AnimationNodeStateMachinePlayback
	if _playback == null:
		push_error("PlayerAnimationController: 找不到 StateMachine/playback。")
		return
	_animation_tree.active = true
	_playback.start(IDLE)
	current_state = IDLE


func update_locomotion(
	grounded: bool,
	real_velocity: Vector3,
	crouching: bool,
	sneaking: bool,
	running: bool
) -> void:
	if _playback == null:
		return
	var speed := Vector2(real_velocity.x, real_velocity.z).length()
	var stop_speed := minf(move_stop_speed, move_start_speed)
	if _is_moving:
		_is_moving = speed > stop_speed
	else:
		_is_moving = speed > move_start_speed

	var next_state := select_state(grounded, _is_moving, crouching, sneaking, running)
	# 缓存目标状态，而非在混合途中反复 travel，避免重置切换路径。
	if next_state == current_state and _playback.is_playing():
		return
	var previous_state := current_state
	if _playback.is_playing():
		_playback.travel(next_state)
	else:
		_playback.start(next_state)
	current_state = next_state
	state_changed.emit(previous_state, next_state)


static func select_state(
	grounded: bool,
	moving: bool,
	crouching: bool,
	sneaking: bool,
	running: bool
) -> StringName:
	# 空中优先，其次下蹲、潜行，最后才是站立走/跑。
	if not grounded:
		return JUMP
	if crouching:
		return CROUCH_WALK if moving else CROUCH_IDLE
	if sneaking:
		return SNEAK_WALK if moving else SNEAK_IDLE
	if not moving:
		return IDLE
	return RUN if running else WALK
