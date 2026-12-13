extends RefCounted
## A single perspective exposure of the workings below the orthographic rooms.
## Survey points mark the tops of ledges. Each level has its own height in 3D.
const FINISH := preload("res://scripts/presentation/voxel_dungeon/mine_depths.gdshader")
const FRAME := Vector2i(1280, 720)
const FOCAL := 880.0
const TIE_PITCH := 0.63
const SLATE := Color("#33495b")
const BASALT := Color("#253746")
const TIE := Color("#634431")
const OAK := Color("#463128")
const IRON := Color("#405262")
const RAIL := Color("#536977")
const BRASS := Color("#91603b")
const ORE := Color("#255c65")
const LENS := Color("#f5a045")

enum Surface { ROCK, JOINERY, METAL, CRYSTAL, LIGHT }

var _axes := Basis(Vector3.RIGHT, deg_to_rad(-55.0))
var _random := RandomNumberGenerator.new()
var _blocks: Array[Transform3D] = []
var _paint := PackedColorArray()
var lamps := PackedVector3Array()
var _seams := PackedVector3Array()
var _markers := PackedVector3Array()


func build() -> SubViewport:
	_random.seed = 170683
	_rim()
	_deep_workings()

	var surface := ShaderMaterial.new()
	surface.shader = FINISH
	surface.set_shader_parameter("lamps", lamps)
	surface.set_shader_parameter("seams", _seams)
	surface.set_shader_parameter("markers", _markers)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = BoxMesh.new()
	batch.instance_count = _blocks.size()
	for i in _blocks.size():
		batch.set_instance_transform(i, _blocks[i])
		batch.set_instance_custom_data(i, _paint[i])

	var rock := MultiMeshInstance3D.new()
	rock.name = "OldWorkings"
	rock.multimesh = batch
	rock.material_override = surface
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#081421")
	var camera := Camera3D.new()
	camera.environment = environment
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.basis = _axes
	camera.fov = rad_to_deg(2.0 * atan(FRAME.y * 0.5 / FOCAL))
	camera.far = 260.0
	camera.current = true
	var view := SubViewport.new()
	view.name = "MineDepths"
	view.size = FRAME
	view.world_3d = World3D.new()
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.add_child(rock)
	view.add_child(camera)
	return view


func _at(x: float, y: float, drop: float) -> Vector3:
	var ray := _axes * Vector3(x - FRAME.x * 0.5, FRAME.y * 0.5 - y, -FOCAL)
	return ray * (-drop / ray.y)


func _box(p: Vector3, extent: Vector3, color: Color, frame := Basis.IDENTITY, finish := Surface.ROCK) -> void:
	_blocks.append(Transform3D(frame * Basis.from_scale(extent), p))
	_paint.append(Color(color, float(finish) / Surface.LIGHT))


func _beam(a: Vector3, b: Vector3, width: float, color: Color, finish := Surface.JOINERY) -> void:
	var axis := b - a
	var up := Vector3.RIGHT if absf(axis.normalized().y) > 0.99 else Vector3.UP
	_box((a + b) * 0.5, Vector3(width, width, axis.length()), color, Basis.looking_at(axis, up), finish)


func _deep_workings() -> void:
	# Uneven ranks of broken rock recede towards the vanishing point below the frame.
	for i in 17:
		var lip := _at(i * 86 - 52, _random.randf_range(-68, 38), _random.randf_range(43, 64))
		_crag(lip, Vector2(_random.randf_range(6, 11), _random.randf_range(6, 13)), _random.randf_range(-0.4, 0.4))
	for side: int in [-1, 1]:
		for i in 8:
			var lip := _at(640 + side * _random.randf_range(507, 698), 89 + i * 100, _random.randf_range(45, 63))
			_crag(lip, Vector2(7, 8), _random.randf_range(-0.52, 0.52))
	# Abandoned haul levels, glimpsed between the ribs of the shaft.
	_gallery(_at(136, 514, 41), _at(377, 166, 41), 4)
	_gallery(_at(998, 281, 40), _at(1241, 568, 40), 1)
	_gallery(_at(211, 707, 44), _at(943, 628, 44), 5, true)
	_gallery(_at(524, 86, 41), _at(845, -56, 41), 1)
	_crag(_at(295, 425, 29), Vector2(3.3, 3.9), 0.36, true)
	_crag(_at(1048, 538, 31), Vector2(4.1, 4.7), -0.33)
	_crag(_at(380, 728, 28), Vector2(5.7, 3.5), -0.23)
	_crag(_at(858, 736, 22), Vector2(5.3, 4.0), 0.28)
	# Distant mist continues behind the last visible column.
	_box(Vector3(0, -115, -92), Vector3(340, 1, 180), BASALT)


