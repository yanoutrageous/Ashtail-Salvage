extends "res://scripts/presentation/station/station_set.gd"
## The loading dock doubles as the recovery landing after a failed run.
## Successful extraction puts the camera behind the player, facing the town.
var location: StringName
var valley: Node3D
var wheel: Node3D
var dial := 0.0
var dragging := false
var frame_time := 0.0


func mount(plate: TextureRect, mode: StringName, reduced: bool) -> void:
	plate.add_child(self)
	still = reduced
	prepare(mode, render_size(plate.get_window().size if plate.is_inside_tree() else Vector2i(1280, 720)))
	plate.texture = get_texture()
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if mode == &"summit" or mode == &"return":
		shade_edges(plate, Vector2(0.24, 0.495), 0.61)


static func available() -> bool:
	return DisplayServer.get_name() != "headless" and ResourceLoader.exists(SETS + "outfitter.scn")


func prepare(mode: StringName, resolution := Vector2i(1280, 720)) -> void:
	location = mode
	set_process(false)
	var outdoors := mode == &"summit"
	_set_up(outdoors, resolution, mode != &"archive")
	if outdoors:
		_set_piece("overlook")
		valley = _set_piece("valley")
		valley.position = Vector3(-10.81, -1.4, 0.0)
		sky.fog_depth_end = 105.0
		sky.fog_density = 0.63
		key.rotation_degrees = Vector3(-39, -124, 0)
		key.light_energy = 0.69
		rim.rotation_degrees = Vector3(-45, 33, 0)
		face.light_energy = 0.36
		fill.light_color = Color("#ffe1ab")
		fill.light_energy = 0.22
		fill.rotation_degrees = Vector3(-30, 45, 0)
		_lamp(Vector3(1.764, 2.351, 0.29), 1.848, 2.838, 1.683)
	else:
		wheel = _set_piece("outfitter").get_node("WindingWheel")
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 6.0
		rim.light_color = Color("#ffb055")
		_lamp(Vector3(-3.324, 2.55, -0.753), 2.625, 3.83, 1.969)
		_lamp(Vector3(4.988, 2.65, 1.21), 1.995, 3.65, 1.46)
		_lamp(Vector3(-5.121, 0.94, 1.524), 0.50, 2.92, 1.412, Color("#50cddf"))
		_lamp(Vector3(3.148, -0.24, 1.625), 0.973, 3.34, 1.29, Color("#39bfdc"))
	pose(0.0)


func fit_character(plate: TextureRect, weapon: StringName, reduced: bool) -> void:
	var changing := location == &"fitting"
	still = reduced
	held = weapon
	plate.texture = get_texture()
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pose(0.0)
	if changing:
		dragging = false
		plate.mouse_filter = Control.MOUSE_FILTER_STOP
		plate.mouse_default_cursor_shape = Control.CURSOR_DRAG
		plate.tooltip_text = "按住左键拖动，查看灰尾的装束"
		plate.gui_input.connect(_turntable_input)
		set_process(true)


func _turntable_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
	elif event is InputEventMouseMotion and dragging:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			dragging = false
			return
		dial = wrapf(dial + event.relative.x * 0.92, -180.0, 180.0)
		pose(0.0)


func _process(delta: float) -> void:
	if location != &"fitting" or not get_window().visible:
		set_process(false)
		return
	if not still:
		advance(delta)


func advance(delta: float) -> void:
	frame_time += delta
	if frame_time >= 1.0 / 30.0:
		pose(frame_time)
		frame_time = 0.0


func pose(delta: float) -> void:
	var time := 2.0 if still else clock
	if wheel != null:
		wheel.rotation.z = -time * 0.164
	if location == &"summit":
		var progress := smoothstep(0.0, 1.39, time)
		camera.position = Vector3(2.01, 3.17 - progress * 0.070, 7.882 + 0.38 * progress)
		camera.look_at(Vector3(1.82, 1.49 + 0.125 * progress, 0.0))
		valley.get_node("Clouds").position.x = 3.8 * sin(time * 0.056)
		var position_3d := Vector3(-0.885, 0.0, 0.917 - progress * 1.07)
		_step(delta, position_3d, 177.0 - 12.0 * progress, sin(PI * progress) * 2.04)
	elif location in [&"fitting", &"record"]:
		var close := location == &"record"
		camera.size = 2.64 if close else 3.59
		var target := Vector3(-4.21, 1.02 if close else 1.23, 0.146)
		camera.position = target + Vector3(0.0, 1.05, 6.6)
		camera.look_at(target)
		_step(delta, Vector3(-4.21, 0, 0.15), 24.0 + dial, 0.0)
	else:
		var home := location == &"return"
		var x := -1.17 if home else 0.0
		camera.position = Vector3(x, 3.42, 9.47)
		camera.look_at(Vector3(x, 1.554, 0.0))
		_step(delta, Vector3(-4.21, 0, 0.15), -27.0 if home else 21.0, 0.0)

