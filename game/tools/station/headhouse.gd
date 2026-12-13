extends "res://tools/station/block_set.gd"
## The entrance sits four and a half metres behind the turntable. Keep the
## doorway, track and player's walk on the same centre line.
const DOOR_Z := -4.65
const AXLE_Y := 1.52
const LAMPS := [Vector3(-2.58, 1.84, -3.36), Vector3(2.58, 1.84, -3.36)]


func build() -> Node3D:
	layer("Forecourt")
	_paving()
	_landing()
	_portal()
	_tunnel()
	for side in [-1, 1]:
		_leaf(side)
		_jamb(side)
	_tool_bay()
	_freight()
	_greenery()
	return pack("Headhouse")


func _paving() -> void:
	row(0, -0.41, -0.6, 16.8, 0.37, 9.8, INK)
	for k in 22:
		var z := 3.50 - k * 0.38
		var x := -7.45
		while x < 7.3:
			var w := random.randf_range(0.36, 0.91)
			var top := random.randf_range(-0.17, -0.148)
			var color := STONE.lerp(SLATE, random.randf_range(0.12, 0.89))
			row(x + w * 0.5, top - 0.072, z, w - 0.011, 0.144, 0.37, shade(color))
			x += w
	# Inlaid rails under the lip of the turntable.
	for z: float in [-3.07, 2.78]:
		for side in [-1, 1]:
			row(0.45 * side, -0.115, z, 0.12, 0.105, 2.97, BAND, STEEL)
			row(0.45 * side, -0.042, z, 0.092, 0.053, 3.03, STONE, STEEL)
		for k in 9:
			row(0, -0.127, z - 1.34 + k * 0.34, 1.32, 0.11, 0.15, shade(BEAM), PLANK)
			for sign_x in [-1, 1]:
				row(sign_x * 0.551, -0.051, z - 1.34 + k * 0.34, 0.068, 0.057, 0.073, BRASS, BRONZE)
	for sign_x in [-1, 1]:
		for i in 11:
			row(sign_x * (1.29 + i * 0.43), -0.11, -1.72, 0.411, 0.15, 0.20, shade(SHALE))
		for z: float in [-1.95, -1.93]:
			row(sign_x * 3.53, -0.124, z, 5.87, 0.065, 0.032, COPPER, BRONZE)


func _landing() -> void:
	for j in 13:
		var z := (j - 6) * 0.206
		var half := sqrt(1.385 * 1.385 - z * z)
		row(0, -0.158, z, half * 2.0, 0.29, 0.21, INK)
		var n := 3 if j % 2 else 4
		var span := 2.0 * half / n
		for k in n:
			row(-half + span * (0.5 + k), -0.056, z, span - 0.008, 0.112, 0.202, shade(STONE, 0.095))
	for i in 32:
		var yaw := TAU * i / 32.0
		var pivot := Basis(Vector3.UP, yaw)
		var front := pivot.z
		block(front * 1.395 + Vector3.DOWN * 0.132, Vector3(0.32, 0.174, 0.331), BAND, STEEL, pivot)
		block(front * 1.412 + Vector3.DOWN * 0.046, Vector3(0.285, 0.124, 0.23), shade(SLATE), STEEL, pivot)
		block(front * 1.32, Vector3(0.265, 0.036, 0.028), BRASS if i % 2 == 0 else COPPER, BRONZE, pivot)
		if i % 4 == 0:
			block(front * 1.418 + Vector3.DOWN * 0.027, Vector3(0.222, 0.116, 0.271), shade(COPPER), BRONZE, pivot)
			block(front * 1.412 + Vector3.UP * 0.038, Vector3(0.071, 0.042, 0.078), BRASS, BRONZE, pivot)
			block(front * 1.551 + Vector3.DOWN * 0.095, Vector3(0.114, 0.144, 0.06), IRON, STEEL, pivot)
		else:
			block(front * 1.531 + Vector3.DOWN * 0.104, Vector3(0.219, 0.074, 0.033), INK, STEEL, pivot)
	for side in [-1, 1]:
		for k in 3:
			var diamond := Basis(Vector3.UP, PI * 0.25)
			var tone := BRASS if k == 1 else COPPER
			block(Vector3(side * 1.10, 0.008, (k - 1) * 0.174), Vector3(0.097, 0.017, 0.097), tone, BRONZE, diamond)


