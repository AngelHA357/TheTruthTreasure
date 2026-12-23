@tool
extends "res://levels/level_kit.gd"
# Zona 2: los acantilados. Un camino sobre la pared oeste de la montana.
#   - Terraza de llegada (3.6 m) -> cornisa estrecha pegada a la pared -> la cornisa se rompe: salto
#   - Grieta horizontal en la pared (borde a 6.4 m, techo de roca a 1.2 m del borde): te cuelgas
#     desde la cornisa y te mueves de lado (A/D, en ambos sentidos); no se puede subir dentro de la grieta
#   - Al final de la grieta te sueltas (S) y caes a una plataforma de roca mas baja (2.6 m)
#   - Salientes separados (5.0 m): salto corriendo y te agarras de cada uno
#   - Sigue en la zona 3 (estribo del puente, 7.4 m)

func build():
	spawn(2, Vector3(2, 3.65, -37), 0)
	# Macizo de la montana (pared oeste en x = -7)
	blk(Vector3(-30, 0, -30), Vector3(-7, 16, -50))
	blk(Vector3(-30, 0, -50), Vector3(-7, 6.4, -58))           # debajo de la grieta
	blk(Vector3(-30, 6.4, -50), Vector3(-8.6, 16, -58))        # fondo de la grieta (1.6 m)
	blk(Vector3(-8.6, 7.6, -50), Vector3(-7, 16, -58), "rock_dark")  # techo de la grieta
	blk(Vector3(-30, 0, -58), Vector3(-7, 16, -80))
	# Picos irregulares encima del macizo (solo silueta)
	box(Vector3(-16, 18, -38), Vector3(14, 6, 10), "rock", Vector3(8, 15, -6))
	box(Vector3(-19, 19.5, -55), Vector3(12, 9, 14), "rock", Vector3(-5, 30, 7))
	box(Vector3(-14, 17.5, -72), Vector3(12, 5, 12), "rock", Vector3(4, -20, 5))
	# Terraza de llegada (la cara sur es el muro que se trepa al final de la zona 1)
	blk(Vector3(-7, 0, -34), Vector3(6, 3.6, -40))
	box(Vector3(3.5, 4.1, -38.5), Vector3(1.4, 1.0, 1.1), "rock", Vector3(0, 25, 0))
	box(Vector3(-4.5, 3.9, -35.2), Vector3(0.9, 0.6, 0.8), "rock", Vector3(0, -15, 0))
	_dead_tree(Vector3(4.6, 3.6, -36.0))
	rubble(Vector3(0, 3.6, -37), Vector2(5, 2.5), 14, 21)
	# Cornisa estrecha (0.9 m) pegada a la pared, rota a la mitad (hueco de 1.6 m)
	blk(Vector3(-7, 2.8, -40), Vector3(-6.1, 3.6, -47))
	blk(Vector3(-7, 2.8, -48.6), Vector3(-6.1, 3.6, -55))
	box(Vector3(-6.6, 2.2, -47.8), Vector3(0.7, 0.9, 0.8), "rock_dark", Vector3(20, 10, 35), false)  # pedazo que se cayo
	# Musgo en la orilla de la grieta y de la cornisa
	blk(Vector3(-7.3, 6.4, -50), Vector3(-7.0, 6.43, -58), "moss", false)
	blk(Vector3(-6.4, 3.6, -41), Vector3(-6.1, 3.62, -46), "moss", false)
	# Plataforma inferior bajo el final de la grieta
	blk(Vector3(-7, 0, -56), Vector3(-2.5, 2.6, -62))
	rubble(Vector3(-4.5, 2.6, -59.5), Vector2(1.6, 2.0), 8, 22)
	# Salientes separados
	blk(Vector3(-1, 0, -58), Vector3(1, 5.0, -60.4))
	blk(Vector3(-1, 0, -62.4), Vector3(1.2, 5.0, -64.6))
	box(Vector3(0.1, 5.05, -59.2), Vector3(1.4, 0.1, 1.8), "moss", Vector3.ZERO, false)
	# Rocas al pie del acantilado
	box(Vector3(-3.5, 0.6, -47), Vector3(2.2, 1.2, 1.8), "rock", Vector3(5, 30, 0))
	box(Vector3(2, 0.5, -52), Vector3(1.6, 1.0, 1.4), "rock", Vector3(0, -40, 6))
	rubble(Vector3(-2, 0, -50), Vector2(4, 6), 18, 23)
	pine(Vector3(4.5, 0, -46), 7.0)
	pine(Vector3(5.5, 0, -55), 5.5)

func _dead_tree(base: Vector3):
	cyl(base + Vector3(0, 1.4, 0), 0.16, 2.8, "wood_old", Vector3(4, 0, -6), true, 0.1)
	cyl(base + Vector3(0.4, 2.5, 0.1), 0.06, 1.3, "wood_old", Vector3(0, 0, -50), false, 0.03)
	cyl(base + Vector3(-0.35, 2.1, -0.2), 0.05, 1.0, "wood_old", Vector3(30, 0, 45), false, 0.02)
