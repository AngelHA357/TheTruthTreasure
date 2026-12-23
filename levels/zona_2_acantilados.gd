@tool
extends "res://levels/level_kit.gd"
# Zona 2: los acantilados. Un camino tallado en la pared oeste de la montana que se ha desmoronado.
#   - Terraza de llegada (3.6 m) -> cornisa estrecha tallada en la roca, sostenida por vigas viejas
#     -> la cornisa se rompio: salto de 1.6 m
#   - Grieta horizontal en la pared (borde a 6.4 m, techo de roca a 1.2 m del borde): te cuelgas
#     desde la cornisa y te mueves de lado (A/D, en ambos sentidos); no se puede subir dentro de la grieta
#   - Al final de la grieta te sueltas (S) y caes a una plataforma de roca mas baja (2.6 m)
#   - Restos de un andamio viejo (dos plataformas de tablas a 5 m): salto corriendo y te agarras
#   - Del ultimo andamio saltas y te agarras del estribo del puente (zona 3, 7.4 m)

func build():
	spawn(2, Vector3(2, 3.65, -37), 0)
	# Macizo de la montana (pared oeste en x = -7)
	blk(Vector3(-30, 0, -30), Vector3(-7, 16, -50))
	blk(Vector3(-30, 0, -50), Vector3(-7, 6.4, -58))           # debajo de la grieta
	blk(Vector3(-30, 6.4, -50), Vector3(-8.6, 16, -58), "rock_dark")  # fondo de la grieta (1.6 m)
	blk(Vector3(-8.6, 7.6, -50), Vector3(-7, 16, -58))         # techo de la grieta
	blk(Vector3(-30, 0, -58), Vector3(-7, 16, -80))
	# Rocas grandes en la pared y arriba (rompen la forma de caja; ninguna toca un borde que se agarra)
	rock(Vector3(-7.4, 11.5, -36), Vector3(3.0, 4.5, 3.5), Vector3(0, 20, 10), 0)
	rock(Vector3(-7.3, 12.5, -44), Vector3(2.4, 3.5, 4.0), Vector3(10, 70, 0), 2)
	rock(Vector3(-7.2, 12.0, -62), Vector3(2.6, 5.0, 4.5), Vector3(0, 10, -8), 3)
	rock(Vector3(-7.4, 9.5, -72), Vector3(3.0, 6.0, 5.0), Vector3(5, 40, 0), 4)
	rock(Vector3(-7.6, 1.2, -66), Vector3(2.4, 2.4, 3.0), Vector3(0, 10, 0), 5, "rock", true)
	rock(Vector3(-12, 16.5, -40), Vector3(10, 5, 9), Vector3(5, 15, 0), 1)
	rock(Vector3(-14, 17.5, -56), Vector3(12, 7, 12), Vector3(0, 60, 5), 2)
	rock(Vector3(-12, 16.5, -72), Vector3(9, 5, 10), Vector3(0, -20, 4), 5)
	# Hilos de agua y musgo en la pared
	for z in [-42.5, -60.5, -67.0]:
		blk(Vector3(-7.02, 0, z), Vector3(-6.98, 15.8, z - 0.5), "moss", false)
	# Terraza de llegada (la cara sur es el muro que se trepa al final de la zona 1)
	rock_block(Vector3(-7, 0, -34), Vector3(6, 3.6, -40), "rock", false)
	rock(Vector3(3.5, 3.9, -38.5), Vector3(1.4, 1.0, 1.2), Vector3(0, 25, 0), 1, "rock", true)
	rock(Vector3(-4.5, 3.8, -35.4), Vector3(0.9, 0.6, 0.9), Vector3(0, -15, 0), 3, "rock", true)
	_dead_tree(Vector3(4.6, 3.6, -36.0))
	grass(Vector2(-6, -34.3), Vector2(5.5, -39.7), 3.6, 2.5, 21)
	bush(Vector3(1.0, 3.6, -39.2), 0.8, 4)
	rubble(Vector3(0, 3.65, -37), Vector2(5, 2.5), 12, 21)
	# Cornisa estrecha (0.9 m) tallada en la pared, rota a la mitad (hueco de 1.6 m)
	blk(Vector3(-7, 2.8, -40), Vector3(-6.1, 3.6, -47))
	blk(Vector3(-7, 2.8, -48.6), Vector3(-6.1, 3.6, -55))
	rock(Vector3(-6.6, 1.6, -47.8), Vector3(0.8, 0.7, 0.8), Vector3(20, 10, 35), 2, "rock_dark")   # pedazo que se cayo
	# Vigas viejas que sostenian el camino (salen de la pared bajo la cornisa)
	for z in [-41.0, -43.5, -46.0, -49.5, -52.0, -54.5]:
		stick(Vector3(-7.1, 2.68, z), Vector3(-6.05, 2.7, z), 0.08, "wood_old")
		stick(Vector3(-7.0, 1.6, z), Vector3(-6.25, 2.62, z), 0.06, "wood_old")
	stick(Vector3(-6.4, 2.6, -46.6), Vector3(-6.3, 1.2, -47.5), 0.07, "wood_old")   # viga rota colgando
	blk(Vector3(-6.4, 3.6, -41), Vector3(-6.1, 3.63, -46), "moss", false)
	blk(Vector3(-7.3, 6.4, -50), Vector3(-7.0, 6.43, -58), "moss", false)
	# Plataforma inferior bajo el final de la grieta
	rock_block(Vector3(-7, 0, -56), Vector3(-2.5, 2.6, -62))
	grass(Vector2(-6.8, -56.2), Vector2(-2.7, -61.8), 2.6, 2.0, 22)
	rubble(Vector3(-4.5, 2.65, -59.5), Vector2(1.6, 2.0), 6, 22)
	# Restos de un andamio viejo: dos plataformas de tablas sobre postes
	_scaffold(-1.0, 1.0, -58.0, -60.4, 5.0)
	_scaffold(-1.0, 1.2, -62.4, -64.6, 5.0)
	stick(Vector3(1.0, 5.0, -60.4), Vector3(1.0, 3.2, -62.4), 0.07, "wood_old")   # tabla rota entre los dos
	rope_between(Vector3(-0.9, 5.4, -60.3), Vector3(-0.9, 5.4, -62.5), 0.5)
	# Rocas al pie del acantilado
	rock(Vector3(-3.5, 0.6, -47), Vector3(2.4, 1.6, 2.0), Vector3(5, 30, 0), 0, "rock", true)
	rock(Vector3(2, 0.4, -52), Vector3(1.8, 1.2, 1.6), Vector3(0, -40, 6), 3, "rock", true)
	rubble(Vector3(-2, 0.1, -50), Vector2(4, 6), 16, 23)
	grass(Vector2(-6.5, -41), Vector2(9, -55), 0.25, 2.0, 24)
	pine(Vector3(5.5, 0, -46), 8.0)
	pine(Vector3(7.0, 0, -57), 6.5)
	bush(Vector3(3.5, 0.2, -61), 1.2, 5)

