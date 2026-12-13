extends SceneTree
## Exercise floor placement through the same public projection used by pickups.
const WorldObjects := preload("res://scripts/gameplay/runtime/g41_world_object_projection.gd")
const Ledger := preload("res://scripts/core/run/run_asset_ledger.gd")
const Codec := preload("res://scripts/core/run/run_state_snapshot.gd")
const ROOM := Vector2i(1, 1)

var checks := 0
var errors: Array[String] = []


func _initialize() -> void:
	var ledger := Ledger.new()
	ledger.setup({"run_id": "floor_qa"})
	var origin := Vector2(0.675, 0.305)
	var floor_item := ledger.create_item_instance({
		"item_id": "ore", "instance_id": "trophy", "weight": 1, "floor_origin": origin
	}, &"room_floor", ROOM)
	var at := _point(floor_item)
	_check(at.distance_to(origin) < 0.035, "defeat above altar must leave a nearby trophy")
	_check(at.y <= 0.305, "dropping at the altar rim must preserve player clearance")
	var saved := Codec.pack_checkpoint({"floor": ledger.get_room_floor_items(ROOM)})
	var restored := Codec.unpack_checkpoint(saved)
	_check(restored.get("ok", false) and _point(restored.state.floor[0]) == at, "checkpoint must preserve projection")
	for i in 12:
		var copy := floor_item.duplicate(true)
		copy.instance_id = str(i)
		_check(at == _point(copy), "cosmetic id must not relocate a combat drop")
	for p in [Vector2(0.64, 0.336), Vector2(0.80, 0.80), Vector2(0.11, 0.50), Vector2(0.341, 0.647), Vector2(0.24, 0.51)]:
		var copy := floor_item.duplicate(true)
		copy.floor_origin = p
		var target := _point(copy)
		_check(WorldObjects._is_clear_loot_position(target, WorldObjects.room_solid_rects(&"Monster")), "projected on a solid")
		_check(target.distance_to(p) <= WorldObjects.GROUND_INTERACTION_RADIUS, "origin exceeded pickup reach")
	var legacy := floor_item.duplicate(true)
	legacy.erase("floor_origin")
	var original := _point(legacy)
	for invalid in [Vector2.INF, Vector2(-1, 3), "unknown", null]:
		legacy.floor_origin = invalid
		_check(_point(legacy) == original, "invalid anchor should use stable fallback")
	for foot in [Vector2(0.5, 0.5), Vector2(0.49, 0.65), Vector2(0.405, 0.52), Vector2(0.19, 0.73), Vector2(0.5, 0.25)]:
		var bag := Ledger.new()
		bag.setup({"run_id": "feet"})
		bag.create_item_instance({"item_id":"spare", "instance_id":"bag", "weight":2}, &"inventory", ROOM)
		var drop := bag.drop_inventory_item("bag", ROOM, foot)
		for kind in [&"Chest", &"Normal", &"Monster"]:
			var lifted: Dictionary = WorldObjects.build({"current_room":kind, "room_floor_items":[drop.item]})
			var body: Rect2 = lifted.world_objects[0].body_rect
			var obstacle := body.grow(G41RuntimeLayout.PLAYER_BODY_RADIUS)
			if kind == &"Chest" and obstacle.has_point(foot):
				continue
			if not WorldObjects._is_clear_loot_position(foot, WorldObjects.room_solid_rects(kind, &"", true)):
				continue
			var spot: Vector2 = lifted.world_objects.back().local_pos
			_check(spot.distance_to(foot) <= WorldObjects.GROUND_INTERACTION_RADIUS, "bag out of reach")
			_check(spot.distance_to(foot) >= 0.062, "manual drop hidden by player's feet")
			_check(kind != &"Chest" or not obstacle.has_point(spot), "bag inside chest")
		var reclaimed := bag.pickup_ground_item("bag", ROOM)
		_check(not reclaimed.item.has("floor_origin") and not reclaimed.item.has("floor_manual"), "manual origin survived pickup")
	var other := ledger.create_item_instance({"item_id": "spare", "instance_id": "spare", "weight": 1}, &"inventory", ROOM)
	var reject := ledger.replace_ground_item_with_inventory_item("trophy", "spare", Vector2i(1, 0))
	_check(not reject.ok and _point(ledger.get_room_floor_items(ROOM)[0]) == at, "wrong room must leave loot in place")
	var swapped := ledger.replace_ground_item_with_inventory_item("trophy", other.instance_id, ROOM)
	_check(swapped.ok and not swapped.item.has("floor_origin"), "swapped trophy retained stale position")
	_check(swapped.ok and _point(swapped.dropped_item) == at, "replacement should take over its spot")
	var picked := ledger.pickup_ground_item("spare", ROOM)
	_check(picked.ok and not picked.item.has("floor_origin"), "floor origin escaped into inventory")
	if not errors.is_empty():
		for message in errors:
			push_error(message)
	print("RECOVERY_FLOOR=", "PASS" if errors.is_empty() else "FAIL", " checks=", checks, " failures=", errors.size())
	quit(0 if errors.is_empty() else 1)


func _point(item: Dictionary) -> Vector2:
	var snapshot := {"position": ROOM, "current_room": &"Monster", "room_floor_items": [item]}
	return WorldObjects.build(snapshot).world_objects[0].local_pos


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok and not errors.has(label):
		errors.append(label)

