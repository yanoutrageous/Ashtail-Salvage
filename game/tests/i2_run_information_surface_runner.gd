extends SceneTree

const RunSurfaceScript := preload("res://scripts/ui/run_surface/run_surface.gd")
const RunSurfaceModelScript := preload("res://scripts/ui/run_surface/run_surface_model.gd")
const RunUIViewModelScript := preload("res://scripts/ui/shell/run_ui_view_model.gd")
const RunContextScript := preload("res://scripts/core/run/run_context.gd")
const ItemRarityDescriptor := preload("res://scripts/presentation/item_rarity_descriptor.gd")
const UILayoutProfileScript := preload("res://scripts/ui/shell/ui_layout_profile.gd")

var failures: Array[String] = []
var unexpected_actions := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_read_only_descriptors()
	root.size = Vector2i(1280, 720)
	var canvas := Control.new()
	canvas.size = Vector2(1280, 720)
	root.add_child(canvas)
	var surface := RunSurfaceScript.new() as RunSurface
	canvas.add_child(surface)
	surface.build()
	_connect_action_counters(surface)
	var profile: Dictionary = UILayoutProfileScript.profile_for_resolution(&"1280x720")
	surface.apply_layout_profile(profile)
	await _check_quick_bag(surface, profile)
	await _check_mine_risk_and_protocol(surface, profile)
	await _check_runtime_mine_risk_pipeline(surface, profile)
	canvas.queue_free()
	await _frames(2)
	_finish()


func _check_read_only_descriptors() -> void:
	var unknown := RunSurfaceModelScript.mine_risk_descriptor(-1)
	_check(not bool(unknown.get("known", true)), "Missing adjacent-mine data was not kept unknown")
	_check(String(unknown.get("display_text", "")).contains("未知"), "Unknown mine-risk text is not player-facing")
	for adjacent in range(9):
		var descriptor := RunSurfaceModelScript.mine_risk_descriptor(adjacent)
		_check(bool(descriptor.get("known", false)), "Known adjacent-mine count %d became unknown" % adjacent)
		_check(int(descriptor.get("count", -1)) == adjacent, "Mine-risk descriptor changed count %d" % adjacent)
		_check(String(descriptor.get("display_text", "")).contains(str(adjacent)), "Mine-risk descriptor omitted count %d" % adjacent)
		_check(String(descriptor.get("badge", "")) != "", "Mine-risk descriptor %d lacks a non-color badge" % adjacent)
	var expected_titles := {1: "最终建议", 2: "返程建议", 3: "风险作业", 4: "轻度警戒", 5: "正常作业"}
	for level in range(1, 6):
		_check(RunSurfaceModelScript.protocol_title_for_level(level) == expected_titles[level], "Protocol title drifted at level %d" % level)
	var no_public_count := RunSurfaceModelScript.build({"current_room": &"Normal"}, null, {}, {})
	_check(not bool((no_public_count.get("mine_risk", {}) as Dictionary).get("known", true)), "Absent public adjacent-mine field defaulted to zero")
	var direct_feedback := RunSurfaceModelScript.build({
		"current_room": &"Normal",
		"last_message": "进入普通房间。",
	}, null, {}, {})
	_check(String(direct_feedback.get("command_feedback", "")).is_empty(), "Persistent run model restored a stale command-feedback strip")
	var player_copy_cases := [
		["Monster present. Fight is available.", "发现异常体"],
		["Chest can be searched.", "发现物资箱"],
		["Exit room ready. Request extraction.", "已抵达撤离点"],
		["This room was already searched.", "已搜索"],
		["Triggered mine re-entered; no damage.", "不会再次受伤"],
		["Extraction requested. Confirm or cancel.", "准备撤离"],
		["Combat hit: -2 HP.", "受到攻击"],
		["Fled combat: lost 3 pending black coin; 1 item(s) left on this room floor.", "已撤出战斗"],
		["Altar exchange complete: HP -10, black_coin +8, item +1.", "祭坛交换完成"],
		["Trader info: black_coin -2, nearby clue recorded.", "情报交易完成"],
		["Mechanism triggered: HP -1, pressure +5.", "机关触发"],
	]
	for player_copy_case in player_copy_cases:
		var raw_message := String(player_copy_case[0])
		var expected_copy := String(player_copy_case[1])
		var player_copy := RunUIViewModelScript.player_message(raw_message)
		_check(player_copy.contains(expected_copy), "Player-facing message mapping leaked or lost copy for: %s" % raw_message)
		var projected := RunSurfaceModelScript.build({
			"current_room": &"Normal",
			"last_message": raw_message,
		}, null, {}, {})
		_check(String(projected.get("command_feedback", "")).is_empty(), "Persistent run model restored a transient command result for: %s" % raw_message)


