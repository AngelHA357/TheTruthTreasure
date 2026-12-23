@tool
extends "res://levels/level_kit.gd"
# Zona 4: el templo interior. Un salon de piedra con columnas, el techo hundido en partes y raices
# de un arbol que atravesaron el techo y bajan por las paredes.
#   - Entras por la puerta del estribo (10.2 m)
#   - Muro cubierto de raices (2.6 m) -> repisa este (12.8 m)
#   - De la repisa, por el lado oeste baja una losa caida de 50 grados: te resbalas al piso
#   - Columnas rotas en fila (13.2, 13.6, 14.0 m): saltos entre columnas
#   - Repisa oeste (16.4 m) y galeria norte (18.8 m)
#   - Paso angosto (0.9 m) entre bloques caidos hacia un nicho con un altar; hueco bajo de adorno
#     (para agacharse en el futuro)
#   - Sales por un hueco del techo sobre la galeria (te agarras del borde, 21.6 m) y desde el techo
#     bajas a la saliente de la cascada (zona 5, 18.8 m)

func build():
	spawn(4, Vector3(0, 10.3, -102.5), 0)
	# Basamento y escalinata de la puerta
	pier(Vector3(-9, 0, -106), Vector3(9, 10.2, -131), "stone_dark", false)
	# Muro sur con la puerta (2.6 m de alto)
	pier(Vector3(-9, 10.2, -106), Vector3(-1.5, 21, -106.8), "stone", false)
	pier(Vector3(1.5, 10.2, -106), Vector3(9, 21, -106.8), "stone", false)
	blk(Vector3(-1.5, 12.8, -106), Vector3(1.5, 21, -106.8), "stone")
	box(Vector3(0, 13.0, -105.85), Vector3(3.6, 0.4, 0.3), "stone_dark", Vector3.ZERO, false)   # dintel
	for x in [-2.0, 2.0]:
		pier(Vector3(x - 0.4, 10.2, -105.6), Vector3(x + 0.4, 13.4, -106.0), "stone_dark", false)
	# Muros oeste, norte y este
	pier(Vector3(-9, 10.2, -106.8), Vector3(-8.2, 21, -130.2), "stone", false)
	pier(Vector3(-9, 10.2, -130.2), Vector3(9, 21, -131), "stone", false)
	pier(Vector3(8.2, 10.2, -106.8), Vector3(8.95, 21, -130.2), "stone", false)
	# Pilastras en los muros
	for z in [-111.0, -117.0, -123.0]:
		blk(Vector3(-8.2, 10.2, z), Vector3(-7.9, 21, z - 0.8), "stone_dark", false)
	# Techo con huecos: uno grande por donde entraron las raices, uno caido al oeste y el de salida
	var xs := [-9.0, -3.0, -1.0, 1.0, 2.5, 4.0, 9.0]
	var zs := [-106.0, -109.0, -116.0, -118.0, -126.0, -127.4, -130.2, -131.0]
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var cx: float = (xs[i] + xs[i + 1]) * 0.5
			var cz: float = (zs[j] + zs[j + 1]) * 0.5
			if _is_hole(cx, cz):
				continue
			blk(Vector3(xs[i], 21, zs[j]), Vector3(xs[i + 1], 21.6, zs[j + 1]), "stone_dark")
	# Orillas rotas de los huecos y losas caidas
	box(Vector3(-3.5, 19.6, -119.5), Vector3(4, 0.5, 2.5), "stone_dark", Vector3(20, 10, 35), false)
	rubble(Vector3(-5.5, 10.25, -121.5), Vector2(2.0, 3.0), 12, 40, "stone_dark")
	# Tronco que entra por el techo y raices
	root_between(Vector3(0.4, 27, -111.5), Vector3(4.5, 15.5, -113.0), 0.55)
	root_between(Vector3(4.5, 15.5, -113.0), Vector3(6.5, 12.8, -114.5), 0.4)
	for i in 7:
		var z := -113.0 - i * 1.25
		root_between(Vector3(3.3 + 0.2 * (i % 2), 12.85, z), Vector3(2.9, 10.25, z - 0.4 + 0.15 * (i % 3)), 0.09 + 0.02 * (i % 3))
		root_between(Vector3(3.0, 11.6, z + 0.3), Vector3(2.85, 10.6, z - 0.7), 0.05)
	root_between(Vector3(-8.2, 20.5, -109), Vector3(-6.5, 10.2, -110.5), 0.15)
	root_between(Vector3(8.2, 20.5, -122), Vector3(6.0, 12.8, -119.5), 0.18)
	root_between(Vector3(2.0, 21.0, -110.0), Vector3(-1.5, 10.2, -112.0), 0.12)
	root_between(Vector3(-1.0, 21.0, -115.0), Vector3(-3.0, 13.0, -118.5), 0.1)
	for p in [Vector3(1.6, 21.7, -110.5), Vector3(-0.6, 21.7, -113.5)]:
		rope(p, 4.0 + p.x)   # raices finas colgando
	# Repisa este (12.8 m)
	pier(Vector3(3, 10.2, -112), Vector3(8.2, 12.8, -122), "stone", false)
	grass(Vector2(3.4, -112.3), Vector2(8.0, -121.7), 12.8, 1.2, 41)
	# Losa caida de 50 grados: de la repisa al piso (resbala)
	box(Vector3(1.9, 11.5, -114), Vector3(3.4, 0.3, 3.0), "stone_dark", Vector3(0, 0, 50))
	# Columnas del salon: tres rotas en fila para saltar entre ellas, y otras enteras de adorno
	column(Vector3(1.1, 10.2, -119.4), 3.03, 0.72, true, 0.99)
	column(Vector3(-1.9, 10.2, -119.4), 3.44, 0.72, true, 0.99)
	column(Vector3(-4.7, 10.2, -121.4), 3.84, 0.72, true, 0.99)
	column(Vector3(-6.5, 10.2, -117.0), 10.8, 0.5, true)
	column(Vector3(5.8, 10.2, -124.8), 10.8, 0.5, true)
	box(Vector3(1.1, 11.0, -123.5), Vector3(1.2, 1.6, 1.2), "stone", Vector3(0, 20, 0))
	fallen_column(Vector3(-0.5, 10.75, -125.0), 4.0, 0.55, 30.0)
	# Repisa oeste (16.4 m) y galeria norte (18.8 m)
	pier(Vector3(-8.2, 10.2, -120), Vector3(-5.8, 16.4, -130.2), "stone", false)
	pier(Vector3(-5.8, 10.2, -127), Vector3(8.2, 18.8, -130.2), "stone", false)
	for x in [-3.0, 1.0, 5.0]:
		blk(Vector3(x, 14.0, -126.95), Vector3(x + 0.9, 14.3, -126.6), "stone_dark", false)   # salientes de adorno
	# Paso angosto entre bloques caidos (0.9 m de ancho, 2.0 m de alto) hacia un nicho con un altar
	blk(Vector3(-8.2, 10.2, -109), Vector3(-4.6, 12.6, -112), "stone")
	blk(Vector3(-3.7, 10.2, -109), Vector3(-1.5, 12.4, -113), "stone")
	blk(Vector3(-4.8, 12.2, -109.5), Vector3(-3.5, 12.6, -112), "stone_dark")
	blk(Vector3(-7.4, 10.2, -114.5), Vector3(-5.4, 11.1, -115.5), "stone_dark")
	box(Vector3(-6.4, 11.35, -115.0), Vector3(0.3, 0.5, 0.3), "gold", Vector3.ZERO, false)
	# Hueco bajo en el muro oeste (1.0 m, adorno)
	box(Vector3(-8.6, 10.7, -124.0), Vector3(0.82, 1.0, 1.4), "rock_dark", Vector3.ZERO, false)
	rubble(Vector3(0, 10.25, -116), Vector2(6, 7), 22, 41, "stone")
	# Braseros con luz calida
	for p in [Vector3(-2.2, 10.2, -107.6), Vector3(2.2, 10.2, -107.6), Vector3(-7.0, 16.4, -122.0)]:
		cyl(p + Vector3(0, 0.45, 0), 0.08, 0.9, "iron", Vector3.ZERO, false)
		cyl(p + Vector3(0, 0.95, 0), 0.28, 0.2, "iron", Vector3.ZERO, false, 0.35)
		lamp(p + Vector3(0, 1.4, 0), Color(1.0, 0.62, 0.3), 1.8, 9)
	lamp(Vector3(-4, 14, -123), Color(1.0, 0.78, 0.5), 0.8, 11)

func _is_hole(x: float, z: float) -> bool:
	if x > -1.0 and x < 2.5 and z < -109.0 and z > -116.0:
		return true    # raices
	if x > -9.0 and x < -3.0 and z < -118.0 and z > -126.0:
		return true    # techo caido
	if x > 1.0 and x < 4.0 and z < -127.4 and z > -130.2:
		return true    # salida
	return false
