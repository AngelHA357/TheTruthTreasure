extends RefCounted
# Interpolacion suave (Catmull-Rom con tiempos) entre claves.
# Cada clave es un Array cuyo elemento 0 es el tiempo (0 a 1).

# Devuelve [k0, k1, k2, k3, u]: las cuatro claves alrededor de t y la fraccion dentro del tramo
static func segment(keys: Array, t: float) -> Array:
	var n := keys.size()
	var i := 0
	while i < n - 2 and t > keys[i + 1][0]:
		i += 1
	var k0 = keys[max(i - 1, 0)]
	var k1 = keys[i]
	var k2 = keys[i + 1]
	var k3 = keys[min(i + 2, n - 1)]
	var u: float = clamp((t - k1[0]) / (k2[0] - k1[0]), 0.0, 1.0)
	return [k0, k1, k2, k3, u]

# Valor del elemento idx de las claves en el tramo dado
static func sample(seg: Array, idx: int) -> float:
	return hermite(seg[0][idx], seg[1][idx], seg[2][idx], seg[3][idx],
		seg[0][0], seg[1][0], seg[2][0], seg[3][0], seg[4])

static func hermite(p0: float, p1: float, p2: float, p3: float, t0: float, t1: float, t2: float, t3: float, u: float) -> float:
	var dt := t2 - t1
	var m1: float = (p2 - p0) / maxf(t2 - t0, 0.0001) * dt
	var m2: float = (p3 - p1) / maxf(t3 - t1, 0.0001) * dt
	var u2 := u * u
	var u3 := u2 * u
	return (2 * u3 - 3 * u2 + 1) * p1 + (u3 - 2 * u2 + u) * m1 + (-2 * u3 + 3 * u2) * p2 + (u3 - u2) * m2
