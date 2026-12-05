@tool
extends EditorScenePostImport

const MATERIAL = preload("res://materiales/vegetacion_bosque.tres")

func _post_import(scene: Node) -> Object:
	for child in scene.find_children("*", "MeshInstance3D", true, false):
		var instance := child as MeshInstance3D
		for surface in range(instance.mesh.get_surface_count()):
			instance.mesh.surface_set_material(surface, MATERIAL)
	return scene
