extends CharacterBody3D

# =========================================================
# 生物感 AI - 完整版
# =========================================================

enum State {
	IDLE,
	WANDER,
	ALERT,
	CHASE,
	SEARCH,
	REST
}

var state = State.IDLE


# ================= 参数 =================

@export_group("Target")
@export var player_path: NodePath


@export_group("Movement")
@export var walk_speed := 2.0
@export var chase_speed := 4.5
@export var acceleration := 8.0
@export var rotation_speed := 7.0


@export_group("Vision")
@export var view_distance := 15.0
@export var view_angle := 90.0


@export_group("Wander")
@export var wander_radius := 12.0
@export var idle_time := Vector2(2.0, 4.0)


@export_group("Biology")
@export var stamina_max := 100.0
@export var stamina_cost := 25.0
@export var stamina_recover := 18.0
@export var chase_probability := 0.75


@export_group("Memory")
@export var memory_duration := 3.0



# ================= 节点 =================

@onready var nav: NavigationAgent3D = $NavigationAgent3D
@onready var timer: Timer = $Timer
@onready var eye: RayCast3D = $EyeRay
@onready var player: Node3D = get_node(player_path)



# ================= 内部变量 =================

var stamina := 100.0
var wander_target: Vector3
var alert_time := 0.0

var last_seen_pos: Vector3
var memory_time := 0.0



# =========================================================
# Ready
# =========================================================

func _ready():
	timer.timeout.connect(_on_wander_timeout)
	_enter_idle()



# =========================================================
# Physics
# =========================================================

func _physics_process(delta):

	if not player:
		return

	_update_stamina(delta)

	match state:

		State.IDLE:
			_idle_update()

		State.WANDER:
			_wander_update(delta)

		State.ALERT:
			_alert_update(delta)

		State.CHASE:
			_chase_update(delta)

		State.SEARCH:
			_search_update(delta)

		State.REST:
			_rest_update()



# =========================================================
# ================= 感知系统 =================
# =========================================================

func can_see_player() -> bool:
	var to_player = player.global_position - global_position

	if to_player.length() > view_distance:
		return false

	var forward = -transform.basis.z
	var angle = rad_to_deg(acos(forward.dot(to_player.normalized())))

	if angle > view_angle * 0.5:
		return false

	eye.target_position = to_player
	eye.force_raycast_update()

	return eye.get_collider() == player



# =========================================================
# ================= 状态逻辑 =================
# =========================================================

# ---------- IDLE ----------

func _enter_idle():
	state = State.IDLE
	velocity = Vector3.ZERO
	timer.start(randf_range(idle_time.x, idle_time.y))


func _idle_update():
	if can_see_player():
		_enter_alert()



# ---------- WANDER ----------

func _enter_wander():
	state = State.WANDER
	_pick_wander_point()


func _wander_update(delta):
	if can_see_player():
		_enter_alert()
		return

	nav.target_position = wander_target
	_move_to_target(walk_speed, delta)


func _pick_wander_point():
	var map = nav.get_navigation_map()

	var offset = Vector3(
		randf_range(-wander_radius, wander_radius),
		0,
		randf_range(-wander_radius, wander_radius)
	)

	wander_target = NavigationServer3D.map_get_closest_point(map, global_position + offset)



# ---------- ALERT（观察/犹豫） ----------

func _enter_alert():
	state = State.ALERT
	alert_time = randf_range(0.8, 1.6)
	velocity = Vector3.ZERO


func _alert_update(delta):

	look_at(player.global_position)

	alert_time -= delta

	if alert_time > 0:
		return

	# 概率决定是否追击（关键）
	if randf() < chase_probability and stamina > 20:
		_enter_chase()
	else:
		_enter_wander()



# ---------- CHASE ----------

func _enter_chase():
	state = State.CHASE


func _chase_update(delta):

	if can_see_player():
		last_seen_pos = player.global_position
		memory_time = memory_duration
	else:
		memory_time -= delta
		if memory_time <= 0:
			_enter_wander()
			return

	if stamina <= 0:
		_enter_rest()
		return

	nav.target_position = last_seen_pos
	_move_to_target(chase_speed, delta)

	stamina -= stamina_cost * delta



# ---------- SEARCH（失去目标后搜索） ----------

func _enter_search():
	state = State.SEARCH


func _search_update(delta):
	nav.target_position = last_seen_pos
	_move_to_target(walk_speed, delta)



# ---------- REST ----------

func _enter_rest():
	state = State.REST
	velocity = Vector3.ZERO


func _rest_update():
	if stamina > stamina_max * 0.8:
		_enter_idle()



# =========================================================
# ================= 通用移动 =================
# =========================================================

func _move_to_target(speed, delta):

	var next_pos = nav.get_next_path_position()
	var dir = (next_pos - global_position).normalized()

	velocity = velocity.lerp(dir * speed, acceleration * delta)

	if dir.length() > 0.01:
		var look = Basis().looking_at(dir, Vector3.UP)
		basis = basis.slerp(look, rotation_speed * delta)

	move_and_slide()



# =========================================================
# ================= 体力恢复 =================
# =========================================================

func _update_stamina(delta):
	if state != State.CHASE:
		stamina += stamina_recover * delta
	stamina = clamp(stamina, 0, stamina_max)



# =========================================================
# Timer
# =========================================================

func _on_wander_timeout():
	if state == State.IDLE:
		_enter_wander()
