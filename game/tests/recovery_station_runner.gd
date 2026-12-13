extends SceneTree
## Headless coverage of the real 3D set as well as the fallback menu tests.
const Signs := preload("res://scripts/presentation/station/wayfinding.gd")
const Yard := preload("res://scripts/presentation/station/headhouse_view.gd")
const Platform := preload("res://scripts/presentation/station/platform_view.gd")
var errors := 0
var checks := 0


func _expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(message)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for id in ["headhouse", "valley", "outfitter", "overlook", "signs", "stores"]:
		var path: String = Yard.SETS + id + ".scn"
		if not ResourceLoader.exists(path):
			_expect(false, "Missing artwork " + path)
			continue
		var model := (load(path) as PackedScene).instantiate()
		_expect(model is Node3D, "Set must be a real 3D scene")
		_expect(model.get_child_count() in range(1, 21), "Static pieces not batched")
		for part in model.get_children():
			_expect(part is MeshInstance3D and part.mesh.get_surface_count() == 1, "Empty mesh")
			_expect(part.mesh.surface_get_array_len(0) < 200000, "Individual mesh over budget")
		model.free()
	if errors == 0:
		var signs := Signs.new()
		root.add_child(signs)
		signs.prepare()
		_expect(signs.size == Signs.SIZE * 2, "Sign sheet size")
		_expect(signs.gui_disable_input and signs.own_world_3d, "Signs cannot take input")
		for id: String in Signs.PANELS:
			var crop := signs.region(id)
			_expect(Rect2(Vector2.ZERO, signs.size).encloses(crop.region), "Sign is clipped")
			for other: String in Signs.PANELS:
				if other != id:
					_expect(not crop.region.intersects(signs.region(other).region), "Overlapping sign pieces")
		signs.free()
		await _walk()
		await _platforms()
	print("RECOVERY_STATION=%s checks=%d errors=%d" % ["PASS" if not errors else "FAIL", checks, errors])
	quit(0 if not errors else 1)


func _walk() -> void:
	var view := Yard.new()
	root.add_child(view)
	view.prepare()
	await process_frame
	_expect(view.camera.current and view.body.visible, "No playable camera")
	_expect(view.gate_east.position.x == 0 and view.gate_west.position.x == 0, "Gate starts open")
	var feet := view.camera.unproject_position(view.body.position)
	_expect(Rect2(560, 425, 160, 154).has_point(feet), "Hero is outside the turntable")
	var original := view.camera.transform
	view.still = true
	view.pose(1.0, 28.0, 0.0)
	_expect(original.is_equal_approx(view.camera.transform), "Reduced motion failed to stop idle camera")
	view.still = false
	view.night(true)
	var shadow := view.key.light_energy
	view.night(false)
	_expect(view.key.light_energy > shadow, "Resume lighting not restored")
	for i in 61:
		var t := i / 60.0
		view.travel = smoothstep(0.20, 0.90, t)
		view.gate = smoothstep(0.03, 0.68, t)
		view.pose(0.0167, lerpf(28.0, 173.0, smoothstep(0.02,0.39,t)), 4.5)
		var p := view.body.position
		if absf(p.z + 4.4) < 1.17:
			_expect(view.gate_east.position.x > 0.88 and view.gate_west.position.x < -0.88, "Gate clips actor")
		_expect(p.z < view.camera.position.z - 2.0, "Camera overtakes worker")
	_expect(view.body.position.z < -5.0, "Character never reaches tunnel")
	view.travel = 0
	view.gate = 0
	view.pose(0.0, 28.0, 0.0)
	_expect(view.gate_east.position.x == 0 and view.gate_west.position.x == 0 and view.body.position.z == 0, "Cancel left a partial gate pose")
	view.queue_free()
	await process_frame


func _platforms() -> void:
	for mode: StringName in [&"dispatch", &"archive", &"summit", &"return"]:
		var view := Platform.new()
		root.add_child(view)
		view.still = true
		view.prepare(mode)
		await process_frame
		_expect(view.camera.current, "Missing platform camera")
		_expect((view.body == null) == (mode == &"archive"), "Wrong character on platform")
		if view.body != null:
			var pos := view.camera.unproject_position(view.body.position)
			var safe_width := 252.0 if mode == &"dispatch" else 484.0
			_expect(pos.x > 70 and pos.x < safe_width and pos.y > 426 and pos.y < 684, "Actor overlaps UI")
		view.queue_free()
		await process_frame

