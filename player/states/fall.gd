extends "res://player/states/air_state.gd"
# Caida: despues de un salto, al salirse de una orilla o al soltarse de un borde.

func enter(msg := {}):
	super.enter(msg)
	# Perdio el apoyo (orilla, borde, subida) o viene de la subida de un salto
	player.fall_unsupported = machine.previous != "Jump"
