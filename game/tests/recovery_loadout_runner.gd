extends SceneTree

const Config := preload("res://scripts/ui/deploy_prep/deploy_config.gd")
const Model := preload("res://scripts/ui/deploy_prep/deploy_prep_model.gd")
const Shell := preload("res://scripts/ui/deploy_prep/deploy_prep_shell.gd")
const Start := preload("res://scripts/core/run/run_start_config.gd")
const Items := preload("res://scripts/core/content/z2_item_catalog.gd")
const Offer := preload("res://scripts/core/progression/z2_opening_offer.gd")
const Runtime := preload("res://scripts/core/run/run_runtime_controller.gd")
const GEAR := ["eq_edge_opener", "eq_recovery_bag", "eq_old_vest", "eq_debris_brow_guard"]
const BATTERY := "con_red_battery"
const PATCH := "con_hard_shell_patch"
const POWDER := "con_range_powder"

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_test_talents()
	_test_discount_limit()
	for effect in Offer.IDS + [""]:
		_test_cold_departure(effect, true)
	_test_cold_departure("forced_cash", false)
	await _test_controls()
	print("RECOVERY_LOADOUT=%s checks=%d failures=%s" % ["PASS" if failures.is_empty() else "FAIL", checks, failures])
	quit(0 if failures.is_empty() else 1)


func _meta(last_talent: int) -> Dictionary:
	var meta := {
		"ruleset_id": "z2", "z2_progression_version": 1, "profile_level": 17, "tutorial_completed": true,
		"talent_flags": [], "talent_earned": 1800, "talent_spent": 0, "warehouse_items": [],
	}
	for node in Z2TalentCatalog.definitions().slice(0, last_talent):
		meta.talent_flags.append(node.talent_id)
		meta.talent_spent += node.cost
	meta["talent_points"] = meta.talent_earned - meta.talent_spent
	for id in GEAR + [BATTERY, PATCH, POWDER]:
		meta.warehouse_items.append(_item(id, id))
	return meta


func _item(id: String, instance: String) -> Dictionary:
	var item := Items.definition(id)
	item["instance_id"] = instance
	return item


func _add(config: Dictionary, id: String) -> Dictionary:
	var result := Config.apply_card_action(config, &"warehouse", StringName("m3r_" + id))
	_check(result.changed, "rejected " + id)
	return result.config


func _test_talents() -> void:
	for tier in [1, 14, 33]:
		var meta := _meta(tier)
		var original: Array = meta.warehouse_items.duplicate(true)
		var config := Config.default_config(1, meta)
		var cap := 100 if tier == 1 else 103
		var bag := 110 if tier == 1 else (115 if tier == 14 else 125)
		var used := 36 if tier == 33 else 40
		_check(config.equipment_capacity == cap, "empty draft cap %d" % tier)
		for id in GEAR + [BATTERY, PATCH]:
			config = _add(config, id)
		config = Config.refresh_from_meta(config, meta)
		_check(config.equipment_used == used and config.equipment_capacity == cap, "refresh weight %d" % tier)
		_check(config.bag_used == 0 and config.bag_limit == bag and config.backpack_capacity == bag, "independent loot %d" % tier)
		_check(meta.warehouse_items == original and config.warehouse_lite.groups.consumable[0].weight == 5, "warehouse changed")
		var model := Model.model_with_config(Model.build(), config, &"")
		model = Model.model_with_tab(model, &"loadout", &"all", &"loadout_capacity")
		var ratio := "%d / %d" % [used, cap]
		_check(model.detail_projection.subtitle == ratio and model.detail_projection.facts[1].value == str(cap - used), "capacity detail %d" % tier)
		for part in ["ticket", "overview", "config"]:
			_check(ratio in str(model.summary_projection[part]), "summary %s %d" % [part, tier])
		var authorized := Start.authorize_with_meta(model.run_start_config, meta)
		_check(authorized.ok and authorized.config.equipment_used == used and authorized.config.equipment_capacity == cap, "admission %d" % tier)
		var ledger := RunAssetLedger.new()
		ledger.setup(authorized.config)
		_check(ledger.get_equipment_used() == used and ledger.equipment_capacity == cap and ledger.backpack_capacity == bag, "ledger %d" % tier)
		_check(ledger.item_instances.size() == 6, "carry-in lost an instance")
		if tier == 33:
			var supply: Dictionary = config.selected_consumable_items.front()
			_check(supply.weight == 3 and supply.get("base_weight") == 5, "frozen base weight")
			_check(_add(config, POWDER).equipment_used == 37, "minimum consumable weight")
			var rows := Model.model_with_tab(model, &"warehouse", &"warehouse_consumable")
			_check(rows.detail_projection.weight == 3 and rows.selected_card_detail.raw_item.weight == 5, "warehouse preview")
			_check(model.selection_rows.any(func(row): return row.get("item_id") == PATCH and row.weight == 4), "manifest item weight")
			_check(not Config.config_validity(config).can_start, "pending opening bypassed")
			_check(Config.with_active_run_config(config, authorized.config).equipment_used == 36, "resume reduced twice")
			meta["profile_id"] = "test"
			meta["z2_opening_offer"] = {"offer_key": "test:opening:0", "status": "selected", "selected": "forced_cash"}
			model = Model.refresh_from_snapshot(model, {"meta_progress_summary": meta})
			_check("强制变现" in model.detail_projection.description and model.config.bag_limit == bag, "temporary capacity not explained")


