extends "res://scripts/ui/z2_overlays/voxel_portrait_blocks.gd"

const WALNUT := 0x783522
const OAK := 0xa95328
const ENAMEL := 0xf0cca0
const MINT := 0xa3ff89
const BLACK := 0x1e1723
const AQUA := 0x4fffb7


func _timber(x: float, y: float, z: float, w: float, h: float, d: float, tone: int) -> void:
	block(x, y, z, w, h, d, tone, 0.75, 0, 0, 0, WOOD)


func _plinth(tone: int, edge: int) -> void:
	block(0, 61, 0, 48, 10, 33, tone, 2)
	metal(0, 57, 0, 48.5, 2.5, 33.5, edge)
	for s in [-1, 1]:
		metal(s * 19, 61, 13.8, 6, 10, 8, edge, 1.5)
		stud(s * 19, 59, 18.1, 2, LIGHT)


func _savings(mood: String) -> void:
	frame(-0.2, 0, 23, 6)
	_plinth(WALNUT, BRASS)
	block(0, 35, -0.6, 45, 47, 30, SHADE, 7.5)
	for i in 5:
		_timber(-22, 36, -11 + i * 5.6, 2.8, 39, 5.1, WALNUT + i % 2 * 0x1b120c)
	for s in [-1, 1]:
		_timber(s * 18, 33, 13, 6.6, 44, 5, OAK)
		metal(s * 16.8, 11, 0, 11.7, 12, 8, BRASS, 2, s * 16)
		metal(s * 18.3, 6.6, 0, 6.6, 8, 8.3, GOLD, 1.8, s * 24)
		metal(s * 16.8, 9.8, 3, 11.3, 11, 4.4, GOLD, 1.9, s * 38)
		block(s * 17.4, 11, 5.2, 7.5, 8.5, 1.3, WALNUT, 1.3, s * 36)
		metal(s * 20, 8, 2.7, 3.6, 13, 6, GOLD, 1.4, -s * 9)
		block(s * 18.7, 8.7, 5.6, 2.3, 7.3, 1.2, WALNUT, 1, -s * 3)
	metal(0, 20.5, 0, 47.9, 4.5, 32, BRASS, 1.3)
	metal(0, 19.4, 1, 48, 2.7, 32, GOLD, 1)
	block(0, 15.1, 1, 41.1, 8.2, 28, OAK, 3.9)
	block(0, 11.7, 0, 33.8, 5, 23, SHADE, 2.2)
	metal(0, 8, 12, 13.5, 13.6, 4.5, BRASS, 4)
	metal(0, 7.7, 14.1, 12, 12, 2.3, GOLD, 3.7)
	metal(0, 7.7, 15.3, 9, 9, 1.4, 0xcc641b, 2.8)
	metal(0, 7.7, 16.1, 5.4, 5.4, 1.2, GOLD, 1, 45)
	light(1, 6.5, 16.8, 1.9, 1.5, 0.6, LIGHT)
	metal(0, 16.2, 15.8, 23, 6, 5, GOLD, 1.4)
	block(0, 16.6, 18.2, 18, 2.4, 1.1, BLACK, 0.65)
	block(0, 31.7, 15, 36, 24, 4.6, BLACK, 4)
	metal(0, 31.1, 16.7, 34.5, 22, 3.4, BRASS, 3.4)
	block(0, 31.2, 18, 32.7, 20.1, 2.7, 0x123638, 3.3)
	block(0, 31, 18.9, 31, 18.8, 1.65, 0x216243, 3.7)
	for s in [-1, 1]:
		metal(s * 19, 31, 15, 3.4, 26, 5, GOLD, 0.9)
		stud(s * 19, 20.6, 18, 3.3, BRASS)
		stud(s * 19, 20.5, 18.5, 1.7, LIGHT)
		stud(s * 19, 26.5, 17.7, 1.8, LIGHT)
		if mood == "cheer" or (mood == "ask" and s > 0):
			for corner in [-1, 1]:
				light(s * 7 + corner * 1.5, 29, 20.1, 4.9, 1.7, 0.9, MINT, 0.56, corner * 36)
		else:
			light(s * 7, 29.5, 19.9, 6.2, 7.3, 0.8, MINT, 2.2)
			block(s * 7, 29.6, 20.4, 3.7, 4.9, 0.63, 0x173d2f, 1.3)
			light(s * 7 + 1.2, 28.4, 20.9, 1.8, 2.2, 0.7, MINT)
		light(s * 9.1, 35.3, 20, 3.8, 2.4, 1, 0xed6c58, 0.8)
		light(s * 12.9, 32.8, 20, 3.1, 0.83, 0.7, MINT, 0.29, s * -11)
		light(s * 12.8, 34.7, 20, 2.8, 0.8, 0.7, MINT, 0.3, s * 13)
		light(s * 1.55, 34, 20.5, 2.4, 1, 1, MINT, 0.3, s * 11)
		light(s * 2.9, 33.6, 20.4, 1.2, 1.8, 1, MINT, 0.4, s * 14)
	light(0, 33, 20.2, 1.5, 1.4, 1.2, MINT)
	metal(0, 43, 0, 48, 5, 36, BRASS, 1.4)
	metal(0, 42, 1, 48.5, 3.6, 35, GOLD, 1.1)
	block(0, 52, 17.4, 23, 13, 5, BLACK, 1)
	metal(0, 58.1, 19, 26, 3.4, 16, IRON)
	for s in [-1, 1]:
		stud(s * 17, 42.5, 18.7, 2.7, BRASS)
		metal(s * 12.2, 53.2, 19.7, 2.7, 12, 14, BRASS, 0.8, 0, 0, 35)
		metal(s * 12.2, 55, 22, 2.8, 4, 10, GOLD, 0.9, 0, 0, 35)
	for i in 3:
		var x: float = (i - 1) * 5.1
		var y: float = 52.7 + absf(i - 1) * 2.3
		metal(x, y, 22, 7.8, 3, 7, 0xda6319, 0.7, -8, 0, 11)
		metal(x, y - 0.7, 22.5, 7.6, 1.8, 7, GOLD, 0.7, -8, 0, 11)
		light(x + 1, y - 0.8, 25.9, 2, 0.9, 0.5, LIGHT, 0.2, -12)
	metal(-25.1, 48, 6, 6.2, 7, 7, BRASS, 2)
	metal(-27.3, 42, 7, 2.5, 15, 3, GOLD, 0.9, -11, 0, -19)
	metal(-28.5, 35, 9.7, 7.2, 7.6, 7, GOLD, 2.1)
	stud(-27.9, 33.7, 13, 2.2, LIGHT)
	glow(0, 31, 20, 23, 0x35db73, 0.17)
	glow(0, 7.7, 16, 11, 0xffac31, 0.27)


