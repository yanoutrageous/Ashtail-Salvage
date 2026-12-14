extends Node2D
class_name G41RoomRuntimeView
const RecoveryGuideLight := preload("res://scripts/ui/tutorial/first_recovery_guide_light.gd")
const RookieCatalog := preload("res://scripts/gameplay/combat/g41_monster_catalog.gd")
const RANK_WARNING_TEXTURE := preload("res://assets/voxel/hostile_v10/warning.png")
const RANK_CRACK_TEXTURE := preload("res://assets/voxel/hostile_v10/cracked_rock.png")
const AttackTextures := preload("res://scripts/presentation/voxel_a1/voxel_attack_textures.gd")
const EnemyPalette := preload("res://scripts/presentation/voxel_a1/voxel_enemy_palette.gd")
const HADES_WAKE_SECONDS := 0.22



signal context_action_requested(action: StringName, payload: Dictionary)
signal room_entry_feedback_requested(feedback: Dictionary)

const GroundLootEntityScript := preload("res://scripts/gameplay/loot/g41_ground_loot_entity.gd")
const ChestInteractableScript := preload("res://scripts/gameplay/interactables/g41_chest_interactable.gd")
const ActorViewScript := preload("res://scripts/gameplay/runtime/g41_runtime_actor_view.gd")
const WorldContextPopupScript := preload("res://scripts/gameplay/interaction/g41_world_context_popup.gd")
const WorldObjectProjectionScript := preload("res://scripts/gameplay/runtime/g41_world_object_projection.gd")
const PresentationDescriptor := preload("res://scripts/gameplay/runtime/g41_world_object_presentation_descriptor.gd")
const InteractableScript := preload("res://scripts/gameplay/interaction/g41_interactable.gd")
const Art24MotionSettingsScript := preload("res://scripts/presentation/art24/art24_motion_settings.gd")
const Art10UISkinKitScript := preload("res://scripts/presentation/art10_ui_skin_kit.gd")
const Art24InRunAssetContractScript := preload("res://scripts/presentation/art24/art24_in_run_asset_contract.gd")
const CombatSimulationScript := preload("res://scripts/gameplay/combat/g41_combat_simulation.gd")
const Z1Events := preload("res://scripts/core/content/z1_event_catalog.gd")
const TextureCache := preload("res://scripts/presentation/runtime_texture_cache.gd")
const EventRoomDeviceView := preload("res://scripts/presentation/z1/z1_event_room_device_view.gd")
const VoxelRoomBreakables := preload("res://scripts/gameplay/rooms/voxel_room_breakables.gd")
const EventRoomCatalog := preload("res://scripts/presentation/z1/z1_event_room_catalog.gd")
const EVENT_BADGE_TEXTURES := {
	&"trader": preload("res://assets/ui/art25/content/long_term/event/trader.png"),
	&"dice": preload("res://assets/ui/art25/content/long_term/event/dice.png"),
	&"altar": preload("res://assets/ui/art25/content/long_term/event/altar.png"),
	&"trap": preload("res://assets/ui/art25/content/long_term/event/trap.png"),
}
const MINE_TRAP_TEXTURE := preload("res://assets/props/mine_trap.png")
const MINE_BURST_TEXTURES := [
	preload("res://assets/art24/fx/mine_burst_0.png"),
	preload("res://assets/art24/fx/mine_burst_1.png"),
	preload("res://assets/art24/fx/mine_burst_2.png"),
	preload("res://assets/art24/fx/mine_burst_3.png"),
	preload("res://assets/art24/fx/mine_burst_4.png"),
	preload("res://assets/art24/fx/mine_burst_5.png"),
]
const BEACON_PULSE_TEXTURES := [
	preload("res://assets/art24/fx/beacon_pulse_0.png"),
	preload("res://assets/art24/fx/beacon_pulse_1.png"),
	preload("res://assets/art24/fx/beacon_pulse_2.png"),
	preload("res://assets/art24/fx/beacon_pulse_3.png"),
	preload("res://assets/art24/fx/beacon_pulse_4.png"),
	preload("res://assets/art24/fx/beacon_pulse_5.png"),
	preload("res://assets/art24/fx/beacon_pulse_6.png"),
	preload("res://assets/art24/fx/beacon_pulse_7.png"),
]
const COMBAT_SLASH_TEXTURES := [
	preload("res://assets/art24/fx/combat_slash_0.png"),
	preload("res://assets/art24/fx/combat_slash_1.png"),
	preload("res://assets/art24/fx/combat_slash_2.png"),
	preload("res://assets/art24/fx/combat_slash_3.png"),
	preload("res://assets/art24/fx/combat_slash_4.png"),
	preload("res://assets/art24/fx/combat_slash_5.png"),
]
const COMBAT_LOCK_TEXTURE := preload("res://assets/art24/ui/ue/stat_locked.png")
const MINE_FEEDBACK_DURATION := 0.27
const MINE_BURST_FRAME_DURATION := 0.045
const MINE_RESOLVED_MODULATE := Color(0.30, 0.42, 0.44, 0.48)
const MINE_RESOLVED_FOCUSED_MODULATE := Color(0.42, 0.56, 0.56, 0.62)
const EXIT_PULSE_FRAME_DURATION := 0.085
const FOCUS_EXIT_MARGIN := 0.025
const FOCUS_SWITCH_MARGIN := 0.025
const FOCUS_MIN_RESIDENCE_SECONDS := 0.12
const FOCUS_LOST_GRACE_SECONDS := 0.10
const EXIT_PULSE_FRAME_COUNT := 8
const MINE_BURST_FRAME_COUNT := 6
const DOOR_FOREGROUND_Z := 700
const ATTACK_FX_Z := 20
const COMBAT_LOCK_ICON_SIZE := 36.0
const SIDE_DOOR_PROMPT_LIFT_LOCAL := 0.20
const SOUTH_DOOR_PROMPT_LIFT_LOCAL := 0.13
# The generated slash frames are centered on the ellipse at (131, 95).
# Sprite2D is centered on the texture, so the authored origin must be mapped
# back onto the authoritative attack origin instead of subtracting it twice.
const SLASH_SOURCE_ORIGIN := Vector2(131.0, 95.0)
const SLASH_SOURCE_RADIUS := 113.0
const RoomView = preload("res://scripts/presentation/B/B_event_room_view.gd")
const RETAINED_ROOMS := 3
const LANDING_KEY := "Landing/Normal"
var surroundings: Node2D
var retained_room_views: Dictionary = {}
var _room_face_worker: Thread
var _worker_room_key := ""
var _room_face_cache: Dictionary = {}
var _landing_faces: Dictionary = {}
var _box_arrays: Array = []
var _staged_room_view: Node2D
var _staged_room_cell := Vector2i(-1, -1)
var _staged_room_key := ""
var doorway_light: Tween
var fading_neighbor: Sprite2D
var b_room_view: Node2D
var combat_art: Node2D
var room_key: String = ""
var projection_room_key: String = ""
var room_type: StringName = &"Unknown"
var chest
var ground_loot_entities: Dictionary = {}
var departing_ground_loot_entities: Dictionary = {}
var enemy_views: Dictionary = {}
var projectile_views: Dictionary = {}
var special_entities: Dictionary = {}
var focused_interaction_id: String = ""
var focus_residence_elapsed := 0.0
var focus_lost_elapsed := 0.0
var combat_snapshot: Dictionary = {}
var hades_wake: Dictionary = {}
var hades_wake_elapsed := 0.0
const OrderView := preload("res://scripts/ui/run_surface/run_surface_model.gd")
var _supply_order: Dictionary = {}
var latest_room_snapshot: Dictionary = {}
var world_projection: Dictionary = {}
var door_projections: Array[Dictionary] = []
var door_visuals: Dictionary = {}
var drill_direction_colors: Dictionary = {}
var drill_guide_elapsed := 0.0
var drill_stage: StringName = &""
var drill_light: Node2D
var drill_refresh_left := 0.0
var drill_light_phase := 0.0
var foreground_occluders: Dictionary = {}
var logical_obstacles: Array[Rect2] = []
var obstacle_descriptors: Array[Dictionary] = []
var context_popup: G41WorldContextPopup
var last_door_locked: bool = false
var last_combat_geometry_visible := false
var door_projection_revision: int = 0
var context_ui_suppressed: bool = false
var last_player_local_pos := Vector2(0.5, 0.5)
var last_room_entry_result: Dictionary = {}
var last_room_entry_signature := ""
var mine_feedback_remaining := 0.0
var mine_feedback_elapsed := 0.0
var mine_feedback_frame := -1
var exit_pulse_elapsed := 0.0
var exit_pulse_frame := -1
var nearby_available_door := Vector2i.ZERO
var nearby_door_direction := Vector2i.ZERO
var nearby_door_state: StringName = &""


func _ready() -> void:
	_ensure_layers()


func _exit_tree() -> void:
	if _room_face_worker != null:
		_room_face_worker.wait_to_finish()


func warm_landing() -> void:
	# The turntable is always the same room. Prepare CPU arrays in the hall,
	# but leave the drill/formal furnishings and all live state to configure().
	if _room_face_worker == null and _landing_faces.is_empty():
		_prepare_faces(_voxel_room_entry([], {"current_room": &"Normal", "search_state_data": {"reason": "spawn"}}))


var _prefetch_origin := Vector2i(-1, -1)
var _prefetch_cursor := 0
const PREFETCH_SIDES := [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]


func prefetch_neighbor_faces(context: RunContext) -> void:
	# Only prepare CPU geometry, never enter rooms or allocate offscreen targets here.
	if b_room_view == null or context.truth_map == null:
		return
	_collect_room_faces()
	var origin := context.get_current_pos()
	if origin != _prefetch_origin:
		_prefetch_origin = origin
		_prefetch_cursor = 0
	if _room_face_worker != null or _prefetch_cursor >= PREFETCH_SIDES.size() or _room_face_cache.size() >= RETAINED_ROOMS:
		return
	var side: Vector2i = PREFETCH_SIDES[_prefetch_cursor]
	_prefetch_cursor += 1
	warm_neighbor_geometry(context, side, Vector2(0.5, 0.5))


func warm_neighbor_geometry(context: RunContext, direction: Vector2i, player_position: Vector2) -> void:
	if b_room_view == null or context.truth_map == null:
		return
	_collect_room_faces()
	if _room_face_worker != null:
		return
	var target := context.get_current_pos() + direction
	if retained_room_views.has(target) or not context.is_inside(target):
		return
	var kind := context.truth_map.get_room_type(target)
	# Event rooms use authored scenes and their own state-dependent layout.
	if kind not in [&"Normal", &"Spawn", &"Chest", &"Monster", &"Boss", &"Combat"]:
		return
	var arrival := target == context.truth_map.spawn_pos
	var geometry_key := _room_art_key(kind, &"", target, arrival)
	if geometry_key == _staged_room_key:
		return
	var warmed := _room_face_cache.has(geometry_key) or (geometry_key == LANDING_KEY and not _landing_faces.is_empty())
	if warmed and (player_position - Vector2(0.5, 0.5)).dot(Vector2(direction)) < 0.16:
		return
	var snapshot := {"position": target, "current_room": kind, "mode": context.mode}
	if arrival:
		snapshot["search_state_data"] = {"reason": "spawn"}
	var projection := WorldObjectProjectionScript.build(snapshot)
	var room := _voxel_room_entry(_dictionary_array(projection.world_objects), snapshot)
	if warmed:
		var locked := kind == &"Monster" and not context.truth_map.is_cleared(target)
		_stage_neighbor_view(target, room, context.mode, locked)
		return
	_prepare_faces(room)


func _prepare_faces(room: Dictionary) -> void:
	if _box_arrays.is_empty():
		_box_arrays = BoxMesh.new().get_mesh_arrays()
	var worker := Thread.new()
	if worker.start(RoomView.prepare_generated_faces.bind(room, _box_arrays), Thread.PRIORITY_LOW) == OK:
		_room_face_worker = worker
		_worker_room_key = room.geometry_key


func _stage_neighbor_view(target: Vector2i, room: Dictionary, mode: StringName, anticipate_combat: bool) -> void:
	_clear_staged_room()
	room["polished"] = true
	if mode != &"tutorial":
		room["breakables"] = VoxelRoomBreakables.for_room(room.room_type, &"")
	_staged_room_key = room.geometry_key
	_staged_room_cell = target
	_staged_room_view = RoomView.new()
	add_child(_staged_room_view)
	_staged_room_view.set("prepared_room_faces", _take_faces(_staged_room_key))
	_staged_room_view.call("configure", room)
	_staged_room_view.stage_offscreen(anticipate_combat)


func pending_first_room_draw(cell: Vector2i) -> bool:
	return _staged_room_cell == cell and is_instance_valid(_staged_room_view) and _staged_room_view.has_staged_draw()


func _clear_staged_room() -> void:
	if is_instance_valid(_staged_room_view):
		_staged_room_view.queue_free()
	_staged_room_view = null
	_staged_room_cell = Vector2i(-1, -1)
	_staged_room_key = ""


func _collect_room_faces() -> void:
	if _room_face_worker == null or _room_face_worker.is_alive():
		return
	var faces: Dictionary = _room_face_worker.wait_to_finish()
	_room_face_worker = null
	if _worker_room_key == LANDING_KEY:
		_landing_faces = faces
		return
	if _room_face_cache.size() >= RETAINED_ROOMS:
		_room_face_cache.erase(_room_face_cache.keys().front())
	_room_face_cache[_worker_room_key] = faces


func _take_faces(key: String) -> Dictionary:
	if key == LANDING_KEY:
		# The room view clears its copy after mounting. Vertex arrays are immutable.
		return _landing_faces.duplicate()
	var faces: Dictionary = _room_face_cache.get(key, {})
	_room_face_cache.erase(key)
	return faces


func configure_room(snapshot: Dictionary, next_combat_snapshot: Variant = null) -> void:
	var departing := Vector2i.ZERO
	var incoming_light := Color.WHITE
	if surroundings != null and not latest_room_snapshot.is_empty():
		if snapshot.get("run_id") != latest_room_snapshot.get("run_id"):
			_clear_retained_rooms()
		elif snapshot.get("position") != latest_room_snapshot.get("position"):
			departing = Vector2i(latest_room_snapshot.position) - Vector2i(snapshot.position)
			var incoming := surroundings.neighbors.get(-departing) as Sprite2D
			if incoming != null and incoming.visible:
				incoming_light = incoming.self_modulate * incoming.modulate
			if combat_art != null:
				surroundings.remember(latest_room_snapshot.position, b_room_view)
		if departing != Vector2i.ZERO or snapshot.get("run_id") != latest_room_snapshot.get("run_id"):
			if doorway_light != null: doorway_light.kill()
			if is_instance_valid(fading_neighbor): fading_neighbor.modulate = Color.WHITE
			if is_instance_valid(b_room_view): b_room_view.modulate = Color.WHITE
	if combat_art != null and departing != Vector2i.ZERO:
		_switch_room_view(Vector2i(latest_room_snapshot.position), Vector2i(snapshot.position))
	# Retain an independent top-level map; room projection only reads nested
	# snapshot values and makes its own copies for mutable projections.
	latest_room_snapshot = snapshot.duplicate()
	_supply_order = OrderView.supply_order(snapshot)
	var pos: Vector2i = snapshot.get("position", Vector2i.ZERO)
	if not last_room_entry_result.is_empty() and Vector2i(last_room_entry_result.get("position", pos)) != pos:
		last_room_entry_result.clear()
		last_room_entry_signature = ""
	room_key = "%d,%d" % [pos.x, pos.y]
	room_type = StringName(snapshot.get("current_room", &"Unknown"))
	if room_type != &"Mine":
		mine_feedback_remaining = 0.0
		var mine_burst := get_node_or_null("SpecialRoomFx/MineBurst") as Sprite2D
		if mine_burst != null:
			mine_burst.visible = false
	if room_type != &"Exit":
		exit_pulse_elapsed = 0.0
		exit_pulse_frame = -1
	var guide: Dictionary = {}
	var start: Dictionary = snapshot.get("run_start_config", {})
	var next_stage: StringName = &""
	if bool(snapshot.get("run_active", false)) and start.get("run_origin", &"") == TutorialMapCatalog.FIRST_RECOVERY_ORIGIN:
		next_stage = StringName(TutorialService.first_recovery_guide(snapshot).get("id", &""))
		match next_stage:
			&"drill_walk", &"drill_return":
				guide[Vector2i.RIGHT] = RecoveryGuideLight.JADE
			&"drill_route":
				guide[Vector2i.RIGHT] = RecoveryGuideLight.GOLD
				guide[Vector2i.DOWN] = Color("#ff906e")
			&"drill_carry":
				var direction := Vector2i.DOWN if pos == Vector2i(2, 0) else Vector2i.RIGHT
				guide[direction] = RecoveryGuideLight.JADE
			&"drill_recover_loot":
				guide[Vector2i.UP] = RecoveryGuideLight.GOLD
				guide[Vector2i.LEFT] = Color("#efa26b")
	if guide != drill_direction_colors or next_stage != drill_stage:
		drill_direction_colors = guide
		drill_stage = next_stage
		drill_guide_elapsed = 0.0
		drill_refresh_left = 0.0
		drill_light_phase = 0.0
		if drill_light != null:
			drill_light.hide()
	_ensure_layers()
	if next_combat_snapshot is Dictionary:
		combat_snapshot = next_combat_snapshot
		last_door_locked = bool(combat_snapshot.get("door_locked", false))
	_rebuild_world_projection()
	if next_combat_snapshot is Dictionary:
		apply_combat_snapshot(next_combat_snapshot)
	if absi(departing.x) + absi(departing.y) == 1 and b_room_view != null and b_room_view.visible and not Art24MotionSettingsScript.reduce_motion_enabled():
		fading_neighbor = surroundings.neighbors.get(departing) as Sprite2D
		b_room_view.modulate = incoming_light
		doorway_light = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		doorway_light.tween_property(b_room_view, "modulate", Color.WHITE, 0.46)
		if fading_neighbor != null and fading_neighbor.visible:
			var tint := fading_neighbor.self_modulate
			fading_neighbor.modulate = Color(1.0 / tint.r, 1.0 / tint.g, 1.0 / tint.b)
			doorway_light.tween_property(fading_neighbor, "modulate", Color.WHITE, 0.46)
	_update_available_door_cue(last_player_local_pos)
	_update_visual_depths(last_player_local_pos)
	if room_type == &"Mine" and not last_room_entry_result.is_empty():
		_present_room_entry_result(last_room_entry_result)
	_update_door_prompt()
	queue_redraw()


