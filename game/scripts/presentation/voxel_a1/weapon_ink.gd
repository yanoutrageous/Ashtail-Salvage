extends Node2D
## Camera-facing brush marks in the same room projection and depth order as the rig.
const Depth := preload("res://scripts/gameplay/runtime/g41_world_object_presentation_descriptor.gd")
const RIFLE_FLASH := preload("res://assets/voxel_a1/weapon_ink/rifle_flash.png")
const VOLLEY_FLASH := preload("res://assets/voxel_a1/weapon_ink/volley_flash.png")
const STREAK := preload("res://assets/voxel_a1/weapon_ink/tracer.png")
const CHIP := preload("res://assets/voxel_a1/weapon_ink/contact_chip.png")

var pixels := 1.0
var elevation := 0.93
var marks: Array[Sprite2D] = []
var live: Array[Dictionary] = []

func configure(center: Vector2, world_pixels: float, pitch: float) -> void:
	position = center
	pixels = world_pixels
	elevation = pitch
	for i in 40:
		var mark := Sprite2D.new()
		mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		mark.z_as_relative = false
		mark.hide()
		add_child(mark)
		marks.append(mark)

func reset() -> void:
	for entry in live:
		entry.mark.hide()
	live.clear()

func advance(delta: float) -> void:
	for i in range(live.size() - 1, -1, -1):
		var entry: Dictionary = live[i]
		entry.time += delta
		var t := clampf(float(entry.time) / float(entry.life), 0.0, 1.0)
		var mark: Sprite2D = entry.mark
		if t >= 1.0:
			mark.hide()
			live.remove_at(i)
			continue
		var dim := 1.0 - smoothstep(0.16, 1.0, t)
		mark.self_modulate.a = float(entry.alpha) * dim
		mark.scale = Vector2(entry.scale) * Vector2(lerpf(1.0, float(entry.end_x), t), lerpf(1.0, 0.35, t))
		mark.position = Vector2(entry.pos) + Vector2(entry.drift) * (1.0 - (1.0 - t) * (1.0 - t))

func project(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z * sin(elevation) - point.y * cos(elevation)) * pixels

func shot(origin: Vector3, ends: PackedVector3Array, front: Vector3, scatter: bool, empowered: bool) -> void:
	var direction := (project(origin + front) - project(origin)).normalized()
	var length := (0.68 if scatter else 0.49) * (1.34 if empowered else 1.0)
	var width := (0.45 if scatter else 0.22) * (1.18 if empowered else 1.0)
	var muzzle := project(origin)
	var flash := VOLLEY_FLASH if scatter else RIFLE_FLASH
	_spawn(flash, muzzle + direction * length * pixels * 0.46, direction.angle(), Vector2(length,width) * pixels, Color("#ffe3a5"), 0.098 if scatter else 0.078, origin, 0.46, direction * 0.035 * pixels)
	for end in ends:
		var delta := project(end) - muzzle
		var span := delta.length()
		if span < 2.0 or delta.dot(direction) <= 0.0:
			continue
		var axis := delta / span
		var width_px := (0.080 if scatter else 0.076) * pixels if empowered else 2.0
		var tint := Color("#ffb753") if scatter else Color("#bbe6ff")
		_spawn(STREAK, muzzle + delta * 0.5, axis.angle(), Vector2(span,width_px), tint, 0.154 if empowered else 0.104, origin.lerp(end,0.5), 1.0, Vector2.ZERO)
		if empowered:
			var head := minf(span * 0.25, pixels * (0.55 if scatter else 0.78))
			_spawn(STREAK, project(end) - axis * head * 0.5, axis.angle(), Vector2(head,width_px * 1.6), Color("#fff0bf") if scatter else Color("#edfcff"), 0.129, end, 0.74, Vector2.ZERO)

func impact(point: Vector3, outward: Vector3, tint: Color, strong: bool) -> void:
	var axis := (project(point + outward) - project(point)).normalized()
	for i in (3 if strong else 2):
		var ray := axis.rotated([-0.73,0.88,0.14][i])
		var size_px := (0.30 if i == 0 else 0.19) * pixels * (1.25 if strong else 1.0)
		_spawn(CHIP, project(point) + ray * size_px * 0.28, ray.angle() + PI * 0.25, Vector2.ONE * size_px, tint.lerp(Color("#fff2ce"),0.63), 0.13 + 0.025 * i, point, 0.72, ray * size_px * 0.70)

func _spawn(tex: Texture2D, at: Vector2, angle: float, extent: Vector2, tint: Color, life: float, world: Vector3, end_x: float, drift: Vector2) -> void:
	for mark in marks:
		if mark.visible:
			continue
		mark.texture = tex
		mark.position = at
		mark.rotation = angle
		mark.scale = extent / tex.get_size()
		mark.self_modulate = tint
		var room_y := 0.5 + world.z * sin(elevation) * pixels / G41RuntimeLayout.ROOM_RECT.size.y
		mark.z_index = Depth.ground_depth(room_y) + 2
		mark.show()
		live.append({"mark":mark,"time":0.0,"life":life,"alpha":tint.a,"scale":mark.scale,"pos":at,"end_x":end_x,"drift":drift})
		return

