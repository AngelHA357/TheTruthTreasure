@tool
extends Node3D
# Piezas para armar las zonas del nivel con codigo: roca, piedra tallada, madera, agua, cuerdas,
# plantas y marcas de inicio. Todo (mallas y texturas) se genera aqui, sin archivos externos.
# Cada zona hereda de este script y pone su geometria en build(), en coordenadas del mundo
# (todas las zonas comparten el mismo origen, asi encajan entre si sin moverlas).
# Con @tool la geometria tambien se ve en el editor; no se guarda en la escena, se rehace al abrirla.
#
# Regla del nivel: todo lo que se ve tiene colision (menos agua, cascada, cuerdas y pasto).
#   - solid = true  -> capa 1: lo que el personaje pisa o agarra (cajas exactas; el detector de bordes
#                      solo mira esta capa)
#   - solid = false -> capa 2 (adorno): rocas, molduras, escombros, raices... el personaje choca con
#                      ellos, pero no cuentan como bordes ni estorban a los sensores
const LAYER_PLAY := 1
const LAYER_DECOR := 2
const NO_COLLIDE := ["water", "foam", "rope", "grass_blade"]
# Medidas que el personaje puede usar hoy (ver docs/movimiento.md, "Nivel de prueba"):
#   - subir de un salto a algo mas alto: hasta ~0.9 m
#   - borde para agarrarse y trepar: 2.0 a 3.2 m sobre donde saltas (2.4 a 2.8 es lo comodo)
#   - para subir encima del borde hacen falta ~0.9 m de fondo y ~1.9 m libres arriba
#   - techo a ~1.2 m sobre un borde: te puedes colgar pero no subir (obliga a moverte de lado)
#   - hueco con salto corriendo: hasta ~2.4 m; caminando ~0.8 m
#   - pendiente de mas de 45 grados: el personaje resbala

static var _mats := {}
static var _rock_meshes := []
static var _blade_mesh: ArrayMesh

func _ready():
	if Engine.is_editor_hint():
		for c in get_children():
			c.free()
	build()

func build():
	pass

# =====================================================================
# Piezas basicas
# =====================================================================

# Bloque entre dos esquinas opuestas (en cualquier orden)
func blk(a: Vector3, b: Vector3, kind := "rock", solid := true) -> Node3D:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	return box((lo + hi) * 0.5, hi - lo, kind, Vector3.ZERO, solid)

# Bloque por centro y tamano, con giro opcional en grados
func box(pos: Vector3, size: Vector3, kind := "rock", rot := Vector3.ZERO, solid := true) -> Node3D:
	var m := BoxMesh.new()
	m.size = size
	var s := BoxShape3D.new()
	s.size = size
	return _piece(m, s, pos, rot, kind, solid)

func cyl(pos: Vector3, r: float, h: float, kind := "stone", rot := Vector3.ZERO, solid := true, r_top := -1.0, seg := 14) -> Node3D:
	var m := CylinderMesh.new()
	m.bottom_radius = r
	m.top_radius = r if r_top < 0.0 else r_top
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	var sh: Shape3D
	if absf(m.top_radius - r) > 0.001:
		sh = m.create_convex_shape()    # cono o tronco: forma con la misma punta
	else:
		var s := CylinderShape3D.new()
		s.radius = r
		s.height = h
		sh = s
	return _piece(m, sh, pos, rot, kind, solid)

# Agua de poca profundidad (solo se ve; todavia no hay nado)
func water(a: Vector3, b: Vector3) -> Node3D:
	return blk(a, b, "water", false)

# Cilindro entre dos puntos (cuerdas, raices, vigas, troncos)
func stick(a: Vector3, b: Vector3, r: float, kind: String, r_end := -1.0, solid := false) -> Node3D:
	var d := b - a
	var n := cyl(Vector3.ZERO, r, d.length(), kind, Vector3.ZERO, solid, r_end, 8)
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	n.transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)
	return n

