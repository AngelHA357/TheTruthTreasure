@tool
extends "res://levels/level_kit.gd"
# Zona 6: el observatorio en la cima. Combina todo lo anterior.
#   - Desde la meseta (12 m) trepas el basamento (14.6 m)
#   - Columnas que suben (15.4, 16.0, 16.6, 17.2 m): saltos entre columnas
#   - Torre (19.8 m): te agarras de su cara sur, pero la cornisa del techo no deja subir; te mueves
#     de lado por el exterior hacia el oeste hasta donde la cornisa se cayo y ahi subes
#   - Salto largo (2.4 m, corriendo) de la torre a la plataforma del observatorio
#   - Si caes al basamento: subes a la terraza este (17.2 m) y de ahi otra vez a la torre
#   - Al final trepas a la sala redonda del telescopio (22.4 m), con la cupula abierta y el cofre

const Cofre := preload("res://levels/cofre.gd")

func build():
	spawn(6, Vector3(39, 12.05, -138), 0)
	# Meseta de la cima (sigue la del macizo de la cascada)
	rock_block(Vector3(30, 0, -146), Vector3(50, 12, -182), "rock", false)
	grass(Vector2(30.3, -146.3), Vector2(49.7, -149.7), 12.0, 2.0, 61)
	rubble(Vector3(40, 12.05, -144), Vector2(6, 3), 12, 61)
	# Basamento
	pier(Vector3(32, 12, -150), Vector3(47, 14.6, -178), "stone_dark")
	rubble(Vector3(35, 14.65, -167), Vector2(1.5, 1.0), 6, 62, "stone")
	# Columnas
	column(Vector3(34, 14.6, -152.5), 0.83, 0.95, true, 0.99)
	column(Vector3(37.4, 14.6, -152.5), 1.42, 0.95, true, 0.99)
	column(Vector3(40.8, 14.6, -152.5), 2.02, 0.95, true, 0.99)
	column(Vector3(40.8, 14.6, -155.9), 2.62, 0.95, true, 0.99)
	# Torre
	pier(Vector3(34, 14.6, -157), Vector3(43, 19.8, -166), "stone")
	for x in [34.0, 42.4]:
		blk(Vector3(x, 14.6, -157), Vector3(x + 0.6, 19.8, -157.3), "stone_dark", false)   # esquinas
	# Cornisa del techo (impide subir sobre x 37-43), con su muro y un pedazo caido
	blk(Vector3(37, 21.0, -157), Vector3(43, 21.5, -160.5), "stone_dark")
	blk(Vector3(37, 19.8, -160.5), Vector3(43, 21.5, -161), "stone")
	column(Vector3(42.6, 19.8, -157.4), 1.2, 0.16, false)
	column(Vector3(37.4, 19.8, -157.4), 1.2, 0.16, false)
	box(Vector3(35.4, 15.0, -156.2), Vector3(2.8, 0.5, 1.4), "stone_dark", Vector3(10, 15, -20), false)
	rubble(Vector3(35.5, 14.65, -155.5), Vector2(1.5, 0.8), 6, 63, "stone_dark")
	# Terraza este (17.2 m) para volver a la torre si caes
	pier(Vector3(43, 14.6, -158), Vector3(47, 17.2, -166), "stone")
	# Plataforma del observatorio (19.8 m)
	pier(Vector3(34, 14.6, -168.4), Vector3(42, 19.8, -178), "stone")
	# Sala redonda del telescopio (22.4 m) con parapeto roto (abierto al sur, por donde llegas)
	cyl(Vector3(38, 21.1, -173.3), 2.8, 2.6, "stone", Vector3.ZERO, true, -1.0, 24)
	cyl(Vector3(38, 22.35, -173.3), 2.9, 0.12, "stone_dark", Vector3.ZERO, false, -1.0, 24)
	for i in 9:
		var a := deg_to_rad(40.0 + i * 31.0)
		if i == 4 or i == 5:
			continue      # parte caida
		var p := Vector3(38 + 2.65 * sin(a), 22.85, -173.3 - 2.65 * cos(a))
		box(p, Vector3(1.4, 0.9 - 0.25 * (i % 2), 0.3), "stone", Vector3(0, -rad_to_deg(a), 0))
	# Cupula abierta: costillas de metal, algunas rotas
	var apex := Vector3(38, 27.0, -173.3)
	for i in 6:
		var a := i / 6.0 * TAU
		var base := Vector3(38 + 2.6 * sin(a), 23.3, -173.3 - 2.6 * cos(a))
		var mid := Vector3(38 + 2.1 * sin(a), 25.8, -173.3 - 2.1 * cos(a))
		if i == 3:
			continue      # costilla caida (por aqui llegas)
		stick(base, mid, 0.07, "metal")
		if i % 3 != 1:
			stick(mid, apex, 0.06, "metal")
	stick(apex - Vector3(0, 0.05, 0), apex + Vector3(0, 0.15, 0), 0.25, "metal")
	# Telescopio
	cyl(Vector3(39.4, 22.9, -174.6), 0.3, 1.0, "metal", Vector3.ZERO, true)
	stick(Vector3(38.7, 23.0, -175.2), Vector3(40.3, 24.6, -174.0), 0.22, "metal", 0.16)
	cyl(Vector3(39.4, 23.5, -174.6), 0.12, 0.3, "iron", Vector3(90, 0, 0), false)
	# El cofre
	var c := Cofre.new()
	c.position = Vector3(37.0, 22.4, -173.8)
	c.rotation_degrees = Vector3(0, 15, 0)
	add_child(c)
	lamp(Vector3(37.0, 23.6, -173.8), Color(1.0, 0.85, 0.5), 0.8, 4)
	pine(Vector3(48, 12, -150), 6.5)
	pine(Vector3(31, 12, -171), 7.0)
	bush(Vector3(46, 12, -148), 1.0, 7)
