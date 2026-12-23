extends SceneTree
# Genera player/human_character.tscn y todas sus animaciones a partir del modelo humano CC0
# (assets/characters/human/male_base_mesh.glb, sin animaciones propias).
# Uso (desde la carpeta del proyecto):
#   godot --headless --editor --quit             (importa el .glb la primera vez)
#   godot --headless -s res://tools/build_character.gd
#
# Estilo buscado (lo pidio wacho, referencia: Lara Croft en Tomb Raider 2013 a Shadow):
#   caminar lento y relajado, brazos solo meciendose a los lados; correr (Shift) con codos doblados
#   y brazos un poco mas arriba; salto con brazos extendidos que suben y giran despacio en circulos;
#   aterrizaje que dobla rodillas y abre los brazos segun la altura de la caida.
# Caminar y correr se hacen con pies apoyados de verdad: se define el camino de cada pie y una IK de
# dos huesos calcula cadera y rodilla, asi el pie no patina mientras esta en el suelo.

const PC = preload("res://player/procedural_character.gd")
const CurveUtil = preload("res://player/curve_util.gd")
const GLB := "res://assets/characters/human/male_base_mesh.glb"
const SKEL := "metarig/Skeleton3D"
const HEIGHT := 1.75
const FPS := 30.0
const HANG_SPREAD := 0.32        # brazos abiertos al colgarse (rad)
const WRIST_BELOW_EDGE := 0.06   # igual que en human_character.gd
const AIR_CYCLE := 1.4           # vuelta completa de los brazos en el aire (s)

# hueso -> articulacion; "child" = hueso hacia el que apunta (se alinea hacia abajo en angulo 0)
const MAP := {
	"spine": {"j": "body"}, "spine.001": {"j": "abdomen"}, "spine.002": {"j": "chest"},
	"spine.003": {"j": "chest"}, "spine.004": {"j": "neck"}, "spine.005": {"j": "head"},
	"shoulder.L": {"j": "chest"}, "shoulder.R": {"j": "chest"},
	"upper_arm.L": {"j": "upper_l", "child": "forearm.L"}, "forearm.L": {"j": "lower_l", "child": "hand.L"},
	"hand.L": {"j": "hand_l", "child": "f_middle.01.L"},
	"upper_arm.R": {"j": "upper_r", "child": "forearm.R"}, "forearm.R": {"j": "lower_r", "child": "hand.R"},
	"hand.R": {"j": "hand_r", "child": "f_middle.01.R"},
	"thigh.L": {"j": "thigh_l", "child": "shin.L"}, "shin.L": {"j": "shin_l", "child": "foot.L"},
	"foot.L": {"j": "foot_l"},
	"thigh.R": {"j": "thigh_r", "child": "shin.R"}, "shin.R": {"j": "shin_r", "child": "foot.R"},
	"foot.R": {"j": "foot_r"},
}

const REST := {
	"hips_y": 0.0, "hips_x": 0.0, "hips_twist": 0.0, "hips_roll": 0.0,
	"spine_x": 0.0, "spine_y": 0.0, "head_x": 0.0,
	"sh_l": 0.0, "sh_r": 0.0, "shz_l": 0.1, "shz_r": 0.1, "el_l": 0.15, "el_r": 0.15,
	"th_l": 0.0, "th_r": 0.0, "kn_l": 0.0, "kn_r": 0.0, "ft_l": 0.0, "ft_r": 0.0,
}

