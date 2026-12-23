extends RefCounted
# Apariencia del personaje: ropa, cara y pelo generados con codigo sobre la malla CC0 (Male Base Mesh).
# Lo usan tools/build_appearance.gd (solo la malla) y tools/build_character.gd (todo).
#
# Como funciona (sin tocar esqueleto, animaciones ni IK):
#  - La ropa y el pelo son "capas": copias de los triangulos del cuerpo empujadas hacia afuera por la
#    normal. Usan los mismos huesos y pesos que el cuerpo, asi que se doblan exactamente igual.
#  - Las piezas rigidas (ojos, nariz, labios, orejas, cejas, hebilla, bolsillos, bolsa de cadera) van pegadas
#    al 100 % a un hueso (cabeza, cadera o muslo).
#  - Todo queda en una sola ArrayMesh con varias superficies (piel, ropa, pelo, ojos), que la escena
#    ya usa: assets/characters/human/human_colored_mesh.res.
# Medidas en unidades de la malla original (la escena la escala a 0.9): la cara mira a +X, arriba es +Y,
# el lado izquierdo (.L) esta en -Z.

enum { SKIN, SHIRT, PANTS, BELT, BOOT, GLOVE, WRAP, HAIR, STRAP }   # STRAP: cuero de la bolsa

const COL := {
	SKIN: Color(0.80, 0.58, 0.45),
	SHIRT: Color(0.24, 0.34, 0.34),     # camiseta verde azulada gastada
	PANTS: Color(0.36, 0.31, 0.23),     # pantalon cargo caqui
	BELT: Color(0.20, 0.12, 0.07),
	BOOT: Color(0.24, 0.15, 0.09),
	GLOVE: Color(0.11, 0.09, 0.08),
	WRAP: Color(0.33, 0.24, 0.16),
	HAIR: Color(0.11, 0.07, 0.045),
	STRAP: Color(0.26, 0.17, 0.10),
}
# Cuanto se separa cada capa del cuerpo
const OFFSET := {
	SHIRT: 0.008, PANTS: 0.010, BELT: 0.017, BOOT: 0.015, GLOVE: 0.004, WRAP: 0.011, HAIR: 0.009, STRAP: 0.014,
}
const SOLE := Color(0.07, 0.06, 0.055)
const LIP := Color(0.63, 0.37, 0.32)
const METAL := Color(0.58, 0.50, 0.33)

# Alturas (y) y cortes
const BELT_LO := 0.018
const BELT_HI := 0.058
const BOOT_TOP := -0.70
const SLEEVE := 0.42       # fraccion del brazo que cubre la manga
const WRAP_FROM := 0.70    # fraccion del antebrazo donde empieza la muñequera
const EYE_Y := 0.830
const EYE_Z := 0.033
const BROW_Y := 0.853
const MOUTH_Y := 0.760

var verts: PackedVector3Array
var norms: PackedVector3Array
var uvs: PackedVector2Array
var bones: PackedInt32Array
var weights: PackedFloat32Array
var index: PackedInt32Array
var per := 4
var skin: Skin
var bind := {}        # nombre de hueso -> indice en la piel
var bone_pos := {}    # nombre de hueso -> posicion de reposo (espacio de la malla)
var dom := []         # hueso que mas mueve cada vertice
var smooth_n := []    # normal promediada por posicion (las capas no se abren en las costuras)
var front_sign := 1.0 # orden de los vertices que la malla usa para la cara de adelante

