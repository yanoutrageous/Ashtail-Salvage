extends SceneTree
func _initialize() -> void:
	for kind: String in ['Normal', 'Spawn', 'Monster', 'Chest', 'Mine', 'Exit', 'Boss', 'Event']:
		var art := preload("res://scripts/presentation/voxel_dungeon/voxel_room_art.gd").new()
		art.boxes = BoxMesh.new().get_mesh_arrays()
		art.stone = Color(art.PALETTE.get(kind, "#626b66"))
		art.rng.seed = hash(kind + "/masonry")
		art._build_masonry(kind, art.STANDARD_WALLS)
		var root_node := Node3D.new()
		art._finish(root_node)
		for part in root_node.get_children():
			part.owner = root_node
			if part.name == &"Stonework":
				part.name = &"MasonryFloor"
		var packed := PackedScene.new()
		if packed.pack(root_node) != OK or ResourceSaver.save(packed,"res://assets/voxel_masonry/" + kind + ".scn", ResourceSaver.FLAG_COMPRESS) != OK:
			quit(1)
			return
		root_node.free()
	quit()
