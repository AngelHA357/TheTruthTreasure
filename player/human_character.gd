extends Node3D
# Persona con esqueleto (modelo humano CC0) animada por un AnimationTree.
# Solo muestra: lee el estado del jugador y le pasa parametros al arbol; nunca mueve al cuerpo.
#   Locomotion: Idle / Walk / Run mezclados por rapidez (+ aterrizaje y preparacion del salto)
#   Air:        salto: despegue, vuelo y preparacion para aterrizar
#   Fall:       caida: perdida de apoyo, caida libre con correcciones y preparacion para aterrizar
#   Hang:       colgado: reposo con movimiento sutil, balanceo y cuerpo de lado por partes con retraso
#   Climb:      subida del borde; el tiempo lo pone la logica (player.climb_t), no el reloj
# La escena y las animaciones las genera tools/build_character.gd.

const CLIMB_LENGTH := 1.35
const WRIST_BELOW_EDGE := 0.06   # la muneca queda un poco abajo del borde y los dedos pasan por encima
const TAKEOFF_TIME := 0.16      # despegue (fase B); igual que en tools/build_character.gd
const WALK_POINT := 1.3   # posiciones de Walk y Run en el BlendSpace (las rapidez de juego)
const RUN_POINT := 4.2

# Los escribe el generador de la escena
@export var hang_down := 2.1        # de las manos a los pies colgado, segun el largo de los brazos
@export var hand_spread := 0.22     # distancia del centro a cada mano sobre el borde
@export var walk_speed := 1.5       # rapidez (m/s) a la que los pies no patinan en Walk (ciclo de 1 s)
@export var run_speed := 4.0        # igual para Run

var player: CharacterBody3D
var land_amount := 0.0
var land_peak := 0.0      # intensidad del ultimo aterrizaje (0 a 1, segun la rapidez de caida)
var land_t := 10.0        # tiempo desde que toco el suelo
var land_len := 1.0       # cuanto dura el aterrizaje (s)
var land_heavy := 0.0     # 0 salto normal, 1 caida considerable (posicion en LandLight/LandHeavy)
var land_run := 0.0       # 0 parado, 1 corriendo al tocar el suelo
var jump_t := 10.0        # tiempo desde el despegue (para la fase B)
var jump_long := 0.0      # 0 salto corto y vertical, 1 salto largo (segun la rapidez al despegar)
var prep_w := 0.0
var preland_w := 0.0
var in_fall := false      # mostrando la caida (Fall) en vez del salto (Air)
var fall_from_ground := false
var fall_t := 0.0
var roll := 0.0
var current_state := ""
@onready var tree: AnimationTree = $AnimationTree
@onready var skeleton: Skeleton3D = $Model.find_child("Skeleton3D", true, false)
var playback: AnimationNodeStateMachinePlayback
@onready var arms_ik: SkeletonModifier3D = skeleton.get_node("ArmsIK")
@onready var legs_ik: SkeletonModifier3D = skeleton.get_node("LegsIK")
var hand_w := 0.0
var hang_debug := Vector3.ZERO   # torso, pelvis, piernas (para pruebas)
var brace_w := 0.0
var ground_w := 0.0

func setup(p: CharacterBody3D):
	player = p
	playback = tree.get("parameters/playback")
	p.movement.landed.connect(_on_landed)
	p.movement.jumped.connect(_on_jumped)
	legs_ik.exclude = [p.get_rid()]