func build(mi: MeshInstance3D) -> ArrayMesh:
	var src: Mesh = mi.mesh
	var arr: Array = src.surface_get_arrays(0)
	verts = arr[Mesh.ARRAY_VERTEX]
	norms = arr[Mesh.ARRAY_NORMAL]
	uvs = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	bones = arr[Mesh.ARRAY_BONES]
	weights = arr[Mesh.ARRAY_WEIGHTS]
	index = arr[Mesh.ARRAY_INDEX]
	per = bones.size() / verts.size()
	skin = mi.skin
	for i in skin.get_bind_count():
		bind[String(skin.get_bind_name(i))] = i
		bone_pos[String(skin.get_bind_name(i))] = skin.get_bind_pose(i).affine_inverse().origin
	_prepare()

	# 1) Cuerpo: piel; lo que queda bajo la ropa se pinta del color de la ropa (si asoma no se nota)
	_tri_regions()
	var covered := {}
	var bare := {}
	for t in tri_region.size():
		for k in 3:
			var vi := index[t * 3 + k]
			if tri_region[t] < 0:
				bare[vi] = true
			else:
				covered[vi] = tri_region[t]
	var colors := PackedColorArray()
	colors.resize(verts.size())
	for vi in verts.size():
		var r: int = covered[vi] if covered.has(vi) and not bare.has(vi) else SKIN
		colors[vi] = _color(r, verts[vi])
	arr[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, src.surface_get_format(0) | Mesh.ARRAY_FORMAT_COLOR)
	out.surface_set_material(0, _mat(0.55, 0.0, false))

	# 2) Ropa (capas + piezas pegadas a huesos)
	var cloth := _Builder.new(per, front_sign)
	_shells(cloth, [SHIRT, PANTS, BOOT, GLOVE])
	_cloth_pieces(cloth)
	_rings(cloth)
	cloth.commit(out, _mat(0.92, 0.0, true))
	# 3) Pelo
	var hair := _Builder.new(per, front_sign)
	_hair_shell(hair)
	hair.commit(out, _mat(0.62, 0.0, true))
	# 4) Cara (nariz, labios, orejas, cejas, pestañas) con el material de piel
	var face := _Builder.new(per, front_sign)
	_face(face)
	face.commit(out, _mat(0.55, 0.0, false))
	# 5) Ojos brillantes
	var eyes := _Builder.new(per, front_sign)
	_eyes(eyes)
	eyes.commit(out, _mat(0.12, 0.0, false))
	return out

# ---------------- Preparacion ----------------
func _prepare():
	dom.resize(verts.size())
	for vi in verts.size():
		var best := -1.0
		var bn := ""
		for k in per:
			var w := weights[vi * per + k]
			if w > best:
				best = w
				var bi := bones[vi * per + k]
				bn = String(skin.get_bind_name(bi)) if bi < skin.get_bind_count() else ""
		dom[vi] = bn
	var acc := {}
	for vi in verts.size():
		var key := Vector3i((verts[vi] * 20000.0).round())
		acc[key] = acc.get(key, Vector3.ZERO) + norms[vi]
	smooth_n.resize(verts.size())
	for vi in verts.size():
		var key := Vector3i((verts[vi] * 20000.0).round())
		smooth_n[vi] = (acc[key] as Vector3).normalized()
	# Orden de los vertices de la cara de adelante (para que las piezas nuevas se iluminen bien)
	var s := 0.0
	for t in range(0, min(index.size(), 600), 3):
		var a := verts[index[t]]
		var n := (verts[index[t + 1]] - a).cross(verts[index[t + 2]] - a)
		s += signf(n.dot(norms[index[t]] + norms[index[t + 1]] + norms[index[t + 2]]))
	front_sign = 1.0 if s >= 0.0 else -1.0

# Fraccion de p sobre el segmento de un hueso al siguiente
func _frac(p: Vector3, a: String, b: String) -> float:
	var pa: Vector3 = bone_pos[a]
	var d: Vector3 = bone_pos[b] - pa
	return (p - pa).dot(d) / d.length_squared()

