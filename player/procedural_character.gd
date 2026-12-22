extends Node3D
# Personaje hecho de primitivas, con articulaciones (cadera, columna, cabeza, hombros, codos,
# caderas, rodillas) y animacion por codigo. Solo muestra: lee el estado del jugador y nunca
# mueve al CharacterBody3D. Durante la subida sigue el tiempo de la logica (player.climb_t).
# Las manos se apoyan en el borde con cinematica inversa (IK) de dos huesos.

const CurveUtil = preload("res://player/curve_util.gd")

# --- Esqueleto ---
const HIPS_Y := 0.95
const UPPER_ARM := 0.29
const FOREARM := 0.30

var player: CharacterBody3D
var hang_down := 2.1        # de las manos a los pies colgado
var hips: Node3D
var spine: Node3D
var head: Node3D
var sh_l: Node3D
var sh_r: Node3D
var el_l: Node3D
var el_r: Node3D
var hip_l: Node3D
var hip_r: Node3D
var kn_l: Node3D
var kn_r: Node3D
var pose := {}
var walk_phase := 0.0
var idle_t := 0.0
var land_amount := 0.0

# Postura base: cada valor es un angulo (radianes) o un desplazamiento
const REST := {
	"hips_y": 0.0, "hips_x": 0.0, "spine_x": 0.0, "spine_y": 0.0, "head_x": 0.0, "roll": 0.0,
	"sh_l": 0.05, "sh_r": 0.05, "shz_l": 0.1, "shz_r": 0.1, "el_l": 0.25, "el_r": 0.25,
	"th_l": 0.0, "th_r": 0.0, "kn_l": -0.05, "kn_r": -0.05,
}
const KEYS := ["hips_y", "hips_x", "spine_x", "spine_y", "head_x", "roll",
	"sh_l", "sh_r", "shz_l", "shz_r", "el_l", "el_r", "th_l", "th_r", "kn_l", "kn_r"]

# Posturas de la subida, con los mismos tiempos que el camino de states/climb.gd
const CLIMB_POSES := [
	[0.00, {"spine_x": 0.08, "head_x": 0.3, "th_l": 0.15, "th_r": 0.05, "kn_l": -0.25, "kn_r": -0.15}],
	# Se prepara: sube las rodillas y apoya los pies en la pared
	[0.13, {"spine_x": 0.12, "hips_x": 0.15, "head_x": 0.35, "th_l": 0.75, "th_r": 0.55, "kn_l": -1.3, "kn_r": -1.0}],
	# Jala con los brazos hasta tener el pecho a la altura del borde
	[0.40, {"spine_x": -0.2, "hips_x": -0.05, "head_x": 0.1, "th_l": 0.35, "th_r": 0.05, "kn_l": -0.9, "kn_r": -0.35}],
	# Pasa el torso por encima del borde y empuja hacia abajo con las manos
	[0.56, {"spine_x": -0.75, "hips_x": -0.2, "head_x": 0.35, "th_l": 0.15, "th_r": 1.15, "kn_l": -0.3, "kn_r": -1.6, "sh_l": 0.9, "sh_r": 0.9, "el_l": 0.1, "el_r": 0.1}],
	# Sube la rodilla derecha al borde
	[0.72, {"spine_x": -0.8, "hips_x": -0.3, "head_x": 0.4, "th_l": -0.1, "th_r": 1.9, "kn_l": -0.6, "kn_r": -2.3, "sh_l": 0.8, "sh_r": 0.7, "el_l": 0.2, "el_r": 0.2}],
	# Apoya los dos pies arriba, agachado
	[0.87, {"hips_y": -0.42, "spine_x": -0.5, "hips_x": -0.05, "head_x": 0.2, "th_l": 1.25, "th_r": 1.45, "kn_l": -2.1, "kn_r": -2.3, "sh_l": 0.5, "sh_r": 0.4, "el_l": 0.5, "el_r": 0.5}],
	# Se pone de pie
	[1.00, {}],
]

func setup(p: CharacterBody3D):
	player = p
	_build_character()
	pose = REST.duplicate()
	p.movement.landed.connect(func(amount): land_amount = amount)
	p.movement.jumped.connect(func(): land_amount = 0.0)

