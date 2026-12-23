extends SceneTree
# Genera player/human_character.tscn y todas sus animaciones a partir del modelo humano CC0
# (assets/characters/human/male_base_mesh.glb, sin animaciones propias).
# Uso (desde la carpeta del proyecto):
#   godot --headless --editor --quit             (importa el .glb la primera vez)
#   godot --headless -s res://tools/build_character.gd
#
# Estilo buscado (lo pidio wacho, referencia: Lara Croft en Tomb Raider 2013 a Shadow):
#   caminar lento y relajado, brazos solo meciendose a los lados; correr (Shift) con codos doblados
#   y brazos un poco mas arriba. El salto y el aterrizaje siguen las guias por fases de wacho
#   (docs/movimiento.md: "Guia del salto" y "Guia del aterrizaje").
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
const AIR_CYCLE := 1.6           # ciclo de las pequenas correcciones de equilibrio en el aire (s)
const TAKEOFF_TIME := 0.16       # despegue (fase B), igual que en human_character.gd

# hueso -> articulacion; "child" = hueso hacia el que apunta (se alinea hacia abajo en angulo 0)
const MAP := {
	"spine": {"j": "body"}, "spine.001": {"j": "abdomen"}, "spine.002": {"j": "chest"},
	"spine.003": {"j": "chest"}, "spine.004": {"j": "neck"}, "spine.005": {"j": "head"},
	"shoulder.L": {"j": "clav_l"}, "shoulder.R": {"j": "clav_r"},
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
	"hips_y": 0.0, "hips_z": 0.0, "hips_x": 0.0, "hips_twist": 0.0, "hips_roll": 0.0,
	"spine_x": 0.0, "spine_y": 0.0, "head_x": 0.0,
	"sh_l": 0.0, "sh_r": 0.0, "shz_l": 0.1, "shz_r": 0.1, "el_l": 0.15, "el_r": 0.15,
	"th_l": 0.0, "th_r": 0.0, "kn_l": 0.0, "kn_r": 0.0, "ft_l": 0.0, "ft_r": 0.0,
	# usados por la caida: piernas abiertas (thz) y giradas (thy), torso y cabeza de lado,
	# hombros que suben (sl), munecas (wr) y cabeza girada (head_y)
	"thz_l": 0.0, "thz_r": 0.0, "thy_l": 0.0, "thy_r": 0.0, "spine_z": 0.0, "head_z": 0.0, "head_y": 0.0,
	"sl_l": 0.0, "sl_r": 0.0, "wr_l": 0.0, "wr_r": 0.0, "hips_lat": 0.0,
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
	lib.add_animation("Walk", _clip(1.0, 40, func(p): return _walk_pose(p), true))
	lib.add_animation("Run", _clip(1.0, 30, func(p): return _gait_pose(p, true), true))
	lib.add_animation("JumpPrep", _clip(1.0, 1, func(_p): return _prep_pose(), true))
	lib.add_animation("Takeoff", _clip(TAKEOFF_TIME, 12, func(p): return _takeoff_pose(p), false))
	lib.add_animation("FlightVertical", _clip(AIR_CYCLE, 32, func(p): return _flight_pose(p, 0.0), true))
	lib.add_animation("FlightLong", _clip(AIR_CYCLE, 32, func(p): return _flight_pose(p, 1.0), true))
	lib.add_animation("PreLand", _clip(1.0, 1, func(_p): return _preland_pose(), true))
	lib.add_animation("FallStart", _clip(FALL_START, 14, func(p): return _fall_start_pose(p), false))
	lib.add_animation("FreeFall", _clip(FALL_CYCLE, 240, func(p): return _freefall_pose(p), true))
	lib.add_animation("LandLight", _clip(1.0, 30, func(p): return _land_pose(p, 0.0), false))
	lib.add_animation("LandHeavy", _clip(1.0, 30, func(p): return _land_pose(p, 1.0), false))
	for hv in [["Hang", 0.0, 0.0], ["HangSwingFwd", 1.0, 0.0], ["HangSwingBack", -1.0, 0.0],
			["HangLeanR", 0.0, 1.0], ["HangLeanL", 0.0, -1.0]]:
		var sw: float = hv[1]
		var ln: float = hv[2]
		lib.add_animation(hv[0], _clip(HANG_CYCLE, 72, func(p): return _hang_pose(p, sw, ln), true))
	lib.add_animation("ClimbUp", _clip(1.35, 40, func(p): return _climb_pose(p), false))
	# Caminar usa la rapidez medida en la animacion (el talon y la punta giran, asi que difiere un poco de la formula)
	var speeds := {"Walk": snappedf(_natural_speed(lib.get_animation("Walk")), 0.001), "Run": _gait_speed(true)}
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
	var colored: ArrayMesh = preload("res://tools/appearance.gd").new().build(mmi)   # ropa, cara y pelo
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
	# Aterrizaje: Land (cuerpo entero, parado o caminando) y LandUpper (solo torso y brazos, corriendo:
	# las piernas siguen la zancada). Cada uno: BlendSpace1D LandLight/LandHeavy + TimeSeek.
	var upper := []
	for b in ["spine.001", "spine.002", "spine.003", "spine.004", "spine.005", "shoulder.L", "shoulder.R",
			"upper_arm.L", "forearm.L", "hand.L", "upper_arm.R", "forearm.R", "hand.R"]:
		upper.append(b)
	var prev := "Pace"
	var x := 440
	for nm in ["Land", "LandUpper"]:
		var ls := AnimationNodeBlendSpace1D.new()
		ls.min_space = 0.0
		ls.max_space = 1.0
		ls.sync = true
		ls.add_blend_point(_anim("moves/LandLight"), 0.0)
		ls.add_blend_point(_anim("moves/LandHeavy"), 1.0)
		loco.add_node(nm + "Style", ls, Vector2(x - 220, 200))
		loco.add_node(nm + "Seek", AnimationNodeTimeSeek.new(), Vector2(x - 220, 340))
		var bl := AnimationNodeBlend2.new()
		if nm == "LandUpper":
			bl.filter_enabled = true
			for b in upper:
				bl.set_filter_path(NodePath(SKEL + ":" + b), true)
		loco.add_node(nm, bl, Vector2(x, 0))
		loco.connect_node(nm + "Seek", 0, nm + "Style")
		loco.connect_node(nm, 0, prev)
		loco.connect_node(nm, 1, nm + "Seek")
		prev = nm
		x += 220
	loco.add_node("PrepPose", _anim("moves/JumpPrep"), Vector2(x, 160))
	loco.add_node("Prep", AnimationNodeBlend2.new(), Vector2(x + 220, 0))
	loco.connect_node("Pace", 0, "Speed")
	loco.connect_node("Prep", 0, prev)
	loco.connect_node("Prep", 1, "PrepPose")
	loco.connect_node("output", 0, "Prep")
	sm.add_node("Locomotion", loco, Vector2(200, 100))
	# En el aire: vuelo (corto o largo) + despegue al principio + preparacion para aterrizar al final
	var air := AnimationNodeBlendTree.new()
	var style := AnimationNodeBlendSpace1D.new()
	style.min_space = 0.0
	style.max_space = 1.0
	style.sync = true
	style.add_blend_point(_anim("moves/FlightVertical"), 0.0)
	style.add_blend_point(_anim("moves/FlightLong"), 1.0)
	air.add_node("Style", style, Vector2(0, 0))
	air.add_node("TakeoffAnim", _anim("moves/Takeoff"), Vector2(0, 180))
	air.add_node("TakeoffSeek", AnimationNodeTimeSeek.new(), Vector2(200, 180))
	air.add_node("Takeoff", AnimationNodeBlend2.new(), Vector2(260, 0))
	air.add_node("PreLandPose", _anim("moves/PreLand"), Vector2(260, 180))
	air.add_node("PreLand", AnimationNodeBlend2.new(), Vector2(500, 0))
	air.connect_node("TakeoffSeek", 0, "TakeoffAnim")
	air.connect_node("Takeoff", 0, "Style")
	air.connect_node("Takeoff", 1, "TakeoffSeek")
	air.connect_node("PreLand", 0, "Takeoff")
	air.connect_node("PreLand", 1, "PreLandPose")
	air.connect_node("output", 0, "PreLand")
	sm.add_node("Air", air, Vector2(450, 100))
	# Caida (al perder el apoyo, o cuando la caida de un salto se hace larga): perdida de apoyo (TimeSeek)
	# que se apaga hacia la caida libre, y la preparacion para aterrizar segun la distancia al suelo
	var fall := AnimationNodeBlendTree.new()
	fall.add_node("FreeFall", _anim("moves/FreeFall"), Vector2(0, 0))
	fall.add_node("StartAnim", _anim("moves/FallStart"), Vector2(0, 180))
	fall.add_node("StartSeek", AnimationNodeTimeSeek.new(), Vector2(200, 180))
	fall.add_node("Start", AnimationNodeBlend2.new(), Vector2(260, 0))
	fall.add_node("PreLandPose", _anim("moves/PreLand"), Vector2(260, 180))
	fall.add_node("PreLand", AnimationNodeBlend2.new(), Vector2(500, 0))
	fall.connect_node("StartSeek", 0, "StartAnim")
	fall.connect_node("Start", 0, "FreeFall")
	fall.connect_node("Start", 1, "StartSeek")
	fall.connect_node("PreLand", 0, "Start")
	fall.connect_node("PreLand", 1, "PreLandPose")
	fall.connect_node("output", 0, "PreLand")
	sm.add_node("Fall", fall, Vector2(450, 300))
	# Colgado: reposo + balanceo (adelante / atras) + cuerpo de lado por partes. Cada par de Blend2 mezcla
	# HangLeanR (amount +) o HangLeanL (amount -) solo en su zona: Torso, Pelvis o Legs. human_character.gd
	# les da valores con retraso (hombros -> caja toracica -> pelvis -> piernas).
	var hang := AnimationNodeBlendTree.new()
	hang.add_node("Idle", _anim("moves/Hang"), Vector2(0, 0))
	var zones := {
		"Swing": [],
		"Torso": ["spine.001", "spine.002", "spine.003", "spine.004", "spine.005", "shoulder.L", "shoulder.R"],
		"Pelvis": ["spine"],
		"Legs": ["thigh.L", "shin.L", "foot.L", "thigh.R", "shin.R", "foot.R"],
	}
	var prev_h := "Idle"
	var hx := 220
	for z in zones:
		for side in ["Pos", "Neg"]:
			var anim_name := ""
			if z == "Swing":
				anim_name = "HangSwingFwd" if side == "Pos" else "HangSwingBack"
			else:
				anim_name = "HangLeanR" if side == "Pos" else "HangLeanL"
			var bl := AnimationNodeBlend2.new()
			bl.sync = true
			if not zones[z].is_empty():
				bl.filter_enabled = true
				for b in zones[z]:
					bl.set_filter_path(NodePath(SKEL + ":" + b), true)
			var nm: String = z + side
			hang.add_node(nm + "Anim", _anim("moves/" + anim_name), Vector2(hx, 200))
			hang.add_node(nm, bl, Vector2(hx, 0))
			hang.connect_node(nm, 0, prev_h)
			hang.connect_node(nm, 1, nm + "Anim")
			prev_h = nm
			hx += 220
	hang.connect_node("output", 0, prev_h)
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
	for pair in [["Locomotion", "Air", 0.06], ["Air", "Locomotion", 0.1], ["Air", "Hang", 0.12],
			["Hang", "Air", 0.25], ["Hang", "Climb", 0.08], ["Climb", "Locomotion", 0.2],
			["Climb", "Air", 0.2], ["Locomotion", "Hang", 0.15], ["Locomotion", "Climb", 0.1],
			["Locomotion", "Fall", 0.25], ["Air", "Fall", 0.45], ["Hang", "Fall", 0.3], ["Climb", "Fall", 0.25],
			["Fall", "Locomotion", 0.1], ["Fall", "Hang", 0.12], ["Fall", "Air", 0.06]]:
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
# Signos: hips_x y spine_x negativos inclinan hacia ADELANTE; head_x positivo levanta la mirada.
# hips_z positivo lleva la pelvis hacia atras. th positivo = muslo adelante; kn negativo = rodilla doblada.

# Cabeza que compensa la inclinacion del cuerpo para seguir mirando al frente
func _gaze(p: Dictionary, extra := 0.0):
	p.head_x = -(p.hips_x + p.spine_x) * 0.85 + extra
func _idle_pose(ph: float) -> Dictionary:
	var p: Dictionary = REST.duplicate()
	var b := sin(TAU * ph)
	var b2 := sin(TAU * ph * 2.0)
	p.spine_x = -0.01 + 0.012 * b2         # respiracion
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
	"walk": {"stance": 0.62, "reach": 0.34, "lift": 0.045, "drop": 0.0, "bob": 0.0, "heel": 0.20, "roll": 0.50},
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
	p.hips_x = -0.06 if run else 0.0
	p.spine_x = -0.10 if run else -0.03     # correr: un poco inclinado hacia adelante
	_gaze(p)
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

# ---------------- Caminata (guia de wacho del 23 dic) ----------------
# ph = fase 0-1; el pie izquierdo toca el suelo con el talon en ph = 0 y el derecho en 0.5.
# Lo que hacia que las rodillas se vieran adelantadas: la cadera iba 2 a 10 cm mas baja todo el ciclo (rodillas
# siempre dobladas), el paso era largo (0.72 m) y el pie en el aire avanzaba desde el principio del balanceo.
# Ahora: paso de 0.68 m con mas tiempo de apoyo; la cadera solo baja lo que haga falta para que la pierna de apoyo llegue al suelo sin
# bloquear la rodilla (asi sube en el apoyo medio y baja al apoyar los dos pies), mas una pequena amortiguacion
# al tocar con el talon; en el balanceo primero se dobla la rodilla con el pie atras, despues avanza el pie y la
# rodilla se extiende; el pie pasa a ~4 cm del suelo.
const WALK_KNEE_MIN := 0.09      # flexion minima de la rodilla de apoyo (rad): nunca bloqueada
const WALK_ARM_LAG := 0.05       # los brazos van un poco detras de las piernas (fraccion del ciclo)
const WALK_TORSO_LAG := 0.03     # el torso va un poco detras de la pelvis

# Tobillo de una pierna en la fase q (0 = contacto del talon): [posicion (adelante, altura), angulo del pie, apoyo]
func _walk_ankle(q: float) -> Array:
	var g: Dictionary = GAIT["walk"]
	var stance: float = g.stance
	if q < stance:
		var st := _stance_ankle(g, q / stance)
		return [st[0], st[1], true]
	var u := (q - stance) / (1.0 - stance)
	var from: Array = _stance_ankle(g, 1.0)
	var to: Array = _stance_ankle(g, 0.0)
	# Adelante: empieza despacio (la rodilla se dobla con el pie todavia atras) y al final frena y retrocede un
	# poco, a la rapidez del suelo, para que el talon toque sin deslizarse (curva de Hermite con esas pendientes)
	var m: float = -2.0 * g.reach * (1.0 - stance) / stance
	var u2 := u * u
	var u3 := u2 * u
	var pos: Vector2 = from[0].lerp(to[0], -2.0 * u3 + 3.0 * u2)
	pos.x += (u3 - 2.0 * u2 + u) * m + (u3 - u2) * m
	# Altura: el pie sube poco y pronto (despega la punta) y baja suave hasta el talon
	pos.y += g.lift * pow(sin(PI * pow(u, 0.8)), 1.3)
	# Pie: de la flexion plantar del impulso a plano a mitad del balanceo y a punta arriba para el contacto
	var a: float
	if u < 0.45:
		a = lerp(float(from[1]), 0.0, smoothstep(0.0, 0.45, u))
	else:
		a = lerp(0.0, float(to[1]), smoothstep(0.55, 1.0, u))
	return [pos, a, false]

# Cuanto tiene que bajar la cadera para que la pierna de apoyo llegue a su tobillo sin bloquear la rodilla
func _walk_need_drop(ph: float) -> float:
	var dmax := sqrt(L1 * L1 + L2 * L2 + 2.0 * L1 * L2 * cos(WALK_KNEE_MIN))
	var need := 0.0
	for off in [0.0, 0.5]:
		var w := _walk_ankle(fposmod(ph + off, 1.0))
		if w[2]:
			var f: float = w[0].x
			var y: float = w[0].y
			need = maxf(need, hip_h - y - sqrt(maxf(dmax * dmax - f * f, 0.0)))
	return need

func _walk_drop(ph: float) -> float:
	# max en una ventana (que siempre alcance) y despues promedio (que sea suave): sube y baja sin saltos
	var acc := 0.0
	for i in 7:
		var c := ph + (i - 3) * 0.015
		var m := 0.0
		for j in 7:
			m = maxf(m, _walk_need_drop(c + (j - 3) * 0.015))
		acc += m
	var drop := acc / 7.0
	# Amortiguacion al apoyar el talon (fase 2): la rodilla se dobla un poco y la cadera baja 1.2 cm
	var stance: float = GAIT["walk"].stance
	for off in [0.0, 0.5]:
		var q := fposmod(ph + off, 1.0)
		if q < stance * 0.35:
			drop += 0.012 * sin(PI * q / (stance * 0.35))
	return drop + 0.004

func _walk_pose(ph: float) -> Dictionary:
	var p: Dictionary = REST.duplicate()
	var drop := _walk_drop(ph)
	# Torso erguido con una ligera inclinacion adelante; la espalda absorbe el sube y baja (dos veces por ciclo)
	p.hips_x = 0.0
	p.spine_x = -0.04 + 0.012 * cos(2.0 * TAU * (ph - 0.08))
	for side in ["l", "r"]:
		var w := _walk_ankle(fposmod(ph + (0.0 if side == "l" else 0.5), 1.0))
		_set_leg(p, side, w[0].x, w[0].y, drop, w[1])
	# Pelvis: gira hacia la pierna que avanza (izquierda adelante en ph = 0) y se inclina: baja el lado de la
	# pierna en el aire. Sutil.
	var sw := cos(TAU * ph)
	p.hips_twist = -0.06 * sw
	p.hips_roll = -0.03 * sin(TAU * (ph - 0.05))
	# Las piernas no giran con la pelvis (si no, el pie apoyado se correria de lado y patinaria)
	p.thy_l = -p.hips_twist
	p.thy_r = p.hips_twist
	p.thz_l = p.hips_roll
	p.thz_r = -p.hips_roll
	# Torso: gira al reves que la pelvis, un poco despues
	var swt := cos(TAU * (ph - WALK_TORSO_LAG))
	p.spine_y = 0.09 * swt
	p.spine_z = 0.012 * sin(TAU * (ph - 0.05 - WALK_TORSO_LAG))
	# Cabeza estable: compensa casi todo el giro y la inclinacion, mira al frente
	_gaze(p)
	p.head_y = -0.85 * (p.hips_twist + p.spine_y)
	p.head_z = -0.8 * (p.hips_roll + p.spine_z)
	# Brazos: al reves que las piernas, desde el hombro, con codos un poco doblados y no simetricos
	var arm := cos(TAU * (ph - WALK_ARM_LAG))
	p.sh_l = 0.03 - 0.20 * arm
	p.sh_r = 0.05 + 0.24 * arm
	p.el_l = 0.20 + 0.14 * maxf(-arm, 0.0)
	p.el_r = 0.24 + 0.16 * maxf(arm, 0.0)
	p.shz_l = 0.13 + 0.015 * maxf(arm, 0.0)
	p.shz_r = 0.15 + 0.015 * maxf(-arm, 0.0)
	p.wr_l = 0.06 * cos(TAU * (ph - WALK_ARM_LAG - 0.06))
	p.wr_r = -0.06 * cos(TAU * (ph - WALK_ARM_LAG - 0.06))
	# Hombros: suben un poco el del lado de la pierna de apoyo (al reves que la pelvis)
	p.sl_l = 0.01 + 0.012 * sin(TAU * (ph - 0.05))
	p.sl_r = 0.01 - 0.012 * sin(TAU * (ph - 0.05))
	return p

# ---------------- Salto (guia de wacho del 23 dic, fases A a D) ----------------
# Pierna de impulso = izquierda (queda atras); secundaria = derecha.

# A. Preparacion: rodillas un poco dobladas, pelvis abajo y atras, torso adelante, brazos atras.
func _prep_pose() -> Dictionary:
	var p: Dictionary = REST.duplicate()
	p.hips_x = -0.14
	p.spine_x = -0.12
	_gaze(p)
	p.hips_z = 0.05
	var drop := hip_h * 0.12
	_set_leg(p, "l", -0.03 + p.hips_z, ankle_h, drop, 0.0)
	_set_leg(p, "r", 0.09 + p.hips_z, ankle_h, drop, 0.0)
	p.sh_l = -0.45
	p.sh_r = -0.38
	p.shz_l = 0.14
	p.shz_r = 0.12
	p.el_l = 0.65
	p.el_r = 0.55
	return p

# B. Despegue (t = 0 a 1 en ~0.16 s): la pierna de impulso se extiende en cadena
# (cadera, luego rodilla, al final tobillo); la secundaria se estira rapido y luego sube la rodilla;
# el torso se endereza sin arquearse y los brazos van de atras hacia adelante y arriba.
func _takeoff_pose(t: float) -> Dictionary:
	var a := _prep_pose()
	var p: Dictionary = a.duplicate()
	var hip := smoothstep(0.0, 0.55, t)
	var knee := smoothstep(0.2, 0.8, t)
	var ankle := smoothstep(0.5, 1.0, t)
	# Pierna de impulso: angulos absolutos para que la cadena se vea
	var th_abs: float = a.th_l + a.hips_x
	var ft_abs: float = a.th_l + a.hips_x + a.kn_l + a.ft_l
	var th_l: float = lerp(th_abs, -0.28, hip)
	var kn_l: float = lerp(float(a.kn_l), -0.12, knee)
	var foot_abs: float = lerp(ft_abs, -0.75, ankle)
	# Secundaria: se estira rapido (hasta t 0.3) y despues sube el muslo y dobla la rodilla
	var ext := smoothstep(0.0, 0.3, t)
	var lift := smoothstep(0.3, 1.0, t)
	var th_r: float = lerp(lerp(float(a.th_r + a.hips_x), 0.05, ext), 0.5, lift)
	var kn_r: float = lerp(lerp(float(a.kn_r), -0.25, ext), -0.95, lift)
	p.hips_x = lerp(float(a.hips_x), -0.06, hip)
	p.spine_x = lerp(float(a.spine_x), -0.09, smoothstep(0.1, 0.9, t))
	_gaze(p)
	p.hips_z = lerp(float(a.hips_z), -0.03, hip)
	p.hips_y = lerp(float(a.hips_y), 0.0, hip)
	p.th_l = th_l - p.hips_x
	p.kn_l = kn_l
	p.ft_l = foot_abs - (th_l + kn_l)
	p.th_r = th_r - p.hips_x
	p.kn_r = kn_r
	p.ft_r = -(th_r + kn_r) - 0.3 * lift
	var arm := smoothstep(0.1, 1.0, t)
	p.sh_l = lerp(float(a.sh_l), 0.85, arm)
	p.sh_r = lerp(float(a.sh_r), 0.65, arm)
	p.el_l = lerp(float(a.el_l), 0.75, arm)
	p.el_r = lerp(float(a.el_r), 0.85, arm)
	p.shz_l = lerp(float(a.shz_l), 0.3, arm)
	p.shz_r = lerp(float(a.shz_r), 0.25, arm)
	return p

# C. Vuelo: rodillas un poco dobladas, pierna de impulso mas estirada, nada simetrico,
# brazos separados del torso a distintas alturas. long = 0 salto corto y vertical, 1 salto largo.
# ph recorre un ciclo lento con pequenas correcciones de equilibrio (que no se vea rigido).
func _flight_pose(ph: float, long: float) -> Dictionary:
	var p: Dictionary = REST.duplicate()
	var w1 := sin(TAU * ph)
	var w2 := sin(TAU * ph * 2.0 + 1.3)
	var v := 1.0 - long
	p.hips_x = -0.03 * v - 0.06 * long + 0.015 * w2
	p.spine_x = -0.05 * v - 0.14 * long + 0.02 * w1
	p.spine_y = 0.04 * w1
	p.hips_roll = 0.025 * w2
	_gaze(p, 0.03 * w2)
	# Pierna de impulso (izquierda): mas estirada; en el salto largo queda un poco atras
	p.th_l = (0.22 * v - 0.05 * long) + 0.04 * w2 - p.hips_x
	p.kn_l = (-0.42 * v - 0.55 * long) + 0.05 * w1
	p.ft_l = -0.35 + 0.06 * w1
	# Secundaria (derecha): muslo adelante y rodilla mas doblada
	p.th_r = (0.55 * v + 0.72 * long) + 0.04 * w1 - p.hips_x
	p.kn_r = (-0.95 * v - 1.05 * long) + 0.05 * w2
	p.ft_r = -0.25 + 0.05 * w2
	# Brazos: separados, codos doblados, a distintas alturas; en el largo van mas adelante
	p.sh_l = 0.22 * v + 0.45 * long + 0.06 * w1
	p.sh_r = 0.36 * v + 0.12 * long - 0.05 * w2
	p.shz_l = 0.52 + 0.05 * w2
	p.shz_r = 0.45 + 0.05 * w1
	p.el_l = 0.50 + 0.08 * w2
	p.el_r = 0.62 + 0.06 * w1
	return p

# D. Preparacion para aterrizar: rodillas mas dobladas, muslos adelante, pies hacia el suelo,
# una pierna un poco adelante, pelvis abajo y atras, brazos un poco adelante y a los lados.
func _preland_pose() -> Dictionary:
	var p: Dictionary = REST.duplicate()
	p.hips_x = -0.10
	p.spine_x = -0.10
	_gaze(p)
	p.hips_z = 0.05
	p.hips_y = -0.04
	p.th_l = 0.55 - p.hips_x
	p.kn_l = -0.85
	p.ft_l = -(0.55 + -0.85) - 0.12
	p.th_r = 0.75 - p.hips_x
	p.kn_r = -0.95
	p.ft_r = -(0.75 + -0.95) - 0.08
	p.sh_l = 0.55
	p.sh_r = 0.45
	p.shz_l = 0.55
	p.shz_r = 0.6
	p.el_l = 0.6
	p.el_r = 0.7
	return p

# ---------------- Aterrizaje (guia de wacho del 23 dic: contacto, absorcion, recuperacion) ----------------
# Una sola animacion de 1 s normalizada; human_character.gd la recorre mas rapido o mas lento segun la
# intensidad. heavy = 0 salto normal, 1 caida considerable (el salto pequeno usa heavy 0 con menos peso).
# La pierna derecha llega primero (viene adelantada de la fase D) y carga un poco mas de peso.
# Claves (t): 0 contacto con la punta del pie derecho; 0.12 el izquierdo toca y el talon derecho baja;
# 0.32 absorcion maxima; 0.58 empieza a levantarse con los brazos aun adelante (inercia);
# 0.82 casi derecho, brazos un poco atras; 1 postura de reposo.
const LAND_T := [0.0, 0.12, 0.32, 0.58, 0.82, 1.0]
const LAND_FOOT_R := 0.06     # donde quedan los pies (adelante del centro), escalonados
const LAND_FOOT_L := -0.04

func _land_keys(heavy: float) -> Dictionary:
	var h := heavy
	return {
		"drop": [0.03, hip_h * (0.07 + 0.10 * h), hip_h * (0.14 + 0.25 * h), hip_h * (0.09 + 0.17 * h), hip_h * (0.03 + 0.04 * h), 0.015],
		"hips_z": [0.05, 0.06 + 0.02 * h, 0.05 + 0.06 * h, 0.04 + 0.04 * h, 0.01, 0.0],
		"hips_x": [-0.10, -0.14 - 0.06 * h, -0.16 - 0.18 * h, -0.10 - 0.12 * h, -0.03 - 0.03 * h, 0.0],
		"spine_x": [-0.10, -0.12 - 0.06 * h, -0.14 - 0.16 * h, -0.10 - 0.10 * h, -0.03 - 0.02 * h, -0.01],
		"hips_roll": [0.0, -0.02, -0.03 - 0.03 * h, -0.02 - 0.02 * h, 0.0, 0.0],
		"spine_y": [0.0, 0.02, 0.04 + 0.02 * h, 0.03, 0.0, 0.0],
		"look": [0.0, -0.05, -0.10 - 0.06 * h, -0.06, -0.01, -0.0285],
		# pies: posicion en el suelo, angulo (negativo = punta abajo, gira sobre la punta) y altura extra
		"g_r": [LAND_FOOT_R, LAND_FOOT_R, LAND_FOOT_R, LAND_FOOT_R, LAND_FOOT_R, -0.02],
		"a_r": [-(0.30 - 0.12 * h), -0.04, 0.0, 0.0, 0.0, 0.0],
		"y_r": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
		"g_l": [LAND_FOOT_L, LAND_FOOT_L, LAND_FOOT_L, LAND_FOOT_L, LAND_FOOT_L, 0.02],
		"a_l": [-0.40, -0.22, -0.02, 0.0, 0.0, 0.0],
		"y_l": [0.05, 0.0, 0.0, 0.0, 0.0, 0.0],
		# brazos adelante para compensar el torso, el izquierdo mas adelante; vuelven con inercia
		"sh_l": [0.55, 0.62 + 0.08 * h, 0.72 + 0.22 * h, 0.55 + 0.15 * h, 0.02, 0.03],
		"sh_r": [0.45, 0.50 + 0.06 * h, 0.52 + 0.18 * h, 0.40 + 0.12 * h, 0.10, 0.03],
		"shz_l": [0.55, 0.48, 0.40 + 0.08 * h, 0.30, 0.14, 0.12],
		"shz_r": [0.60, 0.52, 0.46 + 0.08 * h, 0.34, 0.15, 0.12],
		"el_l": [0.60, 0.70, 0.80, 0.70, 0.30, 0.20],
		"el_r": [0.70, 0.80, 0.95, 0.80, 0.35, 0.20],
	}

func _land_pose(t: float, heavy: float) -> Dictionary:
	var k := _land_keys(heavy)
	var names: Array = k.keys()
	var keys := []
	for i in LAND_T.size():
		var row := [LAND_T[i]]
		for n in names:
			row.append(k[n][i])
		keys.append(row)
	var seg := CurveUtil.segment(keys, t)
	var v := {}
	for j in names.size():
		v[names[j]] = CurveUtil.sample(seg, j + 1)
	var p: Dictionary = REST.duplicate()
	p.hips_x = v.hips_x
	p.spine_x = v.spine_x
	p.spine_y = v.spine_y
	p.hips_roll = v.hips_roll
	p.hips_z = v.hips_z
	_gaze(p, v.look)
	for side in ["l", "r"]:
		var a: float = min(v["a_" + side], 0.0)
		var lift: float = max(v["y_" + side], 0.0)
		var g: float = v["g_" + side]
		var ankle := _pivot_ankle(g + foot_ball.x, lift, foot_ball.x, foot_ball.y, a)
		_set_leg(p, side, ankle.x + p.hips_z, ankle.y, max(v.drop, 0.0), a)
		p["sh_" + side] = v["sh_" + side]
		p["shz_" + side] = v["shz_" + side]
		p["el_" + side] = v["el_" + side]
	return p

# ---------------- Caida en el aire (guia de wacho del 23 dic: perdida de apoyo, caida libre) ----------------
# La preparacion para aterrizar (fase C) usa la misma postura PreLand del salto.
const FALL_CYCLE := 8.0      # largo del ciclo de la caida libre (s); las frecuencias no se repiten a simple vista
const FALL_START := 0.45     # perdida de apoyo (s)

func _wave(ph: float, n: float, phase: float) -> float:
	return sin(TAU * n * ph + phase)

# B. Caida libre. Movimiento secundario con retraso entre articulaciones (guia de wacho, "Movimiento
# secundario e inercia"): el torso hace pequenas correcciones de equilibrio con oscilaciones controladas
# (periodos de 0.9 a 2.7 s, sin azar) y el resto las sigue con retraso: brazos 0.10 s, pelvis 0.12 s,
# piernas 0.25 s; la cabeza compensa para seguir mirando al suelo. Los brazos ademas hacen su propia
# correccion lenta, y la asimetria de piernas (derecha adelante y doblada, izquierda atras y mas estirada)
# cambia despacio en el ciclo.
func _freefall_pose(ph: float) -> Dictionary:
	var p: Dictionary = REST.duplicate()
	# Conductores del torso, evaluados con un retraso dado (s)
	var twist := func(delay: float) -> float:
		var q := ph - delay / FALL_CYCLE
		return 0.05 * _wave(q, 3.0, 2.4) + 0.02 * _wave(q, 7.0, 1.0)
	var roll := func(delay: float) -> float:
		var q := ph - delay / FALL_CYCLE
		return 0.045 * _wave(q, 5.0, 1.3) + 0.015 * _wave(q, 3.0, 0.2)
	var pitch := func(delay: float) -> float:
		var q := ph - delay / FALL_CYCLE
		return 0.04 * _wave(q, 4.0, 0.1) + 0.015 * _wave(q, 9.0, 1.6)
	var w := func(n: float, phase: float) -> float: return _wave(ph, n, phase)
	var asym: float = 0.55 + 0.45 * _wave(ph, 1.0, 0.4)
	# Torso (conduce)
	p.spine_y = twist.call(0.0)
	p.spine_z = roll.call(0.0)
	p.spine_x = -0.05 + pitch.call(0.0)
	# Pelvis: sigue al torso 0.12 s despues, en sentido contrario y mas chica
	p.hips_twist = -0.5 * twist.call(0.12)
	p.hips_roll = -0.5 * roll.call(0.12)
	p.hips_x = -0.04 + 0.6 * pitch.call(0.12)
	# Hombros: suben un poco de forma asimetrica, siguiendo la inclinacion del torso
	p.sl_l = 0.03 + 0.5 * roll.call(0.08)
	p.sl_r = 0.04 - 0.5 * roll.call(0.08)
	# Cabeza: compensa el giro y la inclinacion del torso y mira a la zona de aterrizaje
	_gaze(p, -0.14 - 0.4 * pitch.call(0.05))
	p.head_y = -0.7 * (p.spine_y + p.hips_twist)
	p.head_z = -0.6 * (p.spine_z + p.hips_roll)
	# Piernas: siguen a la pelvis 0.25 s despues; muslos y rodillas absorben el cambio
	var lt: float = twist.call(0.25)
	var lr: float = roll.call(0.25)
	var lp: float = pitch.call(0.25)
	p.th_r = 0.30 + 0.25 * asym - 1.2 * lp - p.hips_x
	p.kn_r = -0.55 - 0.35 * asym + 1.4 * lp
	p.th_l = 0.16 - 0.24 * asym - 0.9 * lp - p.hips_x
	p.kn_l = -0.32 - 0.18 * (1.0 - asym) + 1.2 * lp
	p.thz_l = 0.20 + 1.0 * lr
	p.thz_r = 0.18 - 1.0 * lr
	p.thy_l = 1.5 * lt
	p.thy_r = -1.5 * lt
	p.ft_l = -0.30 + 2.0 * pitch.call(0.35)
	p.ft_r = -0.25 + 2.0 * roll.call(0.35)
	# Brazos: separados, codos entre ~20 y 45 grados. Reaccionan al torso 0.10 s despues (al inclinarse
	# a un lado, el brazo del otro lado sube) y hacen una correccion lenta propia; los codos la absorben.
	var ar: float = roll.call(0.10)
	var at: float = twist.call(0.10)
	p.shz_l = 0.74 + 1.6 * ar + 0.06 * w.call(2.0, 0.6)
	p.shz_r = 0.78 - 1.6 * ar + 0.06 * w.call(3.0, 2.1)
	p.sh_r = 0.15 + 2.5 * at + 0.12 * w.call(2.0, 1.0)
	p.sh_l = -0.05 - 2.5 * at + 0.12 * w.call(3.0, 2.6)
	p.el_l = 0.55 + 2.0 * ar + 0.10 * w.call(2.0, 1.8)
	p.el_r = 0.50 - 2.0 * ar + 0.10 * w.call(3.0, 0.4)
	p.wr_l = 2.0 * roll.call(0.18)
	p.wr_r = -2.0 * twist.call(0.18)
	return p

static func _mix_pose(a: Dictionary, b: Dictionary, k: float, keys: Array) -> void:
	for n in keys:
		a[n] = lerp(float(a[n]), float(b[n]), k)

# A. Perdida de apoyo (t = 0 a 1 en FALL_START s): de estar de pie a la caida libre, sin cambio instantaneo.
# El brazo derecho reacciona antes que el izquierdo, las rodillas se doblan poco a poco, los hombros van
# un poco atras, la columna se extiende un poco y la mirada busca el suelo.
func _fall_start_pose(t: float) -> Dictionary:
	var p: Dictionary = REST.duplicate()
	p.spine_x = -0.01
	p.el_l = 0.2
	p.el_r = 0.2
	p.shz_l = 0.12
	p.shz_r = 0.12
	p.th_l = 0.02
	p.th_r = 0.04
	p.kn_l = -0.10
	p.kn_r = -0.12
	_gaze(p)
	var f := _freefall_pose(t * FALL_START / FALL_CYCLE)
	_mix_pose(p, f, smoothstep(0.0, 0.55, t), ["sh_r", "shz_r", "el_r", "wr_r", "sl_r"])
	_mix_pose(p, f, smoothstep(0.2, 0.85, t), ["sh_l", "shz_l", "el_l", "wr_l", "sl_l"])
	_mix_pose(p, f, smoothstep(0.05, 0.9, t), ["th_l", "th_r", "kn_l", "kn_r", "thz_l", "thz_r", "thy_l", "thy_r", "ft_l", "ft_r"])
	_mix_pose(p, f, smoothstep(0.1, 1.0, t), ["hips_x", "hips_roll", "spine_x", "spine_y", "spine_z", "head_x", "head_y", "head_z"])
	var bump := sin(PI * t)
	p.sh_l -= 0.15 * bump      # hombros hacia atras
	p.sh_r -= 0.12 * bump
	p.spine_x += 0.05 * bump   # pequena extension de la columna, pecho abierto
	p.hips_twist = lerp(0.0, float(f.hips_twist), t) + 0.04 * bump
	return p

# ---------------- Colgado (guia del shimmy de wacho, 23 dic) ----------------
# Todas las animaciones de colgado son ciclos de HANG_CYCLE s con el mismo movimiento secundario
# (respiracion, hombros, pelvis, piernas, cabeza que explora), asi se mezclan sin perderlo.
#   ph = fase 0-1 del ciclo; sw = balanceo de piernas (-1 atras, 1 adelante);
#   lean = cuerpo desplazado de lado: +1 = hombros a la derecha de la pelvis y piernas atrasadas a la
#   izquierda (lo que pasa al moverse a la derecha). human_character.gd mezcla torso, pelvis y piernas por
#   separado y con retraso (hombros -> caja toracica -> pelvis -> piernas).
# Los brazos los pone la IK en el borde; aqui solo dan la direccion de partida.
const HANG_CYCLE := 6.0

func _hang_pose(ph: float, sw: float, lean: float) -> Dictionary:
	var p: Dictionary = REST.duplicate()
	var w := func(n: float, phase: float) -> float: return _wave(ph, n, phase)
	var breath: float = w.call(4.0, 0.0)          # respiracion (1.5 s)
	# Torso cerca de la pared y un poco hacia delante; hombros elevados y no del todo parejos
	p.spine_x = -0.06 + 0.015 * breath + sw * 0.12
	p.spine_y = 0.02 * w.call(1.0, 0.8)
	p.spine_z = 0.015 * w.call(2.0, 2.0)
	p.sl_l = 0.14 + 0.02 * breath + 0.015 * w.call(3.0, 1.0)
	p.sl_r = 0.12 + 0.02 * breath + 0.015 * w.call(2.0, 2.5)
	# Pelvis un poco separada de la pared, relajada, con una pequena inclinacion de lado
	p.hips_z = 0.03
	p.hips_x = 0.04 - sw * 0.2
	p.hips_roll = 0.03 + 0.015 * w.call(1.0, 1.7)
	p.hips_twist = 0.02 * w.call(1.0, 0.2)
	# Cabeza hacia el recorrido, mirando el borde, con pequenos movimientos de exploracion
	p.head_x = 0.3 + 0.04 * w.call(2.0, 0.6)
	p.head_y = 0.18 * w.call(1.0, 2.9)
	p.head_z = 0.03 * w.call(1.0, 0.3)
	# Piernas colgando, rodillas un poco dobladas, una mas adelantada, pies no paralelos
	p.th_l = 0.12 + sw * 0.8 + 0.03 * w.call(2.0, 1.2)
	p.th_r = 0.02 + sw * 0.65 + 0.03 * w.call(3.0, 0.4)
	p.kn_l = -0.25 - absf(sw) * 0.5 + 0.03 * w.call(2.0, 2.2)
	p.kn_r = -0.15 - absf(sw) * 0.4 + 0.03 * w.call(3.0, 1.9)
	p.thz_l = 0.04
	p.thz_r = 0.02
	p.thy_l = 0.08
	p.thy_r = -0.04
	p.ft_l = -0.45 + 0.05 * w.call(3.0, 0.1)
	p.ft_r = -0.38 + 0.05 * w.call(2.0, 1.4)
	# Brazos arriba (la IK los lleva a las manos en el borde)
	p.sh_l = PI - 0.15
	p.sh_r = PI - 0.15
	p.el_l = 0.1
	p.el_r = 0.1
	p.shz_l = HANG_SPREAD
	p.shz_r = HANG_SPREAD
	# Cuerpo desplazado de lado (signo + = moviendose a la derecha)
	if lean != 0.0:
		var k := lean
		# Torso: se inclina un poco hacia el lado, el hombro de adelante avanza y el de atras carga mas peso
		p.spine_z += -0.05 * k
		p.spine_y += 0.06 * k
		p.head_y += 0.25 * k
		p.sl_l += 0.06 * k
		p.sl_r -= 0.04 * k
		# Pelvis: atrasada y girada; cuelga de los hombros como un pendulo, asi que al inclinarse se corre
		# hacia el otro lado y los hombros quedan donde estaban
		p.hips_roll += -0.12 * k
		p.hips_lat += -0.065 * k
		p.hips_twist += 0.04 * k
		# Piernas: atrasadas hacia el otro lado, una rodilla mas doblada
		p.thz_l += 0.16 * k
		p.thz_r -= 0.16 * k
		p.kn_l += -0.12 * maxf(k, 0.0)
		p.kn_r += -0.12 * maxf(-k, 0.0)
		p.th_l += 0.05 * k
		p.th_r -= 0.05 * k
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
	var half := Basis.from_euler(Vector3(p.spine_x * 0.5, p.spine_y * 0.5, p.spine_z * 0.5))
	var abdomen := body * half
	var chest := abdomen * half
	var neck := chest * Basis.from_euler(Vector3(p.head_x * 0.4, p.head_y * 0.4, 0.0))
	var upper_l := chest * Basis.from_euler(Vector3(p.sh_l, 0.0, -p.shz_l))
	var upper_r := chest * Basis.from_euler(Vector3(p.sh_r, 0.0, p.shz_r))
	var lower_l := upper_l * Basis(Vector3.RIGHT, p.el_l)
	var lower_r := upper_r * Basis(Vector3.RIGHT, p.el_r)
	var thigh_l := body * Basis.from_euler(Vector3(p.th_l, p.thy_l, -p.thz_l))
	var thigh_r := body * Basis.from_euler(Vector3(p.th_r, -p.thy_r, p.thz_r))
	var shin_l := thigh_l * Basis(Vector3.RIGHT, p.kn_l)
	var shin_r := thigh_r * Basis(Vector3.RIGHT, p.kn_r)
	return {
		"body": body, "abdomen": abdomen, "chest": chest, "neck": neck,
		"head": neck * Basis.from_euler(Vector3(p.head_x * 0.6, p.head_y * 0.6, p.head_z)),
		"clav_l": chest * Basis(Vector3.BACK, -p.sl_l), "clav_r": chest * Basis(Vector3.BACK, p.sl_r),
		"upper_l": upper_l, "lower_l": lower_l, "hand_l": lower_l * Basis(Vector3.RIGHT, 0.1 + p.wr_l),
		"upper_r": upper_r, "lower_r": lower_r, "hand_r": lower_r * Basis(Vector3.RIGHT, 0.1 + p.wr_r),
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
			origin.z += p.hips_z
			origin.x += p.hips_lat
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
