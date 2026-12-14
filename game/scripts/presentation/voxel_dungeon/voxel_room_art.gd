extends RefCounted
## Builds volume, material detail and matching footprints in the authored room projection.

const X_SPAN := 19.3
const Z_SPAN := 14.77
const FLOOR_Y := 0.06
const STONE := Color("#666c68")
const MORTAR := Color("#292e30")
const BRICK := Color("#69706c")
const WALL_CAP := Color("#214047")
const BLOCK_EDGE := Color("#8b8c7e")
const METAL := Color("#465354")
const BRASS := Color("#ad8a5b")
const OAK := Color("#865334")
const DARK_OAK := Color("#503529")
const AMBER := Color("#ffc47b")
const TEAL := Color("#62d9bf")
const RED := Color("#e27850")
const PAVING_SHADER := preload("res://scripts/presentation/voxel_dungeon/quarry_floor.gdshader")
const STONE_SHADER := preload("res://scripts/presentation/voxel_dungeon/voxel_block_patina.gdshader")

enum Finish { STONE, IRON, WOOD, BRONZE, GLOW, PAVING }

const DUNGEON_SHELL := preload("res://assets/B_event_rooms/B_room_shell.glb")
static var floor_meshes: Array[Mesh] = []
static var gate_mesh: ArrayMesh
static var _breakable_meshes: Dictionary = {}
static var _main_boxes: Array = []


# Main-thread builds only. Reading from a new primitive with a busy renderer
# can force a sync. The room worker receives its own arrays as before.
static func _main_box_arrays() -> Array:
	if _main_boxes.is_empty():
		_main_boxes = BoxMesh.new().get_mesh_arrays()
	return _main_boxes


const WALL_HEIGHT := 1.55
const GATE_TRACK := 0.15
const GATE_JAMB := 0.24
const GATE_SIDE_PLAY := 0.018
const GATE_HALF_WIDTH := 1.075
const GATE_HEIGHT := 1.64
const CAP_CENTER := WALL_HEIGHT + 0.075
const CAP_THICKNESS := 0.175
var sconce_flame := AMBER
var sconce_core := Color("#ffedc5")
var growth_key := ""
var rng := RandomNumberGenerator.new()
var boxes: Array
var stone := STONE
var groups: Dictionary = {}
var vertex_counts: Dictionary = {}
var default_group := ""


func build(entry: Dictionary) -> Node3D:
	var faces := prepare_room_faces(entry, _main_box_arrays())
	return mount_room_faces(faces)


# Pure procedural geometry. Each worker owns its inputs and SurfaceTools.
func prepare_room_faces(entry: Dictionary, box_arrays: Array) -> Dictionary:
	rng.seed = hash(entry["geometry_key"])
	growth_key = str(entry.get("growth_key", entry["geometry_key"])) if entry.get("room_type") != "Shell" else ""
	boxes = box_arrays
	var palette := {
		"Spawn": "#777363", "Monster": "#615d65", "Combat": "#615d65", "Chest": "#6c706b",
		"Mine": "#665851", "Exit": "#567272", "Boss": "#63556b", "Event": "#687269",
	}
	var kind := String(entry["room_type"])
	stone = Color(palette.get(kind, "#626b66"))
	_build_shell_faces(entry.wall_rects)
	for index in entry["props"].size():
		var prop: Rect2 = entry["props"][index]
		match kind:
			"Monster", "Combat", "Boss":
				_altar(prop, "fixture_%d" % index)
			"Event":
				_station(prop, "fixture_%d" % index, String(entry.get("event_type", "")))
			_:
				_perimeter_prop(prop, "fixture_%d" % index, index)
	var station := Vector2(entry["interaction_pos"])
	if entry.get("arrival", false) or kind == "Spawn":
		_landing_table()
	match kind:
		"Monster", "Combat", "Boss":
			_floor_seal(Vector2(0.5, 0.51), RED if kind != "Boss" else Color("#b191d2"), 4.20)
		"Chest":
			_chest(Rect2(entry["object_rect"]))
		"Mine":
			_mine(station)
		"Exit":
			_exit(station)
		"Event":
			_floor_seal(station, TEAL, 2.85)
	if kind in ["Normal", "Spawn"]:
		_corner_stones()
	var faces := {}
	for key in groups:
		faces[key] = (groups[key] as SurfaceTool).commit_to_arrays()
	return faces


func mount_room_faces(faces: Dictionary) -> Node3D:
	var scene := Node3D.new()
	scene.name = "VoxelArchitecture"
	_add_dungeon_floor(scene)
	var stone_material := ShaderMaterial.new()
	stone_material.shader = STONE_SHADER
	var ember_material := StandardMaterial3D.new()
	ember_material.vertex_color_use_as_albedo = true
	ember_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for key in faces:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, faces[key])
		mesh.surface_set_material(0, ember_material if _emissive(key) else stone_material)
		var part := MeshInstance3D.new()
		part.name = "Stonework" if String(key).is_empty() else key
		part.mesh = mesh
		if not String(key).is_empty():
			part.set_meta("B_assembly", key)
		scene.add_child(part)
	return scene


func build_event_shell(walls: Array, room_key := "event masonry") -> Node3D:
	growth_key = room_key
	rng.seed = hash("event masonry")
	boxes = _main_box_arrays()
	stone = Color("#626b66")
	var shell := Node3D.new()
	shell.name = "VoxelArchitecture"
	_add_dungeon_floor(shell)
	_build_shell_faces(walls)
	_finish(shell)
	return shell


func _build_shell_faces(walls: Array) -> void:
	_box(Vector3(0, -0.17, 0), Vector3(X_SPAN, 0.33, Z_SPAN), MORTAR.darkened(0.24))
	for direction: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		_threshold(direction)
	default_group = "ArchitectureWalls"
	for rect: Rect2 in walls:
		if rect.size.x > 0.30 and (is_zero_approx(rect.position.x) or is_equal_approx(rect.end.x, 1.0)):
			# Give the return its own footprint. Both adjoining wall runs stop at its faces.
			var west := is_zero_approx(rect.position.x)
			var side_width := 0.125
			var corner_x := rect.position.x if west else rect.end.x - side_width
			var bay_x := rect.position.x + side_width if west else rect.position.x
			_wall(Rect2(corner_x, rect.position.y, side_width, rect.size.y), true)
			_wall(Rect2(bay_x, rect.position.y, rect.size.x - side_width, rect.size.y))
		else:
			_wall(rect)
	default_group = ""
	_frame_dressing()
	if not growth_key.is_empty():
		_overgrowth()


func build_offering_altar(rect: Rect2, units: Array) -> Node3D:
	boxes = _main_box_arrays()
	rng.seed = 26
	var altar := Node3D.new()
	altar.name = "OfferingAltarStonework"
	var id := "main_station"
	var size := rect.size * Vector2(X_SPAN, Z_SPAN)
	var p := _point(rect.get_center(), 0.0)
	var slate := Color("#526460")
	var capstone := Color("#758477")
	var bronze := Color("#bd9b62")
	var iron := Color("#414c4c")
	_stone_block(p + Vector3.UP * 0.173,
		Vector3(size.x, 0.226, size.y), slate.darkened(0.22), 0.095, id)
	_stone_block(p + Vector3.UP * 0.335,
		Vector3(size.x - 0.16, 0.17, size.y - 0.15), slate, 0.058, id)
	_stone_block(p + Vector3.UP * 0.657,
		Vector3(size.x * 0.76, 0.52, size.y * 0.69), slate.darkened(0.09), 0.074, id)
	for side in [-1.0, 1.0]:
		for tier in range(2):
			for column in range(6):
				var course := p + Vector3((float(column) - 2.5) * size.x * 0.153, 0.125 + tier * 0.105, side * (size.y * 0.49 - tier * 0.035))
				_stone_block(course, Vector3(size.x * 0.145, 0.097, 0.066),
					_shade(slate.darkened(0.13), 0.135), 0.019, id)
		for column in [-1.0, 0.0, 1.0]:
			var tablet := p + Vector3(column * size.x * 0.211, 0.638, side * size.y * 0.344)
			_stone_block(tablet, Vector3(size.x * 0.176, 0.360, 0.108),
				_shade(slate, 0.085), 0.035, id)
			_box(tablet + Vector3(0, -0.019, side * 0.062), Vector3(0.17, 0.21, 0.024),
				iron, id, 0.0, Finish.IRON)
			for rung in [-0.068, 0.0, 0.068]:
				var width := 0.103 if absf(rung) > 0.01 else 0.059
				_box(tablet + Vector3(0, rung - 0.019, side * 0.079),
					Vector3(width, 0.023, 0.017), bronze.darkened(0.19), id, 0.0, Finish.BRONZE)
		for end in [-1.0, 1.0]:
			var pier := p + Vector3(end * size.x * 0.405, 0.646, side * size.y * 0.301)
			_stone_block(pier, Vector3(0.32, 0.50, 0.37), slate.lightened(0.11), 0.052, id)
			_box(pier + Vector3.UP * 0.195, Vector3(0.36, 0.07, 0.40),
				bronze.darkened(0.29), id, 0.0, Finish.BRONZE)
	_stone_block(p + Vector3.UP * 0.945, Vector3(size.x * 0.91, 0.15, size.y * 0.87),
		slate.darkened(0.22), 0.055, id)
	_stone_block(p + Vector3.UP * 1.106, Vector3(size.x * 0.90, 0.24, size.y * 0.86),
		capstone, 0.081, id)
	_stone_block(p + Vector3.UP * 1.236, Vector3(size.x * 0.67, 0.042, size.y * 0.65),
		slate.darkened(0.33), 0.013, id)
	for side in [-1.0, 1.0]:
		_box(p + Vector3(side * size.x * 0.35, 1.245, 0), Vector3(0.058, 0.034, size.y * 0.66),
			bronze.darkened(0.19), id, 0.0, Finish.BRONZE)
		_box(p + Vector3(0, 1.245, side * size.y * 0.33), Vector3(size.x * 0.71, 0.034, 0.052),
			bronze.darkened(0.19), id, 0.0, Finish.BRONZE)
		for mark in [-1, 0, 1]:
			var line := p + Vector3(float(mark) * size.x * 0.128, 1.253, side * size.y * 0.265)
			_box(line, Vector3(0.061, 0.018, 0.18), bronze, id, PI * 0.25, Finish.BRONZE)
			_box(line + Vector3(0, 0.004, -side * 0.13), Vector3(0.133, 0.018, 0.037),
				bronze.darkened(0.18), id, 0.0, Finish.BRONZE)
		var foot := p + Vector3(side * size.x * 0.322, 1.276, -size.y * 0.273)
		_stone_block(foot, Vector3(0.35, 0.12, 0.35), iron, 0.042, id, PI * 0.25, Finish.IRON)
		_box(foot + Vector3.UP * 0.189, Vector3(0.15, 0.32, 0.16), Color("#dbc38d"), id)
		_box(foot + Vector3(0, 0.30, 0.07), Vector3(0.071, 0.12, 0.051), Color("#d5b67f"), id)
		_stone_block(foot + Vector3.UP * 0.421, Vector3(0.10, 0.14, 0.11),
			AMBER, 0.036, id, PI * 0.25, Finish.GLOW)
	var coping := "ArchitectureWalls"
	for side in [-1.0, 1.0]:
		for half in [-1.0, 1.0]:
			for index in range(4):
				var z: float = half * (2.18 + float(index) * 0.91)
				var tint := _shade(slate.lightened(0.10), 0.12)
				_stone_block(Vector3(side * 8.23, 3.79, z),
					Vector3(0.78, 0.22, 0.87), tint, 0.068, coping)
				_box(Vector3(side * 7.86, 3.57, z), Vector3(0.10, 0.12, 0.85),
					tint.darkened(0.29), coping)
	var offering := p + Vector3.UP * 1.25
	_stone_block(offering + Vector3.UP * 0.062, Vector3(0.96, 0.12, 0.96),
		iron, 0.042, id, PI * 0.25, Finish.IRON)
	_stone_block(offering + Vector3.UP * 0.157, Vector3(0.66, 0.12, 0.66),
		bronze, 0.044, id, PI * 0.25, Finish.BRONZE)
	_stone_block(offering + Vector3.UP * 0.24, Vector3(0.55, 0.10, 0.55),
		iron, 0.027, id, PI * 0.25, Finish.IRON)
	_stone_block(offering + Vector3.UP * 0.379, Vector3(0.39, 0.33, 0.4),
		Color("#6ea895"), 0.082, id, PI * 0.25, Finish.GLOW)
	_stone_block(offering + Vector3.UP * 0.529, Vector3(0.30, 0.16, 0.30),
		Color("#b2d4ad"), 0.050, id, PI * 0.25, Finish.GLOW)
	for unit: Dictionary in units:
		var unit_id := String(unit.id)
		var bounds: Array = unit.get("footprint", [])
		if bounds.size() != 4:
			continue
		var footprint := Rect2(bounds[0], bounds[1], bounds[2], bounds[3])
		var base := _point(footprint.get_center())
		var span := footprint.size * Vector2(X_SPAN, Z_SPAN)
		if unit_id == "offering_pots":
			var pot_size := footprint.size * Vector2(0.48, 0.92)
			_breakable_urn(Rect2(footprint.position, pot_size), unit_id)
			_breakable_urn(Rect2(footprint.end - pot_size, pot_size * 0.80), unit_id)
		elif unit_id == "spent_wax":
			_stone_block(base + Vector3.UP * 0.11, Vector3(span.x, 0.21, span.y),
				slate.darkened(0.18), 0.046, unit_id)
			_box(base + Vector3.UP * 0.24, Vector3(span.x * 0.81, 0.042, span.y * 0.77),
				iron, unit_id, 0.0, Finish.IRON)
			for offset in [-0.22, 0.22]:
				var height: float = 0.34 + float(offset) * 0.46
				var candle := base + Vector3(offset * span.x, 0.27, offset * span.y * 0.4)
				_stone_block(candle + Vector3.UP * (height * 0.5), Vector3(0.16, height, 0.16),
					Color("#d7bd85"), 0.018, unit_id)
				_box(candle + Vector3.UP * (height + 0.035), Vector3(0.028, 0.07, 0.026),
					iron, unit_id)
				_stone_block(candle + Vector3.UP * (height + 0.11), Vector3(0.078, 0.127, 0.073),
					AMBER, 0.025, unit_id, 0.0, Finish.GLOW)
	_finish(altar)
	return altar