func rope(top: Vector3, length: float) -> Node3D:
	return stick(top, top - Vector3.UP * length, 0.03, "rope")

# Cuerda tendida entre dos puntos con una comba hacia abajo
func rope_between(a: Vector3, b: Vector3, sag := 0.0):
	if sag <= 0.0:
		stick(a, b, 0.03, "rope")
		return
	var prev := a
	for i in range(1, 7):
		var t := i / 6.0
		var p := a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
		stick(prev, p, 0.03, "rope")
		prev = p

func root_between(a: Vector3, b: Vector3, r := 0.12):
	# Raiz con un par de curvas suaves (fijas, no al azar)
	var mid := a.lerp(b, 0.5) + Vector3(0.15 * sin(a.x + b.z), 0.0, 0.15 * cos(a.z + b.x))
	stick(a, mid, r, "root", r * 0.85)
	stick(mid, b, r * 0.85, "root", r * 0.55)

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

# =====================================================================
# Piezas compuestas (cosas que existen en el mundo)
# =====================================================================

# Bloque de roca natural: la caja que se pisa con textura de roca, y rocas en las caras de los lados
# (por debajo del borde de arriba, para no tapar los agarres)
func rock_block(a: Vector3, b: Vector3, kind := "rock", dress := true, seed_n := 0) -> Node3D:
	var n := blk(a, b, kind)
	if dress:
		_dress_sides(a, b, kind, seed_n if seed_n != 0 else int(absf(a.x * 7.0 + a.z * 13.0 + b.y * 3.0)))
	return n

func _dress_sides(a: Vector3, b: Vector3, kind: String, seed_n: int):
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var h := hi.y - lo.y
	var top := hi.y - 0.45
	if top - lo.y < 0.5:
		return
	# Una o dos rocas por cada 3 m de cara, a distintas alturas, metidas en la pared
	var faces := [[Vector3(1, 0, 0), hi.x, lo.z, hi.z], [Vector3(-1, 0, 0), lo.x, lo.z, hi.z],
			[Vector3(0, 0, 1), hi.z, lo.x, hi.x], [Vector3(0, 0, -1), lo.z, lo.x, hi.x]]
	for f in faces:
		var nrm: Vector3 = f[0]
		var span: float = f[3] - f[2]
		var count := int(clamp(span * h / 9.0, 1, 10))
		for i in count:
			var s := rng.randf_range(0.5, 1.0) * minf(1.6, minf(span, h) * 0.45 + 0.3)
			var t: float = rng.randf_range(f[2] + s * 0.4, f[3] - s * 0.4) if span > s else (f[2] + f[3]) * 0.5
			var y := rng.randf_range(lo.y + s * 0.3, maxf(lo.y + s * 0.3, top - s * 0.55))
			var p := Vector3(f[1], y, t) if nrm.x != 0.0 else Vector3(t, y, f[1])
			p += nrm * (s * 0.02)
			rock(p, Vector3(s, s * rng.randf_range(0.6, 1.0), s * rng.randf_range(0.7, 1.2)),
				Vector3(rng.randf_range(-15, 15), rng.randf_range(0, 360), rng.randf_range(-15, 15)), rng.randi() % 6, kind)

# Roca suelta con forma natural (malla deformada). Solo se ve, salvo solid = true (escala pareja).
func rock(pos: Vector3, size: Vector3, rot := Vector3.ZERO, variant := 0, kind := "rock", solid := false) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = rock_mesh(variant)
	mi.material_override = mat(kind)
	mi.scale = size * 0.5
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_PLAY if solid else LAYER_DECOR
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shp := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for v in _rock_points(variant):
		pts.append(v * size * 0.5)
	shp.points = pts
	cs.shape = shp
	body.add_child(mi)
	body.add_child(cs)
	var root: Node3D = body
	root.position = pos
	root.rotation_degrees = rot
	add_child(root)
	return root

