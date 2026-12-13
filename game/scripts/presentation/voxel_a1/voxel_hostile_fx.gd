extends Node3D
## Attack visuals consume the combat snapshot, including clipped endpoints.

const Art := preload("res://scripts/presentation/voxel_a1/voxel_enemy_art.gd")
const Dust := preload("res://scripts/presentation/voxel_a1/voxel_hostile_dust.gdshader")
const Palette := preload("res://scripts/presentation/voxel_a1/voxel_enemy_palette.gd")
const COLD := Palette.SCOUT
const GEL := Color("#91cd52")
const HOT := Color("#ff993d")
const IVORY := Color("#fff0ca")
const GROUND := 0.093
const BIDENT_BANDS := [0.0, 0.52, 0.86, 1.0]
const BIDENT_TINTS := [Color("#8d3222", 0.04), Color("#d85f2a", 0.50), Color("#ffab55", 0.85), Color("#fff0c1", 0.97)]
const BIDENT_SECONDS := 0.19
const BIDENT_VERTICES_PER_SPAN := 18
const GROUND_LAYER_INDEX := 19
const GROUND_LAYER := 1 << GROUND_LAYER_INDEX

var rng := RandomNumberGenerator.new()
var terrain: Array[Rect2] = []
var bounds := Rect2(-4.88, -4.88, 9.76, 9.76)
var items: Array[Dictionary] = []
var lights: Array[Dictionary] = []
var dust: Array[Dictionary] = []
var scars: Array[Dictionary] = []
var ribbons: Array[Dictionary] = []
var tip_mesh: ArrayMesh
var spark_mesh: ArrayMesh
var rock_mesh: ArrayMesh
var ground_active := false
var ground_bounds := AABB()
var air_bounds := AABB()
var air_active := false
var clock := 0.0


func build() -> void:
	rng.seed = 62371
	tip_mesh = _shape([Vector3(0, 0, -0.52), Vector3(0.43, 0, -0.16), Vector3(0, 0, 0.6)], false)
	spark_mesh = _shape([Vector3(0, 0, -0.55), Vector3(0.44, 0, -0.23), Vector3(0, 0, 0.53)], true)
	rock_mesh = Art.voxel_mass("slag")
	var ribbon_material := StandardMaterial3D.new()
	ribbon_material.vertex_color_use_as_albedo = true
	ribbon_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ribbon_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ribbon_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 3:
		var ribbon := MeshInstance3D.new()
		ribbon.mesh = _make_bident_mesh(16)
		ribbon.material_override = ribbon_material
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ribbon)
		ribbon.hide()
		ribbons.append({"node": ribbon, "owner": "", "samples": []})
	for i in 96:
		var node := MeshInstance3D.new()
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		node.hide()
		items.append({"node": node, "left": -1.0})
	var cloud := QuadMesh.new()
	for i in 18:
		var plume := MeshInstance3D.new()
		plume.mesh = cloud
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := ShaderMaterial.new()
		material.shader = Dust
		plume.material_override = material
		add_child(plume)
		plume.hide()
		dust.append({"node": plume, "left": -1.0})
	for i in 3:
		var light := OmniLight3D.new()
		light.omni_attenuation = 2.0
		light.layers = 1 | GROUND_LAYER
		light.shadow_enabled = false
		light.light_energy = 0.0
		add_child(light)
		lights.append({"node": light, "left": -1.0})


func clear() -> void:
	ground_active = false
	for slot: Dictionary in items + dust + lights:
		slot["left"] = -1.0
		(slot["node"] as Node3D).hide()
	for scar in scars:
		(scar["node"] as MeshInstance3D).queue_free()
	scars.clear()
	for ribbon in ribbons:
		ribbon["samples"].clear()
		ribbon["owner"] = ""
		(ribbon["node"] as MeshInstance3D).hide()


