extends "res://tools/station/block_set.gd"
## The warehouse is a cutaway through two bays of the station. All coordinates
## line up with the interactive item sockets on the 960 x 540 inventory canvas.

func build() -> Node3D:
	layer("Cabinets")
	for j in 50:
		var x := (j - 24.5) * 0.201
		row(x, 0.0, -0.86, 0.196, 5.67, 0.28, shade(Color("#294049")), PLANK)
	for x: float in [-4.62, 1.336, 4.633]:
		row(x, -0.08, -0.32, 0.22, 5.35, 0.873, BAND, STEEL)
		row(x, -0.08, 0.093, 0.147, 5.37, 0.14, IRON, STEEL)
		for y: float in [1.99, 0.605, -0.346, -1.29, -2.42]:
			row(x, y, 0.112, 0.283, 0.291, 0.21, SHALE, STEEL)
			row(x, y, 0.26, 0.096, 0.097, 0.097, COPPER, BRONZE)
			row(x - 0.01, y + 0.01, 0.32, 0.047, 0.049, 0.041, BRASS, BRONZE)
	for end: int in [-1, 1]:
		var x := 2.985 if end == 1 else -1.642
		var wide := 3.11 if end == 1 else 5.80
		row(x, 2.365, -0.164, wide, 0.721, 0.394, VERDIGRIS.darkened(0.48), PLANK)
		row(x, 2.057, 0.091, wide, 0.099, 0.27, IRON, STEEL)
		row(x, 2.612, 0.045, wide, 0.148, 0.22, SHALE, STEEL)
		row(x, 1.979, 0.04, wide, 0.03, 0.12, HONEY, BRONZE)
		for i in 3:
			var y := 0.60 - i * 0.95
			row(x, y, -0.399, wide, 0.131, 0.84, BEAM, PLANK)
			row(x, y + 0.038, 0.061, wide, 0.084, 0.145, shade(OAK), PLANK)
			row(x, y + 0.064, 0.151, wide, 0.026, 0.084, HONEY, PLANK)
			row(x, y - 0.034, 0.096, wide, 0.058, 0.141, SHALE, STEEL)
			row(x, y - 0.064, -0.08, wide, 0.057, 0.144, BAND, STEEL)
			for side: int in [-1, 1]:
				row(x + side * (wide / 2 - 0.14), y, 0.139, 0.207, 0.17, 0.138, IRON, STEEL)
				row(x + side * (wide / 2 - 0.14), y, 0.217, 0.06, 0.06, 0.056, HONEY, BRONZE)
		row(x, -2.004, -0.315, wide, 1.281, 0.768, BAND, STEEL)
		var drawers := 4 if end < 0 else 2
		for i in drawers:
			var pitch := wide / drawers
			var cx := x + ((i + 0.5) - drawers / 2.0) * pitch
			row(cx, -1.944, 0.055, pitch - 0.057, 1.029, 0.113, IRON, STEEL)
			row(cx, -1.944, 0.115, pitch - 0.203, 0.894, 0.046, SHALE, STEEL)
			for side: int in [-1, 1]:
				row(cx + side * 0.24, -1.957, 0.183, 0.113, 0.14, 0.145, INK, STEEL)
			row(cx, -1.961, 0.26, 0.53, 0.067, 0.094, COPPER, BRONZE)
	row(-1.638, 1.59, -0.29, 5.85, 0.087, 0.871, OAK, PLANK)
	row(-1.638, 1.564, 0.103, 5.82, 0.056, 0.095, BRASS, BRONZE)
	for tier in 3:
		for k in 8:
			var x := -3.98 + 0.68 * k
			var y := 1.087 - tier * 0.95
			# Inset dark backplates keep badges legible on occupied shelves.
			row(x, y, -0.66, 0.655, 0.784, 0.144, shade(Color("#19282f"),0.04), STEEL)
	layer("Reserves")
	for i in 3:
		crate(Vector3(2.048 + 0.867 * i, 0.092 - (i % 2) * 0.951, -0.307), 0.724)
	for j in 5:
		var x := 3.269 + 0.224 * j
		var wide := 0.183
		var height := random.randf_range(0.40, 0.66)
		var paint: Color = [BEAM, VERDIGRIS, COPPER, IRON, OAK][j]
		row(x, height * 0.5 + 0.678, -0.369, wide, height, 0.519, paint, PLANK)
		row(x, 0.803, -0.11, wide, 0.053, 0.058, BRASS, BRONZE)
		row(x, height + 0.682, -0.367, wide, 0.048, 0.508, HONEY, PLANK)
	chain(Vector3(2.28, 2.02, -0.189), 0.42)
	lantern(Vector3(2.28, 1.31, -0.153), 0.94)
	return pack("Stores")