func _region(p: Vector3, bn: String) -> int:
	if bn == "spine.005":
		return HAIR if _is_hair(p) else SKIN
	if bn == "spine.004":
		return SKIN
	var torso := bn in ["spine", "spine.001", "spine.002", "spine.003"] or bn.begins_with("shoulder") or bn.begins_with("pelvis")
	if torso:
		return SHIRT if p.y >= (BELT_LO + BELT_HI) * 0.5 else PANTS
	for s in ["L", "R"]:
		if bn == "upper_arm." + s:
			return SHIRT if _frac(p, "upper_arm." + s, "forearm." + s) < SLEEVE else SKIN
		if bn == "forearm." + s:
			return SKIN
		if bn == "hand." + s or bn == "thumb.01." + s:
			return GLOVE
	if bn.begins_with("thigh"):
		return PANTS
	if bn.begins_with("shin"):
		return PANTS if p.y > BOOT_TOP else BOOT
	if bn.begins_with("foot") or bn.begins_with("toe") or bn.begins_with("heel"):
		return BOOT
	return SKIN

func _is_hair(p: Vector3) -> bool:
	if p.y > 0.885:
		return true
	if p.x < 0.045 and p.y > 0.845:     # sienes
		return true
	if p.x < -0.005 and p.y > 0.79:     # detras de las orejas
		return true
	return p.x < -0.03 and p.y > 0.735                     # nuca

func _color(r: int, p: Vector3) -> Color:
	var c: Color = COL[r]
	match r:
		BOOT:
			if p.y < -0.985:
				c = SOLE
		SHIRT:
			c = c.lightened(clampf((p.y - 0.3) * 0.25, 0.0, 0.08))
		PANTS:
			c = c.darkened(clampf((-0.3 - p.y) * 0.3, 0.0, 0.10))
		HAIR:
			c = c.lightened(clampf((p.y - 0.88) * 0.8, 0.0, 0.05))
	return c

func _offset(r: int, p: Vector3) -> float:
	var o: float = OFFSET[r]
	if r == HAIR:
		o += 0.010 * smoothstep(0.86, 0.95, p.y) + 0.005 * smoothstep(0.0, -0.08, p.x)
	elif r == BOOT and p.y < -0.97:
		o += 0.004   # suela
	return o

# ---------------- Capas ----------------
# Zona de cada triangulo: ropa solo si sus 3 vertices son ropa (toma la zona que mas se repite);
# pelo si los 3 son pelo; si toca piel, -1 (sin capa). Asi los bordes siguen las aristas de la malla.
var tri_region := PackedInt32Array()
func _tri_regions():
	tri_region.resize(index.size() / 3)
	for t in range(0, index.size(), 3):
		var r0 := _region(verts[index[t]], dom[index[t]])
		var r1 := _region(verts[index[t + 1]], dom[index[t + 1]])
		var r2 := _region(verts[index[t + 2]], dom[index[t + 2]])
		var r := -1
		if r0 == HAIR and r1 == HAIR and r2 == HAIR:
			r = HAIR
		elif not SKIN in [r0, r1, r2] and not HAIR in [r0, r1, r2]:
			r = r1 if r1 == r2 else r0
		tri_region[t / 3] = r

func _shells(b: _Builder, regions: Array):
	var remap := {}
	for t in range(0, index.size(), 3):
		var tri := [index[t], index[t + 1], index[t + 2]]
		var r: int = tri_region[t / 3]
		if not r in regions:
			continue
		var ids := []
		for vi in tri:
			var key: int = vi * 16 + r
			if not remap.has(key):
				var p := verts[vi]
				var n: Vector3 = smooth_n[vi]
				var bs := PackedInt32Array()
				var ws := PackedFloat32Array()
				for k in per:
					bs.append(bones[vi * per + k])
					ws.append(weights[vi * per + k])
				remap[key] = b.vertex(p + n * _offset(r, p), n, _color(r, p), bs, ws, uvs[vi] if uvs.size() > 0 else Vector2.ZERO)
			ids.append(remap[key])
		b.tri_raw(ids[0], ids[1], ids[2])

