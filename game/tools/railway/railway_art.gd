extends "res://tools/station/block_set.gd"
## Native block meshes. Rail tops are at y = 0; travel is along -Z.
const Rail := preload("res://scripts/presentation/voxel_dungeon/mine_railway.gd")
const VEIN := Color("#2ba09e")
const MINT := Color("#66d9d2")
const HEAD := Color("#a7bac1")


func railway() -> Node3D:
	random.seed = 4423
	layer("Track")
	for side in [-1, 1]:
		row(side * 0.62, -0.095, -21, 0.124, 0.154, 60, IRON, STEEL)
		row(side * 0.62, -0.019, -21, 0.17, 0.038, 60, HEAD, STEEL)
		row(side * 0.71, -0.52, -3.0, 0.34, 0.37, 24, BEAM, PLANK)
	for i in range(-11, 68):
		var z := -i * 0.76
		var color := shade(OAK if i % 5 == 0 else BEAM)
		block(Vector3(0, -0.26, z), Vector3(2.27, 0.18, 0.40), color, PLANK, Basis(Vector3.UP, random.randf_range(-0.018, 0.018)))
		for side in [-1, 1]:
			row(side * 0.784, -0.126, z, 0.11, 0.09, 0.15, IRON, STEEL)
			if i % 5 == 0 and i < 20:
				row(side * 0.83, -4.8, z, 0.47, 8.26, 0.56, BEAM, PLANK)
				row(side * 0.83, -0.81, z, 0.59, 0.32, 0.69, IRON, STEEL)
				girder(Vector3(side * 0.83, -2.84, z), Vector3(side * 0.83, -0.62, z - 2.03), 0.24, 0.24, BEAM)
				row(side * 1.135, -0.26, z, 0.09, 0.2, 0.43, IRON, STEEL)
				row(side * 1.196, -0.26, z, 0.037, 0.063, 0.10, Color("#cc7a31"), HAZE)
	_gallery()
	_hoist()
	return pack("Railway")


func _gallery() -> void:
	layer("Ravine")
	for i in range(-9, 8):
		var z := i * 1.92
		var x := random.randf_range(-11.5, -9.4)
		row(x, 0, z, 3.3, 22, 2.18, shade(SHALE, 0.17))
		for j in 4:
			row(x + 1.56, random.randf_range(-6, 6), z + j * 0.48, 1.1, random.randf_range(2, 11), 0.43, shade(SLATE))
		if i % 3 == 1:
			var shelf := Vector3(x + 2.0, 0.22 + i % 2, z)
			block(shelf, Vector3(2.4, 0.82, 1.64), SHALE)
			_ore(shelf + Vector3(0.56, 0.41, 0), 0.87)
	layer("WinchHouse")
	row(-5.92, -1.83, 0, 2.36, 0.48, 34, SHALE)
	row(-5.9, 4.69, 0, 1.1, 0.45, 34, BEAM, PLANK)
	row(-5.3, 4.31, 0, 0.15, 0.17, 34, COPPER, BRONZE)
	row(-6.04, 2.36, 0, 0.26, 0.26, 34, BAND, STEEL)
	for i in range(-3, 4):
		var z := i * 4.9 - 0.25
		row(-5.99, -6.4, z, 1.38, 9, 1.59, SHALE)
		row(-5.86, 1.36, z, 0.42, 6.19, 0.48, BEAM, PLANK)
		row(-5.15, 4.34, z, 1.87, 0.34, 0.42, OAK, PLANK)
		girder(Vector3(-5.66, 3.45, z), Vector3(-5.66, 4.55, z - 1.3), 0.21, 0.21, BEAM)
		for y in [0.09, 2.42, 4.11]:
			row(-5.86, y, z, 0.52, 0.24, 0.56, IRON, STEEL)
			row(-5.56, y, z, 0.12, 0.11, 0.11, BRASS, BRONZE)
		row(-5.48, 3.58, z, 0.057, 1.43, 0.057, INK, STEEL)
		_lamp(Rail.gallery_lamp(i), 0.78)
		if i % 2 == 0:
			crate(Vector3(-5.43, -1.06, z + 1.13), 1.05)
	row(-5.15, 1.38, -4.18, 2.2, 0.46, 0.46, BAND, STEEL)
	chain(Vector3(-3.15, 5.0, -10.32), 8.6)
	# Low service gallery across the far side of the shaft.
	row(4.16, -2.31, -12.39, 2.48, 0.45, 6.75, SHALE)
	for i in 3:
		var z := -10.1 - i * 2.56
		row(3.67, -5.5, z, 0.49, 8.52, 0.49, BEAM, PLANK)
		row(3.67, -1.35, z, 0.61, 0.29, 0.59, BAND, STEEL)
		_lamp(Vector3(3.67, -1.02, z), 0.79)
	row(3.67, -1.65, -12.59, 0.13, 0.15, 5.51, COPPER, BRONZE)
	chain(Vector3(3.67, 5.14, -12.66), 5.96)