func _test_discount_limit() -> void:
	var meta := _meta(33)
	for i in range(6):
		meta.warehouse_items.append(_item("con_waiver_medicine", "med_%d" % i))
	meta.warehouse_items.append(_item(POWDER, "second_powder"))
	var config := Config.default_config(1, meta)
	for id in GEAR:
		config = _add(config, id)
	for i in range(6):
		config = _add(config, "med_%d" % i)
	# Raw 117, carried 29 + 6 × 12 + 2 × 1.
	config = _add(_add(config, POWDER), "second_powder")
	var payload := Config.build_run_start_config(Config.refresh_from_meta(config, meta))
	_check(payload.equipment_used == 103 and Start.validate(payload).ok, "discounted load at the limit")
	var auth := Start.authorize_with_meta(payload, meta)
	_check(auth.ok and auth.config.equipment_used == 103, "discounted admission")
	var locked := Config.with_active_run_config(config, auth.config)
	_check(not Config.adjust_warehouse_stack_quantity(locked, [POWDER], -1).changed, "active stack changed")


func _test_cold_departure(effect: String, equipped: bool) -> void:
	var meta := _meta(33)
	meta.merge({"profile_id": "test", "run_count": 0, "gold": 500})
	var offer := Offer.execute(meta, "prepare", {"request_id": "prepare"})
	for i in range(10):
		if effect.is_empty() or effect in offer.offer.candidates:
			break
		offer = Offer.execute(offer.meta, "refresh", {"request_id": "refresh%d" % i, "offer_id": offer.offer.offer_id})
	var choice := Offer.execute(offer.meta, "skip" if effect.is_empty() else "choose", {
		"request_id": "choice", "offer_id": offer.offer.offer_id, "effect_id": effect,
	})
	_check(choice.ok, "opening offer " + effect)
	var config := Config.default_config(1, choice.meta)
	config.seed_value = 1813557878827
	if equipped:
		for id in GEAR + [BATTERY, PATCH]:
			config = _add(config, id)
	var auth := Start.authorize_with_meta(Config.build_run_start_config(config), choice.meta)
	_check(auth.ok, "opening admission " + effect)
	var runtime := Runtime.new()
	_check(runtime.capture_authoritative_state().context.components.asset_ledger == null, "expected cold departure")
	var result: Dictionary = runtime.command_bus.dispatch(&"start_standard_run", {"run_start_config": auth.config})
	var label := "%s equipped=%s" % [effect, equipped]
	_check(result.get("ok", false) and runtime.context.run_active, "cold start " + label)
	if result.get("ok", false):
		var status: Dictionary = runtime.context.get_status_snapshot()
		var bag := 125 if equipped else 115
		_check(config.bag_limit == bag and runtime.context.seed_value == config.seed_value, "same starting conditions " + label)
		_check(runtime.context.z1_event_flags.z2_opening.selected == effect, "opening selection " + label)
		_check(status.equipment_used == (36 if equipped else 0) and status.equipment_capacity == 103, "shared load " + label)
		if effect == "forced_cash":
			bag = 175 if equipped else 161
		_check(status.backpack_capacity == bag, "loot capacity " + label)
		if effect == "forced_cash" and equipped:
			_test_cash_threshold(runtime)
	runtime.command_bus.runtime_controller = null
	runtime.command_bus.room_resolver.bind_runtime_controller(null)
	runtime.in_run_runtime.bind(null)


