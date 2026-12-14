extends Node3D

func _ready():
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60), Color(0.35, 0.42, 0.3))
	# Plataformas para trepar: [posicion, tamano]
	var blocks = [
		[Vector3(0, 1.1, -6), Vector3(6, 2.2, 2)],
		[Vector3(5, 1.5, -12), Vector3(4, 3, 3)],
		[Vector3(0, 2.25, -10), Vector3(3, 4.5, 2)],
		[Vector3(-4, 3.25, -14), Vector3(3, 6.5, 3)],
	]
	for b in blocks:
		_box(b[0], b[1], Color(0.6, 0.53, 0.43))
	var p = preload("res://player.gd").new()
	p.position = Vector3(0, 1, 2)
	add_child(p)

func _box(pos: Vector3, size: Vector3, col: Color):
	var body := StaticBody3D.new()
	body.position = pos
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	m.material = mat
	mi.mesh = m
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(mi)
	body.add_child(cs)
	add_child(body)
