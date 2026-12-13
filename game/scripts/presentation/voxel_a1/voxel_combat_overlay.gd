extends Node2D
## Private 3D actor and effect pass registered to the existing room projection.

const Silhouette := preload("res://scripts/presentation/voxel_a1/actor_outline.gdshader")
const Motion := preload("res://scripts/presentation/art24/art24_motion_settings.gd")
const Rig := preload("res://scripts/presentation/voxel_a1/voxel_rig.gd")
const EnemyArt := preload("res://scripts/presentation/voxel_a1/voxel_enemy_art.gd")
const Effects := preload("res://scripts/presentation/voxel_a1/voxel_fx.gd")
const HostileEffects := preload("res://scripts/presentation/voxel_a1/voxel_hostile_fx.gd")
const AttackTextures := preload("res://scripts/presentation/voxel_a1/voxel_attack_textures.gd")
const Palette := preload("res://scripts/presentation/voxel_a1/voxel_enemy_palette.gd")
const Weapons := preload("res://scripts/gameplay/combat/field_weapons.gd")
const Depth := preload("res://scripts/gameplay/runtime/g41_world_object_presentation_descriptor.gd")
const Combat := preload("res://scripts/gameplay/combat/g41_combat_simulation.gd")
const Talents := preload("res://scripts/core/progression/z2_talent_runtime.gd")
const Monsters := preload("res://scripts/gameplay/combat/z1_monster_catalog.gd")
const BossArrival := preload("res://scripts/presentation/voxel_a1/voxel_boss_arrival.gd")
const FieldPointer := preload("res://scripts/presentation/voxel_a1/field_pointer.gd")
const MODEL_TYPES := [&"slime", &"slimeling", &"bat", &"drone", &"pylon", &"reel", &"magnet", &"ironback", &"field_pike", &"field_rush", &"field_slam", &"field_hades"]
const RookieCatalog := preload("res://scripts/gameplay/combat/g41_monster_catalog.gd")
const RankArt := preload("res://scripts/gameplay/combat/field_rank_catalog.gd")
const RANK_SCENES := {
	&"field_pike": preload("res://assets/voxel/hostile_v10/pike.glb"),
	&"field_rush": preload("res://assets/voxel/hostile_v10/rush.glb"),
	&"field_slam": preload("res://assets/voxel/hostile_v10/slam.glb"),
	&"field_hades": preload("res://assets/voxel/hostile_v10/hades.glb"),
}
const ELEVATION := 0.93
const SPAN := 10.0
const FLOOR := 0.065
const EFFECT_VIEW_SIZE := Vector2i(760, 756)
const MODEL_VIEW_SIZE := Vector2i(216, 200)
const BOSS_VIEW_SIZE := Vector2i(400, 336)
const PLAYER_MODEL_SCALE := 0.82
const SWING_START := 0.30
const SWING_END := 0.77
const FIELD_SWING_SECONDS := 0.42

var impacts := preload("res://scripts/presentation/voxel_a1/combat_impacts.gd").new()
var pointer: FieldPointer
var actor: Rig
var fx: Effects
var hostile_fx: HostileEffects
var stage: Node3D
var combat_entities: Node3D
var camera: Camera3D
var effects_view: SubViewport
var effects_picture: Sprite2D
var ground_effects_view: SubViewport
var ground_effects_picture: Sprite2D
var ground_passes: Array[Dictionary] = []
var shared_world: World3D
var local_view: SubViewport
var local_camera: Camera3D
var local_picture: Sprite2D
var prepared_enemies := {}
var spare_views := {}
var player_canvas: Dictionary
var hero_hit_until := 0.0
var player_draw_offset := Vector2.ZERO
var occupied_layers: Dictionary = {}
var last_local := Vector2(0.5, 0.5)
var actor_heading := Vector3.BACK
var display_yaw := 0.0
var feet_shadows: Array[Sprite2D] = []
var cast_shadow: Sprite2D
var room_light_copies: Array[OmniLight3D] = []
var player_key: DirectionalLight3D
var field_environment: Environment
var last_event := -1
var _resume_floor: Dictionary = {}
var room_key := ""
var encounter_id := ""
var clock := 0.0
var last_attack := -1.0
var free_swing_elapsed := FIELD_SWING_SECONDS
var free_swing_variant := 2
var free_swing_obstacles: Array = []
var free_swing_facing := Vector2.ZERO
var _field_contact: Dictionary = {}
var _field_shot: Dictionary = {}
var last_stride_step := -1
var gait_velocity := Vector2.ZERO
var was_sprinting := false
var was_airborne := false
var enemies: Dictionary = {}
var bolts: Dictionary = {}
var beams: Dictionary = {}
var muzzle_flashes := 0
var armor_impacts := 0
var soft_impacts := 0


func _ready() -> void:
	z_index = 660
	pointer = FieldPointer.new()
	pointer.name = "FieldPointer"
	add_child(pointer)
	visibility_changed.connect(pointer.reset)
	impacts.name = "CombatImpacts"
	impacts.z_index = 680
	add_child(impacts)
	impacts.reset()
	var view := SubViewport.new()
	effects_view = view
	view.size = EFFECT_VIEW_SIZE
	view.transparent_bg = true
	shared_world = World3D.new()
	view.world_3d = shared_world
	view.gui_disable_input = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.msaa_3d = Viewport.MSAA_2X
	add_child(view)
	var picture := Sprite2D.new()
	effects_picture = picture
	picture.hide()
	picture.texture = view.get_texture()
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.position = G41RuntimeLayout.ROOM_RECT.get_center()
	add_child(picture)
	stage = Node3D.new()
	view.add_child(stage)
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("#adb8c4")
	settings.ambient_light_energy = 0.61
	environment.environment = settings
	stage.add_child(environment)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-61, -39, 0)
	key.light_color = Color("#f4dfbc")
	key.light_energy = 0.91
	stage.add_child(key)
	camera = Camera3D.new()
	stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.cull_mask = 1
	camera.size = float(view.size.y) * SPAN / G41RuntimeLayout.ROOM_RECT.size.y
	camera.position = Vector3(0, sin(ELEVATION), cos(ELEVATION)) * 16.0
	camera.look_at(Vector3.ZERO)
	camera.current = true
	_build_ground_effects_view()
	# Same projection and pixel density as the full-room pass. Only the
	# transparent margin around nearby blade contacts and footsteps is omitted.
	local_view = SubViewport.new()
	local_view.world_3d = shared_world
	local_view.size = Vector2i(320, 320)
	local_view.transparent_bg = true
	local_view.gui_disable_input = true
	local_view.msaa_3d = view.msaa_3d
	local_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(local_view)
	local_camera = Camera3D.new()
	local_view.add_child(local_camera)
	local_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	local_camera.size = camera.size * local_view.size.y / view.size.y
	local_camera.cull_mask = camera.cull_mask
	local_camera.transform = camera.transform
	local_camera.current = true
	local_picture = Sprite2D.new()
	local_picture.texture = local_view.get_texture()
	local_picture.texture_filter = picture.texture_filter
	local_picture.hide()
	add_child(local_picture)
	combat_entities = Node3D.new()
	stage.add_child(combat_entities)
	actor = Rig.new()
	stage.add_child(actor)
	actor.build(true)
	actor.scale = Vector3.ONE * PLAYER_MODEL_SCALE
	player_canvas = _add_model_view(actor)
	player_canvas.ink.set_shader_parameter("light_gain", 1.21)
	# Each model camera culls other render layers, including light nodes.
	# Keep the player's sidelight visible to its camera and exclusive to its mesh.
	var player_layer := int(player_canvas["layer"])
	key.layers = (1 << 20) - 1
	key.light_cull_mask &= ~player_layer
	player_key = DirectionalLight3D.new()
	player_key.name = "PlayerSideLight"
	player_key.layers = player_layer
	player_key.light_cull_mask = player_layer
	player_key.rotation_degrees = Vector3(-40.0, -52.0, 0.0)
	player_key.light_color = Color("#ffe6c5")
	player_key.light_energy = 1.30
	stage.add_child(player_key)
	field_environment = settings.duplicate()
	(player_canvas.camera as Camera3D).environment = field_environment
	for i in 3:
		var bounce := OmniLight3D.new()
		bounce.layers = player_layer
		bounce.light_cull_mask = player_layer
		bounce.hide()
		stage.add_child(bounce)
		room_light_copies.append(bounce)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	gradient.colors = PackedColorArray([Color(0.10,0.076,0.061,0.8),Color(0.10,0.076,0.061,0.50),Color(0.10,0.076,0.061,0)])
	var footprint := GradientTexture2D.new()
	footprint.width = 48
	footprint.height = 48
	footprint.gradient = gradient
	footprint.fill = GradientTexture2D.FILL_RADIAL
	footprint.fill_from = Vector2(0.5,0.5)
	footprint.fill_to = Vector2(1.0,0.5)
	cast_shadow = Sprite2D.new()
	cast_shadow.texture = footprint
	cast_shadow.z_as_relative = false
	add_child(cast_shadow)
	for side in 2:
		var shade := Sprite2D.new()
		shade.texture = footprint
		shade.z_as_relative = false
		add_child(shade)
		feet_shadows.append(shade)
	fx = Effects.new()
	stage.add_child(fx)
	fx.build()
	fx.attach_blade_canvas(self, G41RuntimeLayout.ROOM_RECT.get_center(), G41RuntimeLayout.ROOM_RECT.size.y / SPAN, ELEVATION)
	hostile_fx = HostileEffects.new()
	stage.add_child(hostile_fx)
	hostile_fx.build()
	if DisplayServer.get_name() != "headless":
		_prime_effect_rendering.call_deferred()
		_prepare_enemy_models.call_deferred()


