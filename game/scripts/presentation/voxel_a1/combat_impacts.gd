extends Node2D
## Transient combat information in the same projection as the actor pass.
## The overlay supplies de-duplicated simulation events, never button presses.

const Motion := preload("res://scripts/presentation/art24/art24_motion_settings.gd")
const FONT := preload("res://assets/fonts/PlayerUIFont.tres")
const ROOM := G41RuntimeLayout.ROOM_RECT
const INK := Color("#14131a")
const HIT := Color("#fff0c8")
const HEAVY := Color("#ffbd4d")
const HURT := Color("#ff9177")
const SHIELD := Color("#a0efff")
const LIFETIME := 0.66
const LIMIT := 12

var marks: Array[Dictionary] = []
var last_foes: Array = []
var hero := Vector2.ZERO
var facing := Vector2.DOWN
var recovery := 1.0
var buffered := false
var engaged := false
var still := false


func reset() -> void:
	marks.clear()
	last_foes = []
	engaged = false
	hide()


func advance(delta: float, events: Array[Dictionary], snapshot: Dictionary, foot: Vector2, aim: Vector2) -> void:
	engaged = bool(snapshot.get("active", false))
	if not engaged and events.is_empty() and marks.is_empty():
		hide()
		return
	still = Motion.reduce_motion_enabled()
	hero = foot
	facing = aim.normalized()
	var attack: Dictionary = snapshot.get("attack_input", {})
	var duration := maxf(0.001, float(attack.get("cooldown_maximum_seconds", 0.0)))
	recovery = clampf(1.0 - float(attack.get("cooldown_remaining_seconds", 0.0)) / duration, 0.0, 1.0)
	buffered = bool(attack.get("buffered", false))
	for index in range(marks.size() - 1, -1, -1):
		marks[index].age += delta
		if marks[index].age >= LIFETIME:
			marks.remove_at(index)
	var foes: Array = snapshot.get("enemies", [])
	if not events.is_empty():
		_apply_hits(events, foes)
	if not foes.is_empty():
		last_foes = foes
	visible = engaged or not marks.is_empty()
	queue_redraw()


func _apply_hits(events: Array[Dictionary], foes: Array) -> void:
	var guards := {}
	for event in events:
		var id := String(event.get("enemy_id", ""))
		match event.get("event_type", &""):
			&"guard_blocked":
				guards[id] = true
			&"enemy_damaged":
				# A killing blow can also retire the encounter within this tick.
				var point := _enemy_position(id, foes)
				if point == Vector2.INF:
					point = _enemy_position(id, last_foes)
				if point == Vector2.INF:
					continue
				var amount := str(int(event.get("damage", 0)))
				var critical := bool(event.get("critical", false))
				if guards.erase(id):
					_mark(point, "格挡 " + amount, SHIELD, 17)
				elif critical:
					_mark(point, "暴击 " + amount, HEAVY, 23)
				else:
					_mark(point, amount, HIT, 22)
				marks.back()["defeated"] = int(event.get("hp", 1)) == 0
			&"player_attack_interrupted":
				_mark(hero, "受击打断", HEAVY, 17)
			&"player_damaged":
				var loss := int(event.get("actual_hp_loss", 0))
				var absorbed := int(event.get("absorbed", 0))
				if absorbed > 0:
					_mark(hero, "护盾 -" + str(absorbed), SHIELD, 17)
				if loss > 0:
					_mark(hero, "-" + str(loss), HURT, 22)
				# One bearing per impact, even when some damage broke through a shield.
				var source := String(event.get("source_id", ""))
				if (loss > 0 or absorbed > 0) and not source.is_empty():
					var origin := _enemy_position(source, foes)
					if origin == Vector2.INF:
						origin = _enemy_position(source, last_foes)
					if origin.is_finite() and origin.distance_squared_to(hero) > 1.0:
						marks.back()["incoming"] = (origin - hero).normalized()


func _enemy_position(id: String, foes: Array) -> Vector2:
	for foe: Dictionary in foes:
		if foe.get("enemy_id", "") == id:
			return ROOM.position + Vector2(foe.pos) * ROOM.size
	return Vector2.INF


func _mark(at: Vector2, label: String, color: Color, px: int) -> void:
	# Stagger overlapping values without moving their contact points.
	var lane := 0
	for previous in marks:
		if at.distance_squared_to(previous.at) < 66.0 * 66.0 and previous.age < 0.40:
			lane = (int(previous.lane) + 1) % 3
	if marks.size() >= LIMIT:
		marks.pop_front()
	var half := roundf(FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5)
	marks.append({"at": at, "age": 0.0, "label": label, "color": color, "px": px, "lane": lane, "half": half})


# A spent brass tag stamped around the original number. No second floating
# label or new particle node when several enemies fall on the same tick.
func _draw_stamp(half: float, alpha: float) -> void:
	var left := -half - 27.0
	var right := half + 7.0
	var tag := PackedVector2Array([
		Vector2(left, -16), Vector2(left + 7, -23), Vector2(right, -23),
		Vector2(right, 5), Vector2(left + 7, 5), Vector2(left, -2), Vector2(left, -16)
	])
	draw_colored_polygon(tag.slice(0, 6), Color(INK, alpha * 0.93))
	draw_polyline(tag, Color(HEAVY, alpha), 1.8)
	draw_polyline(PackedVector2Array([Vector2(left + 6, -9), Vector2(left + 11, -4), Vector2(left + 20, -15)]), Color(HEAVY, alpha), 3.5)