func _hoist() -> void:
	var hub := Vector3(-4.44, 1.38, -4.18)
	layer("Hoist", hub)
	for i in 28:
		var axis := Basis(Vector3.RIGHT, i * TAU / 28.0)
		var radial := axis.z
		block(hub + radial * 2.39, Vector3(0.42, 0.568, 0.36), shade(OAK), PLANK, axis)
		block(hub + radial * 2.56, Vector3(0.53, 0.585, 0.117), shade(IRON), STEEL, axis)
		block(hub + radial * 2.71, Vector3(0.40, 0.262, 0.23), shade(COPPER), BRONZE, axis)
		block(hub + radial * 2.38 + Vector3.RIGHT * 0.23, Vector3(0.09, 0.128, 0.122), BRASS, BRONZE, axis)
		block(hub + radial * 0.56, Vector3(0.64, 0.138, 0.135), shade(IRON), STEEL, axis)
		if i % 4 == 0:
			block(hub + radial * 1.37, Vector3(0.32, 0.274, 1.87), shade(BEAM), PLANK, axis)
			block(hub + radial * 2.04, Vector3(0.39, 0.34, 0.26), BAND, STEEL, axis)
			block(hub + radial * 0.54 + Vector3.RIGHT * 0.34, Vector3.ONE * 0.088, BRASS, BRONZE, axis)
	block(hub, Vector3(0.87, 0.76, 0.76), BAND, STEEL)
	block(hub + Vector3.RIGHT * 0.45, Vector3(0.10, 0.55, 0.55), COPPER, BRONZE)
	block(hub + Vector3.RIGHT * 0.57, Vector3(0.24, 0.32, 0.32), IRON, STEEL)


func _lamp(p: Vector3, s: float) -> void:
	block(p, Vector3(0.213, 0.34, 0.213) * s, Color("#ffac48"), LIT)
	block(p, Vector3(0.224, 0.166, 0.224) * s, Color("#ffcf77"), LIT)
	for side in [-1, 1]:
		block(p + Vector3.UP * side * 0.192 * s, Vector3(0.315, 0.075, 0.315) * s, BAND, STEEL)
		block(p + Vector3.UP * side * 0.235 * s, Vector3(0.25, 0.031, 0.25) * s, BRASS, BRONZE)
		for end in [-1, 1]:
			block(p + Vector3(side, 0, end) * 0.125 * s, Vector3(0.036, 0.337, 0.036) * s, IRON, STEEL)
	block(p + Vector3.UP * 0.278 * s, Vector3(0.142, 0.077, 0.142) * s, COPPER, BRONZE)


func _ore(p: Vector3, scale_factor: float) -> void:
	for i in range(-2, 3):
		var h := random.randf_range(0.58, 1.32) * scale_factor
		var foot := p + Vector3(i * 0.18, 0, random.randf_range(-0.23, 0.23)) * scale_factor
		var axis := Basis(Vector3.BACK, -i * 0.12)
		block(foot + axis.y * (h * 0.46), Vector3(0.166 * scale_factor, h, 0.177 * scale_factor), shade(VEIN), ENAMEL, axis)
		block(foot + axis.y * (h * 0.96), Vector3(0.10, 0.059, 0.104) * scale_factor, MINT, LIT, axis)