func _beacon(x: float, y: float, z: float, red := false) -> void:
	metal(x, y + 4.9, z, 11.4, 3.2, 11.3, IRON)
	metal(x, y + 3.3, z, 10.2, 2.4, 10, GOLD)
	metal(x, y, z, 8.5, 7.4, 8.5, 0xe75512, 2.4)
	light(x, y - 0.6, z + 1.6, 7.4, 7.6, 6.2, 0xff2318 if red else 0xff9221, 2.45)
	light(x, y - 0.4, z + 4.7, 4.4, 5.6, 1.6, 0xff7652 if red else 0xffdf68, 1.5)
	light(x, y + 0.2, z + 5.4, 2.4, 4.3, 0.9, WHITE, 0.73)
	glow(x, y, z + 4.7, 12, 0xff2817 if red else 0xff8617, 0.68)


func _cross(x: float, y: float, z: float, size: float, tone: int) -> void:
	block(x, y, z, size, size * 0.4, 1.2, tone)
	block(x, y, z + 0.05, size * 0.4, size, 1.2, tone)


func _medic(emergency: bool) -> void:
	frame(0, 0, 20, 6)
	_plinth(IRON, STEEL)
	block(2.1, 34.4, 0, 41.4, 51.2, 29, TEAL, 6.8)
	block(2.4, 33, 3.2, 40.6, 49.2, 25, 0xb78d61, 5.4)
	block(2.9, 32.8, 4.1, 40.3, 48.3, 25.4, ENAMEL, 5.6)
	block(2.3, 40, 3, 41.1, 35, 26, 0x327776, 2.7)
	block(3, 41, 15.5, 38.2, 34, 4.3, 0xf5d6a4, 1.7)
	_beacon(14.7, 5.9, 3, emergency)
	metal(-3.5, 7.3, 2, 12.7, 4.6, 10.8, IRON, 1.4)
	metal(-3.5, 8.4, 2, 15, 2, 12.5, GOLD)
	_cross(1, 16.6, 16.8, 13, TEAL)
	_cross(1, 16.4, 17.4, 11, 0x20976a)
	_cross(1, 16.4, 18, 9.6, 0x54e59f)
	for s in [-1, 1]:
		stud(1 + s * 14, 16, 17, 2.4, BRASS)
	metal(-1, 32.9, 17, 30, 20.2, 5, 0x325459, 3.3)
	block(-1, 32.8, 18.8, 28, 18, 4.4, 0x132e30, 3.2)
	block(-1, 32.7, 20, 25.7, 15.6, 3.1, 0x35936c, 2.9)
	light(-0.9, 32.4, 20.8, 24.2, 14.2, 2.4, 0xad2821 if emergency else 0x78d875, 2.65)
	if emergency:
		for s in [-1, 1]:
			light(-1 + s * 5.7, 30.6, 22, 2.5, 4.9, 1.3, LIGHT, 0.8)
		light(-1, 35.1, 22.1, 5.6, 4.9, 1.3, LIGHT, 1.6)
		block(-1, 35.1, 22.8, 3.1, 2.4, 0.7, SHADE, 0.82)
	else:
		for s in [-1, 1]:
			block(-1 + s * 6.5, 31, 22, 3.7, 1.55, 1.3, 0x1c3732, 0.45, s * 44)
			block(-1 + s * 4.4, 31, 22, 3.6, 1.54, 1.3, 0x1c3732, 0.45, -s * 44)
		block(-1, 35.4, 22.1, 5.8, 3.8, 1.3, 0x163331, 1.3)
		block(-1, 34.5, 22, 6.3, 1.9, 1.5, 0x163331)
	block(-11.5, 28.4, 22.3, 0.62, 6, 0.7, 0x386449, 0.2, 36)
	block(-11, 31.4, 22.3, 0.49, 5.4, 0.7, 0x386449, 0.2, 51)
	block(-11.5, 34, 22.3, 0.58, 7.4, 0.7, 0x386449, 0.2, -31)
	block(17.8, 32.9, 18.2, 6.1, 16, 3, SHADE, 0.9)
	for i in 3:
		metal(17.9, 29 + i * 4.1, 19.5, 4.3, 2.8, 2.1, GOLD)
	block(-0.6, 51.7, 17.5, 28.3, 15.4, 5.3, 0x59382a, 1.1)
	block(-0.6, 51.6, 18.8, 26.6, 13.1, 4.3, INK)
	block(-5.2, 53, 21, 13.2, 7.5, 7, ENAMEL, 1.5)
	block(-10.7, 53, 21.5, 3.3, 8.4, 7, 0xbb8259, 1)
	_cross(-5.1, 53, 24.3, 6.5, RUBY)
	block(6.3, 53.9, 21, 6.7, 6, 6.3, 0x822338, 1.4)
	block(6.3, 53.4, 22, 5.5, 5.6, 5.8, RUBY, 1)
	light(7.2, 52.6, 25, 1, 2.5, 0.8, 0xff9782)
	metal(6.3, 49.6, 21.6, 4.5, 2.7, 4.6, ENAMEL)
	metal(6.3, 48.3, 21.6, 4.8, 1.5, 5, BRASS)
	metal(-1, 58.8, 20, 32, 3.8, 12, STEEL)
	metal(-1, 57.5, 21, 32.3, 1.6, 11.6, ENAMEL)
	metal(-18, 12, 0, 12, 4.4, 5, IRON)
	metal(-22.3, 18, 0, 5.4, 15.4, 6.3, IRON)
	metal(-22.3, 47.8, 0, 5.4, 12, 5.7, STEEL)
	metal(-19.5, 53, 0, 9, 5.2, 6.1, IRON)
	block(-22.3, 34, 0, 9.2, 22, 9, 0x106458, 2.9)
	light(-22.3, 34, 2.6, 7.6, 18, 6.1, 0x25ba8b, 2)
	light(-21.5, 34, 5, 2.8, 16, 2.4, AQUA)
	glow(-22, 34, 4.6, 15, AQUA, 0.39)
	glow(-1, 32, 20, 17, 0xff3918 if emergency else 0x21ff9f, 0.16)
	for s in [-1, 1]:
		metal(-22.3, 34 + s * 9.2, 0, 11.8, 4.1, 11.6, BRASS, 1.3)
		metal(-22.3, 33.3 + s * 9.2, 0, 12, 1.9, 12, GOLD)
	metal(-19, 12.1, 0, 3.7, 6.7, 7.1, BRASS, 1.1)
	metal(-22.3, 20.9, 0, 7.3, 2.8, 8.2, STEEL)
	for i in 3:
		light(-24.7, 38.6 - i * 3.4, 5.7, 1 + i % 2, 1.7, 0.7, 0x78ffcd)
		block(17.8, 46 + i * 3.3, 18.2, 4.5, 1.5, 1.3, LEATHER)
	for i in 4:
		block(-14.8 + i % 2 * 30.4, 18.2 + i * 12, 17.6, 1.8, 2, 1.4, 0xb77341, 0.42, i * 30)