# Escombro de piedras chicas (solo se ve; no estorba al caminar). Posiciones fijas por semilla.
func rubble(center: Vector3, spread: Vector2, count: int, seed_n: int, kind := "rock"):
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	for i in count:
		var s := rng.randf_range(0.12, 0.32)
		var p := center + Vector3(rng.randf_range(-spread.x, spread.x), s * 0.15, rng.randf_range(-spread.y, spread.y))
		if kind == "stone" or kind == "stone_dark":
			box(p, Vector3(s * 1.3, s * 0.6, s * rng.randf_range(0.7, 1.1)), kind,
				Vector3(rng.randf_range(-12, 12), rng.randf_range(0, 180), rng.randf_range(-12, 12)), false)
		else:
			rock(p, Vector3(s, s * 0.7, s * rng.randf_range(0.8, 1.3)), Vector3(0, rng.randf_range(0, 360), 0), rng.randi() % 6, kind)

# Pilar o muro de piedra tallada, con zocalo y moldura arriba (la moldura queda bajo el borde)
func pier(a: Vector3, b: Vector3, kind := "stone", trim := true) -> Node3D:
	var n := blk(a, b, kind)
	if trim:
		var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
		var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
		var c := (lo + hi) * 0.5
		var sz := hi - lo
		if sz.y > 1.2:
			box(Vector3(c.x, lo.y + 0.18, c.z), Vector3(sz.x + 0.16, 0.36, sz.z + 0.16), "stone_dark", Vector3.ZERO, false)
			box(Vector3(c.x, hi.y - 0.22, c.z), Vector3(sz.x + 0.1, 0.2, sz.z + 0.1), "stone_dark", Vector3.ZERO, false)
	return n

# Columna redonda: basa, fuste y capitel. broken_at < 1 la deja rota a esa fraccion de alto.
func column(base: Vector3, h: float, r := 0.42, solid := true, broken_at := 1.0):
	var hh := h * broken_at
	box(base + Vector3(0, 0.15, 0), Vector3(r * 2.6, 0.3, r * 2.6), "stone_dark", Vector3.ZERO, solid)
	cyl(base + Vector3(0, 0.38, 0), r * 1.2, 0.16, "stone", Vector3.ZERO, false)
	var shaft := hh - 0.3
	cyl(base + Vector3(0, 0.3 + shaft * 0.5, 0), r, shaft, "stone_col", Vector3.ZERO, solid, r * 0.92, 16)
	if broken_at >= 1.0:
		cyl(base + Vector3(0, h - 0.25, 0), r * 0.95, 0.2, "stone", Vector3.ZERO, false, r * 1.25)
		box(base + Vector3(0, h - 0.05, 0), Vector3(r * 2.7, 0.2, r * 2.7), "stone_dark", Vector3.ZERO, solid)
	else:
		# Corte irregular arriba
		box(base + Vector3(0.05, hh - 0.1, 0.0), Vector3(r * 1.7, 0.2, r * 1.6), "stone_col", Vector3(4, 30, -3), false)

# Tambor de columna tirado (cilindro acostado)
func fallen_column(center: Vector3, length: float, r: float, yaw_deg: float, solid := true) -> Node3D:
	var n := cyl(center, r, length, "stone_col", Vector3(0, yaw_deg, 90), solid, -1.0, 16)
	return n

# Arco de piedra (dovelas) en el plano que mira a 'facing' (grados de giro en Y)
func arch(center: Vector3, radius: float, width: float, depth: float, yaw_deg := 0.0, from_deg := 0.0, to_deg := 180.0, solid := false):
	var steps := 9
	var yaw := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	for i in steps:
		var a0 := deg_to_rad(lerp(from_deg, to_deg, (i + 0.08) / float(steps)))
		var a1 := deg_to_rad(lerp(from_deg, to_deg, (i + 0.92) / float(steps)))
		var am := (a0 + a1) * 0.5
		var seg := 2.0 * (radius + width * 0.5) * sin((a1 - a0) * 0.5)
		var local := Vector3(cos(am), sin(am), 0) * (radius + width * 0.5)
		box(center + yaw * local, Vector3(seg, width, depth), "stone", Vector3(0, yaw_deg, rad_to_deg(am) - 90.0), solid)

