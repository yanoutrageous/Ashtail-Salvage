extends "res://scripts/presentation/station/station_set.gd"

var house: Node3D
var valley: Node3D
var gate_east: Node3D
var gate_west: Node3D
var freight: Node3D
var gate := 0.0
var travel := 0.0


func prepare(resolution := Vector2i(1280, 720)) -> void:
	_set_up(true, resolution)
	house = _set_piece("headhouse")
	valley = _set_piece("valley")
	valley.position.x = 21.6
	gate_east = house.get_node("GateEast")
	gate_west = house.get_node("GateWest")
	freight = house.get_node("Freight")
	for x: float in [-2.58, 2.58]:
		_lamp(Vector3(x, 1.82, -3.076), 2.04, 2.25, 1.78)
		_lamp(Vector3(x * 0.652, 0.164, -3.511), 1.12, 1.32, 0.98)
	_lamp(Vector3(-3.692, 0.72, -2.318), 1.06, 1.43, 0.89)
	_lamp(Vector3(3.414, 0.623, -0.757), 1.07, 1.32, 0.97)
	_lamp(Vector3(1.26, 1.83, -5.58), 2.25, 3.64, 1.49)
	_lamp(Vector3(-1.26, 1.83, -7.2), 2.45, 3.2, 1.28)
	pose(0.0, 28.0, 0.0)


func night(value: bool) -> void:
	key.light_energy = 0.17 if value else 0.50
	key.light_color = Color("#8db7e9" if value else "#ffd9a1")
	fill.light_energy = 0.12 if value else 0.096
	sky.ambient_light_energy = 0.19 if value else 0.25
	sky.fog_light_color = Color("#273b61" if value else "#689edc")
	sky.background_energy_multiplier = 0.14 if value else 0.60
	rim.light_energy = 0.79 if value else 0.89
	rim.light_color = Color("#ffa34f" if value else "#ffcf79")
	render_target_update_mode = SubViewport.UPDATE_ONCE


func pose(delta: float, angle: float, speed: float) -> void:
	var time := 0.0 if still else clock
	gate_east.position.x = 1.661 * gate
	gate_west.position.x = -gate_east.position.x
	freight.rotation.z = 0.032 * sin(time * 1.43)
	valley.get_node("Clouds").position.x = 3.82 * sin(time * 0.074)
	var dolly := smoothstep(0.09, 1.0, travel)
	var sway := (1.0 - dolly) * sin(time * 0.392)
	camera.position = Vector3(-0.084 + sway * 0.071, 2.056 - dolly * 0.39, 6.22 - 3.27 * dolly)
	camera.look_at(Vector3(0.0, 1.12 - dolly * 0.08, -0.19 - 4.13 * dolly))
	var foot := Vector3(0.0, -0.067 * smoothstep(0.19, 0.38, travel), -6.12 * travel)
	_step(delta if not still else 0.0, foot, angle, speed)