func advance(delta: float, player_local_pos: Vector2, next_combat_snapshot: Dictionary = {}) -> void:
	last_player_local_pos = player_local_pos
	_advance_recovery_light(delta)
	if not drill_direction_colors.is_empty() and drill_guide_elapsed < 1.15:
		drill_guide_elapsed = minf(1.15, drill_guide_elapsed + delta)
		queue_redraw()
	if b_room_view != null and b_room_view.visible:
		b_room_view.call("update_player_depth", player_local_pos)
	if chest != null:
		chest.advance(delta)
	_advance_special_visuals(delta)
	_update_focus(player_local_pos, delta)
	_advance_hades_wake(delta, next_combat_snapshot)
	apply_combat_snapshot(next_combat_snapshot)
	_update_available_door_cue(player_local_pos)
	_update_visual_depths(player_local_pos)


func _advance_recovery_light(delta: float) -> void:
	if context_ui_suppressed or drill_stage not in [&"drill_walk", &"drill_return", &"drill_route", &"chest_rule", &"drill_pickup", &"drill_carry", &"drill_recover_loot", &"exit_goal"]:
		if drill_light != null:
			drill_light.hide()
		return
	drill_light_phase = 0.0 if Art24MotionSettingsScript.reduce_motion_enabled() else fposmod(drill_light_phase + delta, 20.0)
	drill_refresh_left -= delta
	if drill_refresh_left > 0.0:
		return
	drill_refresh_left = 1.0 / 30.0
	if drill_light == null:
		drill_light = RecoveryGuideLight.new()
		drill_light.name = "FirstRecoveryGroundGuide"
		drill_light.z_index = 60
		add_child(drill_light)
	var paths: Array[Dictionary] = []
	var foot := ActorViewScript.local_to_world(last_player_local_pos)
	for door in door_projections:
		var direction := Vector2i((door.get("payload", {}) as Dictionary).get("direction", Vector2i.ZERO))
		if drill_direction_colors.has(direction) and door.get("visual_state", &"") == &"available":
			var anchor := ActorViewScript.local_to_world(Rect2(door.get("body_rect", Rect2())).get_center()) - Vector2(direction) * 31.0
			var caption := "去岔路"
			match drill_stage:
				&"drill_route": caption = "去开箱" if direction == Vector2i.RIGHT else "去战斗"
				&"drill_return": caption = "去撤离"
				&"drill_carry": caption = "撤离点"
				&"drill_recover_loot": caption = "物资房" if direction == Vector2i.UP else "战斗房"
			paths.append({
				"anchor": anchor, "foot": foot, "color": drill_direction_colors[direction],
				"door": true, "caption": caption, "below": direction == Vector2i.DOWN,
				"direction": direction, "short": drill_stage in [&"drill_carry", &"drill_recover_loot"],
			})
	var target: Node2D
	var marker_height := 26.0
	match drill_stage:
		&"chest_rule":
			target = chest
			marker_height = 61.0
		&"drill_pickup":
			var closest := INF
			for entity: Node2D in ground_loot_entities.values():
				if is_instance_valid(entity) and entity.visible:
					var distance := foot.distance_squared_to(entity.position)
					if distance < closest:
						target = entity
						closest = distance
			if target == null:
				target = chest
		&"exit_goal":
			target = _special_entity_for_kind(&"exit") as Node2D
			marker_height = 65.0
	if target is GroundLootEntityScript and target.reveal_remaining > 0.0:
		target = null
	if is_instance_valid(target):
		var anchor := to_local(target.global_position)
		var caption := ""
		if foot.distance_to(anchor) > 112.0:
			match drill_stage:
				&"chest_rule": caption = "物资箱"
				&"drill_pickup": caption = "靠近拾取"
				&"exit_goal": caption = "撤离信标"
		paths.append({
			"anchor": anchor, "foot": foot, "height": marker_height, "caption": caption,
			"color": RecoveryGuideLight.JADE if drill_stage == &"exit_goal" else RecoveryGuideLight.GOLD,
		})
	drill_light.apply_paths(paths, drill_light_phase)


func set_context_ui_suppressed(suppressed: bool) -> void:
	if context_ui_suppressed == suppressed:
		return
	context_ui_suppressed = suppressed
	if context_ui_suppressed and context_popup != null:
		context_popup.clear_context()
	for special in special_entities.values():
		_apply_special_focus_visual(special)
	if not context_ui_suppressed:
		_update_focus(last_player_local_pos)


func request_nearest_interaction(player_local_pos: Vector2, allow_visible_focus_grace: bool = false, kinds: Array = []) -> Dictionary:
	var nearest = _nearest_actionable_interactable(player_local_pos, allow_visible_focus_grace, kinds)
	if nearest == null:
		return {
			"accepted": false,
			"reason": &"no_interactable_in_range",
			"interaction_kind": &"none",
		}
	var request: Dictionary = nearest.build_interaction_request()
	if StringName(request.get("interaction_kind", &"none")) == &"chest":
		if chest == null:
			return {"accepted": false, "reason": &"chest_unavailable", "interaction_kind": &"chest"}
		return chest.build_search_intent()
	return request


func apply_room_entry_result(entry_result: Dictionary) -> void:
	if StringName(entry_result.get("room_type", &"Unknown")) != &"Mine":
		return
	last_room_entry_result = entry_result.duplicate(true)
	if room_type == &"Mine":
		_present_room_entry_result(last_room_entry_result)


func show_pickup_result(instance_id: String, ok: bool) -> void:
	var entity = ground_loot_entities.get(instance_id)
	if entity == null:
		entity = departing_ground_loot_entities.get(instance_id)
	if entity != null:
		entity.set_pickup_result(ok)


func show_context_result(result: Dictionary) -> void:
	if context_popup != null:
		context_popup.show_command_result(result)


func activate_context_primary() -> bool:
	return context_popup != null and context_popup.activate_primary()


func activate_pickup_at(player_local_pos: Vector2) -> bool:
	if context_ui_suppressed or context_popup == null:
		return false
	var kinds := [&"ground_loot"]
	if chest != null and chest.is_opened() and not world_projection.get("chest_contents", []).is_empty():
		kinds.append(&"chest")
	# Match the visible button and E's brief exit margin at the edge.
	var target = _nearest_actionable_interactable(player_local_pos, true, kinds)
	if target == null:
		return false
	focused_interaction_id = target.interaction_id
	focus_residence_elapsed = 0.0
	focus_lost_elapsed = 0.0
	_refresh_context_popup(player_local_pos, target)
	var instance_id := str(target.payload.get("instance_id", "")) if target != chest else ""
	return context_popup.activate_pickup(instance_id)


func apply_chest_search_result(result: Dictionary, snapshot: Dictionary) -> void:
	configure_room(snapshot)
	if chest == null:
		return
	var searched := bool((snapshot.get("search_state_data", {}) as Dictionary).get("searched", false))
	chest.apply_search_result(bool(result.get("ok", false)) and searched)
	_refresh_context_popup(last_player_local_pos, chest if chest.can_interact_from(last_player_local_pos) else null)


func apply_combat_snapshot(snapshot: Dictionary) -> void:
	var next_door_locked := bool(snapshot.get("door_locked", false))
	var door_state_changed := door_projections.is_empty() or next_door_locked != last_door_locked
	var next_combat_geometry_visible := _has_visible_combat_geometry(snapshot)
	var combat_geometry_changed := next_combat_geometry_visible or last_combat_geometry_visible
	combat_snapshot = snapshot
	var active_ids: Dictionary = {}
	for raw_enemy in (snapshot.get("enemies", []) as Array):
		if not (raw_enemy is Dictionary):
			continue
		var enemy := raw_enemy as Dictionary
		var enemy_id := String(enemy.get("enemy_id", ""))
		if enemy_id.is_empty():
			continue
		active_ids[enemy_id] = true
		var view = enemy_views.get(enemy_id)
		if view == null:
			view = ActorViewScript.new()
			view.name = _safe_node_name("Enemy_" + enemy_id)
			get_node("CombatVisuals/Enemies").add_child(view)
			enemy_views[enemy_id] = view
		var kind := StringName(enemy.get("monster_type", &"slime"))
		var actor_kind := StringName(RookieCatalog.BEGINNERS.get(kind, {}).get("base_type", kind))
		if view.subject != actor_kind and combat_art != null and combat_art.has_method("model_status_bounds"):
			view.voxel_bounds = combat_art.model_status_bounds(enemy)
		view.configure(actor_kind, enemy)
		_apply_actor_depth(view, Vector2(enemy.get("pos", Vector2(0.5, 0.5))))
	_remove_missing_views(enemy_views, active_ids)

	active_ids.clear()
	for raw_projectile in (snapshot.get("projectiles", []) as Array):
		if not (raw_projectile is Dictionary):
			continue
		var projectile := raw_projectile as Dictionary
		var projectile_id := String(projectile.get("projectile_id", ""))
		if projectile_id.is_empty():
			continue
		active_ids[projectile_id] = true
		var view = projectile_views.get(projectile_id)
		if view == null:
			view = ActorViewScript.new()
			view.name = _safe_node_name("Projectile_" + projectile_id)
			get_node("CombatVisuals/Projectiles").add_child(view)
			projectile_views[projectile_id] = view
		view.configure_projectile(projectile)
		_apply_actor_depth(view, Vector2(projectile.get("pos", Vector2(0.5, 0.5))))
	_remove_missing_views(projectile_views, active_ids)
	_sync_player_attack_visual(snapshot)
	if door_state_changed:
		_rebuild_door_projection()
		_update_available_door_cue(last_player_local_pos)
		_update_door_prompt()
	if door_state_changed or combat_geometry_changed:
		queue_redraw()
	last_door_locked = next_door_locked
	last_combat_geometry_visible = next_combat_geometry_visible


func build_read_only_snapshot() -> Dictionary:
	var interactables: Array[Dictionary] = []
	if chest != null:
		interactables.append(chest.build_snapshot())
	for instance_id in ground_loot_entities:
		var entity = ground_loot_entities[instance_id]
		if entity != null:
			interactables.append(entity.build_snapshot())
	for projection_id in special_entities:
		var special = special_entities[projection_id]
		if special != null:
			interactables.append(special.build_snapshot())
	return {
		"room_key": room_key,
		"room_type": room_type,
		"focused_interaction_id": focused_interaction_id,
		"departing_ground_loot_ids": departing_ground_loot_entities.keys(),
		"interactables": interactables,
		"combat": combat_snapshot.duplicate(true),
		"door_locked": bool(combat_snapshot.get("door_locked", false)),
		"world_projection": world_projection.duplicate(true),
		"doors": door_projections.duplicate(true),
		"door_projection_revision": door_projection_revision,
		"nearby_available_door": nearby_available_door,
		"nearby_door_direction": nearby_door_direction,
		"nearby_door_state": nearby_door_state,
		"logical_obstacles": logical_obstacles.duplicate(),
		"obstacle_descriptors": obstacle_descriptors.duplicate(true),
		"room_entry_result": last_room_entry_result.duplicate(true),
		"mine_feedback_active": mine_feedback_remaining > 0.0,
		"visual_contract_id": &"g41.runtime_visual.v1",
	}


func attach_context_popup(ui_parent: Control) -> void:
	if context_popup == null or ui_parent == null:
		return
	if context_popup.get_parent() == ui_parent:
		return
	context_popup.reparent(ui_parent, false)
	context_popup.z_as_relative = true
	context_popup.z_index = 80


func get_logical_obstacles() -> Array[Rect2]:
	return logical_obstacles.duplicate()


func get_obstacle_descriptors() -> Array[Dictionary]:
	return obstacle_descriptors.duplicate(true)


func get_door_projections() -> Array[Dictionary]:
	return door_projections.duplicate(true)


func breakable_props() -> Array[Dictionary]:
	if b_room_view == null or not b_room_view.visible:
		return []
	return _dictionary_array(b_room_view.get("entry").get("breakables", []))


func sync_breakable_props(hp_by_id: Dictionary, impacted_ids: Array = []) -> void:
	if b_room_view != null and b_room_view.visible:
		b_room_view.call("sync_breakable_props", hp_by_id, impacted_ids)


func clear_runtime() -> void:
	_clear_retained_rooms()
	if surroundings != null:
		surroundings.hide()
	_sync_event_room_art({})
	latest_room_snapshot.clear()
	_supply_order = {}
	combat_snapshot.clear()
	hades_wake.clear()
	hades_wake_elapsed = 0.0
	world_projection.clear()
	door_projections.clear()
	door_projection_revision = 0
	room_key = ""
	projection_room_key = ""
	room_type = &"Unknown"
	logical_obstacles.clear()
	obstacle_descriptors.clear()
	focused_interaction_id = ""
	focus_residence_elapsed = 0.0
	focus_lost_elapsed = 0.0
	last_door_locked = false
	last_combat_geometry_visible = false
	nearby_available_door = Vector2i.ZERO
	nearby_door_direction = Vector2i.ZERO
	nearby_door_state = &""
	last_room_entry_result.clear()
	last_room_entry_signature = ""
	mine_feedback_remaining = 0.0
	mine_feedback_elapsed = 0.0
	mine_feedback_frame = -1
	exit_pulse_elapsed = 0.0
	exit_pulse_frame = -1
	if chest != null:
		chest.queue_free()
		chest = null
	for dictionary in [door_visuals, foreground_occluders, ground_loot_entities, departing_ground_loot_entities, special_entities, enemy_views, projectile_views]:
		for key in dictionary.keys():
			var node := dictionary[key] as Node
			if node != null:
				node.queue_free()
		dictionary.clear()
	if context_popup != null:
		context_popup.clear_context()
	var attack_fx := get_node_or_null("AttackFx") as CanvasItem
	if attack_fx != null:
		attack_fx.visible = false
	_update_visual_depths(last_player_local_pos)
	_update_door_prompt()
	queue_redraw()


func _rebuild_world_projection() -> void:
	var same_room := not projection_room_key.is_empty() and projection_room_key == room_key
	if not same_room:
		focused_interaction_id = ""
		focus_residence_elapsed = 0.0
		focus_lost_elapsed = 0.0
	world_projection = WorldObjectProjectionScript.build(latest_room_snapshot, combat_snapshot)
	_merge_room_entry_result_into_projection()
	var runtime_objects := _dictionary_array(world_projection.get("world_objects", []))
	var event_room: Dictionary = world_projection.get("event_room", {}).duplicate(true)
	if combat_art != null and room_type != &"Unknown":
		if not event_room.has("model_path"):
			event_room = _voxel_room_entry(runtime_objects, latest_room_snapshot)
		event_room["polished"] = true
	if event_room.has("model_path") or bool(event_room.get("generated", false)):
		if StringName(latest_room_snapshot.get("mode", &"")) != &"tutorial":
			event_room["breakables"] = VoxelRoomBreakables.for_room(room_type, EventRoomCatalog.event_type_from_snapshot(latest_room_snapshot))
		world_projection["event_room"] = event_room
	_sync_event_room_art(world_projection.get("event_room", {}))
	door_projections = _dictionary_array(world_projection.get("doors", []))
	door_projection_revision += 1
	_sync_door_visuals()
	var occluders: Array[Dictionary] = []
	if not _uses_generated_room():
		occluders = _dictionary_array(world_projection.get("occluders", []))
	_sync_foreground_occluders(occluders)
	_sync_chest(runtime_objects)
	_sync_ground_loot(runtime_objects, same_room)
	_sync_special_objects(runtime_objects)
	projection_room_key = room_key
	_rebuild_obstacle_projection()


func _room_art_key(kind: StringName, event: StringName, cell: Vector2i, arrival: bool) -> String:
	if arrival and kind == &"Normal" and event == &"":
		return LANDING_KEY
	return "%s/%s/%d,%d" % ["Landing" if arrival else kind, event, cell.x, cell.y]


