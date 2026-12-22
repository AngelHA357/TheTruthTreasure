extends SceneTree
# Genera player/robot_character.tscn a partir del robot CC0 (assets/characters/robot/RobotExpressive.glb).
# Uso (desde la carpeta del proyecto):
#   godot --headless --editor --quit                      (importa el .glb la primera vez)
#   godot --headless -s res://tools/build_robot_character.gd
#
# El robot trae Idle, Walking y Running. No trae salto en el aire, caida, aterrizaje, colgarse,
# moverse de lado ni subir un borde, asi que esas animaciones se crean aqui con las mismas posturas
# del personaje anterior (player/procedural_character.gd), convertidas a huesos del robot.
# Todo queda en una AnimationLibrary y un AnimationTree que se pueden abrir y editar en Godot.

const PC = preload("res://player/procedural_character.gd")
const CurveUtil = preload("res://player/curve_util.gd")
const GLB := "res://assets/characters/robot/RobotExpressive.glb"
const SKEL := "RootNode/RobotArmature/Skeleton3D"
const HEIGHT := 1.8          # altura del robot en metros (de los pies a lo alto de la cabeza)
const PROC_HIPS := 0.95      # altura de cadera del personaje anterior (sus posturas usan metros)
const FPS := 30.0
# El robot tiene la cabeza muy grande: con los brazos rectos arriba las manos quedan dentro de ella.
# Colgado abre los brazos (angulo hacia afuera, radianes) y separa mas las manos en el borde.
const HANG_SPREAD := 0.5
const WRIST_BELOW_EDGE := 0.06   # igual que en robot_character.gd
# Brazos durante la subida (el personaje anterior los ponia con IK en los primeros tiempos)
const CLIMB_ARMS := {
	0.00: {"sh_l": PI - 0.2, "sh_r": PI - 0.2, "el_l": 0.0, "el_r": 0.0, "shz_l": HANG_SPREAD, "shz_r": HANG_SPREAD},
	0.13: {"sh_l": PI - 0.25, "sh_r": PI - 0.25, "el_l": 0.1, "el_r": 0.1, "shz_l": HANG_SPREAD, "shz_r": HANG_SPREAD},
	0.40: {"sh_l": 2.1, "sh_r": 2.1, "el_l": 1.3, "el_r": 1.3, "shz_l": 0.45, "shz_r": 0.45},
}

# Hueso del robot -> articulacion del personaje anterior. "align" = el hueso es un segmento de
# brazo o pierna que debe apuntar hacia abajo cuando el angulo es 0 (se mide hacia "child").
const MAP := {
	"Body": {"j": "body"}, "Hips": {"j": "body"}, "Abdomen": {"j": "abdomen"},
	"Torso_2": {"j": "torso"}, "Neck": {"j": "torso"}, "Head": {"j": "head"},
	"Shoulder.L": {"j": "torso"}, "Shoulder.R": {"j": "torso"},
	"UpperArm.L": {"j": "upper_l", "child": "LowerArm.L"}, "LowerArm.L": {"j": "lower_l", "child": "Palm2.L"},
	"UpperArm.R": {"j": "upper_r", "child": "LowerArm.R"}, "LowerArm.R": {"j": "lower_r", "child": "Palm2.R"},
	"UpperLeg.L": {"j": "thigh_l", "child": "LowerLeg.L"}, "LowerLeg.L": {"j": "shin_l", "child": "Foot.L"},
	"UpperLeg.R": {"j": "thigh_r", "child": "LowerLeg.R"}, "LowerLeg.R": {"j": "shin_r", "child": "Foot.R"},
}
# Piezas que en el modelo cuelgan de otro hueso pero deben moverse pegadas a este
const FOLLOW := {"Torso": "Torso_2", "Foot.L": "LowerLeg.L", "Foot.R": "LowerLeg.R"}

