extends "res://player/states/state.gd"
# Colgado del borde: moverse de lado (A/D), subir (Espacio) o soltarse (S o Ctrl).
# Movimiento lateral (guia del shimmy de wacho) por ciclos, cada uno con tres partes:
#   B. transferencia de peso hacia el lado (ninguna mano se mueve todavia),
#   C. la mano de adelante va a un punto nuevo del borde,
#   D. la mano de atras la sigue a su propio punto nuevo.
# El cuerpo (player.edge) va detras de las manos. Al soltar la tecla termina el ciclo en curso.
# Cada ciclo varia un poco largo y ritmo con oscilaciones fijas (no al azar), asi no hay dos iguales.

const STEP := 0.25          # cuanto avanza cada mano por ciclo (m)
const T_SHIFT := 0.12       # B
const T_REACH := 0.28       # C
const T_FOLLOW := 0.26      # D

var cyc_dir := 0.0
var cyc_t := 0.0
var cyc_len := 0.0
var cyc_step := 0.0
var cyc_count := 0
var start_edge := Vector3.ZERO
var lead_from := Vector3.ZERO
var lead_to := Vector3.ZERO
var trail_from := Vector3.ZERO
var trail_to := Vector3.ZERO
var last_edge := Vector3.ZERO

func enter(_msg := {}):
	player.anim_mode = "hang"
	player.grab_k = 1.0
	cyc_dir = 0.0
	last_edge = player.edge

func physics_update(d: float):
	player.swing_step(d)
	if cyc_dir == 0.0:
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
			_try_start(side)
	if cyc_dir != 0.0:
		_cycle(d)
	player.shimmy_dir = cyc_dir
	# Con las manos mas separadas los brazos van mas inclinados y el cuerpo queda un poco mas arriba
	var right := _right()
	var spread: float = player.visual.hand_spread
	var off := maxf(absf((player.grip_l - player.edge).dot(right)), absf((player.grip_r - player.edge).dot(right)))
	player.hang_drop = lerp(player.hang_drop, -0.5 * maxf(off - spread, 0.0), clamp(14.0 * d, 0.0, 1.0))
	player.hang_vel = (player.edge - last_edge).dot((-player.wall_n).cross(Vector3.UP)) / maxf(d, 0.0001)
	last_edge = player.edge
	player.facing = lerp_angle(player.facing, player.wall_facing(), clamp(10.0 * d, 0.0, 1.0))
	player.global_position = player.hang_pos()

func _right() -> Vector3:
	return (-player.wall_n).cross(Vector3.UP)

func _snap(p: Vector3) -> Dictionary:
	return player.detector.probe_hang(p, player.wall_n)

func _try_start(side: float):
	var right := _right()
	var vary := sin(cyc_count * 2.3)
	var step := STEP * (1.0 + 0.08 * vary)
	var spread: float = player.visual.hand_spread
	var center := _snap(player.edge + right * side * step)
	var lead := _snap(player.edge + right * side * (step + spread))
	var beyond := _snap(player.edge + right * side * (step + spread + 0.12))
	if center.is_empty() or lead.is_empty() or beyond.is_empty():
		return
	cyc_dir = side
	cyc_t = 0.0
	cyc_step = step
	cyc_len = (T_SHIFT + T_REACH + T_FOLLOW) * (1.0 + 0.06 * sin(cyc_count * 1.7 + 0.5))
	cyc_count += 1
	start_edge = player.edge
	var lead_left := side < 0.0
	lead_from = player.grip_l if lead_left else player.grip_r
	trail_from = player.grip_r if lead_left else player.grip_l
	lead_to = lead.edge
	var trail := _snap(trail_from + right * side * step)
	trail_to = trail.edge if not trail.is_empty() else trail_from + right * side * step

func _cycle(d: float):
	cyc_t += d
	var u: float = clamp(cyc_t / cyc_len, 0.0, 1.0)
	var total := T_SHIFT + T_REACH + T_FOLLOW
	var b := T_SHIFT / total
	var c := (T_SHIFT + T_REACH) / total
	var k_lead := smoothstep(b, c, u)
	var k_trail := smoothstep(c - 0.04, 1.0, u)
	var lead_p := lead_from.lerp(lead_to, k_lead)
	var trail_p := trail_from.lerp(trail_to, k_trail)
	var lift_lead := sin(PI * k_lead) if k_lead > 0.0 and k_lead < 1.0 else 0.0
	var lift_trail := sin(PI * k_trail) if k_trail > 0.0 and k_trail < 1.0 else 0.0
	if cyc_dir < 0.0:
		player.grip_l = lead_p
		player.grip_r = trail_p
		player.hand_lift_l = lift_lead
		player.hand_lift_r = lift_trail
	else:
		player.grip_r = lead_p
		player.grip_l = trail_p
		player.hand_lift_r = lift_lead
		player.hand_lift_l = lift_trail
	# Transferencia de peso: el torso va hacia el lado antes que la mano, y se corrige en la parte D
	player.shimmy_lean = cyc_dir * smoothstep(0.0, b, u) * (1.0 - 0.85 * smoothstep(c, 1.0, u))
	# Los hombros quedan entre las dos manos (la caja toracica, la pelvis y las piernas van con retraso,
	# ver human_character.gd)
	var f := 0.5 * (k_lead + k_trail)
	var here := _snap(start_edge + _right() * cyc_dir * cyc_step * f)
	if not here.is_empty():
		player.edge = here.edge
		player.wall_n = player.wall_n.slerp(here.n, clamp(10.0 * d, 0.0, 1.0)).normalized()
	if u >= 1.0:
		player.hand_lift_l = 0.0
		player.hand_lift_r = 0.0
		player.shimmy_lean = 0.0
		var dir := cyc_dir
		cyc_dir = 0.0
		player.can_climb = player.detector.space_on_top(player.edge, player.wall_n)
		# Sigue si la tecla sigue apretada hacia el mismo lado
		if player.side_input() == dir:
			_try_start(dir)