func _portal() -> void:
	layer("Arch")
	# The wall behind the gear is stepped so the bore is really hollow.
	for k in 13:
		var y := 1.69 + k * 0.165
		var hole := sqrt(maxf(0.0, 1.59 * 1.59 - (y - AXLE_Y) * (y - AXLE_Y)))
		for side in [-1, 1]:
			row(side * (hole + 2.57) * 0.5, y, -5.03, 2.58 - hole, 0.171, 1.32, SHALE)
	row(0, 4.92, -5.03, 5.18, 2.35, 1.32, SHALE)
	for side in [-1, 1]:
		row(side * 2.12, 0.72, -5.03, 0.94, 1.88, 1.32, SHALE)
	for level in 15:
		var y := 0.026 + level * 0.315
		for i in range(-4, 4):
			var x := i * 0.7 + (0.0 if level % 2 else 0.35)
			var check := Vector2(absf(x) - 0.30, maxf(0.0, y - AXLE_Y - 0.13))
			if check.length() < 1.74:
				continue
			row(x, y, -4.33, 0.687, 0.307, random.randf_range(0.22, 0.29), shade(SLATE))
	# Concentric stone, copper and dark bands frame the toothed gate.
	for i in 25:
		var t := PI * i / 24.0
		var out := Vector3(cos(t), sin(t), 0)
		var axes := Basis(Vector3.BACK, t)
		var hub := Vector3(0, AXLE_Y, DOOR_Z)
		block(hub + out * 1.624 + Vector3.BACK * 0.38, Vector3(0.142, 0.214, 0.369), shade(IRON), STEEL, axes)
		block(hub + out * 1.796 + Vector3.BACK * 0.537, Vector3(0.27, 0.233, 0.366), shade(COPPER, 0.14), BRONZE, axes)
		block(hub + out * 1.728 + Vector3.BACK * 0.739, Vector3(0.031, 0.225, 0.047), BRASS, BRONZE, axes)
		block(hub + out * 2.027 + Vector3.BACK * 0.378, Vector3(0.25, 0.273, 0.337), shade(BAND), STEEL, axes)
		block(hub + out * 2.27 + Vector3.BACK * 0.306, Vector3(0.29, 0.294, 0.55), shade(STONE, 0.17), ROCK, axes)
		if i % 2 == 0:
			block(hub + out * 1.98 + Vector3.BACK * 0.664, Vector3(0.20, 0.193, 0.19), shade(COPPER), BRONZE, axes)
			block(hub + out * 1.839 + Vector3.BACK * 0.728, Vector3(0.072, 0.071, 0.057), IRON, STEEL, axes)
		else:
			block(hub + out * 1.835 + Vector3.BACK * 0.731, Vector3(0.086, 0.082, 0.054), BRASS, BRONZE, axes)
	for i in [0, 1, 2]:
		row(0, 3.85 + i * 0.14, -4.07, 0.37 + i * 0.106, 0.137, 0.38, shade(STONE))


func _tunnel() -> void:
	layer("Bore")
	row(0, -0.28, -10.5, 3.86, 0.25, 12.2, SHALE)
	row(0, 1.32, -16.35, 4.2, 3.44, 0.64, INK)
	row(0, 3.236, -10.494, 3.711, 0.407, 12.25, INK)
	for side in [-1, 1]:
		row(side * 1.81, 1.46, -10.55, 0.44, 3.97, 11.6, INK)
		row(side * 0.45, -0.055, -10.48, 0.098, 0.107, 11.9, IRON, STEEL)
	for i in 36:
		row(0, -0.13, -4.63 - i * 0.33, 1.31, 0.117, 0.139, shade(BEAM), PLANK)
	for k in 7:
		var z := -6.14 - k * 1.53
		row(0, 2.9, z, 3.1, 0.26, 0.26, OAK, PLANK)
		for side in [-1, 1]:
			row(side * 1.45, 1.32, z, 0.24, 2.98, 0.262, shade(BEAM), PLANK)
			girder(Vector3(side * 1.39, 2.10, z), Vector3(side * 0.78, 2.87, z), 0.16, 0.19, OAK)
		lantern(Vector3((1 if k % 2 == 0 else -1) * 1.26, 1.88, z + 0.164), 0.8)


