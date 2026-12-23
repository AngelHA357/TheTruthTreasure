extends CharacterBody3D
# Enemigo con rifle. Usa la misma persona que el jugador (player/human_character.tscn) con casco,
# chaleco y rifle encima. Vigila girando la cabeza despacio de un lado a otro; si te ve a menos de
# ALERT_DIST (con linea de vista) se voltea hacia ti, levanta el rifle y dispara cada cierto tiempo.
# Falla mas cuanto mas lejos estas y mas rapido te mueves. Con 100 de salud: 3 tiros al cuerpo o 1 a la cabeza.

const Guns = preload("res://combat/gun_models.gd")
const BODY := preload("res://player/human_character.tscn")

const MAX_HEALTH := 100.0
const ALERT_DIST := 22.0
const FORGET_DIST := 32.0
const DAMAGE := 8.0
const TURN := 3.5
const GRAVITY := 20.0
const HEAD_Y := 1.5            # arriba de esta altura (desde los pies) cuenta como tiro a la cabeza

@export var look_span := 35.0  # grados que gira al vigilar
@export var first_delay := 1.0 # segundos que tarda en disparar la primera vez tras verte

var health := MAX_HEALTH
var dead := false
var alert := false
var yaw := 0.0
var home_yaw := 0.0
var watch_t := 0.0
var fire_t := 0.0
var aim_w := 0.0
var visual: Node3D
var skeleton: Skeleton3D
var ik: Node
var rifle: Node3D
var muzzle: Node3D
var shot: AudioStreamPlayer3D
var shots_fired := 0

func _ready():
	add_to_group("enemy")
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0, 0.9, 0)
	add_child(col)
	visual = BODY.instantiate()
	add_child(visual)
	skeleton = visual.find_child("Skeleton3D", true, false)
	if skeleton:
		ik = skeleton.get_node_or_null("ArmsIK")
		_gear()
	rifle = Guns.rifle()
	rifle.top_level = true
	add_child(rifle)
	muzzle = rifle.get_node("Muzzle")
	shot = AudioStreamPlayer3D.new()
	shot.stream = Guns.shot_sound(7)
	shot.unit_size = 8.0
	add_child(shot)
	home_yaw = rotation.y
	yaw = home_yaw
	rotation.y = 0.0
	watch_t = randf() * 10.0
	if skeleton:
		skeleton.skeleton_updated.connect(_place_rifle)

# Casco y chaleco pegados a los huesos, para distinguirlos del jugador
func _gear():
	var olive := StandardMaterial3D.new()
	olive.albedo_color = Color(0.27, 0.3, 0.2)
	olive.roughness = 0.8
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.12, 0.11)
	dark.roughness = 0.9
	var head := _attach("spine.006", "head")
	if head:
		var h := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.13
		s.height = 0.17
		s.is_hemisphere = true
		h.mesh = s
		h.material_override = olive
		h.position = Vector3(0, 0.1, 0)
		head.add_child(h)
	var chest := _attach("spine.003", "chest")
	if chest:
		var v := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.36, 0.3, 0.25)
		v.mesh = b
		v.material_override = dark
		v.position = Vector3(0, 0.02, 0)
		chest.add_child(v)

func _attach(bone: String, fallback: String) -> BoneAttachment3D:
	var name_ok := bone if skeleton.find_bone(bone) >= 0 else fallback
	if skeleton.find_bone(name_ok) < 0:
		return null
	var a := BoneAttachment3D.new()
	a.bone_name = name_ok
	skeleton.add_child(a)
	return a

func is_head(p: Vector3) -> bool:
	return p.y - global_position.y > HEAD_Y

func take_damage(amount: float, from := Vector3.ZERO):
	if dead:
		return
	health -= amount
	alert = true
	fire_t = max(fire_t, 0.6)
	if from != Vector3.ZERO:
		var d := from - global_position
		yaw = atan2(-d.x, -d.z) * 0.3 + yaw * 0.7
	if health <= 0.0:
		_die()

func calm_down():
	if dead:
		return
	alert = false
	aim_w = 0.0

func _combat() -> Node:
	return get_tree().get_first_node_in_group("player_combat")

func _physics_process(d: float):
	if not is_on_floor():
		velocity.y -= GRAVITY * d
	else:
		velocity.y = -0.5
	velocity.x = 0.0
	velocity.z = 0.0
	move_and_slide()
	if dead:
		return
	var pc := _combat()
	var target: Node3D = pc.player if pc else null
	var sees := false
	var dist := 1e9
	if target and not pc.dead:
		dist = global_position.distance_to(target.global_position)
		if dist < (FORGET_DIST if alert else ALERT_DIST):
			sees = _line_of_sight(target)
		if sees and not alert:
			alert = true
			fire_t = first_delay
		elif alert and dist > FORGET_DIST:
			alert = false
	var want_yaw := home_yaw
	if alert and target:
		var dv := target.global_position - global_position
		want_yaw = atan2(-dv.x, -dv.z)
	else:
		watch_t += d
		want_yaw = home_yaw + deg_to_rad(look_span) * sin(watch_t * 0.35)
	yaw = wrapf(yaw + clamp(wrapf(want_yaw - yaw, -PI, PI), -TURN * d, TURN * d), -PI, PI)
	visual.rotation.y = yaw
	aim_w = move_toward(aim_w, 1.0 if alert else 0.0, d * 3.0)
	if alert and sees and target:
		fire_t -= d
		var facing_ok := absf(wrapf(want_yaw - yaw, -PI, PI)) < 0.25
		if fire_t <= 0.0 and facing_ok and aim_w > 0.9:
			_fire(pc, target, dist)
			fire_t = randf_range(1.1, 1.7)

