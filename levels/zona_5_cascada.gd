@tool
extends "res://levels/level_kit.gd"
# Zona 5: la cascada. Bajas del techo del templo a una saliente alta (18.8 m) frente a una poza.
#   - Rocas mojadas en fila (16 a 18 m): saltos entre columnas de roca
#   - Desde la ultima roca, caida larga a rocas irregulares junto a la poza (aterrizaje dificil),
#     o directo a la poza
#   - Poza de poca profundidad (0.7 m; listo para nadar cuando exista). Se sale agarrandose del
#     borde (2.4 m) o por la playa inclinada de la esquina suroeste
#   - Detras de la cascada hay un tunel a una cueva abierta al cielo; dentro trepas por repisas de
#     roca (2.4, 4.8, 7.2, 9.6) hasta la meseta (12 m), que sigue en la zona 6

func build():
	spawn(5, Vector3(10.5, 18.85, -128.5), -90)
	# Saliente al salir del templo
	rock_block(Vector3(8, 0, -126), Vector3(12.5, 18.8, -131), "rock", true, 50)
	blk(Vector3(11.6, 18.8, -126), Vector3(12.5, 18.84, -131), "moss", false)
	grass(Vector2(9.2, -126.3), Vector2(12.2, -130.7), 18.8, 2.0, 51)
	# Meseta baja alrededor de la poza (2.4 m)
	rock_block(Vector3(9, 0, -108), Vector3(17, 2.4, -146), "rock", false)
	rock_block(Vector3(17, 0, -108), Vector3(34, 2.4, -114), "rock", false)
	rock_block(Vector3(17, 0, -140), Vector3(34, 2.4, -146), "rock", false)
	grass(Vector2(9.3, -108.3), Vector2(16.7, -125.5), 2.4, 2.5, 52)
	grass(Vector2(9.3, -131.5), Vector2(16.7, -145.7), 2.4, 2.5, 53)
	grass(Vector2(17.3, -108.3), Vector2(33.7, -113.7), 2.4, 2.0, 54)
	for p in [Vector3(20, 2.4, -142.5), Vector3(26, 2.4, -143.5), Vector3(13, 2.4, -138), Vector3(24, 2.4, -111)]:
		bush(p, 1.1, int(p.x))
	# Orilla de rocas de la poza (bajo el borde, para no tapar el agarre)
	for i in range(0, 10, 2):
		rock(Vector3(17.3, 0.6 + 0.2 * (i % 2), -116.0 - i * 2.4), Vector3(1.4, 1.3, 1.8), Vector3(0, i * 40, 0), i % 6, "rock_wet")
		rock(Vector3(19.0 + i * 1.5, 0.6, -139.6), Vector3(1.4, 1.2, 1.2), Vector3(0, i * 33, 0), (i + 2) % 6, "rock_wet")
	# Playa inclinada (39 grados, se puede subir caminando)
	box(Vector3(18.5, 1.2, -117.5), Vector3(3.84, 0.4, 3.0), "dirt", Vector3(0, 0, -38.7))
	rubble(Vector3(22, 0.2, -118), Vector2(3, 3), 10, 51, "rock_wet")
	# Agua de la poza (poco profunda)
	water(Vector3(17, 0.05, -114), Vector3(34, 0.7, -140))
	# Rocas mojadas
	rock_block(Vector3(14.3, 0, -127.6), Vector3(16.1, 18.0, -129.4), "rock_wet", true, 55)
	rock_block(Vector3(18.1, 0, -129.0), Vector3(19.7, 17.4, -130.6), "rock_wet", true, 56)
	rock_block(Vector3(21.6, 0, -127.2), Vector3(23.2, 17.8, -128.8), "rock_wet", true, 57)
	rock_block(Vector3(25.0, 0, -128.5), Vector3(27.0, 16.2, -130.5), "rock_wet", true, 58)
	for p in [Vector3(15.2, 18.0, -128.5), Vector3(18.9, 17.4, -129.8), Vector3(22.4, 17.8, -128.0), Vector3(26, 16.2, -129.5)]:
		box(p + Vector3(0, 0.02, 0), Vector3(1.1, 0.04, 1.1), "moss", Vector3(0, 20, 0), false)
	# Rocas irregulares para el aterrizaje dificil (inclinadas hasta 14 grados)
	box(Vector3(29.6, 1.9, -133.0), Vector3(2.6, 3.8, 2.4), "rock_wet", Vector3(8, 15, -6))
	box(Vector3(31.8, 1.6, -131.0), Vector3(2.2, 3.2, 2.2), "rock_wet", Vector3(-10, -20, 12))
	box(Vector3(31.0, 1.3, -135.4), Vector3(2.8, 2.6, 2.2), "rock_wet", Vector3(6, 40, 14))
	box(Vector3(28.0, 1.0, -130.6), Vector3(1.8, 2.0, 1.6), "rock_wet", Vector3(-12, 5, -8))
	for p in [Vector3(29.6, 2.0, -133.0), Vector3(31.8, 1.6, -131.0), Vector3(31.0, 1.3, -135.4)]:
		rock(p + Vector3(0.3, -0.6, 0.2), Vector3(2.4, 2.6, 2.2), Vector3(0, p.x * 20, 0), int(p.z) % 6, "rock_wet")
	# Pared de la cascada (x 34-38, 26 m) con el tunel abajo (x 34-40, z -122 a -128, 3.4 m de alto)
	blk(Vector3(34, 0, -108), Vector3(38, 26, -122))
	blk(Vector3(34, 0, -128), Vector3(38, 26, -146))
	blk(Vector3(34, 3.4, -122), Vector3(38, 26, -128), "rock_dark")
	for p in [Vector3(34.2, 8, -114), Vector3(34.3, 17, -118), Vector3(34.2, 12, -136), Vector3(34.3, 20, -141), Vector3(34.1, 5, -131)]:
		rock(p, Vector3(2.2, 4.0, 3.5), Vector3(0, p.y * 10, 0), int(p.y) % 6, "rock_wet")
	# Macizo de 12 m detras, con la cueva abierta (x 40-46, z -118 a -132)
	blk(Vector3(38, 0, -108), Vector3(40, 12, -122))
	blk(Vector3(38, 0, -128), Vector3(40, 12, -146))
	blk(Vector3(38, 3.4, -122), Vector3(40, 12, -128), "rock_dark")
	blk(Vector3(46, 0, -108), Vector3(50, 12, -146))
	blk(Vector3(40, 0, -108), Vector3(46, 12, -118))
	blk(Vector3(40, 0, -132), Vector3(46, 12, -146))
	grass(Vector2(40.3, -108.3), Vector2(49.7, -117.7), 12.0, 1.5, 59)
	grass(Vector2(38.2, -132.3), Vector2(49.7, -145.7), 12.0, 1.5, 60)
	# Repisas para trepar dentro de la cueva
	rock_block(Vector3(43.5, 0, -118), Vector3(46, 2.4, -124), "rock_dark", false)
	rock_block(Vector3(43.5, 0, -124), Vector3(46, 4.8, -128), "rock_dark", false)
	rock_block(Vector3(40, 0, -128), Vector3(46, 7.2, -132), "rock_dark", false)
	rock_block(Vector3(40, 5.0, -124), Vector3(42, 9.6, -128), "rock_dark", false)
	for p in [Vector3(44.7, 2.4, -121), Vector3(44.7, 4.8, -126), Vector3(43, 7.2, -130), Vector3(41, 9.6, -126)]:
		box(p + Vector3(0, 0.02, 0), Vector3(1.3, 0.04, 1.3), "moss", Vector3(0, 35, 0), false)
	for p in [Vector3(40.2, 10.5, -121), Vector3(45.8, 9.0, -120.5), Vector3(42.5, 10.8, -131.8)]:
		root_between(p, p + Vector3(0.3, -5.0, 0.2), 0.06)    # raices colgando (futuro: cuerdas)
	rubble(Vector3(42, 0.1, -122), Vector2(1.5, 2.5), 10, 52, "rock_dark")
	rubble(Vector3(36, 0.1, -125), Vector2(1.6, 2.0), 8, 53, "rock_wet")
	# Caida de agua y espuma abajo
	box(Vector3(33.75, 14.1, -125), Vector3(0.3, 24, 5.4), "foam", Vector3.ZERO, false)
	box(Vector3(32.6, 0.75, -125), Vector3(2.6, 0.1, 6.4), "foam", Vector3.ZERO, false)
	water(Vector3(34, 26, -122.5), Vector3(38, 26.25, -127.5))
	lamp(Vector3(43, 3, -124), Color(0.6, 0.8, 1.0), 1.0, 10)
	lamp(Vector3(37, 2.4, -125), Color(0.6, 0.8, 1.0), 0.8, 6)
	# Antorchas a la entrada del tunel (el camino sigue detras de la cascada)
	for z in [-121.6, -128.4]:
		stick(Vector3(33.9, 1.2, z), Vector3(33.5, 2.4, z), 0.05, "wood_dark")
		lamp(Vector3(33.4, 2.7, z), Color(1.0, 0.62, 0.3), 1.6, 7)
	pine(Vector3(11, 2.4, -111), 7.5)
	pine(Vector3(14.5, 2.4, -142), 6.5)
	pine(Vector3(31, 2.4, -143.5), 7.0)
	pine(Vector3(48, 12, -112), 6.0)