func _gauge(x: float, y: float, z: float, width: float, height: float) -> void:
	metal(x, y, z, width + 4, height + 4, 5.3, IRON, height * 0.36)
	metal(x, y, z + 2, width + 1.2, height + 1.2, 4.1, BRASS, height * 0.34)
	block(x, y, z + 3.4, width, height, 3.2, INK, height * 0.31)
	block(x, y, z + 4.4, width - 1.7, height - 1.7, 2.4, ENAMEL, height * 0.28)
	for i in 7:
		var a: float = (i - 3.0) * 22.0
		block(x + sin(deg_to_rad(a)) * width * 0.35, y - cos(deg_to_rad(a)) * height * 0.35,
			z + 5.7, 0.75, height * 0.14, 0.55, INK, 0.27, a)
	block(x + width * 0.124, y, z + 6, 1.15, height * 0.53, 0.8, RUBY, 0.42, 44)
	stud(x, y + height * 0.17, z + 6, width * 0.16, IRON)


func _press() -> void:
	frame(1, 0, 22, 6)
	_plinth(IRON, STEEL)
	block(-2, 39.7, -2, 43, 42, 27, 0x65433a, 3.1)
	metal(-2, 29, -2, 44, 26, 27.7, 0xbb5d19, 3.4)
	metal(-3, 19, 0, 37, 21, 28, 0xef8a17, 4.6)
	metal(-17.4, 4.7, -2, 16.4, 4.8, 6.3, 0x795346, 1.7)
	metal(-23.6, 15, -2, 5.1, 21, 6.1, IRON, 1.4)
	metal(-23.6, 13, -2, 6.5, 5, 7.5, GOLD, 1.3)
	metal(-10, 6.3, -2, 5.3, 10, 6.1, IRON, 1.6)
	metal(-15, 4.7, -2, 4.5, 6.4, 8, BRASS, 1.7)
	metal(8, 8, 0, 5, 8.6, 6, IRON, 1.6)
	metal(11.7, 5, 0, 12, 4.3, 6.6, STEEL, 1.6)
	metal(16, 11, 0, 4.7, 13, 6.2, IRON, 1.3)
	metal(-2, 20.3, 14.2, 31, 16.8, 5.6, 0x5b382e, 3)
	block(-2, 20.6, 15.4, 29, 14.5, 4.5, BLACK, 2.6)
	block(-2, 20.5, 16.2, 26.8, 11.8, 4.2, 0x391c27, 2.5)
	for s in [-1, 1]:
		light(-2 + s * 6.5, 20, 18.8, 7.4, 1.9, 1.3, 0xff4621, 0.64, -s * 24)
		light(-2 + s * 5.6, 21.8, 18.8, 2, 4, 1.2, 0xf44020, 0.65)
		glow(-2 + s * 6.5, 20, 18, 11, 0xff2e09, 0.29)
		metal(s * 18.6, 43, 13, 6.4, 34, 8.6, 0xe5761b, 1.3)
		metal(s * 17, 43, 15.6, 2.3, 24, 5, BRASS)
		stud(s * 19, 43, 17.6, 1.8, IRON)
	for i in 3:
		metal(-23, 24.2, -10 + i * 7, 5.8, 12.6, 5.3, IRON, 1)
		block(-23.4, 40 + i * 4.9, -1, 2.6, 2.3, 13, BLACK)
	block(0, 42.7, 14, 32, 24, 4.4, 0x21151f, 1)
	metal(0, 30, 14.3, 46, 7.8, 11.5, 0xffa512, 1.8)
	for i in 5:
		block(i * 7 - 14, 30, 19.9, 3.8, 8.6, 1.1, 0x322632, 0.32, 24)
	for i in 4:
		metal(-11 + i * 7.4, 36.3, 16.8, 6.2, 8.8, 4.4, STEEL, 1, 0, 0, -8)
		metal(-11 + i * 7.4, 39.3, 17.2, 5.8, 4.7, 4.2, 0xb09881, 0.9, 21)
		metal(-11 + i * 7.4, 50.2, 16.8, 6.2, 8.6, 4.5, 0x736774, 0.95, -12)
	for s in [-1, 1]:
		stud(s * 19, 30, 20.4, 4.6, IRON)
		stud(s * 19, 30, 20.9, 2.7, STEEL)
	metal(0, 57.1, 16, 44, 10, 11, 0xe07a16, 2)
	metal(0, 56, 21, 31, 5.1, 2.5, BRASS, 1.8)
	block(6, 56.3, 22.1, 11, 2.6, 1, INK, 1)
	for s in [-1, 1]:
		metal(s * 18.8, 57.9, 17, 7, 12.2, 13, IRON, 1.6)
		stud(s * 18.8, 56.6, 23.9, 2.7, BRASS)
	metal(19, 23, 7, 4.4, 15, 4.6, STEEL)
	_gauge(19, 16, 8, 12.8, 13.1)