func _leaf(side: int) -> void:
	layer("GateEast" if side > 0 else "GateWest")
	row(side * 0.855, 1.525, DOOR_Z, 1.698, 3.293, 0.223, GAP, STEEL)
	for j in 11:
		for k in 3:
			var x := (k + 0.5) * 0.522
			var y := 0.041 + j * 0.296
			var color := VERDIGRIS.lerp(IRON, random.randf_range(0.19, 0.82))
			row(side * x, y, DOOR_Z + 0.157, 0.515, 0.285, 0.097, shade(color), STEEL)
			if j != 5 and k != 2:
				row(side * (x - 0.18), y + 0.061, DOOR_Z + 0.211, 0.043, 0.045, 0.04, IRON, STEEL)
	row(side * 0.074, 1.518, DOOR_Z + 0.24, 0.129, 3.183, 0.104, BAND, STEEL)
	for dy: int in [-1, 1]:
		var y := AXLE_Y + dy * 0.824
		row(side * 0.728, y, DOOR_Z + 0.259, 1.437, 0.145, 0.125, IRON, STEEL)
		for k in 5:
			row(side * (0.182 + k * 0.244), y, DOOR_Z + 0.33, 0.064, 0.065, 0.044, COPPER, BRONZE)
	for i in 16:
		var t := PI * ((i + 0.5) / 16.0 - 0.5)
		var x := side * cos(t)
		var out := Vector3(x, sin(t), 0)
		var axes := Basis(Vector3.BACK, atan2(out.y, out.x))
		var hub := Vector3(0, AXLE_Y, DOOR_Z + 0.274)
		block(hub + out * 1.269, Vector3(0.126, 0.244, 0.11), shade(COPPER), BRONZE, axes)
		block(hub + out * 1.18 + Vector3.BACK * 0.034, Vector3(0.063, 0.229, 0.065), IRON, STEEL, axes)
	row(side * 0.721, AXLE_Y, DOOR_Z + 0.35, 1.415, 0.227, 0.164, BAND, STEEL)
	row(side * 0.875, AXLE_Y, DOOR_Z + 0.454, 0.717, 0.052, 0.052, BRASS, BRONZE)
	# Two halves of a stepped bull's-eye. Reserve the bright centre for the headlamp.
	for i in 6:
		var t := PI * ((i + 0.5) / 6.0 - 0.5)
		var out := Vector3(side * cos(t), sin(t), 0)
		var axes := Basis(Vector3.BACK, atan2(out.y, out.x))
		var hub := Vector3(0, AXLE_Y, DOOR_Z + 0.491)
		block(hub + out * 0.298, Vector3(0.097, 0.174, 0.126), BAND, STEEL, axes)
		block(hub + out * 0.293 + Vector3.BACK * 0.087, Vector3(0.048, 0.052, 0.052), COPPER, BRONZE, axes)
	row(side * 0.108, AXLE_Y, DOOR_Z + 0.447, 0.199, 0.434, 0.125, IRON, STEEL)
	row(side * 0.109, AXLE_Y, DOOR_Z + 0.529, 0.196, 0.236, 0.072, VERDIGRIS, STEEL)
	row(side * 0.067, AXLE_Y, DOOR_Z + 0.566, 0.108, 0.188, 0.044, BAND, STEEL)