func update_visual(d: float):
	var mv = player.movement
	var mode: String = player.anim_mode
	var target_roll := 0.0
	jump_t += d
	var want_prep := 0.0
	match mode:
		"ground", "prep":
			if mode == "prep":
				want_prep = smoothstep(0.0, 1.0, player.prep_k)
			_go("Locomotion")
			var spd: float = mv.speed
			tree.set("parameters/Locomotion/Speed/blend_position", spd)
			# Ritmo: la animacion avanza a la rapidez real para que el pie apoyado no patine
			var k: float = clamp((spd - WALK_POINT) / (RUN_POINT - WALK_POINT), 0.0, 1.0)
			var natural: float = lerp(walk_speed, run_speed, k)
			var pace: float = spd / natural if spd > WALK_POINT * 0.5 else lerp(0.6, WALK_POINT / walk_speed, spd / (WALK_POINT * 0.5))
			tree.set("parameters/Locomotion/Pace/scale", pace)
			target_roll = mv.lean
		"air":
			_update_air(d, mv)
		"hang":
			_go("Hang")
			_update_hang(d)
		"climb":
			_go("Climb")
			tree.set("parameters/Climb/Seek/seek_request", player.climb_t * CLIMB_LENGTH)
	prep_w = want_prep if want_prep > prep_w else move_toward(prep_w, 0.0, 10.0 * d)
	tree.set("parameters/Locomotion/Prep/blend_amount", prep_w)
	if mode != "hang":
		_reset_chain()
	if mode != "air":
		preland_w = 0.0
		in_fall = false
		fall_t = 0.0
	_update_landing(d)
	roll = lerp(roll, target_roll, clamp(12.0 * d, 0.0, 1.0))
	rotation = Vector3(0, player.facing, roll)
	_update_ik(d, mode)

# ---------------- IK ----------------
# Manos en el borde al colgarse y al empezar a subir; pies apoyados en la pared si hay pared;
# en el suelo, cada pie busca el suelo que tiene debajo.
func _update_ik(d: float, mode: String):
	var want_hands := 0.0
	var want_brace := 0.0
	var want_ground := 0.0
	var t: float = player.climb_t
	if mode == "hang":
		want_hands = player.grab_k
		want_brace = player.grab_k * (1.0 - clamp(absf(player.swing) * 1.5, 0.0, 1.0))
	elif mode == "climb":
		want_hands = 1.0 - smoothstep(0.6, 0.74, t)
		want_brace = smoothstep(0.03, 0.12, t) * (1.0 - smoothstep(0.3, 0.42, t))
	elif mode == "ground" or mode == "prep":
		want_ground = 1.0
	# Las manos se pegan rapido (el agarre ya trae su propio tiempo) y se sueltan suave
	hand_w = want_hands if want_hands > hand_w or mode == "climb" else move_toward(hand_w, want_hands, 6.0 * d)
	brace_w = move_toward(brace_w, want_brace, 6.0 * d)
	ground_w = move_toward(ground_w, want_ground, 5.0 * d)
	var wall_n: Vector3 = player.wall_n
	var right := (-wall_n).cross(Vector3.UP)
	var up := Vector3.UP
	if hand_w > 0.0:
		# Cada mano en su punto de agarre; la que se mueve se despega un poco del borde (arriba y afuera)
		var off: Vector3 = wall_n * 0.04 - up * WRIST_BELOW_EDGE
		var ll: float = player.hand_lift_l
		var lr: float = player.hand_lift_r
		arms_ik.target_l = player.grip_l + off + (up * 0.07 + wall_n * 0.05) * ll
		arms_ik.target_r = player.grip_r + off + (up * 0.07 + wall_n * 0.05) * lr
		var shoulder: Vector3 = player.global_position + up * (hang_down - 0.6)
		arms_ik.pole_l = shoulder - right * 1.5 + wall_n * 1.0
		arms_ik.pole_r = shoulder + right * 1.5 + wall_n * 1.0
	arms_ik.weight_l = hand_w
	arms_ik.weight_r = hand_w
	# Dedos: rodean el borde al agarrar; se abren un poco antes de llegar a un punto nuevo
	var grip := hand_w
	arms_ik.curl_l = lerp(0.15, 1.0, grip) * (1.0 - 0.8 * smoothstep(0.0, 0.6, player.hand_lift_l if mode == "hang" else 0.0))
	arms_ik.curl_r = lerp(0.15, 1.0, grip) * (1.0 - 0.8 * smoothstep(0.0, 0.6, player.hand_lift_r if mode == "hang" else 0.0))
	if brace_w > 0.01:
		var feet: Vector3 = player.global_position + up * 0.25
		var hit: Dictionary = player.detector.ray(feet + wall_n * 0.2, feet - wall_n * 1.0)
		if hit.is_empty():
			brace_w = 0.0
		else:
			var spot: Vector3 = hit.position + wall_n * 0.08
			# Los pies apoyados en la pared tambien van con retraso (el ultimo eslabon de la cadena) y se
			# acomodan un poco aunque no se mueva; uno queda un poco mas alto que el otro
			hang_t += d
			var lag: float = x_leg if mode == "hang" else 0.0
			legs_ik.target_l = spot + right * (-0.13 + lag) + up * (0.04 + 0.015 * sin(hang_t * 1.3))
			legs_ik.target_r = spot + right * (0.13 + 0.8 * lag) + up * 0.01 * sin(hang_t * 0.9 + 1.0)
			legs_ik.pole_dir = up * 0.5 - wall_n * 0.5
			legs_ik.pole_out = right * 0.25
	if brace_w > 0.01:
		legs_ik.mode = legs_ik.Mode.TARGET
		legs_ik.weight = brace_w
	elif ground_w > 0.01:
		legs_ik.mode = legs_ik.Mode.GROUND
		legs_ik.weight = ground_w
		legs_ik.ground_y = player.global_position.y
		legs_ik.pole_dir = player.forward()
		legs_ik.pole_out = Vector3.ZERO
	else:
		legs_ik.mode = legs_ik.Mode.OFF
		legs_ik.weight = 0.0

