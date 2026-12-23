extends Node3D

var concrete: StandardMaterial3D
var concrete_dark: StandardMaterial3D

func _ready():
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled = true
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	concrete = _concrete_mat(Color(0.36, 0.36, 0.35), Color(0.50, 0.49, 0.47))
	concrete_dark = _concrete_mat(Color(0.27, 0.27, 0.27), Color(0.37, 0.37, 0.36))
	# Suelo de pasto
	var grass := StandardMaterial3D.new()
	grass.albedo_texture = _noise_tex(0.05, Color(0.13, 0.2, 0.08), Color(0.22, 0.3, 0.13), false)
	grass.uv1_triplanar = true
	grass.uv1_world_triplanar = true
	grass.uv1_scale = Vector3(0.15, 0.15, 0.15)
	grass.roughness = 1.0
	_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60), grass)
	# Pilares para trepar: [posicion del centro, tamano]
	var blocks = [
		[Vector3(0, 1.1, -6), Vector3(6, 2.2, 2)],
		[Vector3(5, 1.5, -12), Vector3(4, 3, 3)],
		[Vector3(0, 2.25, -10), Vector3(3, 4.5, 2)],
		[Vector3(-4, 3.25, -14), Vector3(3, 6.5, 3)],
	]
	for b in blocks:
		_pillar(b[0], b[1])
	# Bloque bajo (0.8 m) para saltos pequenos
	_box(Vector3(9, 0.4, 3.2), Vector3(3, 0.8, 1.6), concrete)
	var p = preload("res://player/player.tscn").instantiate()
	p.position = Vector3(0, 1, 2)
	add_child(p)

# Textura de ruido: sirve de color o de relieve (normal map)
func _noise_tex(freq: float, a: Color, b: Color, normal: bool) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = freq
	n.fractal_octaves = 5
	n.seed = randi()
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.noise = n
	if normal:
		t.as_normal_map = true
		t.bump_strength = 6.0
	else:
		var g := Gradient.new()
		g.set_color(0, a)
		g.set_color(1, b)
		t.color_ramp = g
	return t

func _concrete_mat(a: Color, b: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _noise_tex(0.06, a, b, false)
	m.normal_enabled = true
	m.normal_texture = _noise_tex(0.25, a, b, true)
	m.normal_scale = 0.4
	m.roughness = 0.95
	# Triplanar en coordenadas del mundo: la textura no se estira en pilares de distinto tamano
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.35, 0.35, 0.35)
	return m

# Un pilar de cemento: cuerpo, zocalo oscuro abajo y una losa que sobresale arriba
func _pillar(pos: Vector3, size: Vector3):
	_box(pos, size, concrete)
	var base_h := 0.25
	_box(Vector3(pos.x, base_h / 2.0, pos.z), Vector3(size.x + 0.12, base_h, size.z + 0.12), concrete_dark)
	var cap_h := 0.18
	var top := pos.y + size.y / 2.0
	_box(Vector3(pos.x, top + cap_h / 2.0, pos.z), Vector3(size.x + 0.2, cap_h, size.z + 0.2), concrete_dark)

func _box(pos: Vector3, size: Vector3, mat: Material):
	var body := StaticBody3D.new()
	body.position = pos
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	m.material = mat
	mi.mesh = m
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(mi)
	body.add_child(cs)
	add_child(body)
