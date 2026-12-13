extends Node2D
## Mouse-only, read-only targeting for the layered voxel stage.

const Room := preload("res://scripts/gameplay/runtime/g41_runtime_layout.gd")
const Combat := preload("res://scripts/gameplay/combat/g41_combat_simulation.gd")
const Weapons := preload("res://scripts/gameplay/combat/field_weapons.gd")
const FONT := preload("res://assets/fonts/PlayerUIFont.tres")
const INK := Color("#16141c")
const GROUND := Color("#ffe8b9")
const TARGET := Color("#a4f4d1")
const CAUTION := Color("#ffca72")

var _point := Vector2.INF
var _allowed: Callable
var _anchor := Vector2.INF
var _edges := Vector2.ZERO
var _note := ""
var _label := Rect2()


func _ready() -> void:
	z_as_relative = false
	z_index = 810
	get_window().mouse_exited.connect(reset)
	get_window().focus_exited.connect(reset)
	reset()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		reset()


func reset() -> void:
	_point = Vector2.INF
	_anchor = Vector2.INF
	_note = ""
	_label = Rect2()
	hide()


func observe(event: InputEvent, allowed: Callable) -> void:
	if event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseMotion or event.is_pressed():
			_point = event.position
			_allowed = allowed
	elif (
		event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventJoypadButton
		or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5)
		or event.is_action_pressed(&"attack") or event.is_action_pressed(&"weapon_skill")
	):
		reset()


func advance(snapshot: Dictionary) -> void:
	if _point == Vector2.INF:
		return
	_anchor = Vector2.INF
	_note = ""
	_label = Rect2()
	if not _allowed.call(_point):
		# Transient UI and save guards can go away without mouse motion.
		hide()
		return
	# Re-evaluate the stationary pointer as the camera and actors move.
	var world := get_global_transform_with_canvas()
	var enemy: Dictionary = enemy_at(_point) if snapshot.get("active", false) else {}
	if not enemy.is_empty():
		var player: Dictionary = snapshot.player
		var origin := Vector2(player.get("simulation_pos", player.pos))
		var weapon := StringName(snapshot.get("field_weapons", {}).get("selected", Weapons.AXE))
		_anchor = world * Room.local_to_world(enemy.pos)
		_edges = _model_edges(get_parent().get("enemies")[enemy.enemy_id], world)
		_note = _obstruction(origin, enemy, weapon, snapshot.get("arena_obstacles", []))
		if not _note.is_empty():
			_label = _place_note(world * Room.local_to_world(player.pos))
	visible = _anchor != Vector2.INF or Room.ROOM_RECT.has_point(world.affine_inverse() * _point)
	if visible:
		queue_redraw()


func _model_edges(row: Dictionary, world: Transform2D) -> Vector2:
	# The collision radius does not describe the width of a posed model.
	var bounds := AABB((row.node as Node3D).global_position, Vector3.ZERO)
	for part: MeshInstance3D in row.canvas.parts:
		if part.is_visible_in_tree():
			bounds = bounds.merge(part.global_transform * part.get_aabb())
	var art = get_parent()
	var left: Vector2 = world * art.picture_position(bounds.position)
	var right: Vector2 = world * art.picture_position(bounds.end)
	return Vector2(left.x, right.x)