func _eye() -> Vector3:
	return global_position + Vector3.UP * 1.55

func _line_of_sight(target: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(_eye(), target.global_position + Vector3.UP * 1.2)
	q.exclude = [get_rid(), target.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _fire(pc: Node, target: Node3D, dist: float):
	shots_fired += 1
	var spd := Vector2(target.velocity.x, target.velocity.z).length()
	var chance: float = clamp(0.8 - dist * 0.018 - spd * 0.07, 0.15, 0.8)
	var chest := target.global_position + Vector3.UP * 1.2
	var from := muzzle.global_position
	var to := chest
	var hit := randf() < chance
	if not hit:
		# Falla cerca: la bala pasa a un lado y sigue hasta pegar en algo
		var side := (chest - from).cross(Vector3.UP).normalized()
		to = chest + side * randf_range(-1.0, 1.0) * 0.9 + Vector3.UP * randf_range(-0.4, 0.8)
	var dir := (to - from).normalized()
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 80.0)
	q.exclude = [get_rid()]
	if not hit:
		q.exclude.append(target.get_rid())
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	var end: Vector3 = r.position if not r.is_empty() else q.to
	Guns.tracer(get_tree().current_scene, from, end, Color(1.0, 0.6, 0.35))
	Guns.flash(muzzle)
	shot.play()
	if r.is_empty():
		return
	if r.collider == target:
		pc.take_damage(DAMAGE, global_position)
	else:
		Guns.impact(get_tree().current_scene, r.position, r.normal)

# Rifle en las manos: abajo cruzado al vigilar, al hombro y hacia ti al estar alerta
func _place_rifle():
	if rifle == null or not is_inside_tree():
		return
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := fwd.cross(Vector3.UP).normalized()
	var k := smoothstep(0.0, 1.0, aim_w)
	var sh := _bone("upper_arm.R", global_position + Vector3.UP * 1.4 + right * 0.18)
	var pc := _combat()
	var aim_dir := fwd
	if pc and alert:
		aim_dir = (pc.player.global_position + Vector3.UP * 1.2 - sh).normalized()
	var low_dir := (fwd + right * -0.5 + Vector3.DOWN * 0.45).normalized()
	var dir := low_dir.slerp(aim_dir, k).normalized()
	# Empunadura frente al hombro derecho; la culata queda al hombro al apuntar
	var grip := global_position + Vector3.UP * 1.05 + right * 0.12 + fwd * 0.2
	grip = grip.lerp(sh + dir * 0.28 - right * 0.03 + Vector3.DOWN * 0.04, k)
	var up := (Vector3.UP - dir * Vector3.UP.dot(dir)).normalized()
	var b := Basis.looking_at(dir, up)
	rifle.global_transform = Transform3D(b, grip)
	if ik:
		ik.target_r = grip - b.z * -0.02
		ik.target_l = grip + dir * 0.36 - b.y * 0.03
		ik.pole_r = sh + right * 0.5 + Vector3.DOWN * 0.8
		ik.pole_l = _bone("upper_arm.L", sh - right * 0.36) - right * 0.5 + Vector3.DOWN * 0.8
		ik.weight_r = 1.0
		ik.weight_l = 1.0
		ik.curl_r = 1.0
		ik.curl_l = 0.9

func _bone(n: String, fallback: Vector3) -> Vector3:
	var i := skeleton.find_bone(n)
	if i < 0:
		return fallback
	return skeleton.global_transform * skeleton.get_bone_global_pose(i).origin

func _die():
	dead = true
	alert = false
	collision_layer = 0
	if ik:
		ik.weight_r = 0.0
		ik.weight_l = 0.0
	if skeleton and skeleton.skeleton_updated.is_connected(_place_rifle):
		skeleton.skeleton_updated.disconnect(_place_rifle)
	var tree: AnimationTree = visual.get_node_or_null("AnimationTree")
	if tree:
		tree.active = false
	# Cae de espaldas y suelta el rifle
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(visual, "rotation:x", deg_to_rad(84.0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(visual, "position:y", 0.12, 0.55)
	var land := global_position + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.6 + Vector3.UP * 0.06
	var lb := Basis(Vector3.UP, yaw + 1.3)
	t.tween_property(rifle, "global_transform", Transform3D(lb, land), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
