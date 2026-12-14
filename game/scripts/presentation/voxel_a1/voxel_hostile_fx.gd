extends Node3D
## Attack visuals consume the combat snapshot, including clipped endpoints.

const Art := preload("res://scripts/presentation/voxel_a1/voxel_enemy_art.gd")
const Dust := preload("res://scripts/presentation/voxel_a1/voxel_hostile_dust.gdshader")
const Palette := preload("res://scripts/presentation/voxel_a1/voxel_enemy_palette.gd")
const COLD := Palette.SCOUT
const GEL := Palette.GEL
const HONEY := Color("#ffb837")
const ROOM_DEPTH := 1.0 / sin(0.93) # Same projection as the combat overlay.
const HOT := Color("#ff993d")
const IVORY := Color("#fff0ca")
const GROUND := 0.093
const BIDENT_BANDS := [0.0, 0.52, 0.86, 1.0]
const BIDENT_TINTS := [Color("#662326", 0.07), Color("#e55520", 0.66), Color("#ffb052", 0.94), Color("#fff4c2", 1.0)]
const BIDENT_SECONDS := 0.19
const BIDENT_RAILS := 4
# Reserve the full trail lifetime up to 165 Hz without building meshes mid-sweep.
const BIDENT_PREPARED_SPANS := 32
const GROUND_LAYER_INDEX := 19
const GROUND_LAYER := 1 << GROUND_LAYER_INDEX

var rng := RandomNumberGenerator.new()
var terrain: Array[Rect2] = []
var bounds := Rect2(-4.88, -4.88 * ROOM_DEPTH, 9.76, 9.76 * ROOM_DEPTH)
var items: Array[Dictionary] = []
var lights: Array[Dictionary] = []
var dust: Array[Dictionary] = []
var scars: Array[Dictionary] = []
var ribbons: Array[Dictionary] = []
var tip_mesh: ArrayMesh
var spark_mesh: ArrayMesh
var rock_mesh: ArrayMesh
var nut_mesh: ArrayMesh
var slip_mesh: ArrayMesh
var snap_mesh: ArrayMesh
var arc_mesh: ArrayMesh
var shard_mesh: ArrayMesh
var bounce_mesh: ArrayMesh
var spill_mesh: ArrayMesh
var fault_shader: Shader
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
	nut_mesh = _loose_nut()
	slip_mesh = _debit_slip()
	snap_mesh = _impact_ridges(7, 0.86)
	arc_mesh = _impact_ridges(4, 0.72)
	shard_mesh = _impact_ridges(5, 0.52)
	bounce_mesh = _squash_drop()
	spill_mesh = _floor_light()
	# The floor pass is batched. One shared shader animates the fractures in
	# place, starting at the fists and running outwards along the clipped mesh.
	fault_shader = Shader.new()
	fault_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec2 epicenter;