func _test_cash_threshold(runtime: RunRuntimeController) -> void:
	var ledger: RunAssetLedger = runtime.context.asset_ledger
	for i in range(6):
		ledger.create_item_instance(Items.definition("col_08"), &"inventory")
	# Seven gears weigh exactly 80% of 175. One more unit triggers the sale,
	# leaving the screw (zero proceeds) and all carried supplies untouched.
	for step in [["col_08", 140, 175, 0], ["col_05", 1, 125, 252]]:
		var item := ledger.create_item_instance(Items.definition(step[0]), &"room_floor", runtime.context.get_current_pos())
		var picked: Dictionary = runtime.command_bus.dispatch(&"pickup_ground_item", {"instance_id": item.instance_id, "source": "ui"})
		_check(picked.get("ok", false), "forced cash pickup " + step[0])
		_check(ledger.get_backpack_used() == step[1] and ledger.backpack_capacity == step[2], "forced cash threshold " + step[0])
		_check(ledger.get_currency(&"black_coin") == step[3] and ledger.get_equipment_used() == 36, "forced cash proceeds " + step[0])
	_check(not runtime.context.z1_event_flags.z2_opening.effect_state.active, "forced cash remains active after sale")


func _test_controls() -> void:
	var meta := _meta(14)
	for i in range(1, 13):
		meta.warehouse_items.append(_item(PATCH, "patch_%02d" % i))
	meta.warehouse_items.append(_item(GEAR[0], "second_tool"))
	var page := Shell.new()
	root.add_child(page)
	page.build({}, {"meta_progress_summary": meta})
	page.set_reduced_motion_enabled(true)
	page.show_tab(&"warehouse")
	await process_frame
	for id in GEAR:
		_card(page, id).quantity_plus_button.pressed.emit()
	_check(_card(page, GEAR[0]).quantity_plus_button.disabled, "occupied slot")
	var patch := _card(page, PATCH)
	var battery := _card(page, BATTERY)
	var powder := _card(page, POWDER)
	for i in range(12):
		_check(not patch.quantity_plus_button.disabled, "legal addition %d" % (i + 1))
		patch.quantity_plus_button.pressed.emit()
	_check(page.current_model.config.equipment_used == 101 and patch.quantity_value_label.text == "12/13", "101/103 boundary")
	_check(patch.quantity_plus_button.disabled and not patch.quantity_minus_button.disabled, "stack weight vs owned")
	_check(battery.quantity_plus_button.disabled and not powder.quantity_plus_button.disabled, "other rows not updated")
	battery.button.pressed.emit()
	_check(page.detail_primary_action_button.disabled and not page.detail_primary_action_button.tooltip_text.is_empty(), "overweight detail")
	patch.quantity_minus_button.pressed.emit()
	_check(not battery.quantity_plus_button.disabled and not patch.quantity_plus_button.disabled, "space did not reopen")
	patch.quantity_plus_button.pressed.emit()
	powder.quantity_plus_button.pressed.emit()
	var full: Dictionary = page.current_model.config
	_check(full.equipment_used == 103 and Config.config_validity(full).can_start, "full is legal")
	_check(not Config.apply_card_action(full, &"warehouse", StringName("m3r_" + BATTERY)).changed, "overweight not blocked")
	var payload := Config.build_run_start_config(full)
	_check(Start.authorize_with_meta(payload, meta).ok, "exact cap rejected")
	payload.selected_consumable_ids.append(BATTERY)
	payload.equipment_capacity = 999
	payload.profile_fields.consumable_weight_reduce = 99
	_check("shared_weight_exceeds_authoritative_capacity" in Start.authorize_with_meta(payload, meta).issues, "trusted forged preview")
	for factor in [1.0, 1.25, 1.5]:
		page.set_ui_scale_factor(factor)
		await process_frame
		_check("103 / 103" in page.summary_row_labels[3].text, "ticket at %s" % factor)
		var count: Label = _card(page, PATCH).quantity_value_label
		_check(count.text == "12/13" and _fits(count), "ownership at %s" % factor)
		page.show_tab(&"loadout")
		page._on_card_pressed(&"loadout_capacity")
		await process_frame
		var capacity: Control = page.card_views.back()
		var fill := capacity.get_node_or_null("LoadMeter/Fill") as ColorRect
		_check(fill != null and is_equal_approx(fill.anchor_right, 1.0), "full meter at %s" % factor)
		_check(capacity.summary_label.text == "103 / 103" and _fits(capacity.summary_label), "capacity at %s" % factor)
		page.show_tab(&"warehouse")
	page.queue_free()
	await process_frame


func _fits(label: Label) -> bool:
	var font := label.get_theme_font("font")
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	return width <= label.size.x and label.get_line_height() <= label.size.y


func _card(page: Control, id: String) -> Control:
	for card in page.card_views:
		if card.card_data.get("item_id") == id:
			return card
	return null


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures.append(note)