func build_cage_hardware() -> Node3D:
	boxes = _main_box_arrays()
	rng.seed = 41
	var cage := Node3D.new()
	cage.name = "CageHardware"
	var cast_iron := Color("#55636b")
	var inset := Color("#38444a")
	var copper := Color("#a57248")
	for side in [-1.0, 1.0]:
		for rail_z in [-2.60, 1.80]:
			var post := Vector3(side * 3.40, 0.0, rail_z)
			_stone_block(post + Vector3.UP * 0.305, Vector3(0.56, 0.12, 0.57),
				inset, 0.034, "", 0.0, Finish.IRON)
			_stone_block(post + Vector3.UP * 2.84, Vector3(0.46, 0.19, 0.45),
				cast_iron, 0.034, "", 0.0, Finish.IRON)
			for x in [-0.156, 0.156]:
				for z in [-0.156, 0.156]:
					_box(post + Vector3(x, 2.953, z), Vector3(0.075, 0.049, 0.075),
						copper, "", 0.0, Finish.BRONZE)
		var socket := Vector3(side * 3.38, 2.16, -2.60)
		_stone_block(socket, Vector3(0.49, 0.49, 0.43), inset,
			0.045, "", 0.0, Finish.IRON)
		_box(socket + Vector3(0.0, 0.0, 0.221), Vector3(0.28, 0.28, 0.033),
			copper.darkened(0.19), "", 0.0, Finish.BRONZE)
		_box(socket + Vector3(0.0, 0.0, 0.248), Vector3(0.17, 0.175, 0.048),
			cast_iron, "", 0.0, Finish.IRON)
	_finish(cage)
	return cage


func build_breakables(props: Array) -> Node3D:
	var furniture := Node3D.new()
	furniture.name = "BreakableFurniture"
	# All slots are authored. Use the actual rectangle too, since a barrel
	# with the same name sits farther south in a combat room. Never share
	# nodes, health, visibility, layer masks, materials overridden on a node,
	# or fragment transforms between rooms.
	var layout: Array = []
	for prop: Dictionary in props:
		layout.append([String(prop.id), String(prop.kind), Rect2(prop.rect)])
	if _breakable_meshes.has(layout):
		for record: Dictionary in _breakable_meshes[layout]:
			var child := MeshInstance3D.new()
			child.name = record.name
			child.mesh = record.mesh
			child.set_meta("B_assembly", record.assembly)
			furniture.add_child(child)
		return furniture
	boxes = _main_box_arrays()
	for prop: Dictionary in props:
		rng.seed = hash(prop.id)
		var rect: Rect2 = prop.rect
		match StringName(prop.kind):
			&"crate":
				_breakable_crate(rect, prop.id)
			&"barrel":
				_perimeter_prop(rect, prop.id, 1)
			&"urn":
				_breakable_urn(rect, prop.id)
		_breakable_fragments(rect, prop.id, StringName(prop.kind))
	_finish(furniture)
	var entries: Array = []
	for piece: MeshInstance3D in furniture.get_children():
		entries.append({"name": piece.name, "mesh": piece.mesh, "assembly": piece.get_meta("B_assembly")})
	if _breakable_meshes.size() >= 12:
		_breakable_meshes.erase(_breakable_meshes.keys().front())
	_breakable_meshes[layout] = entries
	return furniture


func _breakable_crate(rect: Rect2, id: String) -> void:
	var p := _point(rect.get_center())
	var size := rect.size * Vector2(X_SPAN, Z_SPAN)
	_box(p + Vector3.UP * 0.29, Vector3(size.x * 0.91, 0.56, size.y * 0.91),
		DARK_OAK, id, 0.0, Finish.WOOD)
	for i in 4:
		var tint := _shade(OAK.lightened(0.10), 0.12)
		_box(p + Vector3.UP * (0.105 + i * 0.126), Vector3(size.x * 0.96, 0.115, size.y * 0.96),
			tint, id, 0.0, Finish.WOOD)
		_box(p + Vector3((i - 1.5) * size.x * 0.235, 0.581, 0), Vector3(size.x * 0.223, 0.067, size.y * 0.94),
			tint.lightened(0.07), id, 0.0, Finish.WOOD)
	for x in [-0.383, 0.383]:
		_box(p + Vector3(x * size.x, 0.319, 0), Vector3(0.088, 0.65, size.y),
			METAL, id, 0.0, Finish.IRON)
		for z in [-0.36, 0.36]:
			_box(p + Vector3(x * size.x, 0.65, z * size.y), Vector3(0.072, 0.018, 0.072),
				BRASS, id, 0.0, Finish.BRONZE)
	_box(p + Vector3(0, 0.31, size.y * 0.486), Vector3(size.x * 0.65, 0.14, 0.04),
		Color("#88724f"), id, 0.0, Finish.WOOD)
	_box(p + Vector3(0, 0.621, 0), Vector3(0.25, 0.026, 0.25),
		Color("#bbab83"), id, PI * 0.25)


func _breakable_urn(rect: Rect2, id: String) -> void:
	var p := _point(rect.get_center())
	var span := minf(rect.size.x * X_SPAN, rect.size.y * Z_SPAN)
	var clay := Color("#9a5d45")
	for tier in 6:
		var width: float = [0.54, 0.72, 0.88, 0.90, 0.76, 0.53][tier] * span
		var tint := Color("#c49c6d") if tier == 3 else _shade(clay, 0.14)
		_stone_block(p + Vector3.UP * (0.075 + tier * 0.12), Vector3(width, 0.127, width),
			tint, 0.050, id)
	_stone_block(p + Vector3.UP * 0.766, Vector3(span * 0.58, 0.13, span * 0.58),
		clay.lightened(0.17), 0.042, id)
	_box(p + Vector3.UP * 0.834, Vector3(span * 0.34, 0.013, span * 0.34),
		clay.darkened(0.70), id, PI * 0.25)


func _breakable_fragments(rect: Rect2, id: String, kind: StringName) -> void:
	var p := _point(rect.get_center())
	var span := minf(rect.size.x * X_SPAN, rect.size.y * Z_SPAN)
	var color := Color("#a66b51") if kind == &"urn" else OAK
	var finish := Finish.STONE if kind == &"urn" else Finish.WOOD
	for fragment in 7:
		var angle := TAU * fragment / 7.0 + rng.randf_range(-0.24, 0.24)
		var reach := rng.randf_range(0.20, 0.52) * span
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var cut := rng.randf_range(0.14, 0.28) * span
		var tone := _shade(color.lightened(0.12), 0.22)
		_stone_block(p + direction * reach + Vector3.UP * 0.053,
			Vector3(cut * (1.35 if kind == &"urn" else 2.05), 0.09, cut), tone, 0.036,
			id + "_debris", angle, finish)
		_box(p + direction * (reach * 0.68) + Vector3.UP * rng.randf_range(0.04, 0.29),
			Vector3(cut * 0.57, cut * 0.45, cut * 0.54), tone.lightened(0.18), id + "_burst", angle)
	if kind != &"urn":
		_box(p + Vector3(0.22 * span, 0.075, 0.08), Vector3(0.12, 0.07, span * 0.5),
			METAL.lightened(0.10), id + "_debris", 0.44, Finish.IRON)


func build_gate() -> Node3D:
	var gate := Node3D.new()
	if gate_mesh != null:
		var instance := MeshInstance3D.new()
		instance.name = "Ironwork"
		instance.mesh = gate_mesh
		gate.add_child(instance)
		return gate
	boxes = _main_box_arrays()
	for i in 9:
		var x := -0.96 + i * 0.24
		var weight := 0.14 if i in [0, 4, 8] else 0.09
		_box(Vector3(x, 0.82, 0), Vector3(weight, 1.64, 0.12), METAL, "", 0.0, Finish.IRON)
		_box(Vector3(x, 1.51, 0.006), Vector3(weight + 0.034, 0.12, 0.16), METAL.lightened(0.15), "", 0.0, Finish.IRON)
	for y in [0.18, 1.40]:
		_box(Vector3(0, y, 0), Vector3(2.15, 0.19, 0.20), METAL.darkened(0.12), "", 0.0, Finish.IRON)
		_box(Vector3(0, y + 0.06, 0), Vector3(2.06, 0.044, 0.22), BRASS.darkened(0.26), "", 0.0, Finish.BRONZE)
		for x in [-0.93, -0.48, 0.0, 0.48, 0.93]:
			for face in [-1.0, 1.0]:
				_box(Vector3(x, y, face * 0.114), Vector3(0.075, 0.075, 0.030), BRASS, "", PI * 0.25, Finish.BRONZE)
	_box(Vector3(0, 0.82, 0), Vector3(0.36, 0.32, 0.17), METAL.darkened(0.17), "", 0.0, Finish.IRON)
	for face in [-1.0, 1.0]:
		_box(Vector3(0, 0.82, face * 0.11), Vector3(0.15, 0.12, 0.075), BRASS, "", PI * 0.25, Finish.BRONZE)
	_finish(gate)
	var ironwork := gate.get_child(0) as MeshInstance3D
	ironwork.name = "Ironwork"
	gate_mesh = ironwork.mesh as ArrayMesh
	return gate


func _point(p: Vector2, height := FLOOR_Y) -> Vector3:
	return Vector3((p.x - 0.5) * X_SPAN, height, (p.y - 0.5) * Z_SPAN)


func _rect_fill(rect: Rect2, height: float, color: Color, group := "", inset := 0.0, base := FLOOR_Y) -> void:
	var size := rect.size * Vector2(X_SPAN, Z_SPAN) - Vector2.ONE * inset
	_box(_point(rect.get_center(), base + height * 0.5), Vector3(size.x, height, size.y), color, group)


