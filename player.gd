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
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var walk_phase := 0.0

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
	_build_character()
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
		_animate(d, 0.0)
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
	_animate(d, Vector2(velocity.x, velocity.z).length())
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

func _mat(c: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mesh.material = mat
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	return c

func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s

func _boxm(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

# Personaje hecho de piezas simples; mira hacia -Z
func _build_character():
	var skin := _mat(Color(0.87, 0.68, 0.53))
	var shirt := _mat(Color(0.85, 0.35, 0.12))
	var pants := _mat(Color(0.15, 0.2, 0.32))
	var shoes := _mat(Color(0.12, 0.12, 0.12))
	var hair := _mat(Color(0.18, 0.11, 0.07))
	var dark := _mat(Color(0.05, 0.05, 0.05), 0.3)
	var bag := _mat(Color(0.25, 0.32, 0.2))
	# Cadera y torso
	_part(model, _boxm(Vector3(0.36, 0.18, 0.22)), Vector3(0, 0.96, 0), pants)
	_part(model, _boxm(Vector3(0.42, 0.55, 0.24)), Vector3(0, 1.32, 0), shirt)
	_part(model, _boxm(Vector3(0.3, 0.36, 0.14)), Vector3(0, 1.32, 0.18), bag)
	# Cuello y cabeza
	_part(model, _capsule(0.06, 0.16), Vector3(0, 1.64, 0), skin)
	_part(model, _sphere(0.15), Vector3(0, 1.8, 0), skin)
	var cap := SphereMesh.new()
	cap.radius = 0.16
	cap.height = 0.16
	cap.is_hemisphere = true
	_part(model, cap, Vector3(0, 1.86, 0.02), hair)
	_part(model, _sphere(0.022), Vector3(-0.055, 1.79, -0.135), dark)
	_part(model, _sphere(0.022), Vector3(0.055, 1.79, -0.135), dark)
	# Piernas: el pivote esta en la cadera para poder balancearlas
	leg_l = _limb(Vector3(-0.1, 0.92, 0), 0.08, 0.9, pants)
	leg_r = _limb(Vector3(0.1, 0.92, 0), 0.08, 0.9, pants)
	_part(leg_l, _boxm(Vector3(0.13, 0.09, 0.26)), Vector3(0, -0.88, -0.05), shoes)
	_part(leg_r, _boxm(Vector3(0.13, 0.09, 0.26)), Vector3(0, -0.88, -0.05), shoes)
	# Brazos: pivote en el hombro, mano al final
	arm_l = _limb(Vector3(-0.27, 1.54, 0), 0.06, 0.6, shirt)
	arm_r = _limb(Vector3(0.27, 1.54, 0), 0.06, 0.6, shirt)
	_part(arm_l, _sphere(0.065), Vector3(0, -0.62, 0), skin)
	_part(arm_r, _sphere(0.065), Vector3(0, -0.62, 0), skin)

func _limb(pivot_pos: Vector3, r: float, length: float, mat: Material) -> Node3D:
	var j := Node3D.new()
	j.position = pivot_pos
	model.add_child(j)
	_part(j, _capsule(r, length), Vector3(0, -length / 2.0, 0), mat)
	return j

# Animacion por codigo: caminar, saltar y colgarse
func _animate(d: float, speed: float):
	var tl := 0.0
	var tr := 0.0
	var al := 0.0
	var ar := 0.0
	if hanging:
		al = PI - 0.25
		ar = PI - 0.25
		tl = -0.25
		tr = 0.1
	elif not is_on_floor():
		tl = -0.6
		tr = 0.3
		al = 2.2
		ar = 2.2
	elif speed > 0.1:
		walk_phase += d * speed * 1.8
		var swing: float = sin(walk_phase) * clamp(speed / SPRINT, 0.4, 1.0) * 0.9
		tl = swing
		tr = -swing
		al = -swing * 0.8
		ar = swing * 0.8
	else:
		walk_phase = 0.0
	var k: float = clamp(14.0 * d, 0.0, 1.0)
	leg_l.rotation.x = lerp(leg_l.rotation.x, tl, k)
	leg_r.rotation.x = lerp(leg_r.rotation.x, tr, k)
	arm_l.rotation.x = lerp(arm_l.rotation.x, al, k)
	arm_r.rotation.x = lerp(arm_r.rotation.x, ar, k)
	arm_l.rotation.z = lerp(arm_l.rotation.z, -0.12 if not hanging else 0.0, k)
	arm_r.rotation.z = lerp(arm_r.rotation.z, 0.12 if not hanging else 0.0, k)