func weapon_ribbon(owner: String, blade: PackedVector3Array) -> void:
	if blade[0].distance_squared_to(blade[1]) < 0.012:
		return
	var available: Dictionary = {}
	for ribbon in ribbons:
		if ribbon["owner"] == owner:
			available = ribbon
			break
		if available.is_empty() and ribbon["samples"].is_empty():
			available = ribbon
	if available.is_empty():
		return
	available["owner"] = owner
	var samples: Array = available["samples"]
	if not samples.is_empty() and blade[1].distance_squared_to(samples.back()["blade"][1]) > 1.21:
		samples.clear()
	samples.append({"blade": blade, "at": clock})


func _make_bident_mesh(span_capacity: int) -> ArrayMesh:
	var count := span_capacity * BIDENT_VERTICES_PER_SPAN
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	vertices.resize(count)
	colors.resize(count)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	return mesh


func _draw_weapon_ribbon(ribbon: Dictionary) -> bool:
	var mesh_node := ribbon["node"] as MeshInstance3D
	var samples: Array = ribbon["samples"]
	while not samples.is_empty() and clock - float(samples[0]["at"]) >= BIDENT_SECONDS:
		samples.pop_front()
	mesh_node.visible = samples.size() >= 2
	if not mesh_node.visible:
		return false
	var mesh := mesh_node.mesh as ArrayMesh
	var used := (samples.size() - 1) * BIDENT_VERTICES_PER_SPAN
	var capacity := mesh.surface_get_array_len(0)
	if used > capacity:
		mesh = _make_bident_mesh(maxi(samples.size(), capacity / BIDENT_VERTICES_PER_SPAN * 2))
		mesh_node.mesh = mesh
		capacity = mesh.surface_get_array_len(0)
	var vertices := PackedVector3Array()
	vertices.resize(capacity)
	var colors := PackedByteArray()
	var stride := RenderingServer.mesh_surface_get_format_attribute_stride(mesh.surface_get_format(0), capacity)
	colors.resize(capacity * stride)
	var at := 0
	var origin: Vector3 = samples[0]["blade"][0]
	var bounds := AABB(origin, Vector3.ZERO)
	for i in range(1, samples.size()):
		var old: PackedVector3Array = samples[i - 1]["blade"]
		var next: PackedVector3Array = samples[i]["blade"]
		bounds = bounds.expand(old[1]).expand(next[0]).expand(next[1])
		var tail := 1.0 - smoothstep(0.0, BIDENT_SECONDS, clock - float(samples[i - 1]["at"]))
		var head := 1.0 - smoothstep(0.0, BIDENT_SECONDS, clock - float(samples[i]["at"]))
		for j in 3:
			var o0 := old[0].lerp(old[1], BIDENT_BANDS[j])
			var o1 := old[0].lerp(old[1], BIDENT_BANDS[j + 1])
			var n0 := next[0].lerp(next[1], BIDENT_BANDS[j])
			var n1 := next[0].lerp(next[1], BIDENT_BANDS[j + 1])
			var dark: Color = BIDENT_TINTS[j]
			var light: Color = BIDENT_TINTS[j + 1]
			var points := [o0, n0, n1, o0, n1, o1]
			var tints := [Color(dark, dark.a * tail), Color(dark, dark.a * head), Color(light, light.a * head),
				Color(dark, dark.a * tail), Color(light, light.a * head), Color(light, light.a * tail)]
			for k in 6:
				vertices[at] = points[k]
				colors.encode_u32(at * stride, (tints[k] as Color).to_abgr32())
				at += 1
	# The inactive triangles are degenerate and transparent.
	for i in range(used, capacity):
		vertices[i] = origin
	mesh_node.custom_aabb = bounds.grow(0.01)
	mesh.surface_update_vertex_region(0, 0, vertices.to_byte_array())
	mesh.surface_update_attribute_region(0, 0, colors)
	return true


func release(kind: StringName, origin: Vector3, finish: Vector3, heading: Vector3, radius: float, fists: PackedVector3Array, half_angle := PI) -> void:
	match kind:
		&"slam":
			_slam(origin, heading, radius, fists, half_angle, 1)
		&"ground_slam":
			_slam(origin, heading, radius, fists, half_angle, GROUND_LAYER)
		&"charge":
			_contact(origin + Vector3.UP * 0.32, heading, HOT, 0.65, 10)
		&"laser":
			_contact(origin, heading, COLD, 0.70, 13)
		&"gel_lunge":
			_gel(origin, finish, heading, radius, false)
		&"gel_splash":
			_gel(origin, finish, heading, radius, true)


