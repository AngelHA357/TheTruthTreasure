extends RefCounted
# Armas armadas con codigo (cajas y cilindros). El canon apunta hacia -Z y el origen queda en la empunadura.
# Cada funcion devuelve el nodo del arma; la boca del canon es el hijo "Muzzle".

static func _mat(c: Color, metal := 0.6, rough := 0.45) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m

static func _box(p: Node3D, pos: Vector3, size: Vector3, m: Material, rot := Vector3.ZERO):
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	p.add_child(mi)

static func _cyl(p: Node3D, pos: Vector3, r: float, h: float, m: Material):
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 10
	mi.mesh = c
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = Vector3(90, 0, 0)
	p.add_child(mi)

static func _muzzle(p: Node3D, pos: Vector3):
	var m := Marker3D.new()
	m.name = "Muzzle"
	m.position = pos
	p.add_child(m)

# Pistola (unos 20 cm de largo)
static func pistol() -> Node3D:
	var g := Node3D.new()
	g.name = "Pistola"
	var steel := _mat(Color(0.16, 0.16, 0.17), 0.8, 0.35)
	var grip := _mat(Color(0.1, 0.08, 0.07), 0.0, 0.8)
	_box(g, Vector3(0, 0.045, -0.06), Vector3(0.032, 0.035, 0.2), steel)        # corredera
	_box(g, Vector3(0, 0.018, -0.04), Vector3(0.028, 0.025, 0.15), steel)       # armazon
	_box(g, Vector3(0, -0.03, 0.01), Vector3(0.03, 0.1, 0.045), grip, Vector3(-14, 0, 0))   # empunadura
	_box(g, Vector3(0, -0.005, -0.03), Vector3(0.006, 0.03, 0.04), steel)       # guardamonte
	_cyl(g, Vector3(0, 0.045, -0.165), 0.008, 0.02, steel)
	_muzzle(g, Vector3(0, 0.045, -0.18))
	return g

# Rifle de los enemigos (unos 85 cm)
static func rifle() -> Node3D:
	var g := Node3D.new()
	g.name = "Rifle"
	var steel := _mat(Color(0.14, 0.14, 0.15), 0.8, 0.4)
	var wood := _mat(Color(0.32, 0.2, 0.11), 0.0, 0.7)
	_box(g, Vector3(0, 0.03, -0.12), Vector3(0.045, 0.07, 0.36), steel)         # cajon de mecanismos
	_box(g, Vector3(0, 0.02, -0.38), Vector3(0.05, 0.05, 0.24), wood)           # guardamanos
	_cyl(g, Vector3(0, 0.045, -0.6), 0.012, 0.36, steel)                        # canon
	_box(g, Vector3(0, -0.03, 0.17), Vector3(0.045, 0.09, 0.26), wood, Vector3(8, 0, 0))   # culata
	_box(g, Vector3(0, -0.06, -0.02), Vector3(0.035, 0.09, 0.04), wood, Vector3(-15, 0, 0)) # empunadura
	_box(g, Vector3(0, -0.06, -0.12), Vector3(0.03, 0.12, 0.05), steel, Vector3(10, 0, 0))  # cargador
	_muzzle(g, Vector3(0, 0.045, -0.79))
	return g

# Sonido de disparo generado: un golpe grave mas ruido que se apaga rapido
static func shot_sound(seed_n := 1) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.35)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lerp(lp, noise, 0.35)
		var v := lp * exp(-t * 18.0) * 0.9 + sin(t * TAU * 70.0) * exp(-t * 25.0) * 0.7
		data.encode_s16(i * 2, int(clamp(v, -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	return s

# Trazo de la bala: una linea brillante que se borra en un instante
static func tracer(world: Node, a: Vector3, b: Vector3, color := Color(1.0, 0.85, 0.5)):
	var dist := a.distance_to(b)
	if dist < 0.05:
		return
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.008
	c.bottom_radius = 0.008
	c.height = dist
	c.radial_segments = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	c.material = m
	mi.mesh = c
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	var mid := (a + b) * 0.5
	var dir := (b - a).normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(dir, up) * Basis(Vector3.RIGHT, PI * 0.5), mid)
	var t := mi.create_tween()
	t.tween_property(m, "albedo_color:a", 0.0, 0.08)
	t.tween_callback(mi.queue_free)

# Chispas y destello donde pega la bala
static func impact(world: Node, p: Vector3, n: Vector3, blood := false):
	var part := CPUParticles3D.new()
	part.one_shot = true
	part.emitting = false
	part.amount = 10
	part.lifetime = 0.35
	part.explosiveness = 1.0
	part.direction = n
	part.spread = 40.0
	part.initial_velocity_min = 1.0
	part.initial_velocity_max = 3.0
	part.gravity = Vector3(0, -6, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.03)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(0.55, 0.05, 0.03) if blood else Color(1.0, 0.8, 0.45)
	q.material = m
	part.mesh = q
	world.add_child(part)
	part.global_position = p + n * 0.02
	part.emitting = true
	world.get_tree().create_timer(1.0).timeout.connect(part.queue_free)

# Fogonazo en la boca del canon
static func flash(muzzle: Node3D):
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.4)
	l.light_energy = 3.0
	l.omni_range = 4.0
	muzzle.add_child(l)
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.04
	s.height = 0.08
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.85, 0.5)
	s.material = m
	mi.mesh = s
	muzzle.add_child(mi)
	muzzle.get_tree().create_timer(0.05).timeout.connect(func():
		l.queue_free()
		mi.queue_free())