func _rim() -> void:
	# Leave the silhouette open where the adjoining rooms meet the abyss.
	_crag(_at(54, -42, 21), Vector2(4.9, 5.2), 0.31)
	_crag(_at(356, 29, 22), Vector2(4.4, 4.6), -0.27, true)
	_crag(_at(1068, -40, 20), Vector2(6.4, 6.1), -0.36, true)
	_crag(_at(1301, 75, 24), Vector2(6.9, 6.4), 0.28)
	_crag(_at(-93, 66, 15), Vector2(4.9, 5.1), -0.31)
	_crag(_at(1414, 185, 17), Vector2(5.7, 5.3), 0.14)
	_crag(_at(-97, 506, 14), Vector2(3.8, 3.9), 0.38)
	_crag(_at(1370, 671, 17), Vector2(5.3, 4.9), 0.32)
	_crag(_at(102, 643, 17), Vector2(6.8, 6.8), -0.43)
	_crag(_at(1116, 680, 18), Vector2(6.1, 5.3), 0.29)

	_trestle(_at(-42, 147, 17), _at(236, 265, 17), 1.0)
	_trestle(_at(1336, 283, 19), _at(1094, 463, 19), -1.0, true)
	var start := _at(981, -27, 29)
	var end := _at(795, 88, 29)
	_trestle(start, end, -1.0)
	_wagon(start.lerp(end, 0.66), Basis.looking_at(end - start, Vector3.UP))
	_seam(_at(76, 314, 15), 1.0)
	_seam(_at(1185, 549, 16), 1.03)
	_seam(_at(410, 51, 19), 0.86)


func _crag(lip: Vector3, span: Vector2, turn: float, growth := false) -> void:
	var frame := Basis(Vector3.UP, turn)
	var tone := SLATE.lerp(BASALT, _random.randf())
	var fall := 118.0 + lip.y
	var ledge := 0.42 if lip.y > -34.0 else 0.0
	_box(lip + Vector3.DOWN * (fall + ledge) * 0.5, Vector3(span.x, fall - ledge, span.y), tone, frame)
	if ledge > 0.0:
		_scree(lip, span, frame, tone)
	if growth:
		_lichen(lip + frame.z * span.y * 0.48 - frame.x * span.x * 0.19, frame)
	# Successive fractures break both the skyline and the long vertical faces.
	var ribs := 8 if ledge > 0.0 else 4
	for i in ribs:
		var edge := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / ribs + _random.randf_range(-0.12, 0.12))
		var size := Vector3(span.x * _random.randf_range(0.23, 0.51), fall, span.y * _random.randf_range(0.21, 0.46))
		var p := lip + frame * Vector3(edge.x * span.x * 0.49, -_random.randf_range(0.08, 2.62), edge.z * span.y * 0.49)
		var column := frame.rotated(Vector3.UP, _random.randf_range(-0.13, 0.13))
		var stone := tone.darkened(_random.randf_range(-0.15, 0.26))
		_box(p + Vector3.DOWN * fall * 0.5, size, stone, column)
		var chip := Vector3(size.x * 0.74, _random.randf_range(0.11, 0.53), size.z * 0.81)
		_box(p + Vector3.UP * chip.y * 0.48, chip, stone.lightened(0.025), column)
		var seam := Vector3(size.x * 1.09, _random.randf_range(0.24, 1.4), size.z * 1.11)
		_box(p + Vector3.DOWN * _random.randf_range(1.6, 7.2), seam, stone.darkened(0.16), column)


func _scree(lip: Vector3, span: Vector2, frame: Basis, tone: Color) -> void:
	# A notched crown instead of a single square top. Chips collect along the fault.
	_box(lip + Vector3.DOWN * 0.235, Vector3(span.x * 0.92, 0.47, span.y * 0.68), tone, frame)
	_box(lip + Vector3.DOWN * 0.30, Vector3(span.x * 0.72, 0.42, span.y * 0.96), tone.darkened(0.15), frame)
	for i in 10:
		var along := _random.randf_range(-0.38, 0.38)
		var across := _random.randf_range(0.13, 0.33) * signf(lip.z + 17.0)
		var p := lip + frame * Vector3(along * span.x, -0.015, across * span.y)
		var chip := _random.randf_range(0.16, 0.46) if i % 3 != 0 else _random.randf_range(0.62, 1.08)
		chip *= minf(span.x * 0.28, 1.0)
		var angle := frame.rotated(Vector3.UP, _random.randf_range(-0.25, 0.25))
		_box(p, Vector3(1.29, 0.65, 0.80) * chip, tone.lightened(_random.randf_range(-0.08, 0.059)), angle)