func _add_dungeon_floor(scene: Node3D) -> void:
	# Reuse the carved slabs and their painted mineral/roughness atlases from the event-room kit.
	if floor_meshes.is_empty():
		var shell := DUNGEON_SHELL.instantiate()
		for part: MeshInstance3D in shell.find_children("Floor_*", "MeshInstance3D", true, false):
			if part.name != &"Floor_Substrate":
				var slab: Mesh = part.mesh.duplicate()
				for surface in slab.get_surface_count():
					var original := slab.surface_get_material(surface) as BaseMaterial3D
					if original != null and original.albedo_texture != null:
						var pavement := ShaderMaterial.new()
						pavement.shader = PAVING_SHADER
						pavement.set_shader_parameter("paving", original.albedo_texture)
						pavement.set_shader_parameter("packed_orm", original.roughness_texture)
						slab.surface_set_material(surface, pavement)
				floor_meshes.append(slab)
		shell.free()
	for mesh in floor_meshes:
		var floor_piece := MeshInstance3D.new()
		floor_piece.mesh = mesh
		floor_piece.name = mesh.resource_name
		floor_piece.scale = Vector3(X_SPAN / 16.0, 1.0, Z_SPAN / 12.0)
		scene.add_child(floor_piece)



static func gate_center(direction: Vector2i) -> Vector3:
	var radius := 8.55 if direction.x != 0 else 6.72
	return Vector3(direction.x, 0, direction.y) * (radius + GATE_TRACK)


static func opening_half_width(direction: Vector2i) -> float:
	return Z_SPAN * 0.115 if direction.x != 0 else X_SPAN * 0.092


static func gate_scale(direction: Vector2i) -> Vector3:
	var width := opening_half_width(direction) - GATE_JAMB - GATE_SIDE_PLAY
	var top := FLOOR_Y + CAP_CENTER - CAP_THICKNESS * 0.5 - 0.020
	return Vector3(width / GATE_HALF_WIDTH, top / GATE_HEIGHT, 1.0)


func _threshold(direction: Vector2i) -> void:
	var side := direction.x != 0
	var turn := PI * 0.5 if side else 0.0
	var basis := Basis(Vector3.UP, turn)
	var outward := Vector3(direction.x, 0, direction.y)
	var axis := gate_center(direction) + Vector3.UP * FLOOR_Y
	var p := axis - outward * GATE_TRACK
	var track := GATE_TRACK
	for interval: Vector2 in [Vector2(-0.62, track - 0.17), Vector2(track + 0.17, 0.62)]:
		var center := p + outward * (interval.x + interval.y) * 0.5 + Vector3.UP * 0.06
		_stone_block(center, Vector3(3.20, 0.13, interval.y - interval.x), BRICK.lightened(0.16), 0.034, "", turn)
	for offset in [-0.54, 0.54]:
		_box(p + basis * Vector3(0, 0.142, offset), Vector3(3.08, 0.043, 0.13), METAL, "", turn, Finish.IRON)
		for plate in range(-2, 3):
			_box(p + basis * Vector3(plate * 0.43, 0.168, offset), Vector3(0.11, 0.014, 0.092), BRASS.darkened(0.18), "", turn, Finish.BRONZE)
	# The lintel bears on the jambs, with the ironwork centered in their two U-channels.
	var frame_group := "ArchitectureWallsFrame" + (("East" if p.x > 0 else "West") if side else ("South" if p.z > 0 else "North"))
	var half_open := opening_half_width(direction)
	var outer_edge := X_SPAN * 0.5 - absf(p.x) if side else Z_SPAN * 0.5 - absf(p.z)
	var cap_front := -0.44
	var cap_back := outer_edge - GATE_TRACK
	var depth := cap_back - cap_front
	var mid_depth := (cap_front + cap_back) * 0.5
	var wall_face := _wall_face_tint()
	var stone_color := _wall_cap_tint(0.12)
	var seat_width := 0.42
	var clear_span := (half_open - seat_width) * 2.0
	var post_height := CAP_CENTER - CAP_THICKNESS * 0.5
	var cap := axis + outward * mid_depth + Vector3.UP * CAP_CENTER
	_stone_block(cap, Vector3(clear_span, CAP_THICKNESS, depth), stone_color, 0.028, frame_group, turn)
	# Recess the gate between the front and rear masonry faces of the lintel.
	for face_depth: float in [cap_front + 0.07, cap_back - 0.07]:
		var soffit := axis + outward * face_depth + Vector3.UP * (post_height - 0.11)
		_stone_block(soffit, Vector3(clear_span, 0.22, 0.14), wall_face, 0.025, frame_group, turn)
	for hand: float in [-1.0, 1.0]:
		var seat := axis + basis * Vector3(hand * (half_open - seat_width * 0.5), 0, 0)
		var crown := seat + outward * mid_depth + Vector3.UP * (CAP_CENTER + 0.0325)
		_stone_block(crown, Vector3(seat_width, CAP_THICKNESS + 0.065, depth), stone_color, 0.034, frame_group, turn)
		var jamb := axis + basis * Vector3(hand * (half_open - GATE_JAMB * 0.5), 0, 0)
		# A narrow spine beside the track and broader dressed blocks on either face.
		_box(jamb + Vector3.UP * post_height * 0.5, Vector3(GATE_JAMB, post_height, 0.56), wall_face.darkened(0.15), frame_group, turn)
		for section: Vector2 in [Vector2(cap_front - 0.30, -0.28), Vector2(0.28, cap_back)]:
			var course_height := post_height / 3.0
			for course in 3:
				var pillar := seat + outward * (section.x + section.y) * 0.5 + Vector3.UP * ((course + 0.5) * course_height)
				_stone_block(pillar, Vector3(seat_width, course_height, section.y - section.x), wall_face.darkened(0.04 * (course % 2)), 0.032, frame_group, turn)
		var cheek := axis + basis * Vector3(hand * (half_open - GATE_JAMB - 0.055), post_height * 0.5, 0)
		for face: float in [-1.0, 1.0]:
			_box(cheek + outward * face * 0.241, Vector3(0.11, post_height, 0.06), METAL, frame_group, turn, Finish.IRON)
	# Recessed brass chevrons read even when the lintel hides the portcullis.
	var light_group := "Signal_" + (("east" if direction.x > 0 else "west") if side else ("south" if direction.y > 0 else "north"))
	var plate := cap + Vector3.UP * (0.5 * CAP_THICKNESS + 0.04)
	_box(plate, Vector3(1.44, 0.074, 0.77), METAL.darkened(0.38), frame_group, turn, Finish.IRON)
	var tangent := Vector3(direction.y, 0, -direction.x)
	for hand: float in [-1.0, 1.0]:
		var strap := plate + tangent * hand * 0.87
		_box(strap, Vector3(0.18, 0.103, depth - 0.02), BRASS.darkened(0.17), frame_group, turn, Finish.BRONZE)
		for stud in [-0.26, 0.26]:
			_box(strap + outward * stud + Vector3.UP * 0.06, Vector3(0.097, 0.048, 0.097), BRASS, frame_group, 0.0, Finish.BRONZE)
		var angle := atan2(outward.x, outward.z) + hand * 0.95
		var needle := plate - tangent * hand * 0.244 + outward * 0.023 + Vector3.UP * 0.045
		_box(needle + Vector3.UP * 0.019, Vector3(0.14, 0.019, 0.67), Color("#b2ffe7"), light_group, angle)
		var lamp := plate + tangent * (half_open - 0.23) * hand + Vector3.UP * 0.058
		_box(lamp, Vector3(0.32, 0.072, 0.67), METAL.darkened(0.35), frame_group, turn, Finish.IRON)
		_box(lamp + Vector3.UP * 0.06, Vector3(0.175, 0.065, 0.51), Color("#57e1c4"), light_group, turn)
	# A stone landing beyond the north throat is visible through the open frame.
	if not side and p.z < 0:
		var landing := Vector3(0, -0.075, -Z_SPAN * 0.5 - 0.53)
		_stone_block(landing, Vector3(half_open * 2 + 0.28, 0.15, 1.06), BRICK.darkened(0.34), 0.025, "ArchitectureWalls")


func _wall_face_tint() -> Color:
	return Color("#33454f").lerp(stone, 0.08)


func _wall_cap_tint(face_mix: float) -> Color:
	return WALL_CAP.lerp(_wall_face_tint(), face_mix).darkened(0.09)


func _wall(rect: Rect2, corner := false) -> void:
	var center := _point(rect.get_center())
	var size := rect.size * Vector2(X_SPAN, Z_SPAN)
	var along_x := size.x >= size.y
	var turn := 0.0 if along_x else PI * 0.5
	var basis := Basis(Vector3.UP, turn)
	var length := maxf(size.x, size.y)
	var across := minf(size.x, size.y)
	var north := rect.position.y < 0.12
	var height := WALL_HEIGHT
	var inward := 1.0 if (basis * Vector3.BACK).dot(center) < 0.0 else -1.0
	var cols := maxi(2, roundi(length / 0.94))
	var tiers := maxi(2, roundi(height / 0.30))
	var run := length / cols
	var wear := RandomNumberGenerator.new()
	wear.seed = hash([growth_key, rect, "weathering"])
	var worn_joint := wear.randf_range(length * 0.15, length * 0.85)
	var weather_width := wear.randf_range(1.05, 2.1)
	var damaged_bay := not corner and wear.randf() < 0.46
	var cracked_row := wear.randi_range(0, 1)
	var weather_strength := wear.randf_range(0.62, 0.86) if damaged_bay else wear.randf_range(0.14, 0.42)
	var wall_tint := _wall_face_tint()
	# The right-hand north bay contains one recessed cupboard. Its backing
	# continues behind the opening and keeps the outside face closed.
	var has_niche := not corner and along_x and north and center.x > 0.0 and length > 5.0 and across > 0.90
	var niche_x := -length * 0.10
	var niche_half := 0.94
	var core_inset := 0.52 if has_niche else 0.14
	var core_center := center + basis * Vector3(0, height * 0.5 - 0.05, -inward * core_inset * 0.5)
	_box(core_center, Vector3(length - 0.045, height + 0.08, across - core_inset - 0.18), MORTAR.darkened(0.27), "", turn)
	for tier in tiers:
		for col in cols + 1:
			var left := maxf(0.0, (col - 0.5 * (tier % 2)) * run)
			var right := minf(length, (col + 1.0 - 0.5 * (tier % 2)) * run)
			if right - left < 0.06:
				continue
			var p := center + basis * Vector3((left + right - length) * 0.5, 0.017 + height / tiers * (tier + 0.5), 0)
			var block := Vector3(right - left - 0.028, height / tiers - 0.032, across - rng.randf_range(0.0, 0.07))
			var tint := _shade(wall_tint, 0.11).darkened(0.13 if tier == 0 else 0.0)
			var exposure := 1.0 - smoothstep(0.0, weather_width, absf((left + right) * 0.5 - worn_joint + 0.12 * tier))
			# Moisture collects in the lower courses, following staggered mortar joints.
			var damp := exposure * weather_strength * _moisture(center) * (1.0 - 0.58 * tier / tiers)
			tint = tint.lerp(Color("#142b2c"), damp)
			if has_niche and tier > 0 and tier < tiers - 1:
				var opening_left := length * 0.5 + niche_x - niche_half
				var opening_right := opening_left + niche_half * 2.0
				if left < opening_right and right > opening_left:
					for span: Vector2 in [Vector2(left, opening_left), Vector2(opening_right, right)]:
						if span.y - span.x > 0.08:
							var cut_pos := Vector3(center.x + (span.x + span.y - length) * 0.5, p.y, p.z)
							_box(cut_pos, Vector3(span.y - span.x - 0.028, block.y, block.z), tint)
					continue
			_box(p, block, tint, "", turn)
	if has_niche:
		var course := height / tiers
		var sill := center + Vector3(niche_x, course + 0.02, across * 0.5)
		_north_wall_niche(sill, niche_half, height - 2.0 * course, wall_tint)

	# A projecting foot and a sloped coping reveal the wall depth from the fixed camera.
	for course_index in cols:
		var offset := (course_index + 0.5) * run - length * 0.5
		var foot := center + basis * Vector3(offset, 0.14, inward * (across * 0.5 - 0.02))
		_stone_block(foot, Vector3(run - 0.028, 0.24, 0.21), wall_tint.darkened(0.18), 0.035, "", turn)
		var coping := center + basis * Vector3(offset, height + 0.12, inward * (across * 0.5 - 0.04))
		if damaged_bay and absf(offset + length * 0.5 - worn_joint) < run * 0.5:
			var stump := coping + basis * Vector3(-run * 0.16, 0, 0)
			_stone_block(stump, Vector3(run * 0.66, 0.16, 0.21), wall_tint, 0.03, "", turn)
			var break_face := coping + basis * Vector3(run * 0.33, -0.04, -inward * 0.055)
			_box(break_face, Vector3(run * 0.29, 0.08, 0.10), wall_tint.darkened(0.28), "", turn)
		else:
			_stone_block(coping, Vector3(run - 0.024, 0.16, 0.21), Color("#344849"), 0.035, "", turn)

	# Keep wear stable and independent of the room-prop random sequence.
	wear.seed = hash([rect, growth_key, "cap chips"])
	var cap_depth := across / 2.0
	for row in 2:
		var row_shift := 0.5 * row * run
		for col in cols + 1:
			var left := maxf(0.0, col * run - row_shift)
			var right := minf(length, (col + 1.0) * run - row_shift)
			if right - left < 0.06:
				continue
			var lip := (float(row) - 0.5) * cap_depth
			var cap := center + basis * Vector3((left + right - length) * 0.5, height + 0.075, lip)
			var tone := _shade(_wall_cap_tint(0.12 if lip * inward > 0.0 else 0.03), 0.045)
			var patina := 1.0 - smoothstep(0.0, weather_width, absf((left + right) * 0.5 - worn_joint))
			tone = tone.lerp(Color("#132327"), patina * weather_strength)
			var block_size := Vector3(right - left - 0.035, 0.175, cap_depth - 0.038)
			var bevel := rng.randf_range(0.037, 0.073)
			if damaged_bay and row == cracked_row and left <= worn_joint and worn_joint < right and block_size.x > 0.55:
				_fractured_cap(cap, block_size, tone, turn, inward if col % 2 == 0 else -inward)
			elif not corner and block_size.x > 0.6 and wear.randf() < 0.12 + 0.44 * patina:
				_chipped_coping(cap, block_size, tone, turn, bevel, inward)
			else:
				_stone_block(cap, block_size, tone, bevel, "", turn)

	if corner:
		var fall_side := 1.0 if (hash(growth_key) & 1) == 0 else -1.0
		if not growth_key.is_empty() and signf(center.x * center.z) == fall_side:
			_corner_scree(center, size, wear)
		if not growth_key.is_empty() and _moisture(center) > 0.28:
			wear.seed = hash([growth_key, rect, "corner moss"])
			_corner_moss(center, size, wear)
		return
	for end: float in [-1.0, 1.0]:
		var x := end * (length * 0.5 - 0.39)
		_wall_buttress(center, basis, turn, x, inward * (across * 0.5 - 0.20), height, wall_tint)
	if length > 4.5:
		_wall_buttress(center, basis, turn, length * 0.11, inward * (across * 0.5 - 0.20), height, wall_tint)


	if growth_key.is_empty():
		return
	var moisture := _moisture(center)
	if moisture < 0.30:
		return
	wear.seed = hash([growth_key, rect])
	# Start on a real brick joint toward the damp corner, away from the door shoulders.
	var corner_dir := Vector3(signf(center.x) * X_SPAN * 0.5, 0, signf(center.z) * Z_SPAN * 0.5) - center
	var hand := signf((basis.inverse() * corner_dir).x)
	var anchor := hand * (length * 0.5 - run * (1.0 if length < 4.0 else 1.5))
	anchor = clampf(roundf((anchor + length * 0.5) / run) * run - length * 0.5, -length * 0.5 + 0.72, length * 0.5 - 0.72)
	if has_niche and absf(anchor - niche_x) < niche_half + 0.60:
		return
	_moss_ledge(center, basis, turn, anchor, inward, across, length, moisture, wear)
	if wear.randf() < moisture:
		_wall_ivy(center, basis, turn, anchor, inward, across, height, length, wear)


