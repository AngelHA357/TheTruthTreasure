extends CharacterBody3D
# Controles: WASD moverse, Shift correr, Espacio saltar o trepar, S o Ctrl soltarse,
# A/D moverse de lado colgado, mouse para la camara, Esc soltar el mouse.
#
# Movimiento con inercia, al estilo de las aventuras en tercera persona:
# el personaje acelera, frena y gira en arco en vez de cambiar de velocidad al instante.
# Los bordes son una maquina de estados: aire -> agarre -> colgado -> subida animada.
# La subida mueve el cuerpo por una curva con tiempos (sin teletransporte) y las manos
# se quedan apoyadas en el borde con cinematica inversa (IK) mientras el cuerpo sube.

enum { GROUND, AIR, GRAB, HANG, CLIMB }

# --- Locomocion ---
const JOG := 4.6            # trote normal
const SPRINT := 7.4         # con Shift
const ACCEL := 9.0          # m/s^2 al arrancar
const DECEL := 14.0         # m/s^2 al frenar
const TURN_SLOW := 11.0     # rad/s de giro parado o lento
const TURN_FAST := 5.0      # rad/s de giro a toda velocidad (giros en arco)
const AIR_ACCEL := 3.0      # control en el aire, poco como en los juegos de referencia
# --- Salto ---
const JUMP := 5.8
const GRAV_UP := 15.0
const GRAV_DOWN := 21.0     # cae mas rapido de lo que sube: se siente con peso
const MAX_FALL := 30.0
const COYOTE := 0.12        # aun puede saltar un instante despues de salirse de una orilla
const BUFFER := 0.15        # recuerda el Espacio si lo presionas justo antes de tocar el suelo
# --- Bordes ---
const HANG_DOWN := 2.1      # de las manos a los pies colgado
const HANG_OUT := 0.27      # distancia del cuerpo a la pared colgado
const SHIMMY := 1.2
const GRAB_TIME := 0.22
const CLIMB_TIME := 1.35
# --- Esqueleto ---
const HIPS_Y := 0.95
const UPPER_ARM := 0.29
const FOREARM := 0.30

var state := GROUND
var yaw := 0.0
var pitch := -0.3
var facing := 0.0
var speed := 0.0
var coyote := 0.0
var buffer := 0.0
var jump_was := false
var drop_timer := 0.0
var air_speed := 0.0
var fall_speed := 0.0
var heavy_land := 0.0
var land_amount := 0.0
var lean := 0.0
var pivot_t := 0.0
var turn_rate := 0.0

# Borde agarrado
var edge := Vector3.ZERO           # punto del borde frente al personaje (arriba de la pared)
var wall_n := Vector3.BACK         # normal de la pared, apunta hacia el personaje
var can_climb := false
var state_t := 0.0
var grab_from := Vector3.ZERO
var grab_facing := 0.0
var swing := 0.0
var swing_v := 0.0
var shimmy_phase := 0.0
var shimmy_dir := 0.0

var cam_pivot: Node3D
var model: Node3D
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
var clear_shape: CapsuleShape3D
var pose := {}
var walk_phase := 0.0
var idle_t := 0.0

# Postura base: cada valor es un angulo (radianes) o un desplazamiento
const REST := {
	"hips_y": 0.0, "hips_x": 0.0, "spine_x": 0.0, "spine_y": 0.0, "head_x": 0.0, "roll": 0.0,
	"sh_l": 0.05, "sh_r": 0.05, "shz_l": 0.1, "shz_r": 0.1, "el_l": 0.25, "el_r": 0.25,
	"th_l": 0.0, "th_r": 0.0, "kn_l": -0.05, "kn_r": -0.05,
}
const KEYS := ["hips_y", "hips_x", "spine_x", "spine_y", "head_x", "roll",
	"sh_l", "sh_r", "shz_l", "shz_r", "el_l", "el_r", "th_l", "th_r", "kn_l", "kn_r"]

