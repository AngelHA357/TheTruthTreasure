@tool
extends Node3D
# Piezas para armar las zonas del nivel con codigo: bloques, cilindros, agua, cuerdas, luces y marcas de inicio.
# Cada zona hereda de este script y pone su geometria en build(), en coordenadas del mundo
# (todas las zonas comparten el mismo origen, asi encajan entre si sin moverlas).
# Con @tool la geometria tambien se ve en el editor; no se guarda en la escena, se rehace al abrirla.
#
# Medidas que el personaje puede usar hoy (ver player/ y docs/movimiento.md, "Nivel de prueba"):
#   - subir de un salto a algo mas alto: hasta ~0.9 m
#   - borde para agarrarse y trepar: 2.0 a 3.2 m sobre donde saltas (2.4 a 2.8 es lo comodo)
#   - para subir encima del borde hacen falta ~0.9 m de fondo y ~1.9 m libres arriba
#   - techo a ~1.2 m sobre un borde: te puedes colgar pero no subir (obliga a moverte de lado)
#   - hueco con salto corriendo: hasta ~2.4 m; caminando ~0.8 m
#   - pendiente de mas de 45 grados: el personaje resbala

static var _mats := {}

func _ready():
	if Engine.is_editor_hint():
		for c in get_children():
			c.free()
	build()

func build():
	pass

# --- Piezas ---

# Bloque entre dos esquinas opuestas (en cualquier orden)
func blk(a: Vector3, b: Vector3, kind := "rock", solid := true) -> Node3D:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	return box((lo + hi) * 0.5, hi - lo, kind, Vector3.ZERO, solid)

# Bloque por centro y tamano, con giro opcional en grados
func box(pos: Vector3, size: Vector3, kind := "rock", rot := Vector3.ZERO, solid := true) -> Node3D:
	var m := BoxMesh.new()
	m.size = size
	var sh: Shape3D = null
	if solid:
		var s := BoxShape3D.new()
		s.size = size
		sh = s
	return _piece(m, sh, pos, rot, kind)

func cyl(pos: Vector3, r: float, h: float, kind := "stone", rot := Vector3.ZERO, solid := true, r_top := -1.0) -> Node3D:
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = r if r_top < 0.0 else r_top
	m.height = h
	m.radial_segments = 12
	m.rings = 1
	var sh: Shape3D = null
	if solid:
		var s := CylinderShape3D.new()
		s.radius = r
		s.height = h
		sh = s
	return _piece(m, sh, pos, rot, kind)

# Agua (solo se ve; todavia no hay nado)
func water(a: Vector3, b: Vector3) -> Node3D:
	return blk(a, b, "water", false)

# Cuerda que cuelga desde un punto (solo se ve; todavia no se puede trepar por cuerdas)
func rope(top: Vector3, length: float) -> Node3D:
	return cyl(top - Vector3.UP * length * 0.5, 0.035, length, "rope", Vector3.ZERO, false)

# Cuerda tendida entre dos puntos (solo se ve)
func rope_between(a: Vector3, b: Vector3) -> Node3D:
	var d := b - a
	var mi := cyl(Vector3.ZERO, 0.035, d.length(), "rope", Vector3.ZERO, false)
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	mi.transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)
	return mi

# Raiz o tronco entre dos puntos (solo se ve)
func root_between(a: Vector3, b: Vector3, r := 0.12) -> Node3D:
	var n := rope_between(a, b)
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = r * 0.6
	m.height = (b - a).length()
	m.radial_segments = 7
	(n as MeshInstance3D).mesh = m
	(n as MeshInstance3D).material_override = mat("root")
	return n

# Piedras sueltas de adorno (no estorban al caminar). Posiciones fijas por semilla.
func rubble(center: Vector3, spread: Vector2, count: int, seed_n: int, kind := "rock"):
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	for i in count:
		var s := rng.randf_range(0.15, 0.45)
		var p := center + Vector3(rng.randf_range(-spread.x, spread.x), s * 0.3, rng.randf_range(-spread.y, spread.y))
		box(p, Vector3(s, s * 0.7, s * rng.randf_range(0.7, 1.3)), kind,
			Vector3(rng.randf_range(-20, 20), rng.randf_range(0, 180), rng.randf_range(-20, 20)), false)

# Pino sencillo
func pine(base: Vector3, h := 6.0):
	cyl(base + Vector3.UP * h * 0.2, 0.18, h * 0.4, "wood", Vector3.ZERO, true)
	cyl(base + Vector3.UP * h * 0.5, h * 0.22, h * 0.55, "leaves", Vector3.ZERO, false, 0.0)
	cyl(base + Vector3.UP * h * 0.78, h * 0.15, h * 0.42, "leaves", Vector3.ZERO, false, 0.0)