func _moisture(center: Vector3) -> float:
	var pattern := absi(hash(growth_key))
	var wet := Vector2(1 if pattern % 2 == 0 else -1, 1 if pattern % 4 < 2 else -1)
	var corner := Vector2(signf(center.x), signf(center.z))
	if corner == wet:
		return 1.0
	var same_bank := corner.x == wet.x if pattern % 8 < 4 else corner.y == wet.y
	if same_bank:
		return 0.46
	return 0.15


func _corner_moss(center: Vector3, size: Vector2, wear: RandomNumberGenerator) -> void:
	const CELL := 0.09
	var wet := _moisture(center)
	var length := size.x * wear.randf_range(0.68, 0.91) * wet
	var half_width := wear.randf_range(0.20, 0.31) * wet
	# The two rows of coping stones meet on the centreline; the cushion follows that seam.
	var start_x := wear.randf_range(-0.14, 0.14)
	var phase := wear.randf_range(0.0, TAU)
	var cross_joint := -start_x
	var reach_z := 0.14 + 0.32 * wet
	for col in range(-12, 13):
		var x := col * CELL
		var end_fade := maxf(0.0, 1.0 - pow(absf(x) / length * 2.0, 2))
		var width := half_width * end_fade * (0.78 + 0.23 * sin(col * 0.59 + phase))
		for row in range(-5, 6):
			var z := row * CELL
			var distance := absf(z - 0.052 * sin(col * 0.46 + phase))
			var across_joint := maxf(0.0, 1.0 - absf(x - cross_joint) / (0.09 + 0.12 * wet)) * clampf(1.0 - z / reach_z, 0.0, 1.0) if z > 0.0 else 0.0
			var cushion := maxf(clampf(1.0 - distance / maxf(0.01, width), 0, 1) * end_fade, across_joint)
			if cushion < wear.randf_range(0.035, 0.20) or absf(start_x + x) + CELL * 0.5 > size.x * 0.5:
				continue
			var h := 0.023 + 0.075 * cushion + wear.randf_range(0.0, 0.021)
			var pos := center + Vector3(start_x + x, WALL_HEIGHT + 0.162 + h * 0.5, z)
			_box(pos, Vector3(CELL, h, CELL), Color("#374732").lerp(Color("#74805a"), cushion * 0.71), "ArchitectureWallsMoss")


func _moss_ledge(center: Vector3, basis: Basis, turn: float, anchor: float, inward: float, across: float, length: float, wet: float, wear: RandomNumberGenerator) -> void:
	var reach := wear.randf_range(0.72, 1.30) * wet
	var course := WALL_HEIGHT / roundi(WALL_HEIGHT / 0.30)
	# One connected cushion rounds the lip. Vary its depth along the seam;
	# the upright fringe remains on the exposed stone, just under the coping.
	var phase := wear.randf_range(0.0, TAU)
	for col in range(-14, 15):
		var x := col * 0.10
		var envelope := maxf(0.0, 1.0 - pow(absf(x) / reach, 1.65))
		var pad := envelope * (0.69 + 0.24 * sin(phase + x * 4.2))
		if pad < 0.09 or absf(anchor + x) > length * 0.5 - 0.36:
			continue
		var rock_edge := across * 0.5 + 0.064
		var tone := Color("#364b37").lerp(Color("#737e4f"), pad * 0.78)
		var cells := maxi(1, roundi(pad * wet * 4.8))
		for row in cells:
			var along := rock_edge - 0.045 - row * 0.09
			var bed := WALL_HEIGHT + (0.199 if along >= across * 0.5 - 0.145 else 0.161)
			var h := 0.020 + pad * (0.038 + 0.015 * sin(col * 1.41 + row))
			var top := center + basis * Vector3(anchor + x, bed + h * 0.5, inward * along)
			_box(top, Vector3(0.10, h, 0.09), tone, "ArchitectureWallsMoss", turn)
		var fringe := 0.04 + pad * (0.09 + 0.055 * cos(phase + x * 8.0))
		var rim := center + basis * Vector3(anchor + x, WALL_HEIGHT + 0.202 - fringe * 0.5, inward * (rock_edge + 0.013))
		_box(rim, Vector3(0.10, fringe, 0.032), tone.darkened(0.12), "ArchitectureWallsMoss", turn)
	for row in 2:
		for col in range(-10, 11):
			var x := col * 0.105
			var spread := 1.0 - absf(x) / reach
			if absf(anchor + x) > length * 0.5 - 0.4 or spread < 0.04 or wear.randf() > spread + 0.40:
				continue
			var thickness := wear.randf_range(0.032, 0.092) * (0.5 + spread)
			var y := course * (1 + row) + 0.024
			var point := center + basis * Vector3(anchor + x, y, inward * (across * 0.5 - 0.005))
			_box(point, Vector3(0.105, thickness, 0.085), Color("#344737").lerp(Color("#66704c"), spread * 0.64), "ArchitectureWallsMoss", turn)


# A recessed bed and two stepped pieces expose the fracture across the top course.
func _fractured_cap(cap: Vector3, size: Vector3, tone: Color, turn: float, inward: float) -> void:
	var basis := Basis(Vector3.UP, turn)
	var base_h := 0.045
	var upper_h := size.y - base_h
	_box(cap - Vector3.UP * upper_h * 0.5, Vector3(size.x, base_h, size.z), tone.darkened(0.60), "", turn)
	for band in 3:
		var depth := size.z / 3.0
		var split := size.x * (0.30 + 0.16 * band)
		var gap := minf(size.x * 0.15, 0.105)
		var z := inward * (band - 1) * depth
		var left := Vector3(split * 0.5 - size.x * 0.5, base_h * 0.5, z)
		_box(cap + basis * left, Vector3(split, upper_h, depth), tone, "", turn)
		var width := size.x - split - gap
		var right := Vector3((split + gap) * 0.5, base_h * 0.5 - 0.027, z)
		_box(cap + basis * right, Vector3(width, upper_h - 0.054, depth), tone.darkened(0.21), "", turn)


func _corner_scree(center: Vector3, size: Vector2, wear: RandomNumberGenerator) -> void:
	var inward := Vector3(-signf(center.x), 0, -signf(center.z))
	var toe := center + inward * Vector3(size.x * 0.5 + 0.20, 0, size.y * 0.5 + 0.24)
	# Cluster the larger fallen stones by the wall and spread smaller chips into the room.
	if center.z > 0:
		toe.z -= 0.65
	var offsets := [Vector2(0.18, 0.25), Vector2(0.78, 0.18), Vector2(0.36, 0.72), Vector2(1.16, 0.51), Vector2(0.12, 1.10), Vector2(1.48, 0.16)]
	var stone_chip := Color("#515951")
	for i in offsets.size():
		var offset: Vector2 = offsets[i]
		var at := toe + inward * Vector3(offset.x + wear.randf_range(-0.06, 0.06), 0, offset.y)
		var scale_factor := wear.randf_range(0.88, 1.08) * (1.0 - 0.115 * i)
		var block := Vector3(0.62, 0.28, 0.46) * scale_factor
		var tint := stone_chip.lerp(Color("#353e3c"), wear.randf_range(0.06, 0.72))
		at.y = FLOOR_Y + block.y * 0.5
		_stone_block(at, block, tint, 0.042, "", wear.randf_range(-0.22, 0.22))
		if i == 0:
			_stone_block(at + Vector3(0, block.y * 0.5 + 0.075, 0), Vector3(0.41, 0.15, 0.27), stone_chip, 0.028, "", 0.24)


func _chipped_coping(cap: Vector3, size: Vector3, tone: Color, turn: float, bevel: float, inward: float) -> void:
	var basis := Basis(Vector3.UP, turn)
	var chip := Vector2(size.x * 0.25, size.z * 0.28)
	var lower := 0.09
	_stone_block(cap + Vector3.DOWN * (size.y - lower) * 0.5, Vector3(size.x, lower, size.z), tone.darkened(0.14), bevel, "", turn)
	var ledge := cap + Vector3.UP * lower * 0.5
	_box(ledge + basis * Vector3(-chip.x * 0.5, 0, 0), Vector3(size.x - chip.x, size.y - lower, size.z), tone, "", turn)
	_box(ledge + basis * Vector3((size.x - chip.x) * 0.5, 0, -inward * chip.y * 0.5), Vector3(chip.x, size.y - lower, size.z - chip.y), tone, "", turn)


