@tool
extends "res://levels/level_kit.gd"
# Zona 3: el puente destruido. Un puente de madera viejo cruza un barranco; falta gran parte.
#   - Estribo de piedra (7.4 m) -> tablero entero -> hueco 2 m -> tramo angosto (1.2 m) -> hueco 2 m
#     -> plataforma chica sobre un poste (precision)
#   - Hueco grande: la viga de arriba del puente (9.8 m) sigue en pie. Te agarras de su costado y te
#     mueves de lado (o subes y caminas por encima), y al final te sueltas sobre el tramo que queda
#   - Del tramo final trepas al estribo del otro lado (10.2 m). Hay una cuerda colgando junto al muro
#     y tablas colgando de la viga (todavia solo se ven: no hay balanceo ni cuerdas)
#   - Si caes en el hueco grande: roca segura a 3.4 m; de ahi subes por una roca y te agarras del tramo final

func build():
	spawn(3, Vector3(0, 7.45, -69), 0)
	# Estribo de piedra (aqui llegas desde los salientes de la zona 2)
	blk(Vector3(-2, 0, -66.6), Vector3(2, 7.4, -72), "stone")
	blk(Vector3(-2.3, 6.9, -66.6), Vector3(-2, 7.6, -72), "stone_dark")
	blk(Vector3(2, 6.9, -66.6), Vector3(2.3, 7.6, -72), "stone_dark")
	# Tablero entero
	_deck(-1.2, 1.2, -72, -77)
	_rail(-1.25, -72, -76.2)
	_post(Vector3(-1.0, 0, -76.6), 7.0)
	_post(Vector3(1.0, 0, -76.6), 7.0)
	# Tablas rotas colgando del borde del hueco (adorno)
	box(Vector3(0.6, 6.6, -77.3), Vector3(0.3, 0.06, 1.4), "wood", Vector3(-60, 0, 0), false)
	# Tramo angosto
	_deck(-0.6, 0.6, -79, -82)
	_post(Vector3(0, 0, -80.5), 7.0)
	# Plataforma chica sobre un poste
	_deck(-0.7, 0.9, -84, -85.6)
	_post(Vector3(0.1, 0, -84.8), 7.0, 0.28)
	# Viga superior que quedo en pie, colgada con cuerdas de dos postes de piedra
	blk(Vector3(1.3, 9.4, -84.5), Vector3(2.2, 9.8, -96.5), "wood_old")
	blk(Vector3(4, 0, -83.4), Vector3(5, 13, -84.4), "stone")
	blk(Vector3(5.5, 0, -97), Vector3(6.5, 13, -98), "stone")
	rope_between(Vector3(4.0, 12.6, -83.9), Vector3(2.0, 9.8, -84.8))
	rope_between(Vector3(5.5, 12.6, -97.5), Vector3(2.0, 9.8, -96.2))
	rope_between(Vector3(4.0, 12.2, -83.9), Vector3(2.0, 9.8, -90.5))
	# Cosas que cuelgan de la viga (para el balanceo futuro; hoy solo se ven)
	for z in [-88.0, -92.5]:
		rope(Vector3(1.55, 9.4, z), 2.6)
		rope(Vector3(1.95, 9.4, z - 0.6), 2.6)
		box(Vector3(1.75, 6.75, z - 0.3), Vector3(0.6, 0.08, 1.1), "wood", Vector3(0, 0, 0), false)
	rope(Vector3(1.75, 9.4, -94.6), 4.5)
	# Tramo que queda del lado de enfrente
	_deck(-1.2, 1.2, -94, -99)
	_rail(1.25, -94.5, -98.5)
	_post(Vector3(-0.9, 0, -94.5), 7.0)
	_post(Vector3(0.9, 0, -94.5), 7.0)
	# Estribo del otro lado, mas alto: se trepa desde el tramo final. La cuerda (adorno) cuelga al lado.
	blk(Vector3(-4, 0, -99), Vector3(4, 10.2, -106), "stone")
	blk(Vector3(-4, 10.2, -105.2), Vector3(-2.6, 11.4, -106), "stone_dark")
	blk(Vector3(2.6, 10.2, -105.2), Vector3(4, 10.9, -106), "stone_dark")
	rope(Vector3(2.4, 10.25, -98.9), 7.5)
	cyl(Vector3(2.4, 10.45, -99.2), 0.12, 0.5, "wood", Vector3.ZERO, false)
	# Fondo del barranco: roca segura bajo el hueco grande y una roca para volver a subir
	blk(Vector3(-3, 0, -87), Vector3(3, 3.4, -97), "rock")
	blk(Vector3(2.6, 0, -95), Vector3(4.6, 5.8, -97), "rock")
	rubble(Vector3(-0.5, 3.4, -91), Vector2(2.2, 3.5), 14, 31)
	box(Vector3(-1.5, 3.7, -89.5), Vector3(1.6, 0.06, 0.3), "wood", Vector3(0, 30, 8), false)
	box(Vector3(1.0, 3.6, -93.0), Vector3(1.2, 0.06, 0.25), "wood", Vector3(0, -50, 0), false)
	# Paredes del barranco
	blk(Vector3(-12, 0, -80), Vector3(-4, 9, -99), "rock")
	box(Vector3(-8, 10.5, -90), Vector3(7, 4, 16), "rock", Vector3(0, 8, 6))
	blk(Vector3(7, 0, -70), Vector3(14, 8, -99), "rock")
	box(Vector3(10.5, 9.5, -84), Vector3(6, 4, 12), "rock", Vector3(5, -10, -4))

func _deck(x0: float, x1: float, z0: float, z1: float):
	blk(Vector3(x0, 7.0, z0), Vector3(x1, 7.4, z1), "wood")
	# Juntas entre tablas (adorno)
	var z := z0 - 0.5
	while z > z1:
		blk(Vector3(x0 + 0.02, 7.4, z), Vector3(x1 - 0.02, 7.41, z - 0.03), "wood_old", false)
		z -= 0.5

func _rail(x: float, z0: float, z1: float):
	blk(Vector3(x - 0.05, 7.4, z0), Vector3(x + 0.05, 8.3, z0 - 0.1), "wood", false)
	blk(Vector3(x - 0.05, 7.4, z1), Vector3(x + 0.05, 8.1, z1 - 0.1), "wood", false)
	blk(Vector3(x - 0.04, 8.15, z0), Vector3(x + 0.04, 8.23, z1), "wood_old", false)

func _post(base: Vector3, h: float, r := 0.18):
	cyl(base + Vector3.UP * h * 0.5, r, h, "wood", Vector3.ZERO, true)