func _build_ground_effects_view() -> void:
	ground_effects_view = SubViewport.new()
	ground_effects_view.name = "GroundEffectsViewport"
	ground_effects_view.size = effects_view.size
	ground_effects_view.world_3d = shared_world
	ground_effects_view.transparent_bg = true
	ground_effects_view.gui_disable_input = true
	ground_effects_view.msaa_3d = effects_view.msaa_3d
	ground_effects_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(ground_effects_view)
	var floor_camera := Camera3D.new()
	floor_camera.projection = camera.projection
	floor_camera.size = camera.size
	floor_camera.cull_mask = HostileEffects.GROUND_LAYER
	ground_effects_view.add_child(floor_camera)
	floor_camera.transform = camera.transform
	floor_camera.current = true
	ground_effects_picture = Sprite2D.new()
	ground_effects_picture.texture = ground_effects_view.get_texture()
	ground_effects_picture.texture_filter = effects_picture.texture_filter
	ground_effects_picture.position = effects_picture.position
	# Ground shocks sit below feet, upright props and every actor silhouette.
	ground_effects_picture.z_as_relative = false
	ground_effects_picture.z_index = Depth.ground_depth(0.0) - 3
	ground_effects_picture.hide()
	add_child(ground_effects_picture)

	for side: int in [192, 272, 360]:
		ground_passes.append(_make_ground_pass(side))


func _make_ground_pass(side: int) -> Dictionary:
	var view := SubViewport.new()
	view.name = "GroundEffectsPatch%d" % side
	view.size = Vector2i(side, side)
	view.world_3d = shared_world
	view.transparent_bg = true
	view.gui_disable_input = true
	view.msaa_3d = effects_view.msaa_3d
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	var ground_camera := Camera3D.new()
	ground_camera.projection = camera.projection
	ground_camera.size = camera.size * float(side) / effects_view.size.y
	ground_camera.cull_mask = HostileEffects.GROUND_LAYER
	view.add_child(ground_camera)
	ground_camera.transform = camera.transform
	ground_camera.current = true
	return {"view": view, "camera": ground_camera}


func _update_ground_effects() -> void:
	ground_effects_picture.visible = hostile_fx.ground_active
	if not hostile_fx.ground_active:
		return
	var bounds: AABB = hostile_fx.ground_bounds
	var viewport := ground_effects_view
	var focus := Vector3.ZERO
	for pass_info in ground_passes:
		var ground_camera := pass_info.camera as Camera3D
		if _fx_fits_square(bounds, ground_camera.size):
			viewport = pass_info.view
			focus = bounds.get_center()
			ground_camera.position = camera.position + focus
			break
	var texture := viewport.get_texture()
	if ground_effects_picture.texture != texture:
		ground_effects_picture.texture = texture
	ground_effects_picture.position = picture_position(focus)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _fx_fits_square(bounds: AABB, span: float) -> bool:
	var projected_size := Vector2(bounds.size.x, bounds.size.dot(camera.basis.y.abs()))
	return maxf(projected_size.x, projected_size.y) + 0.24 < span


func _prepare_enemy_models() -> void:
	# First encounters with imported bosses cost more than primitive actors.
	# Prime those meshes before the lobby can hand off to gameplay.
	var order := [&"field_hades", &"field_rush", &"field_slam"]
	for kind: StringName in MODEL_TYPES:
		if kind not in order:
			order.append(kind)
	_prepare_next_enemy(order)


func _prepare_next_enemy(order: Array, last: StringName = &"", size := Vector2i.ZERO) -> void:
	# A fast departure may already have claimed both the model and slot.
	if prepared_enemies.has(last):
		(prepared_enemies[last].node as Node3D).hide()
	if spare_views.has(size):
		var previous := (spare_views[size].camera as Camera3D).get_parent() as SubViewport
		previous.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	while not order.is_empty() and not is_visible_in_tree():
		var kind: StringName = order.pop_front()
		var row := _create_actor(kind)
		var model := row["node"] as Node3D
		model.hide()
		prepared_enemies[kind] = row
		var boss_shape := kind in [&"ironback", &"pylon", &"magnet", &"field_hades", &"field_slam", &"field_rush"]
		var size_key := BOSS_VIEW_SIZE if boss_shape else MODEL_VIEW_SIZE
		if not spare_views.has(size_key):
			var canvas := _add_model_view(model, size_key, 1.43 if boss_shape else 0.95)
			if canvas.is_empty():
				continue
			(canvas.sprite as Sprite2D).hide()
			spare_views[size_key] = canvas
		var slot: Dictionary = spare_views[size_key]
		var parts := _assign_render_layer(model, int(slot.layer))
		# Build the imported meshes' cached ray trees off the first combat frame.
		if RANK_SCENES.has(kind):
			for part: MeshInstance3D in parts:
				if part.mesh != null:
					part.mesh.generate_triangle_mesh()
		var view := (slot.camera as Camera3D).get_parent() as SubViewport
		_position_model_view(slot, model.position, 0.5)
		model.show()
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		# A node-bound one-shot is released on scene close, even mid-warmup.
		RenderingServer.frame_post_draw.connect(_prepare_next_enemy.bind(order, kind, size_key), CONNECT_ONE_SHOT)
		return


func _take_model_view(model: Node3D, size_key: Vector2i, lift: float) -> Dictionary:
	if not spare_views.has(size_key):
		return _add_model_view(model, size_key, lift)
	var slot: Dictionary = spare_views[size_key]
	spare_views.erase(size_key)
	slot["parts"] = _assign_render_layer(model, int(slot.layer))
	slot.lift = lift
	((slot.camera as Camera3D).get_parent() as SubViewport).render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	return slot