func _wall_ivy(center: Vector3, basis: Basis, turn: float, anchor: float, inward: float, across: float, height: float, length: float, wear: RandomNumberGenerator) -> void:
	var stem := Color("#46503b")
	var shade := Color("#364e39")
	var leaf := Color("#64794b")
	var lip := across * 0.5
	var top := height + 0.182
	var start := center + basis * Vector3(anchor, top, inward * (lip - 0.25))
	var direction := -1.0 if anchor > 0.0 else 1.0
	var reach := wear.randf_range(0.30, 0.98)
	_box(start + basis * Vector3(direction * reach * 0.5, 0, 0), Vector3(reach, 0.055, 0.073), stem, "ArchitectureWallsIvy", turn)
	var branches := wear.randi_range(1, 3)
	for branch in branches:
		var fraction := (branch + wear.randf_range(0.12, 0.88)) / branches
		var branch_x := anchor + reach * fraction * direction
		var shoulder := center + basis * Vector3(branch_x, top + 0.012, inward * (lip - 0.07))
		_box(shoulder, Vector3(0.075, 0.060, 0.41), stem, "ArchitectureWallsIvy", turn)
		var root := center + basis * Vector3(branch_x, top, inward * (lip + 0.046))
		var links := wear.randi_range(5, 7) if branch == 0 else wear.randi_range(1, 3)
		var drift := direction if wear.randf() < 0.60 else -direction
		for step in links:
			var fall := wear.randf_range(0.12, 0.24)
			var run := wear.randf_range(0.055, 0.18)
			if absf((basis.inverse() * (root - center)).x + drift * run) > length * 0.5 - 0.30:
				drift *= -1.0
			_box(root + Vector3.DOWN * fall * 0.5, Vector3(0.057, fall, 0.095), stem, "ArchitectureWallsIvy", turn)
			root += Vector3.DOWN * fall
			_box(root + basis * Vector3(drift * run * 0.5, 0, 0), Vector3(run, 0.057, 0.082), stem, "ArchitectureWallsIvy", turn)
			root += basis * Vector3(drift * run, 0, 0)
			if wear.randf() < 0.34:
				drift *= -1.0
			if step == links - 1 or wear.randf() < 0.82 - float(step) * 0.075:
				var hand := 1.0 if wear.randf() < 0.5 else -1.0
				var width := wear.randf_range(0.16, 0.30) * lerpf(1.0, 0.58, float(step) / links)
				var tip := root + basis * Vector3(hand * width * 0.42, 0.024, inward * 0.054)
				_box(tip, Vector3(width, 0.11, 0.107), shade.lerp(leaf, wear.randf_range(0.12, 0.77)), "ArchitectureWallsIvy", turn)
				_box(tip + basis * Vector3(hand * width * 0.17, 0.077, 0), Vector3(width * 0.55, 0.044, 0.070), leaf, "ArchitectureWallsIvy", turn)
		var crown := shoulder + basis * Vector3(direction * 0.065, 0.045, -inward * 0.04)
		_box(crown, Vector3(wear.randf_range(0.10, 0.26), 0.05, 0.17), shade, "ArchitectureWallsIvy", turn)


func _north_wall_niche(sill: Vector3, half_width: float, opening_height: float, tint: Color) -> void:
	var edging := tint.lerp(Color("#9e8e70"), 0.38)
	var span := half_width * 2.0
	_stone_block(sill + Vector3(0, 0.07, -0.24), Vector3(span - 0.01, 0.14, 0.48), edging, 0.036)
	for side: float in [-1.0, 1.0]:
		var jamb := sill + Vector3(side * (half_width - 0.09), opening_height * 0.5, -0.225)
		_box(jamb, Vector3(0.17, opening_height - 0.28, 0.45), edging.darkened(0.09))
	_stone_block(sill + Vector3(0, opening_height - 0.07, -0.235), Vector3(span - 0.01, 0.14, 0.47), edging, 0.032)
	var ledge := sill + Vector3(0, 0.14, -0.19)
	var crock := ledge + Vector3(-0.28, 0, 0)
	var clay := Color("#aa6b46")
	_stone_block(crock + Vector3.UP * 0.16, Vector3(0.43, 0.32, 0.33), clay, 0.06)
	_box(crock + Vector3.UP * 0.36, Vector3(0.27, 0.08, 0.22), clay.darkened(0.08))
	_box(crock + Vector3.UP * 0.42, Vector3(0.32, 0.04, 0.26), clay.lightened(0.09))
	_box(crock + Vector3.UP * 0.445, Vector3(0.21, 0.012, 0.15), DARK_OAK.darkened(0.25))
	var flask := ledge + Vector3(0.29, 0, 0.045)
	_stone_block(flask + Vector3.UP * 0.13, Vector3(0.26, 0.26, 0.25), Color("#738b81"), 0.045)
	_box(flask + Vector3.UP * 0.31, Vector3(0.13, 0.10, 0.14), Color("#607970"))
	_box(flask + Vector3.UP * 0.385, Vector3(0.14, 0.05, 0.15), OAK, "", 0.0, Finish.WOOD)


func _wall_buttress(center: Vector3, basis: Basis, turn: float, x: float, z: float, height: float, tint: Color) -> void:
	var base := center + basis * Vector3(x, 0, z)
	var accent := tint.lerp(BLOCK_EDGE, 0.31)
	_box(base + Vector3.UP * 0.12, Vector3(0.66, 0.22, 0.40), tint.darkened(0.22), "", turn)
	_box(base + Vector3.UP * (height * 0.50), Vector3(0.49, height * 0.82, 0.34), accent, "", turn)
	_box(base + Vector3.UP * (height - 0.015), Vector3(0.63, 0.15, 0.40), tint.darkened(0.07), "", turn)
	var crest := base + Vector3.UP * (height + 0.102)
	_stone_block(crest, Vector3(0.65, 0.174, 0.40), WALL_CAP.lerp(accent, 0.20), 0.066, "", turn)


# Sconces remain inside the original plinths. The open cage has a warm
# inner wick and a cool lip of aged copper to silhouette it against the light.
func _sconce(p: Vector3) -> void:
	var iron := Color("#384854")
	_stone_block(p + Vector3.DOWN * 0.145, Vector3(0.42, 0.225, 0.42), iron, 0.037)
	_box(p + Vector3.UP * 0.23, Vector3(0.19, 0.59, 0.19), iron, "", 0.0, Finish.IRON)
	for y in [0.02, 0.52]:
		_box(p + Vector3.UP * y, Vector3(0.28, 0.098, 0.28), BRASS, "", 0.0, Finish.BRONZE)
	var light := p + Vector3.UP * 0.86
	var rim := Color("#91653a")
	for y in [-0.27, 0.26]:
		_box(light + Vector3.UP * y, Vector3(0.48, 0.084, 0.46), iron.darkened(0.18), "", 0.0, Finish.IRON)
		_box(light + Vector3.UP * (y + 0.045), Vector3(0.50, 0.031, 0.48), rim, "", 0.0, Finish.BRONZE)
	_box(light, Vector3(0.34, 0.48, 0.33), sconce_flame, "Embers")
	_box(light + Vector3.BACK * 0.173, Vector3(0.20, 0.35, 0.02), sconce_core, "Embers")
	for side in [-1.0, 1.0]:
		_box(light + Vector3(side * 0.17, 0, 0.165), Vector3(0.047, 0.47, 0.048), rim, "", 0.0, Finish.BRONZE)
	_stone_block(light + Vector3.UP * 0.36, Vector3(0.34, 0.12, 0.31), rim, 0.046, "", 0, Finish.BRONZE)
	_box(light + Vector3.UP * 0.437, Vector3(0.17, 0.066, 0.16), BRASS, "", 0.0, Finish.BRONZE)


# Keep plant and mineral silhouettes outside the walkable envelope. Opposing
# pairs of corners give even two adjacent galleries a different profile.
func _overgrowth() -> void:
	var growth := RandomNumberGenerator.new()
	growth.seed = hash([growth_key, "alcoves"])
	var side := 1 if growth.randi() % 2 else -1
	var style := int(growth.randi() % 3)
	_wall_works(side, style)
	for corner: Vector2 in [Vector2(side, -1), Vector2(-side, 1), Vector2(-side, -1)]:
		var root := Vector3(corner.x * 8.17, 1.79, corner.y * 5.94)
		var born := corner.y < 0 and corner.x == side
		for index in (13 if born else 7):
			var tip := root + Vector3(growth.randf_range(-0.9, 0.87), growth.randf_range(-0.06, 0.06), growth.randf_range(-0.67, 0.63))
			var width := growth.randf_range(0.27, 0.61)
			_stone_block(tip, Vector3(width, growth.randf_range(0.14, 0.39), width * 0.8), Color("#345061"), 0.038, "ArchitectureWallsDrift", growth.randf_range(-0.5, 0.5))
		if born or (style == 1 and corner.y > 0):
			_quarry_gems(root, growth)
		else:
			_fern(root, growth)
	var ledge := Vector3(-side * growth.randf_range(4.25, 5.61), 1.8, -5.31)
	_fern(ledge, growth)
	for strand in 6:
		var top := ledge + Vector3(growth.randf_range(-0.97, 0.80), 0, 0.25)
		var length := growth.randf_range(0.24, 1.13)
		_box(top + Vector3.DOWN * length * 0.5, Vector3(0.045, length, 0.055), Color("#445234"), "ArchitectureWallsIvy")
		for i in int(length * 4):
			var shift := 1.0 if i % 2 == 0 else -1.0
			var base := top + Vector3(0.07 * shift, -i * 0.24 - 0.1, 0.035)
			_box(base, Vector3(0.17, 0.12, 0.12), Color("#598344").darkened(growth.randf_range(0, 0.33)), "ArchitectureWallsIvy", shift * 0.42, Finish.GLOW)


func _fern(p: Vector3, growth: RandomNumberGenerator) -> void:
	var ink := Color("#223d3c")
	for i in 10:
		var turn := i * TAU * 0.1 + growth.randf() * 0.23
		var root := p + Vector3(growth.randf_range(-0.53, 0.52), 0, growth.randf_range(-0.21, 0.27))
		var spoke := Vector3(sin(turn), 0, cos(turn))
		for j in 4:
			var leaf: Vector3 = root + spoke * (0.135 * j) + Vector3.UP * (0.14 + [0.0, 0.1, 0.14, 0.045][j])
			var color := ink.lerp(Color("#7b984f"), j * 0.24 + growth.randf() * 0.29)
			_box(leaf, Vector3(0.13 if j == 3 else 0.20, 0.12, 0.24), color, "ArchitectureWallsIvy", turn, Finish.GLOW)


# The salvagers repaired sections of the quarry with scrounged pipe. Mount
# it on the cut masonry, never in the doorway or over the walkable tiles.
func _pipe_run(p: Vector3, length: float, turn: float) -> void:
	var tint := Color("#895338")
	var material := "ArchitectureWallsPipe"
	var basis := Basis(Vector3.UP, turn)
	var coupling := Color("#be8b55")
	# Weathered compression fitting. Reuses the pipe and collar batches.
	var joint := p + basis * Vector3(-length * 0.045, 0, 0)
	_box(joint, Vector3(0.39, 0.29, 0.28), Color("#45655e"), material, turn, Finish.BRONZE)
	for sign_x in [-1.0, 1.0]:
		var ring := joint + basis * Vector3(sign_x * 0.165, 0, 0)
		_box(ring, Vector3(0.067, 0.348, 0.338), coupling, material, turn, Finish.BRONZE)
		_box(ring + Vector3.UP * 0.18, Vector3(0.08, 0.048, 0.088), METAL, material, turn, Finish.IRON)
	_box(p, Vector3(length, 0.21, 0.21), tint, material, turn, Finish.BRONZE)
	_box(p + Vector3.UP * 0.108, Vector3(length, 0.018, 0.092), tint.lightened(0.13), material, turn, Finish.BRONZE)
	for end in [-1.0, 1.0]:
		var elbow := p + basis * Vector3(end * (length * 0.5 - 0.06), -0.033, 0)
		_stone_block(elbow, Vector3(0.35, 0.32, 0.33), tint, 0.062, material, turn, Finish.BRONZE)
		for x in [0.27, 1.27]:
			var tie := elbow - basis * Vector3(end * x, -0.015, 0)
			_box(tie, Vector3(0.14, 0.30, 0.32), coupling, material, turn, Finish.BRONZE)
			_box(tie + Vector3.UP * 0.15, Vector3(0.15, 0.044, 0.09), Color("#513623"), material, turn, Finish.IRON)