func beam_contact(at: Vector3, heading: Vector3, first: bool) -> void:
	if first:
		_contact(at, -heading, COLD, 0.79, 17)
		return
	_emit(spark_mesh, at, -heading * 1.1 + Vector3.UP * rng.randf_range(0.6, 1.35),
		Vector3(0.055, 0.075, 0.38), 0.21, COLD, -heading, true)


func spread_flash(origin: Vector3, heading: Vector3, color: Color, count: int) -> void:
	var rays := clampi(count, 1, 3)
	for i in rays:
		var angle := (i - (rays - 1) * 0.5) * 0.366
		_contact(origin + heading * 0.21, heading.rotated(Vector3.UP, angle), color, 0.45, 4)
	_plume(origin - heading * 0.04, -heading * 0.38, color.darkened(0.43), 0.82, 0.37, 0.38)


func bolt_contact(at: Vector3, heading: Vector3, color: Color) -> void:
	_contact(at, -heading, color, 0.64, 9)
	_plume(at, -heading * 0.36, color.darkened(0.31), 0.54, 0.35, 0.26)


func floor_burst(at: Vector3, heading: Vector3, tint: Color, pulling: bool = false) -> void:
	if not _walkable(at):
		return
	if not pulling:
		_contact(at + Vector3.UP * 0.09, heading, tint, 0.72, 7, GROUND_LAYER)
	for i in 7:
		var outward := heading.rotated(Vector3.UP, lerpf(-0.94, 0.94, float(i) / 6.0))
		var from := _floor_end(at, at + outward * rng.randf_range(0.54, 1.09)) if pulling else at
		var velocity := (-outward * 2.4 if pulling else outward * 2.8) + Vector3.UP * 0.74
		_emit(tip_mesh, from + Vector3.UP * 0.12, velocity, Vector3(0.12, 0.07, 0.30),
			0.26 + float(i % 3) * 0.035, tint.lerp(IVORY, 0.15 * (i % 3)), outward, true, float(i % 3) * 0.013, GROUND_LAYER)


func charge_step(from: Vector3, to: Vector3, facing: Vector3) -> void:
	if from.distance_to(to) > 0.90:
		return
	var side := facing.cross(Vector3.UP)
	for sign_value in [-1.0, 1.0]:
		var spot: Vector3 = from.lerp(to, 0.44) + side * 0.46 * sign_value
		spot.y = GROUND
		if not _walkable(spot):
			continue
		_emit(rock_mesh, spot, -facing * 1.35 + side * sign_value * 0.46 + Vector3.UP * 1.48,
			Vector3(0.21, 0.19, 0.30), 0.48, Color("#827061"), facing, false, 0.0, GROUND_LAYER)
		_emit(spark_mesh, spot + Vector3.UP * 0.1, -facing * 1.6 + Vector3.UP * 0.62,
			Vector3(0.051, 0.062, 0.56), 0.20, HOT, -facing, true, 0.0, GROUND_LAYER)
		_plume(spot, -facing * 0.72, Color("#a37f61"), 0.82, 0.43, 0.48, GROUND_LAYER)


