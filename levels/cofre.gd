@tool
extends "res://levels/level_kit.gd"
# Cofre del tesoro al final del nivel. Cuando el personaje esta cerca aparece "E: abrir";
# con E la tapa sube despacio, sale una luz dorada con destellos y aparece "Tesoro encontrado".
# El cofre se arma con codigo (madera, herrajes y monedas) alrededor de su propio origen;
# mira hacia +Z (la cerradura queda de ese lado).

const OPEN_DIST := 2.0
const OPEN_TIME := 1.8

var lid: Node3D
var glow: OmniLight3D
var sparks: GPUParticles3D
var prompt: Label
var found: Label
var opened := false

func build():
	# Caja (se puede pisar)
	var body := box(Vector3(0, 0.27, 0), Vector3(1.0, 0.54, 0.62), "wood_dark")
	box(Vector3(0, 0.27, 0), Vector3(0.94, 0.5, 0.56), "wood", Vector3.ZERO, false)
	for x in [-0.42, 0.42]:
		box(Vector3(x, 0.27, 0), Vector3(0.06, 0.56, 0.64), "iron", Vector3.ZERO, false)
	box(Vector3(0, 0.05, 0), Vector3(1.04, 0.06, 0.66), "iron", Vector3.ZERO, false)
	# Monedas dentro
	for i in 9:
		cyl(Vector3(-0.3 + (i % 3) * 0.3, 0.5 + 0.02 * (i % 2), -0.15 + (i / 3) * 0.15), 0.07, 0.03, "gold", Vector3(8 * (i % 3), 0, 6 * (i % 2)), false)
	box(Vector3(0, 0.48, 0), Vector3(0.9, 0.04, 0.52), "gold", Vector3.ZERO, false)
	# Tapa con bisagra en el borde de atras
	lid = Node3D.new()
	lid.position = Vector3(0, 0.54, -0.31)
	add_child(lid)
	var parts := [[Vector3(0, 0.06, 0.31), Vector3(1.02, 0.12, 0.64), "wood_dark"],
			[Vector3(0, 0.16, 0.31), Vector3(1.02, 0.1, 0.5), "wood_dark"],
			[Vector3(0, 0.23, 0.31), Vector3(1.02, 0.06, 0.3), "wood_dark"],
			[Vector3(-0.42, 0.14, 0.31), Vector3(0.07, 0.24, 0.66), "iron"],
			[Vector3(0.42, 0.14, 0.31), Vector3(0.07, 0.24, 0.66), "iron"],
			[Vector3(0, 0.0, 0.63), Vector3(0.14, 0.18, 0.04), "gold"]]
	for p in parts:
		var mi := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = p[1]
		mi.mesh = m
		mi.material_override = mat(p[2])
		mi.position = p[0]
		lid.add_child(mi)
	glow = OmniLight3D.new()
	glow.position = Vector3(0, 0.9, 0)
	glow.light_color = Color(1.0, 0.78, 0.3)
	glow.light_energy = 0.0
	glow.omni_range = 6.0
	add_child(glow)
	sparks = GPUParticles3D.new()
	sparks.position = Vector3(0, 0.55, 0)
	sparks.emitting = false
	sparks.amount = 60
	sparks.lifetime = 1.6
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, -0.4, 0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.4, 0.05, 0.22)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	sparks.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.albedo_color = Color(1.0, 0.85, 0.4)
	qm.emission_enabled = true
	qm.emission = Color(1.0, 0.8, 0.3)
	q.material = qm
	sparks.draw_pass_1 = q
	add_child(sparks)
	if not Engine.is_editor_hint():
		_ui()

func _ui():
	var layer := CanvasLayer.new()
	add_child(layer)
	prompt = Label.new()
	prompt.text = "E: abrir"
	prompt.visible = false
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.offset_top = -90
	prompt.add_theme_font_size_override("font_size", 22)
	prompt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	layer.add_child(prompt)
	found = Label.new()
	found.text = "Tesoro encontrado"
	found.modulate.a = 0.0
	found.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	found.add_theme_font_size_override("font_size", 48)
	found.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	found.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	found.add_theme_constant_override("shadow_offset_x", 3)
	found.add_theme_constant_override("shadow_offset_y", 3)
	layer.add_child(found)

func _player() -> Node3D:
	var s := get_tree().current_scene
	if s and "player" in s:
		return s.player
	return null

func _process(_d: float):
	if Engine.is_editor_hint() or opened or prompt == null:
		return
	var p := _player()
	var near := p != null and p.global_position.distance_to(global_position) < OPEN_DIST
	prompt.visible = near
	if near and Input.is_physical_key_pressed(KEY_E):
		_open()

func _open():
	opened = true
	prompt.visible = false
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(lid, "rotation:x", deg_to_rad(-105.0), OPEN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(glow, "light_energy", 5.0, OPEN_TIME * 0.8).set_delay(0.3)
	t.tween_property(found, "modulate:a", 1.0, 0.8).set_delay(OPEN_TIME * 0.6)
	t.tween_callback(func(): sparks.emitting = true).set_delay(0.5)