func _voxel_room_entry(objects: Array[Dictionary], snapshot: Dictionary) -> Dictionary:
	var kind := StringName(snapshot.get("current_room", &"Unknown"))
	var cell: Vector2i = snapshot.get("position", Vector2i.ZERO)
	var event_type := StringName(snapshot.get("event_state", {}).get("event_type", ""))
	var walls := WorldObjectProjectionScript.ROOM_WALL_RECTS
	var props: Array[Rect2] = []
	var units: Array[Dictionary] = []
	for rect: Rect2 in WorldObjectProjectionScript.room_solid_rects(kind, event_type, true):
		if rect in walls:
			continue
		units.append({"id": "fixture_%d" % props.size(), "ground_y": rect.end.y})
		props.append(rect)
	var object_kind := StringName({&"Chest": &"chest", &"Event": &"event", &"Exit": &"exit", &"Mine": &"mine"}.get(kind, &""))
	var station := _first_projection(objects, object_kind)
	var object_rect := Rect2(station.get("body_rect", Rect2()))
	if kind == &"Chest":
		for piece in ["chest", "chest_lid"]:
			units.append({"id": piece, "ground_y": object_rect.end.y})
	var arrival: bool = kind == &"Spawn" or snapshot.get("search_state_data", {}).get("reason", "") == "spawn"
	return {"generated": true, "geometry_key": _room_art_key(kind, event_type, cell, arrival), "arrival": arrival,
		"room_type": kind, "event_type": event_type, "code": String(kind),
		"wall_rects": walls, "props": props, "units": units, "object_rect": object_rect,
		"interaction_pos": station.get("local_pos", Vector2(0.5, 0.5))}


func _uses_generated_room() -> bool:
	return b_room_view != null and b_room_view.visible and bool(b_room_view.get("entry").get("generated", false))


func _switch_room_view(from: Vector2i, to: Vector2i) -> void:
	if is_instance_valid(b_room_view) and b_room_view.visible:
		b_room_view.hide()
		b_room_view.name = "RetainedRoom_%d_%d" % [from.x, from.y]
		b_room_view.set_process(false)
		retained_room_views[from] = b_room_view
	else:
		if is_instance_valid(b_room_view):
			b_room_view.queue_free()
	b_room_view = retained_room_views.get(to)
	if b_room_view == null and _staged_room_cell == to:
		b_room_view = _staged_room_view
		_staged_room_view = null
		_clear_staged_room()
	if b_room_view != null:
		b_room_view.name = "BModelRoom"
	retained_room_views.erase(to)
	surroundings.memory.erase(to)
	if retained_room_views.size() > RETAINED_ROOMS:
		var oldest: Vector2i = retained_room_views.keys().front()
		var view: Node = retained_room_views[oldest]
		retained_room_views.erase(oldest)
		surroundings.memory.erase(oldest)
		view.queue_free()


func _clear_retained_rooms() -> void:
	_clear_staged_room()
	_prefetch_origin = Vector2i(-1, -1)
	_room_face_cache.clear()
	for view: Node in retained_room_views.values():
		view.queue_free()
	retained_room_views.clear()
	if surroundings != null:
		surroundings.memory.clear()


func _sync_event_room_art(room: Dictionary) -> void:
	if room.has("model_path") or bool(room.get("generated", false)):
		if b_room_view == null:
			b_room_view = RoomView.new()
			b_room_view.name = "BModelRoom"
			add_child(b_room_view)
		_collect_room_faces()
		var key := String(room.get("geometry_key", ""))
		b_room_view.prepared_room_faces = _take_faces(key)
		b_room_view.call("configure", room)
		b_room_view.prepared_room_faces = {}
		var old_layer := get_node_or_null("EventRoomDecor") as CanvasItem
		if old_layer != null:
			old_layer.hide()
		return
	if b_room_view != null:
		b_room_view.call("deactivate")
	if surroundings != null:
		surroundings.hide()
	var layer := get_node_or_null("EventRoomDecor") as Node2D
	if room.is_empty():
		if layer != null:
			layer.hide()
		return
	if layer == null:
		layer = Node2D.new()
		layer.name = "EventRoomDecor"
		layer.show_behind_parent = true
		add_child(layer)
	layer.show()
	layer.set_meta("event_room_id", room["id"])
	for role in ["floor", "wall"]:
		var sprite := layer.get_node_or_null(role.capitalize()) as Sprite2D
		if sprite == null:
			sprite = Sprite2D.new()
			sprite.name = role.capitalize()
			sprite.centered = false
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.z_index = 1 if role == "wall" else 0
			layer.add_child(sprite)
		var texture_path := String(room[role + "_path"])
		if sprite.texture == null or sprite.texture.resource_path != texture_path:
			sprite.texture = TextureCache.texture(texture_path)
		if sprite.texture != null:
			var rect := Rect2(room[role + "_rect"])
			sprite.position = G41RuntimeLayout.local_to_world(rect.position)
			sprite.scale = G41RuntimeLayout.local_size_to_world(rect.size) / sprite.texture.get_size()


func _rebuild_door_projection() -> void:
	if latest_room_snapshot.is_empty():
		door_projections.clear()
		_sync_door_visuals()
		return
	var updated := WorldObjectProjectionScript.build(latest_room_snapshot, combat_snapshot)
	door_projections = _dictionary_array(updated.get("doors", []))
	world_projection["doors"] = door_projections.duplicate(true)
	door_projection_revision += 1
	_sync_door_visuals()


func _sync_door_visuals() -> void:
	_ensure_layers()
	# A 2D door crop loads the entire room plate. The 3D room already renders
	# its own gates; only the fallback needs those sprites. Door projections
	# still drive interaction, prompts, adjacent rooms and gate poses below.
	var voxel_gates: bool = combat_art != null and b_room_view != null and b_room_view.visible
	var active_ids: Dictionary = {}
	for door in door_projections:
		if voxel_gates:
			continue
		var projection_id := String(door.get("projection_id", ""))
		if projection_id.is_empty():
			continue
		active_ids[projection_id] = true
		var sprite := door_visuals.get(projection_id) as Sprite2D
		if sprite == null:
			sprite = Sprite2D.new()
			sprite.name = "Door_" + _safe_node_name(String(door.get("orientation", "unknown")))
			sprite.centered = false
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			get_node("DoorVisuals").add_child(sprite)
			door_visuals[projection_id] = sprite
		_apply_door_visual(sprite, door)
		if b_room_view != null and b_room_view.visible:
			sprite.hide()
	if b_room_view != null and b_room_view.visible:
		if surroundings == null:
			surroundings = preload("res://scripts/presentation/voxel_dungeon/connected_room_surroundings.gd").new()
			surroundings.name = "ConnectedRooms"
			surroundings.z_index = -110
			add_child(surroundings)
		surroundings.show()
		surroundings.sync(latest_room_snapshot, WorldObjectProjectionScript._known_public_cells(latest_room_snapshot))
		b_room_view.call("apply_snapshot", latest_room_snapshot, door_projections)
		b_room_view.call("update_player_depth", last_player_local_pos)
	for projection_id in door_visuals.keys():
		if active_ids.has(projection_id):
			continue
		var stale := door_visuals[projection_id] as Sprite2D
		if stale != null:
			stale.hide()
			stale.queue_free()
		door_visuals.erase(projection_id)


func _apply_door_visual(sprite: Sprite2D, door: Dictionary) -> void:
	var visual_key := StringName(door.get("visual_key", &""))
	var texture := Art24InRunAssetContractScript.texture(visual_key)
	sprite.texture = texture
	sprite.visible = texture != null
	sprite.set_meta("projection_id", String(door.get("projection_id", "")))
	sprite.set_meta("visual_key", visual_key)
	sprite.set_meta("pivot_normalized", Vector2(door.get("pivot_normalized", Vector2(0.5, 0.5))))
	sprite.set_meta("body_rect", Rect2(door.get("body_rect", Rect2())))
	if texture == null:
		sprite.region_enabled = false
		return
	var texture_size := texture.get_size()
	var normalized_region := Rect2(door.get(
		"texture_region_normalized",
		Rect2(Vector2.ZERO, Vector2.ONE)
	))
	var source_rect := Rect2(
		normalized_region.position * texture_size,
		normalized_region.size * texture_size
	)
	var visual_rect := _door_visual_rect_local(door)
	var world_size := G41RuntimeLayout.local_size_to_world(visual_rect.size)
	sprite.region_enabled = true
	sprite.region_rect = source_rect
	sprite.position = ActorViewScript.local_to_world(visual_rect.position)
	sprite.scale = Vector2(
		world_size.x / maxf(1.0, source_rect.size.x),
		world_size.y / maxf(1.0, source_rect.size.y)
	)
	sprite.set_meta("texture_region_normalized", normalized_region)
	sprite.set_meta("resolved_texture_path", texture.resource_path)
	_apply_combat_lock_overlay(sprite, door, source_rect)


func _apply_combat_lock_overlay(sprite: Sprite2D, door: Dictionary, source_rect: Rect2) -> void:
	var overlay := sprite.get_node_or_null("StateOverlay") as Sprite2D
	if overlay == null:
		overlay = Sprite2D.new()
		overlay.name = "StateOverlay"
		overlay.texture = COMBAT_LOCK_TEXTURE
		overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		overlay.z_index = 2
		sprite.add_child(overlay)
	var locked := StringName(door.get("visual_state", &"")) == &"combat_restricted"
	overlay.visible = locked
	sprite.set_meta("state_overlay_kind", &"texture" if locked else &"none")
	if not locked or overlay.texture == null:
		return
	overlay.position = source_rect.size * 0.5
	var source_size := overlay.texture.get_size()
	overlay.scale = Vector2(
		COMBAT_LOCK_ICON_SIZE / maxf(1.0, source_size.x * absf(sprite.scale.x)),
		COMBAT_LOCK_ICON_SIZE / maxf(1.0, source_size.y * absf(sprite.scale.y))
	)
	overlay.modulate = Color(1.0, 0.86, 0.72, 0.98)


func _door_visual_rect_local(door: Dictionary) -> Rect2:
	var anchor := Vector2(door.get("ground_anchor_local", door.get("local_pos", Vector2(0.5, 0.5))))
	var display_size := Vector2(door.get("display_size_local", Vector2(0.10, 0.10)))
	var pivot := Vector2(door.get("pivot_normalized", Vector2(0.5, 0.5)))
	return Rect2(anchor - display_size * pivot, display_size)


func _sync_foreground_occluders(occluders: Array[Dictionary]) -> void:
	_ensure_layers()
	var active_ids: Dictionary = {}
	for descriptor in occluders:
		var projection_id := String(descriptor.get("projection_id", ""))
		if projection_id.is_empty():
			continue
		active_ids[projection_id] = true
		var sprite := foreground_occluders.get(projection_id) as Sprite2D
		if sprite == null:
			sprite = Sprite2D.new()
			sprite.name = "Occluder_" + _safe_node_name(projection_id)
			sprite.centered = false
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			get_node("ForegroundOccluders").add_child(sprite)
			foreground_occluders[projection_id] = sprite
		_apply_foreground_occluder(sprite, descriptor)
	for projection_id in foreground_occluders.keys():
		if active_ids.has(projection_id):
			continue
		var stale := foreground_occluders[projection_id] as Node
		if stale != null:
			stale.queue_free()
		foreground_occluders.erase(projection_id)


func _apply_foreground_occluder(sprite: Sprite2D, descriptor: Dictionary) -> void:
	var payload: Dictionary = descriptor.get("payload", {})
	var path := String(payload.get("texture_path", ""))
	var texture := Art24InRunAssetContractScript.texture(StringName(descriptor.get("visual_key", &""))) if path.is_empty() else TextureCache.texture(path)
	sprite.texture = texture
	sprite.visible = texture != null
	if texture == null:
		sprite.region_enabled = false
		return
	var texture_region := Rect2(descriptor.get("texture_region_normalized", Rect2()))
	var texture_size := texture.get_size()
	var source_rect := Rect2(
		texture_region.position * texture_size,
		texture_region.size * texture_size
	)
	var visual_rect := Rect2(descriptor.get("visual_rect_local", Rect2()))
	var world_size := G41RuntimeLayout.local_size_to_world(visual_rect.size)
	sprite.region_enabled = true
	sprite.region_rect = source_rect
	sprite.position = ActorViewScript.local_to_world(visual_rect.position)
	sprite.scale = Vector2(
		world_size.x / maxf(1.0, source_rect.size.x),
		world_size.y / maxf(1.0, source_rect.size.y)
	)
	sprite.z_index = (
		PresentationDescriptor.ground_depth(Vector2(descriptor["ground_anchor_local"]).y)
		if StringName(descriptor.get("depth_key", &"")) == &"world.foreground_occluder"
		else 0
	)
	sprite.set_meta("projection_id", String(descriptor.get("projection_id", "")))
	sprite.set_meta("occlusion_rect_local", Rect2(payload.get(
		"occlusion_rect_local",
		descriptor.get("body_rect", Rect2())
	)))
	sprite.set_meta("depth_split_local_y", float(payload.get(
		"depth_split_local_y",
		Rect2(descriptor.get("body_rect", Rect2())).end.y
	)))
	sprite.set_meta("masks_combat_geometry", bool(payload.get("masks_combat_geometry", true)))
	sprite.set_meta("resolved_texture_path", texture.resource_path)


func _sync_player_attack_visual(snapshot: Dictionary) -> void:
	var attack_fx := get_node_or_null("AttackFx") as Node2D
	var mask := get_node_or_null("AttackFx/AttackVisibilityMask") as Polygon2D
	var slash := get_node_or_null("AttackFx/AttackVisibilityMask/CombatSlash") as Sprite2D
	if attack_fx == null or mask == null or slash == null:
		return
	var geometry: Dictionary = snapshot.get("player_attack_geometry", {})
	# The voxel blade already clips to the authoritative obstacles. A transparent
	# legacy sprite still allocates and renders its full-screen canvas mask.
	if combat_art != null:
		attack_fx.hide()
		return
	if geometry.is_empty() or geometry.get("shape") == &"rays" or not bool(geometry.get("visible", false)):
		attack_fx.visible = false
		return
	var origin := ActorViewScript.local_to_world(Vector2(geometry.get("origin", Vector2.ZERO)))
	var arc := _player_attack_arc_world_points(geometry)
	if arc.size() < 2:
		attack_fx.visible = false
		return
	var visibility_polygon := PackedVector2Array([origin])
	for point in arc:
		visibility_polygon.append(point)
	mask.polygon = visibility_polygon
	var frame := _combat_slash_frame(snapshot, geometry)
	slash.texture = COMBAT_SLASH_TEXTURES[frame]
	var facing := Vector2(geometry.get("facing", Vector2.RIGHT)).normalized()
	if facing.length_squared() <= 0.000001:
		facing = Vector2.RIGHT
	var range_local := maxf(0.0, float(geometry.get("range", 0.0)))
	var range_pixels := G41RuntimeLayout.local_size_to_world(Vector2(range_local, range_local)).x
	var uniform_scale := range_pixels / SLASH_SOURCE_RADIUS
	var rotation := facing.angle()
	slash.scale = Vector2.ONE * uniform_scale
	slash.rotation = rotation
	var source_center := slash.texture.get_size() * 0.5
	var source_origin_offset := (SLASH_SOURCE_ORIGIN - source_center) * uniform_scale
	slash.position = origin - source_origin_offset.rotated(rotation)
	slash.modulate = Color(1.0, 1.0, 1.0, 0.94)
	mask.set_meta("occlusion_contract", geometry.get("occlusion_contract", &""))
	mask.set_meta("authoritative_visible_arc_points", geometry.get("visible_arc_points", []))
	attack_fx.visible = true


func _combat_slash_frame(snapshot: Dictionary, geometry: Dictionary) -> int:
	if Art24MotionSettingsScript.reduce_motion_enabled():
		return 4
	var tick := int(snapshot.get("tick", geometry.get("started_tick", 0)))
	var started_tick := int(geometry.get("started_tick", tick))
	var elapsed_ticks := maxi(0, tick - started_tick)
	var visible_ticks := maxi(1, int(ceil(
		(
			CombatSimulationScript.PLAYER_ATTACK_WINDUP
			+ CombatSimulationScript.PLAYER_ATTACK_ACTIVE
		) / CombatSimulationScript.FIXED_STEP
	)))
	return clampi(int(float(elapsed_ticks) / float(visible_ticks) * COMBAT_SLASH_TEXTURES.size()), 0, COMBAT_SLASH_TEXTURES.size() - 1)


func _update_visual_depths(player_local_pos: Vector2) -> void:
	var player := _production_player_canvas_item()
	if player != null:
		_apply_actor_depth(player, player_local_pos)
	var attack_fx := get_node_or_null("AttackFx") as Node2D
	if attack_fx != null:
		attack_fx.z_index = PresentationDescriptor.ground_depth(player_local_pos.y) + 1
	if not enemy_views.is_empty():
		var foot := to_global(ActorViewScript.local_to_world(player_local_pos))
		var body := Rect2(foot - Vector2(23, 52), Vector2(46, 60))
		if combat_art != null and combat_art.has_method("player_bar_keepout"):
			body = combat_art.player_bar_keepout(foot, player, body)
		var reserved: Array[Rect2] = [body]
		for view: Node2D in enemy_views.values():
			_apply_actor_depth(view, _actor_local_position(view))
			reserved.append(view.status_keepout())
		if nearby_door_state == &"combat_restricted":
			var seal := get_node_or_null("DoorPrompt") as Label
			if seal != null and seal.visible:
				reserved.append(seal.get_global_rect())
		var ui_scale := Art10UISkinKitScript.runtime_ui_scale_factor()
		for view in enemy_views.values():
			view.place_health(reserved, ui_scale)
	for view in projectile_views.values():
		if view is CanvasItem:
			_apply_actor_depth(view as CanvasItem, _actor_local_position(view))


