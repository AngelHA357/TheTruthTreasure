extends "res://player/states/state.gd"
# Preparacion del salto (fase A de la guia): un instante con las rodillas doblandose antes de
# despegar. Parado dura un poco mas que corriendo. Sigue moviendose como en el suelo.

const PREP_STANDING := 0.14
const PREP_RUNNING := 0.08

var prep_time := 0.12

func enter(_msg := {}):
	player.anim_mode = "prep"
	player.jump_buffer = 0.0
	player.prep_k = 0.0
	var mv = player.movement
	prep_time = lerp(PREP_STANDING, PREP_RUNNING, clamp(mv.speed / mv.RUN, 0.0, 1.0))

func physics_update(d: float):
	var mv = player.movement
	if not player.is_on_floor():
		mv.air_speed = mv.speed
		machine.transition_and_run("Fall", d)
		return
	mv.coyote = mv.COYOTE
	mv.tick(d)
	mv.ground_step(d, player.input_dir(), player.sprinting())
	player.move_and_slide()
	mv.after_ground_move(d)
	player.prep_k = clamp(player.state_t / prep_time, 0.0, 1.0)
	if player.state_t >= prep_time:
		machine.transition("Jump")