func _mechanism() -> void:
	frame(1.3, 0, 17, 6)
	_plinth(WALNUT, BRASS)
	_timber(6.5, 34.5, 0, 33.2, 45, 26.7, OAK)
	metal(6.5, 13, 0, 34, 4.8, 28, GOLD, 1.4)
	metal(-7.4, 34, 11.6, 4.4, 44.8, 4, BRASS, 0.7)
	metal(20.3, 34, 11.6, 4.4, 44.8, 4, BRASS, 0.7)
	_beacon(4, 7, 5)
	_beacon(15.5, 7, 5)
	_gauge(6.7, 24, 13, 24, 16.4)
	metal(7, 46, 16, 18.7, 22.2, 6, BRASS, 2.2)
	metal(7, 45.3, 18, 17.6, 21.2, 5.5, GOLD, 2.1)
	block(7, 45.2, 19.9, 8.1, 15.7, 3, SHADE, 1.5)
	for s in [-1, 1]:
		for t in [-1, 1]:
			stud(7 + s * 6.5, 45.3 + t * 7.1, 20.9, 2.2, BRASS)
	metal(7, 49, 21.7, 7, 6, 6, IRON, 1.4)
	metal(11.6, 43, 25, 4.4, 19, 5, IRON, 1.5, 36, 14, -22)
	metal(11.2, 42.6, 26, 2.6, 17.3, 4.1, STEEL, 0.85, 36, 14, -22)
	block(16.6, 36.3, 28.3, 9.2, 9.6, 9, SHADE, 3)
	metal(16.4, 35.2, 29, 8.6, 8.9, 9.5, RUBY, 3)
	light(17.1, 33.2, 33.7, 3.2, 1.6, 0.7, 0xff8270, 0.68, 15)
	_timber(-17, 48, 0, 16.2, 20, 20, WALNUT)
	metal(-17, 39.4, 0, 17.7, 5, 20.8, BRASS, 1.4)
	metal(-17, 37.9, 0, 18.2, 3.7, 21, GOLD, 1.1)
	metal(-17, 24.7, 0, 7, 27.8, 7.6, STEEL, 1.8)
	metal(-17, 10.2, 0, 12.7, 5.8, 11.4, BRASS, 1.66)
	metal(-17, 8.9, 0, 11.6, 3.3, 10.8, GOLD, 1.4)
	for i in 3:
		metal(-17, 18.6 + i * 7.1, 0, 14.8, 3.7, 14, TEAL, 1.4)
		light(-17, 18 + i * 7.1, 0, 15, 2.1, 15.1, AQUA, 0.87)
		light(-15, 17.7 + i * 7.1, 7.4, 6.1, 1.6, 1.1, 0xafffea, 0.68)
	metal(-13.6, 50, 11, 17, 17.7, 6.5, IRON, 1.6)
	metal(-13.6, 49.9, 12.2, 15.3, 15.6, 5.6, 0x966759, 1.2)
	for i in 3:
		block(-14, 46 + i * 4.1, 14.9, 11.5, 2.4, 2.4, INK)
	for s in [-1, 1]:
		stud(-13.6 + s * 6.1, 44, 15.4, 1.8)
		stud(-13.6 + s * 6.1, 55.9, 15.4, 1.8)
	light(-18.4, 5.3, 0, 1.5, 6.2, 1.6, AQUA, 0.5, 24)
	light(-14.8, 3.3, 0, 6.1, 1.4, 1.5, AQUA, 0.5, 22)
	light(-11.3, 6.4, 0, 1.2, 5.1, 1.5, AQUA, 0.5, -19)
	light(-7, 7.4, 0, 8.1, 1.5, 1.6, AQUA, 0.45, -21)
	light(-2.3, 8.2, 0, 1.5, 6.2, 1.7, AQUA, 0.5, -23)
	light(-25.2, 14.4, 0, 6.6, 1.4, 1.6, AQUA, 0.42, -51)
	light(-26.2, 18.2, 0, 4.6, 1.3, 1.5, AQUA, 0.42, 29)
	glow(-17, 25, 6, 19, 0x1afdee, 0.35)
	glow(-17, 7, 3, 15, 0x10faff, 0.34)


