extends Node2D
## Actual GLB-backed presentation, sharing A2's normalized movement coordinates.
## The renderer consumes public snapshots only and never settles event rewards.
const Layout = preload("res://scripts/gameplay/runtime/g41_runtime_layout.gd")
const VoxelArt = preload("res://scripts/presentation/voxel_dungeon/voxel_room_art.gd")
const RoomProjection := preload("res://scripts/gameplay/runtime/g41_world_object_projection.gd")
const Motion := preload("res://scripts/presentation/art24/art24_motion_settings.gd")
const GearFinish := preload("res://scripts/presentation/voxel_a1/voxel_gear_finish.gdshader")
const X_SPAN := 19.3
const Y_SPAN := 14.77
const ELEVATION := 55.0
const FRAME := Rect2(-0.08, -0.28, 1.16, 1.40)
const WALL_LIGHT_LAYER := 4
# A stronger rear/left wash reveals the brick faces; opposite doorways have shorter pools.
const DOOR_LAMP_ENERGY := {"north": 3.9, "west": 3.55, "south": 2.0, "east": 1.85}
const DOOR_LIGHT_POSITIONS := {
	"north": [Vector3(-2.12, 1.5, -4.89), Vector3(2.12, 1.5, -4.89)],
	"east": [Vector3(7.00, 1.4, -1.85), Vector3(7.00, 1.4, 1.85)],
	"south": [Vector3(-2.12, 1.4, 5.20), Vector3(2.12, 1.4, 5.20)],
	"west": [Vector3(-7.00, 1.4, -1.85), Vector3(-7.00, 1.4, 1.85)],
}
enum Lighting { EXPLORATION, SUPPLIES, DANGER, GUIDANCE }

# Each practical has a pale core and a deeper pool of light on the stone.
const PALETTES := {
	Lighting.EXPLORATION: {
		"pool": Color("#ff912f"), "flame": Color("#ffc47b"), "core": Color("#ffedc5"),
		"ambient": Color("#788ba4"), "fill": Color("#a1adba"), "wall": Color("#b9cbd1"), "reach": 4.15,
	},
	Lighting.SUPPLIES: {
		"pool": Color("#ffc264"), "flame": Color("#ffda93"), "core": Color("#fff1d3"),
		"ambient": Color("#898c99"), "fill": Color("#c9beaa"), "wall": Color("#cfbb9c"), "reach": 5.35,
	},
	Lighting.DANGER: {
		"pool": Color("#fa754d"), "flame": Color("#ff9563"), "core": Color("#ffdfb2"),
		"ambient": Color("#78829f"), "fill": Color("#aaa1b1"), "wall": Color("#a4a4b9"), "reach": 4.85,
	},
	Lighting.GUIDANCE: {
		"pool": Color("#83d9c5"), "flame": Color("#a9ead4"), "core": Color("#e2fff0"),
		"ambient": Color("#758fa4"), "fill": Color("#adbfca"), "wall": Color("#adc2cc"), "reach": 5.15,
	},
}

const IMPACT_SECONDS := 0.24
const CHEST_OPEN_SECONDS := 0.28
var entry: Dictionary = {}
var viewport: SubViewport
var front_viewport: SubViewport
var room_world: Node3D
var camera: Camera3D
var front_camera: Camera3D
var back_sprite: Sprite2D
var front_sprite: Sprite2D
var model: Node3D
var gates: Dictionary = {}
var gate_targets: Dictionary = {}
var candle_lights: Array[OmniLight3D] = []
var subject_light: OmniLight3D
var assemblies: Dictionary = {}
var status_lamp: MeshInstance3D
var _ready_model := false
var _last_depth := -1
var sorted_props: Array[Dictionary] = []
var _unpainted_props: Array[SubViewport] = []
var _staged_passes: Array[SubViewport] = []
var _geometry_key := ""
var _lanterns := ShaderMaterial.new()
var _elapsed := 0.0
var _still := false
var _generated_meshes: Dictionary = {}
var prepared_room_faces: Dictionary = {}
var _gate_snapshot_ready := false
var _prop_impacts: Dictionary = {}
var _lid_state := -1 # First snapshot for this room has no preceding transition.
var _lid_progress := 0.0

