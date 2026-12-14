extends Node2D
## Camera-facing brush marks in the same room projection and depth order as the rig.
const Depth := preload("res://scripts/gameplay/runtime/g41_world_object_presentation_descriptor.gd")
const RIFLE_FLASH := preload("res://assets/voxel_a1/weapon_ink/rifle_flash.png")
const VOLLEY_FLASH := preload("res://assets/voxel_a1/weapon_ink/volley_flash.png")
const STREAK := preload("res://assets/voxel_a1/weapon_ink/tracer.png")
const CHIP := preload("res://assets/voxel_a1/weapon_ink/contact_chip.png")

const Gust := preload("res://scripts/presentation/voxel_a1/axe_pressure.gd")
var gust := Gust.new()
const Wake := preload("res://scripts/presentation/voxel_a1/pit_exhaust.gd")
var _wakes: Array[Wake] = []
var _wake_index := 0
const Accent := preload("res://scripts/presentation/voxel_a1/contact_accent.gd")
var accents: Array[Node2D] = []
var cursor := 0
var bounce_texture: GradientTexture2D
var bounce_material: CanvasItemMaterial
const FLOOR_Z := 98
var rubber_delay := 0.0
var armor_delay := 0.0
var payroll_delay := 0.0
var floor_marks := {}

func punch(point: Vector3, direction: Vector3, shade: Color, mode: StringName, power: bool, victim_z := -1) -> bool:
	var at := project(point)
	var axis := (project(point+direction)-at).normalized()
	var room_y := 0.5 + point.z * sin(elevation) * pixels / G41RuntimeLayout.ROOM_RECT.size.y
	var depth := Depth.ground_depth(room_y) + (-1 if mode==&"scuff" else 5)
	if victim_z >= 0:
		# The target's feet define its depth, not the bright contact hovering
		# above it. A passing foreground pillar still covers the whole hit.
		depth = victim_z+2
	var scale_px := pixels * (1.16 if power else 0.92)
	var stamp := accents[cursor] as Accent
	cursor = (cursor+1)%accents.size()
	# A volley can strike several targets in one tick. Keep all contacts but
	# stage at most one joke of each material at a time.
	var featured := (mode==&"rubber" and rubber_delay<=0.0) or (mode==&"armor" and armor_delay<=0.0)
	featured = featured or (mode==&"payroll" and payroll_delay<=0.0)
	if featured and not bool(ProjectSettings.get_setting("accessibility/reduce_motion",false)):
		if mode==&"rubber":
			rubber_delay = 0.71
		elif mode==&"payroll":
			payroll_delay = 1.90
		else:
			armor_delay = 0.63
	else:
		featured = false
	stamp.cue(mode,at,axis,shade,scale_px,depth,power,featured,project(Vector3(point.x,0.0,point.z)),floor_marks[mode] if featured else null)
	if mode != &"scuff":
		_bounce(point,shade,1.52 if power else 1.16,0.29 if power else 0.21)
	return featured and mode==&"payroll"

var pixels := 1.0
var elevation := 0.93
var marks: Array[Sprite2D] = []
var live: Array[Dictionary] = []

func configure(center: Vector2, world_pixels: float, pitch: float) -> void:
	# A single warm tile-shaped reflection in room projection, below all actors.
	# Pool it with the other brush marks instead of creating lights per hit.
	bounce_texture = GradientTexture2D.new()
	bounce_texture.width = 64
	bounce_texture.height = 64
	bounce_texture.fill = GradientTexture2D.FILL_RADIAL
	bounce_texture.fill_from = Vector2(0.5,0.5)
	bounce_texture.fill_to = Vector2(1.0,0.5)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0,0.38,0.75,1.0])
	ramp.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.57),Color(1,1,1,0.105),Color(1,1,1,0.0)])
	bounce_texture.gradient = ramp
	bounce_material = CanvasItemMaterial.new()
	bounce_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_child(gust)
	gust.z_as_relative = false
	gust.z_index = FLOOR_Z+1
	gust.floor_shift = Vector2.DOWN*0.42*cos(pitch)*world_pixels
	gust.floor_spill = Sprite2D.new()
	gust.floor_spill.material = bounce_material
	gust.floor_spill.texture = bounce_texture
	gust.floor_spill.z_index = -1
	gust.add_child(gust.floor_spill)
	gust.hide()
	position = center
	pixels = world_pixels
	elevation = pitch
	for kind in [&"armor",&"rubber",&"payroll"]:
		var pad := Sprite2D.new()
		pad.texture = bounce_texture
		pad.z_as_relative = false
		pad.z_index = FLOOR_Z - 1
		pad.hide()
		add_child(pad)
		floor_marks[kind] = pad
	for i in 3:
		var wake := Wake.new()
		add_child(wake)
		wake.hide()
		_wakes.append(wake)
	for i in 12:
		var accent := Accent.new()
		add_child(accent)
		accent.hide()
		accents.append(accent)
	for i in 48:
		var mark := Sprite2D.new()
		mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		mark.z_as_relative = false
		mark.hide()
		add_child(mark)
		marks.append(mark)

func reset() -> void:
	rubber_delay = 0.0
	armor_delay = 0.0
	payroll_delay = 0.0
	gust.hide()
	for wake in _wakes:
		wake.hide()
	for stamp in accents:
		(stamp as Accent).clear_shadow()
		stamp.hide()
	for entry in live:
		entry.mark.hide()
	live.clear()