func lamp(pos: Vector3, color := Color(1.0, 0.75, 0.45), energy := 2.0, range_m := 9.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = range_m
	add_child(l)
	return l

# Punto de inicio de una zona (teclas 1-6 y R, ver montana.gd). yaw en grados: 0 mira a -Z, -90 a +X.
func spawn(zone: int, pos: Vector3, yaw_deg := 0.0):
	var m := Marker3D.new()
	m.name = "Inicio%d" % zone
	m.position = pos
	m.rotation_degrees = Vector3(0, yaw_deg, 0)
	m.set_meta("zona", zone)
	m.add_to_group("spawn")
	add_child(m)

func _piece(mesh: Mesh, shape: Shape3D, pos: Vector3, rot: Vector3, kind: String) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(kind)
	var root: Node3D = mi
	if shape:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(mi)
		body.add_child(cs)
		root = body
	root.position = pos
	root.rotation_degrees = rot
	add_child(root)
	return root

# --- Materiales (compartidos entre zonas) ---

func mat(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var m := StandardMaterial3D.new()
	match kind:
		"rock":
			_tex(m, Color(0.33, 0.31, 0.27), Color(0.49, 0.45, 0.40), 0.05, 1)
		"rock_dark":
			_tex(m, Color(0.21, 0.20, 0.19), Color(0.32, 0.30, 0.28), 0.06, 2)
		"rock_wet":
			_tex(m, Color(0.14, 0.15, 0.15), Color(0.25, 0.26, 0.26), 0.06, 3, 0.3, 0.35)
		"moss":
			_tex(m, Color(0.14, 0.23, 0.08), Color(0.26, 0.36, 0.14), 0.08, 4)
		"grass":
			_tex(m, Color(0.13, 0.20, 0.08), Color(0.22, 0.30, 0.13), 0.05, 5, 0.12)
		"stone":
			_tex(m, Color(0.50, 0.45, 0.36), Color(0.64, 0.58, 0.47), 0.07, 6)
		"stone_dark":
			_tex(m, Color(0.33, 0.30, 0.25), Color(0.45, 0.41, 0.34), 0.07, 7)
		"wood":
			_tex(m, Color(0.28, 0.19, 0.10), Color(0.42, 0.29, 0.17), 0.12, 8, 0.5)
		"wood_old":
			_tex(m, Color(0.30, 0.27, 0.22), Color(0.43, 0.39, 0.32), 0.12, 9, 0.5)
		"root":
			_tex(m, Color(0.25, 0.18, 0.11), Color(0.36, 0.26, 0.17), 0.1, 10)
		"leaves":
			_tex(m, Color(0.07, 0.16, 0.08), Color(0.13, 0.25, 0.12), 0.1, 11)
		"metal":
			_tex(m, Color(0.22, 0.36, 0.31), Color(0.33, 0.48, 0.41), 0.09, 12, 0.3, 0.5)
			m.metallic = 0.6
		"rope":
			m.albedo_color = Color(0.62, 0.52, 0.34)
			m.roughness = 1.0
		"water":
			m.albedo_color = Color(0.10, 0.30, 0.38, 0.62)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.05
			m.metallic_specular = 0.9
		"foam":
			m.albedo_color = Color(0.86, 0.92, 0.97, 0.72)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.emission_enabled = true
			m.emission = Color(0.25, 0.3, 0.35)
			m.roughness = 0.3
		"gold":
			m.albedo_color = Color(0.95, 0.72, 0.25)
			m.metallic = 1.0
			m.roughness = 0.25
			m.emission_enabled = true
			m.emission = Color(0.45, 0.3, 0.05)
		_:
			m.albedo_color = Color(1, 0, 1)
	_mats[kind] = m
	return m

func _tex(m: StandardMaterial3D, a: Color, b: Color, freq: float, seed_n: int, scale := 0.3, rough := 0.95):
	m.albedo_texture = _noise(freq, a, b, false, seed_n)
	m.normal_enabled = true
	m.normal_texture = _noise(freq * 4.0, a, b, true, seed_n + 50)
	m.normal_scale = 0.5
	m.roughness = rough
	# Triplanar en coordenadas del mundo: la textura no se estira en bloques de distinto tamano
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale

func _noise(freq: float, a: Color, b: Color, normal: bool, seed_n: int) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = freq
	n.fractal_octaves = 5
	n.seed = seed_n
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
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