var sk: Skeleton3D
var S_c: Transform3D
var rest_c := {}
var align := {}
var animated := []
var L1 := 0.0      # muslo
var L2 := 0.0      # pantorrilla
var hip_h := 0.0   # altura de la cadera (articulacion del muslo) sobre el suelo
var ankle_h := 0.0 # altura del tobillo sobre el suelo
var hip_scale := 1.0
var foot_ball := Vector2.ZERO   # del tobillo a la punta (adelante, arriba) con el pie plano
var foot_heel := Vector2.ZERO   # del tobillo al talon
var scale_m := 1.0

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
	var mi: MeshInstance3D = glb.find_children("*", "MeshInstance3D", true, false)[0]
	var aabb: AABB = rel(mi, glb) * mi.get_aabb()
	scale_m = HEIGHT / aabb.size.y
	# El modelo mira hacia +X: se gira para que mire a -Z y se apoya en el suelo
	var model_xf := Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * scale_m), Vector3(0, -aabb.position.y * scale_m, 0))
	S_c = model_xf * S
	for i in sk.get_bone_count():
		rest_c[sk.get_bone_name(i)] = S_c * sk.get_bone_global_rest(i)
	for b in MAP:
		if MAP[b].has("child"):
			var dir: Vector3 = (rest_c[MAP[b].child].origin - rest_c[b].origin).normalized()
			align[b] = Basis(Quaternion(dir, Vector3.DOWN))
		else:
			align[b] = Basis()
	animated = MAP.keys()
	L1 = rest_c["thigh.L"].origin.distance_to(rest_c["shin.L"].origin)
	L2 = rest_c["shin.L"].origin.distance_to(rest_c["foot.L"].origin)
	ankle_h = rest_c["foot.L"].origin.y
	hip_h = rest_c["thigh.L"].origin.y
	hip_scale = hip_h / 0.95
	var ankle: Vector3 = rest_c["foot.L"].origin
	foot_ball = Vector2(ankle.z - rest_c["toe.L"].origin.z, rest_c["toe.L"].origin.y - ankle.y)
	foot_heel = Vector2(ankle.z - rest_c["heel.02.L"].origin.z, -ankle_h)
	print("punta=", foot_ball, " talon=", foot_heel)
	var arm: float = rest_c["upper_arm.L"].origin.distance_to(rest_c["forearm.L"].origin) + rest_c["forearm.L"].origin.distance_to(rest_c["hand.L"].origin)
	var reach: float = rest_c["upper_arm.L"].origin.y + arm * cos(HANG_SPREAD) * 0.92
	var hang_down: float = snappedf(reach + WRIST_BELOW_EDGE, 0.01)
	var hand_spread: float = snappedf(absf(rest_c["upper_arm.L"].origin.x) + arm * sin(HANG_SPREAD) * 0.96, 0.01)
	print("escala=", scale_m, " cadera=", hip_h, " muslo=", L1, " pierna=", L2, " tobillo=", ankle_h, " hang_down=", hang_down, " manos=", hand_spread)

	var lib := AnimationLibrary.new()
	lib.add_animation("Idle", _clip(4.0, 60, func(p): return _idle_pose(p), true))
	lib.add_animation("Walk", _clip(1.0, 30, func(p): return _gait_pose(p, false), true))
	lib.add_animation("Run", _clip(1.0, 30, func(p): return _gait_pose(p, true), true))
	lib.add_animation("JumpRise", _clip(AIR_CYCLE, 32, func(p): return _air_pose(p, 1.0), true))
	lib.add_animation("Apex", _clip(AIR_CYCLE, 32, func(p): return _air_pose(p, 0.0), true))
	lib.add_animation("Fall", _clip(AIR_CYCLE, 32, func(p): return _air_pose(p, -1.0), true))
	lib.add_animation("Land", _clip(1.0, 1, func(_p): return _land_pose(), true))
	lib.add_animation("Hang", _clip(1.0, 1, func(_p): return _hang_pose(0.0, 0.0, 0.0), true))
	lib.add_animation("HangSwingFwd", _clip(1.0, 1, func(_p): return _hang_pose(1.0, 0.0, 0.0), true))
	lib.add_animation("HangSwingBack", _clip(1.0, 1, func(_p): return _hang_pose(-1.0, 0.0, 0.0), true))
	var shimmy_period := TAU / (1.2 * 6.0)
	lib.add_animation("ShimmyRight", _clip(shimmy_period, 24, func(p): return _hang_pose(0.0, 1.0, sin(TAU * p)), true))
	lib.add_animation("ShimmyLeft", _clip(shimmy_period, 24, func(p): return _hang_pose(0.0, -1.0, sin(TAU * p)), true))
	lib.add_animation("ClimbUp", _clip(1.35, 40, func(p): return _climb_pose(p), false))
	var speeds := {"Walk": _gait_speed(false), "Run": _gait_speed(true)}
	print("velocidades naturales (ciclo de 1 s): ", speeds, " medidas: ", _natural_speed(lib.get_animation("Walk")), " ", _natural_speed(lib.get_animation("Run")))
	ResourceSaver.save(lib, "res://player/animations/human_moves.tres")

	var root := Node3D.new()
	root.name = "HumanCharacter"
	root.set_script(load("res://player/human_character.gd"))
	root.set("hang_down", hang_down)
	root.set("hand_spread", hand_spread)
	root.set("walk_speed", speeds["Walk"])
	root.set("run_speed", speeds["Run"])
	var model: Node3D = load(GLB).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	model.name = "Model"
	model.transform = model_xf
	root.add_child(model)
	model.owner = root
	root.set_editable_instance(model, true)
	var mmi: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var colored := _colored_mesh(mmi)
	ResourceSaver.save(colored, "res://assets/characters/human/human_colored_mesh.res")
	mmi.mesh = load("res://assets/characters/human/human_colored_mesh.res")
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
	ap.add_animation_library("moves", load("res://player/animations/human_moves.tres"))
	var tree := AnimationTree.new()
	tree.name = "AnimationTree"
	root.add_child(tree)
	tree.owner = root
	tree.root_node = NodePath("../Model")
	tree.anim_player = NodePath("../AnimationPlayer")
	ResourceSaver.save(_build_tree(speeds), "res://player/animations/human_tree.tres")
	tree.tree_root = load("res://player/animations/human_tree.tres")
	tree.active = true
	var ps := PackedScene.new()
	print("pack: ", ps.pack(root), " save: ", ResourceSaver.save(ps, "res://player/human_character.tscn"))
	quit()