func _apply_actor_depth(actor: CanvasItem, local_pos: Vector2) -> void:
	if actor == null:
		return
	if actor is Node2D:
		var layer := get_parent() as Node2D
		(actor as Node2D).scale.x = layer.scale.y / maxf(0.001, layer.scale.x) if layer != null else 1.0
	# The mine grate and exit beacon are floor effects. Preserve their shared
	# floor ordering; upright props and combat actors use the same foot depth.
	actor.z_index = 0 if room_type in [&"Mine", &"Exit"] else PresentationDescriptor.ground_depth(local_pos.y)


func _actor_local_position(actor: Variant) -> Vector2:
	if actor is Node2D:
		var world_position := (actor as Node2D).position
		return Vector2(
			(world_position.x - G41RuntimeLayout.ROOM_RECT.position.x) / G41RuntimeLayout.ROOM_RECT.size.x,
			(world_position.y - G41RuntimeLayout.ROOM_RECT.position.y) / G41RuntimeLayout.ROOM_RECT.size.y
		)
	return Vector2.ZERO


func _production_player_canvas_item() -> CanvasItem:
	var room_layer := get_parent()
	var run_scene := room_layer.get_parent() if room_layer != null else null
	if run_scene == null:
		return null
	return run_scene.get_node_or_null("PlayerLayer/PlayerController") as CanvasItem


func _sync_chest(objects: Array[Dictionary]) -> void:
	var chest_projection := _first_projection(objects, &"chest")
	if chest_projection.is_empty():
		if chest != null:
			chest.queue_free()
			chest = null
		return
	if chest == null:
		chest = ChestInteractableScript.new()
		chest.name = "ChestInteractable"
		get_node("WorldInteractables").add_child(chest)
	chest.configure_chest(chest_projection)
	if _uses_generated_room():
		var visual := chest.get_node_or_null("VisualRoot/ArtVisual") as CanvasItem
		if visual != null:
			visual.hide()


func _sync_ground_loot(objects: Array[Dictionary], same_room: bool) -> void:
	if not same_room:
		for departing_id in departing_ground_loot_entities.keys():
			var departing_entity := departing_ground_loot_entities[departing_id] as Node
			if departing_entity != null:
				departing_entity.queue_free()
		departing_ground_loot_entities.clear()
	var active_ids: Dictionary = {}
	for projection in objects:
		if StringName(projection.get("interaction_kind", &"")) != &"ground_loot":
			continue
		var instance_id := String(projection.get("projection_id", ""))
		if instance_id.is_empty():
			continue
		active_ids[instance_id] = true
		var entity = ground_loot_entities.get(instance_id)
		if entity == null:
			var stale_departing := departing_ground_loot_entities.get(instance_id) as Node
			if stale_departing != null:
				stale_departing.queue_free()
				departing_ground_loot_entities.erase(instance_id)
			entity = GroundLootEntityScript.new()
			entity.name = _safe_node_name("GroundLoot_" + instance_id)
			get_node("WorldInteractables").add_child(entity)
			entity.feedback_finished.connect(_on_ground_loot_feedback_finished)
			ground_loot_entities[instance_id] = entity
		entity.configure_item(projection)
		entity.mark_for_order(int(_supply_order.get("remaining", 0)) > 0 and OrderView.order_item(_supply_order, entity.item))
	for existing_id in ground_loot_entities.keys():
		if active_ids.has(existing_id):
			continue
		var entity = ground_loot_entities[existing_id]
		ground_loot_entities.erase(existing_id)
		if entity != null:
			if same_room:
				departing_ground_loot_entities[existing_id] = entity
				entity.begin_pickup_feedback()
			else:
				entity.queue_free()


func _on_ground_loot_feedback_finished(instance_id: String) -> void:
	var active_entity = ground_loot_entities.get(instance_id)
	if active_entity != null and active_entity.is_retiring():
		ground_loot_entities.erase(instance_id)
	departing_ground_loot_entities.erase(instance_id)


func _sync_special_objects(objects: Array[Dictionary]) -> void:
	var active_ids: Dictionary = {}
	for projection in objects:
		var kind := StringName(projection.get("interaction_kind", &""))
		if kind not in [&"event", &"mine", &"exit"]:
			continue
		var projection_id := String(projection.get("projection_id", ""))
		if projection_id.is_empty():
			continue
		active_ids[projection_id] = true
		var entity = special_entities.get(projection_id)
		if entity == null:
			entity = InteractableScript.new()
			entity.name = _safe_node_name("Special_" + projection_id)
			get_node("WorldInteractables").add_child(entity)
			special_entities[projection_id] = entity
		# Projection payloads are live read-only summaries. Reconfigure existing
		# nodes as Event completion or Exit resources change; this owns no command.
		entity.configure_interactable(projection)
		_apply_special_art(entity, projection)
	for existing_id in special_entities.keys():
		if active_ids.has(existing_id):
			continue
		var entity := special_entities[existing_id] as Node
		if entity != null:
			entity.queue_free()
		special_entities.erase(existing_id)


func _apply_special_art(entity, projection: Dictionary) -> void:
	if entity == null:
		return
	var visual_root := entity.get_node_or_null("VisualRoot") as Node2D
	if visual_root == null:
		return
	var sprite := visual_root.get_node_or_null("ArtVisual") as Sprite2D
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.name = "ArtVisual"
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		visual_root.add_child(sprite)
	var kind := StringName(projection.get("interaction_kind", &""))
	var payload: Dictionary = projection.get("payload", {})
	var room_supplies_visual := payload.has("B_model_path") or _uses_generated_room()
	if room_supplies_visual:
		sprite.hide()
		entity.set_room_supplies_visual(true)
		var old_readout := visual_root.get_node_or_null("DeviceReadout")
		if payload.has("B_model_path") and Z1Events.number(StringName(payload.get("event_type", ""))) > 0:
			if old_readout == null:
				old_readout = EventRoomDeviceView.new()
				old_readout.name = "DeviceReadout"
				visual_root.add_child(old_readout)
			old_readout.call("configure", projection)
		elif old_readout != null:
			old_readout.queue_free()
		_apply_special_prompt_visibility(entity)
		return
	sprite.show()
	var texture: Texture2D
	var uses_projected_geometry := false
	match kind:
		&"event":
			var event_type := StringName(payload.get("event_type", &"trader"))
			var station_path := String(payload.get("station_texture_path", ""))
			if not station_path.is_empty():
				texture = TextureCache.texture(station_path)
			elif Z1Events.number(event_type) > 0:
				texture = TextureCache.texture("res://assets/z1/events/e%02d.png" % Z1Events.number(event_type))
			else:
				texture = EVENT_BADGE_TEXTURES.get(event_type, EVENT_BADGE_TEXTURES[&"trader"]) as Texture2D
			uses_projected_geometry = true
		&"mine":
			texture = MINE_TRAP_TEXTURE
			uses_projected_geometry = true
		&"exit":
			texture = BEACON_PULSE_TEXTURES[0]
			sprite.scale = Vector2.ONE * 0.32
	if texture != null and sprite.texture != texture and (kind != &"exit" or sprite.texture == null):
		sprite.texture = texture
	if uses_projected_geometry:
		_apply_projected_special_geometry(sprite, projection)
	var device := visual_root.get_node_or_null("DeviceReadout") as Node2D
	if not String(payload.get("event_room_id", "")).is_empty():
		if device == null:
			device = EventRoomDeviceView.new()
			device.name = "DeviceReadout"
			visual_root.add_child(device)
		device.call("configure", projection)
	elif device != null:
		device.queue_free()
	entity.set_room_supplies_visual(false)
	_apply_special_focus_visual(entity)


func _apply_projected_special_geometry(sprite: Sprite2D, projection: Dictionary) -> void:
	if sprite == null or sprite.texture == null:
		return
	var local_pos := Vector2(projection.get("local_pos", Vector2.ZERO))
	var ground_anchor := Vector2(projection.get("ground_anchor_local", local_pos))
	var pivot := Vector2(projection.get("pivot_normalized", Vector2(0.5, 0.5)))
	var display_size := Vector2(projection.get("display_size_local", Vector2.ZERO))
	var desired_size := G41RuntimeLayout.local_size_to_world(display_size)
	var texture_size := sprite.texture.get_size()
	sprite.scale = Vector2(
		desired_size.x / maxf(1.0, texture_size.x),
		desired_size.y / maxf(1.0, texture_size.y)
	)
	sprite.position = ActorViewScript.local_to_world(ground_anchor) - ActorViewScript.local_to_world(local_pos) + Vector2(
		(0.5 - pivot.x) * desired_size.x,
		(0.5 - pivot.y) * desired_size.y
	)
	sprite.rotation = 0.0


func _apply_special_focus_visual(entity) -> void:
	if entity == null:
		return
	var sprite := entity.get_node_or_null("VisualRoot/ArtVisual") as Sprite2D
	if sprite == null:
		return
	var payload: Dictionary = entity.payload
	if StringName(entity.interaction_kind) == &"mine" and bool(payload.get("triggered", false)):
		sprite.modulate = MINE_RESOLVED_FOCUSED_MODULATE if bool(entity.focused) else MINE_RESOLVED_MODULATE
		_apply_special_prompt_visibility(entity)
		return
	var alpha := 1.0
	if StringName(entity.interaction_kind) == &"event" and bool(payload.get("completed", false)) and not payload.has("event_room_id"):
		alpha = 0.55
	sprite.modulate = Color(1.0, 0.96, 0.82, alpha) if entity.focused else Color(1.0, 1.0, 1.0, alpha)
	_apply_special_prompt_visibility(entity)


func _apply_special_prompt_visibility(entity) -> void:
	var payload: Dictionary = entity.payload
	var prompt := entity.get_node_or_null("PromptAnchor/InteractionPrompt") as Label
	if prompt != null:
		prompt.visible = (
			not context_ui_suppressed
			and bool(entity.focused)
			and bool(entity.enabled)
			and not bool(payload.get("display_only", false))
			and not _context_popup_owns_prompt(StringName(entity.interaction_kind))
		)


func _context_popup_owns_prompt(kind: StringName) -> bool:
	return (
		context_popup != null
		and context_popup.visible
		and context_popup.context_kind == kind
	)


func _refresh_special_prompt_visibility() -> void:
	for special in special_entities.values():
		_apply_special_focus_visual(special)


func _update_focus(player_local_pos: Vector2, delta: float = 0.0) -> void:
	var safe_delta := maxf(delta, 0.0)
	var nearest = _nearest_interactable(player_local_pos)
	var locked = _interactable_by_id(focused_interaction_id)
	if locked != null and _can_hold_focus(locked, player_local_pos):
		focus_lost_elapsed = 0.0
		focus_residence_elapsed += safe_delta
		if nearest == null:
			nearest = locked
		elif nearest != locked:
			var challenger_is_clearer := (
				float(nearest.distance_to_local(player_local_pos)) + FOCUS_SWITCH_MARGIN
				< float(locked.distance_to_local(player_local_pos))
			)
			if focus_residence_elapsed < FOCUS_MIN_RESIDENCE_SECONDS or not challenger_is_clearer:
				nearest = locked
	elif locked != null:
		focus_lost_elapsed += safe_delta
		if focus_lost_elapsed < FOCUS_LOST_GRACE_SECONDS:
			nearest = locked
	# Never leave an empty chest in front of a pickup prompt.
	if nearest != null and nearest == chest and chest.is_opened() and world_projection.get("chest_contents", []).is_empty():
		var nearby = _nearest_actionable_interactable(player_local_pos, false, [&"ground_loot"])
		if nearby != null:
			nearest = nearby
	var next_focus_id := "" if nearest == null else String(nearest.interaction_id)
	if next_focus_id != focused_interaction_id:
		focus_residence_elapsed = 0.0
		focus_lost_elapsed = 0.0
	focused_interaction_id = next_focus_id
	# set_focused rebuilds art and prompts. Reveal, opening, blocked and
	# pickup animations already advance independently on their own nodes.
	if chest != null and chest.focused != (chest == nearest and chest.enabled):
		chest.set_focused(chest == nearest)
	for instance_id in ground_loot_entities:
		var entity = ground_loot_entities[instance_id]
		if entity != null and entity.focused != (entity == nearest and entity.enabled):
			entity.set_focused(entity == nearest)
	for projection_id in special_entities:
		var special = special_entities[projection_id]
		if special != null:
			if special.focused != (special == nearest and special.enabled):
				special.set_focused(special == nearest)
			_apply_special_focus_visual(special)
	if nearest != null:
		_refresh_context_popup(player_local_pos, nearest)
	elif context_popup != null:
		context_popup.clear_context()


func _update_available_door_cue(player_local_pos: Vector2) -> void:
	var next_direction := Vector2i.ZERO
	var next_state: StringName = &""
	var nearest_distance := INF
	for door in door_projections:
		var body_rect: Rect2 = door.get("body_rect", Rect2())
		var anchor := Vector2(door.get("ground_anchor_local", body_rect.get_center()))
		var interaction_radius := maxf(0.0, float(door.get("interaction_radius", 0.0)))
		var distance := anchor.distance_to(player_local_pos)
		if distance > interaction_radius and not body_rect.has_point(player_local_pos):
			continue
		if distance >= nearest_distance:
			continue
		nearest_distance = distance
		next_direction = Vector2i((door.get("payload", {}) as Dictionary).get("direction", Vector2i.ZERO))
		next_state = StringName(door.get("visual_state", &"blocked_out_of_bounds"))
	var next_available := next_direction if next_state == &"available" else Vector2i.ZERO
	if nearby_door_direction == next_direction and nearby_door_state == next_state and nearby_available_door == next_available:
		return
	nearby_door_direction = next_direction
	nearby_door_state = next_state
	nearby_available_door = next_available
	_update_door_prompt()
	queue_redraw()


func _refresh_context_popup(player_local_pos: Vector2, nearest = null) -> void:
	if context_popup == null:
		return
	if context_ui_suppressed:
		context_popup.clear_context()
		return
	if nearest == null:
		nearest = _nearest_interactable(player_local_pos)
	if nearest == null:
		context_popup.clear_context()
		return
	var items: Array[Dictionary] = []
	var kind := StringName(nearest.interaction_kind)
	if kind == &"ground_loot":
		# Show the keyboard target first, even when a later drop takes focus.
		items.append(nearest.item.duplicate(true))
		for instance_id in ground_loot_entities:
			var entity = ground_loot_entities[instance_id]
			if entity != null and entity != nearest and entity.can_interact_from(player_local_pos):
				items.append(entity.item.duplicate(true))
	elif kind == &"chest" and chest != null and chest.is_opened():
		for raw_item in (world_projection.get("chest_contents", []) as Array):
			if raw_item is Dictionary:
				items.append((raw_item as Dictionary).duplicate())
	if not _supply_order.is_empty():
		for entry in items:
			if OrderView.order_item(_supply_order, entry):
				entry["_order_remaining"] = _supply_order.remaining
	# The popup takes a private snapshot of changed content. Copy only the
	# top level here when augmenting a mine payload, never the source entity.
	var public_payload: Dictionary = nearest.payload
	if kind == &"mine" and not last_room_entry_result.is_empty():
		public_payload = public_payload.duplicate()
		public_payload["entry_result"] = last_room_entry_result
		public_payload["triggered"] = bool(public_payload.get("triggered", false)) or bool(last_room_entry_result.get("first_trigger", false)) or StringName(last_room_entry_result.get("cause", &"")) == &"mine_inactive"
	var anchor_ui: Vector2 = nearest.get_context_anchor_world()
	var player_ui: Vector2 = anchor_ui
	var gameplay_focus_ui_rect := Rect2()
	var nearest_canvas := nearest as CanvasItem
	var popup_parent := context_popup.get_parent() as CanvasItem
	var popup_inverse := popup_parent.get_global_transform().affine_inverse() if popup_parent != null else Transform2D.IDENTITY
	if nearest_canvas != null and popup_parent != null:
		# Interactables are transformed by the ScaleToFit room layer, while the
		# popup is reparented to an unscaled full-screen UI overlay.  Passing the
		# interactable's room-local position directly made the card avoid a phantom
		# target and cover the item in the actual game.  Convert both through canvas
		# space so the visual entity is the target used by the layout decision.
		# get_global_transform_with_canvas() also includes the final stretch from
		# the 1280x720 logical viewport into the embedded/native window.  UI Control
		# positions are still authored in logical pixels, so including that stretch
		# scales the anchor twice.  The regular global transforms put both branches
		# in the same logical coordinate system.
		var target_local_position := anchor_ui
		var nearest_parent := nearest.get_parent() as CanvasItem
		var target_logical_position := nearest_canvas.get_global_transform().origin
		if nearest_parent != null:
			target_logical_position = nearest_parent.get_global_transform() * target_local_position
		anchor_ui = popup_inverse * target_logical_position
		var room_transform := get_global_transform()
		player_ui = popup_inverse * (room_transform * ActorViewScript.local_to_world(player_local_pos))
		var room_top_left := popup_inverse * (room_transform * G41RuntimeLayout.ROOM_RECT.position)
		var room_bottom_right := popup_inverse * (room_transform * G41RuntimeLayout.ROOM_RECT.end)
		gameplay_focus_ui_rect = Rect2(
			Vector2(
				minf(room_top_left.x, room_bottom_right.x),
				minf(room_top_left.y, room_bottom_right.y)
			),
			Vector2(
				absf(room_bottom_right.x - room_top_left.x),
				absf(room_bottom_right.y - room_top_left.y)
			)
		)
	var overlay_size := Vector2(1280, 720)
	var popup_parent_control := context_popup.get_parent() as Control
	if popup_parent_control != null and popup_parent_control.size.x > 0.0 and popup_parent_control.size.y > 0.0:
		overlay_size = popup_parent_control.size
	var reserved_rects := G41RuntimeLayout.context_reserved_rects_for_viewport(overlay_size)
	for control in get_tree().get_nodes_in_group(&"run_popup_exclusion"):
		if control is Control and control.is_visible_in_tree() and control.get_viewport() == get_viewport():
			reserved_rects.append((popup_inverse * control.get_global_rect()).grow(6.0))
	if popup_parent_control != null and is_inside_tree():
		for control in get_tree().get_nodes_in_group(G41RuntimeLayout.CONTEXT_RESERVED_UI_GROUP):
			if control is Control and control.is_visible_in_tree():
				reserved_rects.append(popup_inverse * control.get_global_rect())
	context_popup.apply_context({
		"interaction_kind": kind,
		"world_pos": anchor_ui,
		"player_world_pos": player_ui,
		"room_bounds": G41RuntimeLayout.context_ui_rect_for_viewport(overlay_size),
		"gameplay_focus_rect": gameplay_focus_ui_rect,
		"reserved_rects": reserved_rects,
		"items": items,
		"opened_once": chest != null and chest.is_opened() if kind == &"chest" else false,
		"container_open": chest != null and chest.is_opened() if kind == &"chest" else false,
		"backpack_remaining": int(latest_room_snapshot.get("backpack_remaining", 0)),
		"inventory_items": latest_room_snapshot.get("inventory_items", []),
		"supply_tracking": not _supply_order.is_empty(),
		"supply_origin": _supply_order.get("start", {}) if not items.is_empty() else {},
		"payload": public_payload,
	})


