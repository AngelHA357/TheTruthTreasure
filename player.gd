extends CharacterBody3D
# WASD moverse, Shift correr, Espacio saltar o trepar, S o Ctrl soltarse, A/D moverse colgado, Esc soltar el mouse.

const SPEED = 5.0
const SPRINT = 8.0
const JUMP = 5.5
const GRAV = 14.0

var yaw := 0.0
var pitch := -0.3
var hanging := false
var ledge_top := Vector3.ZERO
var drop_timer := 0.0
var jump_was := false
var pivot: Node3D
var model: Node3D
var wall_ray: RayCast3D
var top_ray: RayCast3D

func _ready():
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	model = Node3D.new()
	add_child(model)
	var body := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.35
	cm.height = 1.8
	body.mesh = cm
	body.position.y = 0.9
	model.add_child(body)
	var nose := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.2, 0.2, 0.3)
	nose.mesh = bm
	nose.position = Vector3(0, 1.5, -0.35)
	model.add_child(nose)
	# Rayo al pecho (hay pared?) y rayo desde arriba (hay borde para agarrarse?)
	wall_ray = RayCast3D.new()
	wall_ray.position.y = 1.6
	wall_ray.target_position = Vector3(0, 0, -0.7)
	model.add_child(wall_ray)
	top_ray = RayCast3D.new()
	top_ray.position = Vector3(0, 2.3, -0.6)
	top_ray.target_position = Vector3(0, -0.8, 0)
	model.add_child(top_ray)
	wall_ray.add_exception(self)
	top_ray.add_exception(self)
	pivot = Node3D.new()
	pivot.position.y = 1.5
	add_child(pivot)
	var arm := SpringArm3D.new()
	arm.spring_length = 4.0
	arm.add_excluded_object(get_rid())
	pivot.add_child(arm)
	arm.add_child(Camera3D.new())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e):
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.004
		pitch = clamp(pitch - e.relative.y * 0.004, -1.2, 0.5)
	elif e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)

func _physics_process(d: float):
	pivot.rotation = Vector3(pitch, yaw, 0)
	var jp := key(KEY_SPACE)
	var jump := jp and not jump_was
	jump_was = jp
	if hanging:
		_hang(jump, d)
		return
	if not is_on_floor():
		velocity.y -= GRAV * d
	elif jump:
		velocity.y = JUMP
	var input := Vector3(float(key(KEY_D)) - float(key(KEY_A)), 0, float(key(KEY_S)) - float(key(KEY_W)))
	var dir := input.rotated(Vector3.UP, yaw).normalized()
	var sp := SPRINT if key(KEY_SHIFT) else SPEED
	velocity.x = dir.x * sp
	velocity.z = dir.z * sp
	if dir.length() > 0.1:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), 12 * d)
	move_and_slide()
	drop_timer -= d
	if not is_on_floor() and drop_timer <= 0 and wall_ray.is_colliding() and top_ray.is_colliding():
		hanging = true
		ledge_top = top_ray.get_collision_point()
		global_position.y = ledge_top.y - 2.0
		velocity = Vector3.ZERO

func _hang(jump: bool, d: float):
	var fwd := -model.global_transform.basis.z
	if jump:
		hanging = false
		global_position = ledge_top + fwd * 0.4 + Vector3.UP * 0.05
		velocity = Vector3.ZERO
		return
	if key(KEY_S) or key(KEY_CTRL):
		hanging = false
		drop_timer = 0.4
		return
	var side := float(key(KEY_D)) - float(key(KEY_A))
	velocity = model.global_transform.basis.x * side * 1.5
	move_and_slide()
	if top_ray.is_colliding() and wall_ray.is_colliding():
		ledge_top = top_ray.get_collision_point()
	else:
		# Se acabo el borde: regresa un paso
		global_position -= velocity * d
