extends "res://tools/station/block_set.gd"
## The upper loading platform at the dispatch desk. Look across the chasm
## towards a second iron bridge and a wall of distant signal windows.

func build() -> Node3D:
	layer("Chasm")
	for j in 2:
		for k in 38:
			var x := -13.87 + k * 0.751 + j * 0.22
			var z := -14.1 + j * 3.72 + random.randf_range(-0.81, 0.84)
			row(x, 1.47, z, 0.972, 19, 0.882, shade(INK))
			for i in 6:
				var y := random.randf_range(-6.57, 8.36)
				row(x, y, z + 0.682, 0.618, 1.56, 0.77, shade(SHALE))
	layer("Crossing")
	for k in 9:
		var x := 2.27 * (k - 4)
		row(x, 1.44, -7.35, 2.28, 0.222, 1.13, BAND, STEEL)
		row(x, 1.83, -6.804, 2.282, 0.089, 0.107, IRON, STEEL)
		row(x, 1.652, -6.784, 0.114, 0.50, 0.147, IRON, STEEL)
		row(x, -2.81, -7.442, 0.402, 8.44, 0.87, IRON, STEEL)
		for sign_x in [-1, 1]:
			girder(Vector3(x, 0.29, -7.38), Vector3(x + sign_x * 1.24, 1.35, -7.38), 0.19, 0.671, IRON, STEEL)
		if k % 2 == 0:
			row(x, 2.125, -6.757, 0.163, 0.762, 0.18, IRON, STEEL)
			lantern(Vector3(x, 2.541, -6.733), 0.523)
	layer("Loading")
	_loading_dock()
	_countershaft()
	_winding_wheel()
	return pack("Outfitter")


func _loading_dock() -> void:
	# Center at -4.20, top at zero.
	for level in 8:
		for k in 6:
			row(-5.546 + k * 0.569, -0.183 - level * 0.351, 0.162, 0.557, 0.341, 2.58, shade(SLATE, 0.134))
	for k in 6:
		row(-5.52 + k * 0.565, -0.061, 0.185, 0.551, 0.112, 2.63, shade(STONE))
	for i in 5:
		for j in 5:
			row(-5.552 + j * 0.579, -0.37 - 0.226 * i, 1.627 + i * 0.345, 0.557, 0.214, 0.335, shade(STONE.lerp(SHALE, i * 0.186)))
	row(-4.284, -0.17, 1.421, 3.25, 0.21, 0.212, BEAM, PLANK)
	for x: float in [-5.49, -2.938]:
		row(x, -0.15, 1.46, 0.216, 0.246, 0.247, IRON, STEEL)
		row(x, -0.15, 1.588, 0.067, 0.067, 0.061, BRASS, BRONZE)
	for k in 2:
		var x := -5.422 + k * 2.42
		row(x, 1.987, -1.462, 0.282, 5.3, 0.34, shade(OAK), PLANK)
		for y: float in [0.041, 0.279, 2.762, 4.053]:
			row(x, y, -1.445, 0.361, 0.166, 0.408, IRON, STEEL)
			row(x, y, -1.219, 0.065, 0.071, 0.07, BRASS, BRONZE)
		var dx := 0.87 if k == 0 else -0.87
		girder(Vector3(x, 2.692, -1.513), Vector3(x + dx, 3.611, -1.494), 0.18, 0.23, BEAM)
	row(-3.792, 3.689, -1.462, 5.813, 0.252, 0.369, shade(OAK), PLANK)
	row(-4.231, 0.624, -1.312, 2.456, 0.128, 0.182, BEAM, PLANK)
	for i in 7:
		row(-5.241 + 0.346 * i, 0.266, -1.323, 0.059, 0.786, 0.078, IRON, STEEL)
	chain(Vector3(-3.324, 3.549, -1.06), 0.71)
	lantern(Vector3(-3.324, 2.546, -1.06), 1.166)
	crate(Vector3(-3.182, 0.298, -0.66), 0.612)
	crate(Vector3(-5.302, 0.337, -0.54), 0.707)
	for j in 32:
		var center := Vector3(-5.673 + j % 4 * 0.165, -1.371 + floorf(j / 4.0) * 0.272, 1.883)
		block(center, Vector3(0.226, 0.268, 0.32) * random.randf_range(0.95, 1.4), shade(SHALE))
	for i in 5:
		var step_x := -5.56 + 0.123 * i
		var height: float = [0.319, 0.563, 0.449, 0.281, 0.366][i]
		var lean := Basis(Vector3.BACK, 0.45 - i * 0.235)
		var foot := Vector3(step_x, 0.532, 1.853 + sin(i * 2.74) * 0.071)
		var color := Color("#298fa1").lerp(VERDIGRIS, i * 0.159)
		block(foot + lean.y * height * 0.46, Vector3(0.137, height, 0.117), shade(color), ENAMEL, lean)
		block(foot + lean.y * height * 0.925, Vector3(0.109, 0.061, 0.109), FROST, ENAMEL, lean)
		block(foot + lean.y * height, Vector3(0.062, 0.037, 0.074), FROST, LIT, lean)
	for i in 7:
		var p := Vector3(-5.811 + i * 0.132, 0.498 + cos(i) * 0.061, 2.019)
		block(p, Vector3(0.19, 0.211, 0.26), shade(SLATE))
	# Modest rail break and a section of exposed pipe beside the stairs.
	for k in 3:
		var p := Vector3(-2.812, -0.278 - 0.446 * k, 1.471 + 0.697 * k)
		block(p, Vector3(0.19, 0.876, 0.183), shade(BEAM), PLANK)
		block(p + Vector3.UP * 0.402, Vector3(0.221, 0.136, 0.21), IRON, STEEL)
		block(p + Vector3.UP * 0.482, Vector3(0.148, 0.051, 0.136), BRASS, BRONZE)
	girder(Vector3(-2.812, 0.098, 1.445), Vector3(-2.812, -0.814, 2.901), 0.112, 0.111, COPPER, BRONZE)


