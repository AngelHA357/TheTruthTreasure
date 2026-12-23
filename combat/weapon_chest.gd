@tool
extends "res://levels/cofre.gd"
# Cofre del arma, al inicio del nivel: igual que el cofre del tesoro, pero dentro hay una pistola.
# Al abrirlo (E) la pistola sube, desaparece del cofre y queda en tu mano (1 la saca, 2 la guarda).

const Guns = preload("res://combat/gun_models.gd")

var pistol: Node3D

func build():
	super.build()
	pistol = Guns.pistol()
	pistol.position = Vector3(0, 0.53, 0.02)
	pistol.rotation_degrees = Vector3(0, 70, 90)
	pistol.scale = Vector3.ONE * 1.4
	add_child(pistol)
	if not Engine.is_editor_hint():
		_snap_to_floor.call_deferred()

func _ui():
	super._ui()
	found.text = "Pistola obtenida\n1: sacarla   2: guardarla"
	found.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	found.add_theme_font_size_override("font_size", 34)

func _open():
	super._open()
	var t := create_tween()
	t.tween_interval(0.9)
	t.tween_property(pistol, "position:y", 1.2, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(pistol, "rotation_degrees:y", 70.0 + 360.0, 0.6)
	t.tween_callback(func():
		pistol.visible = false
		var pc := get_tree().get_first_node_in_group("player_combat")
		if pc:
			pc.give_weapon())
	t.tween_interval(2.0)
	t.tween_property(found, "modulate:a", 0.0, 1.0)

# Asienta el cofre en el piso que tenga debajo (por si el terreno cambia de altura)
func _snap_to_floor():
	await get_tree().physics_frame
	var mine := []
	for n in find_children("*", "CollisionObject3D", true, false):
		mine.append(n.get_rid())
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.5, global_position + Vector3.DOWN * 6.0)
	q.exclude = mine
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		global_position.y = r.position.y
