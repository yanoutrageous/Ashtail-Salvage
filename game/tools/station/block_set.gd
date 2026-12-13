extends RefCounted
## Offline building blocks for the mine. Only the batched meshes and their
## pivots are shipped to the renderer. No voxel traversal during play.
const FINISH := preload("res://scripts/presentation/station/block_finish.gdshader")
enum { ROCK, PLANK, STEEL, BRONZE, LEAF, ENAMEL, LIT, HAZE }
const SLATE := Color("#495566")
const SHALE := Color("#354354")
const STONE := Color("#69757d")
const INK := Color("#202b36")
const GAP := Color("#191f2c")
const OAK := Color("#985436")
const BEAM := Color("#673922")
const HONEY := Color("#ca7c41")
const IRON := Color("#394352")
const BAND := Color("#272e39")
const BRASS := Color("#d49848")
const COPPER := Color("#ad5a2e")
const VERDIGRIS := Color("#256069")
const LIME := Color("#89a735")
const FOREST := Color("#285239")
const MOSS := Color("#547b2b")
const FROST := Color("#83b8bd")
const WHEAT := Color("#ffce73")
const WICK := Color("#fff3c0")

# Sparse dressing outside this work volume is lit by the sky alone.
const GRID := Vector3i(224, 120, 176)
const OFFSET := Vector3i(112, 36, 126)
const STEP := 0.085
var solid := PackedByteArray()
var random := RandomNumberGenerator.new()
var voxels: Array[Array] = []
var pivots := {}
var part := "Masonry"
var cube := BoxMesh.new().get_mesh_arrays()
var material := ShaderMaterial.new()


func _init() -> void:
	random.seed = 42827
	material.shader = FINISH
	solid.resize(GRID.x * GRID.y * GRID.z)


func layer(id: String, pivot := Vector3.ZERO) -> void:
	part = id
	pivots[id] = pivot


func shade(color: Color, delta := 0.09) -> Color:
	var value := random.randf_range(-delta, delta)
	return color.lerp(Color.WHITE, value * 0.64) if value > 0 else color.darkened(-value)


func row(x: float, y: float, z: float, w: float, h: float, d: float, color: Color, kind := ROCK, basis := Basis.IDENTITY) -> void:
	block(Vector3(x, y, z), Vector3(w, h, d), color, kind, basis)


func block(p: Vector3, size: Vector3, color: Color, kind := ROCK, basis := Basis.IDENTITY) -> void:
	assert(size.x > 0.0 and size.y > 0.0 and size.z > 0.0)
	voxels.append([part, p, size, color, kind, basis])
	if kind in [LIT, HAZE] or basis != Basis.IDENTITY:
		return
	var lo := Vector3i(((p - size * 0.5) / STEP).ceil()) + OFFSET
	var hi := Vector3i(((p + size * 0.5) / STEP).floor()) + OFFSET
	for z in range(maxi(lo.z, 0), mini(hi.z + 1, GRID.z)):
		for y in range(maxi(lo.y, 0), mini(hi.y + 1, GRID.y)):
			var index := (z * GRID.y + y) * GRID.x
			for x in range(maxi(lo.x, 0), mini(hi.x + 1, GRID.x)):
				solid[index + x] = 1


func _occupied(p: Vector3) -> int:
	var c := Vector3i((p / STEP).round()) + OFFSET
	if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= GRID.x or c.y >= GRID.y or c.z >= GRID.z:
		return 0
	return solid[(c.z * GRID.y + c.y) * GRID.x + c.x]


# Sample only in front of the face, towards both edges and the outside corner.
# Keep a small sky contribution even where both sides are surrounded.
func _skylight(point: Vector3, normal: Vector3, u: Vector3, v: Vector3) -> float:
	var light := 1.0 + normal.y * 0.052
	for dist: float in [0.072, 0.21]:
		var eye := point + normal * dist
		var sides := _occupied(eye + u * dist) + _occupied(eye + v * dist)
		var count := 3 if sides == 2 else sides + _occupied(eye + (u + v) * dist)
		light -= count * (0.078 if dist < 0.1 else 0.052)
	return light