func _slam(origin: Vector3, heading: Vector3, radius: float, fists: PackedVector3Array, half_angle: float, render_layer: int) -> void:
	var side := heading.cross(Vector3.UP)
	for i in 2:
		var at := fists[i] if i < fists.size() else origin + side * (i * 1.04 - 0.52) + heading * 0.57
		at.y = GROUND
		if not _walkable(at):
			at = origin
		_contact(at + Vector3.UP * 0.08, heading, HOT, 0.83, 13, render_layer)
	var triangles := SurfaceTool.new()
	triangles.begin(Mesh.PRIMITIVE_TRIANGLES)
	var direction_count := 8
	for i in direction_count:
		var angle := lerpf(-half_angle, half_angle, (float(i) + 0.5) / direction_count)
		angle += rng.randf_range(-0.12, 0.12)
		var forward := heading.rotated(Vector3.UP, angle)
		var reach := radius * rng.randf_range(0.57, 0.98)
		var p := origin.move_toward(origin + forward, 0.12)
		p.y = GROUND + 0.01
		var branch := p
		for j in 4:
			var d := forward.rotated(Vector3.UP, rng.randf_range(-0.30, 0.30))
			var q := _floor_end(p, p + d * reach * (0.19 if j == 0 else 0.28))
			var width := (0.131 - j * 0.031) * rng.randf_range(0.78, 1.36)
			_seam(triangles, p, q, width, HOT)
			if j in [1, 2]:
				branch = q
			if j == 2 and q.distance_to(p) > 0.12:
				var out := d.rotated(Vector3.UP, -0.66 if i % 2 == 1 else 0.62)
				_seam(triangles, branch, _floor_end(branch, branch + (out + d * 0.5) * 0.64), width * 0.47, Color("#c5532d"))
			p = q
		var rubble := _floor_end(origin, origin + forward * reach * rng.randf_range(0.45, 0.85))
		if rubble.distance_to(origin) < 0.19:
			continue
		for j in 2:
			var span := rng.randf_range(0.24, 0.42)
			_emit(rock_mesh, rubble - forward * j * 0.17, forward * rng.randf_range(0.4, 1.45) + Vector3.UP * rng.randf_range(2.95, 4.6),
				Vector3(span * 1.12, span * 1.38, span * 1.29), rng.randf_range(0.41, 0.65), Color("#a37853").lerp(Color("#bca181"), rng.randf()), forward, false, j * 0.041 + reach * 0.012, render_layer)
		_plume(rubble, forward * 0.93, Color("#a87b58"), 1.46, 0.61, 0.59, render_layer)
	var mesh := triangles.commit()
	if mesh != null:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.layers = render_layer
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		node.material_override = mat
		add_child(node)
		scars.append({"node": node, "left": 0.77, "born": clock})
	_lamp(origin + Vector3.UP * 0.32, HOT, 3.35, 3.6, 0.24)


func _gel(origin: Vector3, finish: Vector3, heading: Vector3, radius: float, splash: bool) -> void:
	var center := origin if splash else finish
	var n := 15 if splash else 12
	for i in n:
		var angle := TAU * i / n if splash else rng.randf_range(-1.13, 1.13)
		var direction := heading.rotated(Vector3.UP, angle)
		var start := _floor_end(center, center + direction * minf(radius * 0.44, 0.82))
		var size := rng.randf_range(0.11, 0.27)
		_emit(tip_mesh, start, direction * rng.randf_range(0.8, 2.4) + Vector3.UP * rng.randf_range(1.28, 3.25),
			Vector3(size, size * 1.55, size * 0.69), rng.randf_range(0.28, 0.53),
			GEL.lerp(Color("#d8f4aa"), rng.randf()), direction + Vector3.UP * 0.08, false)
		if i % 3 == 0:
			_plume(start, direction * 0.65, Color("#718841"), 1.17, 0.44, 0.44)
	_contact(center + Vector3.UP * 0.17, heading, GEL, 0.60, 8)


func _contact(at: Vector3, heading: Vector3, color: Color, size: float, count: int, render_layer := 1) -> void:
	_emit(tip_mesh, at, Vector3.ZERO, Vector3(0.27, 0.29, 0.62) * size, 0.11, IVORY.lerp(color, 0.24), heading, true, 0.0, render_layer)
	for i in count:
		var d := heading.rotated(Vector3.UP, rng.randf_range(-1.6, 1.6) + (PI if i % 4 == 0 else 0.0))
		var rise := rng.randf_range(0.38, 1.65)
		var v := (d + Vector3.UP * rise).normalized()
		var length := rng.randf_range(0.25, 0.88) * size
		_emit(spark_mesh, at + v * 0.11, v * rng.randf_range(1.8, 4.9), Vector3(length * 0.21, length * 0.17, length),
			rng.randf_range(0.11, 0.27), color.lerp(IVORY, 0.64 if i % 3 == 0 else 0.15), v, true, 0.0, render_layer)
	_lamp(at + Vector3.UP * 0.13, color, 0.71 + size * 1.6, 1.3 + size, 0.143)


