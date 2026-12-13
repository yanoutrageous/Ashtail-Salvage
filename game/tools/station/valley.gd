extends "res://tools/station/block_set.gd"
## A distant company town, seen from the yard and the outbound bridge.
const PALE := Color("#dfcaa5")
const BLUE := Color("#35628e")
const CLIFF := Color("#566b76")
const PINE := Color("#276353")


func build() -> Node3D:
	layer("Divide")
	for depth in 3:
		var z := -62.0 - depth * 19.0
		for i in range(-20, 21):
			var x := 3.5 * i
			var h := 3 + depth * 3.54 + 4.9 * sin(i * 0.81 + depth * 2.8) + random.randf_range(-1.8, 1.8)
			h = maxf(h, -2.6)
			var grey := Color("#608698").lerp(Color("#8ea4af"), 0.32 * depth)
			row(x, h - 11, z, 3.55, 22.0, 8.5, shade(grey))
			if h > 9:
				row(x, h, z, 3.605, 1.683, 8.58, Color("#cfe3ed"))
	layer("Hillside")
	for j in 7:
		var z := -39.0 + j * 3.96
		for i in range(-15, 16):
			var x := i * 2.26
			var top := -2.0 + 2.9 * cos(x * 0.378 - j * 1.260) - j * 1.64 + random.randf_range(-1, 1)
			if j < 3 and absf(x) < 6.72:
				top = 0.78 - j * 0.43
			elif j < 5 and absf(x) < 8.0:
				top = -0.79 - (j - 3) * 1.63 - absf(x) * 0.229 + random.randf_range(-0.86, 0.0)
			if j == 3 and x > 0.0:
				top -= 1.5
			var p := Vector3(x, top, z)
			block(p + Vector3.DOWN * 8.83, Vector3(2.27, 17.77, 4.02), shade(CLIFF))
			block(p, Vector3(2.28, 0.646, 4.04), shade(MOSS, 0.177), LEAF)
			# The west portal lines up with the bridge outside the lift.
			if (j < 2 and absf(x) < 5.66) or (j < 4 and absf(x) < 2.45):
				continue
			for rib in 3:
				var h := random.randf_range(0.76, 2.45)
				var ledge := p + Vector3((rib - 1) * 0.716, -h * 0.45, 2.19)
				block(ledge, Vector3(0.763, h, random.randf_range(0.59, 1.25)), shade(CLIFF.lerp(SLATE, random.randf())), ROCK)
				block(ledge + Vector3.UP * (h * 0.5), Vector3(0.798, 0.256, 0.69), shade(MOSS), LEAF)
			if j >= 4 and absf(x) > 15.0:
				continue
			for k in 3:
				var root := p + Vector3(random.randf_range(-0.82, 0.82), 0.27, random.randf_range(-1.54, 1.54))
				_pine(root, random.randf_range(0.68, 2.43))
	layer("Depot")
	row(0, 2.01, -37.3, 7.14, 2.436, 3.91, PALE)
	for i in 7:
		row(0, 3.34 + i * 0.226, -37.3, 7.84 - i * 0.38, 0.26, 4.53 - i * 0.574, shade(BLUE))
	for j in 2:
		for i in 10:
			row(-3.06 + i * 0.688, j * 0.83 + 1.837, -35.34, 0.209, 0.46, 0.083, INK)
	_tower(Vector3(0.22, 0.83, -36.1), 1.22)
	_tower(Vector3(-3.40, 0.88, -35.71), 0.84)
	_tower(Vector3(3.52, 0.88, -35.71), 0.74)
	_tower(Vector3(-1.624, 0.83, -37.92), 1.01)
	for i in 13:
		var p := Vector3(-6.1 + i * 1.027, 1.19, -34.129)
		if i == 6:
			block(p + Vector3.UP * 1.14, Vector3(1.18, 0.281, 1.22), STONE)
			block(p + Vector3.UP * 0.38, Vector3(1.0, 1.42, 0.67), INK)
			continue
		block(p, Vector3(1.048, 0.996, 1.18), shade(STONE))
		block(p + Vector3.UP * 0.54, Vector3(0.625, 0.343, 1.03), shade(PALE))
	for side in [-1, 1]:
		row(side * 0.832, 1.764, -34.13, 0.783, 1.681, 1.357, PALE)
		row(side * 0.832, 2.634, -34.13, 0.897, 0.163, 1.436, BLUE)
		row(side * 0.832, 2.209, -33.39, 0.423, 0.581, 0.083, Color("#be4121"))
		row(side * 0.832, 2.214, -33.33, 0.176, 0.11, 0.063, BRASS)
	for i in 6:
		var p := Vector3(4.03 + 0.298 * i, -0.3 - random.randf_range(0.06, 0.689), -28.90 + i * 0.08)
		block(p + Vector3.DOWN * 5.62, Vector3(0.31, 11.22, 1.11), shade(Color("#63beda"), 0.18), ENAMEL)
		block(p + Vector3.FORWARD * 0.71, Vector3(0.34, 0.379, 1.984), shade(FROST), ENAMEL)
		for j in 4:
			block(p + Vector3(0, -random.randf_range(0.0, 6.74), 0.56), Vector3(0.23, 0.59, 0.094), FROST, HAZE)
	layer("Aqueduct")
	for i in range(-9, 10):
		var p := Vector3(i * 3.20, -2.89, -23.51)
		block(p, Vector3(3.22, 0.554, 2.14), STONE)
		block(p + Vector3.UP * 0.22, Vector3(3.22, 0.16, 2.264), PALE)
		for k in 4:
			block(p - Vector3.UP * (0.31 + k * 0.24), Vector3(2.66 - k * 0.546, 0.26, 2.02), shade(CLIFF))
		block(p - Vector3.UP * 7.4, Vector3(0.888, 12.92, 1.882), CLIFF)
	layer("Clouds")
	for i in 21:
		var p := Vector3(random.randf_range(-66.0, 60.0), random.randf_range(7.8, 16.9), random.randf_range(-69, -52))
		for j in 5:
			var w := random.randf_range(4.89, 8.64)
			block(p + Vector3((j - 2) * 3.67, 1.65 * sin(j * 0.91), 0), Vector3(w, w * 0.39, 4.74), Color("#fff5dc"), HAZE)
	return pack("Valley")


