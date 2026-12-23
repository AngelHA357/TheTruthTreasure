extends SkeletonModifier3D
# IK de piernas: corre despues del AnimationTree.
#   Modo suelo: cada pie busca el suelo debajo (escalones, orillas) y la cadera baja si un pie
#   tiene que llegar mas abajo. En suelo plano no cambia nada.
#   Modo objetivo: los pies van a un punto dado (apoyados en la pared al colgarse o al subir).
# El pie conserva la orientacion que traia de la animacion (no se tuerce al doblar la rodilla).

const TwoBone = preload("res://player/ik/two_bone.gd")
const MAX_STEP := 0.35     # cuanto puede subir o bajar un pie para alcanzar el suelo

@export var pelvis := "spine"
@export var thigh := "thigh"   # + ".L" / ".R"
@export var shin := "shin"
@export var foot := "foot"

enum Mode { OFF, GROUND, TARGET }
var mode := Mode.OFF
var weight := 0.0
var target_l := Vector3.ZERO     # mundo (modo objetivo)
var target_r := Vector3.ZERO
var pole_dir := Vector3.FORWARD  # mundo: hacia donde apuntan las rodillas
var pole_out := Vector3.ZERO     # mundo: abre las rodillas hacia los lados (hacia la derecha del personaje)
var ground_y := 0.0              # altura del suelo que supone la animacion (pies del cuerpo)
var exclude := []
var b := {}
var pelvis_drop := 0.0
var solved := {"L": Vector3.ZERO, "R": Vector3.ZERO}   # donde quedo cada tobillo (para pruebas)

func _ready():
	var sk := get_skeleton()
	b["pelvis"] = sk.find_bone(pelvis)
	for s in ["L", "R"]:
		b["thigh" + s] = sk.find_bone(thigh + "." + s)
		b["shin" + s] = sk.find_bone(shin + "." + s)
		b["foot" + s] = sk.find_bone(foot + "." + s)

func _process_modification():
	var sk := get_skeleton()
	if sk == null or mode == Mode.OFF or weight <= 0.001:
		pelvis_drop = 0.0
		return
	var xf := sk.global_transform
	var to_sk := xf.affine_inverse()
	var feet := {"L": _tip_world(sk, "L"), "R": _tip_world(sk, "R")}
	var targets := {}
	if mode == Mode.GROUND:
		var deltas := {}
		for s in ["L", "R"]:
			deltas[s] = _ground_delta(feet[s])
		var drop: float = min(0.0, min(deltas.L, deltas.R))
		pelvis_drop = lerp(pelvis_drop, drop, 0.3)
		if absf(pelvis_drop) > 0.001:
			_shift_pelvis(sk, Vector3.UP * pelvis_drop * weight)
		for s in ["L", "R"]:
			targets[s] = feet[s] + Vector3.UP * deltas[s]
	else:
		pelvis_drop = 0.0
		targets = {"L": target_l, "R": target_r}
	for s in ["L", "R"]:
		var foot_global := sk.get_bone_global_pose(b["foot" + s])
		var hip: Vector3 = xf * sk.get_bone_global_pose(b["thigh" + s]).origin
		TwoBone.solve(sk, b["thigh" + s], b["shin" + s], b["foot" + s],
			to_sk * targets[s], to_sk * (hip + pole_dir + pole_out * (-1.0 if s == "L" else 1.0)), weight)
		# El pie mantiene su orientacion en el mundo
		var shin_g := sk.get_bone_global_pose(b["shin" + s])
		var local := shin_g.basis.inverse() * foot_global.basis
		sk.set_bone_pose_rotation(b["foot" + s], sk.get_bone_pose_rotation(b["foot" + s]).slerp(local.get_rotation_quaternion(), weight))
		solved[s] = _tip_world(sk, s)

func _tip_world(sk: Skeleton3D, s: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(b["foot" + s]).origin

func _ground_delta(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * MAX_STEP, p - Vector3.UP * (MAX_STEP + 0.3))
	q.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	return clampf(hit.position.y - ground_y, -MAX_STEP, MAX_STEP)

func _shift_pelvis(sk: Skeleton3D, world_offset: Vector3):
	var bone: int = b["pelvis"]
	var parent := sk.get_bone_parent(bone)
	var off_sk: Vector3 = sk.global_transform.affine_inverse().basis * world_offset
	var g := sk.get_bone_global_pose(bone)
	g.origin += off_sk
	var pg := sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D()
	sk.set_bone_pose_position(bone, (pg.affine_inverse() * g).origin)