func update_visual(d: float):
	if player.anim_mode == "climb":
		_climb_pose(player.climb_t)
	else:
		_animate(d)

func _climb_pose(t: float):
	var seg := CurveUtil.segment(CLIMB_POSES, t)
	for key_name in KEYS:
		var v := []
		for i in 4:
			v.append(seg[i][1].get(key_name, REST[key_name]))
		pose[key_name] = CurveUtil.hermite(v[0], v[1], v[2], v[3], seg[0][0], seg[1][0], seg[2][0], seg[3][0], seg[4])
	rotation = Vector3(0, player.facing, pose.roll)
	_apply_pose(pose)
	# Las manos se quedan apoyadas en el borde mientras el cuerpo sube, luego lo sueltan
	var w: float = 1.0 - smoothstep(0.6, 0.74, t)
	if w > 0.0:
		_hands_ik(w, 0.0)

# IK de dos huesos: coloca cada mano sobre el borde doblando el codo
func _hands_ik(w: float, lift: float):
	var edge: Vector3 = player.edge
	var wall_n: Vector3 = player.wall_n
	var right := (-wall_n).cross(Vector3.UP)
	var reach_l := -0.22
	var reach_r := 0.22
	var up_l := 0.04
	var up_r := 0.04
	if player.shimmy_dir != 0.0:
		# Mano sobre mano: una se adelanta mientras la otra sigue apoyada
		var s := sin(player.shimmy_phase)
		var sd: float = player.shimmy_dir
		reach_l += 0.1 * sd * max(s, 0.0) - 0.05 * sd
		reach_r += 0.1 * sd * max(-s, 0.0) - 0.05 * sd
		up_l += 0.07 * max(s, 0.0)
		up_r += 0.07 * max(-s, 0.0)
	var base := edge - wall_n * 0.06
	_arm_ik(sh_l, true, base + right * reach_l + Vector3.UP * (up_l + lift), w)
	_arm_ik(sh_r, false, base + right * reach_r + Vector3.UP * (up_r + lift), w)

func _arm_ik(shoulder: Node3D, left: bool, target: Vector3, w: float):
	var local: Vector3 = spine.global_transform.affine_inverse() * target
	var v := local - shoulder.position
	var dist: float = clamp(v.length(), 0.05, UPPER_ARM + FOREARM - 0.001)
	var a_t := atan2(-v.z, -v.y)
	var cos_a: float = (UPPER_ARM * UPPER_ARM + dist * dist - FOREARM * FOREARM) / (2.0 * UPPER_ARM * dist)
	var alpha := acos(clamp(cos_a, -1.0, 1.0))
	var cos_e: float = (UPPER_ARM * UPPER_ARM + FOREARM * FOREARM - dist * dist) / (2.0 * UPPER_ARM * FOREARM)
	var bend := PI - acos(clamp(cos_e, -1.0, 1.0))
	var side := asin(clamp(v.x / max(v.length(), 0.001), -1.0, 1.0))
	var sk := "_l" if left else "_r"
	pose["sh" + sk] = lerp(float(pose["sh" + sk]), a_t - alpha, w)
	pose["el" + sk] = lerp(float(pose["el" + sk]), bend, w)
	pose["shz" + sk] = lerp(float(pose["shz" + sk]), -side if left else side, w)
	_apply_arms()

# ---------------- Personaje ----------------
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
	c.height = max(h, r * 2.0)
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

func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.position = pos
	parent.add_child(j)
	return j

