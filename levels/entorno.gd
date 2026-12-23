@tool
extends "res://levels/level_kit.gd"
# Entorno comun del nivel: cielo, sol, niebla, el valle (suelo a 0 m) y montanas de fondo.

func build():
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.48, 0.68)
	sm.sky_horizon_color = Color(0.68, 0.72, 0.74)
	sm.ground_horizon_color = Color(0.5, 0.52, 0.5)
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled = true
	e.fog_enabled = true
	e.fog_light_color = Color(0.62, 0.68, 0.72)
	e.fog_density = 0.004
	e.fog_aerial_perspective = 0.4
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)
	# Valle
	blk(Vector3(-70, -1, 50), Vector3(100, 0, -230), "grass")
	# Montanas de fondo (lejos del camino)
	box(Vector3(-31, 12, -110), Vector3(30, 24, 50), "rock", Vector3(0, 10, 4))
	box(Vector3(-36, 20, -160), Vector3(36, 40, 50), "rock", Vector3(5, -15, 0))
	box(Vector3(45, 22, -205), Vector3(60, 44, 30), "rock", Vector3(-6, 8, 3))
	box(Vector3(70, 14, -140), Vector3(30, 28, 70), "rock", Vector3(0, -12, -5))
	box(Vector3(34, 5, -40), Vector3(24, 10, 40), "rock", Vector3(0, 25, 6))
	box(Vector3(-24, 6, 10), Vector3(20, 12, 24), "rock", Vector3(0, -15, -4))
	for p in [Vector3(14, 0, -10), Vector3(18, 0, -22), Vector3(-14, 0, -6), Vector3(16, 0, 2),
			Vector3(12, 0, -64), Vector3(-15, 0, 18), Vector3(22, 0, -96)]:
		pine(p, 5.5 + absf(p.z) * 0.02)
