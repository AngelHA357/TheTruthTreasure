extends Node
# Combate del jugador: salud, pistola, apuntar y disparar. Se agrega como hijo del jugador (montana.gd).
#   1: sacar la pistola (si ya la tienes)    2: guardarla en la cadera
#   Clic derecho: apuntar (la camara se acerca y el brazo apunta)    Clic izquierdo: disparar
# La salud baja con los disparos enemigos y se recupera sola tras unos segundos sin recibir dano.
# Al llegar a 0 la pantalla se oscurece y vuelves al ultimo inicio con la salud llena.

const Guns = preload("res://combat/gun_models.gd")

const MAX_HEALTH := 100.0
const REGEN_DELAY := 4.0
const REGEN_RATE := 12.0       # salud por segundo
const DAMAGE := 34.0           # tres tiros al cuerpo, uno a la cabeza
const HEAD_MULT := 3.0
const FIRE_DELAY := 0.28
const RANGE := 120.0
const AIM_ARM := 1.9           # largo del brazo de la camara al apuntar
const AIM_FOV := 52.0
const HIP_AIM_TIME := 0.7      # tras disparar sin apuntar, el brazo se queda arriba este tiempo

var player: CharacterBody3D
var health := MAX_HEALTH
var since_hit := 10.0
var has_weapon := false
var equipped := false
var aiming := false
var aim_w := 0.0               # 0 a 1, que tanto esta apuntando (brazos y camara)
var hip_aim := 0.0
var cooldown := 0.0
var fire_was := false
var dead := false
var gun: Node3D
var muzzle: Node3D
var shot: AudioStreamPlayer
var aim_point := Vector3.ZERO
var base_fov := 70.0

# Pantalla
var bar_fill: ColorRect
var bar_back: ColorRect
var bar_w := 260.0
var hurt: ColorRect
var fade: ColorRect
var dead_label: Label
var cross: Control
var weapon_label: Label

func _ready():
	player = get_parent()
	add_to_group("player_combat")
	base_fov = player.camera_rig.camera.fov
	gun = Guns.pistol()
	gun.top_level = true
	gun.visible = false
	player.add_child.call_deferred(gun)
	muzzle = gun.get_node("Muzzle")
	shot = AudioStreamPlayer.new()
	shot.stream = Guns.shot_sound(3)
	shot.volume_db = -4.0
	add_child(shot)
	_hud()
	var sk = _skeleton()
	if sk:
		sk.skeleton_updated.connect(_place_gun)

func give_weapon():
	has_weapon = true
	equipped = true
	_update_weapon_label()

func take_damage(amount: float, _from := Vector3.ZERO):
	if dead:
		return
	health = max(health - amount, 0.0)
	since_hit = 0.0
	hurt.color.a = clamp(hurt.color.a + 0.35, 0.0, 0.6)
	if health <= 0.0:
		_die()

func _unhandled_input(e: InputEvent):
	if e is InputEventKey and e.pressed and not e.echo and has_weapon and not dead:
		if e.physical_keycode == KEY_1:
			equipped = true
		elif e.physical_keycode == KEY_2:
			equipped = false
		_update_weapon_label()

func _ground() -> bool:
	return player.state_name() in ["Idle", "Move", "JumpPrep"]

func _physics_process(d: float):
	since_hit += d
	cooldown -= d
	hip_aim -= d
	if not dead and since_hit > REGEN_DELAY and health < MAX_HEALTH:
		health = min(health + REGEN_RATE * d, MAX_HEALTH)
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var can := equipped and _ground() and not dead
	aiming = can and captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var fire := captured and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var want := 1.0 if (aiming or (can and hip_aim > 0.0)) else 0.0
	aim_w = move_toward(aim_w, want, d * 6.0)
	_update_aim_point()
	# Apuntando y quieto, el cuerpo gira hacia donde mira la camara
	if aim_w > 0.0 and player.movement.speed < 0.4:
		var dir := aim_point - player.global_position
		var ty := atan2(-dir.x, -dir.z)
		player.facing = wrapf(player.facing + clamp(wrapf(ty - player.facing, -PI, PI), -12.0 * d, 12.0 * d), -PI, PI)
	if fire and not fire_was and can and cooldown <= 0.0:
		_shoot()
	fire_was = fire
	_camera(d)
	_arms()
	_update_hud(d)