func advance(delta: float) -> void:
	rubber_delay = maxf(0.0,rubber_delay-delta)
	armor_delay = maxf(0.0,armor_delay-delta)
	payroll_delay = maxf(0.0,payroll_delay-delta)
	gust.advance(delta)
	for wake in _wakes:
		if wake.visible:
			wake.step(delta)
	for stamp in accents:
		if stamp.visible:
			(stamp as Accent).tick(delta)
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
		var factor := lerpf(1.0, float(entry.end_x), t)
		mark.scale = Vector2(entry.scale) * Vector2(factor, factor if mark.texture == bounce_texture else lerpf(1.0,0.35,t))
		mark.position = Vector2(entry.pos) + Vector2(entry.drift) * (1.0 - (1.0 - t) * (1.0 - t))

func project(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z * sin(elevation) - point.y * cos(elevation)) * pixels

func _bounce(world: Vector3, tint: Color, diameter: float, energy: float) -> void:
	var floor_pos := project(Vector3(world.x,0.0,world.z))
	var size := Vector2(1.0,sin(elevation))*pixels*diameter
	_spawn(bounce_texture,floor_pos,0.0,size,Color(tint,energy),0.158,world,1.27,Vector2.ZERO)

func shot(origin: Vector3, ends: PackedVector3Array, front: Vector3, scatter: bool, empowered: bool) -> void:
	var direction := (project(origin + front) - project(origin)).normalized()
	var length := (0.87 if scatter else 0.62) * (1.34 if empowered else 1.0)
	var width := (0.63 if scatter else 0.34) * (1.18 if empowered else 1.0)
	var muzzle := project(origin)
	var rays := PackedVector2Array()
	for end in ends:
		rays.append(project(end)-muzzle)
	if not _wakes.is_empty():
		var row := 0.5+origin.z*sin(elevation)*pixels/G41RuntimeLayout.ROOM_RECT.size.y
		_wakes[_wake_index].cue(muzzle,direction,rays,pixels,Depth.ground_depth(row)+3,scatter,empowered)
		_wake_index = (_wake_index+1)%_wakes.size()
	var flash := VOLLEY_FLASH if scatter else RIFLE_FLASH
	var warm := Color("#ef9c47") if scatter else (Color("#62cbb6") if empowered else Color("#85bfcb"))
	_bounce(origin+front*0.18,warm,1.63 if scatter else 1.36,0.25 if empowered else 0.19)
	_spawn(flash, muzzle + direction * length * pixels * 0.46, direction.angle(), Vector2(length,width) * pixels, Color("#ffdf97") if scatter else Color("#c8e5dd"), 0.134 if scatter else 0.113, origin, 0.46, direction * 0.035 * pixels)
	for end in ends:
		var delta := project(end) - muzzle
		var span := delta.length()
		if span < 2.0 or delta.dot(direction) <= 0.0:
			continue
		var axis := delta / span
		var width_px := (0.080 if scatter else 0.076) * pixels if empowered else 2.0
		# Let the floor read through the wake. Only the moving catchlight is hot.
		var tint := Color(warm,0.64 if scatter else 0.76)
		_spawn(STREAK, muzzle + delta * 0.5, axis.angle(), Vector2(span,width_px), tint, 0.154 if empowered else 0.104, origin.lerp(end,0.5), 1.0, Vector2.ZERO)
		# Give each trace a travelling hot tip. Never pass its collision endpoint.
		var dash := minf(span*0.36, pixels*(1.20 if empowered else 0.77))
		var run := minf(span-dash, span*0.56)
		var end_point := project(end) - axis*(dash*0.5+run)
		_spawn(STREAK,end_point,axis.angle(),Vector2(dash,width_px*2.1),Color("#ffdc94") if scatter else Color("#ceedda"),0.175 if empowered else 0.126,end,0.8,axis*run)
		if empowered:
			var head := minf(span * 0.25, pixels * (0.55 if scatter else 0.78))
			_spawn(STREAK, project(end) - axis * head * 0.5, axis.angle(), Vector2(head,width_px * 1.6), Color("#ffce89") if scatter else Color("#b1e5d2"), 0.129, end, 0.74, Vector2.ZERO)

func impact(point: Vector3, outward: Vector3, tint: Color, strong: bool) -> void:
	var axis := (project(point + outward) - project(point)).normalized()
	for i in (3 if strong else 2):
		var ray := axis.rotated([-0.73,0.88,0.14][i])
		var size_px := (0.30 if i == 0 else 0.19) * pixels * (1.25 if strong else 1.0)
		_spawn(CHIP, project(point) + ray * size_px * 0.28, ray.angle() + PI * 0.25, Vector2.ONE * size_px, tint.lerp(Color("#f7cc92"),0.38), 0.13 + 0.025 * i, point, 0.72, ray * size_px * 0.70)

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
		if tex == bounce_texture:
			mark.material = bounce_material
			mark.z_index = FLOOR_Z
		else:
			mark.material = null
			mark.z_index = Depth.ground_depth(room_y) + 2
		mark.show()
		live.append({"mark":mark,"time":0.0,"life":life,"alpha":tint.a,"scale":mark.scale,"pos":at,"end_x":end_x,"drift":drift})
		return