var sk: Skeleton3D
var S_c: Transform3D          # esqueleto -> espacio del personaje (mira a -Z, en metros)
var rest_c := {}              # hueso -> transform global de reposo en espacio del personaje
var align := {}               # hueso -> Basis que lo deja apuntando hacia abajo
var hip_scale := 1.0
var scale_m := 1.0
var animated_bones := []

func rel(n: Node, top: Node) -> Transform3D:
	var t := Transform3D()
	while n != top:
		t = n.transform * t
		n = n.get_parent()
	return t

func _initialize():
	var glb: Node3D = load(GLB).instantiate()
	sk = glb.find_child("Skeleton3D", true, false)
	var S := rel(sk, glb)
	# Altura: lo mas alto de las mallas en reposo
	var top := 0.0
	for m in glb.find_children("*", "MeshInstance3D", true, false):
		var p = m.get_parent()
		if p is BoneAttachment3D:
			var b: AABB = (S * sk.get_bone_global_rest(sk.find_bone(p.bone_name)) * m.transform) * m.get_aabb()
			top = max(top, b.end.y)
	scale_m = HEIGHT / top
	var model_xf := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * scale_m), Vector3.ZERO)
	S_c = model_xf * S
	for i in sk.get_bone_count():
		rest_c[sk.get_bone_name(i)] = S_c * sk.get_bone_global_rest(i)
	for b in MAP:
		if MAP[b].has("child"):
			var dir: Vector3 = (rest_c[MAP[b].child].origin - rest_c[b].origin).normalized()
			align[b] = Basis(Quaternion(dir, Vector3.DOWN))
		else:
			align[b] = Basis()
	hip_scale = rest_c["Hips"].origin.y / PROC_HIPS
	animated_bones = MAP.keys() + FOLLOW.keys()
	# Alcance con los brazos arriba: hombro + brazo + antebrazo + mano
	# La IK lleva la muneca un poco por debajo del borde (los dedos pasan por encima)
	var arm := 0.0
	for pair in [["UpperArm.L", "LowerArm.L"], ["LowerArm.L", "Palm2.L"]]:
		arm += rest_c[pair[0]].origin.distance_to(rest_c[pair[1]].origin)
	var reach: float = rest_c["UpperArm.L"].origin.y + arm * cos(HANG_SPREAD) * 0.96
	var hang_down: float = snappedf(reach + WRIST_BELOW_EDGE, 0.01)
	var hand_spread: float = snappedf(absf(rest_c["UpperArm.L"].origin.x) + arm * sin(HANG_SPREAD) * 0.96, 0.01)
	print("escala=", scale_m, " cadera=", rest_c["Hips"].origin.y, " alcance=", reach, " hang_down=", hang_down)

	# --- Bibliotecas de animacion ---
	var src: AnimationPlayer = glb.find_child("AnimationPlayer", true, false)
	var robot_lib := AnimationLibrary.new()
	var speeds := {}
	for n in ["Idle", "Walking", "Running"]:
		var a: Animation = src.get_animation(n).duplicate(true)
		a.loop_mode = Animation.LOOP_LINEAR
		robot_lib.add_animation(n, a)
		if n != "Idle":
			speeds[n] = _natural_speed(a)
	print("velocidades naturales: ", speeds)
	ResourceSaver.save(robot_lib, "res://assets/characters/robot/robot_animations.res")
	var moves := AnimationLibrary.new()
	moves.add_animation("JumpRise", _static_clip(_air_pose(1.0)))
	moves.add_animation("Apex", _static_clip(_air_pose(0.0)))
	moves.add_animation("Fall", _static_clip(_air_pose(-1.0)))
	moves.add_animation("Land", _static_clip(_land_pose(1.0)))
	moves.add_animation("Hang", _static_clip(_hang_pose(0.0, 0.0, 0.0)))
	moves.add_animation("HangSwingFwd", _static_clip(_hang_pose(1.0, 0.0, 0.0)))
	moves.add_animation("HangSwingBack", _static_clip(_hang_pose(-1.0, 0.0, 0.0)))
	moves.add_animation("ShimmyRight", _cycle_clip(1.0))
	moves.add_animation("ShimmyLeft", _cycle_clip(-1.0))
	moves.add_animation("ClimbUp", _climb_clip())
	ResourceSaver.save(moves, "res://player/animations/moves.tres")

	# --- Escena del personaje ---
	var root := Node3D.new()
	root.name = "RobotCharacter"
	root.set_script(load("res://player/robot_character.gd"))
	root.set("hang_down", hang_down)
	root.set("hand_spread", hand_spread)
	root.set("walk_speed", speeds["Walking"])
	root.set("run_speed", speeds["Running"])
	var model: Node3D = load(GLB).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	model.name = "Model"
	model.transform = model_xf
	root.add_child(model)
	model.owner = root
	root.set_editable_instance(model, true)   # para poder colgar la IK del esqueleto del modelo
	# IK: modificadores del esqueleto que corren despues de la animacion
	var msk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	for ik in [["LegsIK", "res://player/ik/legs_ik.gd"], ["ArmsIK", "res://player/ik/arms_ik.gd"]]:
		var m := SkeletonModifier3D.new()
		m.name = ik[0]
		m.set_script(load(ik[1]))
		msk.add_child(m)
		m.owner = root
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.owner = root
	ap.root_node = NodePath("../Model")
	ap.add_animation_library("robot", load("res://assets/characters/robot/robot_animations.res"))
	ap.add_animation_library("moves", load("res://player/animations/moves.tres"))
	var tree := AnimationTree.new()
	tree.name = "AnimationTree"
	root.add_child(tree)
	tree.owner = root
	tree.root_node = NodePath("../Model")
	tree.anim_player = NodePath("../AnimationPlayer")
	var sm := _build_tree(speeds)
	ResourceSaver.save(sm, "res://player/animations/robot_tree.tres")
	tree.tree_root = load("res://player/animations/robot_tree.tres")
	tree.active = true
	var ps := PackedScene.new()
	var err := ps.pack(root)
	print("pack: ", err, " save: ", ResourceSaver.save(ps, "res://player/robot_character.tscn"))
	quit()