func configure(next_entry: Dictionary) -> void:
	var next_key := String(next_entry.get("geometry_key", next_entry.get("model_path", "")))
	next_key += "/" + str(next_entry.get("growth_key", ""))
	if not (next_entry.get("breakables", []) as Array).is_empty():
		next_key += "/with_furniture"
	if _ready_model and _geometry_key == next_key and _lighting_group(next_entry) == _lighting_group(entry):
		for pass_view in _staged_passes:
			pass_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		_staged_passes.clear()
		show()
		set_process(true)
		return
	_clear(not next_entry.is_empty())
	entry = next_entry.duplicate(true)
	_geometry_key = next_key
	if entry.is_empty():
		hide()
		return
	_build()

func _clear(keep_targets := false) -> void:
	for row in sorted_props:
		remove_child(row.sprite)
		row.sprite.queue_free()
	sorted_props.clear()
	_unpainted_props.clear()
	_staged_passes.clear()
	if keep_targets and is_instance_valid(viewport) and is_instance_valid(room_world):
		for child in room_world.get_children():
			room_world.remove_child(child)
			child.queue_free()
	else:
		for child in get_children():
			remove_child(child)
			child.queue_free()
		viewport = null
		front_viewport = null
		room_world = null
	candle_lights.clear()
	subject_light = null
	assemblies.clear()
	gates.clear()
	gate_targets.clear()
	_prop_impacts.clear()
	_lid_state = -1
	_lid_progress = 0.0
	_gate_snapshot_ready = false
	status_lamp = null
	_ready_model = false
	_last_depth = -1
	set_process(false)

func deactivate() -> void:
	_clear()
	entry.clear()
	hide()

func _build() -> void:
	if viewport == null:
		viewport = SubViewport.new()
		viewport.name = "ModelViewport"
		viewport.transparent_bg = true
		viewport.world_3d = World3D.new()
		viewport.size = _room_target_size()
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(viewport)
		room_world = Node3D.new()
		viewport.add_child(room_world)
	var environment := WorldEnvironment.new()
	var group := _lighting_group(entry)
	var palette: Dictionary = PALETTES[group]
	var art := VoxelArt.new()
	art.sconce_flame = palette.flame
	art.sconce_core = palette.core
	var settings := Environment.new()
	settings.background_mode = Environment.BG_CLEAR_COLOR
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = palette.ambient
	settings.ambient_light_energy = 0.235 if entry.get("polished", false) else 0.19
	# Forward+ accumulates the baked room fill in linear light. Match the
	# existing compatibility pass without reducing any torch or skill pass.
	if RenderingServer.get_current_rendering_method() == &"forward_plus":
		settings.ambient_light_energy *= 0.56
	settings.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.environment = settings
	room_world.add_child(environment)
	if entry.get("generated", false):
		model = _build_generated(art, group)
	else:
		room_world.add_child(art.build_event_shell(RoomProjection.ROOM_WALL_RECTS, str(entry.get("growth_key", _geometry_key))))
		model = (load(String(entry.model_path)) as PackedScene).instantiate() as Node3D
		_place_authored_furniture()
	room_world.add_child(model)
	if String(entry.get("code", "")) == "B26":
		_replace_offering_altar()
	if String(entry.get("code", "")) == "B41":
		_finish_cage_metal()
		room_world.add_child(VoxelArt.new().build_cage_hardware())
	var props: Array = entry.get("breakables", [])
	if not props.is_empty():
		room_world.add_child(VoxelArt.new().build_breakables(props))
	_ready_model = model != null
	_index_meshes(room_world)
	for prop: Dictionary in props:
		entry.units.append({"id": prop.id, "ground_y": Rect2(prop.rect).end.y})
		_set_assembly_visible(String(prop.id) + "_debris", false)
		_set_assembly_visible(String(prop.id) + "_burst", false)
	if front_viewport == null:
		camera = _camera(viewport, 1)
		front_viewport = SubViewport.new()
		front_viewport.name = "ForegroundViewport"
		front_viewport.size = viewport.size
		front_viewport.transparent_bg = true
		front_viewport.world_3d = viewport.world_3d
		front_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(front_viewport)
		front_camera = _camera(front_viewport, 2)
		back_sprite = _sprite(viewport, -100)
		front_sprite = _sprite(front_viewport, 650)
		var occlusion := ShaderMaterial.new()
		occlusion.shader = preload("res://scripts/presentation/B/B_foreground_color.gdshader")
		occlusion.set_shader_parameter("lit_room", viewport.get_texture())
		front_sprite.material = occlusion
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_lanterns.shader = preload("res://scripts/presentation/voxel_dungeon/lantern_light.gdshader")
	_lanterns.set_shader_parameter("frame", Vector4(FRAME.position.x, FRAME.position.y, FRAME.size.x, FRAME.size.y))
	_lanterns.set_shader_parameter("light_tint", palette.pool)
	_lanterns.set_shader_parameter("offset", float(hash(_geometry_key) % 630) * 0.01)
	_lanterns.set_shader_parameter("beam", 1.0 if group == Lighting.EXPLORATION else 0.42)
	_still = Motion.reduce_motion_enabled()
	_lanterns.set_shader_parameter("atmosphere", 0.0 if _still else 1.0)
	back_sprite.material = _lanterns
	_build_lights(group, palette)
	_build_sorted_props()
	front_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE if sorted_props.is_empty() else SubViewport.UPDATE_DISABLED
	_build_gates()
	status_lamp = _box(room_world, Vector3.ZERO, Vector3(0.12, 0.12, 0.12), Color("86b7a2"))
	var anchor: Vector2 = entry.interaction_pos
	status_lamp.position = local_to_model(anchor) + Vector3(0.0, 0.30, 0.0)
	status_lamp.visible = false
	set_meta("B_code", entry.code)
	set_meta("B_model_path", entry.get("model_path", ""))
	set_process(true)
	show()