uniform float inv_reach;
uniform float seconds;
varying float travel;
void vertex() {
	travel = min(1.0, length(VERTEX.xz - epicenter) * inv_reach);
}
void fragment() {
	float age = seconds - travel * 0.117;
	float hot = 1.0 - smoothstep(0.01, 0.16, age);
	float cool = smoothstep(0.13, 0.56, age);
	vec3 ember = mix(COLOR.rgb, vec3(0.29, 0.053, 0.018), cool * 0.87);
	ALBEDO = mix(ember, vec3(1.0, 0.91, 0.59), hot * 0.68 * COLOR.r);
	ALPHA = COLOR.a * smoothstep(-0.016, 0.005, age) * (1.0 - smoothstep(0.31 + travel*0.09, 0.77, seconds));
}
"""
	var ribbon_material := StandardMaterial3D.new()
	ribbon_material.vertex_color_use_as_albedo = true
	ribbon_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ribbon_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ribbon_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 3:
		var ribbon := MeshInstance3D.new()
		ribbon.mesh = _make_bident_mesh(BIDENT_PREPARED_SPANS)
		ribbon.material_override = ribbon_material
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ribbon)
		ribbon.hide()
		ribbons.append({"node": ribbon, "owner": "", "samples": [], "rows": BIDENT_PREPARED_SPANS + 1})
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
	if not samples.is_empty():
		var last: Dictionary = samples.back()
		# An overlay may be asked to present the same snapshot twice, including
		# during pause. Don't grow a trail when its clock hasn't advanced.
		if clock-float(last.at) < .003:
			last["blade"] = blade
			return
		if blade[1].distance_squared_to(last["blade"][1]) > 1.21:
			samples.clear()
	samples.append({"blade": blade, "at": clock})


func _make_bident_mesh(span_capacity: int) -> ArrayMesh:
	# Reuse shared vertices of all three bands. The previous six vertices
	# per quad still map to the same two triangles, in the same blend order.
	var count := (span_capacity + 1) * BIDENT_RAILS
	var indices := PackedInt32Array()
	indices.resize(span_capacity * (BIDENT_RAILS - 1) * 6)
	var at := 0
	for i in span_capacity:
		for j in BIDENT_RAILS - 1:
			var a := i * BIDENT_RAILS + j
			var b := a + BIDENT_RAILS
			indices[at] = a
			indices[at + 1] = b
			indices[at + 2] = b + 1
			indices[at + 3] = a
			indices[at + 4] = b + 1
			indices[at + 5] = a + 1
			at += 6
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	vertices.resize(count)
	colors.resize(count)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	mesh.set_meta("color_stride", RenderingServer.mesh_surface_get_format_attribute_stride(mesh.surface_get_format(0), count))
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
	var rows: int = ribbon["rows"]
	if samples.size() > rows:
		rows = maxi(samples.size(), rows * 2 - 1)
		mesh = _make_bident_mesh(rows - 1)
		mesh_node.mesh = mesh
		ribbon["rows"] = rows
	var capacity := rows * BIDENT_RAILS
	var vertices := PackedVector3Array()
	vertices.resize(capacity)
	var colors := PackedByteArray()
	var stride: int = mesh.get_meta("color_stride")
	colors.resize(capacity * stride)
	var at := 0
	var bounds := AABB(samples[0]["blade"][0], Vector3.ZERO)
	for sample: Dictionary in samples:
		var blade: PackedVector3Array = sample["blade"]
		var stamp: float = sample["at"]
		bounds = bounds.expand(blade[0]).expand(blade[1])
		var fade := 1.0 - smoothstep(0.0, BIDENT_SECONDS, clock - stamp)
		var width := sqrt(fade) * (0.91 + 0.09 * sin(75.0 * stamp))
		var inner := blade[1].lerp(blade[0], width)
		for j in BIDENT_RAILS:
			var tint: Color = BIDENT_TINTS[j]
			vertices[at] = inner.lerp(blade[1], BIDENT_BANDS[j])
			colors.encode_u32(at * stride, Color(tint, tint.a * fade).to_abgr32())
			at += 1
	# Repeat the last cross section so every unused triangle (including
	# the join with the active strip) has zero area.
	for i in range(at, capacity):
		vertices[i] = vertices[i - BIDENT_RAILS]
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
			_contact(origin + Vector3.UP * 0.16, -heading, HONEY, 0.65, 8, GROUND_LAYER)
			_pop_drops(origin, -heading, 0.98, 4, HONEY, 0.85)
		&"laser":
			_contact(origin, heading, COLD, 0.70, 13)
		&"gel_lunge":
			_gel(origin, finish, heading, radius, false)
		&"gel_splash":
			_gel(origin, finish, heading, radius, true)


func beam_contact(at: Vector3, heading: Vector3, first: bool) -> void:
	if first:
		_accent(at, -heading, COLD, arc_mesh, 0.78, 0.16)
		_contact(at, -heading, COLD, 0.79, 13)
		return
	# A short secondary strike flicks across the clipped point on each pulse.
	_accent(at, -heading, COLD, arc_mesh, 0.43, 0.106)
	_spill(at - heading * 0.14, -heading, COLD, 0.55, 0.14)
	_emit(spark_mesh, at, -heading * 1.1 + Vector3.UP * rng.randf_range(0.6, 1.35),
		Vector3(0.055, 0.075, 0.38), 0.21, COLD, -heading, true)


func spread_flash(origin: Vector3, heading: Vector3, color: Color, count: int) -> void:
	_accent(origin + heading * 0.23, heading, color, shard_mesh, 0.62, 0.161)
	var rays := clampi(count, 1, 3)
	_spill(origin + heading * 0.36, heading, color, 1.18, 0.28)
	for i in rays:
		var angle := (i - (rays - 1) * 0.5) * 0.366
		_contact(origin + heading * 0.21, heading.rotated(Vector3.UP, angle), color, 0.45, 4, 1, false)
	_plume(origin - heading * 0.04, -heading * 0.38, color.darkened(0.43), 0.82, 0.37, 0.38)


func bolt_contact(at: Vector3, heading: Vector3, color: Color) -> void:
	_accent(at, -heading, color, shard_mesh, 0.90, 0.185)
	_contact(at, -heading, color, 0.64, 7)
	_plume(at, -heading * 0.36, color.darkened(0.31), 0.54, 0.35, 0.26)


func floor_burst(at: Vector3, heading: Vector3, tint: Color, pulling: bool = false) -> void:
	if not _walkable(at):
		return
	var cut := snap_mesh if tint == Palette.GEL else arc_mesh
	if tint == Palette.GEL:
		_pop_drops(at, heading, 0.88, 6, tint, PI)
	_accent(at + Vector3.UP * 0.09, heading, tint, cut, 1.04, 0.24 if pulling else 0.18, GROUND_LAYER, pulling)
	if not pulling:
		_contact(at + Vector3.UP * 0.09, heading, tint, 0.72, 7, GROUND_LAYER)
	for i in 7:
		var outward := heading.rotated(Vector3.UP, lerpf(-0.94, 0.94, float(i) / 6.0))
		var from := _floor_end(at, at + outward * rng.randf_range(0.54, 1.09)) if pulling else at
		var velocity := (-outward * 2.4 if pulling else outward * 2.8) + Vector3.UP * 0.74
		_emit(tip_mesh, from + Vector3.UP * 0.12, velocity, Vector3(0.12, 0.07, 0.30),
			0.26 + float(i % 3) * 0.035, tint.lerp(IVORY, 0.15 * (i % 3)), outward, true, float(i % 3) * 0.013, GROUND_LAYER)


# Cadence follows the animation clock. The glint lives on the animated iron
# point, while both the reflected light and the footprint stay on the floor.
func prime_pike(row: Dictionary, socket: Node3D, charge: float, struck: bool) -> void:
	if clock < float(row.get("tip_next", -1.0)) and not struck:
		return
	row["tip_next"] = clock + 0.078
	var tip := socket.to_global(Vector3(0, 0, 1.21))
	var along := socket.global_basis.z.normalized()
	var energy := smoothstep(0.12, 0.99, charge)
	var white := HOT.lerp(IVORY, 0.22 + 0.67 * energy)
	var scale_tip := (0.55 + 0.56 * energy) * (1.3 if struck else 1.0)
	_emit(tip_mesh, tip - along * 0.07, Vector3.ZERO, Vector3(0.118, 0.12, 0.46) * scale_tip,
		0.105, white, along, true)
	if energy > 0.32:
		var cross_tip := along.cross(Vector3.UP).normalized()
		_emit(spark_mesh, tip, Vector3.ZERO, Vector3(0.034, 0.047, 0.41) * scale_tip,
			0.093, IVORY, cross_tip + Vector3.UP * 0.44, true)
	var reflected := tip - along * 0.18
	_spill(reflected, along, HOT, 0.45 + energy * 0.53, 0.14)
	_lamp(reflected + Vector3.UP * 0.07, HOT, 0.51 + energy * 1.3, 1.31 + 0.39 * energy, 0.135)


func pike_stroke(tip: Vector3, target: Vector3, facing: Vector3) -> void:
	var to := target + Vector3.UP * minf(0.42, tip.y * 0.62)
	var reach := tip.distance_to(to)
	var axis := tip.direction_to(to)
	if reach > 0.12:
		# No predicted extension during windup. On contact the compressed air
		# between the actual weapon and the clipped query ignites in one frame.
		var middle := tip.lerp(to, 0.50)
		_emit(spark_mesh, middle, Vector3.ZERO, Vector3(0.25, 0.18, reach), 0.135, HOT, axis, true)
		_emit(tip_mesh, middle + Vector3.UP * 0.05, Vector3.ZERO, Vector3(0.10, 0.09, reach), 0.104, IVORY, axis, true)
	for sign_x: float in [-1.0, 1.0]:
		var turn := -facing + facing.cross(Vector3.UP) * 0.72 * sign_x + Vector3.UP * 0.89
		_emit(spark_mesh, to, turn * 1.51, Vector3(0.10, 0.08, 0.59), 0.19, HONEY, turn, true)
	_lamp(to, HONEY, 2.29, 1.75, 0.16)


# Slipping wheel rims strike twice. A loose nut tumbles and settles on the
# floor plane. The angular pattern is built once and reused by the slot pool.
func _loose_nut() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap := Vector3.UP * 0.17
	var rim := [Color("#d8995c"), Color("#ffde9a"), Color("#fff6bb"), Color("#f4c77a"), Color("#c28044"), Color("#eea556")]
	var sides := [Color("#915134"), Color("#5f3930"), Color("#7d4631"), Color("#b26a45"), Color("#d6924c"), Color("#ac683e")]
	for i in 6:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / 6.0) * 0.52
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 1) / 6.0) * 0.52
		var c := a * 0.47
		var d := b * 0.47
		for sign_y: float in [-1.0, 1.0]:
			var h := sign_y * cap
			_face(surface, [a + h, b + h, d + h, a + h, d + h, c + h], rim[i])
		_face(surface, [a + cap, b + cap, b - cap, a + cap, b - cap, a - cap], sides[i])
		_face(surface, [c + cap, d + cap, d - cap, c + cap, d - cap, c - cap], Color("#482c33"))
	return surface.commit()


func _debit_slip() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wing := Vector3.RIGHT * 0.28
	var start := Vector3.FORWARD * 0.51
	var colors := [Color("#ffecbf"), Color("#df4732"), Color("#e2b67c"), Color("#fff2cd"), Color("#a07e5a")]
	for i in 5:
		var end := start + Vector3(0, 0.10 if i < 3 else -0.12, 0.20)
		_face(surface, [start - wing, end - wing, end + wing, start - wing, end + wing, start + wing], colors[i])
		start = end
	return surface.commit()


func eject_scrap(at: Vector3, heading: Vector3, count: int, paper := false) -> void:
	if not _walkable(at):
		return
	for i in count:
		var angle := lerpf(-1.45, 1.45, (i + 0.5) / count) + rng.randf_range(-0.15, 0.15)
		var axis := heading.rotated(Vector3.UP, angle)
		var end := _floor_end(at, at + axis * rng.randf_range(0.68, 1.47))
		if at.distance_squared_to(end) < 0.05:
			continue
		var size := rng.randf_range(0.28, 0.42) if paper else rng.randf_range(0.17, 0.26)
		_emit(slip_mesh if paper else nut_mesh, at, end, Vector3.ONE * size,
			rng.randf_range(0.58, 0.76) if paper else rng.randf_range(0.41, 0.59),
			Color.WHITE, axis, true, i * 0.018, GROUND_LAYER)


func _tumble(slot: Dictionary, node: MeshInstance3D, u: float) -> void:
	var paper := node.mesh == slip_mesh
	var origin: Vector3 = slot["at"]
	var end: Vector3 = slot["v"]
	var size: Vector3 = slot["size"]
	var first := minf(1.0, u / 0.68)
	var bounce := clampf((u - 0.68) / 0.32, 0.0, 1.0)
	var travel := 1.0 - pow(1.0 - u, 1.6) if paper else 0.82 * first + 0.18 * bounce
	var lift := sin(PI * u) * 0.78 if paper else 2.18 * first * (1.0 - first) + 0.48 * bounce * (1.0 - bounce)
	var axis := origin.direction_to(end)
	node.position = origin.lerp(end, travel)
	node.position.y = GROUND + 0.18 * size.x + lift
	var spin := sin(4.0 * PI * u) * 1.17 if paper else (first * TAU + sin(PI * bounce) * 0.97)
	node.basis = Basis(Vector3.UP, atan2(axis.x, axis.z) + travel * 4.5) * Basis(Vector3.RIGHT, spin)
	node.scale = size
	(node.material_override as StandardMaterial3D).albedo_color = Color(Color.WHITE, 1.0 - smoothstep(0.76, 1.0, u))


func rail_step(from: Vector3, to: Vector3, facing: Vector3, braking: bool) -> void:
	if from.distance_to(to) > 1.1:
		return
	var side := facing.cross(Vector3.UP)
	for sign_x: float in [-1.0, 1.0]:
		var contact := to + side * sign_x * 0.29
		contact.y = GROUND + 0.05
		if not _walkable(contact):
			continue
		for j in 2:
			var motion := (-facing + side * sign_x * (0.16 + 0.28 * j) + Vector3.UP * (0.17 + 0.23 * j)).normalized()
			_emit(spark_mesh, contact, motion * (2.5 + j), Vector3(0.071, 0.055, 0.67 - 0.29 * j),
				0.21, IVORY if j else HOT, motion, true, 0.012 * j, GROUND_LAYER)
		if braking:
			_accent(contact, -facing, HOT, shard_mesh, 0.80, 0.19, GROUND_LAYER)
	if braking:
		eject_scrap(to, -facing, 3)
		_lamp(to + Vector3.UP * 0.29, HONEY, 1.4, 1.7, 0.16)


func fork_shear(origin: Vector3, facing: Vector3, radius: float, half_angle: float) -> void:
	# Dark red oxide flakes precede the hot points. Both follow the same sweep
	# as the animated fork, including its direction in screen space.
	var axis := Vector3(facing.x, 0, facing.z / ROOM_DEPTH).normalized()
	for i in 10:
		var progress := (float(i) + rng.randf_range(0.18, 0.81)) * 0.1
		var ray := axis.rotated(Vector3.UP, lerpf(-half_angle, half_angle, progress))
		var direction := ray * Vector3(1.0, 0.0, ROOM_DEPTH)
		var tangent := ray.rotated(Vector3.UP, PI / 2.0)
		var point := _floor_end(origin, origin + direction * (radius * rng.randf_range(0.64, 0.89)))
		if point.distance_squared_to(origin) < 0.11 or absf(point.z) > 3.48 * ROOM_DEPTH:
			continue
		var delay := 0.11 * progress
		if i % 3 != 1:
			var scale_chip := rng.randf_range(0.53, 1.12)
			_emit(rock_mesh, point, tangent * 1.27 + Vector3.UP * 1.46, Vector3(0.12, 0.16, 0.24) * scale_chip,
				0.26, Color("#da6230") if i % 3 == 0 else Color("#863227"), tangent, false, delay, GROUND_LAYER)
		_emit(spark_mesh, point + Vector3.UP * 0.08, tangent * 2.65 + Vector3.UP * 0.73, Vector3(0.11, 0.07, 0.61),
			0.20, Color("#ffc15d") if i % 2 else IVORY, tangent, true, delay + 0.02, GROUND_LAYER)
	_lamp(origin + facing * radius * 0.55 + Vector3.UP * 0.23, HOT, 1.75, 2.48, 0.23)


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
			Vector3(0.051, 0.062, 0.56), 0.20, HONEY, -facing, true, 0.0, GROUND_LAYER)
		_plume(spot, -facing * 0.72, Color("#a37f61"), 0.82, 0.43, 0.48, GROUND_LAYER)


func _slam(origin: Vector3, heading: Vector3, radius: float, fists: PackedVector3Array, half_angle: float, render_layer: int) -> void:
	# A belly flop throws up sticky droplets. The ironback keeps angular,
	# dark splinters. Both attacks remain registered to the same ground pass.
	var soft := fists.is_empty() and half_angle >= PI - 0.001 and render_layer == GROUND_LAYER
	var pigment := HONEY if soft else HOT
	if soft:
		_pop_drops(origin, heading, radius, 10, pigment, PI)
	elif not fists.is_empty():
		eject_scrap(origin + heading * 0.37, heading, 5)
	var side := heading.cross(Vector3.UP)
	for i in 2:
		var at := fists[i] if i < fists.size() else origin + side * (i * 1.04 - 0.52) + heading * 0.57
		at.y = GROUND
		if not _walkable(at):
			at = origin
		_accent(at + Vector3.UP * 0.08, heading, pigment, snap_mesh, 1.31, 0.19, render_layer)
		_contact(at + Vector3.UP * 0.08, heading, pigment, 0.83, 8 if soft else 11, render_layer)
	var triangles := SurfaceTool.new()
	triangles.begin(Mesh.PRIMITIVE_TRIANGLES)
	var direction_count := 8
	for i in direction_count:
		var angle := lerpf(-half_angle, half_angle, (float(i) + 0.5) / direction_count)
		angle += rng.randf_range(-0.12, 0.12)
		var flat := Vector3(heading.x, 0.0, heading.z / ROOM_DEPTH).normalized().rotated(Vector3.UP, angle)
		var forward := Vector3(flat.x, 0.0, flat.z * ROOM_DEPTH).normalized()
		var reach := maxf(0.0, radius - 0.14) * rng.randf_range(0.66, 0.96)
		var p := origin.move_toward(origin + forward, 0.12)
		p.y = GROUND + 0.01
		var branch := p
		for j in 4:
			var d := forward.rotated(Vector3.UP, rng.randf_range(-0.30, 0.30))
			var q := _floor_end(p, p + d * reach * (0.19 if j == 0 else 0.27))
			if q.distance_squared_to(p) < 0.0001:
				break
			var width := (0.131 - j * 0.031) * rng.randf_range(0.78, 1.36)
			_seam(triangles, p, q, width, pigment)
			if j in [1, 2]:
				branch = q
			if j == 2 and q.distance_to(p) > 0.12:
				var out := d.rotated(Vector3.UP, -0.66 if i % 2 == 1 else 0.62)
				var fork := (out + d * 0.5).normalized() * minf(0.72, reach * 0.28)
				_seam(triangles, branch, _floor_end(branch, branch + fork), width * 0.47, Color("#c5532d"))
			p = q
		var rubble := _floor_end(origin, origin + forward * reach * rng.randf_range(0.45, 0.85))
		if rubble.distance_to(origin) < 0.19:
			continue
		for j in (1 if soft else 2):
			var span := rng.randf_range(0.17, 0.28) if soft else rng.randf_range(0.24, 0.42)
			_emit(rock_mesh, rubble - forward * j * 0.17, forward * rng.randf_range(0.4, 1.45) + Vector3.UP * rng.randf_range(2.95, 4.6),
				Vector3(span * 1.12, span * 1.38, span * 1.29), rng.randf_range(0.41, 0.65), Color("#a37853").lerp(Color("#bca181"), rng.randf()), forward, false, j * 0.041 + reach * 0.012, render_layer)
		_plume(rubble, forward * 0.93, Color("#a87b58"), 1.46, 0.61, 0.59, render_layer)
	var mesh := triangles.commit()
	if mesh != null:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.layers = render_layer
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = fault_shader
		mat.set_shader_parameter("epicenter", Vector2(origin.x, origin.z))
		mat.set_shader_parameter("inv_reach", 1.0 / maxf(radius, 0.05))
		mat.set_shader_parameter("seconds", 0.0)
		node.material_override = mat
		add_child(node)
		scars.append({"node": node, "left": 0.77, "born": clock})
	_lamp(origin + Vector3.UP * 0.32, pigment, 3.35, 3.6, 0.24)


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


func _contact(at: Vector3, heading: Vector3, color: Color, size: float, count: int, render_layer := 1, reflect := true) -> void:
	if reflect:
		_spill(at, heading, color, size * 1.58, 0.25)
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
	if along.is_zero_approx():
		along = Vector3.BACK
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
		if n.mesh == snap_mesh or n.mesh == arc_mesh or n.mesh == shard_mesh:
			var progress := 1.0 - u if slot["inward"] else u
			var pop := 0.38 + 0.76 * smoothstep(0.0, 0.26, progress) - 0.18 * smoothstep(0.26, 1.0, progress)
			# A folding crown follows the ground and impact direction, never the HUD.
			var twist := float(slot["tilt"]) + 0.08 * progress
			n.basis = Basis(Vector3.UP, twist)
			n.scale = (slot["size"] as Vector3) * Vector3(pop * (1.0 - progress * 0.24), 1.0 - progress * 0.84, pop)
			var ink := (slot["color"] as Color).lerp(IVORY, 0.58 * (1.0 - progress))
			ink.a = 0.89 * (1.0 - smoothstep(0.30, 1.0, u)) * (smoothstep(0.0, 0.18, u) if slot["inward"] else 1.0)
			(n.material_override as StandardMaterial3D).albedo_color = ink
			_include_effect_mesh(n)
			continue
		if n.mesh == spill_mesh:
			var swell := 0.74 + 0.26 * smoothstep(0.0, 0.42, u)
			n.scale = (slot["size"] as Vector3) * swell
			var hue: Color = slot["color"]
			(n.material_override as StandardMaterial3D).albedo_color = Color(hue, 0.46 * (1.0 - smoothstep(0.03, 1.0, u)))
			_include_effect_mesh(n)
			continue
		if n.mesh == nut_mesh or n.mesh == slip_mesh:
			_tumble(slot, n, u)
			_include_effect_mesh(n)
			continue
		if n.mesh == bounce_mesh:
			var flight := minf(1.0, u / 0.72)
			var squish := smoothstep(0.63, 0.735, u) - smoothstep(0.75, 0.90, u) * 0.75
			var hop := 4.0 * flight * (1.0 - flight) + sin(maxf(0.0, u - 0.72) * PI / 0.28) * 0.18
			n.position = (slot["at"] as Vector3).lerp(slot["v"], flight * (1.44 - 0.44 * flight))
			var radius := float(slot["size"].x)
			var height := (1.0 - squish * 0.72) * (1.0 + 0.35 * absf(2.0 * flight - 1.0))
			n.position.y = GROUND + radius * (hop * 2.3 + height * 0.46)
			n.scale = (slot["size"] as Vector3) * Vector3(1.0 + squish * 0.43, height, 1.0 + squish * 0.40)
			(n.material_override as StandardMaterial3D).albedo_color = Color(slot["color"], 1.0 - smoothstep(0.78, 1.0, u))
			_include_effect_mesh(n)
			continue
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
			(mesh.material_override as ShaderMaterial).set_shader_parameter("seconds", 0.77 - float(scar["left"]))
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


# One directional pool of bounced light beneath each flash. The room plate
# does not receive the 3D lights, so this low-contrast spill bridges both passes.
func _floor_light() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var a := Vector3.BACK.rotated(Vector3.UP, i * TAU / 10.0)
		var b := Vector3.BACK.rotated(Vector3.UP, (i + 1) * TAU / 10.0)
		surface.set_color(Color.WHITE)
		surface.add_vertex(Vector3.ZERO)
		surface.set_color(Color(1.0, 1.0, 1.0, 0.0))
		surface.add_vertex(a * 0.5)
		surface.add_vertex(b * 0.5)
	return surface.commit()


func _spill(at: Vector3, heading: Vector3, tint: Color, diameter: float, life: float) -> void:
	var floor_at := Vector3(at.x, GROUND, at.z)
	if not _walkable(floor_at):
		return
	var here := Vector2(at.x, at.z)
	var clearance := minf(here.x - bounds.position.x, bounds.end.x - here.x)
	clearance = minf(clearance, minf(here.y - bounds.position.y, bounds.end.y - here.y))
	for obstacle in terrain:
		clearance = minf(clearance, here.distance_to(here.clamp(obstacle.position, obstacle.end)))
	diameter = minf(diameter, clearance * 2.0)
	if diameter < 0.16:
		return
	_emit(spill_mesh, floor_at, Vector3.ZERO, Vector3(0.80, 1.0, 1.0) * diameter, life,
		tint.lerp(IVORY, 0.14), Vector3(heading.x, 0, heading.z), true, 0.0, GROUND_LAYER)


# Little drops leave a squash at ground contact and rebound once, out of
# phase with one another. Their trajectories are clipped before spawning.
func _pop_drops(at: Vector3, heading: Vector3, radius: float, count: int, tint: Color, cone: float) -> void:
	var base := Vector3(heading.x, 0.0, heading.z / ROOM_DEPTH).normalized()
	if base.is_zero_approx():
		base = Vector3.BACK
	for i in count:
		var angle := lerpf(-cone, cone, (i + 0.5 + rng.randf_range(-0.19, 0.19)) / count)
		var d := base.rotated(Vector3.UP, angle) * Vector3(1.0, 0.0, ROOM_DEPTH)
		var reach := radius * rng.randf_range(0.72, 0.91)
		var end := _floor_end(at, at + d * reach)
		if end.distance_squared_to(at) < 0.12:
			continue
		var span := rng.randf_range(0.13, 0.25)
		var from := at.lerp(end, 0.42)
		_emit(bounce_mesh, from, end, Vector3.ONE * span, 0.32 + span * 0.71,
			tint.lerp(IVORY, 0.23 + 0.18 * (i % 3)), d, true, float(i % 3) * 0.017, GROUND_LAYER)


func _squash_drop() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3.UP * 0.58
	var bottom := Vector3.DOWN * 0.46
	for i in 6:
		var a := Vector3.BACK.rotated(Vector3.UP, i * TAU / 6.0) * 0.48
		var b := Vector3.BACK.rotated(Vector3.UP, (i + 1) * TAU / 6.0) * 0.48
		_face(surface, [a, b, top], Color.WHITE if i in [1, 2] else Color("#efddc2"))
		_face(surface, [b, a, bottom], Color("#ae785d") if i in [4, 5] else Color("#d6a578"))
	return surface.commit()


# Folded, asymmetric ridges throw a warm edge over darker side faces.
# The sloped center lives in world space and the tips skim the floor.
func _impact_ridges(points: int, aspect: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points:
		var angle := TAU * float(i) / points
		var axis := Vector3(sin(angle) * aspect, 0.0, cos(angle))
		var tip := axis * (0.43 + 0.10 * sin(float(i) * 4.7) + (0.19 if i == 0 else 0.0))
		var side := axis.cross(Vector3.UP) * (0.48 / points)
		var crest := axis * 0.16 + Vector3.UP * (0.095 + 0.04 * cos(float(i) * 2.9))
		var foot := axis * 0.04
		_face(surface, [foot - side, tip, crest], Color("#af846a"))
		_face(surface, [foot + side, crest, tip], Color("#ffecc7"))
		_face(surface, [foot + side, foot - side, crest], Color("#fff3df"))
		_face(surface, [foot - side, foot + side, Vector3.UP * 0.17], Color.WHITE)
	return surface.commit()


func _accent(at: Vector3, axis: Vector3, tint: Color, mesh: ArrayMesh, size: float, duration: float,
		layer := 1, inward := false) -> void:
	var tilt := atan2(axis.x, axis.z) + rng.randf_range(-0.23, 0.23)
	var slot := _pick(items)
	var node := slot["node"] as MeshInstance3D
	node.mesh = mesh
	node.layers = layer
	node.visible = true
	node.position = at
	var mat := node.material_override as StandardMaterial3D
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	slot.merge({"left": duration, "life": duration, "born": clock, "at": at, "lit": true,
		"color": tint, "size": Vector3.ONE * size, "tilt": tilt, "inward": inward}, true)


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