# ---------------- Arbol de animacion ----------------
func _anim(name: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = StringName(name)
	return a

func _build_tree(speeds: Dictionary) -> AnimationNodeStateMachine:
	var sm := AnimationNodeStateMachine.new()
	# Caminar y correr: mezcla por rapidez, ajusta el ritmo para que los pies no patinen,
	# y una mezcla con la postura de aterrizaje que se va apagando
	var loco := AnimationNodeBlendTree.new()
	var speed := AnimationNodeBlendSpace1D.new()
	speed.min_space = 0.0
	speed.max_space = 8.0
	speed.sync = true
	speed.add_blend_point(_anim("robot/Idle"), 0.0)
	speed.add_blend_point(_anim("robot/Walking"), speeds["Walking"])
	speed.add_blend_point(_anim("robot/Running"), speeds["Running"])
	loco.add_node("Speed", speed, Vector2(0, 0))
	loco.add_node("Pace", AnimationNodeTimeScale.new(), Vector2(220, 0))
	loco.add_node("LandPose", _anim("moves/Land"), Vector2(220, 160))
	loco.add_node("Land", AnimationNodeBlend2.new(), Vector2(440, 0))
	loco.connect_node("Pace", 0, "Speed")
	loco.connect_node("Land", 0, "Pace")
	loco.connect_node("Land", 1, "LandPose")
	loco.connect_node("output", 0, "Land")
	sm.add_node("Locomotion", loco, Vector2(200, 100))
	# En el aire: de la subida a la caida segun la velocidad vertical
	var air := AnimationNodeBlendSpace1D.new()
	air.min_space = -1.0
	air.max_space = 1.0
	air.add_blend_point(_anim("moves/Fall"), -1.0)
	air.add_blend_point(_anim("moves/Apex"), 0.0)
	air.add_blend_point(_anim("moves/JumpRise"), 1.0)
	sm.add_node("Air", air, Vector2(450, 100))
	# Colgado: X = moverse de lado (-1 izquierda, 1 derecha), Y = balanceo de las piernas
	var hang := AnimationNodeBlendSpace2D.new()
	hang.min_space = Vector2(-1, -1)
	hang.max_space = Vector2(1, 1)
	hang.add_blend_point(_anim("moves/Hang"), Vector2(0, 0))
	hang.add_blend_point(_anim("moves/HangSwingFwd"), Vector2(0, 1))
	hang.add_blend_point(_anim("moves/HangSwingBack"), Vector2(0, -1))
	hang.add_blend_point(_anim("moves/ShimmyLeft"), Vector2(-1, 0))
	hang.add_blend_point(_anim("moves/ShimmyRight"), Vector2(1, 0))
	sm.add_node("Hang", hang, Vector2(700, 100))
	# Subida: la animacion no avanza sola, la logica le dice en que momento va (Seek)
	var climb := AnimationNodeBlendTree.new()
	climb.add_node("ClimbUp", _anim("moves/ClimbUp"), Vector2(0, 0))
	climb.add_node("Seek", AnimationNodeTimeSeek.new(), Vector2(220, 0))
	climb.connect_node("Seek", 0, "ClimbUp")
	climb.connect_node("output", 0, "Seek")
	sm.add_node("Climb", climb, Vector2(950, 100))
	var start := AnimationNodeStateMachineTransition.new()
	start.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "Locomotion", start)
	for pair in [["Locomotion", "Air", 0.15], ["Air", "Locomotion", 0.1], ["Air", "Hang", 0.12],
			["Hang", "Air", 0.2], ["Hang", "Climb", 0.08], ["Climb", "Locomotion", 0.2],
			["Climb", "Air", 0.2], ["Locomotion", "Hang", 0.15], ["Locomotion", "Climb", 0.1]]:
		var tr := AnimationNodeStateMachineTransition.new()
		tr.xfade_time = pair[2]
		sm.add_transition(pair[0], pair[1], tr)
	return sm