# ---------------- Ropa por colores (el modelo no trae textura) ----------------
# Cada vertice toma el color de la zona del hueso que mas lo mueve.
func _colored_mesh(mi: MeshInstance3D) -> ArrayMesh:
	var src: Mesh = mi.mesh
	var arr: Array = src.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	var skin: Skin = mi.skin
	var top := -INF
	for v in verts:
		top = max(top, v.y)
	var skin_c := Color(0.80, 0.60, 0.47)
	var top_c := Color(0.20, 0.33, 0.36)     # camiseta sin mangas
	var pants_c := Color(0.36, 0.29, 0.21)
	var boots_c := Color(0.16, 0.11, 0.08)
	var hair_c := Color(0.13, 0.08, 0.05)
	var belt_c := Color(0.12, 0.09, 0.07)
	var colors := PackedColorArray()
	colors.resize(verts.size())
	for vi in verts.size():
		var best := -1.0
		var bone_name := ""
		for k in per:
			var w := weights[vi * per + k]
			if w > best:
				best = w
				var bi := bones[vi * per + k]
				bone_name = skin.get_bind_name(bi) if skin and bi < skin.get_bind_count() else ""
		var v := verts[vi]
		var c := skin_c
		if bone_name.begins_with("thigh") or bone_name.begins_with("shin") or bone_name.begins_with("pelvis"):
			c = pants_c
		elif bone_name.begins_with("foot") or bone_name.begins_with("toe") or bone_name.begins_with("heel"):
			c = boots_c
		elif bone_name == "spine":
			c = belt_c if v.y > -0.12 else pants_c
		elif bone_name in ["spine.001", "spine.002", "spine.003"] or bone_name.begins_with("shoulder"):
			c = top_c
		elif bone_name == "spine.005" and v.y > top - 0.13:
			c = hair_c
		colors[vi] = c
	arr[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, src.surface_get_format(0) & ~Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_COLOR)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	out.surface_set_material(0, mat)
	return out

# ---------------- Arbol de animacion ----------------
func _anim(name: String) -> AnimationNodeAnimation:
	var a := AnimationNodeAnimation.new()
	a.animation = StringName(name)
	return a

