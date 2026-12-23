extends SceneTree
# Rehace solo la malla del personaje con ropa, cara y pelo (tools/appearance.gd),
# sin tocar animaciones ni la escena. Uso (desde la carpeta del proyecto):
#   godot --headless -s res://tools/build_appearance.gd

const Appearance = preload("res://tools/appearance.gd")
const GLB := "res://assets/characters/human/male_base_mesh.glb"
const OUT := "res://assets/characters/human/human_colored_mesh.res"

func _initialize():
	var glb: Node3D = load(GLB).instantiate()
	var mi: MeshInstance3D = glb.find_children("*", "MeshInstance3D", true, false)[0]
	var mesh: ArrayMesh = Appearance.new().build(mi)
	print("superficies: ", mesh.get_surface_count(), " guardado: ", ResourceSaver.save(mesh, OUT))
	glb.free()
	quit()
