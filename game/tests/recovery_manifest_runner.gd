extends SceneTree

const Surface = preload("res://scripts/ui/run_surface/run_surface_model.gd")

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	var scene = main.get_node("RunScene")
	for i in 8:
		await process_frame
	var snapshot := {"mode": &"standard", "phase": &"confirm_extract", "black_coin": 64, "protocol_level": 1,
		"equipment_used": 8, "equipment_capacity": 100, "backpack_used": 95, "backpack_capacity": 100, "inventory_items": []}
	for i in 18:
		snapshot.inventory_items.append({"instance_id": str(i), "item_id": "col_%02d" % (i+1), "item_type": "collection", "weight": 4})
	var tape := {"instance_id": "a", "item_id": "con_tape_roll", "item_type": "consumable"}
	var other := tape.duplicate()
	other.instance_id = "b"
	snapshot.inventory_items.append_array([tape,other])
	for scale in [1.0,1.25,1.5]:
		scene.set_ui_scale_factor(scale)
		for i in 3:
			await process_frame
		scene._set_gameplay_visible(true)
		scene.ui_shell.hide()
		scene.run_overlay_root.show()
		scene._show_extract_panel(snapshot)
		for i in 8:
			await process_frame
		_check(scene.extract_body_label.get_line_count() <= 4, "stranded weight unit")
		var scroll: ScrollContainer = scene.extract_items_scroll
		var bar := scroll.get_v_scroll_bar()
		var rows := scroll.find_children("ExtractItemDestination","Label",true,false)
		_check(rows.size() == 19 and bar.visible and scene.extract_panel.is_visible_in_tree(), "missing long list")
		for label: Label in rows:
			_check(label.get_global_rect().end.x <= bar.global_position.x, "destination behind scrollbar")
			_check(label.get_line_count() == 1, "wrapped destination")
			_check(label.size.x >= label.get_minimum_size().x, "too narrow")
		scroll.scroll_vertical = 100000
		for i in 4:
			await process_frame
		_check(scene.extract_items_box.get_global_rect().end.y <= scroll.get_global_rect().end.y + 1.0, "last line hidden")
		_check(scene.extract_confirm_button.get_global_rect().end.y <= float(root.size.y), "button outside window")
		scene._pop_runtime_modal(&"extract_confirm")
	main.queue_free()
	for i in 5:
		await process_frame
	print("RECOVERY_MANIFEST ", "PASS" if failures == 0 else "FAIL", " checks=", checks, " errors=", failures)
	quit(1 if failures > 0 else 0)

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 5:
			push_error(note)