func _wall_works(side: int, style: int) -> void:
	for hand in [-1, 1]:
		var p := Vector3(hand * 4.70, 1.859, -6.64)
		if hand != side or style == 0:
			_pipe_run(p, 4.09, 0.0)
			_pipe_run(Vector3(hand * 8.45, 1.859, -3.62), 3.05, PI * 0.5)
		if hand == side or style == 2:
			_pipe_run(Vector3(hand * 4.70, 1.859, 6.70), 4.09, 0.0)
		if hand != side:
			_pipe_run(Vector3(hand * 8.6, 1.859, 3.79), 3.05, PI * 0.5)
	# Timber collars strapped onto the blue stone beside the lamp recesses.
	for sign_x in [-1, 1]:
		for sign_z in [-1, 1]:
			var anchor := Vector3(sign_x * 3.25, 1.80, sign_z * (6.15 if sign_z < 0 else 6.46))
			var length := 2.09 if sign_z < 0 else 1.84
			var group := "ArchitectureWallsTimber"
			_box(anchor, Vector3(0.46, 0.21, length), DARK_OAK.lightened(0.07), group, 0.0, Finish.WOOD)
			for end in [-1, 1]:
				var strap := anchor + Vector3(0, 0.034, (length * 0.5 - 0.22) * end)
				_box(strap, Vector3(0.53, 0.21, 0.17), METAL, group, 0, Finish.IRON)
				_box(strap + Vector3.UP * 0.11, Vector3(0.09, 0.037, 0.09), BRASS, group, 0, Finish.BRONZE)
			if sign_z < 0:
				var jamb := Vector3(anchor.x, 0.91, -5.12)
				_box(jamb, Vector3(0.43, 1.77, 0.21), OAK.darkened(0.22), group, 0, Finish.WOOD)
				for y in [-0.62, 0.58]:
					_box(jamb + Vector3.UP * y, Vector3(0.47, 0.16, 0.29), METAL, group, 0, Finish.IRON)
					_box(jamb + Vector3(0, y, 0.152), Vector3(0.095, 0.089, 0.035), BRASS, group, 0, Finish.BRONZE)


# Ragged tips follow one mineral seam; the slanted blocks remain attached
# to one another even at the far end of the seam.
func _quarry_gems(p: Vector3, growth: RandomNumberGenerator) -> void:
	var angle := growth.randf_range(-0.22, 0.45)
	var along := Vector3(cos(angle), 0, sin(angle))
	var crystal := Color("#148091").lerp(Color("#509c77"), growth.randf())
	for index in range(-3, 4):
		var root := p + along * index * 0.243
		root.z += growth.randf_range(-0.35, 0.28)
		var height := (1.09 - absf(index) * 0.18) * growth.randf_range(0.69, 1.21)
		var turn := growth.randf_range(-0.42, 0.68)
		var width := 0.184 + height * 0.124
		var step := along * index * 0.029
		for piece in 3:
			var core := root + Vector3.UP * height * (0.135 + piece * 0.305) + step * piece
			_box(core, Vector3(width, height * 0.34, width), crystal.darkened(0.52 - piece * 0.19), "ArchitectureWallsDrift", turn, Finish.GLOW)
		var tip := root + step * 2.37 + Vector3.UP * height * 0.95
		_box(tip, Vector3(width * 0.69, 0.13, width * 0.64), crystal.lightened(0.23), "ArchitectureWallsDrift", turn, Finish.GLOW)
		_box(tip + Vector3.UP * 0.097, Vector3(width * 0.31, 0.09, width * 0.33), crystal.lightened(0.54), "ArchitectureWallsDrift", turn, Finish.GLOW)


func _frame_dressing() -> void:
	for side in [-1.0, 1.0]:
		for p: Vector3 in [Vector3(side * 2.22, 0.38, -4.95), Vector3(side * 7.02, 0.31, 1.90), Vector3(side * 7.02, 0.31, -1.90), Vector3(side * 2.22, 0.31, 5.21)]:
			_sconce(p)
		for corner in [-1.0, 1.0]:
			for index in 12:
				var offset := rng.randf_range(0.16, 1.1)
				var p := Vector3(side * (8.0 - offset), 0.09, corner * rng.randf_range(5.05, 5.88))
				var cube := rng.randf_range(0.06, 0.24)
				_box(p + Vector3.UP * cube * 0.2, Vector3(cube, cube * 0.55, cube * 1.4), _shade(STONE, 0.23), "", rng.randf_range(-0.3, 0.3))

# A flush transfer table inset into the arrival floor below foot height.
func _landing_table() -> void:
	var bed := Color("#373f45")
	var stripe := Color("#ba9059")
	var timber := Color("#806149")
	var steel := Color("#899197")
	var id := "Turntable"
	for i in range(-8, 9):
		var half := sqrt(4.16 - pow(i * 0.23, 2.0))
		_box(Vector3(0, 0.069, i * 0.23), Vector3(2.0 * half, 0.019, 0.234), bed, id)
		_box(Vector3(0, 0.082, i * 0.23), Vector3(2.0 * half - 0.10, 0.015, 0.205), _shade(timber, 0.12), id, 0, Finish.WOOD)
	for index in 32:
		var angle := TAU * index / 32.0
		var radial := Vector3(sin(angle), 0, cos(angle))
		_box(radial * 2.12 + Vector3.UP * 0.082, Vector3(0.44, 0.037, 0.31), bed, id, angle, Finish.IRON)
		_box(radial * 2.16 + Vector3.UP * 0.10, Vector3(0.43, 0.027, 0.16), stripe if index % 4 == 0 else steel, id, angle, Finish.BRONZE)
		if index % 2 == 0:
			_box(radial * 2.35 + Vector3.UP * 0.075, Vector3(0.25, 0.024, 0.27), bed, id, angle, Finish.IRON)
			_box(radial * 2.36 + Vector3.UP * 0.094, Vector3(0.12, 0.022, 0.12), stripe, id, angle, Finish.BRONZE)
	for sign_z in [-1.0, 1.0]:
		for tie in 5:
			var plank := Vector3(0, 0.076, sign_z * (2.78 + tie * 0.56))
			_box(plank, Vector3(2.3, 0.027, 0.18), _shade(timber, 0.16), id, rng.randf_range(-0.027, 0.027), Finish.WOOD)
			for side in [-1.0, 1.0]:
				_box(plank + Vector3(side * 0.94, 0.024, 0), Vector3(0.10, 0.021, 0.10), stripe, id, 0, Finish.BRONZE)
		for side in [-1.0, 1.0]:
			_landing_rail(Vector3(side * 0.72, 0.097, sign_z * 3.86), 3.36, bed, steel)
		_landing_rail(Vector3(0.72 * sign_z, 0.099, 0), 3.70, bed, steel)
	_box(Vector3(0, 0.10, 0), Vector3(0.87, 0.025, 0.87), bed, id, PI / 4.0, Finish.IRON)
	_box(Vector3(0, 0.12, 0), Vector3(0.68, 0.023, 0.68), stripe, id, PI / 4.0, Finish.BRONZE)
	_box(Vector3(0, 0.134, 0), Vector3(0.34, 0.018, 0.34), bed, id, PI / 4.0, Finish.IRON)


func _landing_rail(p: Vector3, length: float, bed: Color, steel: Color) -> void:
	_box(p, Vector3(0.18, 0.025, length), bed, "Turntable", 0, Finish.IRON)
	_box(p + Vector3.UP * 0.021, Vector3(0.084, 0.024, length - 0.02), steel, "Turntable", 0, Finish.IRON)


func _corner_stones() -> void:
	for quadrant in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var p := Vector3(quadrant.x * 4.5, 0.084, quadrant.y * 3.78)
		for row in 3:
			for col in 3:
				_box(p + Vector3(col * 0.17, 0, row * 0.17), Vector3(0.14, 0.021, 0.14), BRICK.darkened(0.31 if (row + col) % 2 == 0 else 0.16))


func _floor_seal(local: Vector2, tint: Color, width: float) -> void:
	var p := _point(local, 0.083)
	var dark := tint.lerp(MORTAR, 0.62)
	for i in range(-4, 5):
		var w := width * 0.5 - absf(i) * width * 0.048
		for step in [-1.0, 1.0]:
			var edge := p + Vector3(step * w, 0, i * width * 0.102)
			_box(edge, Vector3(width * 0.058, 0.029, width * 0.092), dark)
			if i in [-4, 0, 4]:
				_box(edge + Vector3.UP * 0.017, Vector3(0.14, 0.018, 0.19), tint)
	for step in [-1.0, 1.0]:
		_box(p + Vector3(0, 0, step * width * 0.48), Vector3(width * 0.49, 0.028, 0.082), dark)


func _perimeter_prop(rect: Rect2, id: String, index: int) -> void:
	var p := _point(rect.get_center())
	var size := rect.size * Vector2(X_SPAN, Z_SPAN)
	if index == 2:
		# Low repair bench: stacked timber offcuts, a copper lamp and a small tool.
		for rail in [-0.32, 0.32]:
			_box(p + Vector3(rail * size.x, 0.19, 0), Vector3(0.16, 0.38, size.y * 0.74), DARK_OAK, id, 0.0, Finish.WOOD)
		_box(p + Vector3.UP * 0.42, Vector3(size.x, 0.13, size.y), OAK, id, 0.0, Finish.WOOD)
		for board in 2:
			_box(p + Vector3(-0.28, 0.52 + board * 0.07, -0.03), Vector3(0.70, 0.07, 0.20), OAK.lightened(0.12), id, 0.09 * board, Finish.WOOD)
		var wick := p + Vector3(0.42, 0.56, 0.02)
		_stone_block(wick, Vector3(0.34, 0.15, 0.30), BRASS, 0.04, id, 0.0, Finish.BRONZE)
		_box(wick + Vector3.UP * 0.20, Vector3(0.14, 0.28, 0.15), AMBER, id, 0.0, Finish.GLOW)
	elif index % 2 == 0:
		_box(p + Vector3.UP * 0.33, Vector3(size.x * 0.97, 0.66, size.y * 0.96), DARK_OAK, id, 0.0, Finish.WOOD)
		for i in 5:
			var x := (i - 2) * size.x * 0.18
			_box(p + Vector3(x, 0.69, 0), Vector3(size.x * 0.17, 0.075, size.y * 0.93), _shade(OAK, 0.12), id, 0.0, Finish.WOOD)
		for rail in [-0.37, 0.37]:
			_box(p + Vector3(rail * size.x, 0.37, 0), Vector3(0.085, 0.74, size.y), METAL, id, 0.0, Finish.IRON)
			_box(p + Vector3(rail * size.x, 0.754, 0), Vector3(0.074, 0.018, 0.074), BRASS.darkened(0.16), id, 0.0, Finish.BRONZE)
		_box(p + Vector3(0.0, 0.44, size.y * 0.5), Vector3(0.19, 0.11, 0.074), BRASS, id, 0.0, Finish.BRONZE)
	else:
		var r := minf(size.x, size.y) * 0.40
		for plank in 8:
			var angle := TAU * plank / 8.0
			_box(p + Vector3(cos(angle) * r, 0.41, sin(angle) * r), Vector3(r * 0.79, 0.80, 0.09), _shade(OAK, 0.17), id, PI * 0.5 - angle, Finish.WOOD)
		for band in [0.15, 0.63]:
			_stone_block(p + Vector3.UP * band, Vector3(r * 2.35, 0.092, r * 2.35), METAL, 0.034, id, 0.0, Finish.IRON)
		_stone_block(p + Vector3.UP * 0.84, Vector3(r * 2.06, 0.09, r * 2.06), OAK, 0.036, id, 0.0, Finish.WOOD)
		_box(p + Vector3(0.0, 0.895, 0.08), Vector3(0.10, 0.021, 0.10), BRASS.darkened(0.19), id, 0.0, Finish.BRONZE)