# Rapidez a la que los pies no patinan: cuanto avanza un pie mientras esta apoyado
func _natural_speed(a: Animation) -> float:
	var tr := a.find_track(NodePath(SKEL + ":Foot.L"), Animation.TYPE_POSITION_3D)
	var parent_rest: Transform3D = rest_c["Bone"]
	var lo := INF
	var hi := -INF
	var steps := 60
	for k in steps:
		var t := a.length * k / steps
		var p: Vector3 = a.position_track_interpolate(tr, t)
		var z: float = (parent_rest * p).z
		lo = min(lo, z)
		hi = max(hi, z)
	return (hi - lo) / (a.length * 0.5)

# ---------------- Posturas (mismas formulas que procedural_character.gd) ----------------
func _air_pose(up: float) -> Dictionary:
	var t: Dictionary = PC.REST.duplicate()
	var rise: float = max(up, 0.0)
	var fall: float = max(-up, 0.0)
	t.th_l = 0.8 * rise + 0.35 * fall
	t.kn_l = -1.3 * rise - 0.5 * fall
	t.th_r = -0.3 * rise - 0.1 * fall
	t.kn_r = -0.6 * rise - 0.3 * fall
	t.sh_l = 1.4 * rise + 0.9 * fall
	t.sh_r = 1.0 * rise + 0.9 * fall
	t.shz_l = 0.2 + 0.7 * fall
	t.shz_r = 0.2 + 0.7 * fall
	t.el_l = 0.6
	t.el_r = 0.6
	t.spine_x = -0.1 * rise + 0.05 * fall
	t.head_x = 0.1
	return t