func _place_authored_furniture() -> void:
	for unit: Dictionary in entry.units:
		if not unit.has("source_unit"):
			continue
		var source_tag := "__%s_" % unit.source_unit
		for source: MeshInstance3D in model.find_children("*" + source_tag + "*", "MeshInstance3D", true, false):
			var copy := source.duplicate() as MeshInstance3D
			copy.name = String(source.name).replace(source_tag, "__%s_" % unit.id)
			copy.set_meta("B_assembly", unit.id)
			source.get_parent().add_child(copy)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var id := String(mesh.get_meta("B_assembly", ""))
		var belongs_to_unit := false
		for unit: Dictionary in entry.units:
			if id == unit.id or (id.is_empty() and String(mesh.name).contains("__" + String(unit.id) + "_")):
				var offset: Array = unit.get("model_offset", [0.0, 0.0])
				mesh.position += Vector3(offset[0] * X_SPAN, 0.0, offset[1] * Y_SPAN)
				if unit.has("yaw_degrees"):
					var rect: Array = unit.footprint
					var pivot := local_to_model(Vector2(rect[0] + rect[2] * 0.5, rect[1] + rect[3] * 0.5))
					var turn := Basis(Vector3.UP, deg_to_rad(float(unit.yaw_degrees)))
					mesh.transform = Transform3D(turn, pivot - turn * pivot) * mesh.transform
				belongs_to_unit = true
				break
		# The shortcut asset also embeds its original shell.
		if not belongs_to_unit:
			mesh.hide()


func _replace_offering_altar() -> void:
	for old_piece: MeshInstance3D in model.find_children("*__main_station_*", "MeshInstance3D", true, false):
		old_piece.hide()
		old_piece.set_meta("B_assembly", &"former_altar")
	for old_prop: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if String(old_prop.name).contains("__offering_pots_") or String(old_prop.name).contains("__spent_wax_"):
			old_prop.hide()
			old_prop.set_meta("B_assembly", &"former_altar_dressing")
	room_world.add_child(VoxelArt.new().build_offering_altar(Rect2(entry.body_rect), entry.units))