func _nearest_interactable(player_local_pos: Vector2):
	var nearest = null
	var nearest_distance := INF
	# M3 compares ALL three groups by distance, with chest > ground >
	# special on equal distance. Avoid per-frame arrays, never skip the chest.
	if chest != null and chest.can_interact_from(player_local_pos):
		nearest = chest
		nearest_distance = float(chest.distance_to_local(player_local_pos))
	for group in [ground_loot_entities, special_entities]:
		for id in group:
			var candidate = group[id]
			if candidate == null or not candidate.can_interact_from(player_local_pos):
				continue
			var distance := float(candidate.distance_to_local(player_local_pos))
			if distance < nearest_distance:
				nearest = candidate
				nearest_distance = distance
	return nearest


func _nearest_actionable_interactable(player_local_pos: Vector2, allow_visible_focus_grace: bool = false, kinds: Array = []):
	# The proximity surface may focus read-only hazards, but an explicit input
	# must never turn that observation into an implicit room command.
	var locked = _interactable_by_id(focused_interaction_id)
	# Focus deliberately has a small exit margin to keep the visible context card
	# and a brief lost-target grace period to prevent flicker. While that
	# actionable card is still visibly locked, the real keyboard interaction may
	# opt into the same contract. Legacy buttons and domain callers keep the
	# default strict radius so stale UI cannot bypass proximity authority.
	if (
		_is_actionable_interactable(locked)
		and (kinds.is_empty() or locked.interaction_kind in kinds)
		and (
			locked.can_interact_from(player_local_pos)
			or (
				allow_visible_focus_grace
				and _can_hold_focus(locked, player_local_pos)
				and context_popup != null
				and context_popup.visible
			)
		)
	):
		return locked
	var nearest = null
	var nearest_distance := INF
	var candidates: Array = []
	if chest != null:
		candidates.append(chest)
	for instance_id in ground_loot_entities:
		var ground = ground_loot_entities[instance_id]
		if ground != null:
			candidates.append(ground)
	for projection_id in special_entities:
		var special = special_entities[projection_id]
		if special != null and not bool(special.payload.get("display_only", false)):
			candidates.append(special)
	for candidate in candidates:
		if not kinds.is_empty() and candidate.interaction_kind not in kinds:
			continue
		var distance: float = float(candidate.distance_to_local(player_local_pos))
		if not candidate.can_interact_from(player_local_pos) or distance >= nearest_distance:
			continue
		nearest = candidate
		nearest_distance = distance
	return nearest


func _interactable_by_id(interaction_id: String):
	if interaction_id.is_empty():
		return null
	if chest != null and chest.interaction_id == interaction_id:
		return chest
	var ground = ground_loot_entities.get(interaction_id)
	if ground != null:
		return ground
	for special in special_entities.values():
		if special != null and special.interaction_id == interaction_id:
			return special
	return null


func _can_hold_focus(candidate, player_local_pos: Vector2) -> bool:
	return (
		candidate != null
		and bool(candidate.enabled)
		and float(candidate.distance_to_local(player_local_pos)) <= float(candidate.interaction_radius) + FOCUS_EXIT_MARGIN
	)


func _is_actionable_interactable(candidate) -> bool:
	return (
		candidate != null
		and bool(candidate.enabled)
		and not bool(candidate.payload.get("display_only", false))
	)


func _present_room_entry_result(entry_result: Dictionary) -> void:
	if room_type != &"Mine" or not _entry_result_matches_current(entry_result):
		return
	_merge_room_entry_result_into_projection()
	var objects := _dictionary_array(world_projection.get("world_objects", []))
	var mine_projection := _first_projection(objects, &"mine")
	if not mine_projection.is_empty():
		var mine_entity = special_entities.get(String(mine_projection.get("projection_id", "")))
		if mine_entity != null:
			mine_entity.configure_interactable(mine_projection)
			_apply_special_art(mine_entity, mine_projection)
	var signature := _room_entry_signature(entry_result)
	if signature == last_room_entry_signature:
		_refresh_context_popup(last_player_local_pos)
		return
	last_room_entry_signature = signature
	var feedback := entry_result.duplicate(true)
	feedback["presentation_only"] = true
	room_entry_feedback_requested.emit(feedback)
	if bool(entry_result.get("first_trigger", false)) and int(entry_result.get("hp_delta", 0)) < 0:
		_start_mine_feedback()
	_refresh_context_popup(last_player_local_pos)


func _merge_room_entry_result_into_projection() -> void:
	if last_room_entry_result.is_empty() or room_type != &"Mine" or not _entry_result_matches_current(last_room_entry_result):
		return
	var objects := _dictionary_array(world_projection.get("world_objects", []))
	for index in range(objects.size()):
		if StringName(objects[index].get("interaction_kind", &"")) != &"mine":
			continue
		var projection := objects[index].duplicate(true)
		var payload: Dictionary = projection.get("payload", {})
		payload["triggered"] = true
		payload["summary"] = "已触发，不会再次造成伤害。"
		payload["entry_result"] = last_room_entry_result.duplicate(true)
		projection["payload"] = payload
		projection["visual_state"] = &"resolved"
		objects[index] = projection
		break
	world_projection["world_objects"] = objects


func _entry_result_matches_current(entry_result: Dictionary) -> bool:
	if StringName(entry_result.get("room_type", &"Unknown")) != &"Mine":
		return false
	var current_pos: Vector2i = latest_room_snapshot.get("position", Vector2i.ZERO)
	return Vector2i(entry_result.get("position", current_pos)) == current_pos


func _room_entry_signature(entry_result: Dictionary) -> String:
	var pos: Vector2i = entry_result.get("position", Vector2i.ZERO)
	return "%s|%d,%d|%s|%s|%d|%d|%s" % [
		room_key,
		pos.x,
		pos.y,
		String(entry_result.get("cause", &"")),
		str(entry_result.get("first_trigger", false)),
		int(entry_result.get("hp_delta", 0)),
		int(entry_result.get("pressure_delta", 0)),
		str(entry_result.get("fatal", false)),
	]


func _start_mine_feedback() -> void:
	mine_feedback_remaining = MINE_FEEDBACK_DURATION
	mine_feedback_elapsed = 0.0
	mine_feedback_frame = -1
	var burst := get_node_or_null("SpecialRoomFx/MineBurst") as Sprite2D
	if burst == null:
		return
	var mine_entity = _special_entity_for_kind(&"mine")
	burst.position = mine_entity.position if mine_entity != null else ActorViewScript.local_to_world(Vector2(0.50, 0.51))
	burst.visible = true
	_update_mine_burst_frame(2 if Art24MotionSettingsScript.reduce_motion_enabled() else 0)
	queue_redraw()


func _advance_special_visuals(delta: float) -> void:
	var safe_delta := maxf(delta, 0.0)
	var reduce_motion := Art24MotionSettingsScript.reduce_motion_enabled()
	var exit_entity = _special_entity_for_kind(&"exit")
	if exit_entity != null:
		if reduce_motion:
			exit_pulse_elapsed = 0.0
			_update_exit_pulse_frame(exit_entity, 0)
		else:
			exit_pulse_elapsed += safe_delta
			_update_exit_pulse_frame(exit_entity, int(exit_pulse_elapsed / EXIT_PULSE_FRAME_DURATION) % EXIT_PULSE_FRAME_COUNT)
	if mine_feedback_remaining <= 0.0:
		return
	mine_feedback_remaining = maxf(0.0, mine_feedback_remaining - safe_delta)
	mine_feedback_elapsed += safe_delta
	if reduce_motion:
		_update_mine_burst_frame(2)
	else:
		_update_mine_burst_frame(mini(int(mine_feedback_elapsed / MINE_BURST_FRAME_DURATION), MINE_BURST_FRAME_COUNT - 1))
	if mine_feedback_remaining <= 0.0:
		var burst := get_node_or_null("SpecialRoomFx/MineBurst") as Sprite2D
		if burst != null:
			burst.visible = false
	queue_redraw()


func _update_mine_burst_frame(frame: int) -> void:
	if frame == mine_feedback_frame:
		return
	mine_feedback_frame = frame
	var burst := get_node_or_null("SpecialRoomFx/MineBurst") as Sprite2D
	if burst != null:
		burst.texture = MINE_BURST_TEXTURES[clampi(frame, 0, MINE_BURST_TEXTURES.size() - 1)]


func _update_exit_pulse_frame(entity, frame: int) -> void:
	if frame == exit_pulse_frame:
		return
	exit_pulse_frame = frame
	var sprite := entity.get_node_or_null("VisualRoot/ArtVisual") as Sprite2D
	if sprite != null:
		sprite.texture = BEACON_PULSE_TEXTURES[clampi(frame, 0, BEACON_PULSE_TEXTURES.size() - 1)]


func _special_entity_for_kind(kind: StringName):
	for projection_id in special_entities:
		var entity = special_entities[projection_id]
		if entity != null and StringName(entity.interaction_kind) == kind:
			return entity
	return null

func _ensure_layers() -> void:
	if get_node_or_null("DoorVisuals") == null:
		var doors := Node2D.new()
		doors.name = "DoorVisuals"
		# Repainting the admitted doorway crop above actors masks the character
		# at a blocked threshold instead of letting it cut through the door lip.
		doors.z_index = DOOR_FOREGROUND_Z
		add_child(doors)
	if get_node_or_null("WorldInteractables") == null:
		var interactables := Node2D.new()
		interactables.name = "WorldInteractables"
		add_child(interactables)
	if get_node_or_null("CombatVisuals") == null:
		var combat := Node2D.new()
		combat.name = "CombatVisuals"
		add_child(combat)
	if get_node_or_null("AttackFx") == null:
		var attack_fx := Node2D.new()
		attack_fx.name = "AttackFx"
		attack_fx.z_index = ATTACK_FX_Z
		attack_fx.visible = false
		add_child(attack_fx)
		var visibility_mask := Polygon2D.new()
		visibility_mask.name = "AttackVisibilityMask"
		visibility_mask.color = Color.WHITE
		visibility_mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		attack_fx.add_child(visibility_mask)
		var slash := Sprite2D.new()
		slash.name = "CombatSlash"
		# The authored frame origin is measured from the texture center; keep
		# Sprite2D centered so the placement formula maps opaque slash pixels
		# into the authoritative visibility mask.
		slash.centered = true
		slash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		visibility_mask.add_child(slash)
	if get_node_or_null("ForegroundOccluders") == null:
		var occluders := Node2D.new()
		occluders.name = "ForegroundOccluders"
		occluders.z_index = 0
		add_child(occluders)
		move_child(occluders, 0)
	if get_node_or_null("SpecialRoomFx") == null:
		var special_fx := Node2D.new()
		special_fx.name = "SpecialRoomFx"
		special_fx.z_index = 720
		add_child(special_fx)
		var mine_burst := Sprite2D.new()
		mine_burst.name = "MineBurst"
		mine_burst.visible = false
		mine_burst.scale = Vector2.ONE * 0.42
		special_fx.add_child(mine_burst)
	for layer_name in ["Enemies", "Projectiles"]:
		if get_node_or_null("CombatVisuals/" + layer_name) == null:
			var layer := Node2D.new()
			layer.name = layer_name
			get_node("CombatVisuals").add_child(layer)
	if context_popup == null:
		context_popup = WorldContextPopupScript.new()
		context_popup.name = "WorldContextPopup"
		context_popup.visibility_changed.connect(_refresh_special_prompt_visibility)
		context_popup.pickup_requested.connect(func(instance_id: String) -> void:
			context_action_requested.emit(&"pickup", {"instance_id": instance_id})
		)
		context_popup.replace_requested.connect(func(ground_instance_id: String, drop_instance_id: String) -> void:
			context_action_requested.emit(&"replace", {"instance_id": ground_instance_id, "drop_instance_id": drop_instance_id})
		)
		context_popup.chest_open_requested.connect(func() -> void:
			context_action_requested.emit(&"chest_open", {"room_key": room_key})
		)
		context_popup.event_open_requested.connect(func(payload: Dictionary) -> void:
			context_action_requested.emit(&"event_open", payload.duplicate(true))
		)
		context_popup.exit_requested.connect(func(payload: Dictionary) -> void:
			context_action_requested.emit(&"exit_request", payload.duplicate(true))
		)
		add_child(context_popup)
	if get_node_or_null("DoorPrompt") == null:
		var label := Label.new()
		label.name = "DoorPrompt"
		label.size = Vector2(280, 24)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_constant_override("outline_size", 5)
		label.add_theme_color_override("font_outline_color", Color("#0c1619"))
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Art10UISkinKitScript.apply_player_ui_font(label, &"display")
		label.z_index = DOOR_FOREGROUND_Z + 5
		add_child(label)


func _update_door_prompt() -> void:
	var prompt := get_node_or_null("DoorPrompt") as Label
	if prompt == null:
		return
	var nearby_door := _door_projection_for_direction(nearby_door_direction)
	if nearby_door.is_empty() or nearby_door_state == &"" or (drill_stage != &"" and nearby_door_state == &"available"):
		prompt.visible = false
		return
	var anchor_local := _door_prompt_anchor_local(nearby_door)
	prompt.scale = Vector2.ONE / get_global_transform().get_scale().abs().max(Vector2.ONE * 0.01)
	prompt.position = ActorViewScript.local_to_world(anchor_local) - prompt.size * prompt.scale * 0.5
	prompt.visible = true
	match nearby_door_state:
		&"available":
			prompt.text = "穿过此门"
			prompt.add_theme_color_override("font_color", Color(0.42, 0.92, 0.76, 1.0))
		&"combat_restricted":
			# The gate itself is sealed in 3D. Keep the text on the near sill,
			# outside the hazard footprint and above the bottom controls.
			if combat_art != null:
				var sill := to_global(Vector2(G41RuntimeLayout.ROOM_RECT.get_center().x, G41RuntimeLayout.ROOM_RECT.end.y))
				var seal_center := Vector2(clampf(sill.x, 420.0, 860.0), clampf(sill.y + 28.0, 548.0, 592.0))
				prompt.global_position = (seal_center - prompt.size * 0.5).round()
			prompt.text = "战斗中，出口已封锁"
			prompt.add_theme_color_override("font_color", Color(1.0, 0.46, 0.20, 1.0))
		&"blocked_flagged":
			prompt.text = "该方向已标记为雷区"
			prompt.add_theme_color_override("font_color", Color(1.0, 0.58, 0.22, 1.0))
		&"blocked_hidden":
			prompt.text = "先拾取物资再撤离" if not String(nearby_door.get("prompt_text", "")).is_empty() else "先扫描该方向"
			prompt.add_theme_color_override("font_color", Color(0.94, 0.78, 0.34, 1.0))
		_:
			prompt.text = "道路不通"
			prompt.add_theme_color_override("font_color", Color(0.58, 0.62, 0.64, 1.0))


func _door_prompt_anchor_local(door: Dictionary) -> Vector2:
	var anchor := Vector2(door.get(
		"context_anchor_local",
		door.get("local_pos", Vector2(0.5, 0.5))
	))
	var direction := Vector2i((door.get("payload", {}) as Dictionary).get(
		"direction",
		Vector2i.ZERO
	))
	if direction.x != 0:
		anchor.y -= SIDE_DOOR_PROMPT_LIFT_LOCAL
	elif direction.y > 0:
		anchor.y -= SOUTH_DOOR_PROMPT_LIFT_LOCAL
	return anchor


func _door_projection_for_direction(direction: Vector2i) -> Dictionary:
	if direction == Vector2i.ZERO:
		return {}
	for door in door_projections:
		var payload: Dictionary = door.get("payload", {})
		if Vector2i(payload.get("direction", Vector2i.ZERO)) == direction:
			return door
	return {}


func _remove_missing_views(views: Dictionary, active_ids: Dictionary) -> void:
	for actor_id in views.keys():
		if active_ids.has(actor_id):
			continue
		var view := views[actor_id] as Node
		if view != null:
			view.queue_free()
		views.erase(actor_id)


