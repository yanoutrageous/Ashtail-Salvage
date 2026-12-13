extends RefCounted
## Small isometric cutaways for the dispatch desk. Only public scale and
## difficulty enter the drawing. These are scenery, never generated room layouts.

const SLATE := Color("#526773")
const IRON := Color("#334453")
const WOOD := Color("#b16e38")
const COPPER := Color("#e2974c")
const GOLD := Color("#ffd27b")
const GLASS := Color("#6ce3d5")
const DARK := Color("#142538")

var origin: Vector2i
var image: Image
var stone: Color
var accent: Color
var rank: int


func render(side: int, difficulty_index: int) -> Texture2D:
	_canvas()
	stone = {3: Color("#b59161"), 5: Color("#b59161"), 7: Color("#957765"), 10: SLATE, 13: Color("#365166")}.get(side, SLATE)
	rank = clampi(difficulty_index, 0, 2)
	accent = [Color("#eac45a"), Color("#eb7842"), Color("#d33e32")][rank]
	_ground(side)
	match side:
		3:
			_depot()
			_pine(12, 35, 2)
			_pine(84, 15, 3)
			for y in range(52, 71, 5):
				_box(34, y, 0, 24, 4, 1, WOOD)
			_crate(65, 49)
			_signal(83, 43)
		5:
			_depot()
			_pine(20, 43, 2)
			_pine(76, 26, 3)
			_box(40, 54, 0, 20, 36, 1, Color("#caab79"))
			_crate(64, 52)
			_signal(40, 78)
		7:
			_gate(false)
			_rails(45)
			_pine(18, 44, 2)
			_pine(74, 27, 2)
			_cart(67)
			_crate(70, 58)
		10:
			_rails(48)
			_tower()
			_cart(73)
			_crate(72, 59)
		13:
			_box(2, 54, 0, 92, 20, 1, DARK)
			_box(36, 53, 1, 24, 23, 1, WOOD.darkened(0.4))
			_gate(true)
			_rails(45, 2)
			_crystals(17, 45)
			_crystals(74, 42)
			_crystals(65, 77)
	_lantern(27, 69, 15)
	_lantern(65, 48, 11)
	return ImageTexture.create_from_image(image)


# Tabletop scenes shown when a section has no cards. They share the same
# projection as the route models, with a timber floor on the iron plinth.
func render_station(section: StringName) -> Texture2D:
	_canvas()
	_box(2, 2, -21, 92, 92, 16, IRON)
	_box(0, 0, -16, 96, 96, 2, COPPER)
	_box(0, 0, -14, 96, 96, 10, SLATE)
	for i in range(0, 96, 8):
		var plank := Color("#b68454") if i % 16 == 0 else Color("#986744")
		_box(0, i, -4, 96, 8, 4, plank)
		for end in [4, 90]:
			_box(end, i + 3, 0, 2, 2, 1, IRON)
	for i in [8, 46, 84]:
		_box(i, 95, -15, 5, 2, 12, IRON)
		_box(95, i, -15, 2, 5, 12, IRON)
		_box(i + 1, 97, -10, 3, 1, 3, GOLD)
		_box(97, i + 1, -10, 1, 3, 3, GOLD)
	match section:
		&"warehouse":
			_loading_bay()
		&"objective":
			_notice_board()
		&"claim":
			_outfitter()
	_lantern(17, 74, 18)
	return ImageTexture.create_from_image(image)


func _loading_bay() -> void:
	# Empty timber bins, an overhead chain hoist, and a striped loading zone.
	_box(12, 12, 0, 72, 12, 2, WOOD.darkened(0.45))
	for x in [14, 75]:
		_box(x, 14, 0, 7, 8, 47, IRON)
		for z in [0, 34]:
			_box(x - 1, 13, z, 9, 10, 6, COPPER)
	_box(11, 12, 44, 74, 12, 6, SLATE)
	_box(11, 12, 50, 74, 12, 2, COPPER)
	_box(37, 11, 45, 11, 14, 6, GOLD)
	_cable(Vector3i(42, 24, 48), Vector3i(42, 24, 25))
	_box(40, 23, 24, 5, 4, 5, DARK)
	_box(41, 24, 20, 5, 2, 2, GOLD)
	_box(41, 24, 22, 2, 2, 3, GOLD)
	_box(45, 24, 21, 2, 2, 2, GOLD)
	for x in range(20, 76, 8):
		_box(x, 74, 0, 8, 7, 1, GOLD if x % 16 == 4 else DARK)
	_box(20, 33, 0, 53, 36, 1, WOOD.darkened(0.5))
	_box(16, 32, 0, 52, 30, 3, SLATE)
	_box(18, 34, 3, 48, 26, 1, Color("#503929"))
	_box(16, 32, 3, 52, 3, 18, WOOD)
	_box(16, 32, 3, 3, 30, 18, WOOD)
	_box(65, 32, 3, 3, 30, 18, WOOD)
	_box(16, 59, 3, 52, 3, 18, WOOD)
	_box(15, 59, 20, 54, 4, 2, COPPER)
	for x in [17, 62]:
		_box(x, 58, 2, 4, 5, 20, IRON)
		_box(x + 1, 63, 16, 2, 1, 2, GOLD)
	_lantern(82, 55, 25)


