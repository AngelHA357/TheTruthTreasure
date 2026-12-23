@tool
extends "res://levels/level_kit.gd"
# Zona 6: el observatorio en la cima. Combina todo lo anterior.
#   - Desde la meseta (12 m) trepas el basamento (14.6 m)
#   - Columnas que suben (15.4, 16.0, 16.6, 17.2 m): saltos entre columnas
#   - Torre (19.8 m): te agarras de su cara sur, pero el alero no deja subir; te mueves de lado
#     por el exterior hacia el oeste hasta donde el alero se cayo y ahi subes
#   - Salto largo (2.4 m, corriendo) de la torre a la plataforma del observatorio
#   - Si caes al basamento: subes a la terraza este (17.2 m) y de ahi otra vez a la torre
#   - Al final trepas a la sala del telescopio (22.4 m)

func build():
	spawn(6, Vector3(39, 12.05, -138), 0)
	# Meseta de la cima (sigue la del macizo de la cascada)
	blk(Vector3(30, 0, -146), Vector3(50, 12, -182))
	rubble(Vector3(40, 12, -144), Vector2(6, 3), 14, 61)
	# Basamento
	blk(Vector3(32, 12, -150), Vector3(47, 14.6, -178), "stone_dark")
	# Columnas
	_column(Vector3(33, 14.6, -151.5), Vector3(35, 15.4, -153.5))
	_column(Vector3(36.4, 14.6, -151.5), Vector3(38.4, 16.0, -153.5))
	_column(Vector3(39.8, 14.6, -151.5), Vector3(41.8, 16.6, -153.5))
	_column(Vector3(39.8, 14.6, -154.9), Vector3(41.8, 17.2, -156.9))
	# Torre
	blk(Vector3(34, 14.6, -157), Vector3(43, 19.8, -166), "stone")
	# Alero (impide subir sobre x 37-43) con su muro y una parte caida
	blk(Vector3(37, 21.0, -157), Vector3(43, 21.5, -160.5), "stone_dark")
	blk(Vector3(37, 19.8, -160.5), Vector3(43, 21.5, -161), "stone")
	cyl(Vector3(42.6, 20.4, -157.4), 0.18, 1.2, "stone_dark", Vector3.ZERO, false)
	cyl(Vector3(37.4, 20.4, -157.4), 0.18, 1.2, "stone_dark", Vector3.ZERO, false)
	box(Vector3(35.4, 15.0, -156.2), Vector3(2.8, 0.5, 1.4), "stone_dark", Vector3(10, 15, -20), false)  # pedazo de alero caido
	# Terraza este (17.2 m) para volver a la torre si caes
	blk(Vector3(43, 14.6, -158), Vector3(47, 17.2, -166), "stone")
	# Plataforma del observatorio (19.8 m) y sala del telescopio (22.4 m)
	blk(Vector3(34, 14.6, -168.4), Vector3(42, 19.8, -178), "stone")
	blk(Vector3(35, 19.8, -170.5), Vector3(41, 22.4, -175.5), "stone")
	# Cupula rota: costillas de metal y telescopio
	for i in 5:
		var a := deg_to_rad(-60.0 + i * 30.0)
		var p := Vector3(38 + 2.8 * sin(a), 22.4, -173 - 2.8 * cos(a) * 0.6)
		box(p + Vector3(0, 1.6, 0), Vector3(0.15, 3.2, 0.15), "metal", Vector3(0, rad_to_deg(a), -18 * sin(a)), false)
	box(Vector3(38, 25.2, -174.2), Vector3(5.2, 0.15, 0.15), "metal", Vector3.ZERO, false)
	cyl(Vector3(38, 22.9, -173.5), 0.35, 1.0, "metal", Vector3.ZERO, true)
	cyl(Vector3(38.3, 24.0, -174.3), 0.28, 2.6, "metal", Vector3(-40, 20, 0), false, 0.2)
	box(Vector3(36.0, 22.7, -174.6), Vector3(0.9, 0.6, 0.6), "gold", Vector3(0, 15, 0), false)  # el tesoro
	lamp(Vector3(36.0, 23.5, -174.6), Color(1.0, 0.85, 0.4), 1.5, 5)
	pine(Vector3(48, 12, -147), 5.5)
	pine(Vector3(31, 12, -170), 6.0)

func _column(a: Vector3, b: Vector3):
	blk(a, b, "stone")
	var c := (a + b) * 0.5
	cyl(Vector3(c.x, b.y - 0.2, c.z), 1.05, 0.3, "stone_dark", Vector3.ZERO, false)