func _jamb(side: int) -> void:
	layer("Supports")
	row(1.664 * side, 0.704, -4.22, 0.195, 1.736, 0.46, INK, STEEL)
	row(1.822 * side, 0.679, -4.10, 0.244, 1.681, 0.451, COPPER, BRONZE)
	row(1.729 * side, 0.666, -3.862, 0.037, 1.642, 0.068, BRASS, BRONZE)
	for k in 5:
		row(side * 2.193, 0.032 + k * 0.327, -4.21, 0.527, 0.316, 0.61, shade(SLATE, 0.12))
	for y: float in [0.10, 0.83, 1.33]:
		row(side * 1.825, y, -3.884, 0.095, 0.092, 0.08, BAND, STEEL)
	# The footing carries the same golden slits as a lamp on the lift.
	row(1.693 * side, 0.063, -3.908, 0.501, 0.44, 0.4, BAND, STEEL)
	for k in 3:
		row(side * (1.561 + k * 0.115), 0.031, -3.702, 0.059, 0.232, 0.025, WHEAT, LIT)
	for k in 3:
		row(2.808 * side, 0.022 + k * 0.33, -4.145, 0.80, 0.316, 0.88, shade(STONE))
	for dx: float in [-0.152, 0.145]:
		row(side * 2.807 + dx, 2.91, -4.194, 0.288, 4.31, 0.61, shade(OAK), PLANK)
	for y: float in [0.81, 1.08, 2.72, 3.95]:
		row(side * 2.804, y, -4.17, 0.696, 0.164, 0.716, IRON, STEEL)
		for dx in [-1, 1]:
			row(side * 2.804 + dx * 0.201, y, -3.796, 0.071, 0.07, 0.074, BRASS, BRONZE)
	row(side * 2.60, 2.744, -3.582, 0.177, 0.185, 1.17, BEAM, PLANK)
	row(side * 2.60, 2.744, -3.065, 0.229, 0.239, 0.14, IRON, STEEL)
	girder(Vector3(side * 2.648, 2.168, -3.92), Vector3(side * 2.614, 2.69, -3.32), 0.133, 0.112, OAK)
	chain(Vector3(side * 2.58, 2.709, -3.36), 0.457)
	lantern(LAMPS[0 if side < 0 else 1], 1.31)
	girder(Vector3(side * 2.79, 3.28, -3.978), Vector3(side * 1.30, 4.63, -3.978), 0.235, 0.411, BEAM)
	# Counterweight pipes run each side of the mouth.
	for offset: float in [0.0, 0.184]:
		row(side * (2.166 + offset), 2.49, -3.949, 0.138, 2.75, 0.153, COPPER, BRONZE)
		for y: float in [1.23, 2.83, 3.25]:
			row(side * (2.166 + offset), y, -3.94, 0.188, 0.109, 0.219, IRON, STEEL)


func _tool_bay() -> void:
	layer("RepairShop")
	for k in 15:
		for j in 7:
			var x := -3.373 - j * 0.627 - (0.302 if k % 2 else 0.0)
			row(x, k * 0.342, -4.72, 0.615, 0.332, random.randf_range(0.54, 0.72), shade(SHALE, 0.18))
	row(-5.27, 2.457, -4.182, 4.28, 0.278, 0.42, BEAM, PLANK)
	for x: float in [-5.63, -4.29, -3.382]:
		row(x, 1.19, -4.051, 0.204, 2.715, 0.269, OAK, PLANK)
	for k in 6:
		row(-4.432, 1.194 + k * 0.19, -4.01, 2.156, 0.181, 0.191, shade(BEAM), PLANK)
	row(-4.37, 2.04, -3.816, 2.234, 0.102, 0.228, IRON, STEEL)
	for k in 6:
		var x := -5.22 + k * 0.33
		var y := 1.60 - (k % 3) * 0.049
		row(x, 2.057, -3.667, 0.078, 0.066, 0.209, BRASS, BRONZE)
		row(x, 1.832, -3.745, 0.061, 0.45, 0.057, STONE, STEEL)
		row(x, y, -3.743, 0.066, 0.25, 0.067, BEAM if k % 2 == 0 else STONE, STEEL)
		row(x, y + 0.077, -3.729, 0.196, 0.091, 0.084, STONE, STEEL)
		if k % 2 == 1:
			for n in [-1, 1]:
				row(x + n * 0.069, y + 0.011, -3.731, 0.058, 0.12, 0.079, STONE, STEEL)
	# Stout workbench, hinged drawers and a small anvil.
	for x: float in [-5.61, -4.822, -3.476]:
		row(x, 0.36, -3.45, 0.163, 1.06, 0.551, BEAM, PLANK)
		row(x, -0.022, -3.43, 0.212, 0.174, 0.601, IRON, STEEL)
	for i in 3:
		var y := 0.184 + i * 0.235
		row(-5.222, y, -3.504, 0.603, 0.212, 0.614, shade(OAK), PLANK)
		row(-5.222, y + 0.03, -3.178, 0.191, 0.043, 0.11, BRASS, BRONZE)
	row(-4.567, 0.90, -3.484, 2.492, 0.17, 0.853, OAK, PLANK)
	row(-4.561, 0.960, -3.476, 2.51, 0.057, 0.862, HONEY, PLANK)
	for i in 3:
		row(-4.78, 1.037 + i * 0.117, -3.41, 0.49 if i != 1 else 0.305, 0.13, 0.316, IRON, STEEL)
	row(-4.673, 1.384, -3.41, 0.757, 0.102, 0.327, STONE, STEEL)
	for i in 5:
		row(-4.01 + i * 0.077, 1.108, -3.54, 0.044, 0.208, 0.06, shade(BRASS), BRONZE)
	row(-3.85, 1.052, -3.54, 0.49, 0.147, 0.284, VERDIGRIS, ENAMEL)
	crate(Vector3(-3.693, 0.192, -2.61), 0.723)
	crate(Vector3(-4.49, 0.25, -2.04), 0.82)
	crate(Vector3(-4.568, 0.94, -2.058), 0.56)
	crate(Vector3(-2.965, 0.069, -2.271), 0.48)
	lantern(Vector3(-3.691, 0.72, -2.564), 0.69)