func _candle(x: float, y: float, z: float) -> void:
	block(x, y, z, 5.3, 8.3, 5.3, 0xc7752b, 1.3)
	block(x, y - 2, z, 5.5, 5.7, 5.5, 0xffcc68, 1.4)
	block(x + 1, y - 1, z + 2.6, 1.8, 6, 1.4, LIGHT, 0.65)
	block(x, y - 5.3, z, 0.9, 3, 1, SHADE)
	light(x, y - 8, z, 3.3, 5.1, 3.2, 0xff7613, 1.3)
	light(x, y - 9, z + 0.3, 1.6, 6.2, 2.1, 0xffb62d, 0.6)
	light(x, y - 7.6, z + 1.6, 1.5, 3.4, 1.1, 0xfff19c)
	glow(x, y - 8, z + 1, 13, 0xff9213, 0.8)


func _altar() -> void:
	frame(0, 0, 14, 5)
	block(0, 61.2, -1, 55, 10.2, 32, 0x583a34, 2.1)
	block(0, 57, 0, 47, 8, 26, 0x846056, 1.4)
	block(0, 47, 1, 29.6, 21, 22.6, 0x917062, 4.3)
	block(0, 39, -1.6, 40, 6, 22, 0xe19353, 1.6)
	block(0, 38.4, -1, 33, 4.6, 24, 0xaa6b4f, 1.9)
	light(0, 36.6, 1, 20, 2, 15, 0xff6830, 0.6)
	for i in 7:
		block(i * 8 - 24, 60.4 + i % 3 * 1.6, 14, 7.8, 9, 8.4, 0x835746 + i % 2 * 0x110e06, 1)
	for s in [-1, 1]:
		block(s * 16, 46, 0, 11.7, 18, 19, 0x624839, 2.8, -s * 23)
		block(s * 20, 39, 4, 11.5, 9, 12, 0x9d694e, 2.6, -s * 30)
		block(s * 23.2, 34, 4, 9.2, 13.3, 11, 0x966b53, 3.2, -s * 14)
		block(s * 24.8, 28.7, 4, 6.7, 11.3, 9.8, 0xd29a66, 2.5, s * 13)
		block(s * 22, 23.4, 4, 4.4, 10, 7, 0xf3af6a, 1.7, -s * 37)
		block(s * 18.9, 20.4, 4, 3.4, 5.5, 4, CREAM, 1, -s * 52)
		block(s * 20.7, 34.3, 9, 7.6, 3.4, 5.1, 0x484527, 1.3, s * 19)
		block(s * 18.7, 34, 10.1, 5.4, 2.9, 4, 0x848624, 1.1, s * 18)
		_candle(s * 13.6, 34, 2)
		_candle(s * 24, 53.1, 9.2)
		for i in 3:
			block(s * (12 + i * 3), 55.2 - i % 2 * 1.6, 11.4, 5.8, 4.3, 6, 0x626023, 0.92, i * 11)
			block(s * (12 + i * 3), 54 - i % 2 * 1.6, 12, 4, 3.4, 5.8, 0x94902b, 0.92, i * 11)
	block(0, 46.5, 11.2, 24, 18.6, 5.3, 0xb2825c, 3.5)
	block(0, 46.8, 13, 20.7, 15.8, 3, SHADE, 3)
	block(-2, 42, 14.8, 11, 2.1, 1.9, 0xfdad4c)
	block(4, 45, 14.8, 2.4, 7.7, 1.9, 0xfdad4c)
	block(1.5, 48, 14.8, 7.2, 2.2, 1.9, 0xfdad4c)
	block(-2, 46.5, 14.8, 2.2, 4.7, 2, 0xfdad4c)
	block(0, 45.1, 14.8, 3.6, 1.7, 1.9, 0xfdad4c)
	block(-7, 46.5, 14.8, 2.1, 11, 2, 0xfdad4c)
	block(0, 52.1, 14.8, 15.9, 2, 2, 0xfdad4c)
	block(7.9, 48.1, 14.8, 1.8, 8.4, 2, 0xfdad4c)
	# Two stepped cuts around the brilliant center form the crown and girdle.
	block(0, 17, 5, 21, 30, 18, 0xde112b, 9.6, 7, 13, -9, CRYSTAL)
	block(0, 17, 5, 20, 29, 21, 0xfa251d, 9.5, 7, 13, -9, CRYSTAL)
	light(1.1, 16.4, 15.7, 3.4, 0.68, 1.7, 0xffbbb0, 0.28, 23)
	light(1.1, 16.4, 15.8, 0.69, 4.4, 1.8, 0xffefcb, 0.28, 23)
	light(1.4, 31.4, 5.5, 1.8, 1.45, 1.4, 0xffb25a, 0.55, 4)
	glow(0, 29, 9, 22, 0xff1926, 0.44)
	for s in [-1, 1]:
		block(s * 16.3, 12.2 + s * 2.2, 6.4, 5.3, 7.3, 4.8, 0xdb1426, 2.3, -s * 12, s * 25, 0, CRYSTAL)
		light(s * 16.6, 11.2 + s * 2.2, 8.5, 2.4, 2.4, 1.4, 0xff5732, 0.4, 45)