# Tablero de tablas de madera (la caja que se pisa + tablas que se ven). along_z: tablas cruzadas.
func plank_deck(x0: float, x1: float, z0: float, z1: float, top: float, seed_n := 1):
	blk(Vector3(x0, top - 0.2, z0), Vector3(x1, top - 0.06, z1), "wood_dark")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var zz := maxf(z0, z1)
	var zend := minf(z0, z1)
	while zz > zend + 0.05:
		var w := minf(rng.randf_range(0.22, 0.3), zz - zend)
		var lx := rng.randf_range(-0.08, 0.0)
		var rx := rng.randf_range(0.0, 0.08)
		box(Vector3((x0 + x1) * 0.5 + (lx + rx) * 0.5, top - 0.03, zz - w * 0.5),
			Vector3(absf(x1 - x0) + rx - lx, 0.06, w - 0.025), "wood", Vector3(0, rng.randf_range(-1.5, 1.5), rng.randf_range(-0.6, 0.6)), false)
		zz -= w
	# Vigas de abajo
	for x in [minf(x0, x1) + 0.15, maxf(x0, x1) - 0.15]:
		box(Vector3(x, top - 0.32, (z0 + z1) * 0.5), Vector3(0.18, 0.24, absf(z1 - z0)), "wood_dark", Vector3.ZERO, false)

# Poste de madera
func post(base: Vector3, h: float, r := 0.14, solid := true):
	cyl(base + Vector3.UP * h * 0.5, r, h, "wood_dark", Vector3.ZERO, solid, r * 0.9, 8)

# Pasto (muchas hojas con MultiMesh) sobre un rectangulo a la altura y
func grass(a: Vector2, b: Vector2, y: float, density := 3.0, seed_n := 1):
	var area := absf(b.x - a.x) * absf(b.y - a.y)
	var count := int(area * density)
	if count <= 0:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = blade_mesh()
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	for i in count:
		var p := Vector3(rng.randf_range(a.x, b.x), y, rng.randf_range(a.y, b.y))
		var s := rng.randf_range(0.6, 1.3)
		var t := Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.7, 1.3), s)), p)
		mm.set_instance_transform(i, t)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat("grass_blade")
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

# Arbusto: rocas verdes redondeadas (hojas) a ras del suelo
func bush(pos: Vector3, s := 1.0, seed_n := 0):
	for i in 3:
		var o := Vector3(sin(seed_n + i * 2.1), 0.0, cos(seed_n * 1.3 + i * 2.1)) * 0.35 * s
		rock(pos + o + Vector3.UP * 0.3 * s, Vector3(0.9, 0.7, 0.9) * s * (1.0 - i * 0.15), Vector3(0, i * 70, 0), (seed_n + i) % 6, "leaves")

# Pino: tronco y capas de ramas
func pine(base: Vector3, h := 7.0):
	cyl(base + Vector3.UP * h * 0.25, 0.16 * h / 7.0, h * 0.5, "bark", Vector3.ZERO, true, 0.1 * h / 7.0, 8)
	var layers := 5
	for i in layers:
		var t := i / float(layers - 1)
		var r: float = lerp(1.9, 0.5, t) * h / 7.0
		var y: float = lerp(0.3, 0.86, t) * h
		cyl(base + Vector3(0, y, 0), r, h * 0.26, "leaves", Vector3(0, i * 37, 0), false, 0.0, 9)

# =====================================================================
# Mallas generadas
# =====================================================================

