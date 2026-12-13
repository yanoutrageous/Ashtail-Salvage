extends "res://tools/station/block_set.gd"
## A small viaduct outside the lift. The arch frames the same company tower
## visible above the hoist in the yard.


func build() -> Node3D:
	layer("Threshold")
	_arch()
	_bridge()
	_embankment()
	return pack("Overlook")


func _arch() -> void:
	var pivot := Vector3(0.0, 2.24, -0.88)
	for side: int in [-1, 1]:
		for k in 9:
			var y := 0.039 + k * 0.267
			row(side * 2.197, y, -0.939, 0.611, 0.259, 1.23, shade(SLATE, 0.148))
		for y: float in [0.33, 1.96, 2.226]:
			row(side * 2.214, y, -0.947, 0.766, 0.112, 1.366, STONE)
		for k in 16:
			var y := 0.156 + k * 0.304
			for i in 4:
				row(side * (2.734 + i * 0.73 + 0.14 * (k % 2)), y, -1.205, 0.715, 0.296, 0.957, shade(SHALE))
		row(side * 2.689, 2.51, -0.465, 0.279, 5.284, 0.37, OAK, PLANK)
		for i in 6:
			row(side * 2.691, 0.19 + 0.77 * i, -0.427, 0.35, 0.155, 0.409, IRON, STEEL)
			row(side * 2.695, 0.19 + 0.77 * i, -0.193, 0.074, 0.083, 0.083, BRASS, BRONZE)
	for i in 25:
		var t := i * PI / 24.0
		var axis := Vector3(cos(t), sin(t), 0)
		var turn := Basis(Vector3.BACK, t)
		block(pivot + 2.218 * axis, Vector3(0.627, 0.29, 1.322), shade(STONE, 0.14), ROCK, turn)
		block(pivot + 2.233 * axis + Vector3.BACK * 0.694, Vector3(0.408, 0.269, 0.104), shade(SLATE), ROCK, turn)
		block(pivot + 2.006 * axis + Vector3.BACK * 0.757, Vector3(0.071, 0.266, 0.069), shade(BRASS), BRONZE, turn)
		if i % 2 == 0:
			block(pivot + 2.262 * axis + Vector3.BACK * 0.755, Vector3(0.108, 0.101, 0.068), COPPER, BRONZE, turn)
		for j in 2:
			var p := pivot + axis * (2.466 + j * 0.31)
			block(p + Vector3(0, 0, -0.111), Vector3(0.53, 0.43, 0.795), shade(SHALE), ROCK, turn)
	row(0, 5.52, -0.98, 11.9, 1.383, 1.693, INK)
	row(2.109, 3.079, -0.092, 0.996, 0.177, 0.35, BEAM, PLANK)
	chain(Vector3(1.748, 3.089, 0.01), 0.459)
	lantern(Vector3(1.748, 2.334, 0.01), 1.082)
	for i in range(0, 25, 2):
		var a := i * PI / 24.0
		var p := pivot + Vector3(cos(a), sin(a), 0) * 2.431 + Vector3.BACK * 0.867
		for j in random.randi_range(5, 12):
			var side := 1 if j % 2 else -1
			block(p, Vector3(0.159, 0.171, 0.139), shade(FOREST), LEAF)
			block(p + Vector3(0.099 * side, -0.022, 0.052), Vector3(0.139, 0.129, 0.108), shade(MOSS), LEAF)
			p += Vector3(random.randf_range(-0.052, 0.041), -0.105, 0)


func _bridge() -> void:
	for k in 22:
		var z := 4.087 - k * 0.43
		for j in 13:
			var x := -3.069 + j * 0.602 + 0.289 * (k % 2)
			row(x, -0.116, z, 0.596, 0.226, 0.421, shade(STONE.lerp(INK, 0.19), 0.124))
	# A continuous narrow-gauge line over the gully. Sleepers, girders and
	# parapets share the tangent, including the two easements at either end.
	for k in 91:
		var p := _track(k)
		var next := _track(k + 1)
		var forward := p.direction_to(next)
		var right := forward.cross(Vector3.UP).normalized()
		var normal := right.cross(forward)
		var turn := Basis(right, normal, -forward)
		var mid := (p + next) * 0.5
		var step := p.distance_to(next)
		if k >= 20:
			block(mid - normal * 0.27, Vector3(2.654, 0.5, step + 0.078), shade(SLATE), ROCK, turn)
			if k % 9 == 3:
				block(mid + Vector3.DOWN * 7.3, Vector3(1.41, 13.91, 0.911), SHALE, ROCK, turn)
				block(mid + Vector3.DOWN * 0.712, Vector3(2.39, 0.505, 1.44), SLATE, ROCK, turn)
		block(mid + normal * 0.014, Vector3(1.39, 0.078, 0.185), shade(BEAM), PLANK, turn)
		for side: int in [-1, 1]:
			var rail := mid + right * 0.441 * side
			block(rail + normal * 0.088, Vector3(0.094, 0.089, step + 0.018), IRON, STEEL, turn)
			block(rail + normal * 0.142, Vector3(0.087, 0.024, step + 0.02), STONE, STEEL, turn)
			if k < 20:
				continue
			var ledge := mid + right * 1.198 * side
			block(ledge, Vector3(0.278, 0.276, step + 0.057), shade(STONE), ROCK, turn)
			block(ledge + normal * 0.584, Vector3(0.118, 0.115, step + 0.058), shade(OAK), PLANK, turn)
			if k % 3 == 0:
				block(ledge + normal * 0.363, Vector3(0.15, 0.68, 0.15), BEAM, PLANK, turn)
				block(ledge + normal * 0.712, Vector3(0.189, 0.113, 0.202), BRASS, BRONZE, turn)


func _track(index: int) -> Vector3:
	var z := 4.199 - index * 0.418
	var bend := smoothstep(4.5, 33.65, -z)
	return Vector3(-10.81 * bend, -0.48 * smoothstep(8.3, 32.5, -z), z)


func _embankment() -> void:
	for side: int in [-1, 1]:
		for i in 45:
			var y := random.randf_range(-0.391, 0.072)
			var z := random.randf_range(-8.57, -2.41)
			var x := side * random.randf_range(1.59, 5.679) - 10.81 * smoothstep(4.5, 33.65, -z)
			row(x, y - 2.49, z, 1.066, 5.03, 0.896, shade(STONE))
			row(x, y + 0.044, z, 1.164, 0.282, 0.962, shade(MOSS), LEAF)
		for i in 46:
			var p := Vector3(side * random.randf_range(1.18, 2.644), 0.018, random.randf_range(-4.5, 2.38))
			groundcover(p, random.randf_range(0.228, 0.512), random.randi_range(1, 3) if i % 3 == 0 else 0)
	# Extend the stone spandrel behind the dispatch docket.
	for k in 19:
		for i in 9:
			row(5.56 + i * 0.66 + (k % 2) * 0.31, 0.051 + k * 0.313, -1.214, 0.643, 0.301, 0.93, shade(SHALE))
	row(7.88, -0.33, -0.122, 7.069, 0.649, 8.614, SHALE)
	row(5.69, 2.036, -0.667, 0.52, 4.542, 0.563, BEAM, PLANK)
	for i in 11:
		crate(Vector3(2.766 + (i % 3) * 0.814, 0.365 + floorf(i / 3.0) * 0.771, -0.026), 0.767)