func _lichen(root: Vector3, frame: Basis) -> void:
	# Small mats cling to the lip. A few fronds hang over the fractured edge.
	for stem in 4:
		var p := root + frame.x * (stem - 1.5) * 0.221
		var age := 0.5 + 0.5 * sin(stem * 2.7 + root.x)
		var tint := Color("#38594b").lerp(Color("#738456"), age)
		var reach := 0.32 + age * 0.43
		_box(p - frame.z * reach * 0.39, Vector3(0.194 + age * 0.09, 0.11, reach), tint, frame)
		var length := 2 + floori(age * 6.0)
		for j in length:
			var curl := sin(j * 1.35 + stem + root.y) * 0.087
			var tip := p + frame * Vector3(curl, -0.163 * j, 0.065 + 0.065 * j)
			var leaf := 0.235 - 0.016 * j
			_box(tip, Vector3(leaf, 0.183, leaf), tint.darkened(j * 0.042), frame.rotated(Vector3.UP, curl * 4.0))


func _gallery(a: Vector3, b: Vector3, marker: int, rails := false) -> void:
	var frame := Basis.looking_at(b - a, Vector3.UP)
	var side := frame.x
	_beam(a, b, 1.53, BASALT, Surface.ROCK)
	var ties := ceili(a.distance_to(b) / (0.76 if rails else 0.57))
	for i in ties:
		var p := a.lerp(b, float(i) / ties) + Vector3.UP * 0.81
		var wood := OAK if rails else Color("#3c3834")
		_box(p, Vector3(1.91, 0.12, 0.32 if rails else 0.51), wood, frame, Surface.JOINERY)
	if rails:
		for sign_x: int in [-1, 1]:
			var offset := side * sign_x * 0.54 + Vector3.UP * 0.94
			_beam(a + offset, b + offset, 0.15, RAIL, Surface.METAL)
	var bays := ceili(a.distance_to(b) / 4.9)
	var along := -frame.z
	for i in range(bays + 1):
		var p := a.lerp(b, float(i) / bays)
		_box(p + Vector3.DOWN * 39.0, Vector3(1.22, 77.0, 1.09), BASALT, frame)
		_box(p, Vector3(2.23, 0.74, 1.08), IRON, frame, Surface.METAL)
		_box(p + Vector3.DOWN * 1.1, Vector3(1.51, 0.55, 1.78), SLATE, frame)
		for direction: int in [-1, 1]:
			_beam(p + Vector3.DOWN * 3.2, p + along * direction * 1.92 + Vector3.DOWN * 0.64, 0.36, IRON, Surface.METAL)
			var cleat := p + side * direction * 0.99
			var peg := cleat + Vector3.UP * (1.26 if rails else 1.82)
			_beam(cleat, peg, 0.20, IRON, Surface.METAL)
			if not rails and i < bays:
				var span := (b - a) / bays
				var low := peg + span * 0.5 + Vector3.DOWN * 0.45
				_beam(peg, low, 0.079, RAIL, Surface.METAL)
				_beam(low, peg + span, 0.079, RAIL, Surface.METAL)
		if i == marker:
			var foot := p + side * 0.96
			_beam(foot, foot + Vector3.UP * 2.09, 0.17, OAK)
			_lantern(foot + Vector3.UP * 2.39, false)


