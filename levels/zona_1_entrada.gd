@tool
extends "res://levels/level_kit.gd"
# Zona 1: la entrada derrumbada. Una construccion antigua medio enterrada al pie de la montana.
#   - Puerta rota y escombros: correr esquivando, saltar piedras bajas y un muro roto de 0.5-0.9 m
#   - Piso viejo elevado (0.8 m) con dos huecos: 1.6 m (se salta caminando rapido o corriendo) y 2.2 m (corriendo)
#   - Losa de techo caida apoyada en una columna: se pasa por debajo (hay un hueco bajo de adorno
#     para cuando exista agacharse)
#   - Muro de 2.5 m para trepar y, al fondo, el borde de la terraza de los acantilados (3.6 m):
#     saltas, te agarras y subes (sigue en la zona 2)

func build():
	spawn(1, Vector3(0, 0.05, 4), 0)
	# Muros laterales rotos de la construccion [z inicio, z fin, alto]
	for s in [[-4, -9, 3.2], [-9.5, -13, 2.1], [-15, -21, 3.8], [-21.5, -24, 2.4], [-26, -34, 4.0]]:
		blk(Vector3(-8, 0, s[0]), Vector3(-7.2, s[2], s[1]), "stone")
	for s in [[-4, -7, 2.6], [-10, -16, 3.5], [-18, -23, 2.2], [-25, -34, 3.0]]:
		blk(Vector3(7.2, 0, s[0]), Vector3(8, s[2], s[1]), "stone")
	# Puerta: un pilar entero, uno roto y el dintel caido
	blk(Vector3(-3.1, 0, -3.5), Vector3(-2.1, 4.6, -4.5), "stone")
	blk(Vector3(2.1, 0, -3.5), Vector3(3.1, 2.8, -4.5), "stone")
	box(Vector3(4.8, 0.4, -2.0), Vector3(4.0, 0.7, 0.9), "stone", Vector3(0, 25, 6))
	box(Vector3(2.6, 3.0, -4.0), Vector3(1.0, 0.5, 1.0), "stone_dark", Vector3(10, 30, 18), false)
	# Losas del patio (adorno)
	for i in 10:
		var z := 1.0 - i * 1.4
		blk(Vector3(-2.2 + (i % 3) * 0.3, 0.0, z), Vector3(2.0 - (i % 2) * 0.4, 0.02, z - 1.3), "stone_dark", false)
	# Escombros grandes (estorban: hay que esquivarlos o saltarlos)
	box(Vector3(-3.0, 0.3, -7.0), Vector3(1.4, 0.6, 1.0), "stone", Vector3(0, 20, 0))
	box(Vector3(2.6, 0.25, -8.4), Vector3(1.6, 0.5, 1.1), "stone", Vector3(0, -15, 0))
	box(Vector3(-0.6, 0.2, -10.2), Vector3(0.9, 0.4, 0.7), "stone_dark", Vector3(0, 40, 0))
	box(Vector3(4.2, 0.45, -10.8), Vector3(1.2, 0.9, 1.5), "stone", Vector3(0, 10, 0))
	box(Vector3(-4.6, 0.4, -11.6), Vector3(1.5, 0.8, 1.0), "stone", Vector3(0, -30, 0))
	rubble(Vector3(0, 0, -9), Vector2(5.5, 4), 30, 11, "stone")
	# Muro bajo roto atravesado (0.7 y 0.9 m, con un tramo de 0.45 m en medio)
	blk(Vector3(-7.2, 0, -13.0), Vector3(-1.2, 0.7, -13.8), "stone")
	blk(Vector3(-1.2, 0, -13.0), Vector3(1.4, 0.45, -13.8), "stone_dark")
	blk(Vector3(1.4, 0, -13.0), Vector3(7.2, 0.9, -13.8), "stone")
	# Piso viejo elevado con dos huecos (al fondo de los huecos esta el valle; se sale saltando al piso)
	blk(Vector3(-6, 0, -15), Vector3(6, 0.8, -19), "stone")
	blk(Vector3(-6, 0, -20.6), Vector3(6, 0.8, -24), "stone")
	blk(Vector3(-6, 0, -26.2), Vector3(6, 0.8, -34), "stone")
	rubble(Vector3(0, 0, -19.8), Vector2(5, 0.5), 10, 12, "stone_dark")
	rubble(Vector3(0, 0, -25.1), Vector2(5, 0.8), 12, 13, "stone_dark")
	# Columna rota de adorno sobre el primer piso
	cyl(Vector3(-4.5, 1.9, -17), 0.4, 2.2, "stone")
	cyl(Vector3(4.5, 1.3, -16.5), 0.4, 1.0, "stone")
	box(Vector3(3.2, 1.2, -18.0), Vector3(0.8, 0.8, 2.4), "stone", Vector3(0, 70, 90))  # tambor de columna tirado
	# Losa inclinada que forma un hueco bajo (adorno; para agacharse en el futuro)
	box(Vector3(4.6, 1.5, -22.3), Vector3(2.6, 0.3, 2.4), "stone_dark", Vector3(0, 0, -28))
	# Losa de techo caida: se pasa por debajo (2.0 a 2.5 m libres)
	box(Vector3(0.6, 3.25, -28.5), Vector3(9, 0.4, 2.0), "stone_dark", Vector3(0, 0, 4))
	cyl(Vector3(4.8, 2.1, -28.5), 0.35, 2.6, "stone")
	box(Vector3(-4.4, 1.7, -28.5), Vector3(1.2, 1.8, 2.0), "stone", Vector3(0, 8, 0))
	# Muro de 2.5 m para trepar (arriba se puede saltar a la terraza)
	blk(Vector3(-6, 0.8, -30.6), Vector3(-2.6, 3.3, -32.4), "stone")
	blk(Vector3(-5.8, 3.3, -30.8), Vector3(-5.0, 3.32, -32.2), "moss", false)
	pine(Vector3(-11, 0, -2), 6.0)
	pine(Vector3(11, 0, -14), 7.0)
