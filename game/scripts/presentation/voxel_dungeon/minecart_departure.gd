extends TextureRect
## A short, interruptible shot. Nothing here reads or mutates run state.
const Railway := preload("res://scripts/presentation/voxel_dungeon/mine_railway.gd")
const Rig := preload("res://scripts/presentation/voxel_a1/voxel_rig.gd")
const Motion := preload("res://scripts/presentation/art24/art24_motion_settings.gd")
const FONT := preload("res://assets/fonts/PlayerUIFont.tres")
const DURATION := 2.35
const CART_LAYER := 2
signal arrived

var view: SubViewport
var cart: Node3D
var rider: Rig
var gear: Node3D
var wheels: Array[Node3D] = []
var camera: Camera3D
var lamp: OmniLight3D
var voice: AudioStreamPlayer
var elapsed := 0.0
var ended := false


func _ready() -> void:
	name = "MinecartDeparture"
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 240
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.gui_disable_input = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	texture = view.get_texture()
	var stage := Node3D.new()
	view.add_child(stage)
	_lighting(stage)
	var kit := Railway.new()
	kit.build_railway(stage)
	gear = kit.hoist(stage)
	cart = Node3D.new()
	stage.add_child(cart)
	kit.build_cart(cart)
	for wheel in cart.find_children("Wheel*", "MeshInstance3D", true, false):
		wheels.append(wheel)
	rider = Rig.new()
	cart.add_child(rider)
	rider.build(true)
	for piece in cart.find_children("*", "GeometryInstance3D", true, false):
		piece.layers = CART_LAYER
	for part in rider.axe_parts:
		part.hide()
	rider.position = Vector3(0, 0.47, -0.08)
	rider.scale = Vector3.ONE * 0.93
	_glow(cart, Railway.CART_LAMP, 1.6, Color("#ff9c34"))
	lamp = _light(cart, Vector3(0.78, 1.45, -1.36), Color("#ffad56"), 1.0, 2.82)
	camera = Camera3D.new()
	stage.add_child(camera)
	camera.far = 23.5
	_place(0.0, 0.0)
	var skip := Label.new()
	var cancel := preload("res://scripts/core/input/semantic_action_hint.gd").current_binding_label(&"cancel")
	skip.text = "点按跳过" if OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch-ui") else "跳过   %s" % (cancel if not cancel.is_empty() else "Esc")
	skip.add_theme_font_override("font", FONT)
	skip.add_theme_font_size_override("font_size", 16)
	skip.add_theme_constant_override("outline_size", 5)
	skip.add_theme_color_override("font_outline_color", Color("#101319"))
	skip.add_theme_color_override("font_color", Color("#f4e6ca"))
	skip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.position -= Vector2(28, 22)
	_rail_sound()


func _lighting(stage: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0c1a32")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#87acdd")
	env.ambient_light_energy = 0.18
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Match the station's render pass so GL reuses its compiled materials.
	env.ssao_enabled = true
	env.ssao_radius = 0.68
	env.ssao_intensity = 2.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 5.6
	env.fog_depth_end = 23.0
	env.fog_light_color = Color("#102843")
	env.fog_light_energy = 0.6
	env.fog_density = 1.0
	var world := WorldEnvironment.new()
	world.environment = env
	stage.add_child(world)
	var key := _sun(stage, Vector3(-48, 35, 0), Color("#99c6ff"), 0.40)
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 13
	key.shadow_bias = 0.07
	key.shadow_normal_bias = 1.24
	_sun(stage, Vector3(-28, -146, 0), Color("#ffcf87"), 0.81).light_cull_mask = CART_LAYER
	_sun(stage, Vector3(-25, -14, 0), Color("#fdd6a9"), 0.26).light_cull_mask = CART_LAYER
	_light(stage, Vector3(-2.68, 1.53, -2.53), Color("#ffab51"), 2.2, 5.3)
	_light(stage, Vector3(1.2, 4.9, -7.9), Color("#84d7fa"), 2.55, 8.0)
	for i in 3:
		for side in [-1, 1]:
			var pos := Railway.wall_lamp(side) + Vector3.BACK * (Railway.PORTAL_Z - i * Railway.BAY * 2.0)
			_glow(stage, pos, 2.58, Color("#ff912c"))
			_light(stage, pos + Vector3(-side * 0.15, 0, 0.25), Color("#ff9c4c"), 1.48, 4.9)
	for i in range(-3, 2):
		_glow(stage, Railway.gallery_lamp(i), 1.89, Color("#ff8a2e"))
	# Light the far archways too, so the local-light pass stays active through the pan.
	_light(stage, Vector3(0, 1.5, -37), Color("#58a4e4"), 0.82, 10.0)
	for z in [-0.35, -7.0]:
		_light(stage, Vector3(-3.95, 0.35, z), Color("#44cbe3"), 2.2, 5.0)
	for side in [-1, 1]:
		_light(stage, Vector3(side * 3.1, 1.18, -14.43), Color("#34cedf"), 0.96, 5.8)