# Subida del borde: [tiempo 0-1, adelante desde el borde, altura desde el borde, cambios de postura]
var CLIMB_KEYS := [
	[0.00, -HANG_OUT, -HANG_DOWN, {"spine_x": 0.08, "head_x": 0.3, "th_l": 0.15, "th_r": 0.05, "kn_l": -0.25, "kn_r": -0.15}],
	# Se prepara: sube las rodillas y apoya los pies en la pared
	[0.13, -HANG_OUT - 0.03, -HANG_DOWN - 0.07, {"spine_x": 0.12, "hips_x": 0.15, "head_x": 0.35, "th_l": 0.75, "th_r": 0.55, "kn_l": -1.3, "kn_r": -1.0}],
	# Jala con los brazos hasta tener el pecho a la altura del borde
	[0.40, -HANG_OUT + 0.02, -1.38, {"spine_x": -0.2, "hips_x": -0.05, "head_x": 0.1, "th_l": 0.35, "th_r": 0.05, "kn_l": -0.9, "kn_r": -0.35}],
	# Pasa el torso por encima del borde y empuja hacia abajo con las manos
	[0.56, -0.12, -0.92, {"spine_x": -0.75, "hips_x": -0.2, "head_x": 0.35, "th_l": 0.15, "th_r": 1.15, "kn_l": -0.3, "kn_r": -1.6, "sh_l": 0.9, "sh_r": 0.9, "el_l": 0.1, "el_r": 0.1}],
	# Sube la rodilla derecha al borde
	[0.72, 0.04, -0.6, {"spine_x": -0.8, "hips_x": -0.3, "head_x": 0.4, "th_l": -0.1, "th_r": 1.9, "kn_l": -0.6, "kn_r": -2.3, "sh_l": 0.8, "sh_r": 0.7, "el_l": 0.2, "el_r": 0.2}],
	# Apoya los dos pies arriba, agachado
	[0.87, 0.32, -0.02, {"hips_y": -0.42, "spine_x": -0.5, "hips_x": -0.05, "head_x": 0.2, "th_l": 1.25, "th_r": 1.45, "kn_l": -2.1, "kn_r": -2.3, "sh_l": 0.5, "sh_r": 0.4, "el_l": 0.5, "el_r": 0.5}],
	# Se pone de pie
	[1.00, 0.45, 0.0, {}],
]

func _ready():
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	clear_shape = CapsuleShape3D.new()
	clear_shape.radius = 0.3
	clear_shape.height = 1.7
	model = Node3D.new()
	add_child(model)
	_build_character()
	pose = REST.duplicate()
	# Camara con algo de retraso: sigue suave al personaje, tambien durante la trepada
	cam_pivot = Node3D.new()
	cam_pivot.top_level = true
	add_child(cam_pivot)
	cam_pivot.global_position = global_position + Vector3(0, 1.5, 0)
	var arm := SpringArm3D.new()
	arm.spring_length = 4.0
	arm.add_excluded_object(get_rid())
	cam_pivot.add_child(arm)
	arm.add_child(Camera3D.new())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e):
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.004
		pitch = clamp(pitch - e.relative.y * 0.004, -1.2, 0.5)
	elif e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_SPACE:
		# Un toque muy rapido de Espacio tambien cuenta, aunque dure menos de un cuadro
		buffer = BUFFER
	elif e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)

func _fwd(a: float = facing) -> Vector3:
	return Vector3(-sin(a), 0, -cos(a))

func _input_dir() -> Vector3:
	var v := Vector3(float(key(KEY_D)) - float(key(KEY_A)), 0, float(key(KEY_S)) - float(key(KEY_W)))
	if v.length() > 1.0:
		v = v.normalized()
	return v.rotated(Vector3.UP, yaw)

func _physics_process(d: float):
	var jp := key(KEY_SPACE)
	if jp and not jump_was:
		buffer = BUFFER
	else:
		buffer -= d
	jump_was = jp
	drop_timer -= d
	state_t += d
	match state:
		GROUND, AIR:
			_locomotion(d)
		GRAB:
			_grab(d)
		HANG:
			_hang(d)
		CLIMB:
			_climb(d)
	model.rotation = Vector3(0, facing, pose.roll)
	_update_camera(d)

func _update_camera(d: float):
	var target := global_position + Vector3(0, 1.5, 0)
	var p := cam_pivot.global_position
	var kh: float = clamp(12.0 * d, 0.0, 1.0)
	var kv: float = clamp(7.0 * d, 0.0, 1.0)
	cam_pivot.global_position = Vector3(lerp(p.x, target.x, kh), lerp(p.y, target.y, kv), lerp(p.z, target.z, kh))
	cam_pivot.rotation = Vector3(pitch, yaw, 0)

