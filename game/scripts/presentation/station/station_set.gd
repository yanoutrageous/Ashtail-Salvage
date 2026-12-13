extends SubViewport
## Station portraits and the hero on the floor use the same joint rig.
## Geometry is authored in tools/station, not re-generated at boot.
const Rig := preload("res://scripts/presentation/voxel_a1/voxel_rig.gd")
const GLOW := preload("res://scripts/presentation/station/miners_lamp.gdshader")
const SETS := "res://assets/voxel/station/"
const PLAYER_LAYER := 2

var body: Rig
var camera: Camera3D
var key: DirectionalLight3D
var rim: DirectionalLight3D
var face: DirectionalLight3D
var fill: DirectionalLight3D
var sky: Environment
var held: StringName = &"axe"
var clock := 0.0
var footprint: MeshInstance3D
var lights: Array[OmniLight3D] = []
var still := false


static func render_size(window_size: Vector2i) -> Vector2i:
	var k := clampi(roundi(minf(window_size.x / 16.0, window_size.y / 9.0)), 80, 120)
	return Vector2i(16, 9) * k


func _set_up(outdoors: bool, resolution: Vector2i, with_actor := true) -> void:
	size = resolution
	own_world_3d = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_ONCE
	msaa_3d = Viewport.MSAA_2X
	camera = Camera3D.new()
	camera.fov = 39.0
	camera.far = 142.0
	add_child(camera)
	var environment := WorldEnvironment.new()
	sky = Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("#0d1823")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_energy = 0.25 if outdoors else 0.17
	sky.ambient_light_color = Color("#87acdd")
	sky.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	sky.fog_enabled = true
	sky.fog_mode = Environment.FOG_MODE_DEPTH
	sky.fog_depth_begin = 12.0 if outdoors else 5.6
	sky.fog_depth_end = 97.0 if outdoors else 26.0
	sky.fog_density = 0.75
	sky.ssao_enabled = true
	sky.ssao_radius = 0.68
	sky.ssao_intensity = 2.0
	sky.background_energy_multiplier = 0.6
	sky.fog_light_color = Color("#689edc" if outdoors else "#0e1e33")
	if outdoors:
		var sky_material := ProceduralSkyMaterial.new()
		sky_material.sky_top_color = Color("#2d6ac4")
		sky_material.sky_horizon_color = Color("#6aaee5")
		sky_material.ground_horizon_color = sky_material.sky_horizon_color
		sky_material.ground_bottom_color = Color("#1e4685")
		sky_material.sky_curve = 0.21
		sky_material.sun_angle_max = 0.1
		sky.sky = Sky.new()
		sky.sky.sky_material = sky_material
		sky.background_mode = Environment.BG_SKY
	environment.environment = sky
	add_child(environment)
	key = _sun(Vector3(-48, 35, 0), Color("#ffd9a1" if outdoors else "#99cffd"), 0.50 if outdoors else 0.29)
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 16.0
	key.shadow_bias = 0.069
	key.shadow_normal_bias = 1.25
	fill = _sun(Vector3(-36, -67, 0), Color("#9fd6ff"), 0.096)
	rim = _sun(Vector3(-29, -148, 0), Color("#ffcf79"), 0.89)
	rim.light_cull_mask = PLAYER_LAYER
	face = _sun(Vector3(-28, -24, 0), Color("#ffdec5"), 0.21 if outdoors else 0.24)
	face.light_cull_mask = PLAYER_LAYER
	if not with_actor:
		return
	body = Rig.new()
	body.name = "Graytail"
	add_child(body)
	body.build(false)
	for piece: Node in body.find_children("*", "GeometryInstance3D", true, false):
		(piece as GeometryInstance3D).layers = PLAYER_LAYER

	footprint = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.43, 0.93)
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://scripts/presentation/station/contact_shadow.gdshader")
	plane.material = shade
	footprint.mesh = plane
	footprint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(footprint)


static func shade_edges(plate: TextureRect, centre := Vector2(0.5, 0.48), radius := 0.75) -> void:
	var grade := ShaderMaterial.new()
	grade.shader = preload("res://scripts/presentation/station/station_light.gdshader")
	grade.set_shader_parameter("centre", centre)
	grade.set_shader_parameter("radius", radius)
	plate.material = grade


func _set_piece(id: String) -> Node3D:
	var model := (load(SETS + id + ".scn") as PackedScene).instantiate() as Node3D
	add_child(model)
	return model


func _sun(tilt: Vector3, tint: Color, power: float) -> DirectionalLight3D:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = tilt
	lamp.light_color = tint
	lamp.light_energy = power
	add_child(lamp)
	return lamp


func _lamp(at: Vector3, power: float, radius: float, glow: float, tint := Color("#ff9134")) -> void:
	var source := OmniLight3D.new()
	source.name = "Sconce%d" % lights.size()
	source.position = at
	source.light_color = tint
	source.light_energy = power * 0.43
	source.omni_range = radius
	source.set_meta("steady", source.light_energy)
	add_child(source)
	lights.append(source)
	if glow <= 0.0:
		return
	var halo := MeshInstance3D.new()
	var plate := QuadMesh.new()
	plate.size = Vector2.ONE * glow
	var shader := ShaderMaterial.new()
	shader.shader = GLOW
	shader.set_shader_parameter("tint", tint)
	plate.material = shader
	halo.mesh = plate
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.layers = 1
	source.add_child(halo)


func _step(delta: float, at: Vector3, angle: float, speed: float) -> void:
	clock += delta
	if body != null:
		body.rotation_degrees.y = angle
		body.position = at
		footprint.position = at + Vector3.UP * 0.021
		footprint.rotation.y = body.rotation.y
		body.animate(delta, speed, 0.0, -1.0, held)
		var feet := body.sole_positions()
		if feet.size() == 2:
			body.position.y += at.y + 0.006 - minf(feet[0].y, feet[1].y)
	for i in lights.size():
		var strength := 1.0 if still else 1.0 + 0.048 * sin(clock * 5.7 + i) + 0.032 * sin(clock * 9.2 + i * 2.79)
		lights[i].light_energy = float(lights[i].get_meta("steady")) * strength
	render_target_update_mode = SubViewport.UPDATE_ONCE

