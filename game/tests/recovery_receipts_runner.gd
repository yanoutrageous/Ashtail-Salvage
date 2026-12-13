extends SceneTree

const Progress := preload("res://scripts/core/progression/m7_progression_service.gd")
const Surface := preload("res://scripts/ui/run_surface/run_surface_model.gd")
const Receipt := preload("res://scripts/ui/result/result_presentation_model.gd")
const RECOVERY := "commission_recover_supply"

var checks := 0
var errors := 0


func _initialize() -> void:
	var vest := {"instance_id": "w1", "item_id": "eq_old_vest", "item_type": "equipment"}
	var tool := {"instance_id": "w2", "item_id": "eq_edge_opener", "item_type": "equipment"}
	var second_vest := vest.duplicate()
	second_vest.instance_id = "found"
	var relic := {"instance_id": "r1", "item_id": "col_12", "item_type": "collection"}
	var meal := {"instance_id": "snack", "item_type": "consumable"}
	var owned := [vest, tool]
	_check_departure(vest, relic)
	var start := {"selected_objective_id": RECOVERY, "selected_equipment_items": owned, "selected_consumable_items": [meal]}
	_trip(start, [], [], 0)
	_trip(start, [], owned, 0)
	_trip(start, [vest, tool, meal], [], 0)
	_trip(start, [vest, relic, meal], [tool], 1)
	_trip(start, [relic], [relic, second_vest, tool], 2)
	_trip(start, [second_vest, relic, meal], owned, 2)
	_trip(start, [second_vest, relic, meal, {"item_type": "collection", "instance_id": "r2"}], owned, 3)
	_trip({"selected_objective_id": RECOVERY, "selected_equipment_ids": ["w1", "w2"]}, [vest, second_vest], [tool], 1)
	_trip({"selected_objective_id": RECOVERY}, [{"item_type": "collection"}, {"item_type": "collection"}], [], 2)
	var sent := {"event_item_delivery": {"delivered": [tool]}}
	_check(Progress._recovered_items({}, sent, false, false, true) == [tool], "legacy delivery")
	sent["warehouse_items"] = [tool, relic]
	_check(Progress._recovered_items({}, sent, false, false, true) == [tool, relic], "abandon kept both")
	sent["warehouse_items"] = []
	_check(Progress._recovered_items({}, sent, false, false, true).is_empty(), "empty manifest explicit")
	_check(not Progress._commission_completed("commission_route_survey", {}, {}, owned, {}, []), "other metric")
	print("RECOVERY_RECEIPTS %s checks=%d failures=%d" % ["PASS" if not errors else "FAIL", checks, errors])
	quit(1 if errors else 0)


func _check_departure(vest: Dictionary, relic: Dictionary) -> void:
	var snack := {"item_id": "food", "can_consume": true, "instance_id": "a"}
	var second := snack.duplicate()
	second.instance_id = "b"
	var bag := [relic, snack, second]
	var sample := {"inventory_items": bag, "equipped_items": [vest, relic], "mode": &"standard"}
	var before := var_to_bytes(sample)
	var rows := Surface.extract_carried_item_models(sample)
	_check(rows.size() == 3, "duplicate equipped item or split stack")
	var bank := 0
	var lost := 0
	for row in rows:
		if row.get("destination") == &"warehouse":
			bank += row.quantity
		if row.get("destination") == &"clear":
			lost += row.quantity
	_check(bank == 2 and lost == 2, "confirmation must omit both consumables from warehouse count")
	_check(Surface.extract_manifest_heading(rows, 0) == "随身物资入仓 2 件　·　清除 2 件", "misleading default manifest")
	var choice := Surface.extract_carried_item_models(sample, [snack])
	_check(choice.size() == 4, "eligible and ineligible supplies stacked")
	_check(Surface.extract_manifest_heading(choice, 1) == "默认入仓 2 件　·　另可选留最多 1 件补给　·　清除 1 件", "partial retention")
	_check(var_to_bytes(sample) == before, "confirmation mutated inventory")
	sample.mode = &"tutorial"
	for row in Surface.extract_carried_item_models(sample):
		_check(row.get("destination") == &"training", "training grants no items")


func _trip(start: Dictionary, bag: Array, equipped: Array, found: int) -> void:
	var all_items := bag + equipped
	var displayed := "%d/2" % mini(found, 2)
	var snapshot := {
		"run_start_config": start, "inventory_items": bag, "equipped_items": equipped,
		"outcome": "Extracted", "persistence_state": &"committed",
		"settlement": {"outcome": "success", "warehouse_lite": all_items},
		"meta_progress_commit": {"m7_progression_delta": {"commission_id": RECOVERY, "commission_completed": found >= 2}},
	}
	var before := snapshot.duplicate(true)
	_check(Surface._commission_progress_line(snapshot).contains(displayed), "HUD " + displayed)
	_check(Surface.extract_modal_text(snapshot).contains(displayed), "beacon " + displayed)
	_check(Progress._commission_completed(RECOVERY, snapshot, snapshot.settlement, all_items, {}, []) == (found >= 2), "credit " + displayed)
	var message: String = Receipt.build(snapshot).reason_text
	_check(message.contains(displayed if found < 2 else "交付 %d 件" % found), "receipt " + displayed + " was " + message)
	_check(snapshot == before, "inventory and settlement are read-only")


func _check(condition: bool, note: String) -> void:
	checks += 1
	if not condition:
		errors += 1
		push_error(note)