func _altar(rect: Rect2, id: String) -> void:
	var size := rect.size * Vector2(X_SPAN, Z_SPAN)
	var p := _point(rect.get_center(), 0.0)
	var slate := stone.lerp(BRICK, 0.54)
	_stone_block(p + Vector3.UP * 0.196, Vector3(size.x - 0.04, 0.27, size.y - 0.04), slate.darkened(0.20), 0.12, id)
	_box(p + Vector3.UP * 0.41, Vector3(size.x * 0.94, 0.20, size.y * 0.91), slate, id)
	_stone_block(p + Vector3.UP * 0.64, Vector3(size.x * 0.86, 0.30, size.y * 0.81), slate.darkened(0.20), 0.11, id)
	for side in [-1.0, 1.0]:
		for panel in range(-2, 3):
			var tile := p + Vector3(panel * size.x * 0.145, 0.80, side * size.y * 0.265)
			_box(tile, Vector3(size.x * 0.138, 0.079, size.y * 0.17), _shade(slate, 0.13), id)
		var rail := p + Vector3(0, 0.83, side * size.y * 0.361)
		_box(rail, Vector3(size.x * 0.77, 0.13, 0.15), METAL, id, 0.0, Finish.IRON)
		for mark in range(-3, 4):
			var dim := 0.17 if mark == 0 else 0.088
			_box(rail + Vector3(mark * size.x * 0.094, 0.075, 0), Vector3(dim, 0.041, 0.10), BRASS.darkened(0.12), id, 0.0, Finish.BRONZE)
		_box(p + Vector3(side * size.x * 0.39, 0.83, 0), Vector3(0.16, 0.13, size.y * 0.61), METAL, id, 0.0, Finish.IRON)

	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var corner := p + Vector3(x * size.x * 0.338, 0.69, z * size.y * 0.303)
			_box(corner, Vector3(0.48, 0.64, 0.46), slate, id)
			_box(corner + Vector3.UP * 0.22, Vector3(0.54, 0.14, 0.54), METAL, id, 0.0, Finish.IRON)
			_stone_block(corner + Vector3.UP * 0.36, Vector3(0.61, 0.18, 0.63), slate.lightened(0.25), 0.073, id)
			_box(corner + Vector3.UP * 0.465, Vector3(0.18, 0.027, 0.18), BRASS.darkened(0.06), id, PI * 0.25, Finish.BRONZE)

	_stone_block(p + Vector3.UP * 0.93, Vector3(1.82, 0.28, 1.82), slate.lightened(0.17), 0.12, id, PI * 0.25)
	_box(p + Vector3.UP * 1.11, Vector3(1.55, 0.165, 1.55), METAL.darkened(0.17), id, PI * 0.25, Finish.IRON)
	_stone_block(p + Vector3.UP * 1.235, Vector3(1.41, 0.115, 1.41), BRASS.darkened(0.18), 0.040, id, PI * 0.25, Finish.BRONZE)
	_box(p + Vector3.UP * 1.325, Vector3(1.14, 0.13, 1.14), METAL.lightened(0.10), id, PI * 0.25, Finish.IRON)
	for direction in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		_box(p + Vector3.UP * 1.41 + direction * 0.45, Vector3(0.20, 0.13, 0.20), BRASS, id, PI * 0.25, Finish.BRONZE)
	_stone_block(p + Vector3.UP * 1.52, Vector3(0.57, 0.27, 0.57), DARK_OAK, 0.095, id, PI * 0.25, Finish.IRON)
	_stone_block(p + Vector3.UP * 1.65, Vector3(0.64, 0.10, 0.64), BRASS, 0.044, id, PI * 0.25, Finish.BRONZE)
	_stone_block(p + Vector3.UP * 1.77, Vector3(0.49, 0.22, 0.49), RED, 0.08, id, PI * 0.25, Finish.GLOW)
	_stone_block(p + Vector3.UP * 1.908, Vector3(0.32, 0.10, 0.32), Color("#ffad52"), 0.043, id, PI * 0.25, Finish.GLOW)
	_box(p + Vector3.UP * 1.967, Vector3(0.135, 0.025, 0.135), Color("#ffedb8"), id, PI * 0.25, Finish.GLOW)
	# The same company ratchet as the gate. Parts are merged into the
	# original prop batch, with no extra SceneTree nodes or collision.
	_bonded_dial(p, size, id)


func _bonded_dial(p: Vector3, size: Vector2, id: String) -> void:
	if size.x < 3.45 or size.y < 2.0:
		return
	var width := minf(1.0,size.x/5.0)
	var iron := METAL.darkened(.28)
	var edge := BRASS.lightened(.14)
	var enamel := Color("#477c70")
	for fl in [-1.,1.]:
		var side := float(fl)
		# Recess the number plates on the two wings of the raised table.
		var center := p+Vector3(side*size.x*.285,.855,.0)
		_box(center,Vector3(.74*width,.143,.96),iron,id,0.,Finish.IRON)
		_box(center+Vector3.UP*.075,Vector3(.64*width,.034,.872),enamel.darkened(.43),id,0.,Finish.BRONZE)
		_box(center+Vector3.UP*.102,Vector3(.39*width,.026,.39*width),BRASS.darkened(.16),id,PI*.25,Finish.BRONZE)
		_box(center+Vector3.UP*.119,Vector3(.215*width,.019,.215*width),iron,id,PI*.25,Finish.IRON)
		for end in [-1.,1.]:
			var bar := center + Vector3(0,.11,.379*float(end))
			_box(bar, Vector3(.55*width,.07,.08),edge,id,0.,Finish.BRONZE)
			var elbow := p + Vector3(side*size.x*.203,.866,float(end)*size.y*.186)
			_box(elbow,Vector3(.42*width,.065,.078),BRASS.darkened(.19),id,-PI*.25*side*float(end),Finish.BRONZE)
	# The old red signal stays at the top and remains the only emissive part.
	# A dark ring of articulated teeth catches the lanterns when viewed from above.
	for i in 8:
		var yaw := PI*.25*i
		var radial := Vector3(sin(yaw),0,cos(yaw))
		var cog := p+Vector3.UP*1.362+radial*.668
		_box(cog,Vector3(.218,.137,.215),iron,id,yaw,Finish.IRON)
		_box(cog+Vector3.UP*.080,Vector3(.175,.033,.13),BRASS if i%2==0 else BRASS.darkened(.29),id,yaw,Finish.BRONZE)
	# A low horizontal binding across the stair riser picks up the apron shadow.
	var apron := p+Vector3(0,.58,size.y*.405)
	_box(apron, Vector3(size.x*.59,.169,.065),iron,id,0.,Finish.IRON)
	_box(apron+Vector3(0,.031,.036), Vector3(size.x*.51,.043,.034),BRASS.darkened(.14),id,0.,Finish.BRONZE)


func _station(rect: Rect2, id: String, event: String) -> void:
	if event == "trap":
		_ratchet_workstation(rect, id)
		return
	_rect_fill(rect, 0.22, BRICK, id, 0.04)
	var p := _point(rect.get_center(), 0.86)
	var size := rect.size * Vector2(X_SPAN, Z_SPAN)
	var tint := TEAL if hash(event) % 2 == 0 else BRASS
	_box(p, Vector3(size.x * 0.87, 1.28, size.y * 0.84), DARK_OAK, id, 0.0, Finish.WOOD)
	_stone_block(p + Vector3.UP * 0.69, Vector3(size.x * 0.94, 0.17, size.y * 0.94), OAK.lightened(0.11), 0.062, id, 0.0, Finish.WOOD)
	for step in [-1, 0, 1]:
		var off := Vector3(size.x * 0.25 * step, 0.0, size.y * 0.43)
		_box(p + off, Vector3(size.x * 0.19, 0.83, 0.10), OAK, id, 0.0, Finish.WOOD)
		_box(p + off + Vector3(0, 0.053, 0.060), Vector3(0.27, 0.17, 0.060), METAL, id, 0.0, Finish.IRON)
		_box(p + off + Vector3(0, 0.06, 0.10), Vector3(0.15, 0.078, 0.033), BRASS, id, 0.0, Finish.BRONZE)
		var station := p + Vector3(size.x * 0.25 * step, 0.91, 0.06)
		_stone_block(station, Vector3(0.48, 0.27 + 0.10 * absi(step), 0.40), METAL, 0.052, id, 0.0, Finish.IRON)
		_box(station + Vector3.UP * (0.15 + absi(step) * 0.05), Vector3(0.28, 0.045, 0.26), tint.darkened(0.12), id, 0.0, Finish.GLOW)
		for corner in [-0.17, 0.17]:
			_box(station + Vector3(corner, 0.15 + absi(step) * 0.05, 0.10), Vector3(0.055, 0.033, 0.055), BRASS, id, 0.0, Finish.BRONZE)

func _ratchet_workstation(rect: Rect2, id: String) -> void:
	var p := _point(rect.get_center())
	var span := rect.size * Vector2(X_SPAN, Z_SPAN)
	var iron := Color("#596669")
	var iron_shadow := Color("#323d3e")
	var ochre := Color("#c49242")
	var rust := Color("#ae5131")
	for side: float in [-1.0, 1.0]:
		var foot := p + Vector3(side * span.x * 0.36, 0, 0)
		_stone_block(foot + Vector3.UP * 0.09, Vector3(0.64, 0.18, span.y * 0.92), BRICK, 0.035, id)
		_box(foot + Vector3.UP * 0.42, Vector3(0.42, 0.48, span.y * 0.68), DARK_OAK, id, 0.0, Finish.WOOD)
	_box(p + Vector3.UP * 0.45, Vector3(span.x * 0.70, 0.17, 0.18), OAK, id, 0.0, Finish.WOOD)
	_stone_block(p + Vector3.UP * 0.77, Vector3(span.x * 0.94, 0.22, span.y * 0.95), OAK, 0.04, id, 0.0, Finish.WOOD)

	# Looking from the front, daylight is visible between rim, spokes and axle.
	var pitch := 0.119
	var axle := p + Vector3(-span.x * 0.20, 1.74, -0.03)
	_box(axle + Vector3(0, -0.36, -0.21), Vector3(0.49, 1.00, 0.25), iron_shadow, id, 0.0, Finish.IRON)
	var profile := PackedStringArray([
		".....###.....", "..##.###.##..", ".###########.", ".###..#..###.",
		"..#.#.#.#.#..", "###..###..###", "#############", "###..###..###",
		"..#.#.#.#.#..", ".###..#..###.", ".###########.", "..##.###.##..", ".....###....."
	])
	for row in profile.size():
		var line := profile[row]
		var first := -1
		for col in line.length() + 1:
			if col < line.length() and line[col] == "#":
				if first < 0:
					first = col
			elif first >= 0:
				var center_x := (0.5 * (first + col - 1) - 6.0) * pitch
				var part := axle + Vector3(center_x, (6 - row) * pitch, 0)
				_box(part, Vector3((col - first) * pitch, pitch, 0.20), iron, id, 0.0, Finish.IRON)
				first = -1
	_box(axle + Vector3(0, 0, 0.145), Vector3(0.32, 0.32, 0.09), ochre, id, 0.0, Finish.BRONZE)
	_box(axle + Vector3(0.28, 0, 0.22), Vector3(0.68, 0.14, 0.07), iron_shadow, id, 0.0, Finish.IRON)
	_box(axle + Vector3(0.57, 0, 0.31), Vector3(0.15, 0.17, 0.12), rust, id, 0.0, Finish.WOOD)

	var rack := p + Vector3(span.x * 0.10, 0.935, 0.0)
	_box(rack, Vector3(span.x * 0.66, 0.11, 0.26), iron_shadow, id, 0.0, Finish.IRON)
	for tooth in 9:
		_box(rack + Vector3((tooth - 4) * span.x * 0.065, 0.105, 0), Vector3(0.13, 0.10, 0.24), iron, id, 0.0, Finish.IRON)
	var latch := p + Vector3(span.x * 0.30, 0.88, -0.04)
	_stone_block(latch + Vector3.UP * 0.19, Vector3(0.48, 0.38, 0.52), rust, 0.04, id, 0.0, Finish.IRON)
	_box(latch + Vector3(-0.25, 0.34, 0.04), Vector3(0.39, 0.15, 0.18), ochre, id, 0.0, Finish.BRONZE)
	_box(latch + Vector3(0.06, 0.406, 0), Vector3(0.105, 0.052, 0.105), TEAL, id, 0.0, Finish.GLOW)