func _freight() -> void:
	layer("Derrick")
	row(4.234, 3.63, -4.18, 3.112, 0.25, 0.32, shade(OAK), PLANK)
	row(4.253, 3.75, -4.187, 3.15, 0.09, 0.349, HONEY, PLANK)
	girder(Vector3(2.981, 2.359, -4.18), Vector3(4.312, 3.56, -4.18), 0.215, 0.27, BEAM)
	for k in [0, 1, 2]:
		var at := Vector3(3.053 + k * 1.187, 3.618, -4.171)
		block(at, Vector3(0.166, 0.394, 0.424), BAND, STEEL)
		block(at + Vector3.BACK * 0.23, Vector3(0.072, 0.072, 0.042), BRASS, BRONZE)
	for i in 8:
		row(3.8 + i * 0.53, 0.0, -4.39, 0.515, 0.37, 0.542, shade(STONE))
	row(4.848, 0.37, -4.413, 3.679, 0.148, 0.171, OAK, PLANK)
	for i in 4:
		row(3.23 + i * 1.02, 0.117, -4.425, 0.172, 1.14, 0.207, IRON, STEEL)
	layer("Freight", Vector3(4.438, 3.582, -4.191))
	chain(Vector3(4.438, 3.602, -4.191), 1.01)
	for sign_x in [-1, 1]:
		girder(Vector3(4.438, 2.624, -4.191), Vector3(4.438 + sign_x * 0.363, 2.145, -4.191), 0.046, 0.074, IRON, STEEL)
	crate(Vector3(4.438, 1.622, -4.198), 1.053)
	layer("OreCart")
	row(2.761, -0.114, -2.072, 2.722, 0.101, 0.094, IRON, STEEL)
	row(2.761, -0.114, -2.713, 2.722, 0.101, 0.094, IRON, STEEL)
	for i in 8:
		row(1.536 + i * 0.36, -0.146, -2.377, 0.164, 0.061, 1.03, BEAM, PLANK)
	for x: float in [2.376, 3.308]:
		for z: float in [-2.071, -2.721]:
			for k in 4:
				row(x, 0.119, z, 0.38, 0.156, 0.14, IRON, STEEL, Basis(Vector3.BACK, k * PI / 4))
			row(x, 0.119, z+0.087, 0.118, 0.111, 0.073, BRASS, BRONZE)
	for i in 3:
		row(2.84, 0.361 + i * 0.184, -2.39, 1.24 + i * 0.102, 0.174, 0.751 + i * 0.045, shade(BEAM), PLANK)
	row(2.841, 0.28, -2.39, 1.469, 0.125, 0.816, IRON, STEEL)
	row(2.841, 0.835, -2.39, 1.568, 0.126, 0.938, IRON, STEEL)
	for x: float in [2.241, 3.442]:
		row(x, 0.512, -1.968, 0.132, 0.646, 0.104, BAND, STEEL)
		for y: float in [0.326, 0.735]:
			row(x, y, -1.901, 0.055, 0.054, 0.053, BRASS, BRONZE)
	for n in 29:
		var x := random.randf_range(-0.573, 0.57)
		var depth := random.randf_range(-0.27, 0.28)
		var at := Vector3(2.84 + x, 1.09 - absf(x) * 0.31 - absf(depth) * 0.37, -2.389 + depth)
		var crystal := n % 7 == 0
		block(at, Vector3(0.188, 0.42 if crystal else 0.27, 0.19), shade(FROST if crystal else SHALE, 0.154), ENAMEL if crystal else ROCK, Basis.from_euler(Vector3(0.3, n * 2.71, x)))
	crate(Vector3(3.891, 0.173, -1.53), 0.689)
	crate(Vector3(3.46, 0.14, -0.987), 0.576)
	lantern(Vector3(3.412, 0.619, -0.93), 0.72)