func _notice_board() -> void:
	_box(19, 19, 0, 67, 16, 1, Color("#614330"))
	for x in [19, 73]:
		_box(x, 18, 0, 6, 7, 53, WOOD)
		_box(x - 1, 17, 0, 8, 9, 8, IRON)
	_box(16, 22, 14, 66, 5, 35, WOOD)
	_box(19, 27, 17, 60, 1, 29, Color("#314f50"))
	_box(14, 17, 49, 70, 14, 5, IRON)
	_box(14, 17, 54, 70, 14, 2, COPPER)
	for x in [23, 40, 59]:
		var z: int = 18 if x == 40 else 23
		_box(x, 28, z, 14, 1, 20, Color("#efd699"))
		for i in range(3):
			_box(x + 2, 29, z + 5 + i * 3, 9 - i, 1, 1, WOOD)
		_box(x + 5, 29, z + 17, 3, 1, 3, Color("#bb3d2c"))
	_box(18, 25, 13, 63, 8, 3, COPPER)
	_signal(41, 54)
	_crate(71, 43)
	_lantern(78, 65, 19)


func _outfitter() -> void:
	_box(15, 12, 0, 70, 50, 1, Color("#64422c"))
	for x in [15, 74]:
		_box(x, 15, 0, 6, 8, 47, WOOD)
		_box(x, 15, 36, 6, 8, 5, COPPER)
	_box(15, 15, 8, 62, 5, 28, IRON)
	for z in [12, 25]:
		_box(17, 20, z, 59, 8, 2, WOOD)
		for x in [24, 36, 49, 61]:
			_box(x, 22, z + 2, 6, 5, 7, GLASS if x % 2 else GOLD)
			_box(x + 1, 23, z + 9, 4, 3, 2, DARK)
	_box(12, 10, 44, 72, 8, 5, IRON)
	for x in range(12, 84, 8):
		var stripe := Color("#b54b34") if x % 16 == 4 else Color("#ffde99")
		for i in range(4):
			_box(x, 16 + i * 6, 45 - i * 2, 8, 6, 3, stripe)
		_box(x, 39, 32, 8, 2, 8, stripe)
	_box(16, 43, 0, 66, 13, 17, Color("#29645d"))
	_box(14, 42, 17, 70, 16, 3, COPPER)
	_box(19, 55, 3, 60, 2, 3, GOLD)
	for x in [23, 43, 55]:
		_box(x, 47, 20, 7, 6, 3 + x % 7, GOLD)
	_crate(66, 66)
	_crate(52, 66)
	_crate(74, 28)


# Public grid only. Enlarge the six training tiles so they stay legible.
func render_stamp(side: int) -> Texture2D:
	image = Image.create_empty(58, 46, false, Image.FORMAT_RGBA8)
	var rows := 2 if side == 3 else side
	var pitch := 4 if side == 3 else 2
	var width := side * pitch + 2
	var depth := rows * pitch + 2
	origin = Vector2i(29 - ((width - depth) >> 1), 22 - ((width + depth) >> 2))
	_box(1, 1, -10, width - 2, depth - 2, 3, IRON)
	_box(0, 0, -8, width, depth, 2, COPPER)
	_box(0, 0, -6, width, depth, 6, SLATE)
	var surface := {3: Color("#a1b967"), 5: Color("#a1b967"), 7: Color("#d29865"), 10: Color("#81a6c4"), 13: GLASS}
	var tint: Color = surface.get(side, GLASS)
	for y in rows:
		for x in side:
			var tile := tint if (x + 2 * y) % 3 == 0 else tint.darkened(0.32)
			_box(1 + pitch * x, 1 + pitch * y, 0, pitch, pitch, 1, tile)
	_box(2, 2, 1, 2, 2, 5, COPPER)
	_box(2, 2, 6, 5, 1, 3, GOLD)
	_box(width - 4, depth - 4, 1, 3, 3, 2, GOLD)
	return ImageTexture.create_from_image(image)


func _canvas() -> void:
	origin = Vector2i(104, 43)
	image = Image.create_empty(208, 166, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)