# ---------------- Caminar, correr y saltar ----------------
func _locomotion(d: float):
	var dir := _input_dir()
	var on_floor := is_on_floor()
	if on_floor:
		if state == AIR:
			_land()
		state = GROUND
		coyote = COYOTE
	else:
		if state == GROUND:
			air_speed = speed
		state = AIR
		coyote -= d
	heavy_land -= d
	pivot_t -= d
	turn_rate = 0.0

	if state == GROUND:
		var want := 0.0
		if dir.length() > 0.1:
			want = (SPRINT if key(KEY_SHIFT) else JOG) * dir.length()
			var target_yaw := atan2(-dir.x, -dir.z)
			var diff := wrapf(target_yaw - facing, -PI, PI)
			# Giro brusco a toda carrera: frena y pivota sobre un pie
			if absf(diff) > 2.4 and speed > 3.5 and pivot_t <= 0.0:
				pivot_t = 0.22
				speed *= 0.35
			var frac: float = clamp(speed / SPRINT, 0.0, 1.0)
			var rate: float = lerp(TURN_SLOW, TURN_FAST, frac)
			if pivot_t > 0.0:
				rate = 18.0
			var step: float = clamp(diff, -rate * d, rate * d)
			facing = wrapf(facing + step, -PI, PI)
			turn_rate = step / d
			# Mientras no apunta hacia donde quieres ir, acelera menos
			want *= lerp(0.25, 1.0, clamp(cos(diff), 0.0, 1.0))
		if heavy_land > 0.0:
			want *= 0.3
		speed = move_toward(speed, want, (ACCEL if want > speed else DECEL) * d)
		var f := _fwd()
		velocity = Vector3(f.x * speed, 0.0, f.z * speed)
		if buffer > 0.0:
			_jump()
	else:
		if buffer > 0.0 and coyote > 0.0:
			_jump()
		velocity.y -= (GRAV_UP if velocity.y > 0.0 else GRAV_DOWN) * d
		velocity.y = max(velocity.y, -MAX_FALL)
		var h := Vector2(velocity.x, velocity.z)
		if dir.length() > 0.1:
			var cap: float = max(air_speed, 2.5)
			h = h.move_toward(Vector2(dir.x, dir.z) * cap, AIR_ACCEL * d)
		velocity.x = h.x
		velocity.z = h.y
		if h.length() > 0.5:
			var ty := atan2(-h.x, -h.y)
			facing = wrapf(facing + clamp(wrapf(ty - facing, -PI, PI), -4.0 * d, 4.0 * d), -PI, PI)
		fall_speed = max(fall_speed, -velocity.y)

	move_and_slide()
	if state == GROUND:
		# Si choca con algo, la velocidad guardada baja a la real
		speed = min(speed, Vector2(velocity.x, velocity.z).length() + 0.05)
	lean = lerp(lean, clamp(-turn_rate * clamp(speed / SPRINT, 0.0, 1.0) * 0.05, -0.25, 0.25), clamp(8.0 * d, 0.0, 1.0))
	if state == AIR and drop_timer <= 0.0 and velocity.y < 3.0:
		var info := _probe_ledge(global_position, _fwd())
		if not info.is_empty():
			_start_grab(info)
			return
	_animate(d)

func _jump():
	buffer = 0.0
	coyote = 0.0
	state = AIR
	air_speed = speed
	fall_speed = 0.0
	velocity.y = JUMP
	land_amount = 0.0

func _land():
	# Aterrizaje con peso: mas fuerte cuanto mas rapido caia
	land_amount = clamp((fall_speed - 2.0) / 10.0, 0.0, 1.0)
	if fall_speed > 10.0:
		heavy_land = 0.35
	speed = min(speed, Vector2(velocity.x, velocity.z).length())
	fall_speed = 0.0

# ---------------- Bordes ----------------
func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

# Busca un borde al alcance de las manos frente al personaje
func _probe_ledge(origin: Vector3, fwd: Vector3) -> Dictionary:
	var from := origin + fwd * 0.65 + Vector3.UP * 2.5
	var to := origin + fwd * 0.65 + Vector3.UP * 1.45
	var top := _ray(from, to)
	if top.is_empty() or top.normal.y < 0.7:
		return {}
	var h: float = top.position.y
	var a := Vector3(origin.x, h - 0.06, origin.z)
	var wall := _ray(a - fwd * 0.1, a + fwd * 0.9)
	if wall.is_empty() or absf(wall.normal.y) > 0.3:
		return {}
	var n: Vector3 = wall.normal
	n.y = 0.0
	n = n.normalized()
	var e: Vector3 = wall.position
	e.y = h
	# Que no haya techo encima del borde
	if not _ray(e - n * 0.15 + Vector3.UP * 0.05, e - n * 0.15 + Vector3.UP * 0.6).is_empty():
		return {}
	# Borde demasiado bajo para colgarse
	if not _ray(e + n * 0.35 - Vector3.UP * 0.2, e + n * 0.35 - Vector3.UP * HANG_DOWN).is_empty():
		return {}
	return {"edge": e, "n": n}

