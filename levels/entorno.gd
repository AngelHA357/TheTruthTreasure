@tool
extends "res://levels/level_kit.gd"
# Entorno del nivel: cielo, sol, niebla y el terreno de montana que rodea todo el camino.
# El terreno esta bajo (a la altura del piso de cada zona) dentro de los rectangulos donde se juega
# y sube rapido fuera de ellos, asi el mundo se cierra alrededor del nivel y no se ve nada plano.
# Mas lejos hay una corona de montanas altas que se pierden en la niebla.

# [x0, x1, z0, z1, altura del piso]
const AREAS := [
	[-10, 10, 12, -34, 0.0],      # 1 entrada
	[-7, 10, -34, -66, 0.0],      # 2 valle al pie de los acantilados
	[-4, 8, -66, -100, 0.0],      # 3 barranco del puente
	[-10, 10, -99, -132, 0.0],    # 4 templo
	[8, 34, -106, -147, 0.0],     # 5 poza de la cascada
	[36, 50.5, -106, -147, 11.6], # 5 macizo detras de la cascada (arriba a 12 m)
	[33, 41, -121.5, -128.5, 0.0], # 5 tunel detras de la cascada
	[40, 46, -118, -132, 0.0],    # 5 cueva abierta
	[30, 50.5, -146, -183, 11.6], # 6 meseta del observatorio
]
const STEP := 3.0
const X0 := -170.0
const X1 := 220.0
const Z0 := 110.0
const Z1 := -340.0

var _n: FastNoiseLite
var _n2: FastNoiseLite

func build():
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.3, 0.46, 0.66)
	sm.sky_horizon_color = Color(0.7, 0.73, 0.75)
	sm.ground_horizon_color = Color(0.55, 0.57, 0.56)
	sm.ground_bottom_color = Color(0.3, 0.3, 0.3)
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.85
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled = true
	e.glow_enabled = true
	e.glow_intensity = 0.4
	e.fog_enabled = true
	e.fog_light_color = Color(0.64, 0.69, 0.73)
	e.fog_density = 0.0045
	e.fog_aerial_perspective = 0.5
	e.fog_sky_affect = 0.6
	e.fog_height = 6.0
	e.fog_height_density = 0.02
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 110.0
	add_child(sun)
	_n = FastNoiseLite.new()
	_n.seed = 7
	_n.frequency = 0.012
	_n.fractal_octaves = 5
	_n2 = FastNoiseLite.new()
	_n2.seed = 8
	_n2.frequency = 0.06
	_n2.fractal_octaves = 3
	_terrain()
	_far_peaks()
	_trees()

# Altura del terreno en (x, z)
func height(x: float, z: float) -> float:
	var h := 1e9
	for a in AREAS:
		var dx := maxf(maxf(a[0] - x, x - a[1]), 0.0)
		var dz := maxf(maxf(a[3] - z, z - a[2]), 0.0)
		var d := sqrt(dx * dx + dz * dz)
		var mountain := 26.0 + 34.0 * (_n.get_noise_2d(x, z) * 0.5 + 0.5)
		var rise := mountain * smoothstep(1.5, 24.0, d) + 4.0 * smoothstep(0.0, 6.0, d) * (_n2.get_noise_2d(x, z) * 0.5 + 0.5)
		h = minf(h, a[4] + rise)
	# Mas lejos, mas alto
	var far := Vector2(x - 20.0, (z + 85.0) * 0.7).length()
	h += 50.0 * smoothstep(120.0, 220.0, far)
	# Piso un poco irregular
	h += 0.25 * (_n2.get_noise_2d(x * 3.0, z * 3.0) * 0.5 + 0.5)
	return h