func _trestle(a: Vector3, b: Vector3, front: float, with_winch := false) -> void:
	var length := a.distance_to(b)
	var along := (b - a) / length
	var frame := Basis.looking_at(along, Vector3.UP)
	var side := frame.x * front
	_crag(a.lerp(b, 0.12) + Vector3.DOWN * 0.71, Vector2(4.6, 3.5), 0.32 * front)
	# Split ties and two different rail lengths leave a broken, unsupported nose.
	var count := floori(length / TIE_PITCH)
	for i in count:
		if i == count - 6 and front > 0.0:
			continue
		var p := a + along * (i * TIE_PITCH)
		if i == count - 2:
			p += side * 0.49
		var split := i >= count - 2
		var tilt := frame.rotated(Vector3.UP, _random.randf_range(-0.035, 0.035))
		if split:
			tilt = tilt.rotated(along, (i % 2 - 0.5) * 0.55)
		_box(p, Vector3(1.08 if i == count - 2 else 2.14, 0.16, 0.34), TIE.darkened(_random.randf_range(-0.12, 0.18)), tilt, Surface.JOINERY)
		if not split:
			for s: int in [-1, 1]:
				_box(p + side * s * 0.73 + Vector3.UP * 0.11, Vector3(0.095, 0.10, 0.12), BRASS, frame, Surface.METAL)
	for s: int in [-1, 1]:
		var edge := side * (s * 0.59)
		var end := b - along * (1.07 if s > 0 else 1.32)
		var head := edge + Vector3.UP * 0.15
		_beam(a + head, end + head, 0.135, IRON, Surface.METAL)
		_beam(a + head + Vector3.UP * 0.076, end + head + Vector3.UP * 0.076, 0.062, RAIL, Surface.METAL)
		if s < 0:
			var tip := end + head + along * 1.16 + side * 0.065 + Vector3.DOWN * (0.29 if with_winch else 0.81)
			_beam(end + head, tip, 0.132, IRON, Surface.METAL)
			_beam(end + head + Vector3.UP * 0.076, tip + Vector3.UP * 0.069, 0.059, RAIL, Surface.METAL)
		var sill := edge + Vector3.DOWN * 0.26
		_beam(a + sill, b + sill - along * 1.11, 0.35, OAK)
		for reach: float in [0.24, 0.62]:
			var pier := a.lerp(b, reach) + edge
			_beam(pier, pier + Vector3.DOWN * 80.0, 0.37, OAK)
			_beam(pier + Vector3.DOWN * 3.28, pier + Vector3.DOWN * 0.43 + along * 2.05, 0.22, TIE)
			_box(pier + Vector3.DOWN * 0.68, Vector3(0.52, 0.29, 0.55), IRON, frame, Surface.METAL)
		var crossbar := a.lerp(b, 0.62) + edge
		_beam(crossbar + Vector3.DOWN * 0.84, crossbar - edge * 2.0 + Vector3.DOWN * 3.65, 0.14, TIE)
		for n in 3:
			var foot := crossbar + Vector3.DOWN * (3.6 + n * 3.85)
			var back := foot - along * length * 0.38
			_box(foot, Vector3(0.51, 0.25, 0.53), IRON, frame, Surface.METAL)
			_beam(foot, back, 0.22, TIE)
			_beam(foot, back + Vector3.UP * 3.2, 0.19, OAK)
			_beam(back, foot + Vector3.UP * 3.2, 0.164, TIE)
	var lamp_tie := count - 3 if with_winch else roundi(count * 0.74)
	var post := a + along * (lamp_tie * TIE_PITCH) + frame.x * 0.96
	_beam(post, post + Vector3.UP * 0.95, 0.19, OAK)
	_lantern(post + Vector3.UP * 1.23, true)
	var hook := a + along * ((count - 2) * TIE_PITCH) + side * 0.79
	_box(hook, Vector3(0.22, 0.32, 0.25), BRASS, frame, Surface.METAL)
	if with_winch:
		_winch(hook, frame)
	_chain(hook + Vector3.DOWN * 0.10, 27 if with_winch else 17)


func _wagon(at: Vector3, frame: Basis) -> void:
	# An abandoned tub sits just short of the break in the upper line.
	_box(at + Vector3.UP * 0.68, Vector3(1.56, 0.21, 2.05), IRON, frame, Surface.METAL)
	for side: int in [-1, 1]:
		for end: int in [-1, 1]:
			var wheel := at + frame * Vector3(side * 0.59, 0.45, end * 0.65)
			_box(wheel, Vector3(0.17, 0.44, 0.44), IRON, frame, Surface.METAL)
			_box(wheel, Vector3(0.24, 0.19, 0.19), BRASS, frame, Surface.METAL)
			var strap := at + frame * Vector3(side * 0.762, 1.04, end * 0.78)
			_box(strap, Vector3(0.10, 0.76, 0.14), IRON, frame, Surface.METAL)
		for row in 3:
			var rail := at + Vector3.UP * (0.85 + row * 0.22)
			var color := BRASS if row == 2 else TIE
			_box(rail + frame.x * side * 0.69, Vector3(0.129, 0.207, 1.92), color, frame, Surface.JOINERY)
			_box(rail + frame.z * side * 0.91, Vector3(1.42, 0.207, 0.124), color, frame, Surface.JOINERY)
	for i in 8:
		var ore := at + frame * Vector3(0.27 if i % 2 != 0 else -0.27, 1.00, 0.21 * i - 0.74)
		_box(ore, Vector3(0.49, 0.43 + sin(i) * 0.16, 0.45), ORE if i % 3 == 0 else BASALT, frame.rotated(Vector3.UP, i))


