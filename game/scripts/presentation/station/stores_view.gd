extends "res://scripts/presentation/station/station_set.gd"
## Display items remain native buttons. Shelving only renders when opened.


func prepare() -> void:
	_set_up(false, Vector2i(1440, 810), false)
	_set_piece("stores")
	sky.fog_enabled = false
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 5.40
	camera.position = Vector3(0, 0, 7.2)
	key.light_color = Color("#a9cee6")
	key.light_energy = 0.64
	key.rotation_degrees = Vector3(-41, 31, 0)
	fill.light_energy = 0.36
	_lamp(Vector3(2.336, 1.3, 0.728), 1.52, 3.82, 1.74)
	_lamp(Vector3(-3.437, 2.044, 0.671), 0.84, 3.374, 0.0)
	_lamp(Vector3(-0.327, 1.929, 0.731), 0.81, 3.412, 0.0)