func _place_note(hero: Vector2) -> Rect2:
	var width := FONT.get_string_size(_note, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 12.0
	var keep_clear := Rect2(hero - Vector2(33, 58), Vector2(66, 78))
	var prefer_left := hero.x > _anchor.x
	for left in [prefer_left, not prefer_left]:
		var x := _edges.x - width - 13.0 if left else _edges.y + 13.0
		var box := Rect2(Vector2(x, _anchor.y - 12.0).round(), Vector2(width, 24))
		if keep_clear.intersects(box) or not get_viewport_rect().encloses(box):
			continue
		if not _allowed.call(box.position) or not _allowed.call(box.end):
			continue
		if _allowed.call(Vector2(box.end.x, box.position.y)) and _allowed.call(Vector2(box.position.x, box.end.y)):
			return box
	# Keep only the two warning arrows when neither side has room.
	return Rect2()


static func _obstruction(origin: Vector2, enemy: Dictionary, weapon: StringName, obstacles: Array) -> String:
	var target := Vector2(enemy.get("simulation_pos", enemy.pos))
	var distance := origin.distance_to(target)
	var near_edge := maxf(0.0, distance - float(enemy.body_radius))
	var reach := float(Weapons.profile(weapon).get("range", Combat.PLAYER_ATTACK_RANGE))
	# Preview the ordinary attack along its centre, including the enemy radius.
	# Only the simulator resolves actual contact after windup and movement.
	var wall := Combat.first_rect_hit_fraction(origin, target, obstacles)
	if wall <= 1.0 and (weapon == Weapons.AXE or wall * distance <= near_edge):
		return "有遮挡"
	if weapon == Weapons.AXE:
		if near_edge > reach + Combat.GEOMETRY_EPSILON:
			return "需靠近"
	elif near_edge >= reach:
		return "普攻射程外"
	return ""


func enemy_at(at: Vector2) -> Dictionary:
	var art = get_parent()
	var status := bar_target(at)
	if not status.is_empty():
		return status
	var front: Sprite2D
	var selected: Dictionary = {}
	for row: Dictionary in art.enemies.values():
		var sprite := row.canvas.sprite as Sprite2D
		if not sprite.is_visible_in_tree() or not row.node.visible:
			continue
		if front != null and not _in_front(sprite, front):
			continue
		if _covers(at, sprite, row.canvas.camera, row.canvas.parts):
			front = sprite
			selected = row.sample
	if front == null:
		return {}
	var hero := art.player_canvas.sprite as Sprite2D
	if _in_front(hero, front) and _covers(at, hero, art.player_canvas.camera, art.player_canvas.parts):
		return {}
	var room = art.get_parent().get("b_room_view")
	if is_instance_valid(room) and room.is_visible_in_tree():
		for prop: Dictionary in room.sorted_props:
			if _in_front(prop.sprite, front) and _covers(at, prop.sprite, prop.camera, room.assemblies.get(prop.unit_id, [])):
				return {}
		if is_instance_valid(room.front_sprite) and room.front_sprite.visible:
			for unit: Dictionary in room.entry.get("units", []):
				if _covers(at, room.front_sprite, room.front_camera, room.assemblies.get(unit.id, [])):
					return {}
	return selected


func bar_target(at: Vector2) -> Dictionary:
	var top: ColorRect
	var selected: Dictionary = {}
	for row: Dictionary in get_parent().get("enemies").values():
		var bar := row.get("bar") as ColorRect
		if not is_instance_valid(bar) or not bar.is_visible_in_tree() or not row.canvas.sprite.is_visible_in_tree():
			continue
		var local := bar.get_global_transform_with_canvas().affine_inverse() * at
		if Rect2(Vector2.ZERO, bar.size).has_point(local) and (top == null or bar.is_greater_than(top)):
			top = bar
			selected = row.sample
	return selected


static func _in_front(a: Sprite2D, b: Sprite2D) -> bool:
	return a.z_index > b.z_index or (a.z_index == b.z_index and a.is_greater_than(b))


static func _covers(at: Vector2, sprite: Sprite2D, camera: Camera3D, parts: Array) -> bool:
	var local := sprite.get_global_transform_with_canvas().affine_inverse() * at
	var rect := sprite.get_rect()
	if not sprite.is_visible_in_tree() or not rect.has_point(local):
		return false
	# Use the same cropped camera and current rigid poses as the drawing pass.
	# Transparent texels must stay free aim. This avoids GPU texture readback.
	var pixel := local - rect.position
	var ray := camera.project_ray_origin(pixel)
	var direction := camera.project_ray_normal(pixel)
	for part: MeshInstance3D in parts:
		if not part.is_visible_in_tree() or (part.layers & camera.cull_mask) == 0 or part.mesh == null:
			continue
		var inverse := part.global_transform.affine_inverse()
		var start := inverse * ray
		var axis := (inverse.basis * direction).normalized()
		if part.get_aabb().intersects_ray(start, axis) == null:
			continue
		var surface := part.mesh.generate_triangle_mesh()
		if surface != null and not surface.intersect_ray(start, axis).is_empty():
			return true
	return false


func _draw() -> void:
	# Draw in viewport units so the room's horizontal stretch never widens the ticks or text.
	draw_set_transform_matrix(get_global_transform_with_canvas().affine_inverse())
	var tint := GROUND if _anchor == Vector2.INF else (TARGET if _note.is_empty() else CAUTION)
	var center := _point.round()
	for axis: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var from := center + axis * 6.0
		draw_line(from - axis, from + axis * 6.0, INK, 4.0)
		draw_line(from, from + axis * 5.0, tint, 2.0)
	if _anchor == Vector2.INF:
		draw_rect(Rect2(center - Vector2.ONE * 2.0, Vector2.ONE * 4.0), INK)
		draw_rect(Rect2(center - Vector2.ONE, Vector2.ONE * 2.0), tint)
		return
	for side: float in [-1.0, 1.0]:
		var edge := _edges.x if side < 0.0 else _edges.y
		var tip := Vector2(edge + side * 4.0, _anchor.y).round()
		for outline in [true, false]:
			for step in 3:
				var strip := Rect2(tip + Vector2(side * 2 * step - 1, -2 - step * 2), Vector2(2, 4 + step * 4))
				draw_rect(strip.grow(1) if outline else strip, INK if outline else tint)
	if _label.has_area():
		draw_rect(_label.grow_individual(-2, 0, -2, 0), INK)
		draw_rect(_label.grow_individual(0, -2, 0, -2), INK)
		draw_string(FONT, _label.position + Vector2(6, 17), _note, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, tint)