func _land_pose(la: float) -> Dictionary:
	var t: Dictionary = PC.REST.duplicate()
	t.hips_y -= 0.38 * la
	t.th_l += 0.7 * la
	t.th_r += 0.5 * la
	t.kn_l -= 1.3 * la
	t.kn_r -= 1.1 * la
	t.spine_x -= 0.35 * la
	t.sh_l += 0.6 * la
	t.sh_r += 0.6 * la
	return t

# sw = balanceo (-1 a 1), side = direccion al moverse de lado, s = fase de la mano que se mueve
func _hang_pose(sw: float, side: float, s: float) -> Dictionary:
	var t: Dictionary = PC.REST.duplicate()
	var sp := s if side != 0.0 else 0.0
	t.spine_x = 0.08 + sw * 0.15
	t.hips_x = -sw * 0.2
	t.head_x = 0.3
	t.th_l = 0.15 + sw * 0.9 + 0.12 * sp
	t.th_r = 0.05 + sw * 0.75 - 0.12 * sp
	t.kn_l = -0.25 - absf(sw) * 0.5
	t.kn_r = -0.15 - absf(sw) * 0.4
	t.sh_l = PI - 0.2
	t.sh_r = PI - 0.2
	t.el_l = 0.0
	t.el_r = 0.0
	t.shz_l = HANG_SPREAD
	t.shz_r = HANG_SPREAD
	if side != 0.0:
		# Mano sobre mano: la mano que se mueve se despega un poco y va hacia el lado
		var m_l: float = max(s, 0.0)
		var m_r: float = max(-s, 0.0)
		var lead_l := side < 0.0
		t.shz_l += (0.3 if lead_l else -0.2) * m_l
		t.shz_r += (0.3 if not lead_l else -0.2) * m_r
		t.sh_l -= 0.15 * m_l
		t.sh_r -= 0.15 * m_r
		t.el_l += 0.2 * m_l
		t.el_r += 0.2 * m_r
	return t

# ---------------- Conversion de una postura a huesos del robot ----------------
func _joints(p: Dictionary) -> Dictionary:
	var body := Basis(Vector3.RIGHT, p.hips_x)
	var half := Basis.from_euler(Vector3(p.spine_x * 0.5, p.spine_y * 0.5, 0.0))
	var abdomen := body * half
	var torso := abdomen * half
	var upper_l := torso * Basis.from_euler(Vector3(p.sh_l, 0.0, -p.shz_l))
	var upper_r := torso * Basis.from_euler(Vector3(p.sh_r, 0.0, p.shz_r))
	var thigh_l := body * Basis(Vector3.RIGHT, p.th_l)
	var thigh_r := body * Basis(Vector3.RIGHT, p.th_r)
	return {
		"body": body, "abdomen": abdomen, "torso": torso,
		"head": torso * Basis(Vector3.RIGHT, p.head_x),
		"upper_l": upper_l, "lower_l": upper_l * Basis(Vector3.RIGHT, p.el_l),
		"upper_r": upper_r, "lower_r": upper_r * Basis(Vector3.RIGHT, p.el_r),
		"thigh_l": thigh_l, "shin_l": thigh_l * Basis(Vector3.RIGHT, p.kn_l),
		"thigh_r": thigh_r, "shin_r": thigh_r * Basis(Vector3.RIGHT, p.kn_r),
	}

