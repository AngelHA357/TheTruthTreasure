extends "res://player/states/state.gd"
# Agarre: lleva al personaje del punto donde toco el borde a la posicion de colgado.

const GRAB_TIME := 0.22

var grab_from := Vector3.ZERO
var grab_facing := 0.0

func enter(info := {}):
	player.anim_mode = "hang"
	player.edge = info.edge
	player.wall_n = info.n
	player.can_climb = player.detector.space_on_top(player.edge, player.wall_n)
	player.reset_grips()
	# El impulso con el que llegas hace que las piernas se balanceen al agarrarte
	var v: Vector3 = player.velocity
	player.swing_v = clamp(Vector3(v.x, 0, v.z).dot(-player.wall_n) * 1.2 - v.y * 0.3, -4.0, 6.0)
	player.swing = 0.0
	player.velocity = Vector3.ZERO
	grab_from = player.global_position
	grab_facing = player.facing
	player.movement.speed = 0.0
	player.grab_k = 0.0

func physics_update(d: float):
	var t: float = clamp(player.state_t / GRAB_TIME, 0.0, 1.0)
	var k := 1.0 - pow(1.0 - t, 3.0)
	player.global_position = grab_from.lerp(player.hang_pos(), k)
	player.facing = lerp_angle(grab_facing, player.wall_facing(), k)
	player.swing_step(d)
	player.grab_k = k
	if t >= 1.0:
		machine.transition("Hang")