func tunnel() -> Node3D:
	layer("Bays")
	var span := 2.0 * Rail.BAY
	row(0, -0.81, -1.55, 7.76, 0.87, span, SHALE)
	row(0, 5.26, -1.55, 7.41, 0.57, span, SHALE)
	for side in [-1, 1]:
		row(side * 2.36, -0.34, -1.55, 1.78, 0.14, span, SLATE)
		row(side * 1.61, -0.225, -1.55, 0.147, 0.109, span, IRON, STEEL)
		for height in [0.67, 0.88]:
			row(side * 2.94, height, -Rail.BAY, 0.126, 0.137, span, COPPER, BRONZE)
		for bay in 2:
			var z := -bay * Rail.BAY
			for j in 7:
				row(side * (3.64 + random.randf_range(0, 0.1)), j * 0.81, z, 1.23, 0.802, Rail.BAY - 0.012, shade(SHALE))
			row(side * 2.74, 1.99, z, 0.60, 5.17, 0.53, BEAM, PLANK)
			row(side * 2.74, 0.23, z, 0.76, 1.2, 0.77, SLATE)
			for y in [0.82, 3.61]:
				row(side * 2.74, y, z, 0.75, 0.26, 0.71, IRON, STEEL)
				row(side * 2.74, y, z + 0.37, 0.123, 0.123, 0.051, BRASS, BRONZE)
			girder(Vector3(side * 2.55, 3.14, z), Vector3(side * 1.06, 4.72, z), 0.34, 0.4, OAK)
			for i in 3:
				row(side * (2.27 - i * 0.32), 3.95 + i * 0.32, z, 0.59, 0.35, 0.38, BEAM, PLANK)
			if bay == 0:
				row(side * 2.37, 3.07, z + 0.19, 0.81, 0.125, 0.165, IRON, STEEL)
				chain(Vector3(side * 2.14, 3.0, z + 0.19), 0.32)
				_lamp(Rail.wall_lamp(side), 1.0)
			else:
				row(side * 2.327, 1.32, z, 0.244, 0.78, 0.22, IRON, STEEL)
				row(side * 2.19, 1.32, z, 0.043, 0.36, 0.09, MINT, LIT)
		for i in 5:
			var at := Vector3(side * random.randf_range(1.86, 2.54), -0.21, random.randf_range(-3.03, -0.44))
			block(at, Vector3(0.19, 0.18, 0.23), shade(SLATE), ROCK, Basis(Vector3.UP, i * 0.68))
	for bay in 2:
		row(0, 4.79, -bay * Rail.BAY, 6.29, 0.36, 0.64, BEAM, PLANK)
	layer("Portal")
	for side in [-1, 1]:
		for i in 8:
			row(side * 7.09, i * 1.32 - 3.64, -0.83, 7.13, 1.31, 1.94, shade(SHALE))
		row(side * 3.34, 1.85, 0.31, 0.61, 6.37, 0.60, IRON, STEEL)
		for i in 7:
			row(side * 3.73, 0.14 + i * 0.81, 0.46, 1.27, 0.80, 1.25, shade(SLATE))
		row(side * 3.63, -1.72, 0.36, 2.57, 2.13, 2.04, SHALE)
		row(side * 2.88, 0.06, 0.96, 1.48, 1, 1.12, SLATE)
		row(side * 2.88, 0.55, 0.96, 1.58, 0.18, 1.2, SHALE)
		_ore(Vector3(side * 2.86, 0.64, 0.97), 1.0)
		_ore(Vector3(side * 4.27, -0.65, 0.48), 1.35)
	row(0, 5.28, 0.2, 7.89, 0.58, 1.4, shade(SLATE))
	return pack("Tunnel")


