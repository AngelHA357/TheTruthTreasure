extends SkeletonModifier3D
# IK de manos: corre despues del AnimationTree y lleva cada muneca a su objetivo (el borde).
# human_character.gd pone los objetivos y el peso (0 = animacion pura, 1 = mano en el objetivo).

const TwoBone = preload("res://player/ik/two_bone.gd")

var target_l := Vector3.ZERO     # en coordenadas del mundo
var target_r := Vector3.ZERO
var pole_l := Vector3.ZERO       # hacia donde se doblan los codos (mundo)
var pole_r := Vector3.ZERO
var weight_l := 0.0
var weight_r := 0.0
@export var upper_l := "upper_arm.L"
@export var lower_l := "forearm.L"
@export var wrist_l := "hand.L"
@export var upper_r := "upper_arm.R"
@export var lower_r := "forearm.R"
@export var wrist_r := "hand.R"
var bones := {}
var solved_l := Vector3.ZERO     # donde quedo cada muneca en la ultima pasada (para pruebas)
var solved_r := Vector3.ZERO

func _ready():
	var sk := get_skeleton()
	for k in ["upper_l", "lower_l", "wrist_l", "upper_r", "lower_r", "wrist_r"]:
		bones[k] = sk.find_bone(get(k))

func _process_modification():
	var sk := get_skeleton()
	if sk == null:
		return
	var to_sk := sk.global_transform.affine_inverse()
	TwoBone.solve(sk, bones.upper_l, bones.lower_l, bones.wrist_l, to_sk * target_l, to_sk * pole_l, weight_l)
	TwoBone.solve(sk, bones.upper_r, bones.lower_r, bones.wrist_r, to_sk * target_r, to_sk * pole_r, weight_r)
	solved_l = wrist(true)
	solved_r = wrist(false)

# Posicion actual de una muneca en el mundo (para pruebas)
func wrist(left: bool) -> Vector3:
	var sk := get_skeleton()
	return sk.global_transform * sk.get_bone_global_pose(bones.wrist_l if left else bones.wrist_r).origin
