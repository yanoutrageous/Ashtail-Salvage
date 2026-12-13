extends SceneTree

const Bag := preload("res://scripts/ui/inventory/inventory_panel.gd")
const Copy := preload("res://scripts/ui/shell/run_ui_view_model.gd")
var failures := PackedStringArray()
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var bag := Bag.new()
	root.add_child(bag)
	var ration := {"instance_id":"one", "display_name":"压缩饼", "item_type":"consumable", "weight":4,
		"short_description":"恢复10点生命。", "rarity":"tier_1", "can_consume":true,
		"effect_kind":"heal", "effect_amount":10, "icon_path":"res://assets/ui/art25/content/long_term/item/con_ration.png"}
	var snapshot := {"hp":100, "max_hp":100, "inventory_items":[ration], "equipment_used":4, "equipment_capacity":100, "backpack_capacity":100}
	for size in [Vector2i(960,540), Vector2i(1280,720), Vector2i(1920,1080)]:
		root.size = size
		for factor in [1.0, 1.5]:
			var label := str(size) + "@" + str(factor)
			bag.apply_layout_profile({"actual_viewport_size":size, "is_low_resolution":size.x<=1280, "is_high_resolution":size.x>=1920, "ui_scale_factor":factor})
			bag.apply_snapshot(snapshot)
			bag.show_panel()
			for i in 5: await process_frame
			_check(not bag.last_result_label.visible, label + " stale feedback on open")
			_check(bag.get_global_rect().end.x <= size.x + 1.0 and bag.get_global_rect().end.y < size.y, label + " exceeds screen " + str(bag.get_global_rect()))
			_check(bag.tooltip_label.text.contains("恢复10点生命") and bag.tooltip_label.text.find("恢复",bag.tooltip_label.text.find("恢复")+1)<0, label + " duplicated or missing heal")
			_check(bag.detail_scroll.size.y + 1.0 >= bag.tooltip_label.size.y, label + " ordinary effect needs scrolling")
			_check(bag.item_scroll.size.x + 1.0 >= bag.item_list.size.x, label + " actions clipped")
			bag.show_command_result({"accepted":false,"message":"Use blocked: healing_condition_not_met."})
			_check(bag.last_result_label.text.contains("生命已满"), label + " generic reason")
			bag.show_command_result({"ok":true, "action_result":{"status":"dropped","item":ration}})
			_check(bag.last_result_label.text.contains("压缩饼") and bag.last_result_label.text.contains("拾取"),label + " lost drop context")
			bag.hide_panel()
	_check(Copy.reason_label("same_status_active").contains("生效"), "stacking denial")
	_check(Copy.reason_label("no_exchange_gain").contains("黑币"), "zero trade")
	_check(Copy.reason_label("no_pressure_or_cleanse_benefit").contains("压力"), "no benefit")
	bag.queue_free()
	await process_frame
	for failure in failures:
		printerr("BAG: ",failure)
	print("RECOVERY_BAG=", "PASS" if failures.is_empty() else "FAIL", " checks=",checks)
	quit(0 if failures.is_empty() else 1)


func _check(condition: bool, why: String) -> void:
	checks += 1
	if not condition:
		failures.append(why)