func _sun(parent: Node3D, tilt: Vector3, tint: Color, power: float) -> DirectionalLight3D:
	var sun := DirectionalLight3D.new()
	sun.light_energy = power
	sun.light_color = tint
	sun.rotation_degrees = tilt
	parent.add_child(sun)
	return sun


func _glow(parent: Node3D, center: Vector3, diameter: float, tint: Color) -> void:
	var glow := MeshInstance3D.new()
	var plate := QuadMesh.new()
	plate.size = Vector2.ONE * diameter
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://scripts/presentation/station/miners_lamp.gdshader")
	shader.set_shader_parameter("tint", tint)
	plate.material = shader
	glow.mesh = plate
	glow.position = center
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(glow)


func _light(parent: Node3D, at: Vector3, tint: Color, energy: float, radius: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = radius
	parent.add_child(light)
	return light


func _place(t: float, delta: float) -> void:
	var travel := 25.0 * t * (0.75 + 0.25 * t)
	var rear := smoothstep(0.05, 0.66, t)
	var rise := smoothstep(0.71, 0.98, t)
	var angle := lerpf(1.85, 0.03, rear)
	var radius := lerpf(6.05, 3.55, rear)
	cart.position.z = 1 - travel
	gear.rotation.x = -0.18 * travel
	for wheel in wheels:
		wheel.rotation.x = -travel / Railway.WHEEL_RADIUS
	_ride(t, travel, rear, delta)
	camera.fov = lerpf(43, 54, rear)
	camera.position = cart.position + Vector3(sin(angle) * radius, 2.08 + rise * 2.11, cos(angle) * radius - rise * 2.35)
	var ahead := lerpf(0.88, 0.29, rear) + rise * 0.25
	camera.look_at(cart.position + Vector3(0, 1.27 - rise * 0.47, -ahead))
	var exposure := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.89, 1.0, t))
	self_modulate = Color(exposure, exposure, exposure)
	if voice:
		voice.volume_linear = exposure * 0.55


func _ride(t: float, travel: float, rear: float, delta: float) -> void:
	var jolt := sin(travel * TAU / 1.52)
	rider.rotation.z = 0.023 * sin(8.0 * t) + 0.009 * jolt
	rider.rotation.y = PI - 0.64 * (1.0 - rear)
	rider.rotation.x = 0.052 + 0.015 * jolt
	rider.animate(delta, 0.0, 0.0, -1.0)
	var soles := rider.sole_positions()
	rider.position.y += Railway.DECK_Y - minf(soles[0].y, soles[1].y)
	# Move the free scarf joint about its authored knot. Keep the collar fixed.
	var knot := Vector3(-0.365, 0.245, 1.105)
	var gust := 0.38 + 0.31 * t + 0.12 * sin(travel * 1.38) + 0.066 * sin(travel * 3.82)
	var cloth := Basis(Vector3.RIGHT, gust) * Basis(Vector3.BACK, -0.26 + sin(travel * 1.93) * 0.12)
	rider.scarf_skeleton.set_bone_pose(1, Transform3D(cloth, knot - cloth * knot))
	lamp.light_energy = 0.78 + 0.05 * jolt + 0.43 * smoothstep(0.51, 0.73, t)


func _rail_sound() -> void:
	# The paired wheel beats follow the same travel curve as _place.
	voice = AudioStreamPlayer.new()
	voice.bus = &"Effects" if AudioServer.get_bus_index(&"Effects") >= 0 else &"Master"
	voice.stream = preload("res://assets/audio/ropeway/rail.wav")
	voice.volume_db = -50
	add_child(voice)
	voice.play()


func _input(event: InputEvent) -> void:
	if ended:
		return
	get_viewport().set_input_as_handled()
	if (event is InputEventScreenTouch and event.pressed) or event.is_action_pressed("ui_accept") or event.is_action_pressed("cancel") or (
		event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	):
		finish()


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= DURATION or Motion.reduce_motion_enabled():
		finish()
	else:
		_place(elapsed / DURATION, delta)


func finish() -> void:
	if ended:
		return
	ended = true
	set_process(false)
	hide()
	voice.stop()
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	arrived.emit()
	queue_free()