func _pine(p: Vector3, h: float) -> void:
	block(p + Vector3.UP * h * 0.346, Vector3(0.162, 0.72, 0.162) * h, BEAM)
	for j in 4:
		var span := h * (0.536 - j * 0.114)
		var color := PINE.lerp(MOSS, 0.074 * j)
		block(p + Vector3.UP * h * (0.414 + j * 0.183), Vector3(span, h * 0.26, span), shade(color), LEAF)


func _tower(p: Vector3, s: float) -> void:
	block(p + Vector3.UP * 1.856 * s, Vector3(1.395, 3.73, 1.404) * s, shade(PALE))
	for j in 3:
		block(p + Vector3.UP * (3.549 - j * 0.825) * s, Vector3(1.494, 0.114, 1.499) * s, STONE)
		for k in [-1, 1]:
			block(p + Vector3(k * 0.324, 3.244 - j * 0.84, 0.714) * s, Vector3(0.168, 0.415, 0.12) * s, INK)
	for i in 10:
		var width := 1.77 - 0.172 * i
		block(p + Vector3.UP * (3.789 + i * 0.204) * s, Vector3(width, 0.211, width) * s, shade(BLUE))
	block(p + Vector3.UP * 6.06 * s, Vector3(0.096, 1.046, 0.096) * s, BRASS)
	for i in 8:
		var offset := Vector3(0.118 + i * 0.133, 6.31 + sin(i * 0.73) * 0.07, sin(i) * 0.109)
		block(p + offset * s, Vector3(0.141, 0.47 - 0.037 * i, 0.16) * s, Color("#e44c1c"))