# En el aire. Salto: Air (despegue, vuelo y preparacion). Caida: Fall, cuando perdio el apoyo (orilla,
# borde) o cuando la bajada de un salto se hace larga (lejos del suelo). La preparacion para aterrizar
# (fase C) empieza segun la distancia que falta al suelo, mas lejos cuanto mas rapido cae, y crece de a poco.
const FALL_START := 0.45      # igual que en tools/build_character.gd
func _update_air(d: float, _mv):
	var vy: float = player.velocity.y
	var feet_h: float = player.detector.ground_distance_far()
	if not in_fall:
		if player.state_name() == "Fall" and player.fall_unsupported:
			in_fall = true
			fall_from_ground = true
			fall_t = 0.0
		elif vy < -2.5 and feet_h > 1.6:
			in_fall = true          # la caida de un salto se hizo larga: sin perdida de apoyo
			fall_from_ground = false
			fall_t = 0.0
	var want := 0.0
	if vy < 0.0:
		var spd: float = -vy
		var near: float = 0.1 + 0.07 * spd
		var far: float = 0.4 + 0.26 * spd
		want = 1.0 - smoothstep(near, far, feet_h)
	preland_w = move_toward(preland_w, want, 5.0 * d)
	if in_fall:
		fall_t += d
		_go("Fall")
		tree.set("parameters/Fall/StartSeek/seek_request", clamp(fall_t / FALL_START, 0.0, 1.0) * FALL_START)
		var start_w := 0.0
		if fall_from_ground:
			start_w = 1.0 - smoothstep(0.3, 0.6, fall_t)
		tree.set("parameters/Fall/Start/blend_amount", start_w)
		tree.set("parameters/Fall/PreLand/blend_amount", preland_w)
		return
	_go("Air")
	tree.set("parameters/Air/Style/blend_position", jump_long)
	# B. Despegue: la animacion sigue el tiempo desde que salto y se apaga al terminar
	var tk: float = clamp(jump_t / TAKEOFF_TIME, 0.0, 1.0)
	tree.set("parameters/Air/TakeoffSeek/seek_request", tk * TAKEOFF_TIME)
	tree.set("parameters/Air/Takeoff/blend_amount", 1.0 - smoothstep(TAKEOFF_TIME, TAKEOFF_TIME * 2.2, jump_t))
	tree.set("parameters/Air/PreLand/blend_amount", preland_w)

# ---------------- Colgado: retraso entre partes del cuerpo ----------------
# Movimiento secundario e inercia (guia de wacho): primero los hombros (van con las manos), despues la caja
# toracica, luego la pelvis y al final las piernas, que se balancean un poco. Cada parte sigue a la anterior
# con un resorte amortiguado (posiciones laterales en metros, + = derecha); la diferencia entre una parte y
# la siguiente es cuanto se "atrasa" y mezcla HangLeanR / HangLeanL en esa zona.
var x_sh := 0.0
var hang_t := 0.0
var x_rib := 0.0
var v_rib := 0.0
var x_pel := 0.0
var v_pel := 0.0
var x_leg := 0.0
var v_leg := 0.0

