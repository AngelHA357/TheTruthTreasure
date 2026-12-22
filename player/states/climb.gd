extends "res://player/states/state.gd"
# Subida del borde: la logica mueve el cuerpo por una curva con tiempos (sin teletransporte).
# La animacion solo sigue el tiempo de este estado (player.climb_t); no decide la posicion.

const CurveUtil = preload("res://player/curve_util.gd")
const CLIMB_TIME := 1.35

# [tiempo 0-1, adelante desde el borde, altura desde el borde]
var path := []

func _build_path():
	var out: float = player.HANG_OUT
	var k: float = player.hang_down / 2.1   # alturas pensadas para 2.1 m; se ajustan al modelo
	path = [
		[0.00, -out, -2.1 * k],
		[0.13, -out - 0.03, -2.17 * k],      # apoya los pies en la pared
		[0.40, -out + 0.02, -1.38 * k],      # jala hasta tener el pecho a la altura del borde
		[0.56, -0.12, -0.92 * k],            # pasa el torso por encima
		[0.72, 0.04, -0.6 * k],              # sube la rodilla
		[0.87, 0.32, -0.02 * k],             # los dos pies arriba, agachado
		[1.00, 0.45, 0.0],                   # de pie
	]

func enter(_msg := {}):
	_build_path()
	player.anim_mode = "climb"
	player.velocity = Vector3.ZERO
	_place(0.0)

func physics_update(_d: float):
	var t: float = clamp(player.state_t / CLIMB_TIME, 0.0, 1.0)
	_place(t)
	if t >= 1.0:
		player.movement.stop()
		player.drop_timer = 0.3
		machine.transition("Idle")

func _place(t: float):
	var seg := CurveUtil.segment(path, t)
	var fwd: Vector3 = -player.wall_n
	player.global_position = player.edge + fwd * CurveUtil.sample(seg, 1) + Vector3.UP * CurveUtil.sample(seg, 2)
	player.climb_t = t
