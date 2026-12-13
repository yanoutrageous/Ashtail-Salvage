extends SceneTree
## Bake the departure in local sections so the station's occlusion grid also
## shades the archways deep in the mine. Repeated sections share one mesh.
const Art := preload("res://tools/railway/railway_art.gd")
const Rail := preload("res://scripts/presentation/voxel_dungeon/mine_railway.gd")


func _initialize() -> void:
	var err := DirAccess.make_dir_recursive_absolute(Rail.SETS)
	if err == OK:
		err = _save(_railway(), "railway")
	if err == OK:
		err = _save(Art.new().cart(), "cart")
	quit(err)


func _railway() -> Node3D:
	var model := Art.new().railway()
	var tunnel := Art.new().tunnel()
	for part in tunnel.get_children():
		part.owner = null
		part.reparent(model, false)
		part.owner = model
		part.position.z = Rail.PORTAL_Z
		if part.name == &"Bays":
			for i in range(1, 5):
				var more: Node3D = part.duplicate()
				more.name = "Bays%d" % i
				more.position.z -= 2 * i * Rail.BAY
				model.add_child(more)
				more.owner = model
	tunnel.free()
	return model


func _save(model: Node3D, id: String) -> Error:
	for part: MeshInstance3D in model.get_children():
		part.mesh.resource_scene_unique_id = part.name
		part.mesh.surface_get_material(0).resource_scene_unique_id = part.name + "Finish"
	var scene := PackedScene.new()
	var err := scene.pack(model)
	model.free()
	if err == OK:
		# Godot 4.6 assigns random node IDs on pack. These are flat, scriptless
		# mesh instances with a stable order and no inter-node references.
		var data: Dictionary = scene.get("_bundled")
		data.node_ids = PackedInt32Array(range(1, data.node_count + 1))
		scene.set("_bundled", data)
		err = ResourceSaver.save(scene, Rail.SETS + id + ".scn", ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("Could not bake %s (%d)" % [id, err])
	return err