func _greenery() -> void:
	layer("Rooftop")
	for i in 77:
		var x := random.randf_range(-6.43, 2.82)
		var z := random.randf_range(-4.24, -3.80)
		var loc := Vector3(x, 4.33 + random.randf_range(-0.07, 0.255), z)
		block(loc, Vector3(0.52, 0.275, 0.476), shade(MOSS if i % 3 else FOREST, 0.155), LEAF)
	for i in 33:
		var x := random.randf_range(-5.82, 2.75)
		var top := 4.32 + random.randf_range(-0.07, 0.09)
		_ivy(Vector3(x, top, -3.69), random.randi_range(3, 7 if absf(x) < 1.7 else 14))
	for side in [-1, 1]:
		for i in 5:
			var p := Vector3(side * (1.76 + i * 0.189), 3.90 - i * 0.12, -3.654)
			_ivy(p, random.randi_range(4, 9))
		# Broken corners reveal the dark earth between blocks of the court.
		for z_index in 10:
			var z := -0.913 + z_index * 0.386
			var edge: float = 2.74 - 0.061 * z_index
			var x := edge + random.randf_range(-0.225, 0.168)
			var h := random.randf_range(0.028, 0.136)
			row(side * (x + 1.24), -0.27 + h, z, 2.55, 0.28, 0.399, shade(FOREST), LEAF)
			var rim := Vector3(side * x, -0.151, z)
			block(rim, Vector3(0.496, 0.12, 0.319), shade(SLATE), ROCK)
			for j in 5:
				var sprig := Vector3(side * (x + 0.209 + 0.26 * j), h - 0.125, z + random.randf_range(-0.106, 0.12))
				var bud := random.randi_range(1, 3) if random.randf() < 0.36 else 0
				groundcover(sprig, random.randf_range(0.23, 0.51), bud)
			if z_index % 3 != 1:
				groundcover(rim - Vector3.RIGHT * side * 0.321, 0.253, 0)
		for j in 27:
			var center := Vector3(side * random.randf_range(2.49, 3.91), 0.113, random.randf_range(0.956, 2.17))
			var w := random.randf_range(0.228, 0.451)
			block(center, Vector3(w, 0.491, w), shade(FOREST), LEAF)
			groundcover(center + Vector3.UP * 0.21, w, 0 if j % 3 else 3)
	# Old timber railing and a wash of leaves frame the left edge.
	for i in 6:
		var p := Vector3(-4.72, 2.06 + 0.49 * i, -1.02)
		block(p, Vector3(0.495, 0.508, 0.61), shade(BEAM), PLANK)
	for i in 74:
		var p := Vector3(random.randf_range(-5.4, -3.23), random.randf_range(2.937, 4.03), random.randf_range(-1.78, -0.544))
		block(p, Vector3(0.433, 0.368, 0.425), shade(FOREST.lerp(MOSS, random.randf()), 0.131), LEAF)
		if i % 6 == 0:
			_ivy(p, 7)


func _ivy(p: Vector3, count: int) -> void:
	for i in count:
		p.x += random.randf_range(-0.052, 0.052)
		p.y -= random.randf_range(0.072, 0.105)
		p.z += 0.006
		var color := FOREST.lerp(LIME, random.randf_range(0, 0.52))
		block(p, Vector3(0.108, 0.16, 0.103), color, LEAF)
		var tip := p + Vector3(-0.078 if i % 2 else 0.081, 0.01, 0.043)
		block(tip, Vector3(0.112, 0.089, 0.079), shade(MOSS.lerp(LIME, random.randf())), LEAF)