func _check_quick_bag(surface: RunSurface, profile: Dictionary) -> void:
	var bag := surface.action_buttons[&"inventory"] as Button
	var first_rect := Rect2()
	for count in [0, 1, 4, 5, 8]:
		surface.apply_surface_model(_surface_model(profile, _sample_items(count), 5, 0, 2))
		await _frames(2)
		_check(bag.is_visible_in_tree() and not bag.disabled, "Pack must remain reachable at every inventory count")
		_check(bag.tooltip_text.contains("%d / 12" % count), "Bag shortcut lost authoritative capacity")
		_check(not surface.backpack_scroll.is_visible_in_tree(), "A duplicate item list covers the room")
		if count == 0:
			first_rect = bag.get_global_rect()
		else:
			_check(first_rect.is_equal_approx(bag.get_global_rect()), "Bag shortcut moved after collecting an item")
		var before := unexpected_actions
		bag.pressed.emit()
		_check(unexpected_actions == before + 1, "Bag shortcut emits exactly one open request")

	var samples := [
		{"current_room": &"Chest", "search_state_data": {"can_search": true}, "visible": [&"interact"]},
		{"current_room": &"Normal", "room_floor_item_count": 2, "visible": [&"ground_loot"]},
		{"current_room": &"Monster", "combat_runtime": {"active": true}, "visible": [&"combat", &"extract"]},
		{"current_room": &"Exit", "visible": [&"extract"]},
		{"current_room": &"Normal", "visible": []}
	]
	var slots := {}
	for sample: Dictionary in samples:
		sample["run_active"] = true
		surface.apply_surface_model(RunSurfaceModelScript.build(sample, null, profile, {}))
		await _frames(2)
		for id: StringName in surface.action_buttons:
			var button := surface.action_buttons[id] as Button
			var visible: bool = id in [&"map", &"inventory", &"pause"] or id in sample.visible
			_check(button.is_visible_in_tree() == visible, "Unexpected %s visibility in %s" % [id, sample.current_room])
			var rect := (button.get_parent() as Control).get_global_rect()
			_check(rect.has_area(), "Command has no physical slot")
			if slots.has(id):
				_check(rect.is_equal_approx(slots[id]), "Command slot shifted when room changed")
			slots[id] = rect


func _check_mine_risk_and_protocol(surface: RunSurface, profile: Dictionary) -> void:
	for adjacent in [-1, 0, 1, 3, 6, 8]:
		surface.apply_surface_model(_surface_model(profile, [], 5, 0, adjacent))
		await _frames(1)
		var expected := String(RunSurfaceModelScript.mine_risk_descriptor(adjacent).get("display_text", ""))
		_check(surface.resource_label.text == expected, "HUD mine-risk surface drifted for %d" % adjacent)
		_check(not surface.resource_label.visible, "Mine-risk copy remained duplicated in the left rail for %d" % adjacent)
		_check(surface.mine_risk_tag_art.visible == (adjacent >= 0), "Bottom mine-risk plate visibility drifted for %d" % adjacent)
		_check(surface.mine_risk_label.visible == (adjacent >= 0), "Bottom mine-risk text visibility drifted for %d" % adjacent)
		if adjacent >= 0:
			_check(surface.mine_risk_label.text == "周围雷险：%d" % adjacent, "Bottom mine-risk count drifted for %d" % adjacent)
		_check(not surface.resource_label.text.contains("【正常作业】"), "Legacy normal-operation placeholder remains in the left rail")
	var expected_titles := {1: "最终建议", 2: "返程建议", 3: "风险作业", 4: "轻度警戒", 5: "正常作业"}
	var pressures := {1: 80, 2: 60, 3: 40, 4: 20, 5: 0}
	for level in range(1, 6):
		surface.apply_surface_model(_surface_model(profile, [], level, pressures[level], 2))
		await _frames(1)
		_check(surface.right_body_label.tooltip_text.contains(expected_titles[level]) and surface.right_title_label.text.contains(str(level)), "HUD omitted protocol title at level %d" % level)
		_check(surface.right_title_label.text.contains(str(level)), "HUD omitted protocol level %d" % level)
		var expected_color: Color = surface.call("_protocol_level_color", level)
		_check(surface.protocol_pressure_fill.color.is_equal_approx(expected_color), "Protocol pressure color is not derived from level %d" % level)
		_check(surface.right_title_label.get_theme_color("font_color").is_equal_approx(expected_color), "Protocol title accent is not derived from level %d" % level)


