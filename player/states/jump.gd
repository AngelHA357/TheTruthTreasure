extends "res://player/states/air_state.gd"
# Subida del salto. Pasa a Fall cuando empieza a bajar.

func enter(msg := {}):
	super.enter(msg)
	player.jump_buffer = 0.0
	player.movement.start_jump()
	player.move_and_slide()

func _after_air(_d: float):
	if player.velocity.y <= 0.0:
		machine.transition("Fall")