# Devuelve {hueso: Transform3D local} para los huesos animados
func _bone_locals(p: Dictionary) -> Dictionary:
	var J := _joints(p)
	var g := {}   # hueso -> transform global nuevo (espacio del personaje)
	var order := []
	for i in sk.get_bone_count():
		order.append(i)
	# Primero todo menos las piezas que siguen a otro hueso
	for i in order:
		var n := sk.get_bone_name(i)
		if FOLLOW.has(n) or _is_under_follow(i):
			continue
		g[n] = _new_global(i, n, g, J, p)
	for n in FOLLOW:
		var f: String = FOLLOW[n]
		g[n] = g[f] * (rest_c[f].affine_inverse() * rest_c[n])
	var out := {}
	var inv := S_c.affine_inverse()
	for n in animated_bones:
		var i := sk.find_bone(n)
		var parent := sk.get_bone_parent(i)
		var gs: Transform3D = inv * g[n]
		if parent < 0:
			out[n] = gs
		else:
			out[n] = (inv * g[sk.get_bone_name(parent)]).affine_inverse() * gs
	return out

func _is_under_follow(i: int) -> bool:
	var p := sk.get_bone_parent(i)
	while p >= 0:
		if FOLLOW.has(sk.get_bone_name(p)):
			return true
		p = sk.get_bone_parent(p)
	return false

func _new_global(i: int, n: String, g: Dictionary, J: Dictionary, p: Dictionary) -> Transform3D:
	var parent := sk.get_bone_parent(i)
	var rest: Transform3D = rest_c[n]
	var origin := rest.origin
	if parent >= 0:
		var pn := sk.get_bone_name(parent)
		origin = g[pn] * (rest_c[pn].affine_inverse() * rest.origin)
	if n == "Body":
		origin.y += p.hips_y * hip_scale
	var basis := rest.basis
	if MAP.has(n):
		basis = J[MAP[n].j] * align[n] * rest.basis
	elif parent >= 0:
		var pn2 := sk.get_bone_name(parent)
		basis = g[pn2].basis * (rest_c[pn2].basis.inverse() * rest.basis)
	return Transform3D(basis, origin)

# ---------------- Clips ----------------
func _new_clip(length: float) -> Array:
	var a := Animation.new()
	a.length = length
	var tracks := {}
	for n in animated_bones:
		var path := NodePath(SKEL + ":" + n)
		var tp := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(tp, path)
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, path)
		tracks[n] = [tp, tr]
	return [a, tracks]

func _key(clip: Array, t: float, p: Dictionary):
	var locals := _bone_locals(p)
	for n in locals:
		var xf: Transform3D = locals[n]
		clip[0].position_track_insert_key(clip[1][n][0], t, xf.origin)
		clip[0].rotation_track_insert_key(clip[1][n][1], t, xf.basis.get_rotation_quaternion())

func _static_clip(p: Dictionary) -> Animation:
	var clip := _new_clip(1.0)
	_key(clip, 0.0, p)
	_key(clip, 1.0, p)
	clip[0].loop_mode = Animation.LOOP_LINEAR
	return clip[0]

func _cycle_clip(side: float) -> Animation:
	var period := TAU / (1.2 * 6.0)    # misma fase que hang.gd: SHIMMY * 6 rad/s
	var clip := _new_clip(period)
	var n := 24
	for k in n + 1:
		var ph := TAU * k / n
		_key(clip, period * k / n, _hang_pose(0.0, side, sin(ph)))
	clip[0].loop_mode = Animation.LOOP_LINEAR
	return clip[0]

func _climb_clip() -> Animation:
	var length := 1.35
	var clip := _new_clip(length)
	var n := int(length * FPS)
	for k in n + 1:
		var t := float(k) / n
		var seg := CurveUtil.segment(PC.CLIMB_POSES, t)
		var p := {}
		for key_name in PC.KEYS:
			var v := []
			for i in 4:
				var kp: Dictionary = seg[i][1]
				var arms: Dictionary = CLIMB_ARMS.get(seg[i][0], {})
				v.append(arms.get(key_name, kp.get(key_name, PC.REST[key_name])))
			p[key_name] = CurveUtil.hermite(v[0], v[1], v[2], v[3], seg[0][0], seg[1][0], seg[2][0], seg[3][0], seg[4])
		_key(clip, length * t, p)
	return clip[0]