func _build_tree(speeds: Dictionary) -> AnimationNodeStateMachine:
	var sm := AnimationNodeStateMachine.new()
	var loco := AnimationNodeBlendTree.new()
	var speed := AnimationNodeBlendSpace1D.new()
	speed.min_space = 0.0
	speed.max_space = 8.0
	speed.sync = true
	speed.add_blend_point(_anim("moves/Idle"), 0.0)
	speed.add_blend_point(_anim("moves/Walk"), 1.3)
	speed.add_blend_point(_anim("moves/Run"), 4.2)
	loco.add_node("Speed", speed, Vector2(0, 0))
	loco.add_node("Pace", AnimationNodeTimeScale.new(), Vector2(220, 0))
	loco.add_node("LandPose", _anim("moves/Land"), Vector2(220, 160))
	loco.add_node("Land", AnimationNodeBlend2.new(), Vector2(440, 0))
	loco.connect_node("Pace", 0, "Speed")
	loco.connect_node("Land", 0, "Pace")
	loco.connect_node("Land", 1, "LandPose")
	loco.connect_node("output", 0, "Land")
	sm.add_node("Locomotion", loco, Vector2(200, 100))
	# En el aire: misma vuelta de brazos en las tres, cambian piernas y altura de los brazos
	var air := AnimationNodeBlendTree.new()
	var vert := AnimationNodeBlendSpace1D.new()
	vert.min_space = -1.0
	vert.max_space = 1.0
	vert.sync = true
	vert.add_blend_point(_anim("moves/Fall"), -1.0)
	vert.add_blend_point(_anim("moves/Apex"), 0.0)
	vert.add_blend_point(_anim("moves/JumpRise"), 1.0)
	air.add_node("Vertical", vert, Vector2(0, 0))
	air.add_node("Land", AnimationNodeBlend2.new(), Vector2(260, 0))
	air.add_node("LandPose", _anim("moves/Land"), Vector2(0, 160))
	air.connect_node("Land", 0, "Vertical")
	air.connect_node("Land", 1, "LandPose")
	air.connect_node("output", 0, "Land")
	sm.add_node("Air", air, Vector2(450, 100))
	var hang := AnimationNodeBlendSpace2D.new()
	hang.min_space = Vector2(-1, -1)
	hang.max_space = Vector2(1, 1)
	hang.add_blend_point(_anim("moves/Hang"), Vector2(0, 0))
	hang.add_blend_point(_anim("moves/HangSwingFwd"), Vector2(0, 1))
	hang.add_blend_point(_anim("moves/HangSwingBack"), Vector2(0, -1))
	hang.add_blend_point(_anim("moves/ShimmyLeft"), Vector2(-1, 0))
	hang.add_blend_point(_anim("moves/ShimmyRight"), Vector2(1, 0))
	sm.add_node("Hang", hang, Vector2(700, 100))
	var climb := AnimationNodeBlendTree.new()
	climb.add_node("ClimbUp", _anim("moves/ClimbUp"), Vector2(0, 0))
	climb.add_node("Seek", AnimationNodeTimeSeek.new(), Vector2(220, 0))
	climb.connect_node("Seek", 0, "ClimbUp")
	climb.connect_node("output", 0, "Seek")
	sm.add_node("Climb", climb, Vector2(950, 100))
	var start := AnimationNodeStateMachineTransition.new()
	start.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition("Start", "Locomotion", start)
	for pair in [["Locomotion", "Air", 0.2], ["Air", "Locomotion", 0.12], ["Air", "Hang", 0.12],
			["Hang", "Air", 0.25], ["Hang", "Climb", 0.08], ["Climb", "Locomotion", 0.2],
			["Climb", "Air", 0.2], ["Locomotion", "Hang", 0.15], ["Locomotion", "Climb", 0.1]]:
		var tr := AnimationNodeStateMachineTransition.new()
		tr.xfade_time = pair[2]
		sm.add_transition(pair[0], pair[1], tr)
	return sm

# Rapidez del suelo bajo el pie apoyado (en un ciclo de 1 s): a esa rapidez el pie no patina
func _natural_speed(a: Animation) -> float:
	var n := 120
	var pos := []
	for k in n:
		var t := a.length * k / n
		pos.append(_foot_world(a, t))
	var low := INF
	for p in pos:
		low = min(low, p.y)
	var total := 0.0
	var count := 0
	for k in n:
		var p0: Vector3 = pos[k]
		var p1: Vector3 = pos[(k + 1) % n]
		if p0.y < low + 0.01 and p1.y < low + 0.01:
			total += (p1.z - p0.z) / (a.length / n)
			count += 1
	return total / max(count, 1)