func _chest(rect: Rect2) -> void:
	var p := _point(rect.get_center())
	var size := rect.size * Vector2(X_SPAN, Z_SPAN)
	var chestnut := Color("#814235")
	var iron := Color("#303b3c")
	var brass := Color("#d5a15b")
	var rim_wood := chestnut.lerp(DARK_OAK, 0.16)
	var lining := chestnut.lerp(DARK_OAK, 0.45)
	var lip := 0.12
	_box(p + Vector3.UP * 0.08, Vector3(size.x, 0.16, size.y), rim_wood, "chest", 0.0, Finish.WOOD)
	_box(p + Vector3.UP * 0.17, Vector3(size.x - 2.0 * lip, 0.04, size.y - 2.0 * lip), lining, "chest", 0.0, Finish.WOOD)
	for course in 3:
		var y := 0.244 + course * 0.168
		var tone := chestnut.lerp(DARK_OAK, 0.22 if course == 0 else 0.08 * course)
		for side in [-1.0, 1.0]:
			_box(p + Vector3(0, y, side * (size.y - lip) * 0.5), Vector3(size.x, 0.165, lip), tone, "chest", 0.0, Finish.WOOD)
			_box(p + Vector3(side * (size.x - lip) * 0.5, y, 0), Vector3(lip, 0.165, size.y - 2.0 * lip), tone, "chest", 0.0, Finish.WOOD)
	for side in [-1.0, 1.0]:
		_box(p + Vector3(0, 0.689, side * (size.y - lip) * 0.5), Vector3(size.x, 0.05, lip), rim_wood, "chest", 0.0, Finish.WOOD)
		_box(p + Vector3(side * (size.x - lip) * 0.5, 0.689, 0), Vector3(lip, 0.05, size.y - 2.0 * lip), rim_wood, "chest", 0.0, Finish.WOOD)
		for end in [-1.0, 1.0]:
			var band := p + Vector3(side * size.x * 0.32, 0.41, end * size.y * 0.5)
			_box(band, Vector3(0.20, 0.61, 0.055), iron, "chest", 0.0, Finish.IRON)
			_box(band + Vector3(0, -0.15, end * 0.03), Vector3(0.070, 0.070, 0.025), BRASS, "chest", 0.0, Finish.BRONZE)

	# The stepped lock plate sits on the front boards. The larger lozenge is
	# fixed to the lid so its silhouette stays readable at the game camera.
	var lock := p + Vector3(0, 0.47, size.y * 0.5 + 0.03)
	_box(lock, Vector3(0.37, 0.18, 0.065), brass, "chest", 0.0, Finish.BRONZE)
	for edge in [-1.0, 1.0]:
		_box(lock + Vector3.UP * edge * 0.13, Vector3(0.20, 0.08, 0.065), brass, "chest", 0.0, Finish.BRONZE)
	_box(lock + Vector3(0, 0, 0.042), Vector3(0.073, 0.105, 0.027), iron, "chest", 0.0, Finish.IRON)

	_box(p + Vector3.UP * 0.788, Vector3(size.x, 0.15, size.y), chestnut, "chest_lid", 0.0, Finish.WOOD)
	for row in range(-2, 3):
		var crown := 0.21 - 0.065 * absi(row)
		var z := size.y * 0.2 * row
		var top := 0.863 + crown
		_box(p + Vector3(0, top - crown * 0.5, z), Vector3(size.x * 0.994, crown, size.y * 0.199), chestnut.lightened(0.028 * (2 - absi(row))), "chest_lid", 0.0, Finish.WOOD)
		for side in [-1.0, 1.0]:
			var cap := p + Vector3(side * size.x * 0.32, top + 0.025, z)
			_box(cap, Vector3(0.205, 0.055, size.y * 0.20), iron, "chest_lid", 0.0, Finish.IRON)
			if absi(row) == 2:
				_box(cap + Vector3.UP * 0.043, Vector3(0.076, 0.034, 0.076), BRASS, "chest_lid", 0.0, Finish.BRONZE)
	var seal := p + Vector3.UP * 1.096
	_box(seal, Vector3(0.55, 0.062, 0.55), iron, "chest_lid", PI * 0.25, Finish.IRON)
	_box(seal + Vector3.UP * 0.043, Vector3(0.405, 0.047, 0.405), brass, "chest_lid", PI * 0.25, Finish.BRONZE)
	_box(seal + Vector3.UP * 0.075, Vector3(0.19, 0.034, 0.19), iron, "chest_lid", PI * 0.25, Finish.IRON)

func _mine(local: Vector2) -> void:
	var p := _point(local, 0.13)
	var frame := Color("#966637")
	var inset := Color("#28363e")
	_stone_block(p, Vector3(2.36, 0.19, 2.08), frame, 0.075, "", 0.0, Finish.BRONZE)
	_stone_block(p + Vector3.UP * 0.13, Vector3(2.12, 0.12, 1.84), inset, 0.048)
	# One revealed board square, with an inlaid mine glyph readable from above.
	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			_box(p + Vector3(side * 0.92, 0.215, end * 0.75), Vector3(0.24, 0.055, 0.14), BRASS, "", 0.0, Finish.BRONZE)
	var amber := Color("#f6b24d")
	for row in 3:
		var width := 0.54 if row != 1 else 0.85
		_box(p + Vector3(0, 0.226, (row - 1) * 0.25), Vector3(width, 0.055, 0.25), amber, "", 0.0, Finish.BRONZE)
	_box(p + Vector3(-0.13, 0.264, -0.12), Vector3(0.13, 0.03, 0.12), Color("#ffe0ae"), "", 0.0, Finish.GLOW)
	_box(p + Vector3(0, 0.225, -0.53), Vector3(0.15, 0.06, 0.22), amber, "", 0.0, Finish.BRONZE)
	# A raised copper lid covers the glyph until the existing triggered state reveals it.
	_stone_block(p + Vector3.UP * 0.32, Vector3(1.48, 0.15, 1.27), Color("#895938"), 0.06, "mine_cover", 0.0, Finish.BRONZE)
	_box(p + Vector3.UP * 0.42, Vector3(0.33, 0.052, 0.33), AMBER, "mine_signal", PI * 0.25, Finish.GLOW)

func _exit(local: Vector2) -> void:
	var p := _point(local)
	for i in 3:
		_stone_block(p + Vector3.UP * (0.07 + i * 0.112), Vector3(2.70 - i * 0.48, 0.14, 2.25 - i * 0.39), BRICK.lightened(i * 0.065), 0.047)
	for x in [-0.98, 0.98]:
		var post := p + Vector3(x, 0.75, -0.29)
		_box(post + Vector3.DOWN * 0.53, Vector3(0.43, 0.31, 0.52), METAL.darkened(0.18), "", 0.0, Finish.IRON)
		_box(post, Vector3(0.28, 1.42, 0.34), METAL, "", 0.0, Finish.IRON)
		_stone_block(post + Vector3.UP * 0.69, Vector3(0.44, 0.22, 0.47), BRASS.darkened(0.10), 0.055, "", 0.0, Finish.BRONZE)
		_box(post + Vector3(0.0, 0.45, 0.20), Vector3(0.11, 0.55, 0.07), TEAL, "Embers")
		for y in [-0.29, 0.02, 0.26]:
			_box(post + Vector3(0, y, 0.18), Vector3(0.23, 0.097, 0.075), METAL.lightened(0.12), "", 0.0, Finish.IRON)
			_box(post + Vector3(0, y, 0.228), Vector3(0.069, 0.068, 0.028), BRASS, "", 0.0, Finish.BRONZE)
	_stone_block(p + Vector3(0.0, 1.46, -0.29), Vector3(2.04, 0.21, 0.37), METAL, 0.059, "", 0.0, Finish.IRON)
	_box(p + Vector3(0.0, 1.57, -0.29), Vector3(1.21, 0.032, 0.10), BRASS.darkened(0.09), "", 0.0, Finish.BRONZE)
	_box(p + Vector3(0.0, 0.371, 0.1), Vector3(0.75, 0.088, 0.59), METAL, "", 0.0, Finish.IRON)
	_box(p + Vector3(0.0, 0.425, 0.1), Vector3(0.41, 0.025, 0.35), TEAL, "Embers")
	_floor_seal(local, TEAL, 3.85)

func _shade(color: Color, amount: float) -> Color:
	var delta := rng.randf_range(-amount, amount)
	return color.lightened(delta) if delta > 0 else color.darkened(-delta)


func _surface(group: String) -> SurfaceTool:
	if not groups.has(group):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		groups[group] = surface
		vertex_counts[group] = 0
	return groups[group]


func _tint(color: Color, normal: Vector3) -> Color:
	var shade := 0.12 * maxf(0.0, normal.y) - 0.16 * maxf(0.0, -normal.y)
	shade += 0.035 * normal.x - 0.055 * normal.z
	return color.lightened(shade) if shade >= 0.0 else color.darkened(-shade)


func _box(center: Vector3, size: Vector3, color: Color, group := "", yaw := 0.0, finish := Finish.STONE) -> void:
	if group.is_empty():
		group = default_group
	var surface := _surface(group)
	var start: int = vertex_counts[group]
	var vertices: PackedVector3Array = boxes[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = boxes[Mesh.ARRAY_NORMAL]
	var basis := Basis(Vector3.UP, yaw)
	for vertex in vertices.size():
		var normal := basis * normals[vertex]
		surface.set_color(_tint(color, normal))
		surface.set_normal(normal)
		surface.set_uv(Vector2(finish, 0.0))
		surface.add_vertex(center + basis * (vertices[vertex] * size))
	for vertex: int in boxes[Mesh.ARRAY_INDEX]:
		surface.add_index(start + vertex)
	vertex_counts[group] = start + vertices.size()


func _stone_ring(half_width: float, half_depth: float, clip: float, y: float) -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(-half_width + clip, y, -half_depth), Vector3(half_width - clip, y, -half_depth),
		Vector3(half_width, y, -half_depth + clip), Vector3(half_width, y, half_depth - clip),
		Vector3(half_width - clip, y, half_depth), Vector3(-half_width + clip, y, half_depth),
		Vector3(-half_width, y, half_depth - clip), Vector3(-half_width, y, -half_depth + clip),
	])


func _stone_block(center: Vector3, size: Vector3, color: Color, bevel: float, group := "", yaw := 0.0, finish := Finish.STONE) -> void:
	var half := size * 0.5
	var cut := minf(bevel, minf(half.x, minf(half.z, half.y)) * 0.82)
	var foot := _stone_ring(half.x, half.z, cut, -half.y)
	var shoulder := _stone_ring(half.x, half.z, cut, half.y - cut)
	var top := _stone_ring(half.x - cut * 0.68, half.z - cut * 0.68, cut * 0.70, half.y)
	var basis := Basis(Vector3.UP, yaw)
	_face(group, center, basis, top, Vector3.UP, color, finish)
	foot.reverse()
	_face(group, center, basis, foot, Vector3.DOWN, color, finish)
	foot.reverse()
	for index in 8:
		var next := (index + 1) % 8
		var edge := shoulder[next] - shoulder[index]
		var side := Vector3(edge.z, 0, -edge.x).normalized()
		_face(group, center, basis, PackedVector3Array([foot[index], foot[next], shoulder[next], shoulder[index]]), side, color, finish)
		var bevel_normal := (side + Vector3.UP * 0.72).normalized()
		_face(group, center, basis, PackedVector3Array([shoulder[index], shoulder[next], top[next], top[index]]), bevel_normal, color.lightened(0.08), finish)


func _face(group: String, center: Vector3, basis: Basis, points: PackedVector3Array, normal: Vector3, color: Color, finish: Finish) -> void:
	if group.is_empty():
		group = default_group
	var surface := _surface(group)
	var start: int = vertex_counts[group]
	var world_normal := basis * normal
	var tinted := _tint(color, world_normal)
	for point in points:
		surface.set_color(tinted)
		surface.set_normal(world_normal)
		surface.set_uv(Vector2(finish, 0.0))
		surface.add_vertex(center + basis * point)
	var clockwise := (points[1] - points[0]).cross(points[2] - points[0]).dot(normal) < 0.0
	for i in range(1, points.size() - 1):
		surface.add_index(start)
		surface.add_index(start + (i if clockwise else i + 1))
		surface.add_index(start + (i + 1 if clockwise else i))
	vertex_counts[group] = start + points.size()

func _emissive(group: String) -> bool:
	return group in ["Embers", "mine_signal"] or group.begins_with("Signal_")


func _finish(parent: Node3D) -> void:
	var stone_material := ShaderMaterial.new()
	stone_material.shader = STONE_SHADER
	var ember_material := StandardMaterial3D.new()
	ember_material.vertex_color_use_as_albedo = true
	ember_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for key in groups:
		var surface: SurfaceTool = groups[key]
		surface.set_material(ember_material if _emissive(key) else stone_material)
		var part := MeshInstance3D.new()
		part.name = "Stonework" if String(key).is_empty() else key
		part.mesh = surface.commit()
		if not String(key).is_empty():
			part.set_meta("B_assembly", key)
		parent.add_child(part)
	groups.clear()
	vertex_counts.clear()
