extends SceneTree

const Shell := preload("res://scripts/ui/deploy_prep/deploy_prep_shell.gd")
const SIMPLE := "classic_7x7_simple"

var failures: Array[String] = []
var launches: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var fresh := {"ruleset_id": "z2", "z2_progression_version": 1, "profile_level": 0, "tutorial_completed": false}
	var completed := fresh.merged({"profile_level": 1, "tutorial_completed": true}, true)
	var start := {"map_config_id": TutorialMapCatalog.MAP_ID, "run_origin": TutorialMapCatalog.FIRST_RECOVERY_ORIGIN}
	var active := {"run_active": true, "run_start_config": start, "meta_progress_summary": fresh}
	var finished := {"run_active": false, "run_start_config": start, "meta_progress_summary": completed}
	var page := Shell.new()
	root.add_child(page)
	page.build({}, active)
	page.set_reduced_motion_enabled(true)
	page.deploy_start_intent_requested.connect(func(intent: Dictionary) -> void: launches.append(intent.payload))
	await process_frame

	var routes = page.map_split_view
	var model := page.current_model
	var projection: Dictionary = model.map_projection
	var drill: Dictionary = projection.selected_detail
	_check(model.run_start_config.run_origin == TutorialMapCatalog.FIRST_RECOVERY_ORIGIN, "lost drill origin")
	_check(drill.width == 3 and drill.height == 2 and projection.selected_scale_id == &"3x2", "wrong drill dimensions")
	_check(drill.mine_count == 1 and drill.monster_room_count == 1 and drill.chest_room_count == 1 and drill.event_room_count == 0, "wrong room counts")
	_check(drill.visible_exit_count == 1 and drill.hidden_exit_count == 0, "wrong exits")
	_check(projection.scale_options[0].maps[0] == drill and projection.difficulty_options[0] == drill, "stale scale preview")
	_check(not str(projection).contains("manual_map") and not str(projection).contains("tutorial_triggers"), "private layout in preview")
	_check(model.selected_card_detail.scale_label == "3×2" and model.selected_card_detail.mine_count == 1, "wrong drill card")
	_check("3×2" in routes.detail_title_label.text and "3×2" in page.destination_label.text and "3×2" in page.summary_row_labels[0].text, "stale destination")
	_check("拾取" in routes.tutorial_goal_label.text and "拾取" in model.config.selected_objective_summary, "missing pickup requirement")
	_check(model.run_start_config.objective_preview.difficulty_match == "tutorial" and "拾取" in model.run_start_config.loadout_preview.selected_objective, "formal objective in training draft")
	_check(model.run_start_config.initial_risk_summary.lines == model.config.right_summary_preview.risk and model.run_start_config.initial_effect_summary.lines == model.config.right_summary_preview.effect, "formal settlement in training draft")
	_check(routes.metric_values[&"mine"].text == "1" and routes.metric_values[&"event"].text == "0", "stale room metrics")
	var first := routes.scale_buttons.get(&"3x2") as Button
	_check(first != null and routes.focus_buttons().front() == first and "3×2" in first.text, "drill missing from scale navigation")
	_check("0 / 8" in routes.progress_title.text, "drill counted as a formal map")
	var art: Texture2D = routes.detail_artwork.texture
	_check(art != null and art.get_size() == Vector2(208, 166), "missing drill relief")
	if art != null and art.get_image() != null:
		_check(Rect2i(1, 1, 206, 164).encloses(art.get_image().get_used_rect()), "clipped drill relief")
	page.show_tab(&"loadout")
	_check("3×2" in page.card_views[0].title_label.text and "拾取" in page.card_views[1].summary_label.text, "stale manifest")
	_check(page.detail_artwork.texture == art and page.detail_primary_action_button.disabled and "锁定" in page.detail_primary_action_button.text, "manifest offers to change locked drill")
	page.show_tab(&"map")
	page.tab_buttons[&"objective"].pressed.emit()
	_check("3×2" in page.detail_badge_label.text and "拾取" in page.detail_description_label.text, "wrong objective sheet")
	page.show_tab(&"map")
	active["first_recovery_picked_up"] = true
	page.apply_snapshot(active)
	_check("已拾取" in routes.tutorial_goal_label.text, "completed pickup requested again")
	_check(DeployConfig.select_map(page.current_model.config, SIMPLE).reason_code == &"active_run_locked", "drill unlocked")
	var body := page.modal_layer.get_node("DeployCancelModalBody") as Label
	page.cancel_action_button.pressed.emit()
	_check("演练" in body.text and "保全" not in body.text and body.text == page.current_model.actions.abandon.confirm_copy, "formal warning in drill")
	page.modal_cancel_button.pressed.emit()
	page.primary_action_button.pressed.emit()
	_check(launches.size() == 1 and launches[0].get("continue_active_run", false), "resume started another run")
	await process_frame

	page.apply_snapshot(finished)
	_check(page.current_model.selected_card_detail.map_config_id == SIMPLE, "map card retained the completed tutorial")
	page.show_tab(&"claim", true)
	page.apply_snapshot(finished)
	_check(page.current_model.config.map_config_id == SIMPLE and "7×7" in page.destination_label.text, "first completion kept tutorial")
	page.primary_action_button.pressed.emit()
	_check(launches.size() == 2 and launches[1].run_start_config.map_config_id == SIMPLE and launches[1].run_start_config.difficulty == &"simple", "first launch is not 7×7 simple")
	page.show_tab(&"map")
	routes.scale_buttons[&"5x5"].pressed.emit()
	_check(routes.selected_detail.mine_count == 4 and routes.detail_artwork.texture != art, "drill replaced full tutorial")
	routes.select_action_button.pressed.emit()
	page.apply_snapshot(finished)
	_check(page.current_model.config.map_config_id == TutorialMapCatalog.MAP_ID and routes.selected_detail.width == 5, "refresh discarded explicit replay")
	_check(page.current_model.run_start_config.run_origin != TutorialMapCatalog.FIRST_RECOVERY_ORIGIN, "drill origin leaked into replay")
	var standard := DeployConfig.default_config(1, completed)
	page.apply_snapshot({"run_active": true, "meta_progress_summary": completed, "run_start_config": DeployConfig.build_run_start_config(standard)})
	page.cancel_action_button.pressed.emit()
	var note: String = page.current_model.config.loadout_preview.consumable_note
	_check("未使用" in note and "天赋" in note and "10" in note, "consumable retention conditions omitted")
	_check(body.text == "黑币清零，已锁定的金币保留。\n可按保全容量选回物品，其余遗失。放弃后无法继续。", "formal abandonment copy changed")
	_check("保全" in body.text and "黑币" in body.text and "金币" in body.text and body.text == page.current_model.actions.abandon.confirm_copy, "stale formal warning")
	for scale in [1.0, 1.25, 1.5]:
		page.set_ui_scale_factor(scale)
		await process_frame
		_check(body.get_line_count() == 2 and body.get_visible_line_count() == 2, "formal warning wraps at %s" % scale)
	_check(DeployConfig.select_map(page.current_model.config, TutorialMapCatalog.MAP_ID).reason_code == &"active_run_locked", "formal run unlocked")
	page.queue_free()
	await process_frame

	var full := DeployPrepModel.build({"meta_progress_summary": fresh})
	var finishing := DeployPrepModel.refresh_from_snapshot(model, active.merged({"meta_progress_summary": completed}, true))
	_check(finishing.map_projection.selected_detail.width == 3 and finishing.config.active_run_locked, "active lesson replaced by unlock")
	_check(DeployPrepModel.refresh_from_snapshot(finishing, finished).config.map_config_id == SIMPLE, "unlock arrived before end of drill")
	_check(DeployPrepModel.refresh_from_snapshot(full, {"meta_progress_summary": completed}).config.map_config_id == SIMPLE, "first full tutorial kept old destination")
	_check(DeployPrepModel.refresh_from_snapshot(model, {"meta_progress_summary": fresh}).map_projection.selected_detail.width == 5, "abandoned drill became replayable")
	for failure in failures:
		printerr("RECOVERY_DRILL=FAIL ", failure)
	if failures.is_empty():
		print("RECOVERY_DRILL=PASS preview pickup resume completion replay lock abandon")
	quit(0 if failures.is_empty() else 1)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