# Revisa el borde en un punto cercano mientras estas colgado
func _probe_hang(p: Vector3) -> Dictionary:
	var top := _ray(p - wall_n * 0.15 + Vector3.UP * 0.35, p - wall_n * 0.15 - Vector3.UP * 0.35)
	if top.is_empty() or top.normal.y < 0.7:
		return {}
	var h: float = top.position.y
	var a := Vector3(p.x, h - 0.06, p.z)
	var wall := _ray(a + wall_n * 0.6, a - wall_n * 0.6)
	if wall.is_empty() or absf(wall.normal.y) > 0.3:
		return {}
	var n: Vector3 = wall.normal
	n.y = 0.0
	var e: Vector3 = wall.position
	e.y = h
	return {"edge": e, "n": n.normalized()}

func _space_on_top(e: Vector3, n: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = clear_shape
	q.transform = Transform3D(Basis(), e - n * 0.5 + Vector3.UP * 0.95)
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func _hang_pos() -> Vector3:
	return edge + wall_n * HANG_OUT - Vector3.UP * HANG_DOWN

func _start_grab(info: Dictionary):
	edge = info.edge
	wall_n = info.n
	can_climb = _space_on_top(edge, wall_n)
	# El impulso con el que llegas hace que las piernas se balanceen al agarrarte
	swing_v = clamp(Vector3(velocity.x, 0, velocity.z).dot(-wall_n) * 1.2 - velocity.y * 0.3, -4.0, 6.0)
	swing = 0.0
	velocity = Vector3.ZERO
	grab_from = global_position
	grab_facing = facing
	state = GRAB
	state_t = 0.0
	speed = 0.0

func _grab(d: float):
	var t: float = clamp(state_t / GRAB_TIME, 0.0, 1.0)
	var k := 1.0 - pow(1.0 - t, 3.0)
	global_position = grab_from.lerp(_hang_pos(), k)
	facing = lerp_angle(grab_facing, atan2(wall_n.x, wall_n.z), k)
	_swing_step(d)
	_animate(d, k)
	if t >= 1.0:
		state = HANG
		state_t = 0.0

func _swing_step(d: float):
	swing_v += (-45.0 * swing - 3.5 * swing_v) * d
	swing += swing_v * d

func _hang(d: float):
	_swing_step(d)
	shimmy_dir = 0.0
	if buffer > 0.0 and can_climb:
		buffer = 0.0
		state = CLIMB
		state_t = 0.0
		_climb(0.0)
		return
	if key(KEY_S) or key(KEY_CTRL):
		state = AIR
		global_position = edge + wall_n * 0.45 - Vector3.UP * HANG_DOWN
		velocity = Vector3.ZERO
		air_speed = 0.0
		fall_speed = 0.0
		drop_timer = 0.45
		_animate(d)
		return
	var side := float(key(KEY_D)) - float(key(KEY_A))
	if side != 0.0:
		var right := (-wall_n).cross(Vector3.UP)
		var step := right * side * SHIMMY * d
		var here := _probe_hang(edge + step)
		var ahead := _probe_hang(edge + step + right * side * 0.35)
		if not here.is_empty() and not ahead.is_empty():
			edge = here.edge
			wall_n = wall_n.slerp(here.n, clamp(10.0 * d, 0.0, 1.0)).normalized()
			shimmy_dir = side
			shimmy_phase += SHIMMY * d * 6.0
			can_climb = _space_on_top(edge, wall_n)
	facing = lerp_angle(facing, atan2(wall_n.x, wall_n.z), clamp(10.0 * d, 0.0, 1.0))
	global_position = _hang_pos()
	_animate(d)

func _climb(_d: float):
	var t: float = clamp(state_t / CLIMB_TIME, 0.0, 1.0)
	var s := _sample_climb(t)
	var fwd := -wall_n
	global_position = edge + fwd * s.f + Vector3.UP * s.u
	pose = s.pose
	model.rotation = Vector3(0, facing, 0)
	_apply_pose(pose)
	# Las manos se quedan apoyadas en el borde mientras el cuerpo sube, luego lo sueltan
	var w: float = 1.0 - smoothstep(0.6, 0.74, t)
	if w > 0.0:
		_hands_ik(w, 0.0)
	if t >= 1.0:
		state = GROUND
		velocity = Vector3.ZERO
		speed = 0.0
		fall_speed = 0.0
		drop_timer = 0.3

# Interpolacion suave (Catmull-Rom) entre las poses clave de la subida
func _sample_climb(t: float) -> Dictionary:
	var n := CLIMB_KEYS.size()
	var i := 0
	while i < n - 2 and t > CLIMB_KEYS[i + 1][0]:
		i += 1
	var k0 = CLIMB_KEYS[max(i - 1, 0)]
	var k1 = CLIMB_KEYS[i]
	var k2 = CLIMB_KEYS[i + 1]
	var k3 = CLIMB_KEYS[min(i + 2, n - 1)]
	var u: float = clamp((t - k1[0]) / (k2[0] - k1[0]), 0.0, 1.0)
	var out := {"f": _cr(k0, k1, k2, k3, 1, u), "u": _cr(k0, k1, k2, k3, 2, u), "pose": {}}
	for key_name in KEYS:
		var v := [_kv(k0, key_name), _kv(k1, key_name), _kv(k2, key_name), _kv(k3, key_name)]
		out.pose[key_name] = _hermite(v[0], v[1], v[2], v[3], k0[0], k1[0], k2[0], k3[0], u)
	return out

func _kv(k: Array, name: String) -> float:
	var p: Dictionary = k[3]
	return p.get(name, REST[name])

func _cr(k0: Array, k1: Array, k2: Array, k3: Array, idx: int, u: float) -> float:
	return _hermite(k0[idx], k1[idx], k2[idx], k3[idx], k0[0], k1[0], k2[0], k3[0], u)

func _hermite(p0: float, p1: float, p2: float, p3: float, t0: float, t1: float, t2: float, t3: float, u: float) -> float:
	var dt := t2 - t1
	var m1: float = (p2 - p0) / maxf(t2 - t0, 0.0001) * dt
	var m2: float = (p3 - p1) / maxf(t3 - t1, 0.0001) * dt
	var u2 := u * u
	var u3 := u2 * u
	return (2 * u3 - 3 * u2 + 1) * p1 + (u3 - 2 * u2 + u) * m1 + (-2 * u3 + 3 * u2) * p2 + (u3 - u2) * m2

# IK de dos huesos: coloca cada mano sobre el borde doblando el codo
func _hands_ik(w: float, lift: float):
	var right := (-wall_n).cross(Vector3.UP)
	var reach_l := -0.22
	var reach_r := 0.22
	var up_l := 0.04
	var up_r := 0.04
	if shimmy_dir != 0.0:
		# Mano sobre mano: una se adelanta mientras la otra sigue apoyada
		var s := sin(shimmy_phase)
		reach_l += 0.1 * shimmy_dir * max(s, 0.0) - 0.05 * shimmy_dir
		reach_r += 0.1 * shimmy_dir * max(-s, 0.0) - 0.05 * shimmy_dir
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
	hips = _joint(model, Vector3(0, HIPS_Y, 0))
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
func _animate(d: float, grab_k: float = 1.0):
	var t := REST.duplicate()
	var rate := 12.0
	land_amount = move_toward(land_amount, 0.0, 3.0 * d)
	if state == GROUND:
		var frac: float = clamp(speed / SPRINT, 0.0, 1.0)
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
		if pivot_t > 0.0:
			t.spine_x -= 0.25
			t.hips_y -= 0.1
		t.roll = lean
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
	elif state == AIR:
		var up: float = clamp(velocity.y / JUMP, -1.0, 1.0)
		var rise: float = max(up, 0.0)
		var fall: float = max(-up, 0.0)
		var long_jump: float = clamp((air_speed - 3.0) / 4.0, 0.0, 1.0)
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
		var sw := swing
		var sp := sin(shimmy_phase) if shimmy_dir != 0.0 else 0.0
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
	model.rotation = Vector3(0, facing, pose.roll)
	_apply_pose(pose)
	if state == GRAB or state == HANG:
		_hands_ik(grab_k if state == GRAB else 1.0, 0.0)