func _rebuild_obstacle_projection() -> void:
	obstacle_descriptors.clear()
	logical_obstacles.clear()
	if b_room_view != null and b_room_view.visible:
		var b_room: Dictionary = world_projection.get("event_room", {})
		var generated_voxel := _uses_generated_room()
		var event_type := StringName(latest_room_snapshot.get("event_state", {}).get("event_type", ""))
		var rects := WorldObjectProjectionScript.room_solid_rects(room_type, event_type, generated_voxel)
		if generated_voxel and room_type == &"Chest":
			rects.append(Rect2(b_room.get("object_rect", Rect2())))
		var resolved := bool(b_room_view.call("debug_snapshot").get("model_loaded", false))
		for i in rects.size():
			var solid: Rect2 = rects[i]
			obstacle_descriptors.append({"obstacle_id": "B:%s:%d" % [room_key, i], "body_rect": solid, "visual_footprint": solid, "collision_enabled": resolved, "visual_visible": resolved, "model_resolved": resolved, "resolved_model_path": b_room.get("model_path", ""), "disable_reason": &"none" if resolved else &"model_unresolved"})
			if resolved:
				logical_obstacles.append(solid)
		world_projection["obstacle_descriptors"] = obstacle_descriptors.duplicate(true)
		return
	if room_type == &"Event" and not (world_projection.get("event_room", {}) as Dictionary).is_empty():
		var station = special_entities.get("event:%s" % room_key)
		if station != null:
			_append_interactable_obstacle_descriptor(station, true)
	for raw_occluder in (world_projection.get("occluders", []) as Array):
		if not raw_occluder is Dictionary:
			continue
		var occluder := raw_occluder as Dictionary
		var projection_id := String(occluder.get("projection_id", ""))
		var sprite := foreground_occluders.get(projection_id) as Sprite2D
		_append_texture_obstacle_descriptor(occluder, sprite, true)
	if room_type == &"Chest" and chest != null:
		_append_interactable_obstacle_descriptor(chest, true)
	for descriptor in obstacle_descriptors:
		if bool(descriptor.get("collision_enabled", false)):
			logical_obstacles.append(Rect2(descriptor.get("body_rect", Rect2())))
	world_projection["obstacle_descriptors"] = obstacle_descriptors.duplicate(true)


func _append_texture_obstacle_descriptor(
	source: Dictionary,
	sprite: Sprite2D,
	required_visual: bool
) -> void:
	var body_rect := Rect2(source.get("body_rect", Rect2()))
	var visual_rect := Rect2(source.get("visual_rect_local", body_rect))
	var texture := sprite.texture if sprite != null else null
	var texture_resolved := texture != null and texture.get_size().x > 0.0 and texture.get_size().y > 0.0
	var alpha := sprite.modulate.a * sprite.self_modulate.a if sprite != null else 0.0
	var visible := sprite != null and sprite.visible and alpha >= 0.25
	_append_obstacle_descriptor({
		"obstacle_id": String(source.get("projection_id", "obstacle:%s" % room_key)),
		"source_projection_id": String(source.get("projection_id", "")),
		"source_kind": StringName(source.get("interaction_kind", &"visual_occluder")),
		"room_type": room_type,
		"body_rect": body_rect,
		"visual_key": StringName(source.get("visual_key", &"runtime.missing")),
		"resolved_texture_path": texture.resource_path if texture != null else "",
		"resolved_texture_size": texture.get_size() if texture != null else Vector2.ZERO,
		"texture_resolved": texture_resolved,
		"visual_footprint": visual_rect,
		"visual_node_path": String(sprite.get_path()) if sprite != null else "",
		"visual_visible": visible,
		"visible_alpha": alpha,
		"fallback_visible": false,
		"required_visual": required_visual,
	})


func _append_interactable_obstacle_descriptor(entity, required_visual: bool) -> void:
	var snapshot: Dictionary = entity.build_snapshot()
	var resolution: Dictionary = snapshot.get("visual_resolution", {})
	var art_visual := entity.get_node_or_null("VisualRoot/ArtVisual") as CanvasItem
	var fallback := entity.get_node_or_null("VisualRoot/ProgramPlaceholder") as Polygon2D
	var fallback_visible := fallback != null and fallback.visible and fallback.color.a >= 0.25
	var alpha := 0.0
	var visual_node_path := ""
	if art_visual != null and art_visual.visible:
		alpha = art_visual.modulate.a * art_visual.self_modulate.a
		visual_node_path = String(art_visual.get_path())
	elif fallback_visible:
		alpha = fallback.color.a
		visual_node_path = String(fallback.get_path())
	_append_obstacle_descriptor({
		"obstacle_id": String(snapshot.get("projection_id", "obstacle:%s" % room_key)),
		"source_projection_id": String(snapshot.get("projection_id", "")),
		"source_kind": StringName(snapshot.get("interaction_kind", &"unknown")),
		"room_type": room_type,
		"body_rect": Rect2(snapshot.get("body_rect", Rect2())),
		"visual_key": StringName(snapshot.get("visual_key", &"runtime.missing")),
		"resolved_texture_path": String(resolution.get("resolved_texture_path", "")),
		"resolved_texture_size": Vector2(resolution.get("resolved_texture_size", Vector2.ZERO)),
		"texture_resolved": bool(resolution.get("texture_resolved", false)),
		"visual_footprint": Rect2(snapshot.get("visual_rect_local", snapshot.get("body_rect", Rect2()))),
		"visual_node_path": visual_node_path,
		"visual_visible": entity.has_visible_collision_correspondence(),
		"visible_alpha": alpha,
		"fallback_visible": fallback_visible,
		"required_visual": required_visual,
	})


func _append_obstacle_descriptor(values: Dictionary) -> void:
	var descriptor := values.duplicate(true)
	var body_rect := Rect2(descriptor.get("body_rect", Rect2()))
	var visual_footprint := Rect2(descriptor.get("visual_footprint", Rect2()))
	var body_area := maxf(0.0, body_rect.size.x) * maxf(0.0, body_rect.size.y)
	var intersection := body_rect.intersection(visual_footprint)
	var intersection_area := maxf(0.0, intersection.size.x) * maxf(0.0, intersection.size.y)
	var coverage_ratio := intersection_area / body_area if body_area > 0.0 else 0.0
	var center_inside := visual_footprint.has_point(body_rect.get_center())
	var visual_correspondence := (
		bool(descriptor.get("visual_visible", false))
		and float(descriptor.get("visible_alpha", 0.0)) >= 0.25
		and center_inside
		and coverage_ratio >= 0.90
		and (
			bool(descriptor.get("texture_resolved", false))
			or bool(descriptor.get("fallback_visible", false))
		)
	)
	descriptor["body_center_inside_visual"] = center_inside
	descriptor["visual_body_coverage_ratio"] = coverage_ratio
	descriptor["collision_enabled"] = visual_correspondence
	descriptor["disable_reason"] = &"none" if visual_correspondence else &"visible_correspondence_failed"
	obstacle_descriptors.append(descriptor)


func _obstacles_for_room(next_room_type: StringName) -> Array[Rect2]:
	# Legacy characterization helper for the combat arena contract. Production
	# movement consumes obstacle_descriptors, never anonymous room-type rects.
	match next_room_type:
		&"Monster":
			return CombatSimulationScript.production_arena_obstacles()
	return []


func _first_projection(objects: Array[Dictionary], kind: StringName) -> Dictionary:
	for projection in objects:
		if StringName(projection.get("interaction_kind", &"")) == kind:
			return projection
	return {}


