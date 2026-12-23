@tool
extends "res://levels/level_kit.gd"
# Zona 4: el templo interior. Las raices de un arbol atravesaron muros y techo.
#   - Entras por la puerta del estribo (10.2 m)
#   - Muro cubierto de raices (2.6 m) -> repisa este (12.8 m)
#   - De la repisa, por el lado oeste baja una losa inclinada de 50 grados: te resbalas al piso
#   - Columnas rotas en fila (13.2, 13.6, 14.0 m): saltos entre columnas
#   - Repisa oeste (16.4 m) y galeria norte (18.8 m): salientes para llegar arriba
#   - Paso angosto (0.9 m) entre bloques caidos con un hueco bajo de adorno (para agacharse en el futuro)
#   - La galeria sale por un hueco del muro este a la saliente de la cascada (zona 5)

func build():
	spawn(4, Vector3(0, 10.3, -102.5), 0)
	# Basamento
	blk(Vector3(-9, 0, -106), Vector3(9, 10.2, -131), "stone_dark")
	# Muro sur con la puerta (2.6 m de alto)
	blk(Vector3(-9, 10.2, -106), Vector3(-1.5, 19.5, -106.8), "stone")
	blk(Vector3(1.5, 10.2, -106), Vector3(9, 21, -106.8), "stone")
	blk(Vector3(-1.5, 12.8, -106), Vector3(1.5, 19.0, -106.8), "stone")
	# Muro oeste (roto arriba) y norte
	blk(Vector3(-9, 10.2, -106.8), Vector3(-8.2, 21, -118), "stone")
	blk(Vector3(-9, 10.2, -118), Vector3(-8.2, 18.0, -131), "stone")
	blk(Vector3(-9, 10.2, -130.2), Vector3(9, 21, -131), "stone")
	# Muro este, con el hueco de salida a la altura de la galeria
	blk(Vector3(8.2, 10.2, -106.8), Vector3(9, 21, -127), "stone")
	blk(Vector3(8.2, 10.2, -127), Vector3(9, 18.8, -130.2), "stone")
	box(Vector3(10.2, 19.2, -126.5), Vector3(1.6, 0.6, 1.2), "stone", Vector3(15, 30, 25), false)
	# Techo: solo queda la mitad sur, con un agujero por donde entran las raices
	blk(Vector3(-9, 21, -106), Vector3(-1, 21.6, -116), "stone_dark")
	blk(Vector3(2.5, 21, -106), Vector3(9, 21.6, -116), "stone_dark")
	blk(Vector3(-1, 21, -106), Vector3(2.5, 21.6, -109), "stone_dark")
	box(Vector3(-4, 19.0, -119.5), Vector3(4, 0.5, 2.5), "stone_dark", Vector3(20, 10, 35), false)
	# Tronco que entra por el techo y raices que bajan por el muro de la repisa este
	root_between(Vector3(0.4, 26, -111.5), Vector3(4.5, 15.5, -113.0), 0.55)
	root_between(Vector3(4.5, 15.5, -113.0), Vector3(6.5, 12.8, -114.5), 0.4)
	for i in 7:
		var z := -113.0 - i * 1.25
		root_between(Vector3(3.3 + 0.2 * (i % 2), 12.85, z), Vector3(2.9, 10.25, z - 0.4 + 0.15 * (i % 3)), 0.09 + 0.02 * (i % 3))
		root_between(Vector3(3.0, 11.6, z + 0.3), Vector3(2.85, 10.6, z - 0.7), 0.05)
	root_between(Vector3(-8.2, 17.5, -109), Vector3(-6.5, 10.2, -110.5), 0.15)
	root_between(Vector3(8.2, 20, -122), Vector3(6.0, 12.8, -119.5), 0.18)
	# Repisa este (12.8 m)
	blk(Vector3(3, 10.2, -112), Vector3(8.2, 12.8, -122), "stone")
	# Losa caida de 50 grados: de la repisa al piso (resbala)
	box(Vector3(1.9, 11.5, -114), Vector3(3.4, 0.3, 3.0), "stone_dark", Vector3(0, 0, 50))
	# Columnas rotas
	blk(Vector3(0.4, 10.2, -118.6), Vector3(1.8, 13.2, -120.2), "stone")
	blk(Vector3(-2.6, 10.2, -118.6), Vector3(-1.2, 13.6, -120.2), "stone")
	blk(Vector3(-5.4, 10.2, -120.6), Vector3(-4.0, 14.0, -122.2), "stone")
	box(Vector3(1.1, 11.0, -123.5), Vector3(1.2, 1.6, 1.2), "stone", Vector3(0, 20, 0))  # base de una columna caida
	cyl(Vector3(-0.5, 10.75, -125.0), 0.55, 4.0, "stone", Vector3(0, 30, 90))          # columna tirada en el piso
	# Repisa oeste (16.4 m) y galeria norte (18.8 m)
	blk(Vector3(-8.2, 10.2, -120), Vector3(-5.8, 16.4, -130.2), "stone")
	blk(Vector3(-5.8, 10.2, -127), Vector3(8.2, 18.8, -130.2), "stone")
	# Salientes de adorno en el muro norte
	for x in [-3.0, 1.0, 5.0]:
		blk(Vector3(x, 20.0, -130.2), Vector3(x + 1.0, 20.25, -129.7), "stone_dark", false)
	# Paso angosto entre bloques caidos (0.9 m de ancho, 2.0 m de alto) hacia un nicho con un altar
	blk(Vector3(-8.2, 10.2, -109), Vector3(-4.6, 12.6, -112), "stone")
	blk(Vector3(-3.7, 10.2, -109), Vector3(-1.5, 12.4, -113), "stone")
	blk(Vector3(-4.8, 12.2, -109.5), Vector3(-3.5, 12.6, -112), "stone_dark")
	blk(Vector3(-7.4, 10.2, -114.5), Vector3(-5.4, 11.1, -115.5), "stone_dark")
	box(Vector3(-6.4, 11.3, -115.0), Vector3(0.5, 0.3, 0.4), "gold", Vector3.ZERO, false)
	# Hueco bajo en el muro oeste (1.0 m, adorno)
	box(Vector3(-8.6, 10.7, -124.0), Vector3(0.82, 1.0, 1.4), "rock_dark", Vector3.ZERO, false)
	rubble(Vector3(0, 10.2, -116), Vector2(6, 7), 30, 41, "stone")
	lamp(Vector3(0, 13.5, -110), Color(1.0, 0.8, 0.55), 1.6, 12)
	lamp(Vector3(-4, 14, -123), Color(1.0, 0.78, 0.5), 1.4, 11)
	lamp(Vector3(5.5, 14.5, -118), Color(1.0, 0.8, 0.55), 1.2, 10)
