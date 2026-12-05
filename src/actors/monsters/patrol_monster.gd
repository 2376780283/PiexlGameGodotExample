extends CharacterBody3D
class_name Monster


# =====================================================
# 参数
# =====================================================

@export var player_path: NodePath

@export_group("Move")
@export var walk_speed := 2.0
@export var chase_speed := 4.5
@export var acceleration := 10.0
@export var rotation_speed := 8.0
@export var gravity := 20.0

@export_group("Vision")
@export var view_distance := 15.0
@export var view_angle := 90.0
@export var vision_mask := 1   # ⭐ 射线层（建议和玩家一致）

@export_group("Wander")
@export var wander_radius := 12.0

@export_group("Stamina")
@export var stamina_max := 100.0
@export var stamina_cost := 8.0
@export var stamina_recover := 15.0


# =====================================================
# 节点
# =====================================================

@onready var nav: NavigationAgent3D = $NavigationAgent3D
@onready var player: Node3D = get_node_or_null(player_path)


# =====================================================
# 内部变量
# =====================================================

var stamina := 100.0
var state: State
var states = {}

var space_state: PhysicsDirectSpaceState3D


# =====================================================
# 生命周期
# =====================================================

func _ready():

	if not player:
		push_error("Monster: player_path 未设置")
		return

	space_state = get_world_3d().direct_space_state

	states.idle = IdleState.new(self)
	states.wander = WanderState.new(self)
	states.chase = ChaseState.new(self)
	states.rest = RestState.new(self)

	change_state("idle")


func _physics_process(delta):

	_apply_gravity(delta)
	_update_stamina(delta)

	state.update(delta)

	move_and_slide()


# =====================================================
# 状态切换
# =====================================================

func change_state(name: String):

	if state:
		state.exit()

	state = states[name]
	state.enter()


# =====================================================
# 移动
# =====================================================

func move_to(target: Vector3, speed: float, delta: float):

	target.y = global_position.y

	# ⭐ 只在变化时设置（防止路径抖动）
	if nav.target_position != target:
		nav.target_position = target

	var next := nav.get_next_path_position()
	var dir := next - global_position
	dir.y = 0

	if dir.length_squared() < 0.01:
		velocity.x = 0
		velocity.z = 0
		return

	dir = dir.normalized()

	velocity.x = move_toward(velocity.x, dir.x * speed, acceleration * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, acceleration * delta)

	transform.basis = transform.basis.slerp(
		Basis().looking_at(dir, Vector3.UP),
		rotation_speed * delta
	)


# =====================================================
# ⭐⭐⭐ 方案 A：纯代码视觉（核心）
# =====================================================

func can_see_player() -> bool:

	if not player:
		return false

	var origin = global_position + Vector3.UP * 1.5
	var target = player.global_position + Vector3.UP * 1.2
	var to_player = target - origin

	# ---------- 距离 ----------
	var dist = to_player.length()
	if dist > view_distance:
		return false

	# ---------- 角度 ----------
	var forward = -transform.basis.z
	var dot = forward.dot(to_player.normalized())
	var cos_half = cos(deg_to_rad(view_angle * 0.5))

	if dot < cos_half:
		return false

	# ---------- 遮挡检测 ----------
	var query = PhysicsRayQueryParameters3D.create(origin, target)
	query.collision_mask = vision_mask
	query.exclude = [self]

	var result = space_state.intersect_ray(query)

	if result.is_empty():
		return false

	return result["collider"] == player


# =====================================================
# 体力
# =====================================================

func _apply_gravity(delta):

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0


func _update_stamina(delta):

	if state.id() != "chase":
		stamina += stamina_recover * delta

	stamina = clamp(stamina, 0.0, stamina_max)


func pick_random_wander_point() -> Vector3:

	return global_position + Vector3(
		randf_range(-wander_radius, wander_radius),
		0,
		randf_range(-wander_radius, wander_radius)
	)


# =====================================================
# 状态系统
# =====================================================

class State:
	var monster
	func _init(m): monster = m
	func enter(): pass
	func update(delta): pass
	func exit(): pass
	func id() -> String: return "base"


# ================= Idle =================

class IdleState extends State:

	var timer := 0.0

	func id(): return "idle"

	func enter():
		timer = randf_range(2.0, 4.0)
		monster.velocity.x = 0
		monster.velocity.z = 0

	func update(delta):

		if monster.can_see_player():
			monster.change_state("chase")
			return

		timer -= delta
		if timer <= 0:
			monster.change_state("wander")


# ================= Wander =================

class WanderState extends State:

	var target: Vector3

	func id(): return "wander"

	func enter():
		target = monster.pick_random_wander_point()

	func update(delta):

		if monster.can_see_player():
			monster.change_state("chase")
			return

		monster.move_to(target, monster.walk_speed, delta)

		if monster.global_position.distance_to(target) < 1.0:
			target = monster.pick_random_wander_point()


# ================= Chase =================

class ChaseState extends State:

	func id(): return "chase"

	func update(delta):

		if monster.stamina <= 0.1:
			monster.change_state("rest")
			return

		monster.move_to(
			monster.player.global_position,
			monster.chase_speed,
			delta
		)

		monster.stamina -= monster.stamina_cost * delta


# ================= Rest =================

class RestState extends State:

	func id(): return "rest"

	func enter():
		monster.velocity.x = 0
		monster.velocity.z = 0

	func update(delta):

		if monster.stamina > monster.stamina_max * 0.8:
			monster.change_state("idle")