func _countershaft() -> void:
	for i in 9:
		var p := Vector3(4.932 - 0.55 * i, 4.208, 0.432)
		block(p, Vector3(0.523, 0.272, 0.438), shade(SLATE))
	for i in 14:
		var p := Vector3(5.002, 3.996 - 0.361 * i, -0.083)
		block(p, Vector3(0.786, 0.346, 0.463), shade(SHALE))
	row(4.911, 1.19, 0.385, 0.314, 7.39, 0.34, BEAM, PLANK)
	for j in 2:
		row(4.673 + j * 0.658, 1.27, 0.671, 0.14, 7.46, 0.146, COPPER, BRONZE)
		for k in 8:
			row(4.673 + j * 0.658, -1.41 + k * 0.787, 0.661, 0.22, 0.178, 0.233, IRON, STEEL)
	girder(Vector3(4.936, 2.16, 0.27), Vector3(3.17, 4.11, 0.27), 0.271, 0.47, BEAM)
	row(3.31, 4.062, 0.443, 4.54, 0.264, 0.49, OAK, PLANK)
	for i in 6:
		row(2.272, -0.721 + i * 0.25, -2.246, 2.66, 0.19, 2.621, shade(IRON), STEEL)
	chain(Vector3(4.998, 4.146, 0.97), 1.194)
	lantern(Vector3(4.998, 2.651, 0.97), 0.939)
	for i in 7:
		row(4.688 - i * 0.47, -1.156, 1.606, 0.452, 1.176, 1.462, shade(INK))
	for i in 5:
		var x := 4.744 - i * 0.482
		row(x, -0.655, 1.23, 0.493, 0.213, 0.549, shade(SLATE))
		block(Vector3(x, -0.192, 1.368), Vector3(0.171, 0.982, 0.145), shade(VERDIGRIS), ENAMEL, Basis(Vector3.BACK, random.randf_range(-0.29, 0.29)))

func _winding_wheel() -> void:
	var hub := Vector3(-4.464, 1.467, -3.44)
	for i in 8:
		var z := -4.21 + 0.269 * i
		row(-4.467, 1.467, z, 0.23, 0.223, 0.257, IRON, STEEL)
	for side in [-1, 1]:
		row(-4.456 + 0.952 * side, 0.952, -3.814, 0.107, 5.219, 0.102, COPPER, BRONZE)
		row(-4.456 + 1.15 * side, 0.75, -3.906, 0.184, 5.618, 0.27, BEAM, PLANK)
	girder(Vector3(-5.52, -0.176, -3.92), Vector3(-3.37, 2.438, -3.92), 0.186, 0.186, BEAM)
	layer("WindingWheel", hub)
	for i in 36:
		var t := PI * i / 18.0
		var radius := Vector3(cos(t), sin(t), 0)
		var basis := Basis(Vector3.BACK, t)
		block(hub + 0.289 * radius, Vector3(0.22, 0.076, 0.27), shade(IRON), STEEL, basis)
		block(hub + 0.947 * radius, Vector3(0.169, 0.177, 0.241), shade(OAK), PLANK, basis)
		block(hub + 1.063 * radius, Vector3(0.072, 0.187, 0.295), shade(IRON), STEEL, basis)
		if i % 2 == 0:
			block(hub + 1.155 * radius, Vector3(0.134, 0.126, 0.211), shade(COPPER), BRONZE, basis)
			block(hub + radius * 0.947 + Vector3.BACK * 0.163, Vector3(0.057, 0.063, 0.056), BRASS, BRONZE, basis)
		if i % 6 == 0:
			block(hub + radius * 0.61, Vector3(0.53, 0.132, 0.21), BEAM, PLANK, basis)
