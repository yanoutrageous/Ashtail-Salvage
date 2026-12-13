extends "res://tools/station/block_set.gd"
## Dimensional walnut signs with bolted straps, lamp medallion and oak leaves.
const Sheet := preload("res://scripts/presentation/station/wayfinding.gd")
const WALNUT := Color("#69381f")
const EDGE := Color("#271916")
const SPAR := Color("#904e2b")
const HEM := Color("#d2863a")
const MINT := Color("#55dfc3")
const MINE := Color("#31645e")

var center := Vector2.ZERO
var tilt := 0.0


func build() -> Node3D:
	layer("Joinery")
	_title()
	_route()
	_departure()
	return pack("WaysideSigns")


func _panel(id: String, anchor: Vector2, angle := 0.0) -> void:
	var bounds: Rect2 = Sheet.PANELS[id]
	center = bounds.position + anchor - Vector2(Sheet.SIZE) * 0.5
	tilt = angle


func _piece(x: float, y: float, z: float, w: float, h: float, depth: float, paint: Color, kind: int, twist := 0.0) -> void:
	var p := center + Vector2(x, y).rotated(tilt)
	block(Vector3(p.x, -p.y, z) * Sheet.UNIT, Vector3(w, h, depth) * Sheet.UNIT, paint,
		kind, Basis(Vector3.BACK, -tilt - twist))


func _bolt(x: float, y: float, z := 10.5, side := 6.0) -> void:
	_piece(x + 0.5, y + 1, z, side + 3, side + 3, 3, BAND, STEEL)
	_piece(x, y, z + 1.8, side, side, 4, BRASS, BRONZE)
	_piece(x - 0.5, y - side * 0.25, z + 4, side - 2, 1.75, 1, WHEAT, BRONZE)


func _link(x: float, y: float) -> void:
	for sign_dir: int in [-1, 1]:
		_piece(x + sign_dir * 4, y, -1, 3, 12, 4, IRON, STEEL)
		_piece(x, y + sign_dir * 6, -1, 9, 3, 4, SLATE, STEEL)
	_piece(x, y + 7.5, 1, 4, 12, 5, HEM, BRONZE)


func _slats(width: int, height: int, count: int, stain: Color) -> void:
	var pitch := float(height) / count
	_piece(0, 1, -5, width + 3, height + 4, 10, EDGE, PLANK)
	for i in count:
		var y := (i - (count - 1) * 0.5) * pitch
		_piece(0, y, 1, width, pitch - 0.75, 8, shade(stain, 0.07), PLANK)
		for j in 15:
			var x := random.randf_range(-width * 0.40, width * 0.40)
			var v := y + random.randf_range(-pitch * 0.36, pitch * 0.36)
			_piece(x, v, 5.26, random.randi_range(5, 20), 1, 0.6, shade(stain, 0.125), PLANK)


func _title() -> void:
	_panel("title", Vector2(188, 92), 0.047)
	_slats(338, 96, 4, WALNUT)
	for side: int in [-1, 1]:
		for i in 3:
			_link(117 * side, -55 - i * 13)
			if i < 2:
				_link(117 * side, 53 + i * 12)
		_piece(0, side * 45, 6, 320, 10, 9, SPAR, PLANK)
		_piece(0, side * 41, 11, 284, 2, 2, BRASS, BRONZE)
		_piece(168 * side, 0, 5, 13, 65, 13, IRON, STEEL)
		for vertical: int in [-1, 1]:
			_piece(side * 148, vertical * 45, 10, 32, 14, 10, SLATE, STEEL)
			_piece(side * 166, vertical * 32, 9, 19, 24, 9, SLATE, STEEL)
			_piece(side * 160, vertical * 39, 16, 26, 12, 5, IRON, STEEL, -side * vertical * 0.79)
			_bolt(side * 142, vertical * 45, 16)
			_bolt(side * 167, vertical * 25, 14)
		_piece(142 * side, 0, 7, 12, 12, 5, HEM, BRONZE, PI / 4)
		_piece(142 * side, 0, 11, 6, 6, 4, MINT, LIT, PI / 4)
	# An inset lamp above the lettering mirrors the identifier on the turntable.
	_piece(0, -49, 10, 46, 11, 8, IRON, STEEL)
	_piece(0, -50, 13, 22, 22, 6, BAND, STEEL, PI / 4)
	_piece(0, -50, 18, 17, 17, 5, HEM, BRONZE, PI / 4)
	_piece(0, -50, 22, 10, 10, 5, WHEAT, LIT, PI / 4)
	_piece(0, -50, 25, 6, 6, 3, WICK, LIT)
	for sprig: Vector2 in [Vector2(-151, -54), Vector2(-162, -32), Vector2(146, -50)]:
		for i in 11:
			var x := sprig.x + random.randi_range(-19, 19)
			var y := sprig.y + random.randi_range(-11, 10)
			var tone := FOREST if i < 4 else (LIME if i > 8 else MOSS)
			_piece(x, y, 17 + i, 9, 8, 11, shade(tone), LEAF)


func _route() -> void:
	_panel("briefing", Vector2(173, 47))
	_slats(236, 79, 4, WALNUT)
	for side: int in [-1, 1]:
		_piece(0, side * 39, 6, 239, 8, 6, HEM, BRONZE)
		_piece(108, side * 32, 10, 24, 17, 7, IRON, STEEL)
		_bolt(110, side * 32, 14, 5)
		for i in 7:
			var x := -160 + i * 7
			var y := i * 6.0 * side
			_piece(x, y * 0.5, -1, 14, absf(y) + 7, 10, BEAM, PLANK)
			_piece(x, y, 7, 14, 10, 9, COPPER, BRONZE)
			_piece(x, y, 12, 10, 5, 3, HEM, BRONZE)
		_bolt(-119, side * 35, 14, 5)
	_bolt(-158, 0, 14, 6)
	for x: int in [-58, 67]:
		_link(x, 47)
	_panel("long_term", Vector2(100, 48))
	_slats(189, 60, 3, MINE)
	for side: int in [-1, 1]:
		_piece(0, side * 30, 6, 193, 6, 8, COPPER, BRONZE)
		_piece(93 * side, 0, 7, 9, 60, 13, SLATE, STEEL)
		_link(62.5 * side + 0.5, -40)
		for vertical: int in [-1, 1]:
			_piece(89 * side, 26 * vertical, 11, 16, 13, 9, IRON, STEEL)
			_bolt(89 * side, 26 * vertical, 16, 5)


func _departure() -> void:
	_panel("deploy", Vector2(160, 39))
	_piece(0, 2, -3, 312, 74, 18, BAND, STEEL)
	_piece(0, 0, 5, 316, 73, 10, Color("#85411d"), BRONZE)
	_piece(0, 0, 10, 310, 69, 7, Color("#ffd672"), ENAMEL)
	_piece(0, 0, 13, 299, 60, 4, Color("#f7b955"), ENAMEL)
	for side: int in [-1, 1]:
		_piece(151 * side, 0, 15, 12, 70, 10, BRASS, BRONZE)
		_piece(0, side * 34, 15, 292, 4, 6, WHEAT if side < 0 else HEM, BRONZE)
		for vertical: int in [-1, 1]:
			_piece(150 * side, vertical * 29, 16, 16, 15, 12, COPPER, BRONZE)
			_bolt(150 * side, vertical * 29, 22, 6)