# Pelo: toma todo triangulo que toque un vertice de pelo; los vertices de fuera se suben hasta el
# borde del pelo, asi la linea del pelo queda pareja aunque la malla tenga pocas filas.
func _hair_shell(b: _Builder):
	var is_h := []
	is_h.resize(verts.size())
	for vi in verts.size():
		is_h[vi] = dom[vi] == "spine.005" and _is_hair(verts[vi])
	var toward := {}
	var count := {}
	for t in range(0, index.size(), 3):
		for k in 3:
			var vi := index[t + k]
			if is_h[vi]:
				continue
			for k2 in 3:
				var vj := index[t + k2]
				if is_h[vj]:
					toward[vi] = toward.get(vi, Vector3.ZERO) + verts[vj]
					count[vi] = count.get(vi, 0) + 1
	var ids := {}
	for t in range(0, index.size(), 3):
		var tri := [index[t], index[t + 1], index[t + 2]]
		if not (is_h[tri[0]] or is_h[tri[1]] or is_h[tri[2]]):
			continue
		if not (dom[tri[0]] == "spine.005" and dom[tri[1]] == "spine.005" and dom[tri[2]] == "spine.005"):
			continue
		var out := []
		for vi in tri:
			if not ids.has(vi):
				var p := verts[vi]
				if not is_h[vi]:
					var target: Vector3 = toward[vi] / count[vi]
					var lo := 0.0
					var hi := 1.0
					for it in 12:
						var mid := (lo + hi) * 0.5
						if _is_hair(p.lerp(target, mid)):
							hi = mid
						else:
							lo = mid
					p = p.lerp(target, hi)
				var n: Vector3 = smooth_n[vi]
				var bs := PackedInt32Array()
				var ws := PackedFloat32Array()
				for k in per:
					bs.append(bones[vi * per + k])
					ws.append(weights[vi * per + k])
				ids[vi] = b.vertex(p + n * _offset(HAIR, p), n, _color(HAIR, p), bs, ws, uvs[vi] if uvs.size() > 0 else Vector2.ZERO)
			out.append(ids[vi])
		b.tri_raw(out[0], out[1], out[2])

# ---------------- Rayos contra el cuerpo ----------------
func _hit(from: Vector3, dir: Vector3, allowed: Array) -> Vector3:
	var best := INF
	var out := from
	for t in range(0, index.size(), 3):
		var ok := false
		for k in 3:
			for pre in allowed:
				if String(dom[index[t + k]]).begins_with(pre):
					ok = true
		if not ok:
			continue
		var h = Geometry3D.ray_intersects_triangle(from, dir, verts[index[t]], verts[index[t + 1]], verts[index[t + 2]])
		if h != null:
			var dd: float = (h - from).length()
			if dd < best:
				best = dd
				out = h
	return out

func _front(y: float, z: float, allowed := ["spine.005", "spine.004"]) -> float:
	return _hit(Vector3(1.0, y, z), Vector3.LEFT, allowed).x

# ---------------- Cara ----------------
func _face(b: _Builder):
	var head: int = bind["spine.005"]
	var skin_c: Color = COL[SKIN]
	# Nariz: puente inclinado, punta y aletas
	var fx := _front(0.81, 0.0)
	b.ellipsoid(Vector3(fx - 0.001, 0.808, 0.0), Vector3(0.011, 0.026, 0.0085), Basis(Vector3.BACK, 0.28), skin_c, head)
	b.ellipsoid(Vector3(fx + 0.008, 0.790, 0.0), Vector3(0.0075, 0.0070, 0.0075), Basis(), skin_c, head)
	for s in [-1.0, 1.0]:
		b.ellipsoid(Vector3(fx + 0.0, 0.787, 0.0095 * s), Vector3(0.0065, 0.0055, 0.0055), Basis(), skin_c.darkened(0.04), head)
	# Labios
	var mx := _front(MOUTH_Y, 0.0)
	b.ellipsoid(Vector3(mx - 0.003, MOUTH_Y + 0.0038, 0.0), Vector3(0.0045, 0.0034, 0.016), Basis(), LIP.darkened(0.08), head)
	b.ellipsoid(Vector3(mx - 0.003, MOUTH_Y - 0.0040, 0.0), Vector3(0.0050, 0.0042, 0.0145), Basis(), LIP, head)
	# Orejas
	for s in [-1.0, 1.0]:
		var side := _hit(Vector3(-0.004, 0.818, 1.0 * s), Vector3(0, 0, -s), ["spine.005"])
		b.ellipsoid(side + Vector3(0, 0, 0.002 * s), Vector3(0.015, 0.025, 0.0065), Basis(Vector3.BACK, 0.18), skin_c.darkened(0.04), head)
	# Cejas y linea de pestañas: siguen la curva de la frente
	for s in [-1.0, 1.0]:
		# en tramos cortos para que no se hundan en la curva de la frente
		var zs := [0.016, 0.026, 0.036, 0.046]
		var ys := [BROW_Y - 0.001, BROW_Y + 0.0015, BROW_Y + 0.001, BROW_Y - 0.003]
		for k in 3:
			_on_surface_bar(b, ys[k], zs[k] * s, zs[k + 1] * s, 0.003, Vector3(0.006, 0.0055 - 0.001 * k, 0.0), COL[HAIR], head, ys[k] - ys[k + 1])

