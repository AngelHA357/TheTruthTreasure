extends SkeletonModifier3D
# IK de manos: corre despues del AnimationTree y lleva cada muneca a su objetivo (el borde).
# robot_character.gd pone los objetivos y el peso (0 = animacion pura, 1 = mano en el objetivo).

const TwoBone = preload("res://player/ik/two_bone.gd")

var target_l := Vector3.ZERO     # en coordenadas del mundo
var target_r := Vector3.ZERO
var pole_l := Vector3.ZERO       # hacia donde se doblan los codos (mundo)
var pole_r := Vector3.ZERO
var weight_l := 0.0
var weight_r := 0.0
var bones := {}
var solved_l := Vector3.ZERO     # donde quedo cada muneca en la ultima pasada (para pruebas)
var solved_r := Vector3.ZERO

func _ready():
	var sk := get_skeleton()
	for n in ["UpperArm.L", "LowerArm.L", "Palm2.L", "UpperArm.R", "LowerArm.R", "Palm2.R"]:
		bones[n] = sk.find_bone(n)

func _process_modification():
	var sk := get_skeleton()
	if sk == null:
		return
	var to_sk := sk.global_transform.affine_inverse()
	TwoBone.solve(sk, bones["UpperArm.L"], bones["LowerArm.L"], bones["Palm2.L"], to_sk * target_l, to_sk * pole_l, weight_l)
	TwoBone.solve(sk, bones["UpperArm.R"], bones["LowerArm.R"], bones["Palm2.R"], to_sk * target_r, to_sk * pole_r, weight_r)
	solved_l = wrist(true)
	solved_r = wrist(false)

# Posicion actual de una muneca en el mundo (para pruebas)
func wrist(left: bool) -> Vector3:
	var sk := get_skeleton()
	return sk.global_transform * sk.get_bone_global_pose(bones["Palm2.L" if left else "Palm2.R"]).origin