func _draw_bearing(mark: Dictionary, axes: Vector2) -> void:
	var elapsed := float(mark.age) / 0.36
	if elapsed >= 1.0:
		return
	var toward := (Vector2(mark.incoming) * axes).normalized()
	var radius := 43.0 if still else 43.0 + 11.0 * (1.0 - smoothstep(0.0, 0.46, elapsed))
	var at := hero + (Vector2(0, -19) + toward * radius) / axes
	draw_set_transform(at, toward.angle(), Vector2.ONE / axes)
	var alpha := 1.0 - smoothstep(0.55, 1.0, elapsed)
	var wedge := PackedVector2Array([Vector2(7, -12), Vector2(-3, 0), Vector2(7, 12)])
	draw_polyline(wedge, Color(INK, alpha), 8.0)
	draw_polyline(wedge, Color(mark.color, alpha), 4.5)


func _draw_contact(at: Vector2, mark: Dictionary, axes: Vector2) -> void:
	# Short, local sparks. No camera impulse, random gameplay draws or time stop.
	var finish := bool(mark.get("defeated", false))
	var crit := Color(mark.color) == HEAVY
	var elapsed := float(mark.age) / (0.31 if finish else 0.18)
	if elapsed >= 1.0 or still:
		return
	var size_factor := 1.34 if finish else (1.18 if crit else 0.91)
	var count := 10 if finish else 6
	var tint := Color(mark.color)
	var flare := Color("#ffaf53") if tint in [HIT, HEAVY] else tint
	draw_set_transform(at, 0.0, Vector2.ONE / axes)
	for i in count:
		var axis := Vector2.from_angle(TAU * float(i) / count + 0.31)
		var reach := (23.0 if i % 2 == 0 else 15.0) * size_factor
		var tip := axis * (4.0 + reach * (0.31 + 0.69 * (1.0 - pow(1.0 - elapsed, 3.0))))
		var tail := tip - axis * reach * 0.74 * (1.0 - elapsed)
		var side := axis.orthogonal() * (2.4 if i % 2 == 0 else 1.4) * (1.0 - elapsed)
		var ember := tail.lerp(tip, 0.36)
		var color := Color(flare if i % 2 else tint, 1.0 - elapsed * elapsed)
		draw_colored_polygon(PackedVector2Array([tip, ember + side, tail, ember - side]), color)
		if finish and i % 2:
			var chip := (tip * 1.22 + Vector2(0, 16.0 * elapsed * elapsed)).round()
			draw_rect(Rect2(chip, Vector2.ONE * ceilf(4.0 * (1.0 - elapsed))), color)


func _draw() -> void:
	var world := get_global_transform()
	var inverse := world.affine_inverse()
	var scale_xy := world.get_scale().abs().max(Vector2.ONE * 0.01)
	if engaged:
		# Screen-space ellipse stays aligned to the actor's feet even when
		# the room camera changes aspect during a transition.
		draw_set_transform(hero, 0.0, Vector2(1.0, 0.52) / scale_xy)
		var gold := Color("#ffcd71") if buffered else Color("#9de3c4")
		draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 32, Color(INK, 0.84), 5.0)
		draw_arc(Vector2.ZERO, 21.0, -PI * 0.5, TAU * recovery - PI * 0.5, 32, Color(gold, 0.94 if recovery < 1.0 else 0.66), 2.5)
		var normal := facing.orthogonal()
		var tip := facing * 32.0
		draw_colored_polygon(PackedVector2Array([tip, facing * 23.0 + normal * 6.0, facing * 23.0 - normal * 6.0]), gold)
	for mark in marks:
		var t := float(mark.age) / LIFETIME
		var rise := 0.0 if still else 27.0 * (1.0 - pow(1.0 - t, 3.0))
		var outgoing := mark.has("defeated")
		if outgoing:
			var contact := Vector2(mark.at) - Vector2(0, 19)
			_draw_contact(contact.move_toward(hero - Vector2(0, 18), 9.0), mark, scale_xy)
		elif mark.has("incoming"):
			_draw_bearing(mark, scale_xy)
		var finish := bool(mark.get("defeated", false))
		var height := 78.0 if outgoing else 72.0
		var lean := 0.0
		if outgoing and absf(Vector2(mark.at).x - hero.x) > 5.0:
			lean = signf(Vector2(mark.at).x - hero.x) * 28.0
		var offset := Vector2(lean, -height - rise - float(mark.lane) * 24.0)
		var p := (world * Vector2(mark.at) + offset).round()
		var px := int(mark.px)
		var label := String(mark.label)
		var half := float(mark.half)
		var alpha := 1.0 - smoothstep(0.63, 1.0, t)
		var punch := 1.0 if still else 1.0 + 0.16 * (1.0 - smoothstep(0.0, 0.21, t))
		if finish:
			p.x += 10.0
			if not still:
				punch += 0.14 * (1.0 - smoothstep(0.0, 0.12, t))
		draw_set_transform(inverse * p, 0, Vector2.ONE * punch / scale_xy)
		if finish:
			_draw_stamp(half, alpha)
		draw_string_outline(FONT, Vector2(-half, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(INK, alpha))
		draw_string(FONT, Vector2(-half, 0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(mark.color, alpha))
	draw_set_transform(Vector2.ZERO)