func _foot_world(a: Animation, t: float) -> Vector3:
	# Recalcula la pierna izquierda con las pistas del clip (en espacio del personaje)
	var g := {}
	for n in ["spine", "thigh.L", "shin.L", "foot.L"]:
		var i := sk.find_bone(n)
		var tp := a.find_track(NodePath(SKEL + ":" + n), Animation.TYPE_POSITION_3D)
		var tr := a.find_track(NodePath(SKEL + ":" + n), Animation.TYPE_ROTATION_3D)
		var local := Transform3D(Basis(a.rotation_track_interpolate(tr, t)), a.position_track_interpolate(tp, t))
		var parent := sk.get_bone_parent(i)
		if parent < 0:
			g[n] = S_c * local
		else:
			g[n] = g[sk.get_bone_name(parent)] * local
	return g["foot.L"].origin

# ---------------- Piernas: IK de dos huesos en el plano de la marcha ----------------
# f = cuanto esta el tobillo delante de la cadera, down = cuanto mas abajo. Devuelve [muslo, rodilla]
# como angulos absolutos (0 = vertical; muslo positivo hacia adelante, rodilla negativa = doblada).
func _leg(f: float, down: float) -> Array:
	var d: float = clamp(sqrt(f * f + down * down), 0.05, (L1 + L2) * 0.999)
	var phi := atan2(f, down)
	var a := acos(clamp((L1 * L1 + d * d - L2 * L2) / (2.0 * L1 * d), -1.0, 1.0))
	var b := acos(clamp((L1 * L1 + L2 * L2 - d * d) / (2.0 * L1 * L2), -1.0, 1.0))
	return [phi + a, -(PI - b)]

# Pone una pierna: tobillo en (f, altura) con la cadera bajada "drop"; foot_pitch extra (+ = punta arriba)
func _set_leg(p: Dictionary, side: String, f: float, ankle_y: float, drop: float, foot_pitch: float):
	var down: float = (hip_h - drop) - ankle_y
	var ang := _leg(f, down)
	p["th_" + side] = ang[0] - p.hips_x
	p["kn_" + side] = ang[1]
	p["ft_" + side] = -(ang[0] + ang[1]) + foot_pitch
	p.hips_y = -drop

# ---------------- Posturas ----------------
func _idle_pose(ph: float) -> Dictionary:
	var p: Dictionary = REST.duplicate()
	var b := sin(TAU * ph)
	var b2 := sin(TAU * ph * 2.0)
	p.spine_x = 0.02 + 0.012 * b2          # respiracion
	p.hips_roll = 0.015 * b               # cambia el peso de un pie al otro, apenas
	p.spine_y = 0.01 * b
	p.head_x = -0.02 - 0.008 * b2
	p.sh_l = 0.03 + 0.01 * b2
	p.sh_r = 0.03 + 0.01 * b2
	p.shz_l = 0.12
	p.shz_r = 0.12
	p.el_l = 0.2
	p.el_r = 0.2
	var drop := 0.015 + 0.005 * b
	_set_leg(p, "l", 0.02, ankle_h, drop, 0.0)
	_set_leg(p, "r", -0.02, ankle_h, drop, 0.0)
	return p

# Marcha con pies apoyados. ph = fase 0-1 del pie izquierdo; el derecho va medio ciclo despues.
# Durante el apoyo el punto del pie que toca el suelo retrocede a velocidad constante (no patina):
# primero el talon (punta arriba), luego el pie plano, y al final rueda sobre la punta (talon arriba).
const GAIT := {
	"walk": {"stance": 0.58, "reach": 0.36, "lift": 0.07, "drop": 0.06, "bob": 0.04, "heel": 0.22, "roll": 0.65},
	"run": {"stance": 0.28, "reach": 0.33, "lift": 0.32, "drop": 0.07, "bob": 0.03, "heel": 0.12, "roll": 0.75},
}

# Rapidez del suelo a la que el pie no patina, con un ciclo de 1 s
func _gait_speed(run: bool) -> float:
	var g: Dictionary = GAIT["run" if run else "walk"]
	return 2.0 * g.reach / g.stance

# Tobillo cuando el pie gira apoyado en un punto (talon o punta) que esta en pivot_f del suelo
func _pivot_ankle(pivot_f: float, pivot_y: float, off_f: float, off_y: float, angle: float) -> Vector2:
	# off = vector del tobillo al punto de apoyo con el pie plano; angle + = punta arriba
	var v := Vector2(off_f * cos(angle) - off_y * sin(angle), off_f * sin(angle) + off_y * cos(angle))
	return Vector2(pivot_f - v.x, pivot_y - v.y)