# Personaje articulado (cadera, columna, cabeza, hombros, codos, caderas, rodillas); mira hacia -Z
func _build_character():
	var skin := _mat(Color(0.87, 0.68, 0.53))
	var shirt := _mat(Color(0.85, 0.35, 0.12))
	var pants := _mat(Color(0.15, 0.2, 0.32))
	var shoes := _mat(Color(0.12, 0.12, 0.12))
	var hair := _mat(Color(0.18, 0.11, 0.07))
	var dark := _mat(Color(0.05, 0.05, 0.05), 0.3)
	var bag := _mat(Color(0.25, 0.32, 0.2))
	hips = _joint(self, Vector3(0, HIPS_Y, 0))
	_part(hips, _boxm(Vector3(0.34, 0.18, 0.22)), Vector3.ZERO, pants)
	spine = _joint(hips, Vector3(0, 0.07, 0))
	_part(spine, _boxm(Vector3(0.42, 0.5, 0.24)), Vector3(0, 0.27, 0), shirt)
	_part(spine, _boxm(Vector3(0.3, 0.36, 0.14)), Vector3(0, 0.28, 0.18), bag)
	_part(spine, _capsule(0.06, 0.16), Vector3(0, 0.58, 0), skin)
	head = _joint(spine, Vector3(0, 0.64, 0))
	_part(head, _sphere(0.15), Vector3(0, 0.14, 0), skin)
	var cap := SphereMesh.new()
	cap.radius = 0.16
	cap.height = 0.16
	cap.is_hemisphere = true
	_part(head, cap, Vector3(0, 0.2, 0.02), hair)
	_part(head, _sphere(0.022), Vector3(-0.055, 0.13, -0.135), dark)
	_part(head, _sphere(0.022), Vector3(0.055, 0.13, -0.135), dark)
	# Brazos: hombro -> codo -> mano
	sh_l = _joint(spine, Vector3(-0.27, 0.5, 0))
	sh_r = _joint(spine, Vector3(0.27, 0.5, 0))
	for sh in [sh_l, sh_r]:
		_part(sh, _capsule(0.06, UPPER_ARM + 0.06), Vector3(0, -UPPER_ARM / 2.0, 0), shirt)
		var el := _joint(sh, Vector3(0, -UPPER_ARM, 0))
		_part(el, _capsule(0.05, 0.3), Vector3(0, -0.13, 0), skin)
		_part(el, _sphere(0.06), Vector3(0, -FOREARM, 0), skin)
		if sh == sh_l:
			el_l = el
		else:
			el_r = el
	# Piernas: cadera -> rodilla -> pie
	hip_l = _joint(hips, Vector3(-0.1, -0.03, 0))
	hip_r = _joint(hips, Vector3(0.1, -0.03, 0))
	for hp in [hip_l, hip_r]:
		_part(hp, _capsule(0.085, 0.5), Vector3(0, -0.225, 0), pants)
		var kn := _joint(hp, Vector3(0, -0.45, 0))
		_part(kn, _capsule(0.07, 0.46), Vector3(0, -0.215, 0), pants)
		_part(kn, _boxm(Vector3(0.13, 0.09, 0.26)), Vector3(0, -0.45, -0.05), shoes)
		if hp == hip_l:
			kn_l = kn
		else:
			kn_r = kn

func _apply_pose(p: Dictionary):
	hips.position.y = HIPS_Y + p.hips_y
	hips.rotation.x = p.hips_x
	spine.rotation = Vector3(p.spine_x, p.spine_y, 0)
	head.rotation.x = p.head_x
	hip_l.rotation.x = p.th_l
	hip_r.rotation.x = p.th_r
	kn_l.rotation.x = p.kn_l
	kn_r.rotation.x = p.kn_r
	_apply_arms()

func _apply_arms():
	sh_l.rotation = Vector3(pose.sh_l, 0, -pose.shz_l)
	sh_r.rotation = Vector3(pose.sh_r, 0, pose.shz_r)
	el_l.rotation.x = pose.el_l
	el_r.rotation.x = pose.el_r