func _finish_cage_metal() -> void:
	var finishes := {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(surface)
			if source == null or source.resource_name not in ["Event_iron", "Event_edge", "Event_copper"]:
				continue
			if not finishes.has(source.resource_name):
				var material := ShaderMaterial.new()
				material.shader = GearFinish
				var tone: Color = {"Event_iron": Color("#4f5e68"), "Event_edge": Color("#617079"), "Event_copper": Color("#aa6942")}[source.resource_name]
				material.set_shader_parameter("base_tone", tone)
				material.set_shader_parameter("base_roughness", 0.55 if source.resource_name == "Event_edge" else 0.67)
				material.set_shader_parameter("metalness", 0.29)
				material.set_shader_parameter("finish", 3)
				finishes[source.resource_name] = material
			mesh.set_surface_override_material(surface, finishes[source.resource_name])


static func prepare_generated_faces(room: Dictionary, boxes: Array) -> Dictionary:
	var palette: Dictionary = PALETTES[_lighting_group(room)]
	var art := VoxelArt.new()
	art.sconce_flame = palette.flame
	art.sconce_core = palette.core
	return art.prepare_room_faces(room, boxes)


func _build_generated(art: VoxelArt, group: Lighting) -> Node3D:
	var key := var_to_str([
		_geometry_key, group, entry.get("room_type"), entry.get("event_type"), entry.get("wall_rects"),
		entry.get("props"), entry.get("object_rect"), entry.get("interaction_pos")
	])
	if not _generated_meshes.has(key):
		var fresh := art.build(entry) if prepared_room_faces.is_empty() else art.mount_room_faces(prepared_room_faces)
		prepared_room_faces.clear()
		var meshes: Array[Dictionary] = []
		for part: MeshInstance3D in fresh.get_children():
			meshes.append({"name": part.name, "mesh": part.mesh, "transform": part.transform, "assembly": part.get_meta("B_assembly", &"")})
		# Re-entering a room gets fresh transforms and depth masks. The static
		# vertex and material resources are identical for the same layout.
		if _generated_meshes.size() >= 12:
			_generated_meshes.erase(_generated_meshes.keys().front())
		_generated_meshes[key] = meshes
		return fresh
	var reused := Node3D.new()
	for record: Dictionary in _generated_meshes[key]:
		var part := MeshInstance3D.new()
		part.name = record.name
		part.mesh = record.mesh
		part.transform = record.transform
		if record.assembly != &"":
			part.set_meta("B_assembly", record.assembly)
		reused.add_child(part)
	return reused

func _camera(parent: SubViewport, mask: int) -> Camera3D:
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.keep_aspect = Camera3D.KEEP_HEIGHT
	var height := Y_SPAN * sin(deg_to_rad(ELEVATION)) * FRAME.size.y
	c.size = height
	# Match projection width to the source room coordinate span before the 2D
	# viewport is fitted to the same room rectangle as actors and hit tests.
	parent.size = _room_target_size()
	var center := local_to_model(FRAME.get_center())
	c.position = center + Vector3(0, sin(deg_to_rad(ELEVATION)), cos(deg_to_rad(ELEVATION))) * 30.0
	parent.add_child(c)
	c.look_at(center, Vector3.UP)
	c.cull_mask = mask
	c.current = true
	return c

func _room_target_size() -> Vector2i:
	var height := Y_SPAN * sin(deg_to_rad(ELEVATION)) * FRAME.size.y
	var aspect := X_SPAN * FRAME.size.x / height
	var extent := Layout.local_size_to_world(FRAME.size)
	var transform_2d := get_screen_transform()
	var required := maxf(transform_2d.x.length() * extent.x / aspect, transform_2d.y.length() * extent.y)
	var pixels := clampi(ceili(required / 32.0) * 32, 256, 820)
	return Vector2i(roundi(pixels * aspect), pixels)


func _sprite(source: SubViewport, depth: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = source.get_texture()
	sprite.centered = false
	sprite.position = Layout.local_to_world(FRAME.position)
	sprite.scale = Layout.local_size_to_world(FRAME.size) / Vector2(source.size)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.z_index = depth
	add_child(sprite)
	return sprite

func _index_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh := node as MeshInstance3D
		var id := String(mesh.get_meta("B_assembly", ""))
		mesh.layers = (1 | WALL_LIGHT_LAYER) if id.begins_with("ArchitectureWalls") else 1
		if id.is_empty():
			for unit: Dictionary in entry.units:
				if String(mesh.name).contains("__" + String(unit.id) + "_"):
					id = String(unit.id)
					break
		if not id.is_empty():
			if not assemblies.has(id):
				assemblies[id] = []
			assemblies[id].append(mesh)
	for child in node.get_children():
		_index_meshes(child)

static func _lighting_group(room: Dictionary) -> Lighting:
	match StringName(room.get("room_type", &"")):
		&"Mine", &"Monster", &"Boss", &"Combat":
			return Lighting.DANGER
		&"Chest":
			return Lighting.SUPPLIES
		&"Exit":
			return Lighting.GUIDANCE
		&"Event":
			var event_id := String(room.get("event_type", room.get("id", ""))).trim_prefix("B_")
			if room.has("numbered_id"):
				event_id = "z1_event_" + String(room.numbered_id)
			match Z2EventRuntime.canonical(event_id):
				"shop", "trader", "savings", "consign", "pawn", "recycle", "expand", "compress", "coil", "clock_in", "seal":
					return Lighting.SUPPLIES
				"mechanism", "cage", "altar", "dice":
					return Lighting.DANGER
				"relief", "first_aid", "information", "recon", "shortcut", "demine":
					return Lighting.GUIDANCE
	return Lighting.EXPLORATION


func _build_lights(group: Lighting, palette: Dictionary) -> void:
	for side: String in DOOR_LIGHT_POSITIONS:
		for point: Vector3 in DOOR_LIGHT_POSITIONS[side]:
			var lamp := OmniLight3D.new()
			lamp.position = point
			lamp.light_color = palette.pool
			lamp.light_energy = DOOR_LAMP_ENERGY[side]
			lamp.omni_range = palette.reach * (1.05 if side in ["north", "west"] else 0.80)
			lamp.omni_attenuation = 1.70
			room_world.add_child(lamp)
			candle_lights.append(lamp)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-54, -132, 0)
	fill.light_color = palette.fill
	fill.shadow_enabled = true
	fill.shadow_opacity = 0.53
	fill.directional_shadow_max_distance = 45.0
	fill.light_energy = 0.27 if entry.get("polished", false) else 0.12
	fill.name = "Fill"
	room_world.add_child(fill)
	var masonry := DirectionalLight3D.new()
	masonry.name = "MasonryFill"
	masonry.rotation_degrees = Vector3(-49.0, -37.0, 0.0)
	masonry.light_color = palette.wall
	masonry.light_energy = 0.24
	masonry.light_cull_mask = WALL_LIGHT_LAYER
	room_world.add_child(masonry)
	if entry.get("props", []).size() > 2 and entry.get("generated", false) and entry.get("room_type") in [&"Normal", &"Spawn", &"Chest"]:
		var bench: Rect2 = entry.props[2]
		var lamp := OmniLight3D.new()
		lamp.position = local_to_model(bench.get_center()) + Vector3(0.42, 1.25, 0.02)
		lamp.light_color = Color("#ffbd75")
		lamp.light_energy = 0.72
		lamp.omni_range = 5.2
		room_world.add_child(lamp)
	var work := OmniLight3D.new()
	work.name = "RoomSubjectLight"
	var center := local_to_model(Vector2(0.5, 0.5))
	work.position = center + Vector3(-0.7, 4.0, 0.6)
	work.light_color = Color("#ecdac2")
	work.light_energy = 1.10
	work.omni_range = 7.0
	match group:
		Lighting.SUPPLIES:
			work.position = center + Vector3(-0.6, 2.95, 1.05)
			work.light_color = Color("#ffbd72")
			work.light_energy = 1.82
			work.omni_range = 7.4
		Lighting.DANGER:
			work.position = center + Vector3(-1.05, 2.7, 1.0)
			work.light_color = Color("#ff8964")
			work.light_energy = 1.75
			work.omni_range = 7.6
			if entry.room_type == &"Mine":
				work.position = local_to_model(entry.interaction_pos) + Vector3(-0.65, 2.05, 0.65)
				work.omni_range = 4.6
		Lighting.GUIDANCE:
			work.position = center + Vector3(0.45, 3.3, 0.80)
			work.light_color = Color("#cae4d0")
			work.light_energy = 1.82
			work.omni_range = 8.0
			if entry.room_type == &"Exit":
				work.position = local_to_model(entry.interaction_pos) + Vector3(0, 2.7, 1.35)
				work.omni_range = 5.6
		Lighting.EXPLORATION:
			if entry.get("room_type") == &"Shell":
				# Match the anonymous masonry baked for unexplored neighbours.
				work.position = center + Vector3(0, 4.5, -0.8)
				work.light_color = Color(1.0, 0.76, 0.44)
				work.light_energy = 0.70
	work.shadow_enabled = false
	room_world.add_child(work)
	subject_light = work

func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	obj.mesh = shape
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	obj.material_override = material
	obj.position = pos
	obj.layers = 1
	parent.add_child(obj)
	return obj

func _build_gates() -> void:
	var directions := {"north": Vector2i.UP, "east": Vector2i.RIGHT, "south": Vector2i.DOWN, "west": Vector2i.LEFT}
	for side: String in directions:
		var direction: Vector2i = directions[side]
		var gate := VoxelArt.new().build_gate()
		gate.name = "B_Gate_" + side
		room_world.add_child(gate)
		gate.rotation.y = PI * 0.5 if direction.x != 0 else 0.0
		gate.scale = VoxelArt.gate_scale(direction)
		gate.position = VoxelArt.gate_center(direction)
		gate.position.y = -1.9
		gate.hide()
		gates[side] = gate
		gate_targets[side] = -1.9
		_set_assembly_visible("Signal_" + side, false)

func apply_snapshot(snapshot: Dictionary, doors: Array[Dictionary]) -> void:
	if not _ready_model:
		return
	var state: Dictionary = snapshot.get("event_state", {})
	var lamp_on := StringName(snapshot.get("current_room", &"")) == &"Event" and bool(state.get("completed", false))
	var changed := status_lamp.visible != lamp_on
	status_lamp.visible = lamp_on
	match String(entry.get("numbered_id", "")):
		"e06":
			for piece: MeshInstance3D in assemblies.get("main_station", []):
				if String(piece.name).contains("__main_station_Door") and piece.visible == lamp_on:
					piece.visible = not lamp_on
					changed = true
		"e24":
			var locked := bool(state.get("cage", {}).get("active", false))
			for piece: MeshInstance3D in assemblies.get("main_station", []):
				if String(piece.name).contains("__main_station_RaisedGate"):
					if not piece.has_meta("raised_y"):
						piece.set_meta("raised_y", piece.position.y)
					var target := float(piece.get_meta("raised_y")) - (1.4 if locked else 0.0)
					if not is_equal_approx(piece.position.y, target):
						piece.position.y = target
						changed = true
	if entry.get("generated", false) and _apply_voxel_prop_state(snapshot):
		changed = true
	for d in doors:
		var side := String(d.get("orientation", ""))
		if gates.has(side):
			var target := -1.9 if StringName(d.get("visual_state", &"")) == &"available" else 0.0
			if _set_assembly_visible("Signal_" + side, target < 0.0):
				changed = true
			gate_targets[side] = target
			if not _gate_snapshot_ready:
				var gate: Node3D = gates[side]
				changed = not is_equal_approx(gate.position.y, target) or changed
				gate.position.y = target
				gate.visible = target > -1.64
	_gate_snapshot_ready = true
	if changed:
		# Sorted prop masks have no gates or signal lights. Their shader
		# reads the updated room texture without rerendering every mask.
		if sorted_props.is_empty():
			_request_model_redraw()
		else:
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _apply_voxel_prop_state(snapshot: Dictionary) -> bool:
	var changed := false
	if entry.get("room_type") == &"Chest":
		var opened := bool(snapshot.get("search_state_data", {}).get("searched", false))
		var next_state := int(opened)
		if _lid_state != next_state:
			if _lid_state < 0 or not opened:
				_lid_progress = float(next_state)
				_set_lid_pose(_lid_progress)
				changed = true
			_lid_state = next_state
	elif entry.get("room_type") == &"Mine":
		var armed := not bool(snapshot.get("current_room_detail", {}).get("triggered", false))
		for part: MeshInstance3D in assemblies.get("mine_signal", []) + assemblies.get("mine_cover", []):
			if part.visible != armed:
				part.visible = armed
				changed = true
	return changed

# A threat room can put two actors on opposite sides of one prop. Cache its
# visible silhouette at its own foot depth instead of reordering it for one actor.
func _build_sorted_props() -> void:
	front_sprite.show()
	if StringName(entry.get("room_type", "")) not in [&"Monster", &"Boss", &"Combat"]:
		return
	var layer_index := 3 # layers one and two are the room passes, bit two is wall lighting
	for unit: Dictionary in entry.units:
		var pieces: Array = assemblies.get(String(unit.id), [])
		if pieces.is_empty():
			continue
		var layer := 1 << layer_index
		layer_index += 1
		var uv_bounds := Rect2()
		var unit_id := String(unit.id)
		var pass_meshes := pieces.duplicate()
		pass_meshes.append_array(assemblies.get(unit_id + "_debris", []))
		pass_meshes.append_array(assemblies.get(unit_id + "_burst", []))
		for piece: MeshInstance3D in pass_meshes:
			piece.layers |= layer
			var box := piece.get_aabb()
			for corner in 8:
				var pixel := camera.unproject_position(piece.global_transform * box.get_endpoint(corner))
				var uv := pixel / Vector2(viewport.size)
				uv_bounds = uv_bounds.expand(uv) if uv_bounds.has_area() else Rect2(uv, Vector2(0.0001,0.0001))
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.z_index = preload("res://scripts/gameplay/runtime/g41_world_object_presentation_descriptor.gd").ground_depth(float(unit.ground_y))
		add_child(sprite)
		var view := SubViewport.new()
		view.world_3d = viewport.world_3d
		view.transparent_bg = true
		view.gui_disable_input = true
		sprite.add_child(view)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.cull_mask = layer
		view.add_child(cam)
		cam.current = true
		sprite.texture = view.get_texture()
		var surface := ShaderMaterial.new()
		surface.shader = preload("res://scripts/presentation/B/B_sorted_prop.gdshader")
		surface.set_shader_parameter("room_color", viewport.get_texture())
		sprite.material = surface
		var row := {"sprite":sprite, "view":view, "camera":cam, "bounds":uv_bounds.grow(0.018), "unit_id":unit_id}
		sorted_props.append(row)
		_fit_prop_pass(row)
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_unpainted_props.append(view)
	front_sprite.visible = sorted_props.is_empty()


func _fit_prop_pass(row: Dictionary) -> void:
	var pixels := Vector2(viewport.size)
	var uv: Rect2 = row.bounds
	var first := (uv.position * pixels).floor()
	var last := (uv.end * pixels).ceil()
	var view := row.view as SubViewport
	view.size = Vector2i(last - first).max(Vector2i.ONE)
	var center := ((first + last) * 0.5 - pixels * 0.5) * (camera.size / pixels.y)
	var cam := row.camera as Camera3D
	cam.size = camera.size * view.size.y / pixels.y
	cam.transform = camera.transform
	cam.position += camera.basis.x * center.x - camera.basis.y * center.y
	var sprite := row.sprite as Sprite2D
	var surface := sprite.material as ShaderMaterial
	surface.set_shader_parameter("uv_origin", first / pixels)
	surface.set_shader_parameter("uv_extent", Vector2(view.size) / pixels)
	sprite.position = back_sprite.position + first * back_sprite.scale
	sprite.scale = back_sprite.scale


func _set_lid_pose(progress: float) -> void:
	var rect := Rect2(entry.object_rect)
	var hinge := local_to_model(Vector2(rect.get_center().x, rect.position.y)) + Vector3.UP * 0.72
	var eased := 1.0 - pow(1.0 - progress, 2.0)
	var turn := Basis(Vector3.RIGHT, deg_to_rad(-100.0) * eased)
	_set_prop_transform("chest_lid", Transform3D(turn, hinge - turn * hinge))

func update_player_depth(player: Vector2) -> void:
	if not sorted_props.is_empty() or not _ready_model:
		return
	var bucket := roundi(player.y * 1000)
	if bucket == _last_depth:
		return
	_last_depth = bucket
	var changed := false
	for unit: Dictionary in entry.units:
		var mask := 3 if player.y < float(unit.ground_y) - 0.01 else 1
		for mesh: MeshInstance3D in assemblies.get(String(unit.id), []):
			changed = changed or mesh.layers != mask
			mesh.layers = mask
	if changed:
		front_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func has_staged_draw() -> bool:
	return not _staged_passes.is_empty()


func stage_offscreen(anticipate_combat: bool) -> void:
	# On first entry all combat gates are closed. Warm that variant now;
	# the admitted snapshot corrects the pose if the encounter changed.
	if anticipate_combat:
		for side in gates:
			var gate: Node3D = gates[side]
			gate_targets[side] = 0.0
			gate.position.y = 0.0
			gate.show()
	_staged_passes.assign([viewport])
	if front_sprite.visible:
		_staged_passes.append(front_viewport)
	for view in _staged_passes:
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide()
	set_process(true)


func _process(delta: float) -> void:
	# Build on the approach frame and let the render work start separately.
	# Each pass is drawn once, even while the staged room is hidden.
	if not is_visible_in_tree():
		if not _staged_passes.is_empty():
			_staged_passes.pop_front().render_target_update_mode = SubViewport.UPDATE_ONCE
		elif not _unpainted_props.is_empty():
			_unpainted_props.pop_front().render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	if not _unpainted_props.is_empty():
		_unpainted_props.pop_front().render_target_update_mode = SubViewport.UPDATE_ONCE
	var still := Motion.reduce_motion_enabled()
	if _still != still:
		_still = still
		_lanterns.set_shader_parameter("atmosphere", 0.0 if _still else 1.0)
	if not still:
		_elapsed += delta
		_lanterns.set_shader_parameter("tick", _elapsed)
	var target_size := _room_target_size()
	if viewport.size != target_size:
		viewport.size = target_size
		front_viewport.size = target_size
		back_sprite.scale = Layout.local_size_to_world(FRAME.size) / Vector2(target_size)
		front_sprite.scale = back_sprite.scale
		for row in sorted_props:
			_fit_prop_pass(row)
		_request_model_redraw()
	if _lid_state == 1 and _lid_progress < 1.0:
		_lid_progress = move_toward(_lid_progress, 1.0, delta / CHEST_OPEN_SECONDS)
		_set_lid_pose(_lid_progress)
		_request_model_redraw()
	for side in gates:
		var gate: Node3D = gates[side]
		var target := float(gate_targets[side])
		if is_equal_approx(gate.position.y, target):
			continue
		gate.position.y = move_toward(gate.position.y, target, delta * 4.0)
		gate.visible = gate.position.y > -1.64
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not _prop_impacts.is_empty():
		_advance_prop_impacts(delta)


func sync_breakable_props(hp_by_id: Dictionary, impacted_ids: Array = []) -> void:
	if not _ready_model:
		return
	var dirty: Array[String] = []
	for prop: Dictionary in entry.get("breakables", []):
		var id: String = prop.id
		var broken := int(hp_by_id.get(id, prop.max_hp)) <= 0
		var changed := _set_assembly_visible(id, not broken)
		changed = _set_assembly_visible(id + "_debris", broken) or changed
		if id in impacted_ids:
			_prop_impacts[id] = {"elapsed": 0.0, "broken": broken, "center": local_to_model(Rect2(prop.rect).get_center())}
			_set_prop_transform(id + "_burst", Transform3D.IDENTITY)
			_set_assembly_visible(id + "_burst", true)
			changed = true
		elif _prop_impacts.has(id) and bool(_prop_impacts[id].broken) != broken:
			_prop_impacts.erase(id)
			_set_prop_transform(id, Transform3D.IDENTITY)
			_set_assembly_visible(id + "_burst", false)
			changed = true
		if changed:
			dirty.append(id)
	if not dirty.is_empty():
		_request_model_redraw(dirty)


func _set_assembly_visible(id: String, value: bool) -> bool:
	var changed := false
	for mesh: MeshInstance3D in assemblies.get(id, []):
		if mesh.visible != value:
			mesh.visible = value
			changed = true
	return changed


func _set_prop_transform(id: String, value: Transform3D) -> void:
	for mesh: MeshInstance3D in assemblies.get(id, []):
		mesh.transform = value


func _advance_prop_impacts(delta: float) -> void:
	var dirty: Array = _prop_impacts.keys()
	for id: String in dirty:
		var impact: Dictionary = _prop_impacts[id]
		impact.elapsed = float(impact.elapsed) + delta
		var progress := minf(float(impact.elapsed) / IMPACT_SECONDS, 1.0)
		if progress >= 1.0:
			_prop_impacts.erase(id)
			_set_prop_transform(id, Transform3D.IDENTITY)
			_set_assembly_visible(id + "_burst", false)
			continue
		var center: Vector3 = impact.center
		var arc := sin(progress * PI)
		var scale_up := (1.9 if impact.broken else 0.65) * progress
		var spread := Basis.from_scale(Vector3(1.0 + scale_up, 1.0 - progress * 0.63, 1.0 + scale_up))
		var lift := Vector3.UP * (0.61 if impact.broken else 0.51) * arc
		_set_prop_transform(id + "_burst", Transform3D(spread, center - spread * center + lift))
		if not impact.broken:
			var tilt := Basis(Vector3.BACK, sin(progress * TAU) * (1.0 - progress) * 0.19)
			_set_prop_transform(id, Transform3D(tilt, center - tilt * center))
	_request_model_redraw(dirty)


func _request_model_redraw(dirty: Array = []) -> void:
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if front_sprite.visible:
		front_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	for row in sorted_props:
		if row.view not in _unpainted_props and (dirty.is_empty() or row.unit_id in dirty):
			(row.view as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE

static func local_to_model(pos: Vector2) -> Vector3:
	return Vector3((pos.x - 0.5) * X_SPAN, 0.06, (pos.y - 0.5) * Y_SPAN)

func debug_snapshot() -> Dictionary:
	return {"model_loaded": _ready_model, "code": entry.get("code", ""), "model_path": entry.get("model_path", ""), "assemblies": assemblies.keys(), "gate_targets": gate_targets.duplicate(), "lights": candle_lights.size()}