func rock_mesh(i: int) -> ArrayMesh:
	if _rock_meshes.is_empty():
		for k in 6:
			_rock_meshes.append(_make_rock(k))
	return _rock_meshes[i % 6]

static var _rock_pts := {}
func _rock_points(i: int) -> PackedVector3Array:
	i = i % 6
	if not _rock_pts.has(i):
		var shp := rock_mesh(i).create_convex_shape(true, true) as ConvexPolygonShape3D
		_rock_pts[i] = shp.points
	return _rock_pts[i]

func _make_rock(k: int) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 14
	sm.rings = 8
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var n := FastNoiseLite.new()
	n.seed = 100 + k
	n.frequency = 0.9
	n.fractal_octaves = 3
	# Planos de corte (caras planas de roca partida), fijos por variante
	var cuts := []
	for c in 3:
		var a := k * 1.7 + c * 2.3
		cuts.append(Vector3(cos(a) * sin(a * 0.7 + 1.0), cos(a * 0.7 + 1.0) * 0.6, sin(a) * sin(a * 0.7 + 1.0)).normalized())
	for i in verts.size():
		var v := verts[i]
		var d := 1.0 + 0.28 * n.get_noise_3dv(v * 1.4) + 0.08 * n.get_noise_3dv(v * 4.0)
		v *= d
		for c in cuts:
			var lim := 0.72
			var proj: float = v.dot(c)
			if proj > lim:
				v -= c * (proj - lim)
		v.y = maxf(v.y, -0.55)
		verts[i] = v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in idx:
		st.add_vertex(verts[i])
	st.generate_normals()
	return st.commit()

func blade_mesh() -> ArrayMesh:
	if _blade_mesh:
		return _blade_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 7:
		var a := k * 0.9
		var r := 0.06 + 0.05 * (k % 3)
		var base := Vector3(cos(a) * r, 0, sin(a) * r)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.025
		var tip := base * 2.2 + Vector3(0, 0.32 + 0.12 * (k % 3), 0)
		st.set_color(Color(0.12, 0.2, 0.06))
		st.add_vertex(base - side)
		st.add_vertex(base + side)
		st.set_color(Color(0.42, 0.52, 0.22))
		st.add_vertex(tip)
		st.set_color(Color(0.12, 0.2, 0.06))
		st.add_vertex(base + side)
		st.add_vertex(base - side)
		st.set_color(Color(0.42, 0.52, 0.22))
		st.add_vertex(tip)
	st.generate_normals()
	_blade_mesh = st.commit()
	return _blade_mesh

func _piece(mesh: Mesh, shape: Shape3D, pos: Vector3, rot: Vector3, kind: String, solid := true) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(kind)
	var root: Node3D = mi
	if shape and not kind in NO_COLLIDE:
		var body := StaticBody3D.new()
		body.collision_layer = LAYER_PLAY if solid else LAYER_DECOR
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(mi)
		body.add_child(cs)
		root = body
	root.position = pos
	root.rotation_degrees = rot
	add_child(root)
	return root

# =====================================================================
# Materiales (compartidos entre zonas, generados una vez)
# =====================================================================