func _dictionary_array(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if value is Array:
		for raw_value in value as Array:
			if raw_value is Dictionary:
				result.append((raw_value as Dictionary).duplicate(true))
	return result


func _safe_node_name(value: String) -> String:
	return value.replace("/", "_").replace(":", "_").replace(".", "_")


func _draw() -> void:
	var room_rect := G41RuntimeLayout.ROOM_RECT
	if mine_feedback_remaining > 0.0:
		var feedback_ratio := clampf(mine_feedback_remaining / MINE_FEEDBACK_DURATION, 0.0, 1.0)
		# This flash is presentation-only and remains clipped to the room plate.
		# Reduced motion keeps one static, low-intensity frame instead of pulsing.
		var feedback_alpha := 0.13 if Art24MotionSettingsScript.reduce_motion_enabled() else 0.20 * feedback_ratio
		draw_rect(room_rect, Color(0.72, 0.035, 0.02, feedback_alpha), true)
	# Collision rectangles are program-owned and remain active, but are not
	# production art. They are visible only behind an explicit debug setting.
	if bool(ProjectSettings.get_setting("application/run/show_g41_collision_debug", false)):
		for obstacle in logical_obstacles:
			var world_rect := Rect2(
				ActorViewScript.local_to_world(obstacle.position),
				G41RuntimeLayout.local_size_to_world(obstacle.size)
			)
			draw_rect(world_rect, Color(0.18, 0.22, 0.26, 0.58), true)
			draw_rect(world_rect, Color(0.55, 0.62, 0.68, 0.75), false, 2.0)
	for door in door_projections:
		_draw_door_projection(door)
	_draw_enemy_melee_geometry()
	_draw_z1_hazards()
	_draw_player_attack_geometry()
	for raw_laser in (combat_snapshot.get("lasers", []) as Array):
		if combat_art != null and combat_art.beams.has(String(raw_laser.get("owner_id", ""))):
			continue
		if not (raw_laser is Dictionary):
			continue
		var laser := raw_laser as Dictionary
		var origin := ActorViewScript.local_to_world(Vector2(laser.get("origin", Vector2.ZERO)))
		var direction := Vector2(laser.get("direction", Vector2.LEFT)).normalized()
		var endpoint := (
			ActorViewScript.local_to_world(Vector2(laser.get("endpoint", Vector2.ZERO)))
			if laser.has("endpoint")
			else _ray_endpoint_inside_room(origin, direction, room_rect)
		)
		var radius := maxf(0.0, float(laser.get("visual_radius", laser.get("radius", 0.0))))
		var radius_pixels := maxf(1.0, G41RuntimeLayout.local_size_to_world(Vector2(radius, radius)).x)
		var beam_width := radius_pixels * 2.0
		# Every stroke is derived from the authoritative radius. The outer stroke
		# is the damaging beam boundary; brighter inner strokes add material
		# contrast without implying a narrower safe lane.
		draw_line(origin, endpoint, Color(0.75, 0.02, 0.01, 0.24), beam_width, true)
		draw_line(origin, endpoint, Color(1.0, 0.10, 0.06, 0.84), maxf(2.0, beam_width * 0.46), true)
		draw_line(origin, endpoint, Color(1.0, 0.74, 0.42, 0.96), maxf(1.0, beam_width * 0.16), true)
		draw_circle(origin, radius_pixels, Color(1.0, 0.34, 0.12, 0.92))
		draw_circle(endpoint, radius_pixels, Color(0.92, 0.08, 0.035, 0.75))


func _draw_z1_hazards() -> void:
	for hazard: Dictionary in combat_snapshot.get("hazards", []):
		if hazard.get("behavior_id") in [&"field_slam", &"field_rush"]:
			_draw_rank_hazard(hazard)
		else:
			_draw_hostile_attack(hazard)
	if not hades_wake.is_empty() and hades_wake_elapsed > 0.0:
		_draw_hades_shear(Vector2(hades_wake["origin"]), Vector2(hades_wake["direction"]), float(hades_wake["half_angle"]),
			float(hades_wake["radius"]), 1.0, 0.80 * (1.0 - smoothstep(0.0, HADES_WAKE_SECONDS, hades_wake_elapsed)))
	for enemy: Dictionary in combat_snapshot.get("enemies", []):
		if String(enemy.get("repair_mode", "")).is_empty() or not enemy.has("repair_target"):
			continue
		var socket := ActorViewScript.local_to_world(Vector2(enemy["repair_target"]))
		var owner := ActorViewScript.local_to_world(Vector2(enemy.get("pos", Vector2.ZERO)))
		const MineInk := preload("res://scripts/presentation/voxel_a1/mine_hazard_ink.gd")
		var phase := 0.5 if Art24MotionSettingsScript.reduce_motion_enabled() else fposmod(float(combat_snapshot.get("tick", 0)) / 27.0, 1.0)
		draw_line(owner, socket, Color("#493733", 0.89), 4.0, true)
		MineInk.strip(self, MineInk.Row.CURRENT, owner, socket, 10.0, Color(0.69, 1.0, 0.74, 0.75))
		var spark := owner.lerp(socket, phase)
		AttackTextures.draw_strip(self, AttackTextures.FROST, spark.move_toward(owner, 32.0), spark, 10.0, Color(0.77, 1, 0.56))
		AttackTextures.draw_strip(self, AttackTextures.SHALE, socket - Vector2(13, 3), socket + Vector2(9, -2), 15.0, Color("#f7cd81"))


func _advance_hades_wake(delta: float, snapshot: Dictionary) -> void:
	if snapshot.get("encounter_id", "") != combat_snapshot.get("encounter_id", ""):
		hades_wake.clear()
		hades_wake_elapsed = 0.0
	for hazard: Dictionary in snapshot.get("hazards", []):
		if hazard.get("behavior_id") == &"field_sweep" and hazard.get("phase") == &"active":
			hades_wake = hazard.duplicate()
			hades_wake_elapsed = 0.0
			return
	if not hades_wake.is_empty():
		hades_wake_elapsed += delta
		if hades_wake_elapsed >= HADES_WAKE_SECONDS:
			hades_wake.clear()
			hades_wake_elapsed = 0.0
		queue_redraw()


func _draw_hostile_attack(hazard: Dictionary) -> void:
	const MineInk := preload("res://scripts/presentation/voxel_a1/mine_hazard_ink.gd")
	var id := StringName(hazard["behavior_id"])
	if id in [&"four_way_laser", &"live_cable"]:
		_draw_electrical_attack(hazard, id)
		return
	var active := StringName(hazard["phase"]) == &"active"
	var duration := float(hazard["active_seconds"] if active else hazard["warning_seconds"])
	var remaining := float(hazard["remaining"] if active else hazard["warning_remaining"])
	var progress := clampf(1.0 - remaining / maxf(0.01, duration), 0.0, 1.0)
	var at := Vector2(hazard["origin"])
	var axis := Vector2(hazard["direction"]).normalized()
	var still := Art24MotionSettingsScript.reduce_motion_enabled()
	match StringName(hazard["shape"]):
		&"line":
			_draw_hostile_line(at, Vector2(hazard["endpoint"]), float(hazard["half_width"]), id, progress, active)
		&"rectangle":
			var half := G41RuntimeLayout.local_size_to_world(Vector2(hazard["size"])) * 0.5
			MineInk.docket(self, ActorViewScript.local_to_world(at), half, progress, active, still)
		_:
			var radius := float(hazard.get("radius", 0.0))
			var inner := float(hazard.get("inner_radius", 0.0))
			var angle := float(hazard.get("half_angle", PI))
			if id == &"rookie_pulse":
				if not active:
					_draw_warning_disc(at, radius, progress)
					return
				var front := float(hazard.get("front", 0.0))
				radius = front + CombatSimulationScript.PULSE_HALF_WIDTH
				inner = maxf(0.0, front - CombatSimulationScript.PULSE_HALF_WIDTH)
			_draw_hostile_band(at, axis, angle, inner, radius, id, progress, active)
			if id == &"field_sweep" and active:
				_draw_hades_shear(at, axis, angle, radius, progress, 1.0)
			elif id == &"magnetic_pull" and not still and (active or progress > 0.42):
				_draw_magnetic_streams(at, _enemy_emitter(hazard, at), axis, angle, radius, progress, active)
			elif active and id in [&"aftershock", &"marked_jump", &"directional_guard", &"hit_counter", &"attack_echo"]:
				var ink := AttackTextures.SHALE if id != &"attack_echo" else AttackTextures.VIOLET
				_draw_ground_break(at, axis, angle, inner, radius, progress, ink)


func _draw_hades_shear(at: Vector2, axis: Vector2, half_angle: float, radius: float, time: float, opacity: float) -> void:
	var center := ActorViewScript.local_to_world(at)
	const MineInk := preload("res://scripts/presentation/voxel_a1/mine_hazard_ink.gd")
	var floor_rect := _hostile_floor_rect()
	var head := lerpf(0.61, 1.0, smoothstep(0.0, 0.82, time))
	var tail := maxf(0.0, head - lerpf(0.47, 0.77, time))
	var previous := PackedVector2Array()
	var previous_weight := 0.0
	const SEGMENTS := 21
	for i in range(SEGMENTS + 1):
		var phase := float(i) / SEGMENTS
		var angle := lerpf(half_angle, -half_angle, lerpf(tail, head, phase))
		var ray := axis.rotated(angle)
		var outer := MineInk.floor_end(center, _z1_hazard_endpoint(at, ray, radius), floor_rect)
		var width := (0.066 + 0.065 * sin(phase * PI)) * G41RuntimeLayout.ROOM_RECT.size.x
		var reach := center.distance_to(outer)
		var cuts := PackedVector2Array([outer, outer.move_toward(center, minf(width, reach * 0.80))])
		var weight := opacity * lerpf(0.33, 1.0, pow(phase, 0.74))
		if i > 0 and reach > 9.0 and center.distance_to(previous[1]) > 2.0 and previous[0].distance_to(outer) < 21.0 and absf((outer - previous[0]).cross(previous[1] - previous[0])) > 0.01:
			var u0 := float(i - 1) / SEGMENTS
			draw_polygon(PackedVector2Array([previous[0], cuts[0], cuts[1], previous[1]]),
				PackedColorArray([Color(1, 1, 1, previous_weight), Color(1, 1, 1, weight),
					Color(1, 1, 1, weight), Color(1, 1, 1, previous_weight)]),
				PackedVector2Array([Vector2(u0, 0), Vector2(phase, 0), Vector2(phase, 1), Vector2(u0, 1)]), AttackTextures.EMBER)
		previous = cuts
		previous_weight = weight


func _enemy_emitter(hazard: Dictionary, fallback: Vector2, axis: Vector2 = Vector2.ZERO) -> Vector2:
	if combat_art != null:
		var port: Vector2 = combat_art.emitter_picture(String(hazard.get("owner_id", "")), axis)
		if port.is_finite():
			return port
	return ActorViewScript.local_to_world(fallback)


func _draw_electrical_attack(hazard: Dictionary, behavior: StringName) -> void:
	var color := EnemyPalette.cue(behavior)
	var active := StringName(hazard["phase"]) == &"active"
	var duration := float(hazard["active_seconds"] if active else hazard["warning_seconds"])
	var left := float(hazard["remaining"] if active else hazard["warning_remaining"])
	var age := maxf(0.0, duration - left)
	var strength := smoothstep(0.0, 0.075, age + 0.012) * smoothstep(0.0, 0.16, left) if active else lerpf(0.31, 0.70, smoothstep(0.0, duration, age))
	var from := Vector2(hazard["origin"])
	var to := Vector2(hazard["endpoint"])
	if from.distance_squared_to(to) <= 0.000009:
		return
	var end := ActorViewScript.local_to_world(to)
	if behavior == &"four_way_laser":
		var direction := from.direction_to(to)
		var port := _enemy_emitter(hazard, from, direction)
		var offset := Vector2(direction.y, -direction.x).dot(Vector2(0.0, 0.5))
		var phase := age * (2.65 if active else 1.32) + direction.angle() / TAU
		# The elevated port feeds the floor. Never tilt the damaging lane toward the camera.
		var foot := ActorViewScript.local_to_world(from)
		var feed := foot.move_toward(end, minf(port.distance_to(foot), foot.distance_to(end) * 0.38))
		AttackTextures.draw_strip(self, AttackTextures.EMBER, port, feed, 12.0, Color(1, 1, 1, strength))
		_draw_current_arm(foot, end, float(hazard.get("half_width", CombatSimulationScript.LASER_RADIUS)), phase, strength, active, false, offset)
		return
	var owner_local := from.lerp(to, 0.5)
	for enemy: Dictionary in combat_snapshot.get("enemies", []):
		if enemy.get("enemy_id") == hazard.get("owner_id"):
			owner_local = Vector2(enemy["pos"])
			break
	var knot := Geometry2D.get_closest_point_to_segment(owner_local + Vector2(hazard["direction"]) * 0.15, from, to)
	var joint := ActorViewScript.local_to_world(knot)
	var start := ActorViewScript.local_to_world(from)
	var reel := _enemy_emitter(hazard, owner_local)
	var cable_width := 4.3
	var cable := PackedVector2Array()
	var side := reel.direction_to(joint).orthogonal()
	for i in range(10):
		var t := float(i) / 9.0
		var sag := sin(PI * t) * (7.0 + 2.9 * sin(age * 13.0))
		cable.append(reel.lerp(joint, t) + side * sag)
	draw_polyline(cable, Color("#352322"), cable_width + 2.2, true)
	draw_polyline(cable, Color("#885d4c", 0.95), cable_width * 0.68, true)
	var delivery := fposmod(age * (3.15 if active else 1.68), 1.0) * 9.0
	var index := mini(8, floori(delivery))
	var carrier := cable[index].lerp(cable[index + 1], delivery - index)
	draw_line(carrier, carrier.move_toward(cable[index + 1], 6.5), Color(color, strength), 2.4, true)
	var bracket := PackedVector2Array([joint + Vector2(0, -5), joint + Vector2(7, 0), joint + Vector2(0, 5), joint + Vector2(-7, 0)])
	draw_colored_polygon(bracket, Color("#59403a"))
	draw_line(joint - Vector2(3, 0), joint + Vector2(3, 0), Color(color, strength), 2.6, true)
	_draw_current_arm(joint, start, float(hazard.get("half_width", CombatSimulationScript.LASER_RADIUS)), age * 2.50 + 0.38, strength, active, true, -1.0)
	_draw_current_arm(joint, end, float(hazard.get("half_width", CombatSimulationScript.LASER_RADIUS)), age * 2.56, strength, active, true, 1.0)


func _draw_current_arm(start: Vector2, finish: Vector2, radius: float, phase: float, strength: float, active: bool, grounded: bool, handedness: float) -> void:
	const MineInk := preload("res://scripts/presentation/voxel_a1/mine_hazard_ink.gd")
	var floor_rect := _hostile_floor_rect()
	var end := MineInk.floor_end(start, finish, floor_rect)
	MineInk.current(self, start, end, phase, strength, active, grounded, handedness,
		radius * 2.0 * G41RuntimeLayout.ROOM_RECT.size.x, Art24MotionSettingsScript.reduce_motion_enabled())


func _draw_magnetic_streams(at: Vector2, collector: Vector2, axis: Vector2, angle: float, radius: float, time: float, active: bool) -> void:
	var center := ActorViewScript.local_to_world(at)
	for i in range(5):
		var ray := axis.rotated(lerpf(-angle * 0.78, angle * 0.78, float(i) * 0.25))
		const MineInk := preload("res://scripts/presentation/voxel_a1/mine_hazard_ink.gd")
		var edge := MineInk.floor_end(center, _z1_hazard_endpoint(at, ray, radius * 0.97), _hostile_floor_rect())
		var cycle := fposmod(time * 1.9 + absf(float(i) - 2.0) * 0.17, 1.0)
		var leading := lerpf(0.68, 0.12, cycle)
		var trailing := minf(0.99, leading + 0.45)
		var visibility := smoothstep(0.0, 0.16, cycle) * (1.0 - smoothstep(0.70, 1.0, cycle))
		var stripe := minf(31.0, center.distance_to(edge) * 0.19)
		var opacity := (0.84 if active else 0.40) * visibility
		AttackTextures.draw_strip(self, AttackTextures.VIOLET, collector.lerp(edge, trailing), collector.lerp(edge, leading), stripe,
			Color(0.90, 0.91, 0.97, opacity))


func _draw_ground_break(at: Vector2, axis: Vector2, angle: float, inner: float, radius: float, time: float, ink: Texture2D) -> void:
	if radius <= 0.008:
		return
	var center := ActorViewScript.local_to_world(at)
	var spread := 7 if angle >= PI - 0.01 else 5
	var opacity := 1.0 - smoothstep(0.35, 1.0, time)
	for i in spread:
		var ray := axis.rotated(lerpf(-angle, angle, (float(i) + 0.37) / spread))
		var reach := lerpf(maxf(inner, radius * 0.39), radius, minf(1.0, time * 1.6 + (i % 3) * 0.18))
		const MineInk := preload("res://scripts/presentation/voxel_a1/mine_hazard_ink.gd")
		var tip := MineInk.floor_end(center, _z1_hazard_endpoint(at, ray, reach), _hostile_floor_rect())
		var start := center.move_toward(tip, maxf(inner, reach - 0.085) * G41RuntimeLayout.ROOM_RECT.size.x)
		var width := minf(32.0 + (i % 3) * 5.0, center.distance_to(tip) * 0.46)
		AttackTextures.draw_strip(self, ink, start, tip, width, Color(1, 1, 1, opacity * 0.83))


func _hostile_floor_rect() -> Rect2:
	if b_room_view == null or not b_room_view.visible:
		return G41RuntimeLayout.ROOM_RECT
	# The closed door lanes still have a continuous projected wall cap. Allow
	# the player's center to reach the walkable front lip without painting the gate.
	var interior := WorldObjectProjectionScript.room_floor_interior()
	interior.size.y -= minf(WorldObjectProjectionScript.VOXEL_FRONT_PROP_INSET, 0.024)
	return Rect2(ActorViewScript.local_to_world(interior.position), G41RuntimeLayout.local_size_to_world(interior.size))


func _draw_hostile_line(from: Vector2, target: Vector2, radius: float, id: StringName, progress: float, active: bool) -> void:
	const MineInk := preload("res://scripts/presentation/voxel_a1/mine_hazard_ink.gd")
	var floor_rect := _hostile_floor_rect()
	# The simulation has already widened the cover by the attack radius.
	var start := ActorViewScript.local_to_world(from)
	var finish := ActorViewScript.local_to_world(target)
	MineInk.lane(self, id, start, finish, radius * G41RuntimeLayout.ROOM_RECT.size.x, progress, active,
		Art24MotionSettingsScript.reduce_motion_enabled(), floor_rect)


func _draw_warning_disc(center: Vector2, radius: float, progress: float) -> void:
	# Keep the boundary fixed; only the inner lip tracks time to contact.
	_draw_hostile_band(center, Vector2.RIGHT, PI, 0.0, radius, &"gel", progress, false)


func _draw_hostile_band(origin_local: Vector2, axis: Vector2, half_angle: float, inner: float, outer: float,
		id: StringName, progress: float, active: bool) -> void:
	const MineInk := preload("res://scripts/presentation/voxel_a1/mine_hazard_ink.gd")
	if outer <= 0.001 or outer <= inner:
		return
	var origin := ActorViewScript.local_to_world(origin_local)
	var angle := axis.angle()
	var count := 60 if half_angle >= PI - 0.01 else 28
	var outline := PackedVector2Array()
	var floor_rect := _hostile_floor_rect()
	outline.resize(count + 1)
	for i in range(count + 1):
		var ray := Vector2.from_angle(angle + lerpf(-half_angle, half_angle, float(i) / count))
		outline[i] = MineInk.floor_end(origin, _z1_hazard_endpoint(origin_local, ray, outer), floor_rect)
	var scale_px := G41RuntimeLayout.ROOM_RECT.size.x
	MineInk.band(self, origin, outline, inner * scale_px, outer * scale_px, id, progress, active,
		Art24MotionSettingsScript.reduce_motion_enabled())


func _draw_rank_hazard(hazard: Dictionary) -> void:
	var at := Vector2(hazard["origin"])
	var axis := Vector2(hazard["direction"]).normalized()
	var active := StringName(hazard["phase"]) == &"active"
	var attack_progress := clampf(1.0 - float(hazard["remaining"]) / float(hazard.get("active_seconds", 0.2)), 0.0, 1.0)
	var warning_progress := clampf(1.0 - float(hazard["warning_remaining"]) / float(hazard.get("warning_seconds", 0.8)), 0.0, 1.0)
	if hazard["behavior_id"] == &"field_rush":
		_draw_rush_warning(hazard, warning_progress, attack_progress if active else 0.0)
		return
	var release_fade := 1.0 - smoothstep(0.62, 1.0, attack_progress)
	var polygon := PackedVector2Array()
	match StringName(hazard["shape"]):
		&"line":
			var end := Vector2(hazard["endpoint"])
			if at.distance_squared_to(end) < 0.00001:
				return
			var wing := axis.orthogonal() * float(hazard["half_width"])
			for p: Vector2 in [at - wing, at.lerp(end, 0.83) - wing, end, at.lerp(end, 0.83) + wing, at + wing]:
				polygon.append(ActorViewScript.local_to_world(p))
		_:
			var radius := float(hazard["radius"])
			polygon = _clipped_radial_outline(at, radius, 32)
			if active:
				for i in range(9):
					var d := Vector2.from_angle(i * TAU / 9.0 + sin(i * 3.0) * 0.18)
					var stop := _z1_hazard_endpoint(at, d, radius * (0.58 + 0.42 * attack_progress))
					var local_end := (stop - G41RuntimeLayout.ROOM_RECT.position) / G41RuntimeLayout.ROOM_RECT.size
					_draw_rank_strip(at + d * radius * 0.11, local_end, d.orthogonal() * 0.026, RANK_CRACK_TEXTURE, Color(1, 0.92, 0.64, release_fade))
	if polygon.size() < 3:
		return
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for p: Vector2 in polygon:
		bounds = bounds.expand(p)
	var coords := PackedVector2Array()
	for p: Vector2 in polygon:
		coords.append((p - bounds.position) / bounds.size.max(Vector2.ONE))
	var tint := Color(1.0, 0.66, 0.29, lerpf(0.13, 0.28, warning_progress) if not active else 0.30 * (1.0 - smoothstep(0.0, 0.68, attack_progress)))
	draw_polygon(polygon, PackedColorArray([tint]), coords, RANK_WARNING_TEXTURE)
	if hazard.get("behavior_id") == &"field_slam":
		_draw_belly_pressure(ActorViewScript.local_to_world(at), polygon, warning_progress, release_fade if active else 1.0)


# The stomp pushes an amber lip across the stones. Only its inner folds move.
# Every outer vertex comes from the same cover-clipped outline as the hazard.
func _draw_belly_pressure(center: Vector2, rim: PackedVector2Array, progress: float, opacity: float) -> void:
	if opacity <= 0.001:
		return
	var still := Art24MotionSettingsScript.reduce_motion_enabled()
	var press := 0.69 if still else smoothstep(0.18, 0.97, progress)
	var wobble := 0.0 if still else sin(progress * TAU * 1.5) * (1.0 - press)
	var wing := 0.18 + press * 0.16 + wobble * 0.03
	var ink := Color(Color("#893c21"), 0.23 * opacity)
	var outline := rim.duplicate()
	outline.append(rim[0])
	draw_polyline(outline, Color(Color("#642d1b"), 0.46 * opacity), 3.0, true)
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		if absf((a - center).cross(b - center)) < 0.01:
			continue
		var da := 0.78 + sin(float(i) * TAU * 5.0 / rim.size()) * 0.19
		var db := 0.78 + sin(float(i + 1) * TAU * 5.0 / rim.size()) * 0.19
		var ca := a.lerp(center, wing * da)
		var cb := b.lerp(center, wing * db)
		var edge := Color("#e38637").lerp(Color("#ffd272"), 0.28 * da + 0.60 * press)
		edge.a = (0.54 + 0.33 * press) * opacity
		draw_polygon(PackedVector2Array([ca, a, b, cb]), PackedColorArray([ink, edge, edge, ink]))
	var glint := Color("#ffbd52").lerp(Color("#ffe395"), press)
	glint.a = (0.52 + 0.40 * press) * opacity
	draw_polyline(outline, glint, lerpf(1.15, 2.45, press), true)


func _draw_rush_warning(hazard: Dictionary, warning_progress: float, attack_progress: float) -> void:
	var opacity := 1.0 - smoothstep(0.0, 0.27, attack_progress)
	if opacity <= 0.001:
		return
	var floor_bounds := WorldObjectProjectionScript.room_floor_interior()
	if b_room_view != null and b_room_view.visible:
		# The front wall cap projects over the floor in the voxel room plate.
		floor_bounds.size.y -= WorldObjectProjectionScript.VOXEL_FRONT_PROP_INSET
	var from := Vector2(hazard["origin"])
	var to := Vector2(hazard["endpoint"])
	# The simulated endpoint already accounts for cover and the charge width.
	# Clip the centerline to the visible ground too, especially at door mouths.
	var entry := CombatSimulationScript.first_rect_hit_fraction(from, to, [floor_bounds])
	var exit := CombatSimulationScript.first_rect_hit_fraction(to, from, [floor_bounds])
	if entry + exit >= 1.0:
		return
	var start := ActorViewScript.local_to_world(from.lerp(to, entry))
	var finish := ActorViewScript.local_to_world(from.lerp(to, 1.0 - exit))
	var length := start.distance_to(finish)
	if length < 1.0:
		return
	var forward := start.direction_to(finish)
	var side := forward.orthogonal()
	var width := G41RuntimeLayout.local_size_to_world(Vector2.ONE * float(hazard["half_width"])).x
	var inset := minf(width * 0.18, length * 0.16)
	var lane := PackedVector2Array([
		start - side * (width - inset), start + forward * inset - side * width,
		finish - forward * inset - side * width, finish - side * (width - inset),
		finish + side * (width - inset), finish - forward * inset + side * width,
		start + forward * inset + side * width, start + side * (width - inset),
	])
	var upper := ActorViewScript.local_to_world(floor_bounds.position)
	var lower := ActorViewScript.local_to_world(floor_bounds.end)
	var floor_outline := PackedVector2Array([upper, Vector2(lower.x, upper.y), lower, Vector2(upper.x, lower.y)])
	var clipped := Geometry2D.intersect_polygons(lane, floor_outline)
	if clipped.is_empty() or clipped[0].size() < 3:
		return
	var area: PackedVector2Array = clipped[0]
	var still := Art24MotionSettingsScript.reduce_motion_enabled()
	var ready := 0.46 if still else smoothstep(0.40, 0.99, warning_progress)
	draw_colored_polygon(area, Color(Color("#93391d"), opacity * lerpf(0.24, 0.39, ready)))
	var uv := PackedVector2Array()
	for point in area:
		var along := (point - start).dot(forward) / length
		var across := 0.5 + (point - start).dot(side) / (2.0 * width)
		uv.append(Vector2(across, along))
	draw_polygon(area, PackedColorArray([Color(1.0, 0.69, 0.37, 0.34 * opacity)]), uv, RANK_WARNING_TEXTURE)
	area.append(area[0])
	draw_polyline(area, Color(Color("#54251d"), opacity * 0.66), 4.0, true)
	draw_polyline(area, Color(Color("#ff9c45"), opacity * lerpf(0.72, 0.98, ready)), 2.4, true)
	var world_floor := Rect2(upper, lower - upper).grow(0.001)
	for sign_value: float in [-1.0, 1.0]:
		var rail := side * sign_value * (width - 0.8)
		var sweep := 0.49 if still else lerpf(0.10, 0.78, warning_progress)
		var glint := PackedVector2Array([
			(start.lerp(finish, sweep) + rail).clamp(upper, lower),
			(start.lerp(finish, sweep + 0.08) + rail - side * sign_value * 2.3).clamp(upper, lower),
			(start.lerp(finish, sweep + 0.17) + rail).clamp(upper, lower),
		])
		if absf((glint[1] - glint[0]).cross(glint[2] - glint[0])) > 0.001:
			draw_polygon(glint, PackedColorArray([
				Color(Color("#ff803f"), 0.02),
				Color(Color("#ffe3ad"), opacity * lerpf(0.70, 1.0, ready)),
				Color(Color("#ff8c56"), 0.05),
			]))
	var marker_count := 3 if length >= 98.0 else (2 if length >= 57.0 else 1)
	for index in marker_count:
		var progress := float(index + 1) / float(marker_count + 1)
		var center := start.lerp(finish, progress)
		var tip := center + forward * minf(width * 0.31, length * 0.09)
		var half_span := width * 0.56
		var left := center - side * half_span
		var right := center + side * half_span
		if not (world_floor.has_point(left) and world_floor.has_point(right) and world_floor.has_point(tip)):
			continue
		var sweep := 1.0 - smoothstep(0.0, 0.36, absf(warning_progress - progress))
		var emphasis := ready if still else maxf(ready * 0.55, sweep * 0.72)
		# Broad, folded bow waves replace the flat HUD arrows. Their lit
		# edges still point toward the simulation's clipped endpoint.
		var heel := center - forward * minf(width * 0.18, length * 0.05)
		var root := Color(Color("#8d3f1f"), 0.22 * opacity)
		var ridge := Color(Color("#ffc25a"), opacity * lerpf(0.55, 1.0, emphasis))
		var point := Color(Color("#ffe5a0"), opacity * lerpf(0.65, 1.0, emphasis))
		draw_polygon(PackedVector2Array([left, tip, heel]), PackedColorArray([ridge, point, root]))
		draw_polygon(PackedVector2Array([right, tip, heel]), PackedColorArray([ridge.darkened(0.24), point, root]))
		draw_polyline(PackedVector2Array([left, tip, right]), ridge, 1.65 + 0.85 * emphasis, true)
		var fleck := center - forward * minf(9.0, length * 0.06) + side * width * (0.72 if index % 2 == 0 else -0.72)
		if world_floor.has_point(fleck) and world_floor.has_point(fleck + forward * 4.0):
			draw_line(fleck, fleck + forward * 4.0, Color(Color("#ffbf7f"), opacity * (0.28 + 0.58 * emphasis)), 2.2, true)
	var cap := finish - forward * minf(width * 0.26, length * 0.12)
	var cap_width := side * width * 0.53
	draw_line((cap - cap_width).clamp(upper, lower), (cap + cap_width).clamp(upper, lower),
		Color(Color("#ffe1b1"), opacity * lerpf(0.44, 1.0, ready)), 2.5, true)


func _draw_rank_strip(a: Vector2, b: Vector2, offset: Vector2, tex: Texture2D, tint: Color) -> void:
	if a.distance_squared_to(b) <= 0.00001:
		return
	var quad := PackedVector2Array()
	for p: Vector2 in [a - offset, b - offset, b + offset, a + offset]:
		quad.append(ActorViewScript.local_to_world(p))
	draw_polygon(quad, PackedColorArray([tint]), PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]), tex)


