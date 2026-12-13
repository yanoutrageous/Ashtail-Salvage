extends Control
class_name Art25GameplayBackdrop

const Depths := preload("res://scripts/presentation/voxel_dungeon/mine_depths.gd")
const Motion := preload("res://scripts/presentation/art24/art24_motion_settings.gd")

var atmosphere: TextureRect
var current_room_type: StringName = &""
var _air: Node2D
var _halo := GradientTexture2D.new()
var _lamps := PackedVector3Array()
var _elapsed := 0.0
var _still := false


func _ready() -> void:
	name = "Art25GameplayBackdrop"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_as_relative = false
	z_index = -1000
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	atmosphere = TextureRect.new()
	atmosphere.name = "RoomAtmosphereExtension"
	atmosphere.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	atmosphere.stretch_mode = TextureRect.STRETCH_SCALE
	atmosphere.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	atmosphere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(atmosphere)

	var depths := Depths.new()
	var view := depths.build()
	add_child(view)
	atmosphere.texture = view.get_texture()
	var camera := view.get_camera_3d()
	for lamp in depths.lamps:
		var center := camera.unproject_position(lamp)
		var radius := center.distance_to(camera.unproject_position(lamp + Vector3.RIGHT))
		_lamps.append(Vector3(center.x, center.y, radius))

	_halo.width = 96
	_halo.height = 96
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	_halo.fill_to = Vector2(1, 0.5)
	_halo.gradient = Gradient.new()
	_halo.gradient.offsets = PackedFloat32Array([0.0, 0.13, 0.37, 0.68, 1.0])
	_halo.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.56), Color(1, 1, 1, 0.20), Color(1, 1, 1, 0.046), Color.TRANSPARENT])
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_air = Node2D.new()
	_air.material = blend
	_air.name = "LanternAir"
	_air.draw.connect(_draw_air)
	atmosphere.add_child(_air)
	_still = Motion.reduce_motion_enabled()
	visibility_changed.connect(_sync_processing)
	_sync_processing()
	apply_layout(size, 0.0)
	apply_room_type(&"Normal")


func apply_layout(viewport_size: Vector2, _gameplay_left: float) -> void:
	position = Vector2.ZERO
	size = viewport_size
	if atmosphere == null:
		return
	atmosphere.position = Vector2.ZERO
	atmosphere.size = viewport_size
	_air.scale = viewport_size / Vector2(Depths.FRAME)


func apply_room_type(room_type: StringName) -> void:
	if atmosphere == null or current_room_type == room_type:
		return
	current_room_type = room_type
	# The distant shaft stays behind the playable floor, even below the HUD.
	match room_type:
		&"Monster": atmosphere.modulate = Color(1.0, 0.77, 0.74)
		&"Exit": atmosphere.modulate = Color(0.74, 1.0, 0.96)
		_: atmosphere.modulate = Color.WHITE


func _sync_processing() -> void:
	set_process(is_visible_in_tree())


func _process(delta: float) -> void:
	var still := Motion.reduce_motion_enabled()
	if _still != still:
		_still = still
		_elapsed = 0.0
		_air.queue_redraw()
	if _still:
		return
	var frame := floori(_elapsed * 12.0)
	_elapsed += delta
	if floori(_elapsed * 12.0) != frame:
		_air.queue_redraw()


func _draw_air() -> void:
	# Only the small pools of light and their dust move. The mesh stays cached.
	for i in _lamps.size():
		var source := _lamps[i]
		var center := Vector2(source.x, source.y)
		var extent := Vector2.ONE * source.z * 3.9
		var pulse := 1.0 if _still else 1.0 + sin(_elapsed * 2.17 + i * 3.8) * 0.09 + sin(_elapsed * 3.3) * 0.04
		_air.draw_texture_rect(_halo, Rect2(center - extent * 0.5, extent), false, Color(1, 0.53, 0.18, 0.215 * pulse))
		if _still:
			continue
		for j in 5:
			var seed := i * 5 + j
			var life := fposmod(seed * 0.618 + _elapsed * (0.064 + 0.012 * j), 1.0)
			var offset := Vector2(cos(seed * 2.46) + 0.16 * sin(seed + _elapsed), 0.65 - life * 1.6)
			var point := (center + offset * source.z).round()
			_air.draw_rect(Rect2(point, Vector2.ONE * (1 + j % 2)), Color(1.0, 0.75, 0.42, 0.21 * sin(life * PI)))
