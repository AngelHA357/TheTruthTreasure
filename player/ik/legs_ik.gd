extends SkeletonModifier3D
# IK de piernas: corre despues del AnimationTree.
#   Modo suelo: cada pie busca el suelo debajo (escalones, orillas) y la cadera baja si un pie
#   tiene que llegar mas abajo. En suelo plano no cambia nada.
#   Modo objetivo: los pies van a un punto dado (apoyados en la pared al colgarse o al subir).
# En este modelo los pies no son hijos de la pierna, asi que despues de mover la pierna
# se pega el pie al tobillo con el mismo angulo que traia de la animacion.

const TwoBone = preload("res://player/ik/two_bone.gd")
const MAX_STEP := 0.35     # cuanto puede subir o bajar un pie para alcanzar el suelo
const FOOT_LIFT := 0.0     # altura del tobillo sobre el suelo en la animacion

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
	for n in ["Body", "UpperLeg.L", "LowerLeg.L", "LowerLeg.L_end", "Foot.L", "UpperLeg.R", "LowerLeg.R", "LowerLeg.R_end", "Foot.R"]:
		b[n] = sk.find_bone(n)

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
			_shift_body(sk, Vector3.UP * pelvis_drop * weight)
		for s in ["L", "R"]:
			targets[s] = feet[s] + Vector3.UP * deltas[s]
	else:
		pelvis_drop = 0.0
		targets = {"L": target_l, "R": target_r}
	for s in ["L", "R"]:
		var keep_foot := _foot_offset(sk, s)
		var hip: Vector3 = xf * sk.get_bone_global_pose(b["UpperLeg." + s]).origin
		TwoBone.solve(sk, b["UpperLeg." + s], b["LowerLeg." + s], b["LowerLeg.%s_end" % s],
			to_sk * targets[s], to_sk * (hip + pole_dir + pole_out * (-1.0 if s == "L" else 1.0)), weight)
		_attach_foot(sk, s, keep_foot)
		solved[s] = _tip_world(sk, s)

func _tip_world(sk: Skeleton3D, s: String) -> Vector3:
	return sk.global_transform * sk.get_bone_global_pose(b["LowerLeg.%s_end" % s]).origin

func _ground_delta(foot: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * MAX_STEP, foot - Vector3.UP * (MAX_STEP + 0.3))
	q.exclude = exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	return clampf(hit.position.y - ground_y, -MAX_STEP, MAX_STEP)

func _shift_body(sk: Skeleton3D, world_offset: Vector3):
	var body: int = b["Body"]
	var parent := sk.get_bone_parent(body)
	var pg := sk.get_bone_global_pose(parent)
	var off_sk: Vector3 = sk.global_transform.affine_inverse().basis * world_offset
	var g := sk.get_bone_global_pose(body)
	g.origin += off_sk
	sk.set_bone_pose_position(body, (pg.affine_inverse() * g).origin)

# Angulo del pie respecto a la pierna antes de la IK
func _foot_offset(sk: Skeleton3D, s: String) -> Transform3D:
	return sk.get_bone_global_pose(b["LowerLeg." + s]).affine_inverse() * sk.get_bone_global_pose(b["Foot." + s])

func _attach_foot(sk: Skeleton3D, s: String, offset: Transform3D):
	var foot: int = b["Foot." + s]
	var parent := sk.get_bone_parent(foot)
	var g := sk.get_bone_global_pose(b["LowerLeg." + s]) * offset
	var local := sk.get_bone_global_pose(parent).affine_inverse() * g
	sk.set_bone_pose_position(foot, local.origin)
	sk.set_bone_pose_rotation(foot, local.basis.get_rotation_quaternion())
