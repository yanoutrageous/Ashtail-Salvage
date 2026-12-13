extends "res://tools/station/block_set.gd"
## Small, reusable nine-patch furniture. Modelling units are source texels.
## Edge walls and their caps remain within the fixed twelve-texel margins.
const U := 1.0 / 26.0
const PLATE := Color("#183432")
const BORDER := Color("#33424c")
const ENAMEL_EDGE := Color("#477068")
const CHAMFER := Color("#996532")
const PALE_GOLD := Color("#efbc56")
var span: Vector2


func build(id: String, dimensions: Vector2i) -> Node3D:
	span = Vector2(dimensions)
	layer("Panel")
	match id:
		"ledger": _instrument()
		"inscription": _inscription()
		"threshold": _threshold()
	return pack(id.capitalize())


func _tile(x: float, y: float, z: float, w: float, h: float, d: float, color: Color, kind := ROCK) -> void:
	block(Vector3(x + (w - span.x) * 0.5, (span.y - h) * 0.5 - y, z) * U,
		Vector3(w, h, d) * U, color, kind)


func _stud(x: float, y: float, brass: bool) -> void:
	_tile(x - 3, y - 3, 4, 6, 6, 2, Color("#211b1b"), STEEL)
	_tile(x - 2, y - 2, 5, 4, 4, 2, BRASS if brass else STONE, BRONZE)
	_tile(x - 2, y - 2, 6, 3, 1, 1, WHEAT if brass else FROST, BRONZE)
	_tile(x + 1, y + 1, 6, 1, 1, 1, BEAM if brass else BAND, STEEL)


func _instrument() -> void:
	_tile(0, 3, -1, span.x, span.y - 6, 1.5, INK)
	_tile(3, 0, -1, span.x - 6, span.y, 1.5, INK)
	_tile(4, 4, -0.7, span.x - 8, span.y - 8, 3, PLATE, ROCK)
	for i in 2:
		var x := 1.0 if i == 0 else span.x - 4.0
		var y := 1.0 if i == 0 else span.y - 4.0
		var step := 1 if i == 0 else -1
		_tile(x, 3, 0.3, 3, span.y - 6, 3, BORDER, STEEL)
		_tile(3, y, 0.3, span.x - 6, 3, 3, STONE if i == 0 else BORDER, STEEL)
		_tile(x + 1 + 2 * step, 5, 1, 1, span.y - 10, 1, ENAMEL_EDGE, STEEL)
		_tile(5, y + 1 + 2 * step, 1, span.x - 10, 1, 1, ENAMEL_EDGE, STEEL)
	for i in 2:
		for j in 2:
			var x := 0.0 if i == 0 else span.x - 12.0
			var y := 0.0 if j == 0 else span.y - 12.0
			_tile(x + 1, y + 1, 2.1, 10, 10, 1.25, CHAMFER, BRONZE)
			_tile(x + 2, y + 2, 3, 8, 8, 1, OAK, BRONZE)
			_tile(x + 1, y + 1, 3, 10, 1, 1, PALE_GOLD, BRONZE)
			_stud(x + 6, y + 6, true)


func _inscription() -> void:
	_tile(0, 6, -2, span.x, span.y - 12, 2, BAND, STEEL)
	_tile(6, 0, -2, span.x - 12, span.y, 2, BAND, STEEL)
	for k in 4:
		var h := (span.y - 8.0) / 4.0
		_tile(3, 4 + k * h, 0, span.x - 6.0, h - 0.68, 2, shade(Color("#613621"), 0.028), PLANK)
	for i in 2:
		var y := 2.0 if i == 0 else span.y - 5.0
		_tile(9, y, 1.1, span.x - 18, 3, 1, Color("#895134"), PLANK)
		_tile(15, y, 2, span.x - 30, 1, 1.2, CHAMFER, BRONZE)
		var x := 3.0 if i == 0 else span.x - 13.0
		_tile(x, 6, 2, 10, span.y - 12, 2, IRON, STEEL)
		_tile(x + 2, 3, 2.2, 6, span.y - 6, 2, BAND, STEEL)
		_stud(x + 5, 9, true)
		_stud(x + 5, span.y - 9, true)


func _threshold() -> void:
	_tile(0, 0, 0, span.x, span.y, 3, GAP)
	for k in 5:
		var h := 0.2 * span.y
		for j in 17:
			var w := span.x / 15
			var x := -0.5 * (k % 2) * w + j * w
			_tile(x, k * h, 1, w - 1.8, h - 1.3, 2.7, shade(SHALE))
	for i in 2:
		var post := 0.0 if i == 0 else span.y - 14
		_tile(0, post, 3.5, span.x, 14, 4, BEAM, PLANK)
		_tile(0, post + 9, 4.7, span.x, 4, 4, INK, STEEL)
	for i in 7:
		var x := span.x * (i - 3) / 7.0 + span.x * 0.5
		_tile(x - 17, 0, 4, 34, span.y, 7, BEAM, PLANK)
		_tile(x - 10, 0, 7, 6, span.y, 5, BRASS, BRONZE)
		for j in 2:
			var y := 4.0 if j == 0 else span.y - 18.0
			_tile(x - 24, y, 12, 48, 14, 6, IRON, STEEL)
			for direction in [-1, 1]:
				_tile(x + direction * 16 - 3, y + 4, 17, 6, 6, 5, BRASS, BRONZE)
		if i % 2 == 0:
			continue
		var pivot := Vector3((x - span.x * 0.5) * U, 0, 19 * U)
		lantern(pivot, 3.7)

