extends SceneTree

const Room := preload("res://scripts/gameplay/runtime/g41_room_runtime_view.gd")
const WorldObjects := preload("res://scripts/gameplay/runtime/g41_world_object_projection.gd")
var failed := PackedStringArray()
var picked := PackedStringArray()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var room := Room.new()
	root.add_child(room)
	var objects: Array[Dictionary] = []
	for idx in range(3):
		var descriptor := WorldObjects._ground_loot_projection({"instance_id":str(idx), "item_id":"con_ration",
			"display_name":"回收物%d" % idx, "weight":4, "rarity":"tier_1"}, &"Normal", {})
		var pos := Vector2(0.45 + idx * 0.05, 0.5)
		descriptor.local_pos = pos
		descriptor.context_anchor_local = pos
		objects.append(descriptor)
	room._sync_ground_loot(objects, false)
	room.latest_room_snapshot = {"backpack_remaining":100}
	var popup := room.context_popup
	popup.pickup_requested.connect(func(id: String): picked.append(id))
	for index in [2, 0, 1]:
		var pos := Vector2(objects[index].local_pos)
		room._update_focus(pos, 0.25)
		await process_frame
		if popup.context_items.size() < 2 or room.focused_interaction_id != str(index):
			failed.append("invalid near cluster " + room.focused_interaction_id)
			continue
		var first := str(popup.context_items[0].instance_id)
		if first != str(index):
			failed.append("row " + first + " disagrees with focused " + str(index))
		picked.clear()
		if not room.activate_pickup_at(pos) or picked != PackedStringArray([first]):
			failed.append("G must pick the first visible item exactly once")
	picked.clear()
	if room.activate_pickup_at(Vector2(0.18,0.18)) or not picked.is_empty():
		failed.append("must respect strict radius")
	# A player drop is never the same object as a supply in an open chest.
	var loose := {"instance_id":"loose", "item_id":"con_ration", "weight":4, "floor_origin":Vector2(0.23,0.5)}
	var stored := {"instance_id":"stored", "item_id":"con_ration", "weight":4}
	var snapshot := {"position":Vector2i.ONE, "current_room":&"Chest", "room_floor_items":[loose, stored],
		"search_state_data":{"searched":true}, "backpack_remaining":100}
	room.configure_room(snapshot)
	room._update_focus(Vector2(0.23,0.5), 0.25)
	if room.ground_loot_entities.size() != 1 or room.world_projection.chest_contents != [stored]:
		failed.append("loose drop was moved inside the chest")
	picked.clear()
	if not room.activate_pickup_at(Vector2(0.23,0.5)) or picked != PackedStringArray(["loose"]):
		failed.append("loose item not reachable away from the chest")
	room._update_focus(Vector2(0.63,0.55), 0.25)
	picked.clear()
	if not room.activate_pickup_at(Vector2(0.63,0.55)) or picked != PackedStringArray(["stored"]):
		failed.append("chest must never reach across the room")
	snapshot.room_floor_items = [loose]
	loose.floor_origin = Vector2(0.405, 0.48)
	for opened in [true,false]:
		snapshot.search_state_data.searched = opened
		room.configure_room(snapshot)
		room._update_focus(Vector2(0.39,0.5), 0.25)
		picked.clear()
		if not room.activate_pickup_at(Vector2(0.39,0.5)) or picked != PackedStringArray(["loose"]):
			failed.append("empty or unopened chest stole a nearby drop")
		if not room.world_projection.chest_contents.is_empty() or popup.context_kind != &"ground_loot":
			failed.append("focused popup must match G")
	picked.clear()
	room.set_context_ui_suppressed(true)
	if room.activate_pickup_at(Vector2(0.5,0.5)) or not picked.is_empty():
		failed.append("modal must suppress interaction")
	room.queue_free()
	await process_frame
	for reason in failed: printerr(reason)
	print("RECOVERY_CLUSTER=", "PASS" if failed.is_empty() else "FAIL")
	quit(0 if failed.is_empty() else 1)