func _stamp(surface: SurfaceTool, start: int, data: Array) -> void:
	var p: Vector3 = data[1]
	var size: Vector3 = data[2]
	var base: Color = data[3]
	var kind: int = data[4]
	var axes: Basis = data[5]
	var offset: Vector3 = pivots.get(data[0], Vector3.ZERO)
	var points: PackedVector3Array = cube[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = cube[Mesh.ARRAY_NORMAL]
	for i in points.size():
		var corner := points[i]
		var axis := normals[i].abs().max_axis_index()
		var a := (axis + 1) % 3
		var b := (axis + 2) % 3
		var here := p + axes * (corner * size)
		var n := axes * normals[i]
		var light := 1.0
		if kind < LIT and here.z > -10.2:
			light = _skylight(here, n, axes[a] * signf(corner[a]), axes[b] * signf(corner[b]))
		surface.set_normal(n)
		surface.set_uv(Vector2(corner[a], corner[b]) + Vector2(0.5, 0.5))
		surface.set_uv2(Vector2(size[a], size[b]))
		surface.set_color(Color(base.r * light, base.g * light, base.b * light, float(kind) / 8.0))
		surface.add_vertex(here - offset)
	for idx: int in cube[Mesh.ARRAY_INDEX]:
		surface.add_index(start + idx)


func pack(title: String) -> Node3D:
	var parent := Node3D.new()
	parent.name = title
	var surfaces := {}
	var counts := {}
	for v in voxels:
		var key: String = v[0]
		if not surfaces.has(key):
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			s.set_material(material)
			surfaces[key] = s
			counts[key] = 0
		_stamp(surfaces[key], counts[key], v)
		counts[key] += cube[Mesh.ARRAY_VERTEX].size()
	for key: String in surfaces:
		var mesh := MeshInstance3D.new()
		mesh.name = key
		mesh.position = pivots.get(key, Vector3.ZERO)
		mesh.mesh = surfaces[key].commit()
		parent.add_child(mesh)
		mesh.owner = parent
	print(title, " blocks=", voxels.size(), " batches=", surfaces.size())
	return parent


# A patch grows out of the cracks between paving stones. The base, stems
# and petal steps are separate volumes, so the bed also reads in silhouette.
func groundcover(p: Vector3, span: float, blossom: int) -> void:
	var base := FOREST.lerp(MOSS, random.randf())
	block(p, Vector3(span * 1.21, 0.052, span * 0.87), shade(base), LEAF)
	for i in 7:
		var q := p + Vector3(random.randf_range(-0.5, 0.5), 0.0, random.randf_range(-0.37, 0.37)) * span
		var scale := random.randf_range(0.12, 0.29) * span
		var axis := Basis(Vector3.BACK, random.randf_range(-0.61, 0.61))
		var h := scale * random.randf_range(0.72, 1.81)
		var tint := base.lerp(LIME, random.randf_range(0.22, 0.65))
		block(q + Vector3.UP * h * 0.39, Vector3(scale, h, scale), shade(tint, 0.12), LEAF, axis)
		if i % 2 == 0:
			var tip := q + axis.y * h * 0.8
			block(tip, Vector3(scale * 0.77, 0.047, scale * 0.79), shade(LIME, 0.116), LEAF, axis)
	if blossom < 1:
		return
	var h := random.randf_range(0.18, 0.355)
	var head := p + Vector3.UP * h
	block(p + Vector3.UP * h * 0.5, Vector3(0.03, h, 0.03), MOSS, LEAF)
	if blossom == 3:
		for j in 4:
			var w := 0.087 - j * 0.014
			var petal := Color("#9d53cf").lerp(Color("#f6b1ee"), j * 0.26)
			block(head + Vector3(0.026 * (j % 2), j * 0.054, 0), Vector3(w, 0.057, w), petal, LEAF)
		return
	var petals := WICK if blossom == 1 else Color("#ffad2f")
	for i in 4:
		var step := Vector3(cos(i * PI * 0.5), 0.0, sin(i * PI * 0.5))
		block(head + step * 0.048, Vector3(0.058, 0.047, 0.055), petals, LEAF)
	block(head + Vector3.UP * 0.026, Vector3(0.05, 0.066, 0.053), BRASS if blossom == 1 else OAK, LEAF)


func girder(start: Vector3, end: Vector3, width: float, depth: float, color: Color, kind := PLANK) -> void:
	var axis := start.direction_to(end)
	var out := Vector3.FORWARD if absf(axis.z) < 0.95 else Vector3.RIGHT
	var side := axis.cross(out).normalized()
	block((start + end) * 0.5, Vector3(width, start.distance_to(end), depth), color,
		kind, Basis(side, axis, side.cross(axis)))


func crate(center: Vector3, wide: float) -> void:
	var s := wide
	for i in 5:
		block(center + Vector3((i - 2) * s * 0.179, 0, 0), Vector3(0.172, 0.95, 0.91) * s, shade(OAK), PLANK)
	for side in [-1, 1]:
		block(center + Vector3(0, side * 0.413, 0), Vector3(1, 0.154, 0.99) * s, HONEY, PLANK)
		block(center + Vector3(side * 0.424, 0, 0), Vector3(0.116, 0.74, 0.98) * s, BEAM, PLANK)
		for y in [-1, 1]:
			var corner := center + Vector3(0.403 * side, 0.41 * y, 0) * s
			block(corner, Vector3(0.205, 0.175, 1.024) * s, IRON, STEEL)
			block(corner + Vector3.BACK * 0.517 * s, Vector3(0.057, 0.057, 0.055) * s, BRASS, BRONZE)
	block(center + Vector3.BACK * s * 0.47, Vector3(0.128, 0.90, 0.058) * s, shade(HONEY), PLANK, Basis(Vector3.BACK, PI / 4))


func chain(at: Vector3, length: float) -> void:
	var links := maxi(1, roundi(length / 0.128))
	var h := length / links
	for i in links:
		var p := at - Vector3.UP * h * (i + 0.5)
		if i % 2 == 0:
			for sign_x in [-1, 1]:
				block(p + Vector3.RIGHT * sign_x * 0.04, Vector3(0.032, h * 1.13, 0.046), IRON, STEEL)
				block(p + Vector3.UP * sign_x * h * 0.58, Vector3(0.092, 0.037, 0.05), BAND, STEEL)
		else:
			block(p, Vector3(0.042, h * 1.24, 0.094), STONE, STEEL)


func lantern(p: Vector3, scale_factor := 1.0) -> void:
	var s := scale_factor
	block(p, Vector3(0.22, 0.34, 0.22) * s, WICK, LIT)
	for y in [-1, 1]:
		block(p + Vector3.UP * y * s * 0.185, Vector3(0.34, 0.072, 0.34) * s, BAND, STEEL)
		block(p + Vector3.UP * y * s * 0.226, Vector3(0.257, 0.036, 0.257) * s, BRASS, BRONZE)
		for x in [-1, 1]:
			block(p + Vector3(x, 0, y) * 0.126 * s, Vector3(0.04, 0.34, 0.04) * s, IRON, STEEL)
	block(p + Vector3.UP * s * 0.278, Vector3(0.14, 0.078, 0.14) * s, BEAM, PLANK)
	block(p, Vector3(0.272, 0.028, 0.27) * s, COPPER, BRONZE)