func cart() -> Node3D:
	layer("Body")
	row(0, 0.40, 0, 1.53, 0.15, 1.88, BAND, STEEL)
	for i in range(-3, 4):
		row(i * 0.204, Rail.DECK_Y - 0.026, 0, 0.2, 0.052, 1.82, shade(BEAM).darkened(0.14), PLANK)
	for i in 4:
		var y := 0.58 + i * 0.16
		for side in [-1, 1]:
			row(side * (0.71 + i * 0.023), y, 0, 0.092, 0.155, 1.82 + i * 0.04, shade(OAK), PLANK)
			row(0, y, side * (0.89 + i * 0.018), 1.43 + i * 0.04, 0.155, 0.085, shade(OAK), PLANK)
	for side in [-1, 1]:
		row(side * 0.79, 1.16, 0, 0.15, 0.13, 2.06, IRON, STEEL)
		row(0, 1.16, side * 0.97, 1.64, 0.13, 0.13, IRON, STEEL)
		row(side * 0.79, 0.46, 0, 0.126, 0.15, 2.012, IRON, STEEL)
		row(0, 0.28, side * 0.60, 1.49, 0.13, 0.13, BAND, STEEL)
		row(side * 0.794, 0.8, 0, 0.103, 0.68, 0.396, IRON, STEEL)
		for end in [-1, 1]:
			row(side * 0.775, 0.82, end * 0.94, 0.15, 0.64, 0.17, BAND, STEEL)
			row(side * 0.79, 1.16, end * 0.97, 0.181, 0.177, 0.18, COPPER, BRONZE)
			for h in [0.61, 1.02]:
				row(side * 0.841, h, end * 1.011, 0.084, 0.084, 0.089, BRASS, BRONZE)
				row(side * 0.849, h, end * 0.146, 0.041, 0.044, 0.045, BRASS, BRONZE)
			row(side * 0.77, 0.43, end * 0.60, 0.164, 0.19, 0.29, IRON, STEEL)
		for i in range(-2, 3):
			row(side * 0.868, 0.816 + 0.067 * i, 0, 0.055, 0.067, 0.32 - absi(i) * 0.11, BRASS, BRONZE)
		row(side * 0.906, 0.816, 0, 0.035, 0.082, 0.082, Color("#ffb441"), LIT)
	_lamp(Rail.CART_LAMP, 1.03)
	row(0.59, 1.465, -1.02, 0.083, 0.082, 0.47, BAND, STEEL)
	row(0.59, 1.36, -0.88, 0.081, 0.28, 0.092, BAND, STEEL)
	row(0.59, 1.286, -1.19, 0.065, 0.29, 0.067, BRASS, BRONZE)
	row(0, 0.815, 0.978, 0.56, 0.50, 0.11, IRON, STEEL)
	for i in range(-2, 3):
		row(0, 0.81 + 0.066 * i, 1.046, 0.36 - absi(i) * 0.118, 0.066, 0.041, BRASS, BRONZE)
	row(0, 0.81, 1.075, 0.101, 0.093, 0.04, Color("#ffb441"), LIT)
	for side in [-1, 1]:
		row(side * 0.456, 0.583, 0.999, 0.25, 0.13, 0.085, BAND, STEEL)
		row(side * 0.456, 0.583, 1.044, 0.112, 0.046, 0.041, COPPER, BRONZE)
	_wheel()
	var model := pack("Trolley")
	var wheel := model.get_node("Wheel") as MeshInstance3D
	for i in 4:
		var part: MeshInstance3D = wheel if i == 0 else wheel.duplicate()
		if i > 0:
			part.name = "Wheel%d" % i
			model.add_child(part)
			part.owner = model
		part.position = Vector3(0.66 if i % 2 else -0.66, Rail.WHEEL_RADIUS, 0.6 if i < 2 else -0.6)
	return model


func _wheel() -> void:
	var pivot := Vector3(3, 0.35, 0)
	layer("Wheel", pivot)
	for i in 12:
		var axis := Basis(Vector3.RIGHT, i * TAU / 12.0)
		block(pivot + axis.y * 0.22, Vector3(0.196, 0.08, 0.14), shade(SLATE), STEEL, axis)
		block(pivot + axis.y * 0.15, Vector3(0.177, 0.088, 0.102), BAND, STEEL, axis)
		if i % 3 == 0:
			block(pivot + axis.y * 0.134, Vector3(0.205, 0.048, 0.047), BRASS, BRONZE, axis)
	block(pivot, Vector3(0.242, 0.21, 0.21), IRON, STEEL)
	block(pivot, Vector3(0.294, 0.139, 0.139), COPPER, BRONZE)
	block(pivot, Vector3(0.33, 0.071, 0.071), BRASS, BRONZE)
