extends SceneTree

const Shell := preload("res://scripts/ui/deploy_prep/deploy_prep_shell.gd")
const Catalog := preload("res://scripts/core/content/m7_content_catalog.gd")

var failures: Array[String] = []
var launches: Array[Dictionary] = []
var transactions: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var page := Shell.new()
	root.add_child(page)
	page.build({}, {"meta_progress_summary": {"unlocked_map_ids": []}})
	page.set_reduced_motion_enabled(true)
	page.deploy_start_intent_requested.connect(func(intent: Dictionary) -> void: launches.append(intent))
	page.meta_action_requested.connect(func(request: Dictionary) -> void: transactions.append(request))
	await process_frame
	var routes = page.map_split_view
	var original: Dictionary = page.current_model.config.duplicate(true)
	var previews: Array[Texture2D] = []
	for id in [&"5x5", &"7x7", &"10x10", &"13x13"]:
		await _click(routes.scale_buttons[id])
		var preview: Texture2D = routes.detail_artwork.texture
		_check(preview != null and not previews.has(preview), "missing or reused preview at %s" % id)
		if preview != null:
			previews.append(preview)
			var surface := preview.get_image()
			if surface != null and not surface.is_empty():
				var used := surface.get_used_rect()
				_check(used.has_area() and Rect2i(1, 1, 206, 164).encloses(used), "cutaway clipped at %s" % id)
	_check(not routes.select_action_button.visible and routes.select_action_button.disabled, "locked preview can be adopted")
	_check(page.current_model.config == original and launches.is_empty(), "preview changed the draft")
	for scale in [1.0, 1.25, 1.5]:
		page.set_ui_scale_factor(scale)
		await process_frame
		for key in routes.metric_values:
			var value: Label = routes.metric_values[key]
			var caption: Label = routes.metric_captions[key]
			_check(not value.get_rect().intersects(caption.get_rect()), "overlapping metric %s at %s" % [key, scale])
	await _click(page.tab_buttons[&"objective"])
	await _key(KEY_DOWN)
	_check(root.gui_get_focus_owner() == page.detail_body_scroll, "tutorial commission tab trapped Down")
	page.show_tab(&"loadout")
	_check(page.current_model.run_start_config.selected_consumable_ids.is_empty(), "training uses warehouse supplies")
	for row in page.current_model.selection_rows:
		_check(row.title != "回收补给箱" and row.detail_kind != &"loadout_item", "formal manifest shown in training")
	page.queue_free()
	await process_frame

	var items := []
	for id in ["eq_goggles", "con_ration", "con_ration", "col_01", "col_01"]:
		var item := Catalog.item_definition(id)
		item["instance_id"] = "test_%d" % items.size()
		items.append(item)
	page = Shell.new()
	root.add_child(page)
	page.build({}, {"meta_progress_summary": {
		"gold": 100, "profile_level": 9, "unlocked_map_ids": ["classic_7x7_simple"],
		"warehouse_items": items,
		"shop_catalog": [
			{"item_id": "con_ration", "price": 10, "unlocked": true},
			{"item_id": "eq_goggles", "price": 20, "unlocked": false},
		],
	}})
	page.deploy_start_intent_requested.connect(func(intent: Dictionary) -> void: launches.append(intent))
	page.meta_action_requested.connect(func(request: Dictionary) -> void: transactions.append(request))
	page.set_ui_scale_factor(1.0)
	page.set_reduced_motion_enabled(true)
	routes = page.map_split_view
	await _click(routes.scale_buttons[&"5x5"])
	await _click(routes.select_action_button)
	await _click(routes.scale_buttons[&"7x7"])
	await _click(routes.select_action_button)
	_check(root.gui_get_focus_owner() == routes.difficulty_buttons[&"classic_7x7_simple"], "map adoption returned focus to a different scale")
	page.show_tab(&"claim")
	await _click(page.filter_buttons[&"claim_locked"])
	_check(page.detail_title_label.text == items[0].display_name and page.detail_primary_action_button.disabled, "locked filter left a purchase active")
	page.detail_primary_action_button.pressed.emit()
	_check(transactions.is_empty(), "locked stock emitted a purchase")
	await _click(page.filter_buttons[&"claim_purchase"])
	_check(page.detail_title_label.text == items[1].display_name and not page.detail_primary_action_button.disabled, "purchase filter left the locked target visible")
	page.show_tab(&"warehouse")
	await process_frame
	await _click(page.filter_buttons[&"warehouse_consumable"])
	_check(page.detail_title_label.text == items[1].display_name, "filter left the old equipment target visible")
	await _click(page.card_views[0].quantity_plus_button)
	_check(page.get_selected_instance_ids().selected_consumable_ids == ["test_1"], "one click did not carry exactly one")
	_check(root.gui_get_focus_owner() == page.card_views[0].quantity_plus_button, "quantity change dropped keyboard focus")
	await _key(KEY_ENTER)
	_check(page.get_selected_instance_ids().selected_consumable_ids == ["test_1", "test_2"], "Enter did not carry the second instance")
	page.show_tab(&"loadout")
	page._on_card_pressed(&"loadout_consumable:test_1")
	await _click(page.detail_primary_action_button)
	_check(page.get_selected_instance_ids().selected_consumable_ids == ["test_2"], "manifest removed the wrong instance")
	page.show_tab(&"warehouse")
	await _click(page.detail_primary_action_button)
	_check(page.get_selected_instance_ids().selected_consumable_ids.is_empty(), "detail added the first instance back")
	await _click(page.filter_buttons[&"warehouse_special"])
	_check(page.card_views.is_empty() and not page.detail_primary_action_button.visible, "empty filter retained a live action")
	await _click(page.filter_buttons[&"warehouse_collectible"])
	_check(page.detail_gold_panel.visible and page.detail_primary_action_button.text == "出售", "stale sale or wallet")
	page.card_views[0].quantity_delta_requested.emit(page.card_views[0].card_id, 1)
	_check(transactions.is_empty() and not page.current_model.config.has("sell_confirm_pending_instance_id"), "hidden stepper armed a sale")
	await _click(page.detail_primary_action_button)
	await _click(page.detail_primary_action_button, true)
	_check(page.detail_primary_action_button.text == "确认出售" and transactions.is_empty(), "double-click confirmed a sale")
	await _click(page.warehouse_batch_entry_button)
	_check(root.gui_get_focus_owner() == page.warehouse_batch_select_all_button, "entering batch mode lost focus")
	await _click(page.warehouse_batch_select_all_button)
	await _click(page.card_views[0].focus_button())
	_check(page.get_warehouse_batch_snapshot().selected_count == 1, "checked stack click did not remove one")
	await _click(page.card_views[0].focus_button())
	_check(page.get_warehouse_batch_snapshot().selected_count == 0, "checked stack click added an unselected item")
	await _click(page.warehouse_batch_select_all_button)
	await _click(page.detail_primary_action_button)
	_check(page.warehouse_batch_modal_layer.visible, "no batch confirmation")
	await _click(page.primary_action_button)
	await _click(page.warehouse_batch_clear_button)
	_check(page.get_warehouse_batch_snapshot().selected_count == 2, "confirmation leaked a selection change")
	_check(launches.is_empty() and transactions.is_empty(), "confirmation leaked input")
	await _click(page.warehouse_batch_modal_cancel_button)
	await _click(page.detail_secondary_action_button)
	_check(page.detail_primary_action_button.text == "出售", "batch mode retained a single-sale confirmation")
	page.show_tab(&"map")
	routes = page.map_split_view
	await _click(routes.scale_buttons[&"5x5"])
	await _click(page.primary_action_button)
	_check(launches.size() == 1 and page.current_model.run_start_config.map_config_id == "classic_7x7_simple", "preview replaced destination")
	var active := page.current_snapshot.duplicate(true)
	active["run_active"] = true
	active["run_start_config"] = page.current_model.run_start_config
	page.apply_snapshot(active)
	await process_frame
	_check(page.primary_action_button.text == "继续探索" and not page.summary_message_label.visible, "resume kept a stale launch status")
	await _click(page.tab_buttons[&"claim"])
	await _click(page.filter_buttons[&"claim_purchase"])
	_check(page.current_model.selected_card_detail.get("affordable", false), "expected sufficient funds in active-run fixture")
	_check(page.detail_primary_action_button.disabled and page.card_views[0].state_label.text == "探索中", "active run mistaken for insufficient gold")
	await _click(page.detail_primary_action_button)
	_check(transactions.is_empty(), "active run allowed a purchase")
	await _click(page.cancel_action_button)
	await _click(page.primary_action_button)
	_check(page.modal_layer.visible and launches.size() == 1, "abandon confirmation leaked a continue")
	await _key(KEY_ESCAPE)
	_check(not page.modal_layer.visible and page.primary_action_button.text == "继续探索", "Escape abandoned the running map")
	page.queue_free()
	await process_frame
	for failure in failures:
		printerr("RECOVERY_PREP=FAIL ", failure)
	if failures.is_empty():
		print("RECOVERY_PREP=PASS preview training filter quantity focus modal departure")
	quit(0 if failures.is_empty() else 1)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await process_frame


func _click(target: Control, double_click := false) -> void:
	await process_frame
	var at := target.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.double_click = double_click and down
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await process_frame


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
