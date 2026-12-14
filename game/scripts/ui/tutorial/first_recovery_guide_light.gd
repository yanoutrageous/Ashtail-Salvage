extends Node2D

const Hint := preload("res://scripts/core/input/semantic_action_hint.gd")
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
		var reach := 121.0 if path.get("short",false) or not path.get("door",false) else 520.0
		var length := minf(reach, maxf(0.0, foot.distance_to(anchor) - 40.0))
		var normal := Vector2(-direction.y, direction.x)
		var start := anchor - direction * length
		if length > 18.0:
			var n := 3 if reach > 200.0 else 1
			for i in n:
				var u := fposmod(phase * 1.26 / n + (float(i)+0.5)/n,1.0)
				var p := start.lerp(anchor,u)
				var power := minf(1.0, minf(u,1.0-u)*8.0+0.16)
				var wake := p - direction * minf(56.0,length*u)
				if wake.distance_squared_to(p)>1:
					draw_colored_polygon(PackedVector2Array([wake,p+normal*5,p+direction*7,p-normal*5]),Color(tint,power*0.28))
					draw_line(wake,p,Color(tint,0.75*power),1.8)
				_diamond(p,10*power,Color(tint,0.28))
				_diamond(p,5.3*power,CORE)
				for j in 4:
					var mote := p - direction * minf(length*u,9+j*12)
					_diamond(mote+normal*sin(phase*6+j*4+i)*(4+j*2), (3.2-0.5*j)*power,Color(tint,power))
			for j in 2:
				var tip := anchor-direction*(5.0+j*17.0+4.0*cos(phase*TAU))
				var base := tip-direction*9
				var shape := PackedVector2Array([base+normal*10,tip,base-normal*10])
				draw_polyline(shape,Color("#102027b8"),7.0)
				draw_polyline(shape,tint if j else CORE,4.0)
		var caption := String(path.get("caption", ""))
		if bool(path.get("door", false)):
			var key: StringName = {Vector2i.UP:&"move_up", Vector2i.LEFT:&"move_left", Vector2i.RIGHT:&"move_right", Vector2i.DOWN:&"move_down"}.get(path.get("direction"),&"")
			if key != &"" and not Hint.touch_active():
				var binding := Hint.current_compact_display_label(key)
				var across := anchor - foot
				var vertical: bool = key in [&"move_up", &"move_down"]
				var align_key: StringName = &""
				if vertical and absf(across.x) > 60.0:
					align_key = &"move_right" if across.x > 0 else &"move_left"
				elif not vertical and absf(across.y) > 54.0:
					align_key = &"move_down" if across.y > 0 else &"move_up"
				if align_key != &"":
					binding = Hint.current_compact_display_label(align_key) + " 再 " + binding
				caption = binding + "  " + caption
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
	var px := 20 if Hint.touch_active() else 16
	var width := ceilf(FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5)
	var box := Rect2(-width - 12, -px * 0.5 - 6, width * 2 + 24, px + 12)
	draw_rect(box.grow(2), Color("#091313df"))
	draw_rect(box, Color("#142226fa"))
	draw_rect(box, Color(tint, 0.76), false, 1.0)
	_diamond(Vector2(box.position.x, 0), 3, tint)
	_diamond(Vector2(box.end.x, 0), 3, tint)
	draw_string(FONT, Vector2(-width, roundf(px * 0.375)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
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
