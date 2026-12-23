@tool
extends "res://levels/level_kit.gd"
# Zona 1: la entrada derrumbada. Una construccion antigua medio enterrada al pie de la montana.
#   - Arco de piedra caido en la entrada y escombros: correr esquivando, saltar bloques bajos
#   - Muro roto atravesado (0.45 a 0.9 m)
#   - Piso viejo elevado (0.8 m) con dos huecos: 1.6 m (se salta) y una grieta de 2.2 m que se salta
#     corriendo o se cruza por encima de una columna caida
#   - Losa del techo caida apoyada en una columna: se pasa por debajo (hay un hueco bajo de adorno
#     para cuando exista agacharse)
#   - Al fondo: muro roto con grieta (2.5 m, se trepa), escalera de piedra destruida (faltan dos
#     escalones: hay que saltar) y el borde de la terraza de los acantilados (3.6 m) para agarrarse

func build():
	spawn(1, Vector3(0, 0.3, 4), 0)
	# Muros laterales rotos [z inicio, z fin, alto]
	for s in [[-4, -9, 3.2], [-9.5, -13, 2.1], [-15, -21, 3.8], [-21.5, -24, 2.4], [-26, -34, 4.0]]:
		pier(Vector3(-8, 0, s[0]), Vector3(-7.2, s[2], s[1]), "stone")
		rubble(Vector3(-6.6, 0.1, (s[0] + s[1]) * 0.5), Vector2(0.5, 1.5), 4, int(s[2] * 10), "stone")
	for s in [[-4, -7, 2.6], [-10, -16, 3.5], [-18, -23, 2.2], [-25, -34, 3.0]]:
		pier(Vector3(7.2, 0, s[0]), Vector3(8, s[2], s[1]), "stone")
	# Puerta: pilar entero con medio arco, pilar roto, y las dovelas del arco caidas en el suelo
	pier(Vector3(-3.1, 0, -3.5), Vector3(-2.1, 4.2, -4.5), "stone")
	pier(Vector3(2.1, 0, -3.5), Vector3(3.1, 2.6, -4.5), "stone")
	arch(Vector3(0, 4.2, -4.0), 2.1, 0.5, 1.0, 0.0, 118.0, 180.0)
	for i in 5:
		box(Vector3(3.0 + i * 0.55, 0.22, -1.4 - (i % 2) * 0.7), Vector3(0.7, 0.45, 0.95), "stone", Vector3(4 * i, 20 + 25 * i, 6 - 3 * i), i < 3)
	box(Vector3(2.6, 2.75, -4.0), Vector3(1.0, 0.3, 1.0), "stone", Vector3(8, 30, 14), false)
	# Camino de losas (adorno) y pasto alrededor
	for i in 10:
		var z := 1.0 - i * 1.4
		blk(Vector3(-2.2 + (i % 3) * 0.3, 0.0, z), Vector3(2.0 - (i % 2) * 0.4, 0.22, z - 1.3), "stone_dark", false)
	grass(Vector2(-7, 10), Vector2(-2.5, -13), 0.25, 3.0, 1)
	grass(Vector2(2.5, 10), Vector2(7, -13), 0.25, 3.0, 2)
	bush(Vector3(-5.5, 0.2, 2.5), 1.0, 1)
	bush(Vector3(5.8, 0.2, -11.8), 0.8, 2)
	bush(Vector3(-6.0, 0.2, -2.0), 0.7, 3)
	# Escombros grandes (bloques tallados caidos; estorban: hay que esquivarlos o saltarlos)
	box(Vector3(-3.0, 0.3, -7.0), Vector3(1.4, 0.6, 1.0), "stone", Vector3(0, 20, 0))
	box(Vector3(2.6, 0.25, -8.4), Vector3(1.6, 0.5, 1.1), "stone", Vector3(0, -15, 0))
	box(Vector3(-0.6, 0.2, -10.2), Vector3(0.9, 0.4, 0.7), "stone_dark", Vector3(0, 40, 0))
	box(Vector3(4.2, 0.45, -10.8), Vector3(1.2, 0.9, 1.5), "stone", Vector3(0, 10, 0))
	box(Vector3(-4.6, 0.4, -11.6), Vector3(1.5, 0.8, 1.0), "stone", Vector3(0, -30, 0))
	rubble(Vector3(0, 0.1, -9), Vector2(5.5, 4), 26, 11, "stone")
	rock(Vector3(5.6, 0.4, -6.0), Vector3(1.4, 1.0, 1.2), Vector3(0, 30, 0), 1)
	# Muro bajo roto atravesado
	pier(Vector3(-7.2, 0, -13.0), Vector3(-1.2, 0.7, -13.8), "stone", false)
	blk(Vector3(-1.2, 0, -13.0), Vector3(1.4, 0.45, -13.8), "stone_dark")
	pier(Vector3(1.4, 0, -13.0), Vector3(7.2, 0.9, -13.8), "stone", false)
	# Piso viejo elevado (0.8 m) con dos huecos
	blk(Vector3(-6, 0, -15), Vector3(6, 0.8, -19), "stone_dark")
	blk(Vector3(-6, 0, -20.6), Vector3(6, 0.8, -24), "stone_dark")
	blk(Vector3(-6, 0, -26.2), Vector3(6, 0.8, -34), "stone_dark")
	rubble(Vector3(0, 0.1, -19.8), Vector2(5, 0.5), 10, 12, "stone_dark")
	rubble(Vector3(0, 0.1, -25.1), Vector2(5, 0.8), 12, 13, "stone_dark")
	# Columna caida que cruza la grieta (se puede caminar encima)
	fallen_column(Vector3(-3.4, 0.55, -25.1), 3.6, 0.45, 90.0)
	# Columnas del salon: una entera, una rota y un tambor tirado
	column(Vector3(-4.5, 0.8, -17), 3.6, 0.4)
	column(Vector3(4.5, 0.8, -16.5), 3.6, 0.4, true, 0.4)
	fallen_column(Vector3(3.0, 1.2, -18.0), 1.0, 0.4, 20.0)
	# Losa inclinada que forma un hueco bajo (adorno; para agacharse en el futuro)
	box(Vector3(4.6, 1.5, -22.3), Vector3(2.6, 0.3, 2.4), "stone_dark", Vector3(0, 0, -28))
	rubble(Vector3(5.0, 0.9, -22.3), Vector2(0.8, 1.0), 5, 14, "stone")
	# Losa del techo caida: se pasa por debajo (2.0 a 2.5 m libres)
	box(Vector3(0.6, 3.25, -28.5), Vector3(9, 0.4, 2.0), "stone_dark", Vector3(0, 0, 4))
	column(Vector3(4.8, 0.8, -28.5), 2.6, 0.35, true, 0.99)
	box(Vector3(-4.4, 1.7, -28.5), Vector3(1.2, 1.8, 2.0), "stone", Vector3(0, 8, 0))
	# Muro roto con una grieta (2.5 m): se trepa
	pier(Vector3(-6, 0.8, -30.6), Vector3(-2.6, 3.3, -32.4), "stone")
	box(Vector3(-4.3, 2.0, -30.58), Vector3(0.12, 1.9, 0.04), "rock_dark", Vector3(0, 0, 12), false)
	box(Vector3(-4.1, 2.9, -30.58), Vector3(0.1, 0.7, 0.04), "rock_dark", Vector3(0, 0, -20), false)
	blk(Vector3(-5.8, 3.3, -30.8), Vector3(-5.0, 3.34, -32.2), "moss", false)
	# Escalera de piedra destruida hasta la terraza (faltan los escalones 4 y 6: hay que saltar)
	for k in 7:
		var z0 := -29.6 - 0.6 * k
		var top := 0.8 + 0.4 * (k + 1)
		if k == 3 or k == 5:
			rubble(Vector3(3.5, 0.9, z0 - 0.3), Vector2(1.2, 0.3), 4, 20 + k, "stone")
			continue
		blk(Vector3(2.0, 0.8, z0), Vector3(5.0, top, z0 - 0.6), "stone")
		box(Vector3(3.5, top - 0.02, z0 - 0.05), Vector3(3.04, 0.06, 0.12), "stone_dark", Vector3.ZERO, false)
	pier(Vector3(5.0, 0.8, -29.6), Vector3(5.6, 2.4, -34), "stone", false)
	lamp(Vector3(0, 2.2, -28.5), Color(1.0, 0.8, 0.6), 0.6, 5)
