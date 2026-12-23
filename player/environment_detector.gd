extends Node3D
# Detector de entorno: lee el escenario y avisa de oportunidades (suelo, pared, bordes).
# Gira con el personaje, asi sus sensores siempre miran hacia adelante.
# Deteccion de bordes por pasos:
#   1. superficie arriba, al alcance de las manos (LedgeSensor, RayCast3D)
#   2. normal de esa superficie casi horizontal (se puede apoyar)
#   3. pared vertical debajo del borde (consulta directa al espacio fisico)
#   4. sin techo encima del borde y suficiente altura para colgarse
#   5. espacio libre para el cuerpo arriba (ClearanceSensor, ShapeCast3D) -> decide si puede subir

var body: CharacterBody3D
@onready var ground_sensor: RayCast3D = $GroundSensor
@onready var wall_sensor: RayCast3D = $WallSensor
@onready var ledge_sensor: RayCast3D = $LedgeSensor
@onready var clearance_sensor: ShapeCast3D = $ClearanceSensor

func setup(b: CharacterBody3D):
	body = b
	for s in [ground_sensor, wall_sensor, ledge_sensor]:
		s.add_exception(b)
	clearance_sensor.add_exception(b)

func face(yaw: float):
	rotation = Vector3(0.0, yaw, 0.0)

# --- Lecturas continuas ---
func ground_distance() -> float:
	if ground_sensor.is_colliding():
		return ground_sensor.global_position.y - ground_sensor.get_collision_point().y
	return INF

# Distancia de los pies al suelo con un rayo largo (para preparar el aterrizaje en caidas altas)
func ground_distance_far(max_d := 15.0) -> float:
	var from := global_position + Vector3.UP * 0.3
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (max_d + 0.3))
	q.exclude = [get_parent().get_rid()]
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return INF
	return from.y - hit.position.y - 0.3

func wall_ahead() -> bool:
	return wall_sensor.is_colliding() and absf(wall_sensor.get_collision_normal().y) < 0.3

# --- Consultas puntuales ---
func ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [body.get_rid()]
	q.collision_mask = 1    # solo lo que se pisa o agarra (capa 1); los adornos (capa 2) no cuentan
	return get_world_3d().direct_space_state.intersect_ray(q)

# Busca un borde al alcance de las manos frente al personaje
func probe_ledge(fwd: Vector3) -> Dictionary:
	face(atan2(-fwd.x, -fwd.z))
	ledge_sensor.force_raycast_update()
	if not ledge_sensor.is_colliding() or ledge_sensor.get_collision_normal().y < 0.7:
		return {}
	var origin := global_position
	var h: float = ledge_sensor.get_collision_point().y
	var a := Vector3(origin.x, h - 0.06, origin.z)
	var wall := ray(a - fwd * 0.1, a + fwd * 0.9)
	if wall.is_empty() or absf(wall.normal.y) > 0.3:
		return {}
	var n: Vector3 = wall.normal
	n.y = 0.0
	n = n.normalized()
	var e: Vector3 = wall.position
	e.y = h
	# Que no haya techo encima del borde
	if not ray(e - n * 0.15 + Vector3.UP * 0.05, e - n * 0.15 + Vector3.UP * 0.6).is_empty():
		return {}
	# Borde demasiado bajo para colgarse
	if not ray(e + n * 0.35 - Vector3.UP * 0.2, e + n * 0.35 - Vector3.UP * body.hang_down).is_empty():
		return {}
	return {"edge": e, "n": n}

# Revisa el borde en un punto cercano mientras estas colgado (para moverse de lado)
func probe_hang(p: Vector3, wall_n: Vector3) -> Dictionary:
	var top := ray(p - wall_n * 0.15 + Vector3.UP * 0.35, p - wall_n * 0.15 - Vector3.UP * 0.35)
	if top.is_empty() or top.normal.y < 0.7:
		return {}
	var h: float = top.position.y
	var a := Vector3(p.x, h - 0.06, p.z)
	var wall := ray(a + wall_n * 0.6, a - wall_n * 0.6)
	if wall.is_empty() or absf(wall.normal.y) > 0.3:
		return {}
	var n: Vector3 = wall.normal
	n.y = 0.0
	var e: Vector3 = wall.position
	e.y = h
	return {"edge": e, "n": n.normalized()}

# Espacio libre para el cuerpo encima del borde
func space_on_top(e: Vector3, n: Vector3) -> bool:
	clearance_sensor.global_transform = Transform3D(Basis(), e - n * 0.5 + Vector3.UP * 0.95)
	clearance_sensor.force_shapecast_update()
	return not clearance_sensor.is_colliding()