func _spring(x: float, v: float, target: float, w: float, z: float, d: float) -> Array:
	var a := w * w * (target - x) - 2.0 * z * w * v
	v += a * d
	x += v * d
	return [x, v]

func _reset_chain():
	x_sh = 0.0
	x_rib = 0.0
	x_pel = 0.0
	x_leg = 0.0
	v_rib = 0.0
	v_pel = 0.0
	v_leg = 0.0

func _update_hang(d: float):
	x_sh += player.hang_vel * d
	var r := _spring(x_rib, v_rib, x_sh, 16.0, 1.0, d)
	x_rib = r[0]
	v_rib = r[1]
	r = _spring(x_pel, v_pel, x_rib, 9.0, 0.8, d)
	x_pel = r[0]
	v_pel = r[1]
	r = _spring(x_leg, v_leg, x_pel, 5.0, 0.32, d)
	x_leg = r[0]
	v_leg = r[1]
	# Que no se acumule: todo queda relativo a los hombros
	x_rib -= x_sh
	x_pel -= x_sh
	x_leg -= x_sh
	x_sh = 0.0
	var lean: float = player.shimmy_lean
	var torso: float = clamp(-x_rib / 0.12 + 0.35 * lean, -1.0, 1.0)
	var pelvis: float = clamp(-x_pel / 0.22 + 0.2 * lean, -1.0, 1.0)
	var legs: float = clamp((x_pel - x_leg) / 0.1, -1.0, 1.0)
	var swing: float = clamp(player.swing, -1.0, 1.0)
	for z in [["Swing", swing], ["Torso", torso], ["Pelvis", pelvis], ["Legs", legs]]:
		tree.set("parameters/Hang/%sPos/blend_amount" % z[0], maxf(z[1], 0.0))
		tree.set("parameters/Hang/%sNeg/blend_amount" % z[0], maxf(-z[1], 0.0))
	hang_debug = Vector3(torso, pelvis, legs)

func _on_jumped():
	land_t = 10.0
	jump_t = 0.0
	jump_long = clamp(player.movement.air_speed / player.movement.RUN, 0.0, 1.0)

# Aterrizaje (guia de wacho): contacto, absorcion y recuperacion en una animacion normalizada (LandLight /
# LandHeavy). La intensidad sale de la rapidez de caida: salto pequeno = ligero, corto y con poco peso;
# salto normal = flexion moderada; caida considerable = mas flexion y recuperacion mas lenta.
# Corriendo, las piernas siguen la zancada (solo baja un poco) y el torso y los brazos absorben.
func _on_landed(amount: float):
	land_peak = clamp(amount, 0.0, 1.0)
	land_t = 0.0
	land_run = smoothstep(0.6, 2.5, player.movement.speed)
	land_heavy = clamp((land_peak - 0.2) / 0.75, 0.0, 1.0)
	land_len = lerp(0.35 + 0.75 * land_peak, 0.3 + 0.35 * land_peak, land_run)

func _update_landing(d: float):
	land_t += d
	var k: float = clamp(land_t / land_len, 0.0, 1.0)
	var w := 0.0
	if land_t < land_len:
		w = (0.35 + 0.65 * clamp(land_peak / 0.4, 0.0, 1.0)) * (1.0 - smoothstep(0.7, 1.0, k))
	land_amount = w
	tree.set("parameters/Locomotion/Land/blend_amount", w * (1.0 - 0.6 * land_run))
	tree.set("parameters/Locomotion/LandUpper/blend_amount", w * 0.85 * land_run)
	if w > 0.0:
		for nm in ["Land", "LandUpper"]:
			tree.set("parameters/Locomotion/%sStyle/blend_position" % nm, land_heavy)
			tree.set("parameters/Locomotion/%sSeek/seek_request" % nm, k)

func _go(state: String):
	if state != current_state:
		current_state = state
		playback.travel(state)