func _stance_ankle(g: Dictionary, u: float) -> Array:
	var ball_f: float = foot_ball.x
	var ball_y: float = foot_ball.y
	var heel_f: float = foot_heel.x
	var heel_y: float = foot_heel.y
	var c: float = g.reach * (1.0 - 2.0 * u)    # punto del suelo bajo el tobillo con el pie plano
	var a := 0.0
	var pos := Vector2(c, ankle_h)
	if u < 0.12:
		a = g.heel * (1.0 - smoothstep(0.0, 0.12, u))
		pos = _pivot_ankle(c + heel_f, 0.0, heel_f, heel_y, a)
	elif u > 0.55:
		a = -g.roll * pow((u - 0.55) / 0.45, 1.6)
		pos = _pivot_ankle(c + ball_f, 0.0, ball_f, ball_y, a)
	return [pos, a]

func _gait_pose(ph: float, run: bool) -> Dictionary:
	var g: Dictionary = GAIT["run" if run else "walk"]
	var p: Dictionary = REST.duplicate()
	var stance: float = g.stance
	p.hips_x = 0.08 if run else 0.0
	p.spine_x = 0.10 if run else 0.03       # correr: un poco inclinado hacia adelante
	p.head_x = -0.14 if run else -0.02
	# Caminar: la cadera baja cuando los dos pies tocan el suelo (como un pendulo).
	# Correr: baja a mitad del apoyo (amortigua) y sube en el vuelo.
	var c := cos(4.0 * PI * (ph - stance * 0.5))
	var drop: float = g.drop + (g.bob * c if run else -g.bob * c)
	for side in ["l", "r"]:
		var q := fposmod(ph + (0.0 if side == "l" else 0.5), 1.0)
		var pos: Vector2
		var a: float
		if q < stance:
			var st := _stance_ankle(g, q / stance)
			pos = st[0]
			a = st[1]
		else:
			# Vuelo del pie: del final del apoyo al inicio del siguiente, por arriba
			var u := (q - stance) / (1.0 - stance)
			var e := 0.5 - 0.5 * cos(PI * u)
			var from: Array = _stance_ankle(g, 1.0)
			var to: Array = _stance_ankle(g, 0.0)
			pos = from[0].lerp(to[0], e)
			var lift_shape := sin(PI * pow(u, 0.7)) if run else sin(PI * u)
			pos.y += g.lift * lift_shape
			a = lerp(float(from[1]), float(to[1]), smoothstep(0.2, 1.0, u))
		_set_leg(p, side, pos.x, pos.y, drop, a)
	# Pelvis y pecho giran opuestos; los brazos se mecen al reves que la pierna de su lado
	var sw := cos(TAU * ph)
	p.hips_twist = (-0.10 if run else -0.07) * sw
	p.spine_y = (0.16 if run else 0.10) * sw
	p.hips_roll = (0.02 if run else 0.025) * sin(TAU * ph * 2.0)
	var arm := cos(TAU * (ph - 0.04))
	if run:
		# Codos doblados cerca de 90 grados, brazos un poco mas arriba
		p.sh_l = 0.15 - 0.55 * arm
		p.sh_r = 0.15 + 0.55 * arm
		p.el_l = 1.35 + 0.25 * max(-arm, 0.0)
		p.el_r = 1.35 + 0.25 * max(arm, 0.0)
		p.shz_l = 0.14
		p.shz_r = 0.14
	else:
		# Brazos relajados, solo se mecen a los lados
		p.sh_l = 0.02 - 0.20 * arm
		p.sh_r = 0.02 + 0.20 * arm
		p.el_l = 0.18 + 0.12 * max(-arm, 0.0)
		p.el_r = 0.18 + 0.12 * max(arm, 0.0)
		p.shz_l = 0.12
		p.shz_r = 0.12
	return p