func _terrain():
	var nx := int((X1 - X0) / STEP) + 1
	var nz := int((Z0 - Z1) / STEP) + 1
	var verts := PackedVector3Array()
	verts.resize(nx * nz)
	for j in nz:
		for i in nx:
			var x := X0 + i * STEP
			var z := Z0 - j * STEP
			verts[j * nx + i] = Vector3(x, height(x, z), z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nz - 1:
		for i in nx - 1:
			var a := verts[j * nx + i]
			var b := verts[j * nx + i + 1]
			var c := verts[(j + 1) * nx + i]
			var d := verts[(j + 1) * nx + i + 1]
			# Orden horario visto desde arriba: la cara mira hacia arriba (se ve y se pisa)
			st.add_vertex(a)
			st.add_vertex(c)
			st.add_vertex(b)
			st.add_vertex(b)
			st.add_vertex(c)
			st.add_vertex(d)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _terrain_mat()
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(mi)
	body.add_child(cs)
	add_child(body)

func _terrain_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform sampler2D grass_t : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_t : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_t : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 bl = pow(abs(wnrm), vec3(4.0));
	bl /= dot(bl, vec3(1.0));
	vec3 r = texture(rock_t, wpos.zy * 0.05).rgb * bl.x + texture(rock_t, wpos.xz * 0.05).rgb * bl.y + texture(rock_t, wpos.xy * 0.05).rgb * bl.z;
	vec3 r2 = texture(rock_t, wpos.xz * 0.011 + 0.3).rgb;
	r = mix(r, r2, 0.35);
	vec3 g = texture(grass_t, wpos.xz * 0.04).rgb;
	vec3 dd = texture(dirt_t, wpos.xz * 0.07).rgb;
	g = mix(g, dd, smoothstep(0.55, 0.75, texture(dirt_t, wpos.xz * 0.008).r * 1.6));
	float k = smoothstep(0.7, 0.85, wnrm.y);
	// Nieve en lo mas alto
	float snow = smoothstep(62.0, 75.0, wpos.y + texture(dirt_t, wpos.xz * 0.02).r * 8.0) * smoothstep(0.55, 0.8, wnrm.y);
	ALBEDO = mix(mix(r, g, k), vec3(0.9, 0.92, 0.95), snow);
	ROUGHNESS = 0.95;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("grass_t", (mat("grass") as StandardMaterial3D).albedo_texture)
	m.set_shader_parameter("rock_t", (mat("rock") as StandardMaterial3D).albedo_texture)
	m.set_shader_parameter("dirt_t", (mat("dirt") as StandardMaterial3D).albedo_texture)
	return m

# Corona de montanas lejanas que se pierden en la niebla
func _far_peaks():
	for i in 22:
		var a := i / 22.0 * TAU
		var r := 330.0 + 40.0 * sin(i * 2.7)
		var p := Vector3(20.0 + cos(a) * r, -10.0, -85.0 + sin(a) * r * 0.85)
		var s := Vector3(130.0 + 30.0 * sin(i * 1.3), 150.0 + 70.0 * cos(i * 2.1), 120.0)
		var mi := MeshInstance3D.new()
		mi.mesh = rock_mesh(i % 6)
		mi.material_override = _peak_mat()
		mi.scale = s * 0.5
		mi.position = p
		mi.rotation_degrees = Vector3(0, i * 47.0, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

var _peak_m: StandardMaterial3D
func _peak_mat() -> StandardMaterial3D:
	if _peak_m == null:
		_peak_m = (mat("rock") as StandardMaterial3D).duplicate()
		_peak_m.uv1_scale = Vector3.ONE * 0.01
		_peak_m.detail_enabled = false
	return _peak_m

# Pinos en las laderas (solo donde el terreno no es muy empinado y lejos del camino)
func _trees():
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var placed := 0
	var tries := 0
	while placed < 140 and tries < 3000:
		tries += 1
		var x := rng.randf_range(-70, 110)
		var z := rng.randf_range(40, -230)
		if _near_area(x, z, 6.0):
			continue
		var h := height(x, z)
		var slope := (Vector2(height(x + 1.5, z) - h, height(x, z + 1.5) - h)).length() / 1.5
		if slope > 0.7 or h > 58.0:
			continue
		pine(Vector3(x, h - 0.3, z), rng.randf_range(6.0, 11.0))
		placed += 1

func _near_area(x: float, z: float, margin: float) -> bool:
	for a in AREAS:
		if x > a[0] - margin and x < a[1] + margin and z < a[2] + margin and z > a[3] - margin:
			return true
	return false