func mat(kind: String) -> Material:
	if _mats.has(kind):
		return _mats[kind]
	var m: Material
	match kind:
		"rock":
			m = _rock_mat([Color(0.27, 0.25, 0.22), Color(0.40, 0.37, 0.33), Color(0.52, 0.49, 0.44), Color(0.36, 0.34, 0.30)], 1, 0.28)
		"rock_dark":
			m = _rock_mat([Color(0.17, 0.16, 0.15), Color(0.26, 0.25, 0.23), Color(0.33, 0.31, 0.29), Color(0.22, 0.21, 0.2)], 2, 0.28)
		"rock_wet":
			m = _rock_mat([Color(0.12, 0.13, 0.13), Color(0.19, 0.2, 0.2), Color(0.25, 0.27, 0.26), Color(0.16, 0.18, 0.17)], 3, 0.3, 0.32)
		"moss":
			m = _noise_mat([Color(0.12, 0.2, 0.06), Color(0.2, 0.31, 0.1), Color(0.28, 0.38, 0.14)], 4, 0.09, 0.5)
		"grass":
			m = _noise_mat([Color(0.14, 0.2, 0.08), Color(0.22, 0.29, 0.12), Color(0.3, 0.33, 0.18), Color(0.26, 0.24, 0.16)], 5, 0.04, 0.18)
		"dirt":
			m = _noise_mat([Color(0.24, 0.2, 0.15), Color(0.33, 0.28, 0.21), Color(0.28, 0.25, 0.2)], 13, 0.08, 0.3)
		"leaves":
			m = _noise_mat([Color(0.06, 0.13, 0.06), Color(0.1, 0.2, 0.08), Color(0.15, 0.25, 0.1)], 11, 0.2, 0.8)
		"bark":
			m = _noise_mat([Color(0.18, 0.13, 0.09), Color(0.27, 0.2, 0.14)], 14, 0.3, 1.0)
		"stone":
			m = _masonry_mat(Color(0.6, 0.55, 0.45), Color(0.32, 0.3, 0.26), 6, 8)
		"stone_dark":
			m = _masonry_mat(Color(0.42, 0.39, 0.33), Color(0.22, 0.21, 0.19), 7, 6)
		"stone_col":
			m = _noise_mat([Color(0.5, 0.46, 0.38), Color(0.6, 0.55, 0.46), Color(0.55, 0.5, 0.42)], 15, 0.12, 0.6)
		"wood":
			m = _wood_mat(Color(0.42, 0.3, 0.18), 8)
		"wood_dark":
			m = _wood_mat(Color(0.27, 0.19, 0.12), 9)
		"wood_old":
			m = _wood_mat(Color(0.42, 0.38, 0.32), 10)
		"root":
			m = _noise_mat([Color(0.2, 0.14, 0.09), Color(0.3, 0.22, 0.14), Color(0.25, 0.2, 0.13)], 16, 0.25, 0.9)
		"metal":
			var mm := _noise_mat([Color(0.2, 0.33, 0.28), Color(0.3, 0.45, 0.38), Color(0.4, 0.34, 0.22)], 12, 0.2, 0.8)
			mm.metallic = 0.6
			mm.roughness = 0.5
			m = mm
		"iron":
			var mi := StandardMaterial3D.new()
			mi.albedo_color = Color(0.16, 0.15, 0.14)
			mi.metallic = 0.85
			mi.roughness = 0.55
			m = mi
		"rope":
			var mr := StandardMaterial3D.new()
			mr.albedo_color = Color(0.55, 0.45, 0.3)
			mr.roughness = 1.0
			m = mr
		"grass_blade":
			var mg := StandardMaterial3D.new()
			mg.vertex_color_use_as_albedo = true
			mg.cull_mode = BaseMaterial3D.CULL_DISABLED
			mg.roughness = 0.9
			m = mg
		"water":
			m = _water_mat(false)
		"foam":
			m = _water_mat(true)
		"gold":
			var mo := StandardMaterial3D.new()
			mo.albedo_color = Color(0.95, 0.72, 0.25)
			mo.metallic = 1.0
			mo.roughness = 0.25
			mo.emission_enabled = true
			mo.emission = Color(0.35, 0.22, 0.04)
			m = mo
		_:
			var mx := StandardMaterial3D.new()
			mx.albedo_color = Color(1, 0, 1)
			m = mx
	_mats[kind] = m
	return m

func _triplanar(m: StandardMaterial3D, scale: float):
	# Triplanar en coordenadas del mundo: la textura no se estira en bloques de distinto tamano
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3.ONE * scale