# Barra pegada a la superficie de la cara entre z0 y z1 a la altura y
func _on_surface_bar(b: _Builder, y: float, z0: float, z1: float, lift: float, size: Vector3, c: Color, bone: int, droop: float):
	var p0 := Vector3(_front(y, z0), y, z0)
	var p1 := Vector3(_front(y - droop, z1), y - droop, z1)
	var along := p1 - p0
	var zaxis := along.normalized()
	var xaxis := Vector3.UP.cross(zaxis).normalized()
	if xaxis.x < 0.0:
		xaxis = -xaxis
	var yaxis := zaxis.cross(xaxis).normalized()
	if yaxis.y < 0.0:
		yaxis = -yaxis
	var basis := Basis(xaxis, yaxis, zaxis)
	b.box((p0 + p1) * 0.5 + xaxis * lift, Vector3(size.x, size.y, along.length()), basis, c, bone)

func _eyes(b: _Builder):
	var head: int = bind["spine.005"]
	for s in [-1.0, 1.0]:
		var z: float = EYE_Z * s
		var c := Vector3(_front(EYE_Y, z) - 0.0055, EYE_Y, z)
		b.ellipsoid(c, Vector3.ONE * 0.0105, Basis(), Color.WHITE, head, 24, 16, func(dir: Vector3) -> Color:
			var f := dir.dot(Vector3(1.0, -0.04, 0.0).normalized())
			if f > 0.945:
				return Color(0.03, 0.025, 0.02)
			if f > 0.77:
				return Color(0.27, 0.17, 0.09)
			return Color(0.90, 0.88, 0.84))

# ---------------- Piezas de la ropa ----------------
func _cloth_pieces(b: _Builder):
	var hips: int = bind["spine"]
	# Hebilla del cinturon
	var by := (BELT_LO + BELT_HI) * 0.5
	var bx := _front(by, 0.0, ["spine", "pelvis"]) + OFFSET[BELT]
	b.box(Vector3(bx + 0.002, by, 0.0), Vector3(0.006, 0.034, 0.042), Basis(), METAL, hips)
	b.box(Vector3(bx + 0.004, by, 0.0), Vector3(0.004, 0.022, 0.028), Basis(), COL[BELT], hips)
	# Bolsa de cuero en la cadera izquierda (donde termina la correa)
	var side := _hit(Vector3(0.0, 0.005, -1.0), Vector3.BACK, ["spine", "pelvis", "thigh"])
	b.box(side + Vector3(-0.005, -0.012, -0.024), Vector3(0.075, 0.065, 0.035), Basis(Vector3.RIGHT, 0.08), COL[STRAP].darkened(0.1), hips)
	b.box(side + Vector3(-0.005, 0.016, -0.026), Vector3(0.079, 0.018, 0.04), Basis(Vector3.RIGHT, 0.08), COL[STRAP], hips)
	# Bolsillos laterales del pantalon cargo
	for s in ["L", "R"]:
		var th: int = bind["thigh." + s]
		var sz := -1.0 if s == "L" else 1.0
		var tp: Vector3 = bone_pos["thigh." + s]
		var y := -0.24
		var p := _hit(Vector3(tp.x, y, sz), Vector3(0, 0, -sz), ["thigh." + s])
		b.box(p + Vector3(0, 0, sz * 0.012), Vector3(0.07, 0.075, 0.018), Basis(), COL[PANTS].darkened(0.08), th)
		b.box(p + Vector3(0, 0.033, sz * 0.016), Vector3(0.074, 0.02, 0.022), Basis(), COL[PANTS].darkened(0.14), th)

