extends Node3D
# Camara en tercera persona:
#   CameraPivot (este nodo) sigue al personaje con algo de retraso y gira con el mouse.
#   SpringArm3D lanza una esfera desde el pivote hacia atras; si choca con una pared,
#   acorta el brazo en ese mismo cuadro, asi la camara nunca queda detras de una pared.
#   Cuando la pared deja de estorbar, el brazo vuelve a su largo poco a poco (sin saltos).
#   La esfera (no un rayo) evita que el plano cercano de la camara se meta en la pared.
#   Hombro: el brazo sale un poco a la derecha del personaje, como en las aventuras de referencia.

const ARM_LENGTH := 4.0
const ARM_RETURN := 3.0     # m/s con que el brazo vuelve a alargarse
const SHOULDER := 0.35      # desplazamiento a la derecha del pivote
const HEIGHT := 1.5
const SENSITIVITY := 0.004
const PIVOT_CLEARANCE := 0.32   # el pivote se mantiene a esta distancia de las paredes

var yaw := 0.0
var pitch := -0.3
var target: CollisionObject3D
var arm_len := ARM_LENGTH
@onready var arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

func setup(p: CollisionObject3D):
	target = p
	global_position = p.global_position + Vector3(0, HEIGHT, 0)
	arm.add_excluded_object(p.get_rid())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e):
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * SENSITIVITY
		pitch = clamp(pitch - e.relative.y * SENSITIVITY, -1.2, 0.5)
	elif e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func follow(d: float):
	var goal := target.global_position + Vector3(0, HEIGHT, 0)
	var p := global_position
	var kh: float = clamp(12.0 * d, 0.0, 1.0)
	var kv: float = clamp(7.0 * d, 0.0, 1.0)
	global_position = Vector3(lerp(p.x, goal.x, kh), lerp(p.y, goal.y, kv), lerp(p.z, goal.z, kh))
	_push_out_of_walls()
	rotation = Vector3(pitch, yaw, 0)
	_place_shoulder()
	# El brazo se acorta al instante (lo hace el SpringArm3D) y se alarga despacio
	arm.force_update_transform()
	var hit := _arm_hit_length()
	arm_len = min(move_toward(arm_len, ARM_LENGTH, ARM_RETURN * d), hit)
	arm.spring_length = arm_len

# Colgado o pegado a una pared, el pivote queda muy cerca del muro: lo separa un poco
func _push_out_of_walls():
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = PIVOT_CLEARANCE
	q.shape = sphere
	q.exclude = [target.get_rid()]
	for i in 3:
		q.transform = Transform3D(Basis(), global_position)
		var info := space.get_rest_info(q)
		if info.is_empty():
			return
		var n: Vector3 = info.normal
		var depth: float = PIVOT_CLEARANCE - (global_position - info.point).dot(n)
		global_position += n * (max(depth, 0.0) + 0.01)

# Mueve el origen del brazo hacia el hombro derecho, sin meterlo en una pared
func _place_shoulder():
	var right := global_transform.basis.x
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + right * (SHOULDER + PIVOT_CLEARANCE))
	q.exclude = [target.get_rid()]
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var off := SHOULDER
	if not r.is_empty():
		off = clamp(global_position.distance_to(r.position) - PIVOT_CLEARANCE, 0.0, SHOULDER)
	arm.position = Vector3(off, 0, 0)

# Largo libre del brazo a su largo completo (mismo barrido que hace el SpringArm3D)
func _arm_hit_length() -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = arm.shape
	q.transform = Transform3D(Basis(), arm.global_position)
	q.motion = arm.global_transform.basis.z * ARM_LENGTH
	q.exclude = [target.get_rid()]
	var res := space.cast_motion(q)
	return max(ARM_LENGTH * res[0] - arm.margin, 0.0) if res[0] < 1.0 else ARM_LENGTH