func _rock_mat(colors: Array, seed_n: int, scale: float, rough := 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _noise_tex(0.035, colors, seed_n, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 6)
	m.normal_enabled = true
	m.normal_texture = _noise_tex(0.06, [], seed_n + 50, FastNoiseLite.TYPE_CELLULAR, 3, 9.0)
	m.normal_scale = 0.9
	m.roughness = rough
	m.detail_enabled = true
	m.detail_mask = _white()
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_albedo = _noise_tex(0.12, [Color(0.75, 0.75, 0.75), Color(1, 1, 1), Color(0.9, 0.9, 0.9)], seed_n + 80, FastNoiseLite.TYPE_SIMPLEX, 4)
	m.detail_normal = _noise_tex(0.18, [], seed_n + 90, FastNoiseLite.TYPE_SIMPLEX, 4, 5.0)
	_triplanar(m, scale)
	return m

func _noise_mat(colors: Array, seed_n: int, freq: float, scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _noise_tex(freq, colors, seed_n, FastNoiseLite.TYPE_SIMPLEX, 5)
	m.normal_enabled = true
	m.normal_texture = _noise_tex(freq * 3.0, [], seed_n + 50, FastNoiseLite.TYPE_SIMPLEX, 4, 5.0)
	m.normal_scale = 0.6
	m.roughness = 0.95
	_triplanar(m, scale)
	return m

# Piedra tallada: hileras de bloques de largo distinto con juntas, cada bloque de un tono un poco distinto
func _masonry_mat(base: Color, mortar: Color, seed_n: int, rows: int) -> StandardMaterial3D:
	var w := 512
	var alb := Image.create(w, w, false, Image.FORMAT_RGB8)
	var hgt := Image.create(w, w, false, Image.FORMAT_RGB8)
	alb.fill(mortar)
	hgt.fill(Color(0.15, 0.15, 0.15))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var rh := w / rows
	for r in rows:
		var x := -rng.randi_range(0, rh * 2)
		while x < w:
			var bw := rng.randi_range(int(rh * 1.2), int(rh * 2.6))
			var k := rng.randf_range(0.82, 1.12)
			var c := Color(base.r * k, base.g * k, base.b * k * rng.randf_range(0.95, 1.03))
			var hv := rng.randf_range(0.65, 0.95)
			_wrap_rect(alb, x + 3, r * rh + 3, bw - 6, rh - 6, c, w)
			_wrap_rect(hgt, x + 3, r * rh + 3, bw - 6, rh - 6, Color(hv, hv, hv), w)
			# Bisel: un poco mas bajo en la orilla del bloque
			_wrap_rect(hgt, x + 8, r * rh + 8, bw - 16, rh - 16, Color(hv + 0.05, hv + 0.05, hv + 0.05), w)
			x += bw
	hgt.bump_map_to_normal_map(6.0)
	alb.generate_mipmaps()
	hgt.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(alb)
	m.normal_enabled = true
	m.normal_texture = ImageTexture.create_from_image(hgt)
	m.normal_scale = 1.0
	m.roughness = 0.9
	m.detail_enabled = true
	m.detail_mask = _white()
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_albedo = _noise_tex(0.05, [Color(0.7, 0.7, 0.68), Color(1, 1, 1), Color(0.85, 0.86, 0.8)], seed_n + 80, FastNoiseLite.TYPE_SIMPLEX, 5)
	m.detail_normal = _noise_tex(0.2, [], seed_n + 90, FastNoiseLite.TYPE_SIMPLEX, 4, 4.0)
	_triplanar(m, 0.28)
	return m

# Madera: tablas con vetas (las vetas van a lo largo de X en la textura)
func _wood_mat(base: Color, seed_n: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var n := FastNoiseLite.new()
	n.seed = seed_n
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = 0.02
	n.fractal_octaves = 3
	var w := 256
	var img := Image.create(w, w, false, Image.FORMAT_RGB8)
	var hg := Image.create(w, w, false, Image.FORMAT_RGB8)
	for y in w:
		for x in w:
			# Vetas: ruido estirado a lo largo de x
			var v := n.get_noise_2d(x * 0.08, y * 2.2) * 0.5 + 0.5
			var k := 0.75 + 0.35 * v
			img.set_pixel(x, y, Color(base.r * k, base.g * k, base.b * k))
			hg.set_pixel(x, y, Color(v, v, v))
	hg.bump_map_to_normal_map(2.0)
	img.generate_mipmaps()
	hg.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.normal_enabled = true
	m.normal_texture = ImageTexture.create_from_image(hg)
	m.roughness = 0.88
	_triplanar(m, 0.6)
	return m

func _water_mat(fall: bool) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, depth_draw_always;
uniform vec4 tint : source_color;
uniform sampler2D n1 : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam : filter_linear_mipmap, repeat_enable;
uniform bool fall;
void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (fall) {
		vec2 uv = vec2(w.z * 0.35, w.y * 0.12 + TIME * 0.9);
		float f = texture(foam, uv).r;
		float f2 = texture(foam, uv * 2.3 + vec2(0.3, TIME * 0.6)).r;
		ALBEDO = mix(tint.rgb, vec3(0.95), clamp(f * 0.8 + f2 * 0.5, 0.0, 1.0));
		ALPHA = clamp(0.45 + f * 0.5, 0.0, 0.92);
		NORMAL_MAP = texture(n1, uv * 1.5).rgb;
		ROUGHNESS = 0.3;
	} else {
		vec2 uv = w.xz * 0.12;
		vec3 a = texture(n1, uv + TIME * vec2(0.012, 0.007)).rgb;
		vec3 b = texture(n1, uv * 1.9 - TIME * vec2(0.009, 0.015)).rgb;
		NORMAL_MAP = normalize(mix(a, b, 0.5));
		ALBEDO = tint.rgb;
		ALPHA = tint.a;
		ROUGHNESS = 0.03;
		SPECULAR = 0.7;
	}
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tint", Color(0.85, 0.9, 0.95, 1.0) if fall else Color(0.08, 0.24, 0.27, 0.72))
	m.set_shader_parameter("n1", _noise_tex(0.03, [], 70, FastNoiseLite.TYPE_SIMPLEX, 4, 3.0))
	m.set_shader_parameter("foam", _noise_tex(0.05, [Color(0, 0, 0), Color(1, 1, 1)], 71, FastNoiseLite.TYPE_CELLULAR, 3))
	m.set_shader_parameter("fall", fall)
	return m

# Textura de ruido. colors vacio = mapa de normales con esa fuerza (bump).
func _noise_tex(freq: float, colors: Array, seed_n: int, type: int, octaves: int, bump := 0.0) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = type
	n.frequency = freq
	n.fractal_octaves = octaves
	n.seed = seed_n
	if type == FastNoiseLite.TYPE_CELLULAR:
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.noise = n
	t.generate_mipmaps = true
	if colors.is_empty():
		t.as_normal_map = true
		t.bump_strength = bump
	else:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array()
		g.colors = PackedColorArray()
		for i in colors.size():
			g.add_point(i / float(maxi(colors.size() - 1, 1)), colors[i])
		t.color_ramp = g
	return t

func _wrap_rect(img: Image, x: int, y: int, w: int, h: int, c: Color, size: int):
	if w <= 0 or h <= 0:
		return
	x = posmod(x, size)
	var w1 := mini(w, size - x)
	img.fill_rect(Rect2i(x, y, w1, h), c)
	if w1 < w:
		img.fill_rect(Rect2i(0, y, w - w1, h), c)

static var _white_tex: ImageTexture
func _white() -> ImageTexture:
	if _white_tex == null:
		var i := Image.create(4, 4, false, Image.FORMAT_RGB8)
		i.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(i)
	return _white_tex
