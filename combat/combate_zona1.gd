@tool
extends "res://levels/level_kit.gd"
# Combate de la zona 1: el cofre con la pistola junto al camino de la entrada (antes del arco)
# y dos tiradores dentro de la construccion derrumbada: uno en el piso elevado del salon y otro
# arriba de la escalera rota, cubriendo la subida. Los enemigos solo aparecen al jugar.

const Chest = preload("res://combat/weapon_chest.gd")
const Enemy = preload("res://combat/enemy.gd")

func build():
	var c := Chest.new()
	c.position = Vector3(-3.6, 0.0, 1.2)
	c.rotation_degrees = Vector3(0, 90, 0)    # la cerradura mira al camino
	add_child(c)
	if Engine.is_editor_hint():
		# Marcas de donde aparecen los enemigos (solo en el editor)
		for p in _enemy_spots():
			cyl(p[0] + Vector3(0, 0.9, 0), 0.3, 1.8, "iron", Vector3.ZERO, false)
		return
	for p in _enemy_spots():
		var e := CharacterBody3D.new()
		e.set_script(Enemy)
		e.position = p[0]
		e.rotation_degrees = Vector3(0, p[1], 0)
		e.set("first_delay", p[2])
		add_child(e)

# [posicion, hacia donde mira (grados; 180 = hacia la entrada del nivel), retraso del primer tiro]
func _enemy_spots() -> Array:
	return [
		[Vector3(-1.5, 1.0, -22.3), 180.0, 1.0],
		[Vector3(3.5, 3.8, -33.5), 180.0, 1.6],
	]