func _update_aim_point():
	var cam: Camera3D = player.camera_rig.camera
	var from := cam.global_position
	var to := from - cam.global_transform.basis.z * RANGE
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	var r := player.get_world_3d().direct_space_state.intersect_ray(q)
	aim_point = r.position if not r.is_empty() else to

func _shoot():
	cooldown = FIRE_DELAY
	if not aiming:
		hip_aim = HIP_AIM_TIME
	var from: Vector3 = muzzle.global_position if gun.visible else player.global_position + Vector3.UP * 1.4
	var target := aim_point
	# La bala sale del canon hacia el punto de la mira; si algo esta en medio, pega ahi
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + (target - from).normalized() * RANGE)
	q.exclude = [player.get_rid()]
	var r := space.intersect_ray(q)
	var end: Vector3 = r.position if not r.is_empty() else q.to
	Guns.tracer(get_tree().current_scene, from, end)
	if gun.visible:
		Guns.flash(muzzle)
	shot.play()
	if r.is_empty():
		return
	var col = r.collider
	var hit_enemy: bool = col != null and col.has_method("take_damage")
	Guns.impact(get_tree().current_scene, r.position, r.normal, hit_enemy)
	if hit_enemy:
		var mult := HEAD_MULT if col.has_method("is_head") and col.is_head(r.position) else 1.0
		col.take_damage(DAMAGE * mult, player.global_position)

func _camera(d: float):
	var rig = player.camera_rig
	var k := smoothstep(0.0, 1.0, aim_w)
	rig.camera.fov = lerp(base_fov, AIM_FOV, k)
	if k > 0.0:
		rig.arm.spring_length = min(rig.arm.spring_length, lerp(rig.ARM_LENGTH, AIM_ARM, k))

# Brazos con IK: la mano derecha va hacia la mira y la izquierda la sostiene
func _arms():
	if aim_w <= 0.0:
		return
	var vis = player.visual
	var ik = vis.get("arms_ik")
	var sk := _skeleton()
	if ik == null or sk == null:
		return
	var sh_r := _bone_pos(sk, "upper_arm.R")
	var sh_l := _bone_pos(sk, "upper_arm.L")
	var fwd: Vector3 = player.forward()
	var right := fwd.cross(Vector3.UP).normalized()
	var dir := (aim_point - sh_r).normalized()
	# No apunta hacia atras: limita a medio circulo delante del cuerpo
	if dir.dot(fwd) < 0.2:
		dir = (dir - fwd * (dir.dot(fwd) - 0.2)).normalized()
	var k := smoothstep(0.0, 1.0, aim_w)
	var hand := sh_r + dir * 0.5 - right * 0.05
	ik.target_r = hand
	ik.pole_r = sh_r + right * 0.6 + Vector3.DOWN * 0.8
	ik.weight_r = max(ik.weight_r, k)
	ik.target_l = hand - right * 0.07 - dir * 0.04 + Vector3.DOWN * 0.04
	ik.pole_l = sh_l - right * 0.6 + Vector3.DOWN * 0.8
	ik.weight_l = max(ik.weight_l, k)
	ik.curl_r = max(ik.curl_r, k)
	ik.curl_l = max(ik.curl_l, k * 0.8)

func _skeleton() -> Skeleton3D:
	var vis = player.visual
	var sk = vis.get("skeleton")
	if sk == null:
		sk = vis.find_child("Skeleton3D", true, false)
	return sk

func _bone_pos(sk: Skeleton3D, bone: String) -> Vector3:
	var i := sk.find_bone(bone)
	if i < 0:
		return player.global_position + Vector3.UP * 1.4
	return sk.global_transform * sk.get_bone_global_pose(i).origin

# Despues de que el esqueleto termina su pose (animacion + IK), pone la pistola en la mano o en la cadera
func _place_gun():
	if gun == null or not gun.is_inside_tree():
		return
	gun.visible = has_weapon and not dead
	if not gun.visible:
		return
	var sk := _skeleton()
	var hand_i := sk.find_bone("hand.R")
	var fwd: Vector3 = player.forward()
	var in_hand: bool = equipped and player.state_name() not in ["Grab", "Hang", "Climb"] and hand_i >= 0
	if in_hand:
		var hb: Transform3D = sk.global_transform * sk.get_bone_global_pose(hand_i)
		var along := hb.basis.y.normalized()       # de la muneca hacia los dedos
		var barrel := along
		if aim_w > 0.3:
			barrel = (aim_point - hb.origin).normalized()
		var up := fwd if absf(barrel.dot(fwd)) < 0.7 else Vector3.UP
		up = (up - barrel * up.dot(barrel)).normalized()
		if barrel.dot(fwd) > 0.7 or aim_w > 0.3:
			up = (Vector3.UP - barrel * Vector3.UP.dot(barrel)).normalized()
		var b := Basis.looking_at(barrel, up)
		gun.global_transform = Transform3D(b, hb.origin + along * 0.08 + b.y * -0.01)
	else:
		# Funda en la cadera derecha, con el canon hacia abajo
		var right := fwd.cross(Vector3.UP).normalized()
		var hip := _bone_pos(sk, "thigh.R") if sk.find_bone("thigh.R") >= 0 else player.global_position + Vector3.UP * 0.95
		var b := Basis.looking_at(Vector3.DOWN + fwd * 0.15, fwd)
		gun.global_transform = Transform3D(b, hip + right * 0.13 - Vector3.UP * 0.05 + b.z * -0.02)