func _seam(s: SurfaceTool, a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var d := (b - a).cross(Vector3.UP).normalized() * width
	for row in [[d * 1.25, Color("#2e1d18", 0.83)], [d * 0.79, Color(color, 0.88)], [d * 0.24, Color(IVORY.lerp(color, 0.27), 1.0)]]:
		var side: Vector3 = row[0]
		var height := Vector3.UP * (0.0025 if side.length() >= d.length() else 0.004 + (1.0 - side.length() / maxf(0.001, d.length())) * 0.009)
		_face(s, [a - side + height, a + side + height, b + side * 0.39 + height, a - side + height, b + side * 0.39 + height, b - side * 0.39 + height], row[1])


func _walkable(at: Vector3) -> bool:
	var p := Vector2(at.x, at.z)
	if not bounds.has_point(p):
		return false
	for obstacle in terrain:
		if obstacle.has_point(p):
			return false
	return true


func _floor_end(from: Vector3, to: Vector3) -> Vector3:
	var result := from
	for i in range(1, 13):
		var point := from.lerp(to, i / 12.0)
		if not _walkable(point):
			break
		result = point
	return result


func _pick(pool: Array[Dictionary]) -> Dictionary:
	var slot := pool[0]
	for row in pool:
		if float(row["left"]) <= 0.0:
			return row
		if float(row["left"]) < float(slot["left"]):
			slot = row
	return slot


func _emit(mesh: ArrayMesh, at: Vector3, velocity: Vector3, dims: Vector3, life: float, tint: Color, along: Vector3, luminous: bool, delay := 0.0, render_layer := 1) -> void:
	var slot := _pick(items)
	var n := slot["node"] as MeshInstance3D
	n.mesh = mesh
	n.layers = render_layer
	n.position = at
	n.scale = Vector3.ONE
	var up := Vector3.RIGHT if absf(along.normalized().dot(Vector3.UP)) > 0.94 else Vector3.UP
	n.look_at(at + along, up, true)
	n.scale = dims
	var mat := n.material_override as StandardMaterial3D
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if luminous else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.albedo_color = tint
	n.visible = delay <= 0.0
	slot.merge({"left": life + delay, "life": life, "at": at, "v": velocity, "size": dims, "color": tint, "lit": luminous, "born": clock}, true)


func _plume(at: Vector3, velocity: Vector3, tint: Color, width: float, height: float, life: float, render_layer := 1) -> void:
	var slot := _pick(dust)
	var n := slot["node"] as MeshInstance3D
	n.layers = render_layer
	var material := n.material_override as ShaderMaterial
	material.set_shader_parameter("dust_color", Color(tint, 0.51))
	material.set_shader_parameter("seed", rng.randf_range(0.0, 17.0))
	material.set_shader_parameter("progress", 0.0)
	n.position = at + Vector3.UP * height * 0.32
	n.scale = Vector3(width, height, 1.0)
	n.show()
	slot.merge({"left": life, "life": life, "at": n.position, "v": velocity, "size": n.scale, "born": clock}, true)


func _lamp(at: Vector3, tint: Color, energy: float, reach: float, life: float) -> void:
	var slot := _pick(lights)
	var light := slot["node"] as OmniLight3D
	light.position = at
	light.light_color = tint
	light.omni_range = reach
	light.light_energy = energy
	light.show()
	slot.merge({"left": life, "life": life, "energy": energy, "born": clock}, true)


func begin_frame(delta: float) -> void:
	clock += delta


func step(delta: float, camera: Camera3D) -> bool:
	var drawing := false
	ground_active = false
	ground_bounds = AABB()
	air_bounds = AABB()
	air_active = false
	for ribbon in ribbons:
		if _draw_weapon_ribbon(ribbon):
			drawing = true
			_include_effect_mesh(ribbon["node"])
	for slot in items:
		if float(slot["left"]) <= 0.0:
			continue
		var elapsed := delta if slot["born"] < clock else 0.0
		slot["left"] = float(slot["left"]) - elapsed
		var n := slot["node"] as MeshInstance3D
		var age := float(slot["life"]) - float(slot["left"])
		n.visible = age >= 0.0 and float(slot["left"]) > 0.0
		if not n.visible:
			continue
		drawing = drawing or n.layers != GROUND_LAYER
		var u := age / float(slot["life"])
		var v: Vector3 = slot["v"]
		var p: Vector3 = slot["at"] + v * age
		if not bool(slot["lit"]):
			p.y = maxf(GROUND, p.y - age * age * 5.3)
			n.rotate_x(elapsed * 4.7)
		n.position = p
		n.scale = (slot["size"] as Vector3) * (1.0 - smoothstep(0.26, 1.0, u) * 0.55)
		var tint: Color = slot["color"]
		(n.material_override as StandardMaterial3D).albedo_color = Color(tint, 1.0 - smoothstep(0.39, 1.0, u))
		_include_effect_mesh(n)
	for slot in dust:
		if float(slot["left"]) <= 0.0:
			continue
		slot["left"] = float(slot["left"]) - (delta if slot["born"] < clock else 0.0)
		var plume := slot["node"] as MeshInstance3D
		plume.visible = float(slot["left"]) > 0.0
		if plume.visible:
			drawing = drawing or plume.layers != GROUND_LAYER
			var age := float(slot["life"]) - float(slot["left"])
			plume.position = slot["at"] + (slot["v"] as Vector3) * age + Vector3.UP * age * 0.24
			plume.basis = camera.basis
			plume.scale = (slot["size"] as Vector3) * (1.0 + 1.38 * age)
			(plume.material_override as ShaderMaterial).set_shader_parameter("progress", age / float(slot["life"]))
			_include_effect_mesh(plume)
	for slot in lights:
		if float(slot["left"]) <= 0.0:
			continue
		slot["left"] = float(slot["left"]) - (delta if slot["born"] < clock else 0.0)
		var light := slot["node"] as OmniLight3D
		light.light_energy = float(slot["energy"]) * pow(maxf(0.0, float(slot["left"])) / float(slot["life"]), 2.0)
		light.visible = float(slot["left"]) > 0.0
	for i in range(scars.size() - 1, -1, -1):
		var scar := scars[i]
		scar["left"] = float(scar["left"]) - (delta if scar["born"] < clock else 0.0)
		var mesh := scar["node"] as MeshInstance3D
		if float(scar["left"]) <= 0.0:
			mesh.hide()
			mesh.queue_free()
			scars.remove_at(i)
		else:
			drawing = drawing or mesh.layers != GROUND_LAYER
			_include_effect_mesh(mesh)
			(mesh.material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, minf(1.0, float(scar["left"]) * 2.2))
	return drawing


func _include_effect_mesh(mesh: MeshInstance3D) -> void:
	var local_bounds := mesh.custom_aabb if mesh.custom_aabb.has_volume() else mesh.get_aabb()
	var bounds_world: AABB = mesh.global_transform * local_bounds
	if mesh.layers == GROUND_LAYER:
		ground_bounds = ground_bounds.merge(bounds_world) if ground_active else bounds_world
		ground_active = true
	else:
		air_bounds = air_bounds.merge(bounds_world) if air_active else bounds_world
		air_active = true


func _shape(profile: Array, flare: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var a: Vector3 = profile[0]
	var b: Vector3 = profile[1]
	var c: Vector3 = profile[2]
	var rim := [b, Vector3(0, 0.51 if flare else 0.38, b.z), b * Vector3(-1, 1, 1), Vector3(0, -0.44, b.z)]
	var tones := [Color.WHITE, Color("#b3bbc9"), Color("#798a9c"), Color("#d3d8e4")]
	for i in 4:
		var next := (i + 1) % 4
		_face(surface, [a, rim[i], rim[next], c, rim[next], rim[i]], tones[i])
	surface.generate_normals()
	return surface.commit()


func _face(s: SurfaceTool, points: Array, tint: Color) -> void:
	s.set_color(tint)
	for point: Vector3 in points:
		s.add_vertex(point)
