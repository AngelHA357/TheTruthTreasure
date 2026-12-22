extends RefCounted
# Cinematica inversa de dos huesos (hombro-codo-muneca o cadera-rodilla-tobillo), analitica.
# Trabaja en el espacio del esqueleto y escribe solo la rotacion de los dos huesos.

# target y pole en espacio del esqueleto. pole indica hacia donde se dobla el codo o la rodilla.
static func solve(sk: Skeleton3D, root: int, mid: int, tip: int, target: Vector3, pole: Vector3, influence: float):
	if influence <= 0.001:
		return
	var parent := sk.get_bone_parent(root)
	var pg: Transform3D = sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D()
	var rg := sk.get_bone_global_pose(root)
	var mg := sk.get_bone_global_pose(mid)
	var tg := sk.get_bone_global_pose(tip)
	var a := rg.origin.distance_to(mg.origin)
	var b := mg.origin.distance_to(tg.origin)
	if a < 0.00001 or b < 0.00001:
		return
	var to_t := target - rg.origin
	var d := clampf(to_t.length(), absf(a - b) + 0.0001, (a + b) * 0.9999)
	var dir := to_t.normalized()
	# Plano de flexion: hacia el polo, o el plano actual si el polo esta alineado
	var pole_v := pole - rg.origin
	var bend := pole_v - dir * pole_v.dot(dir)
	if bend.length() < 0.00001:
		var cur := mg.origin - rg.origin
		bend = cur - dir * cur.dot(dir)
	bend = bend.normalized()
	var cos_a := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var mid_new := rg.origin + (dir * cos_a + bend * sqrt(1.0 - cos_a * cos_a)) * a
	var tip_new := rg.origin + dir * d
	var q1 := Quaternion((mg.origin - rg.origin).normalized(), (mid_new - rg.origin).normalized())
	var rg_new := Transform3D(Basis(q1) * rg.basis, rg.origin)
	var tip_cur := rg.origin + q1 * (tg.origin - rg.origin)
	var q2 := Quaternion((tip_cur - mid_new).normalized(), (tip_new - mid_new).normalized())
	var mg_new := Transform3D(Basis(q2) * Basis(q1) * mg.basis, mid_new)
	var r_local := (pg.affine_inverse() * rg_new).basis.get_rotation_quaternion()
	var m_local := (rg_new.affine_inverse() * mg_new).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(root, sk.get_bone_pose_rotation(root).slerp(r_local, influence))
	sk.set_bone_pose_rotation(mid, sk.get_bone_pose_rotation(mid).slerp(m_local, influence))