func _ground(side: int) -> void:
	var width := 108 if side == 3 else 96
	var depth := 72 if side == 3 else 96
	if side == 3:
		origin = Vector2i(86, 48)
	# An iron sole with a thin brass seam and an exposed stratum on both faces.
	_box(8, 8, -24, width - 8, depth - 8, 1, Color("#512c184a"))
	_box(2, 2, -21, width - 4, depth - 4, 4, IRON)
	_box(0, 0, -18, width, depth, 2, COPPER)
	for y in range(0, depth, 12):
		for x in range(0, width, 12):
			var pattern := (x * 11 + y * 17 + x * y) % 31
			var rim := x == 0 or y == 0
			var height := (pattern % 14 + 3) if rim else 0
			var rock := stone.lightened(float(pattern % 7) * 0.035)
			_box(x, y, -16, 12, 12, 11, rock.darkened(0.30))
			_box(x, y, -5, 12, 12, height + 5, rock)
			if rim or ((x == width - 12 or y == depth - 12) and x != 48):
				var moss := Color("#91a15b") if side in [3, 5] else SLATE
				_box(x + 2, y + 3, height, 5, 6, 2 + pattern % 4, moss)
				_box(x + 6, y + 8, height, 3, 2, 2, rock.lightened(0.2))
			elif pattern % 2 == 1:
				_box(x + 3, y + 6, 0, 3, 3, 1, rock.darkened(0.15))
	for i in [12, 36, 72]:
		var y := mini(i, depth - 12)
		_box(i, depth - 1, -15, 4, 2, 12, SLATE)
		_box(width - 1, y, -15, 2, 4, 12, SLATE)
		_box(i, depth + 1, -10, 3, 1, 3, GOLD)
		_box(width + 1, y, -10, 1, 3, 3, GOLD)


func _depot() -> void:
	_box(23, 15, 0, 43, 34, 21, Color("#efc583"))
	for x in [23, 39, 57]:
		_box(x, 48, 0, 3, 2, 23, WOOD)
	_box(43, 48, 0, 11, 3, 17, IRON)
	_box(26, 49, 8, 10, 2, 8, GLASS)
	_box(30, 51, 8, 2, 1, 8, WOOD)
	for y in [20, 34]:
		_box(66, y, 8, 1, 9, 8, DARK)
		_box(67, y + 1, 9, 1, 7, 6, GOLD)
	for i in range(5):
		_box(19 + 5 * i, 12, 21 + i * 3, 52 - 10 * i, 42, 3, Color("#bc4934"))
	_box(56, 19, 31, 6, 7, 13, SLATE)
	_box(55, 18, 44, 8, 9, 3, IRON)
	_flag(28, 37, 29)


func _gate(deep: bool) -> void:
	for x in range(14, 83, 10):
		var height := 27 + (x * 7) % 13 + rank * 4
		_box(x, 12, 0, 10, 26, height, stone)
		_box(x, 12, height, 8, 18, 5, stone.lightened(0.12))
	_box(32, 37, 0, 32, 3, 25, DARK)
	var beam := SLATE if deep else WOOD
	for x in [28, 59]:
		_box(x, 38, 0, 8, 7, 27, beam)
		_box(x - 1, 37, 0, 10, 9, 6, IRON)
		_box(x - 1, 37, 20, 10, 9, 4, COPPER)
	_box(25, 35, 26, 45, 12, 6, beam.lightened(0.15))
	_box(39, 46, 27, 18, 2, 3, GLASS if deep else GOLD)
	_box(39, 40, 0, 2, 1, 19, IRON)
	_box(55, 40, 0, 2, 1, 19, IRON)
	_flag(55, 24, 42 + rank * 4)
	_cable(Vector3i(25, 46, 29), Vector3i(70, 46, 29))


func _tower() -> void:
	_box(29, 21, 0, 38, 34, 5, IRON)
	_box(33, 25, 5, 30, 26, 1, DARK)
	for y in [22, 46]:
		for x in [30, 60]:
			_box(x, y, 5, 5, 5, 41, WOOD)
			_box(x - 1, y - 1, 5, 7, 7, 8, SLATE)
		_box(29, y, 28, 37, 5, 3, COPPER)
	for step in range(8):
		_box(61, 23 + step * 3, 13 + step * 4, 3, 4, 5, WOOD)
		_box(61, 44 - step * 3, 13 + step * 4, 3, 4, 5, COPPER)
	_box(26, 18, 45, 43, 37, 4, IRON)
	_box(27, 19, 49, 41, 35, 2, COPPER)
	_box(32, 21, 51, 27, 21, 8, Color("#6c8490"))
	_box(34, 42, 53, 22, 1, 4, GOLD)
	_box(29, 18, 59, 34, 27, 3, IRON)
	_box(47, 44, 16, 2, 2, 29, DARK)
	_box(40, 40, 8, 15, 13, 10, COPPER)
	_cable(Vector3i(64, 39, 49), Vector3i(78, 69, 30))
	_box(76, 67, 0, 4, 4, 31, WOOD)
	_flag(78, 69, 30)