# En el aire: los brazos extendidos dan vueltas lentas; up = 1 subiendo, 0 en lo alto, -1 cayendo
func _air_pose(ph: float, up: float) -> Dictionary:
	var p: Dictionary = REST.duplicate()
	var rise: float = max(up, 0.0)
	var fall: float = max(-up, 0.0)
	var mid := 1.0 - rise - fall
	var a := TAU * ph
	var base_sh: float = 1.75 * rise + 1.45 * mid + 1.05 * fall
	var base_shz: float = 0.45 * rise + 0.70 * mid + 0.95 * fall
	var r := 0.35
	p.sh_l = base_sh + r * sin(a)
	p.sh_r = base_sh + r * sin(a)
	p.shz_l = base_shz + r * cos(a)
	p.shz_r = base_shz + r * cos(a)
	p.el_l = 0.22
	p.el_r = 0.22
	p.spine_x = -0.08 * rise + 0.02 * mid + 0.08 * fall
	p.head_x = 0.05 * rise - 0.05 * fall
	p.hips_x = -0.05 * rise
	# Piernas: subiendo, una rodilla arriba y la otra estirada atras; cayendo, se estiran para aterrizar
	p.th_l = 0.95 * rise + 0.55 * mid + 0.30 * fall
	p.kn_l = -1.35 * rise - 1.00 * mid - 0.45 * fall
	p.th_r = -0.25 * rise + 0.15 * mid + 0.12 * fall
	p.kn_r = -0.55 * rise - 0.80 * mid - 0.35 * fall
	p.ft_l = -0.3
	p.ft_r = -0.35
	return p

# Aterrizaje: rodillas dobladas para amortiguar, torso adelante y brazos abiertos al frente
func _land_pose() -> Dictionary:
	var p: Dictionary = REST.duplicate()
	p.hips_x = 0.25
	p.spine_x = 0.35
	p.head_x = -0.35
	var drop := hip_h * 0.38
	_set_leg(p, "l", 0.12, ankle_h, drop, 0.0)
	_set_leg(p, "r", 0.02, ankle_h, drop, 0.0)
	p.sh_l = 0.75
	p.sh_r = 0.65
	p.shz_l = 0.85
	p.shz_r = 0.85
	p.el_l = 0.25
	p.el_r = 0.25
	return p

func _hang_pose(sw: float, side: float, s: float) -> Dictionary:
	var p: Dictionary = REST.duplicate()
	var sp := s if side != 0.0 else 0.0
	p.spine_x = 0.05 + sw * 0.12
	p.hips_x = -sw * 0.2
	p.head_x = 0.3
	p.th_l = 0.12 + sw * 0.8 + 0.12 * sp
	p.th_r = 0.04 + sw * 0.65 - 0.12 * sp
	p.kn_l = -0.25 - absf(sw) * 0.5
	p.kn_r = -0.15 - absf(sw) * 0.4
	p.ft_l = -0.45
	p.ft_r = -0.4
	p.sh_l = PI - 0.15
	p.sh_r = PI - 0.15
	p.el_l = 0.05
	p.el_r = 0.05
	p.shz_l = HANG_SPREAD
	p.shz_r = HANG_SPREAD
	if side != 0.0:
		var m_l: float = max(s, 0.0)
		var m_r: float = max(-s, 0.0)
		var lead_l := side < 0.0
		p.shz_l += (0.25 if lead_l else -0.15) * m_l
		p.shz_r += (0.25 if not lead_l else -0.15) * m_r
		p.sh_l -= 0.12 * m_l
		p.sh_r -= 0.12 * m_r
		p.el_l += 0.25 * m_l
		p.el_r += 0.25 * m_r
	return p

const CLIMB_ARMS := {
	0.00: {"sh_l": PI - 0.15, "sh_r": PI - 0.15, "el_l": 0.05, "el_r": 0.05, "shz_l": HANG_SPREAD, "shz_r": HANG_SPREAD},
	0.13: {"sh_l": PI - 0.2, "sh_r": PI - 0.2, "el_l": 0.15, "el_r": 0.15, "shz_l": HANG_SPREAD, "shz_r": HANG_SPREAD},
	0.40: {"sh_l": 2.0, "sh_r": 2.0, "el_l": 1.5, "el_r": 1.5, "shz_l": 0.35, "shz_r": 0.35},
}

func _climb_pose(t: float) -> Dictionary:
	var seg := CurveUtil.segment(PC.CLIMB_POSES, t)
	var p: Dictionary = REST.duplicate()
	for key_name in PC.KEYS:
		if key_name == "roll":
			continue
		var v := []
		for i in 4:
			var kp: Dictionary = seg[i][1]
			var arms: Dictionary = CLIMB_ARMS.get(seg[i][0], {})
			v.append(arms.get(key_name, kp.get(key_name, PC.REST[key_name])))
		p[key_name] = CurveUtil.hermite(v[0], v[1], v[2], v[3], seg[0][0], seg[1][0], seg[2][0], seg[3][0], seg[4])
	p.hips_y *= hip_scale
	# Pies: casi en linea con la pierna, punta un poco abajo
	p.ft_l = -0.2
	p.ft_r = -0.2
	return p

