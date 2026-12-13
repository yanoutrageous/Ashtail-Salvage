extends SceneTree
## Landing and door dressing may only project the public state of this room.
const View := preload("res://scripts/gameplay/runtime/g41_room_runtime_view.gd")
const Room := preload("res://scripts/presentation/B/B_event_room_view.gd")

var checks := 0
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(pass_check: bool, message: String) -> void:
	checks += 1
	if not pass_check:
		errors += 1
		push_error(message)


func _run() -> void:
	var world := View.new()
	var source := {"current_room": &"Normal", "position": Vector2i(0, 0), "search_state_data": {"reason": "spawn"}}
	var landing := world._voxel_room_entry([], source)
	source.search_state_data.reason = "searchable"
	var room := world._voxel_room_entry([], source)
	source.search_state_data.reason = "searched"
	var empty := world._voxel_room_entry([], source)
	_expect(room.geometry_key == empty.geometry_key, "search changed the room's architecture")
	_expect(landing.geometry_key != room.geometry_key, "starting cell reuses a plain room")
	for property in ["room_type", "props", "wall_rects", "interaction_pos", "units", "object_rect"]:
		_expect(landing[property] == room[property], "altered collision " + property)
	var drill := {"run_start_config": {"run_origin": TutorialMapCatalog.FIRST_RECOVERY_ORIGIN},
		"width": 3, "height": 2, "run_active": true, "mode": &"tutorial"}
	for cell in [Vector2i.ZERO, Vector2i(2, 0), Vector2i(1, 1)]:
		drill.position = cell
		for picked_up in [false, true]:
			drill.first_recovery_picked_up = picked_up
			for door in G41WorldObjectProjection.build(drill).doors:
				var target: Vector2i = door.payload.target
				if target == Vector2i(0, 1):
					_expect(door.visual_state != &"available", "green path into hazard")
				if target == Vector2i(2, 1):
					_expect((door.visual_state == &"available") == picked_up, "beacon door ignores pickup")
					_expect(picked_up or "拾取" in door.prompt_text, "no reason for locked gate")
	drill.mode = &"formal"
	drill.first_recovery_picked_up = false
	for door in G41WorldObjectProjection.build(drill).doors:
		if door.payload.direction == Vector2i.RIGHT:
			_expect(door.visual_state == &"available", "unexpected restriction in formal run")
	world.free()
	var view := Room.new()
	root.add_child(view)
	for description in [landing, room, landing]:
		view.configure(description)
		var seal := view.model.get_node_or_null("Turntable") as MeshInstance3D
		_expect((seal != null) == (description == landing), "landing seal missing or stale")
		if seal != null:
			_expect(seal.get_aabb().end.y < 0.16, "inlay should sit flush")
		var source_vertices := 0
		for mesh: MeshInstance3D in view.model.get_children():
			source_vertices += mesh.mesh.surface_get_array_len(0)
		_expect(source_vertices < 150000, "room exceeds geometry budget")
		for side in ["north", "east", "west", "south"]:
			var light := view.model.get_node_or_null("Signal_" + side) as MeshInstance3D
			_expect(light != null and not light.visible, "door marked before any observations " + side)
			if light == null:
				continue
			for state in [&"available", &"blocked_flagged", &"blocked_out_of_bounds", &"available", &"combat_restricted", &"blocked_hidden"]:
				view.apply_snapshot({}, [{"orientation": side, "visual_state": state}])
				_expect(light.visible == (state == &"available"), "gate mismatch " + side + "/" + state)
	view.queue_free()
	await process_frame
	await process_frame
	print("RECOVERY_ROOM=%s checks=%d errors=%d" % ["PASS" if errors == 0 else "FAIL", checks, errors])
	quit(0 if errors == 0 else 1)