func _rails(start: int, z := 0) -> void:
	for y in range(start, 94, 6):
		_box(36, y, z, 24, 3, 2, WOOD)
	for x in [40, 54]:
		_box(x, start, z + 2, 2, 96 - start, 2, SLATE.lightened(0.45))


func _cart(y: int) -> void:
	_box(40, y, 4, 16, 12, 4, DARK)
	_box(38, y - 1, 8, 20, 14, 8, SLATE)
	_box(37, y - 2, 16, 22, 16, 2, COPPER)
	_box(39, y, 18, 18, 12, 1, DARK)
	for i in range(3 + rank):
		_box(39 + i * 3, y + i % 2 * 5, 19, 5, 5, 3 + i % 3, GOLD)


func _crate(x: int, y: int) -> void:
	_box(x, y, 0, 12, 12, 11, WOOD)
	for offset in [1, 9]:
		_box(x + offset, y, 0, 2, 13, 12, COPPER)


func _pine(x: int, y: int, levels: int) -> void:
	_box(x - 2, y - 2, 0, 4, 4, 14, WOOD)
	for i in range(levels):
		var half := 4 + 2 * (levels - i)
		_box(x - half, y - half, 7 + i * 7, half * 2, half * 2, 7, Color("#428475").lightened(i * 0.1))


func _crystals(x: int, y: int) -> void:
	for i in range(3):
		var height: int = [11, 24, 15][i]
		_box(x + 4 * i, y, 0, 4, 6, height, Color("#46b0b7"))
		_box(x + 4 * i, y + 1, height, 3, 4, 4, GLASS)


func _signal(x: int, y: int) -> void:
	_box(x, y, 0, 15, 14, 3, IRON)
	_box(x + 2, y + 2, 3, 11, 10, 3, SLATE)
	_box(x + 5, y + 5, 6, 5, 4, 14, GLASS)
	_box(x + 4, y + 4, 20, 7, 6, 2, Color("#befff0"))


func _flag(x: int, y: int, z: int) -> void:
	_box(x, y, z, 2, 2, 17, IRON)
	_box(x + 2, y, z + 8, 8, 1, 8, accent)
	_box(x + 10, y + 1, z + 7, 6, 1, 8, accent.darkened(0.12))


func _lantern(x: int, y: int, height: int) -> void:
	_box(x, y, 0, 3, 3, height, WOOD)
	_box(x - 1, y - 1, height, 5, 5, 6, GOLD)
	_box(x - 2, y - 2, height + 6, 7, 7, 2, IRON)
	var center := origin + Vector2i(x - y, ((x + y) >> 1) - height)
	for dx in range(-9, 10):
		for dy in range(-9, 10):
			var offset := Vector2i(dx, dy)
			var intensity := maxf(0.0, 1.0 - offset.length() / 10.0)
			if intensity > 0.0:
				var p := center + offset
				image.set_pixelv(p, image.get_pixelv(p).lerp(Color("#fff8b4"), intensity * intensity))


func _cable(a: Vector3i, b: Vector3i) -> void:
	var start := Vector2(a.x - a.y, (a.x + a.y) * 0.5 - a.z)
	var end := Vector2(b.x - b.y, (b.x + b.y) * 0.5 - b.z)
	for step in range(65):
		var t := step / 64.0
		var point := start.lerp(end, t) + Vector2(0, 20 * t * (1 - t))
		image.set_pixelv(origin + Vector2i(point.round()), DARK)


# In a 2:1 isometric projection each screen column crosses a top face
# and exactly one vertical face. Integer spans keep the steps pixel sharp.
func _box(x: int, y: int, z: int, w: int, d: int, h: int, tint: Color) -> void:
	var lit := tint.darkened(0.26)
	var shade := tint.darkened(0.49)
	var top := origin.y - z - h
	for i in range(-d, w):
		var column := origin.x + x - y + i
		var back := top + ((x + y + maxi(-i - 1, i)) >> 1)
		var front := top + ((x + y + mini(2 * d + i, 2 * w - i - 1)) >> 1)
		if front > back:
			image.fill_rect(Rect2i(column, back, 1, front - back), tint)
		image.fill_rect(Rect2i(column, front, 1, h), lit if i < w - d else shade)
		if w >= 6 and d >= 6:
			image.set_pixel(column, front, tint.lightened(0.13))