func _scaffold(x0: float, x1: float, z0: float, z1: float, top: float):
	plank_deck(x0, x1, z0, z1, top, int(-z0))
	var ins := 0.3
	var corners := [Vector2(x0 + ins, z0 - ins), Vector2(x1 - ins, z0 - ins), Vector2(x0 + ins, z1 + ins), Vector2(x1 - ins, z1 + ins)]
	for c in corners:
		post(Vector3(c.x, 0, c.y), top - 0.2, 0.11)
	# Travesanos y cruces
	stick(Vector3(x0 + ins, 2.4, z0 - ins), Vector3(x1 - ins, 2.4, z0 - ins), 0.06, "wood_old")
	stick(Vector3(x0 + ins, 2.4, z1 + ins), Vector3(x1 - ins, 2.4, z1 + ins), 0.06, "wood_old")
	stick(Vector3(x0 + ins, 0.4, z0 - ins), Vector3(x1 - ins, 4.6, z0 - ins), 0.05, "wood_old")
	stick(Vector3(x1 - ins, 0.4, z1 + ins), Vector3(x0 + ins, 4.6, z1 + ins), 0.05, "wood_old")
	stick(Vector3(x0 + ins, 0.4, z0 - ins), Vector3(x0 + ins, 4.6, z1 + ins), 0.05, "wood_old")

func _dead_tree(base: Vector3):
	cyl(base + Vector3(0, 1.4, 0), 0.16, 2.8, "wood_old", Vector3(4, 0, -6), true, 0.1)
	stick(base + Vector3(0.1, 2.2, 0), base + Vector3(0.9, 3.0, 0.2), 0.06, "wood_old", 0.02)
	stick(base + Vector3(-0.05, 1.9, 0), base + Vector3(-0.7, 2.6, -0.4), 0.05, "wood_old", 0.02)