func _broadcast(calling: bool) -> void:
	frame(0, 0, 45, 4)
	_timber(-9, 39, -14, 15, 56, 13, OAK)
	_timber(-14, 38, -14, 6, 56, 13.8, WALNUT)
	_timber(-14.8, 39, -7, 1.6, 57, 1.6, OAK)
	metal(-9, 14.7, -14, 17, 4.1, 14.6, BRASS)
	_beacon(-9, 8.4, -14)
	for i in 3:
		metal(-14 + i * 5, 8.3, -9, 0.85, 10.3, 1.4, BRASS)
	metal(-9, 4.6, -14, 11.7, 1.8, 11.5, BRASS)
	for i in 2:
		metal(-9, 29.6 + i * 28, -14, 16.5, 6.3, 15, IRON, 1.2)
		stud(-14, 29.6 + i * 28, -6.5, 3.1)
		metal(-17.4, 29.6 + i * 28, -14, 1.8, 2.6, 3, BRASS)
	_timber(-8, 54, 0, 16, 17, 14, WALNUT)
	metal(-8, 53.5, 6.4, 13.7, 14, 3.8, BRASS, 2.1)
	metal(-8, 53.5, 8.4, 11, 11, 2.8, IRON, 1.8)
	for i in 3:
		block(-8, 51 + i * 2.9, 9.8, 8, 1.5, 1, BLACK)
	metal(-15, 52, 1, 4.6, 6, 6.2, STEEL)
	metal(-16, 52, 1, 4.1, 3.5, 3.8, BRASS)
	block(-18, 49, -15, 2.1, 21, 2.8, INK, 0.9, 0, 0, 19)
	block(-18, 53, -7.8, 2.1, 2.4, 19, INK, 0.9, 0, 0, -20)
	block(-18, 38.7, -11.6, 2.1, 11.4, 2.8, INK, 0.9, 0, 0, 48)
	metal(-6, 25, -3, 17.4, 18.4, 20.3, IRON, 5.9)
	metal(-6, 25, -5, 20.1, 20.3, 5.8, BRASS, 6.5)
	metal(-6, 25, -3, 20, 20, 3, GOLD, 6)
	block(-6, 25, 6, 17, 17, 5, 0x381d1d, 5.3)
	# Twelve staves flare outward around an open throat, with a brass lip.
	for i in 12:
		pivot(-6, 25, 3, i * 30.0)
		for j in 3:
			var r: float = 8.6 + j * 3.7
			metal(-6, 25 - r, 3.5 + j * 9.6, r * 0.60 + 1.7, 2.7, 11.52, STEEL, 0.7, 0, 0, -21)
			metal(-6, 26.6 - r, 3.5 + j * 9.6, r * 0.62 + 1.2, 1.8, 11.7, 0x96532b + j * 0x1f1308, 0.45, 0, 0, -21)
		metal(-6, 7.1, 28.6, 10.7, 2.9, 3.3, GOLD, 0.7)
		reset()
	block(-7, 41, -2, 2.2, 11.7, 2.7, INK, 0.88, 0, 0, 43)
	block(-7, 43.7, 6, 2.2, 2.3, 11, INK, 0.88, 0, 0, -12)
	block(-7, 40, 10, 2.2, 6.6, 2.7, INK, 0.88, 0, 0, -18)
	metal(-6, 25, 12, 7.7, 7.8, 12, BRASS, 2.7)
	metal(-6, 25, 18, 8.6, 9.5, 4.2, GOLD, 2.8)
	stud(-6, 25, 20.3, 4.6, 0xe58822)
	if calling:
		light(-6, 25, 20.9, 3.9, 4.2, 1.1, 0xffae32, 1.38)
		glow(-6, 25, 21, 15, 0xff9a24, 0.45)


func build(speaker: String, mood: String) -> bool:
	match speaker:
		"储蓄机": _savings(mood)
		"播报": _medic(mood == "alarm")
		"屏幕": _press()
		"机关": _mechanism()
		"祭坛": _altar()
		"广播": _broadcast(mood == "cheer")
		_:
			return false
	return true
