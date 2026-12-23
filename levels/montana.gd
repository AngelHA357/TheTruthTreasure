extends Node3D
# Nivel de la montana: seis zonas conectadas para probar el movimiento.
#   1 entrada derrumbada, 2 acantilados, 3 puente destruido, 4 templo interior, 5 cascada, 6 observatorio.
# Cada zona es su propia escena (levels/zona_N_*.tscn) y todas comparten el mismo origen.
# Teclas: F1-F6 te llevan al inicio de cada zona; R te regresa al ultimo inicio por el que pasaste.
# Combate (combat/): 1 saca la pistola, 2 la guarda, clic derecho apunta, clic izquierdo dispara.

const PLAYER := preload("res://player/player.tscn")
const COMBAT := preload("res://combat/player_combat.gd")
const CHECK_RADIUS := 3.0

var player: CharacterBody3D
var spawns := {}
var checkpoint := 1

func _ready():
	for m in get_tree().get_nodes_in_group("spawn"):
		spawns[int(m.get_meta("zona"))] = m
	player = PLAYER.instantiate()
	add_child(player)
	player.collision_mask = 3    # capa 1 (lo que se pisa) y capa 2 (adornos: rocas, escombros, raices)
	var combat := COMBAT.new()
	combat.name = "Combat"
	player.add_child(combat)
	if spawns.has(1):
		_go(1)
	elif not spawns.is_empty():
		_go(spawns.keys().min())
	_hud()

func _physics_process(_d: float):
	if player.global_position.y < -20.0:
		_go(checkpoint)
	for k in spawns:
		if player.global_position.distance_to(spawns[k].global_position) < CHECK_RADIUS:
			checkpoint = k

func _unhandled_input(e: InputEvent):
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	var k: int = e.physical_keycode
	if k >= KEY_F1 and k <= KEY_F6 and spawns.has(k - KEY_F1 + 1):
		_go(k - KEY_F1 + 1)
	elif k == KEY_R:
		_go(checkpoint)

# Al morir: vuelve al ultimo inicio
func respawn():
	_go(checkpoint)

func _go(zone: int):
	if not spawns.has(zone):
		return
	checkpoint = zone
	var m: Marker3D = spawns[zone]
	var yaw := m.rotation.y
	player.global_position = m.global_position
	player.movement.stop()
	player.facing = yaw
	player.drop_timer = 0.2
	player.camera_rig.yaw = yaw
	player.camera_rig.global_position = m.global_position + Vector3.UP * player.camera_rig.HEIGHT
	player.states.transition("Fall")

func _hud():
	var layer := CanvasLayer.new()
	var l := Label.new()
	l.text = "F1-F6: ir a cada zona   R: volver al ultimo inicio   1/2: sacar/guardar arma   clic der: apuntar   clic izq: disparar"
	l.position = Vector2(12, 10)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	layer.add_child(l)
	add_child(layer)