func _z1_hazard_endpoint(origin_local: Vector2, direction: Vector2, distance: float) -> Vector2:
	var fraction := 1.0
	for obstacle: Rect2 in logical_obstacles:
		fraction = minf(fraction, _segment_rect_hit_fraction(origin_local, origin_local + direction * distance, obstacle))
	var endpoint := ActorViewScript.local_to_world(origin_local + direction * distance * fraction)
	return endpoint.clamp(G41RuntimeLayout.ROOM_RECT.position, G41RuntimeLayout.ROOM_RECT.end)


func _draw_door_projection(door: Dictionary) -> void:
	var body_rect: Rect2 = door.get("body_rect", Rect2())
	var direction_i := Vector2i((door.get("payload", {}) as Dictionary).get("direction", Vector2i.ZERO))
	if direction_i == Vector2i.ZERO:
		return
	var state := StringName(door.get("visual_state", &"blocked_out_of_bounds"))
	if state == &"available" and drill_direction_colors.has(direction_i):
		_draw_drill_arrow(body_rect.get_center(), direction_i, drill_direction_colors[direction_i])
	if state == &"available" and direction_i != nearby_available_door:
		return
	var direction := Vector2(direction_i).normalized()
	var tangent := Vector2(-direction.y, direction.x)
	var anchor := body_rect.get_center()
	if b_room_view != null and b_room_view.visible:
		# Boundary gates already have solid ironwork. Put actionable cues on the landing.
		if state == &"blocked_out_of_bounds":
			return
		anchor = anchor.clamp(Vector2(0.145, 0.175), Vector2(0.855, 0.835))
	var center := ActorViewScript.local_to_world(anchor)
	var body_size := G41RuntimeLayout.local_size_to_world(body_rect.size)
	var half_span := (body_size.x if absf(tangent.x) > 0.5 else body_size.y) * 0.5
	var from := center - tangent * half_span
	var to := center + tangent * half_span
	match state:
		&"available":
			_draw_available_door_cue(center, from, to, direction, tangent)
		&"combat_restricted":
			# The admitted texture child on the doorway owns the lock state.
			pass
		&"blocked_flagged":
			_draw_blocked_door_cue(center, from, to, direction, tangent, Color(0.96, 0.42, 0.20, 0.92), &"flagged")
		&"blocked_hidden":
			_draw_blocked_door_cue(center, from, to, direction, tangent, Color(0.86, 0.68, 0.24, 0.84), &"hidden")
		&"blocked_out_of_bounds":
			_draw_blocked_door_cue(center, from, to, direction, tangent, Color(0.34, 0.38, 0.39, 0.82), &"boundary")


func _draw_drill_arrow(local_center: Vector2, direction_i: Vector2i, tint: Color) -> void:
	var direction := Vector2(direction_i)
	var cross := Vector2(-direction.y, direction.x)
	var anchor := ActorViewScript.local_to_world(local_center) - direction * 26.0
	var still := Art24MotionSettingsScript.reduce_motion_enabled()
	for index in range(3):
		var timing := 1.0 if still else smoothstep(0.0, 0.38, drill_guide_elapsed - index * 0.16)
		var point := anchor - direction * (2 - index) * 9.0
		var edge := PackedVector2Array([
			point + cross * 7.0 - direction * 3.0,
			point + direction * 4.0,
			point - cross * 7.0 - direction * 3.0,
			point - cross * 7.0 - direction * 6.0,
			point,
			point + cross * 7.0 - direction * 6.0,
		])
		draw_colored_polygon(edge, Color(tint, timing * (0.55 + index * 0.12)))


func _draw_available_door_cue(center: Vector2, from: Vector2, to: Vector2, direction: Vector2, tangent: Vector2) -> void:
	var color := Color(0.24, 0.88, 0.68, 0.94)
	var shadow := Color(0.015, 0.08, 0.065, 0.90)
	draw_line(from, to, shadow, 6.0, true)
	draw_line(from, to, color, 2.4, true)
	for endpoint in [from, to]:
		draw_line(endpoint, endpoint - direction * 9.0, shadow, 5.0, true)
		draw_line(endpoint, endpoint - direction * 9.0, color, 2.0, true)
	var arrow_center := center + direction * 8.0
	var arrow := PackedVector2Array([
		arrow_center + direction * 7.0,
		arrow_center - direction * 4.0 + tangent * 5.0,
		arrow_center - direction * 4.0 - tangent * 5.0,
	])
	draw_colored_polygon(arrow, color)


func _draw_blocked_door_cue(
	center: Vector2,
	from: Vector2,
	to: Vector2,
	direction: Vector2,
	tangent: Vector2,
	color: Color,
	kind: StringName
) -> void:
	var shadow := Color(0.025, 0.025, 0.02, 0.90)
	draw_line(from, to, shadow, 7.0, true)
	if kind == &"hidden":
		var segment := (to - from) / 5.0
		for index in range(0, 5, 2):
			draw_line(from + segment * index, from + segment * (index + 1), color, 2.6, true)
	else:
		draw_line(from, to, color, 2.8, true)
	if kind == &"flagged":
		draw_line(center - tangent * 7.0 - direction * 7.0, center + tangent * 7.0 + direction * 7.0, shadow, 6.0, true)
		draw_line(center + tangent * 7.0 - direction * 7.0, center - tangent * 7.0 + direction * 7.0, shadow, 6.0, true)
		draw_line(center - tangent * 7.0 - direction * 7.0, center + tangent * 7.0 + direction * 7.0, color, 2.4, true)
		draw_line(center + tangent * 7.0 - direction * 7.0, center - tangent * 7.0 + direction * 7.0, color, 2.4, true)
	elif kind == &"hidden":
		var diamond := PackedVector2Array([
			center + direction * 7.0,
			center + tangent * 7.0,
			center - direction * 7.0,
			center - tangent * 7.0,
			center + direction * 7.0,
		])
		draw_polyline(diamond, color, 2.2, true)
		draw_circle(center, 1.8, color)
	else:
		draw_line(from - direction * 5.0, to - direction * 5.0, color.darkened(0.28), 2.2, true)


func _ray_endpoint_inside_room(origin: Vector2, direction: Vector2, room_rect: Rect2) -> Vector2:
	var closest_distance := INF
	if absf(direction.x) > 0.0001:
		for boundary_x in [room_rect.position.x, room_rect.end.x]:
			var distance_x: float = (boundary_x - origin.x) / direction.x
			if distance_x <= 0.0:
				continue
			var y_at_boundary := origin.y + direction.y * distance_x
			if y_at_boundary >= room_rect.position.y and y_at_boundary <= room_rect.end.y:
				closest_distance = minf(closest_distance, distance_x)
	if absf(direction.y) > 0.0001:
		for boundary_y in [room_rect.position.y, room_rect.end.y]:
			var distance_y: float = (boundary_y - origin.y) / direction.y
			if distance_y <= 0.0:
				continue
			var x_at_boundary := origin.x + direction.x * distance_y
			if x_at_boundary >= room_rect.position.x and x_at_boundary <= room_rect.end.x:
				closest_distance = minf(closest_distance, distance_y)
	if is_inf(closest_distance):
		return origin
	return origin + direction * closest_distance


func _draw_player_attack_geometry() -> void:
	# Ground reflection of the blade, kept inside the simulation's visible arc.
	# The classic renderer already draws its own masked slash.
	if combat_art == null:
		return
	var geometry: Dictionary = combat_snapshot.get("player_attack_geometry", {})
	if geometry.get("shape") != &"sector" or not geometry.get("visible", false):
		return
	const MineInk := preload("res://scripts/presentation/voxel_a1/mine_hazard_ink.gd")
	const Edge := preload("res://scripts/presentation/voxel_a1/axe_pressure.gd")
	var segments: Array = geometry.get("occlusion_samples", [])
	if segments.size() < 2:
		return
	var center := ActorViewScript.local_to_world(Vector2(geometry.origin))
	var floor_rect := _hostile_floor_rect()
	if not floor_rect.has_point(center):
		return
	var rim := PackedVector2Array()
	for sample: Dictionary in segments:
		var end := ActorViewScript.local_to_world(Vector2(sample.endpoint))
		rim.append(MineInk.floor_end(center, end, floor_rect))
	var live: bool = geometry.phase == &"attack_active"
	var still := Art24MotionSettingsScript.reduce_motion_enabled()
	var phase := 0.48 if still else clampf(float(_combat_slash_frame(combat_snapshot, geometry)) / 5.0, 0.0, 1.0)
	Edge.burnish(get_canvas_item(), center, rim, live, phase)


func _player_attack_arc_world_points(geometry: Dictionary) -> PackedVector2Array:
	var authored_points: Array = geometry.get("visible_arc_points", [])
	var result := PackedVector2Array()
	if not authored_points.is_empty():
		for raw_point in authored_points:
			if raw_point is Vector2:
				result.append(ActorViewScript.local_to_world(raw_point))
		return result

	# Compatibility for hand-authored snapshots in older focused runners. The
	# production simulation always supplies visibility-clipped points.
	var origin := ActorViewScript.local_to_world(Vector2(geometry.get("origin", Vector2.ZERO)))
	var facing := Vector2(geometry.get("facing", Vector2.RIGHT)).normalized()
	if facing.length_squared() <= 0.000001:
		facing = Vector2.RIGHT
	var half_angle := maxf(0.0, float(geometry.get("half_angle_radians", PI / 3.0)))
	var range_local := maxf(0.0, float(geometry.get("range", 0.0)))
	var range_pixels := G41RuntimeLayout.local_size_to_world(Vector2(range_local, range_local)).x
	var facing_angle := facing.angle()
	for index in range(21):
		var ratio := float(index) / 20.0
		result.append(
			origin
			+ Vector2.from_angle(facing_angle + lerpf(-half_angle, half_angle, ratio)) * range_pixels
		)
	return result


func _draw_enemy_melee_geometry() -> void:
	for raw_enemy in (combat_snapshot.get("enemies", []) as Array):
		if not raw_enemy is Dictionary:
			continue
		var enemy := raw_enemy as Dictionary
		if not String(enemy.get("behavior_id", "")).is_empty() and String(enemy.get("behavior_id", "")) != "aftershock":
			continue
		var state := StringName(enemy.get("state", &"idle"))
		if state not in [&"warning", &"active"]:
			continue
		var radius_local := maxf(0.0, float(enemy.get("warning_radius", enemy.get("attack_radius", 0.0))))
		if radius_local <= 0.0:
			continue
		var center_local := Vector2(enemy.get("pos", Vector2.ZERO))
		if state == &"warning":
			var profile := RookieCatalog.definition(StringName(enemy.get("monster_type", &"slime")))
			var seconds := maxf(0.01, float(profile.get("warning_seconds", 0.5)))
			_draw_warning_disc(center_local, radius_local, clampf(1.0 - float(enemy.get("state_timer", 0.0)) / seconds, 0.0, 1.0))
		else:
			var profile := RookieCatalog.definition(StringName(enemy.get("monster_type", &"slime")))
			var duration := maxf(0.01, float(profile.get("active_seconds", 0.2)))
			var time := clampf(1.0 - float(enemy.get("state_timer", 0.0)) / duration, 0.0, 1.0)
			_draw_hostile_band(center_local, Vector2.RIGHT, PI, 0.0, radius_local, &"gel", time, true)


func _clipped_radial_outline(center: Vector2, radius: float, segment_count: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for sample in _clipped_radial_samples(center, radius, segment_count):
		points.append(Vector2((sample as Dictionary).get("world_point", Vector2.ZERO)))
	return points


func _clipped_radial_samples(center: Vector2, radius: float, segment_count: int) -> Array[Dictionary]:
	var samples: Array[Dictionary] = []
	for index in range(maxi(3, segment_count)):
		var direction := Vector2.from_angle(TAU * float(index) / float(maxi(3, segment_count)))
		var endpoint := center + direction * radius
		var hit_fraction := 1.0
		for obstacle in logical_obstacles:
			hit_fraction = minf(
				hit_fraction,
				_segment_rect_hit_fraction(center, endpoint, obstacle)
			)
		samples.append({
			"world_point": ActorViewScript.local_to_world(center.lerp(endpoint, hit_fraction)),
			"blocked": hit_fraction < 1.0 - 0.00001,
		})
	return samples


func _segment_rect_hit_fraction(start: Vector2, finish: Vector2, rect: Rect2) -> float:
	var delta := finish - start
	var entry := 0.0
	var exit := 1.0
	for raw_slab in [
		Vector3(-delta.x, start.x - rect.position.x, 0.0),
		Vector3(delta.x, rect.end.x - start.x, 0.0),
		Vector3(-delta.y, start.y - rect.position.y, 0.0),
		Vector3(delta.y, rect.end.y - start.y, 0.0),
	]:
		var slab := raw_slab as Vector3
		var p: float = slab.x
		var q: float = slab.y
		if absf(p) <= 0.000001:
			if q < 0.0:
				return 1.0
			continue
		var ratio: float = q / p
		if p < 0.0:
			entry = maxf(entry, ratio)
		else:
			exit = minf(exit, ratio)
		if entry > exit:
			return 1.0
	if entry < 0.0 or entry > 1.0:
		return 1.0
	return clampf(entry, 0.0, 1.0)


func _has_visible_combat_geometry(snapshot: Dictionary) -> bool:
	if not (snapshot.get("hazards", []) as Array).is_empty():
		return true
	var attack: Dictionary = snapshot.get("player_attack_geometry", {})
	if not attack.is_empty() and bool(attack.get("visible", false)):
		return true
	if not (snapshot.get("lasers", []) as Array).is_empty():
		return true
	for raw_enemy in (snapshot.get("enemies", []) as Array):
		if not raw_enemy is Dictionary:
			continue
		var enemy := raw_enemy as Dictionary
		if not String(enemy.get("repair_mode", "")).is_empty():
			return true
		var state := StringName(enemy.get("state", &"idle"))
		if state in [&"warning", &"active"]:
			return true
	return false
