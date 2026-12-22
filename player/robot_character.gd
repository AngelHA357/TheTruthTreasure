extends Node3D
# Personaje con esqueleto (robot CC0 de Quaternius) animado por un AnimationTree.
# Solo muestra: lee el estado del jugador y le pasa parametros al arbol; nunca mueve al cuerpo.
#   Locomotion: Idle / Walking / Running mezclados por rapidez (+ postura de aterrizaje)
#   Air:        subida, punto alto y caida segun la velocidad vertical
#   Hang:       colgado, balanceo de piernas y moverse de lado (BlendSpace2D)
#   Climb:      subida del borde; el tiempo lo pone la logica (player.climb_t), no el reloj
# La escena la genera tools/build_robot_character.gd.

const CLIMB_LENGTH := 1.35
const WRIST_BELOW_EDGE := 0.06   # la muneca queda un poco abajo del borde y los dedos pasan por encima
const MAX_PACE := 2.6     # mas rapido que esto la animacion se ve acelerada; los pies patinan un poco

# Los escribe el generador de la escena
@export var hang_down := 2.1        # de las manos a los pies colgado, segun el largo de los brazos
@export var hand_spread := 0.22     # distancia del centro a cada mano sobre el borde
@export var walk_speed := 1.5       # rapidez (m/s) a la que los pies no patinan en Walking
@export var run_speed := 4.0        # igual para Running

var player: CharacterBody3D
var land_amount := 0.0
var roll := 0.0
var current_state := ""
@onready var tree: AnimationTree = $AnimationTree
@onready var skeleton: Skeleton3D = $Model.find_child("Skeleton3D", true, false)
var playback: AnimationNodeStateMachinePlayback
@onready var arms_ik: SkeletonModifier3D = skeleton.get_node("ArmsIK")
@onready var legs_ik: SkeletonModifier3D = skeleton.get_node("LegsIK")
var hand_w := 0.0
var brace_w := 0.0
var ground_w := 0.0

func setup(p: CharacterBody3D):
	player = p
	playback = tree.get("parameters/playback")
	p.movement.landed.connect(func(amount): land_amount = amount)
	p.movement.jumped.connect(func(): land_amount = 0.0)
	legs_ik.exclude = [p.get_rid()]

func update_visual(d: float):
	var mv = player.movement
	var mode: String = player.anim_mode
	var target_roll := 0.0
	match mode:
		"ground":
			_go("Locomotion")
			var spd: float = mv.speed
			tree.set("parameters/Locomotion/Speed/blend_position", spd)
			# Ritmo: por encima de caminar, la animacion se acelera para que los pies no patinen
			var natural: float = walk_speed
			if spd > walk_speed:
				natural = lerp(walk_speed, run_speed, clamp((spd - walk_speed) / (run_speed - walk_speed), 0.0, 1.0))
			var pace: float = max(spd, walk_speed) / natural if spd > 0.15 else 1.0
			tree.set("parameters/Locomotion/Pace/scale", min(pace, MAX_PACE))
			land_amount = move_toward(land_amount, 0.0, 3.0 * d)
			tree.set("parameters/Locomotion/Land/blend_amount", land_amount)
			target_roll = mv.lean
		"air":
			_go("Air")
			tree.set("parameters/Air/blend_position", clamp(player.velocity.y / mv.JUMP, -1.0, 1.0))
		"hang":
			_go("Hang")
			var side: float = player.shimmy_dir
			var cur: Vector2 = tree.get("parameters/Hang/blend_position")
			var want := Vector2(side, clamp(player.swing, -1.0, 1.0))
			cur.x = move_toward(cur.x, want.x, 8.0 * d)
			cur.y = want.y
			tree.set("parameters/Hang/blend_position", cur)
		"climb":
			_go("Climb")
			tree.set("parameters/Climb/Seek/seek_request", player.climb_t * CLIMB_LENGTH)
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
	elif mode == "ground":
		want_ground = 1.0
	# Las manos se pegan rapido (el agarre ya trae su propio tiempo) y se sueltan suave
	hand_w = want_hands if want_hands > hand_w or mode == "climb" else move_toward(hand_w, want_hands, 6.0 * d)
	brace_w = move_toward(brace_w, want_brace, 6.0 * d)
	ground_w = move_toward(ground_w, want_ground, 5.0 * d)
	var wall_n: Vector3 = player.wall_n
	var right := (-wall_n).cross(Vector3.UP)
	var up := Vector3.UP
	if hand_w > 0.0:
		var reach_l := -hand_spread
		var reach_r := hand_spread
		var lift_l := 0.0
		var lift_r := 0.0
		if player.shimmy_dir != 0.0 and mode == "hang":
			# Mano sobre mano: una se adelanta mientras la otra sigue apoyada
			var s := sin(player.shimmy_phase)
			var sd: float = player.shimmy_dir
			reach_l += 0.16 * sd * max(s, 0.0) - 0.08 * sd
			reach_r += 0.16 * sd * max(-s, 0.0) - 0.08 * sd
			lift_l = 0.07 * max(s, 0.0)
			lift_r = 0.07 * max(-s, 0.0)
		var base: Vector3 = player.edge + wall_n * 0.04 - up * WRIST_BELOW_EDGE
		arms_ik.target_l = base + right * reach_l + up * lift_l
		arms_ik.target_r = base + right * reach_r + up * lift_r
		var shoulder: Vector3 = player.global_position + up * (hang_down - 0.6)
		arms_ik.pole_l = shoulder - right * 1.5 + wall_n * 1.0
		arms_ik.pole_r = shoulder + right * 1.5 + wall_n * 1.0
	arms_ik.weight_l = hand_w
	arms_ik.weight_r = hand_w
	if brace_w > 0.01:
		var feet: Vector3 = player.global_position + up * 0.25
		var hit: Dictionary = player.detector.ray(feet + wall_n * 0.2, feet - wall_n * 1.0)
		if hit.is_empty():
			brace_w = 0.0
		else:
			var spot: Vector3 = hit.position + wall_n * 0.07
			legs_ik.target_l = spot - right * 0.16
			legs_ik.target_r = spot + right * 0.16
			legs_ik.pole_dir = up * 0.6 + wall_n * 0.4
			legs_ik.pole_out = right * 0.8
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

func _go(state: String):
	if state != current_state:
		current_state = state
		playback.travel(state)
