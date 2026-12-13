extends SceneTree
## Rebuild the packed station meshes from the authored blocks.
## godot --headless --path game --script res://tools/station/build_station.gd
const SOURCES := {
	"headhouse": preload("res://tools/station/headhouse.gd"),
	"outfitter": preload("res://tools/station/outfitter.gd"),
	"overlook": preload("res://tools/station/overlook.gd"),
	"stores": preload("res://tools/station/stores.gd"),
	"signs": preload("res://tools/station/signs.gd"),
	"valley": preload("res://tools/station/valley.gd"),
}
const FOLDER := "res://assets/voxel/station/"


func _initialize() -> void:
	var err := DirAccess.make_dir_recursive_absolute(FOLDER)
	if err != OK:
		quit(err)
		return
	var selection := OS.get_cmdline_user_args()
	for id: String in SOURCES:
		if not selection.is_empty() and not selection.has(id):
			continue
		var scene: Node3D = SOURCES[id].new().build()
		var packed := PackedScene.new()
		err = packed.pack(scene)
		scene.free()
		if err == OK:
			err = ResourceSaver.save(packed, FOLDER + id + ".scn", ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			push_error("Could not save %s (%d)" % [id, err])
			quit(err)
			return
	quit()

