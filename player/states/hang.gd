extends "res://player/states/state.gd"
# Colgado del borde: moverse de lado (A/D), subir (Espacio) o soltarse (S o Ctrl).

const SHIMMY := 1.2

func enter(_msg := {}):
	player.anim_mode = "hang"
	player.grab_k = 1.0

func physics_update(d: float):
	player.swing_step(d)
	player.shimmy_dir = 0.0
	if player.jump_buffer > 0.0 and player.can_climb:
		player.jump_buffer = 0.0
		machine.transition("Climb")
		return
	if player.drop_pressed():
		player.global_position = player.edge + player.wall_n * 0.45 - Vector3.UP * player.hang_down
		player.movement.stop()
		player.drop_timer = 0.45
		machine.transition("Fall")
		return
	var side: float = player.side_input()
	if side != 0.0:
		var right: Vector3 = (-player.wall_n).cross(Vector3.UP)
		var step: Vector3 = right * side * SHIMMY * d
		var here: Dictionary = player.detector.probe_hang(player.edge + step, player.wall_n)
		var ahead: Dictionary = player.detector.probe_hang(player.edge + step + right * side * 0.35, player.wall_n)
		if not here.is_empty() and not ahead.is_empty():
			player.edge = here.edge
			player.wall_n = player.wall_n.slerp(here.n, clamp(10.0 * d, 0.0, 1.0)).normalized()
			player.shimmy_dir = side
			player.shimmy_phase += SHIMMY * d * 6.0
			player.can_climb = player.detector.space_on_top(player.edge, player.wall_n)
	player.facing = lerp_angle(player.facing, player.wall_facing(), clamp(10.0 * d, 0.0, 1.0))
	player.global_position = player.hang_pos()
