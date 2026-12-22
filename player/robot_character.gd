extends Node3D
# Personaje con esqueleto (robot CC0 de Quaternius) animado por un AnimationTree.
# Solo muestra: lee el estado del jugador y le pasa parametros al arbol; nunca mueve al cuerpo.
#   Locomotion: Idle / Walking / Running mezclados por rapidez (+ postura de aterrizaje)
#   Air:        subida, punto alto y caida segun la velocidad vertical
#   Hang:       colgado, balanceo de piernas y moverse de lado (BlendSpace2D)
#   Climb:      subida del borde; el tiempo lo pone la logica (player.climb_t), no el reloj
# La escena la genera tools/build_robot_character.gd.

const CLIMB_LENGTH := 1.35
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

func setup(p: CharacterBody3D):
	player = p
	playback = tree.get("parameters/playback")
	p.movement.landed.connect(func(amount): land_amount = amount)
	p.movement.jumped.connect(func(): land_amount = 0.0)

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

func _go(state: String):
	if state != current_state:
		current_state = state
		playback.travel(state)