func _winch(hook: Vector3, frame: Basis) -> void:
	# The stranded haul chain runs down the outside of the return trestle.
	var hub := hook + Vector3.UP * 0.93
	var bearing := hub + frame.z * 0.21
	_beam(hook + frame.z * 0.21, bearing, 0.23, OAK)
	_beam(hook + frame.z * 1.27, bearing, 0.16, TIE)
	_beam(bearing, hub - frame.z * 0.21, 0.19, BRASS, Surface.METAL)
	for i in 12:
		var spoke := frame.rotated(frame.z, i * TAU / 12.0)
		_box(hub + spoke.y * 0.48, Vector3(0.26, 0.105, 0.145), BRASS if i % 3 == 0 else IRON, spoke, Surface.METAL)
		if i % 2 == 0:
			_box(hub + spoke.y * 0.23, Vector3(0.075, 0.46, 0.094), RAIL, spoke, Surface.METAL)


func _chain(start: Vector3, links: int) -> void:
	for i in links:
		var frame := Basis(Vector3.UP, PI * 0.5 * (i % 2) + 0.31)
		var p := start + Vector3.DOWN * (i * 0.19)
		for sign_x: int in [-1, 1]:
			_box(p + frame.x * sign_x * 0.08, Vector3(0.055, 0.24, 0.055), IRON, frame, Surface.METAL)
			_box(p + Vector3.UP * sign_x * 0.12, Vector3(0.20, 0.053, 0.061), RAIL, frame, Surface.METAL)


func _lantern(p: Vector3, near: bool) -> void:
	if near:
		lamps.append(p)
	else:
		_markers.append(p)
	_box(p, Vector3(0.268, 0.39, 0.268), LENS if near else Color("#dd9955"), Basis.IDENTITY, Surface.LIGHT)
	for s: int in [-1, 1]:
		_box(p + Vector3.UP * s * 0.229, Vector3(0.36, 0.083, 0.36), BRASS, Basis.IDENTITY, Surface.METAL)
		_box(p + Vector3(s * 0.133, 0, 0.116), Vector3(0.038, 0.39, 0.04), OAK, Basis.IDENTITY, Surface.METAL)
	_box(p + Vector3.UP * 0.315, Vector3(0.20, 0.099, 0.20), IRON, Basis.IDENTITY, Surface.METAL)


func _seam(lip: Vector3, scale: float) -> void:
	_crag(lip, Vector2(2.51, 2.29) * scale, 0.37, lip.y > -18.0)
	_seams.append(lip + Vector3.UP * 0.44)
	var tip_color := Color("#78cce2") if lip.x < 0.0 else Color("#8ad8b8")
	for i in range(-3, 4):
		var base := lip + Vector3(i * 0.217, -0.09, _random.randf_range(-0.28, 0.26)) * scale
		var height := scale * (1.61 - absi(i) * 0.32) * _random.randf_range(0.72, 1.13)
		var frame := Basis(Vector3.UP, i * 0.88).rotated(Vector3.BACK, -i * 0.19)
		var width := (0.150 + height * 0.072) * scale
		for j in 4:
			var taper := width * (0.56 if j == 3 else 1.04 - j * 0.055)
			var tone := ORE.lerp(tip_color, 0.088 * j * j)
			_box(base + frame.y * height * (0.125 + j * 0.25), Vector3(taper, height * 0.252, taper), tone, frame, Surface.CRYSTAL)
		var tip := base + frame.y * height
		_box(tip, Vector3(width * 0.32, 0.063, width * 0.30), Color("#abe3d4"), frame, Surface.CRYSTAL)
	for i in 15:
		var size := _random.randf_range(0.10, 0.26) * scale
		var stone := lip + Vector3(_random.randf_range(-0.81, 0.81), 0.022, _random.randf_range(-0.72, 0.72)) * scale
		_box(stone, Vector3(size, size * 0.78, size), SLATE, Basis(Vector3.UP, i))