func _check_runtime_mine_risk_pipeline(surface: RunSurface, profile: Dictionary) -> void:
	var cases := [
		{
			"id": "diagonal",
			"spawn": Vector2i(1, 1),
			"mines": [Vector2i(0, 0)],
			"expected": 1,
		},
		{
			"id": "boundary",
			"spawn": Vector2i(0, 0),
			"mines": [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
			"expected": 3,
		},
		{
			"id": "zero",
			"spawn": Vector2i(0, 0),
			"mines": [Vector2i(2, 2)],
			"expected": 0,
		},
	]
	var last_snapshot: Dictionary = {}
	for test_case in cases:
		var context = RunContextScript.new()
		context.start_run({
			"id": "i2_mine_risk_%s" % String(test_case.get("id", "")),
			"width": 3,
			"height": 3,
			"manual_map": {
				"spawn": test_case.get("spawn", Vector2i.ZERO),
				"mines": test_case.get("mines", []),
				"events": [],
				"monsters": [],
				"chests": [],
				"exits": [],
			},
		})
		var expected := int(test_case.get("expected", -1))
		var computed: int = int(context.minefield_service.count_adjacent_mines(context.truth_map, context.player_pos))
		_check(computed == expected, "TruthMap/MinefieldService count drifted for %s" % String(test_case.get("id", "")))
		var snapshot: Dictionary = context.get_status_snapshot()
		_check(int(snapshot.get("adjacent_mines", -1)) == expected, "Runtime snapshot lost mine-risk count for %s" % String(test_case.get("id", "")))
		var model := RunSurfaceModelScript.build(snapshot, null, profile, {})
		surface.apply_surface_model(model)
		await _frames(1)
		_check(surface.mine_risk_label.visible, "Bottom mine-risk label hid a known %s count" % String(test_case.get("id", "")))
		_check(surface.mine_risk_label.text.contains(str(expected)), "Bottom mine-risk label lost %s count" % String(test_case.get("id", "")))
		last_snapshot = snapshot
	var unknown_snapshot := last_snapshot.duplicate(true)
	unknown_snapshot.erase("adjacent_mines")
	var unknown_model := RunSurfaceModelScript.build(unknown_snapshot, null, profile, {})
	surface.apply_surface_model(unknown_model)
	await _frames(1)
	_check(not bool((unknown_model.get("mine_risk", {}) as Dictionary).get("known", true)), "Missing runtime mine-risk data masqueraded as zero")
	_check(not surface.mine_risk_label.visible, "Unknown runtime mine-risk rendered as a zero-risk label")


func _surface_model(profile: Dictionary, items: Array[Dictionary], protocol_level: int, pressure: int, adjacent: int) -> Dictionary:
	var snapshot := {
		"position": Vector2i(1, 1),
		"current_room": &"Normal",
		"protocol_level": protocol_level,
		"pressure": pressure,
		"adjacent_mines": adjacent,
		"inventory_items": items.duplicate(true),
		"backpack_used": items.size(),
		"backpack_capacity": 12,
		"hp": 8,
		"max_hp": 10,
		"power": 3,
		"black_coin": 4,
		"gold_coin": 2,
		"run_active": true,
		"search_state_data": {"can_search": false, "searched": false},
		"run_map_snapshot": {"KnownMap": {"width": 3, "height": 3, "public_cells": []}},
	}
	var model := RunSurfaceModelScript.build(snapshot, null, profile, {})
	model["command_feedback"] = ""
	model["action_hint"] = ""
	return model


func _sample_items(count: int) -> Array[Dictionary]:
	var rarities := [&"tier_1", &"tier_2", &"tier_3", &"tier_4", &"tier_5", &"tier_6", &"unique", &"unknown"]
	var items: Array[Dictionary] = []
	for index in range(count):
		var item := {
			"instance_id": "i2-quick-%d" % index,
			"item_id": "emergency_bandage",
			"display_name": "验证物资%d" % (index + 1),
			"short_description": "公开说明 %d" % (index + 1),
			"rarity": rarities[index % rarities.size()],
			"quantity": index + 1,
			"weight": index + 1,
			"base_value": 10,
		}
		if index < 6:
			item["collectible_level"] = index + 1
		items.append(item)
	return items


func _connect_action_counters(surface: RunSurface) -> void:
	surface.interact_requested.connect(func() -> void: unexpected_actions += 1)
	surface.inventory_requested.connect(func() -> void: unexpected_actions += 1)
	surface.ground_loot_requested.connect(func() -> void: unexpected_actions += 1)
	surface.map_requested.connect(func(_source: StringName) -> void: unexpected_actions += 1)
	surface.combat_requested.connect(func() -> void: unexpected_actions += 1)
	surface.extract_requested.connect(func() -> void: unexpected_actions += 1)
	surface.pause_requested.connect(func() -> void: unexpected_actions += 1)


func _frames(count: int) -> void:
	for _index in range(count):
		await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _finish() -> void:
	if failures.is_empty():
		print("I2_RUN_INFORMATION_SURFACE=PASS inventory_shortcut=single context_slots=fixed mine_risk=unknown,0-8 protocol=levels_1-5 rarity_marker=independent collectible_level=authoritative")
		quit(0)
		return
	for failure in failures:
		push_error("I2 run information surface failure: " + failure)
	print("I2_RUN_INFORMATION_SURFACE=FAIL failures=%d" % failures.size())
	quit(1)
