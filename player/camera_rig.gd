extends Node3D
# Camara en tercera persona: pivote que sigue al personaje con algo de retraso
# y un SpringArm3D que acorta el brazo si hay una pared entre el personaje y la camara.

var yaw := 0.0
var pitch := -0.3
var target: Node3D
@onready var arm: SpringArm3D = $SpringArm3D

func setup(p: CollisionObject3D):
	target = p
	global_position = p.global_position + Vector3(0, 1.5, 0)
	arm.add_excluded_object(p.get_rid())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e):
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.004
		pitch = clamp(pitch - e.relative.y * 0.004, -1.2, 0.5)
	elif e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func follow(d: float):
	var goal := target.global_position + Vector3(0, 1.5, 0)
	var p := global_position
	var kh: float = clamp(12.0 * d, 0.0, 1.0)
	var kv: float = clamp(7.0 * d, 0.0, 1.0)
	global_position = Vector3(lerp(p.x, goal.x, kh), lerp(p.y, goal.y, kv), lerp(p.z, goal.z, kh))
	rotation = Vector3(pitch, yaw, 0)
