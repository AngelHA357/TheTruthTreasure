extends "res://player/states/state.gd"
# Base de Idle y Move: caminar, correr, girar y saltar desde el suelo.

func enter(_msg := {}):
	player.anim_mode = "ground"

func physics_update(d: float):
	var mv = player.movement
	if not player.is_on_floor():
		# Se salio de una orilla: cae, pero aun puede saltar un instante (coyote time)
		mv.air_speed = mv.speed
		machine.transition_and_run("Fall", d)
		return
	mv.coyote = mv.COYOTE
	mv.tick(d)
	var dir: Vector3 = player.input_dir()
	mv.ground_step(d, dir, player.sprinting())
	if player.jump_buffer > 0.0:
		machine.transition("JumpPrep")
		return
	player.move_and_slide()
	mv.after_ground_move(d)
	var want := "Move" if mv.speed > 0.15 or dir.length() > 0.1 else "Idle"
	if want != String(name):
		machine.transition(want)
