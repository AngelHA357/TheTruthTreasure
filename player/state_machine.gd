extends Node
# Maquina de estados: cada hijo es un estado con enter / exit / physics_update.
# Solo un estado esta activo; los estados piden el cambio con transition().

signal state_changed(state_name: String)

@export var initial_state := "Idle"

var player: CharacterBody3D
var current: Node
var previous := ""     # estado anterior (por ejemplo, para saber como empezo una caida)
var states := {}

func setup(p: CharacterBody3D):
	player = p
	for c in get_children():
		c.player = p
		c.machine = self
		states[String(c.name)] = c
	current = states[initial_state]
	current.enter({})

func physics_update(d: float):
	current.physics_update(d)

func transition(to: String, msg := {}):
	previous = String(current.name)
	current.exit()
	current = states[to]
	player.state_t = 0.0
	current.enter(msg)
	state_changed.emit(to)

# Cambia de estado y deja que el nuevo actue en este mismo cuadro (sin un cuadro quieto)
func transition_and_run(to: String, d: float, msg := {}):
	transition(to, msg)
	current.physics_update(d)

func state_name() -> String:
	return String(current.name)