# Aros que tapan los cortes de la ropa: cinturon, bocas de las botas, mangas y muñequeras.
# Se miden con rayos alrededor del hueso y van pegados al 100 % a ese hueso.
func _rings(b: _Builder):
	var bm := (BELT_LO + BELT_HI) * 0.5
	_ring(b, Vector3(0.02, bm, 0.0), Vector3.UP, BELT_HI - BELT_LO, OFFSET[BELT], "spine", ["spine", "pelvis"], COL[BELT], 0.4)
	for s in ["L", "R"]:
		var sh: Vector3 = bone_pos["shin." + s]
		var ft: Vector3 = bone_pos["foot." + s]
		var k := (BOOT_TOP - sh.y) / (ft.y - sh.y)
		_ring(b, sh.lerp(ft, k), ft - sh, 0.035, OFFSET[BOOT] + 0.004, "shin." + s, ["shin." + s], COL[BOOT].darkened(0.15), 0.25)
		var ua: Vector3 = bone_pos["upper_arm." + s]
		var fa: Vector3 = bone_pos["forearm." + s]
		_ring(b, ua.lerp(fa, SLEEVE - 0.03), fa - ua, 0.03, OFFSET[SHIRT] + 0.004, "upper_arm." + s, ["upper_arm." + s, "shoulder." + s], COL[SHIRT].darkened(0.12), 0.2)
		var hd: Vector3 = bone_pos["hand." + s]
		for f in [WRAP_FROM + 0.05, WRAP_FROM + 0.17]:
			_ring(b, fa.lerp(hd, f), hd - fa, 0.045, OFFSET[WRAP], "forearm." + s, ["forearm." + s], COL[WRAP], 0.15)

func _ring(b: _Builder, c: Vector3, axis: Vector3, width: float, out: float, bone_name: String, allowed: Array, col: Color, probe: float, segs := 20):
	axis = axis.normalized()
	var ref := Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT)) < 0.9 else Vector3.BACK
	var u := axis.cross(ref).normalized()
	var w := axis.cross(u).normalized()
	var bone: int = bind[bone_name]
	var radii := []
	for i in segs:
		var a := TAU * i / segs
		var d := u * cos(a) + w * sin(a)
		var from := c + d * probe
		var h := _hit(from, -d, allowed)
		radii.append((h - c).dot(d) if h != from else -1.0)
	var known := radii.filter(func(r): return r > 0.0)
	var avg: float = 0.05 if known.is_empty() else known.reduce(func(x, y): return x + y) / known.size()
	var ids := []
	var pts := []
	for i in segs + 1:
		var a := TAU * (i % segs) / segs
		var d := u * cos(a) + w * sin(a)
		var r: float = radii[i % segs] if radii[i % segs] > 0.0 else avg
		var p := c + d * (r + out)
		for e in [-0.5, 0.5]:
			var q: Vector3 = p + axis * width * e
			ids.append(b.rigid(q, d, col.lightened(0.04) if e > 0.0 else col, bone))
			pts.append(q)
	for i in segs:
		var o := i * 2
		var d := u * cos(TAU * (i + 0.5) / segs) + w * sin(TAU * (i + 0.5) / segs)
		b.tri(ids[o], ids[o + 1], ids[o + 2], pts[o], pts[o + 1], pts[o + 2], d)
		b.tri(ids[o + 1], ids[o + 3], ids[o + 2], pts[o + 1], pts[o + 3], pts[o + 2], d)

