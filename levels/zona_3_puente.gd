@tool
extends "res://levels/level_kit.gd"
# Zona 3: el puente destruido. Un puente colgante de tablas cruza un barranco; falta gran parte.
#   - Estribo de piedra (7.4 m) -> tramo entero con barandales de cuerda -> hueco 2 m -> tramo angosto
#     (1.2 m) -> hueco 2 m -> plataforma chica sobre un poste (precision)
#   - Hueco grande: la viga de arriba del puente (9.8 m) sigue colgada de dos torres de piedra. Te
#     agarras de su costado y te mueves de lado (o subes y caminas por encima), y al final te sueltas
#     sobre el tramo caido que queda del otro lado
#   - Del tramo final te agarras del estribo del otro lado (10.2 m). Donde hara falta trepar cuerdas y
#     balancearse hay cuerdas y tablas colgando listas para esos movimientos (hoy solo se ven)
#   - Si caes en el hueco grande: roca segura a 3.4 m; de ahi subes por una roca y te agarras del tramo final

func build():
	spawn(3, Vector3(0, 7.45, -69), 0)
	# Estribo de piedra (aqui llegas desde el andamio de la zona 2)
	pier(Vector3(-2, 0, -66.6), Vector3(2, 7.4, -72), "stone")
	pier(Vector3(-2.4, 7.4, -70.6), Vector3(-1.7, 8.8, -71.6), "stone_dark")
	pier(Vector3(1.7, 7.4, -70.6), Vector3(2.4, 8.8, -71.6), "stone_dark")
	rubble(Vector3(0, 7.45, -68.5), Vector2(1.5, 1.4), 6, 30, "stone")
	# Tramo entero con barandal de cuerda
	plank_deck(-1.2, 1.2, -72, -77, 7.4, 31)
	_rails(-1.2, 1.2, -72, -76.8)
	post(Vector3(-1.0, 0, -76.6), 7.2)
	post(Vector3(1.0, 0, -76.6), 7.2)
	# Tablas rotas y cuerdas cortadas colgando en los huecos
	box(Vector3(0.6, 6.7, -77.35), Vector3(0.3, 0.05, 1.4), "wood", Vector3(-60, 0, 0), false)
	rope(Vector3(-1.2, 8.4, -76.8), 1.6)
	rope(Vector3(1.2, 8.4, -76.8), 2.3)
	# Tramo angosto
	plank_deck(-0.6, 0.6, -79, -82, 7.4, 32)
	post(Vector3(0, 0, -80.5), 7.2, 0.16)
	rope(Vector3(0.6, 7.4, -81.8), 1.8)
	# Plataforma chica sobre un poste
	plank_deck(-0.7, 0.9, -84, -85.6, 7.4, 33)
	post(Vector3(0.1, 0, -84.8), 7.2, 0.24)
	# Viga superior colgada de dos torres de piedra
	blk(Vector3(1.3, 9.4, -84.5), Vector3(2.2, 9.8, -96.5), "wood_old")
	for z in [-86.0, -89.0, -92.0, -95.0]:
		box(Vector3(1.75, 9.6, z), Vector3(0.94, 0.44, 0.08), "iron", Vector3.ZERO, false)
	pier(Vector3(4, 0, -83.4), Vector3(5, 13, -84.4), "stone")
	pier(Vector3(5.5, 0, -97), Vector3(6.5, 13, -98), "stone")
	box(Vector3(4.5, 13.2, -83.9), Vector3(1.3, 0.4, 1.3), "stone_dark", Vector3.ZERO, false)
	box(Vector3(6.0, 13.2, -97.5), Vector3(1.3, 0.4, 1.3), "stone_dark", Vector3.ZERO, false)
	rope_between(Vector3(4.0, 12.6, -83.9), Vector3(2.0, 9.8, -84.8))
	rope_between(Vector3(5.5, 12.6, -97.5), Vector3(2.0, 9.8, -96.2))
	rope_between(Vector3(4.0, 12.2, -83.9), Vector3(2.0, 9.8, -90.5), 0.3)
	rope_between(Vector3(5.5, 12.2, -97.5), Vector3(2.0, 9.8, -92.0), 0.3)
	# Tablas colgando de la viga (para el balanceo futuro; hoy solo se ven)
	for z in [-88.0, -92.5]:
		rope(Vector3(1.55, 9.4, z), 2.6)
		rope(Vector3(1.95, 9.4, z - 0.6), 2.6)
		box(Vector3(1.75, 6.75, z - 0.3), Vector3(0.6, 0.07, 1.1), "wood", Vector3(0, 0, 0), false)
	rope(Vector3(1.75, 9.4, -94.6), 4.5)   # cuerda para trepar (futuro)
	# Tramo caido del lado de enfrente (inclinado un poco; se pisa plano)
	plank_deck(-1.2, 1.2, -94, -99, 7.4, 34)
	_rails(-1.2, 1.2, -95.0, -99)
	post(Vector3(-0.9, 0, -94.5), 7.2)
	post(Vector3(0.9, 0, -94.5), 7.2)
	box(Vector3(0, 6.2, -93.2), Vector3(2.2, 0.06, 1.6), "wood", Vector3(-55, 0, 6), false)
	# Estribo del otro lado (10.2 m): se trepa desde el tramo final. Al lado cuelga una cuerda.
	pier(Vector3(-4, 0, -99), Vector3(4, 10.2, -106), "stone")
	pier(Vector3(-4, 10.2, -105.2), Vector3(-2.6, 11.4, -106), "stone_dark", false)
	pier(Vector3(2.6, 10.2, -105.2), Vector3(4, 10.9, -106), "stone_dark", false)
	rope(Vector3(2.4, 10.25, -98.9), 7.5)
	post(Vector3(2.4, 10.2, -99.4), 0.6, 0.1, false)
	# Fondo del barranco: roca segura bajo el hueco grande y una roca para volver a subir
	rock_block(Vector3(-3, 0, -87), Vector3(3, 3.4, -97), "rock", true, 35)
	rock_block(Vector3(2.6, 0, -95), Vector3(4.6, 5.8, -97), "rock", true, 36)
	rubble(Vector3(-0.5, 3.45, -91), Vector2(2.2, 3.5), 10, 31)
	box(Vector3(-1.5, 3.55, -89.5), Vector3(1.6, 0.05, 0.28), "wood", Vector3(0, 30, 6), false)
	box(Vector3(1.0, 3.48, -93.0), Vector3(1.2, 0.05, 0.25), "wood", Vector3(0, -50, 0), false)
	grass(Vector2(-2.8, -87.2), Vector2(2.4, -96.8), 3.4, 1.5, 32)
	# Paredes del barranco
	rock_block(Vector3(-12, 0, -80), Vector3(-4, 9, -99), "rock", true, 37)
	rock(Vector3(-8, 10.5, -90), Vector3(8, 5, 16), Vector3(0, 8, 6), 1)
	rock_block(Vector3(7, 0, -70), Vector3(14, 8, -99), "rock", true, 38)
	rock(Vector3(10.5, 9.0, -84), Vector3(7, 4, 13), Vector3(5, -10, -4), 2)
	rubble(Vector3(1.5, 0.1, -78), Vector2(4, 6), 14, 33)
	bush(Vector3(5.6, 0.2, -78), 1.0, 6)

# Barandales de cuerda sostenidos por postes cortos a cada lado
func _rails(x0: float, x1: float, z0: float, z1: float):
	for x in [x0, x1]:
		post(Vector3(x, 7.25, z0), 1.15, 0.07, false)
		post(Vector3(x, 7.25, z1), 1.15, 0.07, false)
		rope_between(Vector3(x, 8.3, z0), Vector3(x, 8.3, z1), 0.25)
		rope_between(Vector3(x, 7.8, z0), Vector3(x, 7.8, z1), 0.15)