func _die():
	dead = true
	aim_w = 0.0
	player.set_physics_process(false)
	var t := create_tween()
	dead_label.visible = true
	t.tween_property(fade, "color:a", 0.85, 1.2)
	t.tween_interval(0.8)
	t.tween_callback(_respawn)
	t.tween_property(fade, "color:a", 0.0, 0.8)

func _respawn():
	dead = false
	dead_label.visible = false
	health = MAX_HEALTH
	since_hit = 10.0
	hurt.color.a = 0.0
	player.set_physics_process(true)
	var scene := get_tree().current_scene
	if scene and scene.has_method("respawn"):
		scene.respawn()
	get_tree().call_group("enemy", "calm_down")

# ---------------------------------------------------------------- pantalla
func _hud():
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	hurt = ColorRect.new()
	hurt.color = Color(0.6, 0.0, 0.0, 0.0)
	hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hurt)
	# Barra de salud abajo a la izquierda
	var panel := Control.new()
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 24
	panel.offset_right = 24
	panel.offset_top = -56
	panel.offset_bottom = -56
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	var title := Label.new()
	title.text = "Salud"
	title.position = Vector2(0, -26)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	panel.add_child(title)
	var frame := ColorRect.new()
	frame.color = Color(0, 0, 0, 0.55)
	frame.position = Vector2(-3, -3)
	frame.size = Vector2(bar_w + 6, 20)
	panel.add_child(frame)
	bar_back = ColorRect.new()
	bar_back.color = Color(0.9, 0.85, 0.75, 0.5)
	bar_back.size = Vector2(bar_w, 14)
	panel.add_child(bar_back)
	bar_fill = ColorRect.new()
	bar_fill.color = Color(0.75, 0.12, 0.1)
	bar_fill.size = Vector2(bar_w, 14)
	panel.add_child(bar_fill)
	weapon_label = Label.new()
	weapon_label.position = Vector2(0, 24)
	weapon_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	weapon_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	panel.add_child(weapon_label)
	# Mira en el centro
	cross = Control.new()
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cross)
	for r in [Rect2(-1, -9, 2, 6), Rect2(-1, 3, 2, 6), Rect2(-9, -1, 6, 2), Rect2(3, -1, 6, 2), Rect2(-1, -1, 2, 2)]:
		var c := ColorRect.new()
		c.color = Color(1, 1, 1, 0.9)
		c.position = r.position
		c.size = r.size
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cross.add_child(c)
	cross.visible = false
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade)
	dead_label = Label.new()
	dead_label.text = "Has muerto"
	dead_label.visible = false
	dead_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dead_label.add_theme_font_size_override("font_size", 46)
	dead_label.add_theme_color_override("font_color", Color(0.85, 0.15, 0.12))
	layer.add_child(dead_label)
	_update_weapon_label()

func _update_weapon_label():
	if weapon_label == null:
		return
	if not has_weapon:
		weapon_label.text = ""
	elif equipped:
		weapon_label.text = "Pistola   (2: guardar, clic der: apuntar, clic izq: disparar)"
	else:
		weapon_label.text = "Pistola guardada   (1: sacar)"

func _update_hud(d: float):
	var k := health / MAX_HEALTH
	bar_fill.size.x = bar_w * k
	bar_fill.color = Color(0.75, 0.12, 0.1).lerp(Color(0.95, 0.25, 0.1), 1.0 - k)
	hurt.color.a = max(hurt.color.a - d * 0.8, 0.0)
	cross.visible = equipped and has_weapon and not dead and _ground()
	cross.modulate.a = lerp(0.45, 1.0, aim_w)