func _mat(rough: float, metal: float, two_sided: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = metal
	if two_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

# ---------------- Constructor de superficies con piel (huesos y pesos) ----------------
class _Builder:
	var st := SurfaceTool.new()
	var n := 0
	var per := 4
	var sign := 1.0
	var empty := true

	func _init(p: int, s: float):
		per = p
		sign = s
		st.set_skin_weight_count(SurfaceTool.SKIN_8_WEIGHTS if per == 8 else SurfaceTool.SKIN_4_WEIGHTS)
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func vertex(p: Vector3, nrm: Vector3, c: Color, bs: PackedInt32Array, ws: PackedFloat32Array, uv := Vector2.ZERO) -> int:
		st.set_normal(nrm)
		st.set_color(c)
		st.set_uv(uv)
		st.set_bones(bs)
		st.set_weights(ws)
		st.add_vertex(p)
		n += 1
		empty = false
		return n - 1

	func rigid(p: Vector3, nrm: Vector3, c: Color, bone: int) -> int:
		var bs := PackedInt32Array()
		var ws := PackedFloat32Array()
		bs.resize(per)
		ws.resize(per)
		bs[0] = bone
		ws[0] = 1.0
		return vertex(p, nrm, c, bs, ws)

	func tri_raw(a: int, b: int, c: int):
		st.add_index(a)
		st.add_index(b)
		st.add_index(c)

	# Triangulo con la cara de adelante hacia la normal dada
	func tri(a: int, b: int, c: int, pa: Vector3, pb: Vector3, pc: Vector3, out_n: Vector3):
		var s := signf((pb - pa).cross(pc - pa).dot(out_n))
		if s == sign or s == 0.0:
			tri_raw(a, b, c)
		else:
			tri_raw(a, c, b)

	func ellipsoid(center: Vector3, r: Vector3, basis: Basis, c: Color, bone: int, segs := 14, rings := 10, color_fn = null):
		var base := n
		var pts := []
		for i in rings + 1:
			var v := PI * float(i) / rings
			for j in segs + 1:
				var u := TAU * float(j) / segs
				var d := Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u))
				var p := center + basis * (d * r)
				var nrm := (basis * (d / r)).normalized()
				var col: Color = c if color_fn == null else color_fn.call((basis * d).normalized())
				rigid(p, nrm, col, bone)
				pts.append([p, nrm])
		for i in rings:
			for j in segs:
				var a := base + i * (segs + 1) + j
				var b2 := a + segs + 1
				var la := a - base
				var lb := b2 - base
				var out_n: Vector3 = pts[la][1] + pts[lb + 1][1]
				tri(a, b2, a + 1, pts[la][0], pts[lb][0], pts[la + 1][0], out_n)
				tri(a + 1, b2, b2 + 1, pts[la + 1][0], pts[lb][0], pts[lb + 1][0], out_n)

	func box(center: Vector3, size: Vector3, basis: Basis, c: Color, bone: int):
		var h := size * 0.5
		for axis in 3:
			for sgn in [-1.0, 1.0]:
				var nn := Vector3.ZERO
				nn[axis] = sgn
				var u := Vector3.ZERO
				u[(axis + 1) % 3] = 1.0
				var w := Vector3.ZERO
				w[(axis + 2) % 3] = 1.0
				var corners := []
				for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					var lp: Vector3 = nn * h + u * h * k[0] + w * h * k[1]
					corners.append(center + basis * lp)
				var wn := (basis * nn).normalized()
				var ids := []
				for p in corners:
					ids.append(rigid(p, wn, c, bone))
				tri(ids[0], ids[1], ids[2], corners[0], corners[1], corners[2], wn)
				tri(ids[0], ids[2], ids[3], corners[0], corners[2], corners[3], wn)

	func commit(mesh: ArrayMesh, mat: Material):
		if empty:
			return
		st.set_material(mat)
		st.commit(mesh)