# ---------------- De postura a huesos ----------------
func _joints(p: Dictionary) -> Dictionary:
	var body := Basis(Vector3.UP, p.hips_twist) * Basis(Vector3.BACK, p.hips_roll) * Basis(Vector3.RIGHT, p.hips_x)
	var half := Basis.from_euler(Vector3(p.spine_x * 0.5, p.spine_y * 0.5, 0.0))
	var abdomen := body * half
	var chest := abdomen * half
	var neck := chest * Basis(Vector3.RIGHT, p.head_x * 0.4)
	var upper_l := chest * Basis.from_euler(Vector3(p.sh_l, 0.0, -p.shz_l))
	var upper_r := chest * Basis.from_euler(Vector3(p.sh_r, 0.0, p.shz_r))
	var lower_l := upper_l * Basis(Vector3.RIGHT, p.el_l)
	var lower_r := upper_r * Basis(Vector3.RIGHT, p.el_r)
	var thigh_l := body * Basis(Vector3.RIGHT, p.th_l)
	var thigh_r := body * Basis(Vector3.RIGHT, p.th_r)
	var shin_l := thigh_l * Basis(Vector3.RIGHT, p.kn_l)
	var shin_r := thigh_r * Basis(Vector3.RIGHT, p.kn_r)
	return {
		"body": body, "abdomen": abdomen, "chest": chest, "neck": neck,
		"head": neck * Basis(Vector3.RIGHT, p.head_x * 0.6),
		"upper_l": upper_l, "lower_l": lower_l, "hand_l": lower_l * Basis(Vector3.RIGHT, 0.1),
		"upper_r": upper_r, "lower_r": lower_r, "hand_r": lower_r * Basis(Vector3.RIGHT, 0.1),
		"thigh_l": thigh_l, "shin_l": shin_l, "foot_l": shin_l * Basis(Vector3.RIGHT, p.ft_l),
		"thigh_r": thigh_r, "shin_r": shin_r, "foot_r": shin_r * Basis(Vector3.RIGHT, p.ft_r),
	}

func _bone_locals(p: Dictionary) -> Dictionary:
	var J := _joints(p)
	var g := {}
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		var parent := sk.get_bone_parent(i)
		var rest: Transform3D = rest_c[n]
		var origin := rest.origin
		var pn := ""
		if parent >= 0:
			pn = sk.get_bone_name(parent)
			origin = g[pn] * (rest_c[pn].affine_inverse() * rest.origin)
		if n == "spine":
			origin.y += p.hips_y
		var basis := rest.basis
		if MAP.has(n):
			basis = J[MAP[n].j] * align[n] * rest.basis
		elif parent >= 0:
			basis = g[pn].basis * (rest_c[pn].basis.inverse() * rest.basis)
		g[n] = Transform3D(basis, origin)
	var out := {}
	var inv := S_c.affine_inverse()
	for n in animated:
		var i := sk.find_bone(n)
		var parent := sk.get_bone_parent(i)
		var gs: Transform3D = inv * g[n]
		out[n] = gs if parent < 0 else (inv * g[sk.get_bone_name(parent)]).affine_inverse() * gs
	return out

func _clip(length: float, samples: int, pose_fn: Callable, loop: bool) -> Animation:
	var a := Animation.new()
	a.length = length
	var tracks := {}
	for n in animated:
		var path := NodePath(SKEL + ":" + n)
		var tp := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(tp, path)
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, path)
		tracks[n] = [tp, tr]
	var count: int = max(samples, 1)
	for k in count + 1:
		var ph := float(k) / count
		var locals := _bone_locals(pose_fn.call(fmod(ph, 1.0) if loop and k == count else ph))
		for n in locals:
			var xf: Transform3D = locals[n]
			a.position_track_insert_key(tracks[n][0], length * ph, xf.origin)
			a.rotation_track_insert_key(tracks[n][1], length * ph, xf.basis.get_rotation_quaternion())
	if loop:
		a.loop_mode = Animation.LOOP_LINEAR
	return a