func _prime_effect_rendering() -> void:
	# Draw the real trail and slam shaders while the gameplay sprite is hidden.
	# Compatibility compiles these variants on their first visible surface.
	if is_visible_in_tree():
		return
	var player_rng := fx.rng.state
	var enemy_rng := hostile_fx.rng.state
	fx.prime_render_pipeline()
	var origin := Vector3(0.0, FLOOR, 0.15)
	hostile_fx.release(&"ground_slam", origin, origin, Vector3.BACK, 2.1, PackedVector3Array(), PI / 3.0)
	hostile_fx.weapon_ribbon("__lobby_warmup", PackedVector3Array([Vector3(-0.30, 0.42, 0.22), Vector3(0.74, 0.49, 0.24)]))
	hostile_fx.begin_frame(0.075)
	hostile_fx.weapon_ribbon("__lobby_warmup", PackedVector3Array([Vector3(-0.24, 0.41, 0.46), Vector3(0.72, 0.51, 0.74)]))
	hostile_fx.step(0.075, camera)
	effects_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	local_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	ground_effects_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	for pass_info in ground_passes:
		if is_visible_in_tree():
			return
		(pass_info.view as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
	if is_visible_in_tree():
		return
	# The 2D blade uses a different shader from the already warmed 3D blade.
	# Draw a copy in a private target while the world and HUD remain untouched.
	fx.present_blade(true)
	var canvas_warmup := SubViewport.new()
	canvas_warmup.size = Vector2i(96, 96)
	canvas_warmup.transparent_bg = true
	add_child(canvas_warmup)
	for blade in fx.blade_canvas:
		var patch := MeshInstance2D.new()
		patch.mesh = blade.mesh
		patch.material = blade.material
		patch.texture = blade.texture
		patch.position = Vector2(48, 48)
		canvas_warmup.add_child(patch)
	canvas_warmup.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	canvas_warmup.queue_free()
	if is_visible_in_tree():
		return
	fx.clear()
	hostile_fx.clear()
	fx.rng.state = player_rng
	hostile_fx.rng.state = enemy_rng


static func visual_type(data: Dictionary) -> StringName:
	var kind := StringName(data.get("monster_type", &""))
	if RookieCatalog.BEGINNERS.has(kind):
		return RookieCatalog.BEGINNERS[kind]["base_type"]
	match StringName(data.get("behavior_id", &"")):
		&"directional_guard":
			return &"ironback"
		&"four_way_laser":
			return &"pylon"
		&"live_cable":
			return &"reel"
		&"magnetic_pull":
			return &"magnet"
	return StringName(Monsters.definition(kind).get("base_type", kind)) if Monsters.supports(kind) else kind


func request_field_swing(obstacles: Array, facing := Vector2.ZERO) -> bool:
	if free_swing_elapsed < FIELD_SWING_SECONDS or not is_visible_in_tree():
		return false
	free_swing_elapsed = 0.0
	free_swing_variant = (free_swing_variant + 1) % 3
	free_swing_obstacles = obstacles
	free_swing_facing = facing
	last_attack = -1.0
	return true


func take_field_swing_contact() -> Dictionary:
	var contact := _field_contact
	_field_contact = {}
	return contact


func present_field_shot(fact: Dictionary) -> void:
	_field_shot = fact


func present_boss_arrival(snapshot: Dictionary) -> void:
	for enemy: Dictionary in snapshot.get("enemies", []):
		var profile: Dictionary = BossArrival.PROFILES.get(enemy.get("behavior_id", &""), {})
		var row: Dictionary = enemies.get(str(enemy.get("enemy_id", "")), {})
		if profile.is_empty() or row.is_empty():
			continue
		var model := row["node"] as Node3D
		var ink: Color = profile["color"]
		var tips: Array = row.get("fist_tips", [])
		if tips.is_empty():
			fx.impact(model.position + Vector3.UP * 0.35, model.basis.z, ink, &"armor")
		else:
			for tip: Node3D in tips:
				fx.impact(tip.global_position, model.basis.z, ink, &"armor")
		return


func advance(delta: float, position_local: Vector2, facing: Vector2, snapshot: Dictionary, motion: Dictionary = {}) -> void:
	if actor == null or not is_visible_in_tree():
		return
	# Boss and hero must be sorted from the same displayed simulation sample.
	if bool(snapshot.get("active", false)):
		position_local = Vector2(snapshot.get("player", {}).get("pos", position_local))
	var next_room := String(snapshot.get("room_key", ""))
	var changed := next_room != room_key
	if changed:
		pointer.reset()
		impacts.reset()
		room_key = next_room
		encounter_id = ""
		last_event = -1
		last_attack = -1.0
		free_swing_elapsed = FIELD_SWING_SECONDS
		free_swing_obstacles.clear()
		_field_contact.clear()
		_field_shot = {}
		hero_hit_until = 0.0
		was_sprinting = false
		was_airborne = false
		last_stride_step = -1
		fx.clear()
		hostile_fx.clear()
		hostile_fx.terrain.clear()
	var encounter := String(snapshot.get("encounter_id", ""))
	if not encounter.is_empty() and encounter != encounter_id:
		impacts.reset()
		encounter_id = encounter
		last_event = -1
		free_swing_elapsed = FIELD_SWING_SECONDS
		hostile_fx.terrain.clear()
		for bounds: Rect2 in snapshot.get("arena_obstacles", []):
			var first := _world(bounds.position, FLOOR)
			var last := _world(bounds.end, FLOOR)
			hostile_fx.terrain.append(Rect2(first.x, first.z, last.x - first.x, last.z - first.z))
	if not _resume_floor.is_empty():
		if encounter_id == _resume_floor.encounter:
			last_event = maxi(last_event, _resume_floor.index)
		_resume_floor.clear()
	var visual_delta := minf(delta, 0.05)
	clock += visual_delta
	fx.begin_frame(visual_delta)
	hostile_fx.begin_frame(visual_delta)
	var travel := position_local - last_local
	var sample_velocity := travel / delta if not changed and delta > 0.0 else Vector2.ZERO
	sample_velocity = Vector2(motion.get("approach_velocity", sample_velocity))
	# Combat arrives as interpolated fixed steps and field motion as per-frame
	# distance. Filter the gait input, never the feet's world position.
	gait_velocity = Vector2.ZERO if changed else gait_velocity.lerp(sample_velocity, 1.0 - exp(-visual_delta * 22.0))
	var speed := gait_velocity.length() * SPAN
	last_local = position_local
	var attack: Dictionary = snapshot.get("player_attack_geometry", {})
	var field_swing := not bool(snapshot.get("active", false)) and free_swing_elapsed < FIELD_SWING_SECONDS
	var aim := free_swing_facing if field_swing and free_swing_facing != Vector2.ZERO else facing
	if not attack.is_empty():
		aim = Vector2(attack.get("facing", aim))
	elif not _field_shot.is_empty():
		aim = Vector2(_field_shot.get("facing", aim))
	var heading := _direction(aim)
	if heading.length_squared() > 0.001:
		actor_heading = heading

	var combat_player: Dictionary = snapshot.get("player", {})
	var loadout: Dictionary = snapshot.get("field_weapons", {})
	var lift := float(motion.get("visual_lift", 0.0))
	var airborne := float(motion.get("airborne", 0.0))
	var sprinting := bool(motion.get("sprinting", false)) and speed > 1.2
	var state := StringName(combat_player.get("state", &"idle"))
	actor.position = _world(position_local, FLOOR + lift * SPAN)
	var strike := _attack_phase(combat_player)
	# The stage fits rectangular rooms by stretching X. Undo that stretch about
	# the feet, including the blade and grip sockets used by the effects pass.
	var screen_axes := get_global_transform_with_canvas()
	var x_fix := screen_axes.y.length() / maxf(screen_axes.x.length(), 0.001)
	var goal := atan2(actor_heading.x / x_fix, actor_heading.z)
	var attacking := field_swing or strike >= 0.0
	var rate := 27.0 if attacking else 15.0
	display_yaw = goal if changed else rotate_toward(display_yaw, goal, rate * visual_delta)
	actor.basis = Basis(Vector3.UP, display_yaw).scaled(Vector3(x_fix, 1, 1) * PLAYER_MODEL_SCALE)
	var selected := StringName(loadout.get("selected", Weapons.AXE))
	var weapon := StringName(attack.get("weapon", selected))
	var variant := int(String(attack.get("attack_id", "0")).get_slice("_", 2)) % 3
	var obstacles: Array = snapshot.get("arena_obstacles", [])
	if selected != Weapons.AXE:
		free_swing_elapsed = FIELD_SWING_SECONDS
	elif field_swing:
		var before := free_swing_elapsed
		free_swing_elapsed = minf(FIELD_SWING_SECONDS, free_swing_elapsed + visual_delta)
		strike = free_swing_elapsed / FIELD_SWING_SECONDS
		variant = free_swing_variant
		obstacles = free_swing_obstacles
		if before < FIELD_SWING_SECONDS * 0.50 and strike >= 0.50:
			_field_contact = {"weapon": Weapons.AXE, "shape": &"sector", "origin": position_local,
				"facing": aim, "range": Combat.PLAYER_ATTACK_RANGE, "cone_dot": Combat.PLAYER_ATTACK_CONE_DOT,
				"arena_obstacles": obstacles}
	var origin := Vector2(attack.get("origin", position_local))
	var previous_model := actor.held_model
	var running := float(sprinting) if not motion.is_empty() else smoothstep(3.2, 5.2, speed)
	var pose_speed := minf(speed, 8.0 if sprinting else 6.0)
	var attack_advanced := weapon == Weapons.AXE and strike >= SWING_START and strike > last_attack and last_attack < SWING_END
	var step_yaw := angle_difference(display_yaw, atan2(gait_velocity.x / x_fix, gait_velocity.y / sin(ELEVATION))) if speed > 0.01 else 0.0
	var fresh_events := _take_visual_events(snapshot.get("recent_events", []))
	var hit_actors := {}
	for event: Dictionary in fresh_events:
		if event.get("event_type") == &"player_attack_resolved":
			_prime_firearm_pose(event)
			for id: String in event.get("hit_enemy_ids", []):
				hit_actors[id] = true
		elif event.get("event_type") == &"player_damaged":
			var direct := int(event.get("actual_hp_loss", 0)) > 0
			if direct or int(event.get("absorbed", 0)) > 0:
				hero_hit_until = clock + 0.15
				player_canvas.ink.set_shader_parameter("flash_tint", Color("#ff8259" if direct else "#b5faff"))
	_light_contact(player_canvas, hero_hit_until - clock)
	if not _field_shot.is_empty():
		_prime_firearm_pose(_field_shot)
	actor.animate(visual_delta, pose_speed, running, strike, weapon,
		float(loadout.get("reload", 0.0)), airborne, variant, state, step_yaw)
	var foot_contact := _update_footing(position_local.y, lift)
	_match_room_lights(position_local, lift)
	if attack_advanced:
		var start := maxf(SWING_START, last_attack)
		var finish := minf(SWING_END, strike)
		var phase_span := maxf(0.001, strike - maxf(0.0, last_attack))
		if last_attack < SWING_START:
			var start_age := visual_delta * clampf((strike - start) / phase_span, 0.0, 1.0)
			fx.trace(_clip_blade(actor.blade_points_at(start, variant), origin, obstacles), variant, start_age)
		var steps := mini(6, int(ceil((finish - start) / 0.045)))
		for i in range(1, steps):
			var sample := lerpf(start, finish, float(i) / steps)
			var age := visual_delta * clampf((strike - sample) / phase_span, 0.0, 1.0)
			fx.trace(_clip_blade(actor.blade_points_at(sample, variant), origin, obstacles), variant, age)
		if strike > SWING_END:
			fx.trace(_clip_blade(actor.blade_points_at(SWING_END, variant), origin, obstacles), variant)
	if actor.held_model != previous_model:
		player_canvas["parts"] = _assign_render_layer(actor, int(player_canvas["layer"]))
	_position_model_view(player_canvas, actor.position, position_local.y)
	(player_canvas["sprite"] as Sprite2D).position += player_draw_offset
	if attack_advanced and strike <= SWING_END:
		fx.trace(_clip_blade(actor.blade_points(), origin, obstacles), variant)
	last_attack = strike
	var stride_step := floori(actor.gait * 2.0) if sprinting else -1
	if lift <= 0.001 and ((sprinting and stride_step != last_stride_step) or was_airborne):
		fx.footstep(foot_contact, actor_heading, not was_sprinting or was_airborne)
	last_stride_step = stride_step
	was_sprinting = sprinting
	was_airborne = lift > 0.001
	var seen := _sync_actors(snapshot.get("enemies", []), x_fix, hit_actors, obstacles, visual_delta)
	_events(fresh_events, snapshot.get("hazards", []))
	var hero_foot := G41RuntimeLayout.ROOM_RECT.position + position_local * G41RuntimeLayout.ROOM_RECT.size + player_draw_offset
	impacts.advance(delta, fresh_events, snapshot, hero_foot, aim)
	if not _field_shot.is_empty() and actor.muzzle != null:
		_player_hit(_field_shot)
		_field_shot = {}
	_sync_projectiles(snapshot)
	_retire_actors(seen)
	pointer.advance(snapshot)
	var target := actor.position + Vector3.UP * 0.6
	fx.crop_center = target
	var player_effects := fx.step(visual_delta)
	var enemy_effects := hostile_fx.step(visual_delta, camera)
	_update_ground_effects()
	var rendering_effects := player_effects or enemy_effects
	var radius := local_camera.size * 0.5
	var blade_only := player_effects and fx.batchable and not enemy_effects
	fx.present_blade(blade_only)
	fx.flat_particles.visible = blade_only and fx.has_particles
	if fx.flat_particles.visible:
		fx.flat_particles.queue_redraw()
	var local_only := not blade_only and player_effects and not enemy_effects and fx.draw_radius < radius
	var crop_center := target
	if enemy_effects and hostile_fx.air_active:
		var bounds: AABB = hostile_fx.air_bounds
		if player_effects:
			var span := Vector3.ONE * fx.draw_radius
			bounds = bounds.merge(AABB(target - span, span * 2.0))
		local_only = _fx_fits_square(bounds, local_camera.size)
		crop_center = bounds.get_center()
	local_picture.visible = local_only
	effects_picture.visible = rendering_effects and not local_only and not blade_only
	if local_only:
		local_camera.position = camera.position + crop_center
		local_picture.position = picture_position(crop_center)
		local_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	elif effects_picture.visible:
		effects_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _update_footing(depth: float, lift: float) -> Vector3:
	var feet := actor.sole_positions()
	if feet.size() != 2:
		return Vector3(actor.position.x, FLOOR + 0.025, actor.position.z)
	var low := minf(feet[0].y, feet[1].y)
	var align := FLOOR + lift * SPAN - low
	actor.position.y += align
	for i in feet.size():
		var gap := maxf(feet[i].y + align - FLOOR, 0.0)
		var floor_point := Vector3(feet[i].x, FLOOR, feet[i].z)
		var shadow := feet_shadows[i]
		shadow.position = picture_position(floor_point) + player_draw_offset
		var softness := clampf(gap * 1.8, 0.0, 1.0)
		shadow.scale = Vector2(0.36, 0.19) * lerpf(1.0, 1.42, softness)
		shadow.modulate.a = lerpf(0.87, 0.22, softness)
		shadow.z_index = Depth.ground_depth(depth) - 1
	# The lowest boot owns the dust contact. On a two-foot landing, use its center.
	var ground := feet[0].lerp(feet[1], 0.5) if absf(feet[0].y - feet[1].y) < 0.035 else (feet[0] if feet[0].y < feet[1].y else feet[1])
	ground.y = FLOOR + 0.025
	return ground


func _set_cast_shadow(local_pos: Vector2, lift: float, away: Vector2) -> void:
	var floor_center := picture_position(_world(local_pos, FLOOR))
	var offset := away.limit_length(1.0) * 10.0
	cast_shadow.position = floor_center + offset * 0.54 + player_draw_offset
	cast_shadow.rotation = offset.angle()
	cast_shadow.scale = Vector2(0.47 + offset.length() * 0.026, 0.24) * (1.0 + minf(lift * 2.0, 0.18))
	cast_shadow.modulate.a = 0.49 - minf(lift * 2.3, 0.24)
	cast_shadow.z_index = Depth.ground_depth(local_pos.y) - 2


func _match_room_lights(local_pos: Vector2, lift: float) -> void:
	var room = get_parent().get("b_room_view")
	if not is_instance_valid(room) or not room.visible or not is_instance_valid(room.subject_light):
		_set_cast_shadow(local_pos, lift, Vector2(0.65, 0.4))
		player_key.light_energy = 0.95
		player_key.light_color = Color("#f4dfbc")
		field_environment.ambient_light_energy = 0.61
		field_environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		for copy in room_light_copies:
			copy.hide()
		return
	# Use the actual torch and work-lamp transforms from the cached room.
	# Only the two nearest torches can reach the character at any one time.
	var room_point: Vector3 = room.local_to_model(local_pos)
	var first: OmniLight3D
	var second: OmniLight3D
	var d1 := INF
	var d2 := INF
	for light: OmniLight3D in room.candle_lights:
		var dist := room_point.distance_squared_to(light.position)
		if dist < d1:
			second = first
			d2 = d1
			first = light
			d1 = dist
		elif dist < d2:
			second = light
			d2 = dist
	field_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	field_environment.ambient_light_color = Color("#aeb9b0")
	field_environment.ambient_light_energy = 0.46
	player_key.light_color = Color("#c6cace")
	player_key.light_energy = 0.73
	var sources := [first, second, room.subject_light]
	var shadow_direction := Vector2(0.09, 0.05)
	var length_ratio: float = SPAN / (sin(ELEVATION) * room.Y_SPAN)
	for i in sources.size():
		var light := sources[i] as OmniLight3D
		var copy := room_light_copies[i]
		copy.visible = light != null and light.is_visible_in_tree() and room_point.distance_to(light.position) < light.omni_range + 1.6
		if not copy.visible:
			continue
		var separation := light.position - room_point
		copy.position = _world(local_pos, FLOOR) + separation * length_ratio
		var influence := pow(maxf(0.0, 1.0 - separation.length() / light.omni_range), 2.0)
		shadow_direction -= Vector2(separation.x, separation.z * sin(ELEVATION)).normalized() * influence * light.light_energy
		copy.light_color = light.light_color
		copy.omni_range = light.omni_range * length_ratio
		copy.omni_attenuation = light.omni_attenuation
		copy.light_energy = light.light_energy * pow(length_ratio, light.omni_attenuation) * 0.65
	_set_cast_shadow(local_pos, lift, shadow_direction / maxf(0.18, shadow_direction.length()))


func picture_position(target: Vector3) -> Vector2:
	return G41RuntimeLayout.ROOM_RECT.get_center() + camera.unproject_position(target) - Vector2(EFFECT_VIEW_SIZE) * 0.5


func emitter_picture(owner_id: String, direction: Vector2 = Vector2.ZERO) -> Vector2:
	var row: Dictionary = enemies.get(owner_id, {})
	var emitters: Array = row.get("emitters", [])
	if emitters.is_empty() or not (row["node"] as Node3D).visible:
		return Vector2.INF
	var model := row["node"] as Node3D
	var heading := _direction(direction)
	var selected := emitters[0] as Node3D
	var alignment := -INF
	for port: Node3D in emitters:
		var facing := (port.global_position - model.global_position).dot(heading)
		if facing > alignment:
			selected = port
			alignment = facing
	return picture_position(selected.global_position)


func _attack_phase(player: Dictionary) -> float:
	var speed := Talents.speed_multiplier(player.get("z2_talents", {}), "attack_speed_percent")
	var timer := float(player.get("state_timer", 0.0)) * speed
	match player.get("state", &""):
		&"attack_windup":
			return lerpf(0.0, 0.40, 1.0 - clampf(timer / Combat.PLAYER_ATTACK_WINDUP, 0.0, 1.0))
		&"attack_active":
			return lerpf(0.40, 0.77, 1.0 - clampf(timer / Combat.PLAYER_ATTACK_ACTIVE, 0.0, 1.0))
		&"attack_recovery":
			return lerpf(0.77, 1.0, 1.0 - clampf(timer / Combat.PLAYER_ATTACK_RECOVERY, 0.0, 1.0))
	return -1.0


func _add_model_view(model: Node3D, view_size := MODEL_VIEW_SIZE, lift := 0.95) -> Dictionary:
	var layer_index := 1
	while occupied_layers.has(layer_index):
		layer_index += 1
	if layer_index >= HostileEffects.GROUND_LAYER_INDEX:
		if spare_views.is_empty():
			return {}
		var key: Vector2i = spare_views.keys()[0]
		var spare: Dictionary = spare_views[key]
		spare_views.erase(key)
		layer_index = int(spare.index)
		(spare.sprite as Sprite2D).hide()
		(spare.sprite as Sprite2D).queue_free()
	occupied_layers[layer_index] = true
	var mask := 1 << layer_index
	var parts := _assign_render_layer(model, mask)
	var sprite := Sprite2D.new()
	sprite.z_as_relative = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var ink := ShaderMaterial.new()
	ink.shader = Silhouette
	sprite.material = ink
	add_child(sprite)
	var view := SubViewport.new()
	view.size = view_size
	view.world_3d = shared_world
	view.transparent_bg = true
	view.gui_disable_input = true
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	view.msaa_3d = Viewport.MSAA_2X
	sprite.add_child(view)
	var model_camera := Camera3D.new()
	view.add_child(model_camera)
	model_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	model_camera.size = float(view.size.y) * SPAN / G41RuntimeLayout.ROOM_RECT.size.y
	model_camera.cull_mask = mask
	model_camera.current = true
	sprite.texture = view.get_texture()
	return {"ink": ink, "sprite": sprite, "camera": model_camera, "index": layer_index, "layer": mask, "lift": lift, "parts": parts}


func _light_contact(row: Dictionary, remaining: float) -> void:
	if remaining <= 0.0 and not row.get("flashing", false):
		return
	var flash := 0.0
	if remaining > 0.0:
		flash = smoothstep(0.03, 0.135, remaining) * (0.20 if Motion.reduce_motion_enabled() else 0.77)
	row.ink.set_shader_parameter("flash", flash)
	row["flashing"] = flash > 0.0


func _assign_render_layer(model: Node3D, layer: int) -> Array[Node]:
	# Reuse the render pass's mesh list for picking, including pooled views.
	var parts := model.find_children("*", "MeshInstance3D", true, false)
	for child in parts:
		(child as MeshInstance3D).layers = layer
	return parts


func _position_model_view(row: Dictionary, position: Vector3, depth: float) -> void:
	var target := position + Vector3.UP * float(row["lift"])
	var sprite := row["sprite"] as Sprite2D
	var model_camera := row["camera"] as Camera3D
	sprite.position = picture_position(target)
	sprite.z_index = Depth.ground_depth(depth)
	model_camera.position = camera.position + target
	model_camera.basis = camera.basis


func _clip_blade(points: PackedVector3Array, center: Vector2, obstacles: Array) -> PackedVector3Array:
	for i in points.size():
		var p := points[i]
		var at := Vector2(p.x, p.z * sin(ELEVATION)) / SPAN + Vector2(0.5, 0.5)
		var first := at
		var distance := at.distance_squared_to(center)
		for bounds in obstacles:
			var rect := Rect2(bounds)
			var corners := [rect.position, rect.position + Vector2(rect.size.x, 0), rect.end, rect.position + Vector2(0, rect.size.y)]
			for side in 4:
				var contact = Geometry2D.segment_intersects_segment(center, at, corners[side], corners[(side + 1) % 4])
				if contact is Vector2 and center.distance_squared_to(contact) < distance:
					first = contact
					distance = center.distance_squared_to(contact)
		points[i] = _world(first, p.y)
	return points


func _sync_actors(snapshots: Array, x_fix: float, hit_actors: Dictionary, obstacles: Array, delta: float) -> Dictionary:
	var seen := {}
	var views = get_parent().get("enemy_views")
	for data: Dictionary in snapshots:
		var kind := visual_type(data)
		if kind not in MODEL_TYPES:
			continue
		var id := String(data["enemy_id"])
		seen[id] = true
		if not enemies.has(id):
			var instance: Dictionary
			if prepared_enemies.has(kind):
				instance = prepared_enemies[kind]
				prepared_enemies.erase(kind)
			else:
				instance = _create_actor(kind)
			var profile: Dictionary = BossArrival.PROFILES.get(data.get("behavior_id", &""), {})
			var boss := not profile.is_empty()
			if boss:
				(instance["node"] as Node3D).scale = Vector3.ONE * float(profile["scale"])
			var canvas := _take_model_view(instance["node"], BOSS_VIEW_SIZE if boss else MODEL_VIEW_SIZE, 1.43 if boss else 0.95)
			if canvas.is_empty():
				(instance["node"] as Node3D).queue_free()
				continue
			instance["canvas"] = canvas
			instance["behavior"] = StringName(data.get("behavior_id", &""))
			instance["charge_color"] = Palette.lamp(kind, instance["behavior"])
			enemies[id] = instance
		var row: Dictionary = enemies[id]
		row["sample"] = data
		if views is Dictionary and views.has(id) and row.get("bar") != views[id].health_background:
			row["bar"] = views[id].health_background
		var model := row["node"] as Node3D
		model.visible = int(data.get("hp", 1)) > 0
		(row["canvas"]["sprite"] as Sprite2D).visible = model.visible
		var local := Vector2(data["pos"])
		var airborne := kind in [&"bat", &"drone", &"reel"]
		var altitude := 0.34 + sin(clock * 5.7) * 0.058 if airborne else 0.0
		var lift := float(data.get("visual_lift", 0.0)) * SPAN / (G41RuntimeLayout.ROOM_RECT.size.y * cos(ELEVATION))
		model.position = _world(local, FLOOR + altitude + lift)
		var heading := _direction(Vector2(data.get("facing", local.direction_to(last_local))))
		var scale_factor := float(BossArrival.PROFILES.get(data.get("behavior_id", &""), {}).get("scale", 1.0))
		var yaw := 0.0 if kind == &"pylon" else atan2(heading.x / x_fix, heading.z)
		# A static pulse has no directional attack. Keep its face visible
		# while it watches the player slide around either side of the plinth.
		if data.get("behavior_id") == &"rookie_pulse":
			yaw = clampf((last_local.x - local.x) * 2.6, -0.72, 0.72)
		if kind not in [&"field_slam", &"field_rush"]:
			yaw = lerp_angle(float(row.get("yaw", yaw)), yaw, 1.0 - exp(-delta * 21.0))
			row["yaw"] = yaw
		model.basis = Basis(Vector3.UP, yaw).scaled(Vector3(x_fix, 1.0, 1.0) * scale_factor)
		var state := StringName(data.get("state", &"idle"))
		var body := row["body"] as Node3D
		if hit_actors.has(id):
			row["hit_until"] = clock + 0.16
		var recoil := clampf(float(row.get("hit_until", 0.0)) - clock, 0.0, 0.16)
		_light_contact(row.canvas, recoil)
		body.rotation.x = -recoil * (0.45 if Motion.reduce_motion_enabled() else 1.72)
		if row.has("rank_animation"):
			_pose_rank_actor(row, kind, data, delta)
			if kind == &"field_hades" and row.has("bident") and model.visible:
				var bident := row["bident"] as Node3D
				if state == &"active" or (state == &"cooldown" and row.get("visible_state") == &"active"):
					var blade := PackedVector3Array([bident.to_global(Vector3(0, 2.08, 0)), bident.to_global(Vector3(0, 2.94, 0))])
					hostile_fx.weapon_ribbon(id, _clip_blade(blade, local, obstacles))
		else:
			_pose_field_enemy(row, data, delta)
		if kind == &"field_rush":
			var at := _world(local, FLOOR)
			var last := Vector3(row.get("wake_anchor", at))
			var charging := state == &"active"
			var braking := state == &"cooldown" and bool(row.get("was_charging", false))
			if (charging or braking) and last.distance_to(at) >= (0.15 if braking else 0.34):
				hostile_fx.charge_step(last, at, heading)
				row["wake_anchor"] = at
			elif not charging:
				row["wake_anchor"] = at
			row["was_charging"] = charging
		_position_model_view(row["canvas"], model.position, local.y)
		row["visible_state"] = state
	return seen


func _retire_actors(seen: Dictionary) -> void:
	for id in enemies.keys():
		if seen.has(id):
			continue
		var row: Dictionary = enemies[id]
		var model := row["node"] as Node3D
		var canvas: Dictionary = row["canvas"]
		model.hide()
		model.queue_free()
		var sprite := canvas["sprite"] as Sprite2D
		var view := (canvas["camera"] as Camera3D).get_parent() as SubViewport
		if spare_views.has(view.size):
			sprite.queue_free()
			occupied_layers.erase(canvas["index"])
		else:
			sprite.hide()
			spare_views[view.size] = canvas
		enemies.erase(id)


func _create_actor(kind: StringName) -> Dictionary:
	var anchor := Node3D.new()
	combat_entities.add_child(anchor)
	var body := Node3D.new()
	anchor.add_child(body)
	var row := {"node": anchor, "body": body, "type": kind}
	if RANK_SCENES.has(kind):
		var shape: Node3D = (RANK_SCENES[kind] as PackedScene).instantiate() as Node3D
		shape.scale = Vector3.ONE * float(RankArt.PROFILES[kind]["model_scale"])
		body.add_child(shape)
		if kind == &"field_rush":
			# The GLB retains its lineup offset. Ground depth and collision use
			# the center of the belly where it rests on the floor.
			var model_root := shape.find_child("*Tall scout root*", false, false) as Node3D
			if model_root != null:
				model_root.position.z = 0.0
		elif kind == &"field_hades":
			var bident := shape.find_child("*Bident grip*", true, false) as Node3D
			if bident != null:
				row["bident"] = bident
		var animation := shape.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if animation != null and animation.has_animation(&"attack"):
			animation.play(&"attack")
			animation.pause()
			row["rank_animation"] = animation
		return row
	match kind:
		&"pylon":
			row.merge(EnemyArt.pylon_parts(body))
		&"reel":
			row.merge(EnemyArt.reel_parts(body))
		&"magnet":
			row.merge(EnemyArt.magnet_parts(body))
		&"drone":
			var rotor := Node3D.new()
			rotor.position.y = 0.45
			body.add_child(rotor)
			row["rotor"] = rotor
			row["lens"] = EnemyArt.drone_parts(body, rotor)
			row["energy_parts"] = [row["lens"]]
		&"bat":
			EnemyArt.faceted(body, Vector3(0, 0.40, 0.0), Vector3(0.59, 0.53, 0.50), Color("#665778"))
			row["energy_parts"] = [EnemyArt.bat_face(body)]
			var wings: Array[Node3D] = []
			for sign_value in [-1.0, 1.0]:
				var wing := Node3D.new()
				wing.position = Vector3(float(sign_value) * 0.27, 0.49, 0.0)
				body.add_child(wing)
				EnemyArt.wing(wing, sign_value)
				wings.append(wing)
			row["wings"] = wings
		&"ironback":
			EnemyArt.armor(body, Vector3(0, 0.58, 0.0), Vector3(1.10, 1.06, 0.65), EnemyArt.IRON)
			EnemyArt.ironback_parts(row, body)
		_:
			row.merge(EnemyArt.gel(body, kind == &"slimeling"))
	return row


func _light_rank_model(shape: Node3D, kind: StringName) -> void:
	var adjusted := {}
	for node in shape.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		for surface in part.mesh.get_surface_count():
			var base := part.mesh.surface_get_material(surface) as StandardMaterial3D
			if base == null:
				continue
			if not adjusted.has(base):
				var material := base.duplicate() as StandardMaterial3D
				var pigment: Color = base.albedo_color
				material.metallic = minf(material.metallic, 0.36)
				material.roughness = maxf(material.roughness, 0.48)
				material.albedo_color = pigment.lightened(0.19 if kind == &"field_hades" else 0.10)
				if not material.emission_enabled:
					material.emission_enabled = true
					material.emission = material.albedo_color
					material.emission_energy_multiplier = 0.19 if kind == &"field_hades" else 0.10
				adjusted[base] = material
			part.set_surface_override_material(surface, adjusted[base])


func _pose_field_enemy(row: Dictionary, data: Dictionary, delta: float) -> void:
	var body := row["body"] as Node3D
	var state := StringName(data.get("state", &"idle"))
	if not row.has("motion_profile"):
		row["motion_profile"] = RookieCatalog.definition(StringName(data["monster_type"]))
	var profile: Dictionary = row["motion_profile"]
	var timer := float(data.get("state_timer", 0.0))
	var warning := state in [&"warning", &"aim"]
	var striking := state in [&"active", &"fire"]
	if row.get("visible_state") == &"aim" and state == &"cooldown":
		row["release_until"] = clock + 0.12
	striking = striking or clock < float(row.get("release_until", 0.0))
	var warning_time := float(profile.get("aim_seconds" if state == &"aim" else "warning_seconds", 0.60))
	var preparation := smoothstep(0.0, 1.0, 1.0 - timer / maxf(0.01, warning_time)) if warning else 0.0
	var response := 1.0 - exp(-delta * (34.0 if striking else 14.0))
	var intent := lerpf(float(row.get("action_weight", 0.0)), 1.0 if striking else preparation * 0.54, response)
	row["action_weight"] = intent
	var travel := Vector2(data.get("simulation_pos", Vector2.ZERO)).distance_to(Vector2(data.get("previous_pos", Vector2.ZERO))) > 0.00018
	var gait := float(row.get("gait", 0.0)) + delta * (11.0 if travel else 4.0)
	row["gait"] = gait
	if row.get("type") in [&"slime", &"slimeling"]:
		var squash := 1.0 + (0.18 * intent if striking else -0.23 * preparation)
		if travel and not warning and not striking:
			squash += sin(gait) * 0.11
		var silhouette := lerpf(body.scale.y, squash, response)
		var spread := 1.0 / sqrt(maxf(0.55, silhouette))
		body.scale = Vector3(spread, silhouette, spread)
		var lean := lerpf(float(row.get("gel_lean", 0.0)), 0.18 * intent if striking else -0.12 * preparation, response)
		row["gel_lean"] = lean
		body.rotation.x += lean
	if row.has("wings"):
		var phase := fposmod(float(row.get("wing_phase", 0.0)) + delta * lerpf(13.0, 23.0, intent), 2.0 * TAU)
		row["wing_phase"] = phase
		var wing_angle := sin(phase) * lerpf(0.69, 0.25, preparation) + 0.32 * intent
		(row["wings"][0] as Node3D).rotation.z = wing_angle
		(row["wings"][1] as Node3D).rotation.z = -wing_angle
		body.rotation.x += -0.21 * preparation + 0.34 * intent
		body.position.y = lerpf(body.position.y, sin(phase * 0.5) * 0.052 + 0.066 * preparation - 0.09 * intent, response)
	if row.has("rotor"):
		var rotor := row["rotor"] as Node3D
		rotor.rotation.y = fposmod(rotor.rotation.y + delta * lerpf(5.0, 19.0, intent), TAU)
		body.rotation.x += -0.24 * intent + (0.16 * sin(gait) if travel else 0.0)
		body.position.y = lerpf(body.position.y, 0.08 * preparation - 0.055 * intent, response)
		body.position.z = lerpf(body.position.z, 0.105 * preparation - 0.18 * intent, response)
	if row.has("winch"):
		var winch := row["winch"] as Node3D
		winch.rotation.x = fposmod(winch.rotation.x + delta * lerpf(1.1, 23.0, intent), TAU)
	if row.has("energy_parts"):
		var color: Color = row["charge_color"]
		var accent := color.lerp(Color("#f9e6cb"), intent * 0.37)
		var energy := lerpf(0.60, 1.0, maxf(preparation * 0.60, intent))
		if row.has("gel_mask"):
			accent = Color("#fff9b4").lerp(Color("#ff8250"), maxf(preparation, intent))
			energy = 1.0
		for light: MeshInstance3D in row["energy_parts"]:
			var material := light.material_override as StandardMaterial3D
			material.albedo_color = Color(accent.r * energy, accent.g * energy, accent.b * energy)
	if row.has("boss_fists"):
		var arm_target := lerpf(0.12, 1.02, preparation) if warning else (-0.69 if striking else 0.12)
		var lean := lerpf(float(row.get("iron_lean", 0.0)), -0.21 * preparation + 0.32 * intent, response)
		row["iron_lean"] = lean
		body.rotation.x += lean
		for fist: Node3D in row["boss_fists"]:
			fist.rotation.x = lerpf(fist.rotation.x, arm_target, response)


func _pose_rank_actor(row: Dictionary, kind: StringName, data: Dictionary, delta: float) -> void:
	var anim := row["rank_animation"] as AnimationPlayer
	var profile: Dictionary = RankArt.PROFILES[kind]
	var contact := (float(profile["contact_frame"]) - 1.0) / 24.0
	var burst_end := minf(contact + 0.18, anim.get_animation(&"attack").length)
	var timer := float(data.get("state_timer", 0.0))
	var state := StringName(data.get("state", &""))
	var previous := float(row.get("attack_pose_time", 0.0))
	var at := 0.0
	var bank := 0.0
	var tilt := 0.0
	match state:
		&"warning":
			var charge := clampf(1.0 - timer / float(profile["warning_seconds"]), 0.0, 1.0)
			if kind in [&"field_hades", &"field_pike"]:
				charge = lerpf(charge, smoothstep(0.0, 1.0, charge), 0.55)
				tilt = -0.15 * charge
			if kind == &"field_hades":
				bank = -0.16 * charge
			at = contact * charge
		&"active":
			var swing := clampf(1.0 - timer / float(profile["active_seconds"]), 0.0, 1.0)
			if kind in [&"field_hades", &"field_pike"]:
				swing = 1.0 - pow(1.0 - swing, 1.55)
				tilt = lerpf(-0.15, 0.28, swing)
			if kind == &"field_hades":
				bank = lerpf(-0.16, 0.22, swing)
				burst_end = minf(contact + 0.28, anim.get_animation(&"attack").length)
			at = lerpf(contact, burst_end, swing)
		&"cooldown":
			if row.get("pose_state") != &"cooldown":
				row["recovery_origin"] = previous
			var recovery := clampf(1.0 - timer / float(profile["cooldown_seconds"]), 0.0, 1.0)
			at = lerpf(float(row["recovery_origin"]), anim.get_animation(&"attack").length, smoothstep(0.0, 1.0, recovery))
		&"hurt":
			at = move_toward(previous, 0.0, delta * 3.8)
	row["attack_pose_time"] = at
	row["pose_state"] = state
	anim.seek(at, true)
	var body := row["body"] as Node3D
	var bob := absf(sin(clock * 12.0)) * 0.048 if state == &"move" else 0.0
	body.position.y = lerpf(body.position.y, bob, 1.0 - exp(-delta * 28.0))
	if kind in [&"field_hades", &"field_pike"]:
		var settle := 1.0 - exp(-delta * 23.0)
		var lean := lerpf(float(row.get("rank_lean", 0.0)), tilt, settle)
		row["rank_lean"] = lean
		body.rotation.x += lean
		body.rotation.z = lerpf(body.rotation.z, bank, settle)


func resume_after(snapshot: Dictionary) -> void:
	_resume_floor.clear()
	var current := str(snapshot.get("encounter_id", ""))
	if current.is_empty():
		return
	for event: Dictionary in snapshot.get("recent_events", []):
		if event.get("encounter_id", "") == current:
			_resume_floor = {"encounter": current, "index": int(event.get("event_index", -1))}


func _take_visual_events(events: Array) -> Array[Dictionary]:
	var fresh: Array[Dictionary] = []
	for item: Dictionary in events:
		if encounter_id.is_empty() or item.get("encounter_id", "") != encounter_id:
			continue
		var index := int(item.get("event_index", -1))
		if index <= last_event:
			continue
		last_event = index
		fresh.append(item)
	return fresh


func _prime_firearm_pose(event: Dictionary) -> void:
	var weapon := StringName(event.get("weapon", &"axe"))
	if weapon != Weapons.AXE and actor.muzzle != null:
		actor.kick_firearm(weapon)


func _events(events: Array, hazards: Array) -> void:
	for item: Dictionary in events:
		match item.get("event_type", &""):
			&"player_attack_resolved":
				_player_hit(item)
			&"hazard_activated":
				_hostile_impact(item, hazards)
			&"projectile_hit", &"projectile_blocked":
				var id := String(item.get("projectile_id", ""))
				var owner: Dictionary = enemies.get(String(item.get("owner_id", "")), {})
				if bolts.has(id) or owner.get("type") == &"bat":
					hostile_fx.bolt_contact(_world(Vector2(item["position"]), 0.60),
						_direction(Vector2(item.get("direction", Vector2.RIGHT))), owner.get("charge_color", Palette.BAT))
			&"ranged_fired":
				var owner: Dictionary = enemies.get(String(item.get("enemy_id", "")), {})
				if owner.get("type") == &"bat":
					var source := owner["node"] as Node3D
					hostile_fx.spread_flash(source.position + Vector3.UP * 0.28, source.basis.z,
						owner.get("charge_color", Palette.BAT), int(item.get("projectile_count", 3)))
			&"player_damaged":
				fx.impact(actor.position + Vector3.UP * 0.71, -actor_heading,
					Color("#e0785b" if int(item.get("actual_hp_loss", 0)) > 0 else "#91d9ff"))


func _hostile_impact(event: Dictionary, hazards: Array) -> void:
	var owner: Dictionary = enemies.get(String(event.get("owner_id", "")), {})
	var kind := StringName(owner.get("type", &""))
	for hazard: Dictionary in hazards:
		if hazard.get("hazard_id") != event.get("hazard_id"):
			continue
		var origin := Vector2(hazard.get("origin", last_local))
		var axis := Vector2(hazard.get("direction", Vector2.RIGHT))
		var heading := _direction(axis)
		var ground := _world(origin, FLOOR)
		var end := Vector2(hazard.get("endpoint", origin + axis * float(hazard.get("radius", 0.1))))
		if RankArt.PROFILES.has(kind):
			match kind:
				&"field_pike":
					hostile_fx.floor_burst(_world(origin.lerp(end, 0.87), FLOOR), heading, Color("#fbc16b"))
				&"field_rush":
					hostile_fx.release(&"charge", ground, _world(end, FLOOR), heading, 0.0, PackedVector3Array())
				&"field_slam":
					hostile_fx.release(&"ground_slam", ground, ground, heading, float(hazard.get("radius", 0.20)) * SPAN, PackedVector3Array(), PI)
				&"field_hades":
					hostile_fx.floor_burst(_world(origin.lerp(end, 0.68), FLOOR), heading, Color("#ffb56a"))
			return
		if kind == &"ironback":
			var fists := PackedVector3Array()
			for tip: Node3D in owner.get("fist_tips", []):
				fists.append(tip.global_position)
			hostile_fx.release(&"ground_slam", ground, ground, heading, float(hazard.get("radius", 0.21)) * SPAN, fists, float(hazard.get("half_angle", PI / 3.0)))
			return
		match StringName(hazard.get("behavior_id", &"")):
			&"magnetic_pull":
				hostile_fx.floor_burst(ground, heading, Palette.MAGNET, true)
			&"marked_jump":
				hostile_fx.floor_burst(ground, heading, Palette.GEL)
			&"delayed_archive", &"pressure_pulse", &"hit_counter":
				hostile_fx.floor_burst(ground, heading, Palette.cue(StringName(hazard["behavior_id"])))
			&"conveyor", &"live_cable":
				hostile_fx.floor_burst(ground, heading, Palette.cue(StringName(hazard["behavior_id"])))
		return


func _player_hit(event: Dictionary) -> void:
	var weapon := StringName(event.get("weapon", &"axe"))
	var skill := StringName(event.get("skill_id", &""))
	var heading := _direction(Vector2(event.get("facing", Vector2.RIGHT)))
	if weapon != &"axe" and actor.muzzle != null:
		var ends := PackedVector3Array()
		var blocked: Array = event.get("shot_obstacle_endpoints", [])
		var muzzle := actor.muzzle.global_position
		for endpoint: Vector2 in event.get("shot_endpoints", PackedVector2Array()):
			var at := _world(endpoint, muzzle.y - (0.14 if endpoint in blocked else 0.0))
			ends.append(at)
			if endpoint in blocked:
				fx.obstruction_hit(at, -heading)
		fx.shot(muzzle, actor.shell_port.global_position, ends, heading, Weapons.shotgun_grip(weapon), skill)
		muzzle_flashes += 1
	for id: String in event.get("hit_enemy_ids", []):
		if not enemies.has(id):
			continue
		var row: Dictionary = enemies[id]
		var target := row["node"] as Node3D
		var kind := StringName(row["type"])
		var shell := kind in [&"drone", &"ironback", &"reel", &"pylon", &"magnet"]
		var gel := kind in [&"slime", &"slimeling"]
		var height := (0.71 if kind == &"ironback" else 0.38) * target.scale.y
		var contact := (target.position + Vector3.UP * height).move_toward(actor.position + Vector3.UP * 0.71, 0.32)
		var tint := Color("#e6a665") if weapon == &"axe" else Color("#9bd7e9")
		if skill == &"piercing_shot":
			tint = Color("#aafff4")
		elif skill == &"sweeping_volley":
			tint = Color("#ffaf60")
		fx.impact(contact, heading, tint, &"armor" if shell else (&"gel" if gel else &"body"))
		armor_impacts += int(shell)
		soft_impacts += int(gel)


func _sync_projectiles(snapshot: Dictionary) -> void:
	var live_bolts := {}
	for shot: Dictionary in snapshot.get("projectiles", []):
		var shooter: Dictionary = enemies.get(String(shot.get("owner_id", "")), {})
		if shooter.get("type") != &"bat":
			continue
		var id := String(shot["projectile_id"])
		live_bolts[id] = true
		if not bolts.has(id):
			var texture := AttackTextures.FROST if shooter.get("behavior") == &"conveyor" else AttackTextures.VIOLET
			var created := AttackTextures.make_sprite(self, texture)
			if shooter.get("behavior") == &"conveyor":
				created.self_modulate = Color(0.91, 0.94, 0.73)
			created.set_meta("born", clock)
			bolts[id] = created
		var bolt := bolts[id] as Sprite2D
		var point := _world(Vector2(shot["pos"]), 0.62)
		var direction := _direction(Vector2(shot.get("velocity", Vector2.RIGHT)))
		var age := clock - float(bolt.get_meta("born"))
		var speed := Vector2(shot.get("velocity", Vector2.ZERO)).length()
		var span := lerpf(0.55, 1.45, clampf(speed / 1.1, 0.0, 1.0)) * lerpf(0.45, 1.0, smoothstep(0.0, 0.12, age))
		var tail := picture_position(point - direction * span)
		AttackTextures.stretch(bolt, tail, picture_position(point), lerpf(11.0, 19.0, minf(1.0, speed)))
		bolt.self_modulate.a = lerpf(0.70, 1.0, smoothstep(0.0, 0.08, age))
	_retire_missing(bolts, live_bolts)
	var live_beams := {}
	for laser: Dictionary in snapshot.get("lasers", []):
		var id := String(laser.get("owner_id", ""))
		var owner: Dictionary = enemies.get(id, {})
		if owner.get("type") != &"drone":
			continue
		var source := owner["node"] as Node3D
		var at := source.position + Vector3.UP * 0.28
		var to := _world(Vector2(laser["endpoint"]), at.y)
		var direction := at.direction_to(to)
		if at.distance_to(to) < 0.04:
			continue
		source.rotation.y = atan2(direction.x, direction.z)
		var muzzle := (owner["lens"] as Node3D).global_position
		to.y = muzzle.y
		direction = muzzle.direction_to(to)
		live_beams[id] = true
		var first := not beams.has(id)
		if first:
			var root := Node2D.new()
			add_child(root)
			AttackTextures.make_sprite(root, AttackTextures.FROST)
			var core := Line2D.new()
			core.antialiased = true
			core.begin_cap_mode = Line2D.LINE_CAP_ROUND
			core.end_cap_mode = Line2D.LINE_CAP_ROUND
			core.default_color = Palette.SCOUT.lerp(Color("#cdf2e2"), 0.70)
			root.add_child(core)
			for index in 3:
				AttackTextures.make_sprite(root, AttackTextures.FROST)
			root.set_meta("born", clock)
			beams[id] = root
		var beam := beams[id] as Node2D
		var onset := smoothstep(0.0, 0.098, clock - float(beam.get_meta("born", clock)))
		var fade := smoothstep(0.0, 0.16, float(laser["remaining"]))
		var start := picture_position(muzzle)
		var finish := picture_position(to)
		var bolt := beam.get_child(0) as Sprite2D
		var core := beam.get_child(1) as Line2D
		core.points = PackedVector2Array([start, finish])
		core.width = lerpf(0.9, 2.6, onset * fade)
		core.modulate.a = (0.61 + 0.26 * onset) * fade
		AttackTextures.stretch(bolt, start, finish, lerpf(6.0, 17.5, onset * fade))
		bolt.self_modulate = Color(0.80, 0.92, 0.83, lerpf(0.14, 0.46, onset) * fade)
		var beam_length := maxf(start.distance_to(finish), 1.0)
		var travel := (clock - float(beam.get_meta("born"))) * clampf(290.0 / beam_length, 1.2, 3.5)
		for index in 3:
			var surge := beam.get_child(index + 2) as Sprite2D
			var pulse := fposmod(travel - float(index) / 3.0, 1.0)
			var extent := minf(0.34, (19.0 + 13.0 * index) / beam_length)
			AttackTextures.stretch(surge, start.lerp(finish, maxf(0.0, pulse - extent)), start.lerp(finish, pulse), lerpf(7.0, 21.0, onset))
			var envelope := smoothstep(0.03, 0.15, pulse) * (1.0 - smoothstep(0.89, 1.0, pulse))
			var tint := Color("#7bc6b0").lerp(Color("#edffdb"), pulse)
			tint.a = envelope * fade * lerpf(0.42, 0.94, onset)
			surge.self_modulate = tint
		if first or (bool(laser.get("occluded", false)) and clock >= float(beam.get_meta("next_contact", 0.0))):
			hostile_fx.beam_contact(to - direction * 0.04, direction, first)
			beam.set_meta("next_contact", clock + 0.11)
	_retire_missing(beams, live_beams)


func _retire_missing(views: Dictionary, visible_ids: Dictionary) -> void:
	for id in views.keys():
		if not visible_ids.has(id):
			(views[id] as Node).queue_free()
			views.erase(id)


func _direction(value: Vector2) -> Vector3:
	return Vector3(value.x, 0, value.y / sin(ELEVATION)).normalized()


func _world(value: Vector2, height: float) -> Vector3:
	return Vector3((value.x - 0.5) * SPAN, height, (value.y - 0.5) * SPAN / sin(ELEVATION))