# Animacion por codigo: calcula la postura objetivo segun el estado y se mezcla suave hacia ella
func _animate(d: float):
	var mode: String = player.anim_mode
	var mv = player.movement
	var t := REST.duplicate()
	var rate := 12.0
	land_amount = move_toward(land_amount, 0.0, 3.0 * d)
	if mode == "ground":
		var speed: float = mv.speed
		var frac: float = clamp(speed / mv.SPRINT, 0.0, 1.0)
		if speed > 0.15:
			idle_t = 0.0
			var cycle: float = lerp(1.35, 2.9, frac)
			walk_phase += speed / cycle * TAU * d
			var s := sin(walk_phase)
			var c := cos(walk_phase)
			var amp: float = lerp(0.35, 0.85, frac)
			var kb: float = lerp(0.5, 1.7, frac)
			t.th_l = s * amp
			t.th_r = -s * amp
			t.kn_l = -(0.1 + kb * max(c, 0.0))
			t.kn_r = -(0.1 + kb * max(-c, 0.0))
			t.sh_l = -s * amp * 0.85
			t.sh_r = s * amp * 0.85
			t.el_l = lerp(0.35, 1.5, frac) + max(-s, 0.0) * 0.3
			t.el_r = lerp(0.35, 1.5, frac) + max(s, 0.0) * 0.3
			t.spine_x = -0.05 - 0.2 * frac
			t.spine_y = s * 0.15 * frac
			t.hips_y = -0.02 - 0.06 * frac * absf(c)
			t.head_x = 0.05 + 0.1 * frac
			rate = 16.0
		else:
			walk_phase = 0.0
			idle_t += d
			# Respiracion
			t.spine_x = 0.02 * sin(idle_t * 1.7)
			t.sh_l = 0.05 + 0.02 * sin(idle_t * 1.7)
			t.sh_r = t.sh_l
			rate = 8.0
		if mv.pivot_t > 0.0:
			t.spine_x -= 0.25
			t.hips_y -= 0.1
		t.roll = mv.lean
		# Aterrizaje: flexiona rodillas y se agacha segun la caida
		var la := land_amount
		t.hips_y -= 0.38 * la
		t.th_l += 0.7 * la
		t.th_r += 0.5 * la
		t.kn_l -= 1.3 * la
		t.kn_r -= 1.1 * la
		t.spine_x -= 0.35 * la
		t.sh_l += 0.6 * la
		t.sh_r += 0.6 * la
	elif mode == "air":
		var up: float = clamp(player.velocity.y / mv.JUMP, -1.0, 1.0)
		var rise: float = max(up, 0.0)
		var fall: float = max(-up, 0.0)
		var long_jump: float = clamp((mv.air_speed - 3.0) / 4.0, 0.0, 1.0)
		t.th_l = 0.8 * rise + 0.35 * fall + 0.3 * long_jump
		t.kn_l = -1.3 * rise - 0.5 * fall
		t.th_r = -0.3 * rise - 0.1 * fall - 0.4 * long_jump
		t.kn_r = -0.6 * rise - 0.3 * fall
		t.sh_l = 1.4 * rise + 0.9 * fall
		t.sh_r = 1.0 * rise + 0.9 * fall
		t.shz_l = 0.2 + 0.7 * fall
		t.shz_r = 0.2 + 0.7 * fall
		t.el_l = 0.6
		t.el_r = 0.6
		t.spine_x = -0.1 * rise + 0.05 * fall
		t.head_x = 0.1
		rate = 9.0
	else:
		# Colgado: piernas que se balancean y se mecen al moverse de lado
		var sw: float = player.swing
		var sp: float = sin(player.shimmy_phase) if player.shimmy_dir != 0.0 else 0.0
		t.spine_x = 0.08 + sw * 0.15
		t.hips_x = -sw * 0.2
		t.head_x = 0.3
		t.th_l = 0.15 + sw * 0.9 + 0.12 * sp
		t.th_r = 0.05 + sw * 0.75 - 0.12 * sp
		t.kn_l = -0.25 - absf(sw) * 0.5
		t.kn_r = -0.15 - absf(sw) * 0.4
		t.roll = 0.05 * sp
		t.sh_l = PI - 0.2
		t.sh_r = PI - 0.2
		t.el_l = 0.0
		t.el_r = 0.0
		rate = 18.0
	var k: float = clamp(rate * d, 0.0, 1.0)
	for key_name in KEYS:
		pose[key_name] = lerp(float(pose[key_name]), float(t[key_name]), k)
	rotation = Vector3(0, player.facing, pose.roll)
	_apply_pose(pose)
	if mode == "hang":
		_hands_ik(player.grab_k, 0.0)
