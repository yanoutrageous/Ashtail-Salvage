extends Node2D

const GOLD := Color("#ffce81")
const JADE := Color("#9eeed0")
const CORE := Color("#fff2cd")
const FONT := preload("res://assets/fonts/PlayerUIFont.tres")

var paths: Array[Dictionary] = []
var scan_rect := Rect2()
var phase := 0.0


func apply_paths(next_paths: Array[Dictionary], animation_phase: float) -> void:
	paths = next_paths
	phase = animation_phase
	visible = not paths.is_empty()
	queue_redraw()


func show_scan_rect(rect: Rect2) -> void:
	scan_rect = rect
	visible = rect.has_area()
	queue_redraw()


func _draw() -> void:
	if scan_rect.has_area():
		_draw_scan_corners()
	for path in paths:
		var anchor: Vector2 = path["anchor"]
		var foot: Vector2 = path["foot"]
		var tint: Color = path.get("color", JADE)
		var direction := (anchor - foot).normalized()
		var length := minf(113.0, maxf(0.0, foot.distance_to(anchor) - 22.0))
		var normal := Vector2(-direction.y, direction.x)
		var start := anchor - direction * length
		# The tapered strip and moving dots stop at the landing, so they do not
		# draw a line across furniture or on top of the player's silhouette.
		if length > 12.0:
			draw_colored_polygon(PackedVector2Array([
				start, anchor + normal * 5.0, anchor - normal * 5.0,
			]), Color(tint, 0.18))
			for index in range(9):
				var travel := fposmod(float(index) / 9.0 + phase * 0.72, 1.0)
				var point := start.lerp(anchor, travel)
				var offset := sin(float(index) * 2.4) * (3.0 + travel * 5.0)
				_diamond(point + normal * offset, 3.2 + travel * 1.8, Color(tint, 0.53 + travel * 0.42))
		var caption := String(path.get("caption", ""))
		if bool(path.get("door", false)):
			_caption(anchor, caption, tint, 43.0 if bool(path.get("below", false)) else -54.0)
			continue
		var peak := anchor - Vector2(0.0, float(path.get("height", 25.0)))
		if not caption.is_empty():
			_caption(peak, caption, tint, -28.0)
		var glimmer := 0.83 + 0.17 * cos(phase * TAU)
		draw_colored_polygon(PackedVector2Array([
			anchor, peak + Vector2(5.0, 4.0), peak - Vector2(5.0, -4.0),
		]), Color(tint, 0.21 * glimmer))
		_diamond(peak, 14.0, Color(tint, 0.20))
		_diamond(peak, 9.0, Color(tint, 0.95))
		_diamond(peak, 4.6, CORE)
		_diamond(peak + Vector2(10.0, 5.0), 2.5, Color(tint, 0.58 * glimmer))


# Project the point with the floor, but typeset in screen units so the
# room's perspective compression never distorts characters.
func _caption(anchor: Vector2, text: String, tint: Color, lift: float) -> void:
	var transform := get_global_transform()
	var screen := (transform * anchor + Vector2(0, lift)).round()
	var scale_xy := transform.get_scale().abs().max(Vector2.ONE * 0.01)
	draw_set_transform(transform.affine_inverse() * screen, 0, Vector2.ONE / scale_xy)
	var width := ceilf(FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x * 0.5)
	var box := Rect2(-width - 12, -14, width * 2 + 24, 28)
	draw_rect(box.grow(2), Color("#091313df"))
	draw_rect(box, Color("#142226fa"))
	draw_rect(box, Color(tint, 0.76), false, 1.0)
	_diamond(Vector2(box.position.x, 0), 3, tint)
	_diamond(Vector2(box.end.x, 0), 3, tint)
	draw_string(FONT, Vector2(-width, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, tint)
	draw_set_transform(Vector2.ZERO)


func _draw_scan_corners() -> void:
	var left := scan_rect.position.x
	var right := scan_rect.end.x
	var top := scan_rect.position.y
	var bottom := scan_rect.end.y
	var length := 13.0
	for corner in [Vector2(left, top), Vector2(right, top), Vector2(left, bottom), Vector2(right, bottom)]:
		var sx := 1.0 if corner.x == left else -1.0
		var sy := 1.0 if corner.y == top else -1.0
		draw_line(corner, corner + Vector2(length * sx, 0.0), Color("#142f30"), 5.0)
		draw_line(corner, corner + Vector2(0.0, length * sy), Color("#142f30"), 5.0)
		draw_line(corner, corner + Vector2(length * sx, 0.0), JADE, 2.5)
		draw_line(corner, corner + Vector2(0.0, length * sy), JADE, 2.5)
	_diamond(Vector2(right - 17.0, top - 3.0), 4.0, CORE)


func _diamond(at: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(0.0, -radius), at + Vector2(radius, 0.0),
		at + Vector2(0.0, radius), at + Vector2(-radius, 0.0),
	]), color)
