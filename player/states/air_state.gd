extends "res://player/states/state.gd"
# Base de Jump y Fall: gravedad, control aereo, aterrizaje y agarre de bordes.

func enter(_msg := {}):
	player.anim_mode = "air"

func physics_update(d: float):
	var mv = player.movement
	if player.is_on_floor():
		mv.land()
		var moving: bool = mv.speed > 0.15 or player.input_dir().length() > 0.1
		machine.transition_and_run("Move" if moving else "Idle", d)
		return
	mv.coyote -= d
	mv.tick(d)
	if player.jump_buffer > 0.0 and mv.coyote > 0.0:
		machine.transition("Jump")
		return
	mv.air_step(d, player.input_dir())
	player.move_and_slide()
	mv.after_air_move(d)
	# Busca un borde cuando ya no sube rapido
	if player.drop_timer <= 0.0 and player.velocity.y < 3.0:
		var info: Dictionary = player.detector.probe_ledge(player.forward())
		if not info.is_empty():
			machine.transition("Grab", info)
			return
	_after_air(d)

func _after_air(_d: float):
	pass
