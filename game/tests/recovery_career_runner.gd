extends SceneTree

const Shell := preload("res://scripts/ui/long_term/long_term_shell.gd")
const Catalog := preload("res://scripts/core/content/m7_content_catalog.gd")
const Rules := preload("res://scripts/core/progression/z2_progression_rules.gd")
const Talents := preload("res://scripts/core/progression/z2_talent_catalog.gd")

var page := Shell.new()
var failures: Array[String] = []
var requests: Array[Dictionary] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)


func _settle() -> void:
	for frame in 4:
		await process_frame


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _details() -> String:
	var lines: PackedStringArray = []
	for label: Label in page.module_group.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and not page.content_list_scroll.is_ancestor_of(label):
			lines.append(label.text)
	return "\n".join(lines)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var meta := Rules.default_fields()
	meta.ruleset_id = "z2"
	meta.task_definitions = Catalog.task_definitions(meta) + Catalog.optional_task_definitions(meta)
	meta.achievement_definitions = Catalog.achievement_definitions(meta)
	meta.talent_catalog = Talents.projection(meta)
	meta.research_catalog = Catalog.research_definitions(meta)
	meta.gold = 0
	var snapshot := {"meta_progress_summary": meta}
	var initial := snapshot.duplicate(true)
	root.add_child(page)
	page.build({}, snapshot)
	page.set_reduced_motion_enabled(true)
	page.open_from_entry(&"task_archive")
	page.meta_action_requested.connect(func(request: Dictionary): requests.append(request))
	await _settle()
	_check(page.current_record_count == 25, "missing production task records")
	_check(_details().contains("出发探索") and _details().contains("5×5"), "no route to teaching on first assignment")
	_check(_details().contains("教学") and _details().contains("10 金币"), "first assignment lacks tutorial gate or reward")
	page._set_long_term_card_selected(page._content_card_index("M02"))
	_check(_details().contains("首次出勤"), "locked task lacks named prerequisite")
	await _settle()
	page._set_long_term_card_selected(page._content_card_index("S04"))
	await _settle()
	_check(_details().contains("自选成长") and _details().contains("第一批"), "side quest missing one of its two prerequisites")
	_check(page.content_list_scroll.get_global_rect().encloses(root.gui_get_focus_owner().get_global_rect()), "jump to S04 overscrolled selected row")
	# The real 150% M01 receipt occupies this rectangle on the 1280x720 canvas.
	for button in page.tab_button_order + page.secondary_button_order:
		_check(not button.get_global_rect().intersects(Rect2(434, 14, 412, 145)), "completion notice obscures " + str(button.name))
	page.secondary_buttons[&"achievement"].pressed.emit()
	await _settle()
	_key(KEY_DOWN)
	_check(page.long_term_card_buttons[0].has_focus(), "Down skipped first achievement")
	_key(KEY_END)
	await _settle()
	var last: Button = page.long_term_card_buttons.back()
	_check(last.has_focus() and page.content_list_scroll.get_global_rect().encloses(last.get_global_rect()), "End did not reveal last achievement")
	page._set_long_term_card_selected(page.current_record_count - 1)
	await _settle()
	var previous := page.content_list_scroll.scroll_vertical
	page.apply_snapshot(snapshot)
	await _settle()
	_check(previous > 0 and page.content_list_scroll.scroll_vertical == previous, "refresh lost list scroll")
	_check(page.long_term_card_buttons.back().has_focus(), "refresh lost row focus")
	page.open_from_entry(&"task_archive")
	await _settle()
	page._set_long_term_card_selected(6)
	page.content_list_scroll.scroll_vertical = 1254
	page.open_from_entry(&"task_archive")
	await _settle()
	var selected: Button = page.long_term_card_buttons[page.selected_content_card_index]
	_check(page.selected_content_card_index == 6 and page.content_list_scroll.get_global_rect().encloses(selected.get_global_rect()), "re-entering left selected row off screen")
	page.content_list_scroll.scroll_vertical = 1254
	page.open_from_entry(&"task_archive")
	page.set_reduced_motion_enabled(true)
	page.apply_snapshot(snapshot)
	await _settle()
	_check(page.content_list_scroll.get_global_rect().encloses(page.long_term_card_buttons[6].get_global_rect()), "rapid snapshots overwrote entry scroll")
	page.content_list_scroll.scroll_vertical = 1254
	page.apply_snapshot(snapshot)
	await _settle()
	_check(page.content_list_scroll.scroll_vertical == 1254, "passive update moved manual scroll")
	page._set_long_term_card_selected(0)
	page.content_list_scroll.scroll_vertical = 1254
	page.apply_snapshot(snapshot)
	await _settle()
	_check(page.content_list_scroll.scroll_vertical == 1254, "redundant refresh snapped the wheel back to a pinned record")
	page.show_secondary(&"commission_record")
	await _settle()
	_check(page.long_term_card_buttons.is_empty() and not page.content_action_button.visible, "empty records expose an action")
	_check(_details().contains("出发探索"), "empty commission has no next step")
	page.show_module(&"research")
	page._set_long_term_card_selected(2)
	_check(_details().contains("搬运机黑箱") and _details().contains("13×13") and _details().contains("地狱"), "missing material location")
	_check(not page.content_action_button.visible, "unaffordable recipe actionable")
	page.show_secondary(&"research_entry")
	await _settle()
	_check(page.selected_content_card_index == 2 and page.content_record_title_label.text == "黑盒铃", "product view forgot the selected recipe")
	_check(_details().contains("重量 22") and _details().contains("6 档"), "product view omits carrying cost or tier")
	page.show_secondary(&"unlock_interface")
	page.show_module(&"talent")
	await _settle()
	page._set_long_term_card_selected(page.current_record_count - 1)
	_check(_details().contains("教学") and _details().contains("资格"), "talent gate or eligibility scope missing")
	_check(not _details().contains("整备、安全与勘探"), "unrelated branch names on current talent tree")
	_check(snapshot == initial and requests.is_empty(), "browsing mutated progression")
	page.open_from_entry(&"task_archive")
	await _settle()
	page.show_module(&"talent")
	await _settle()
	_check(page.content_list_scroll.get_global_rect().encloses(page.long_term_card_buttons.back().get_global_rect()), "returning to talent hid deep selection")
	for scale_value in [1.0, 1.25, 1.5]:
		page.set_ui_scale_factor(scale_value)
		page._set_long_term_card_selected(page.current_record_count - 2)
		await _settle()
		_check_copy()
		page.show_module(&"research")
		page.show_secondary(&"research_entry")
		page._set_long_term_card_selected(2)
		await _settle()
		_check_copy()
		page.show_module(&"talent")
		await _settle()
	await _check_claim(meta)
	await _check_tiers(meta)
	await _check_availability(meta.duplicate(true))
	await _check_motion()
	await _check_opening_gates(meta.duplicate(true))
	await _check_archive(meta.duplicate(true))
	page.show_module(&"collection_appearance")
	page.show_secondary(&"appearance_config")
	_check(not page.content_action_button.visible and page.current_record_count == 0, "fake cosmetic action")
	page.queue_free()
	await _settle()
	for message in failures:
		print("CAREER_FAIL ", message)
	print("RECOVERY_CAREER=%s checks=%d" % ["PASS" if failures.is_empty() else "FAIL", checks])
	quit(0 if failures.is_empty() else 1)


func _check_opening_gates(meta: Dictionary) -> void:
	meta.task_states.M04 = {"status": "claimable", "achieved": true, "target": 3, "progress": 3}
	meta.task_states.S04 = {"status": "locked", "target": 1, "progress": 0}
	page.apply_snapshot({"meta_progress_summary": meta})
	page.open_from_entry(&"task_archive")
	page._set_long_term_card_selected(page._content_card_index("S04"))
	await _settle()
	_check(not page.record_sheet.hint.text.contains("自选成长") and page.record_sheet.hint.text.contains("天赋"), "completed prerequisite still shown as a blocker")
	meta.profile_level = 5
	meta.talent_flags = []
	for node: Dictionary in Talents.definitions():
		if node.talent_id == "z2_talent_29":
			break
		meta.talent_flags.append(node.talent_id)
	meta.talent_earned = 2000
	meta.talent_spent = 1500
	meta.talent_points = 500
	meta.talent_catalog = Talents.projection(meta)
	page.apply_snapshot({"meta_progress_summary": meta})
	page.show_module(&"talent")
	page._set_long_term_card_selected(page._content_card_index("z2_talent_29"))
	await _settle()
	_check(page.content_action_button.visible and page.content_action_button.text.contains("资格") and _details().contains("待定"), "unfinished opening effects presented as active bonuses")


func _check_archive(meta: Dictionary) -> void:
	meta.merge({"profile_level": 3, "profile_exp": 95, "run_count": 4, "extract_count": 1,
		"fail_count": 1, "abandon_count": 2, "titles": ["异常处理员"], "badges": ["异常处理员徽章"],
		"collection_sets": Catalog.collection_sets(), "collection_discoveries": [],
		"history_records": [
			{"result_id": "first", "map_display_name": "7×7 普通", "outcome": "Extracted"},
			{"result_id": "second", "map_display_name": "13×13 困难", "outcome": "Abandoned"},
		]}, true)
	page.apply_snapshot({"meta_progress_summary": meta})
	page.open_from_entry(&"profile")
	await _settle()
	_check(page.profile_summary_frame.visible and not page.content_list_scroll.visible, "avatar route lost portrait")
	_check(_details().contains("25 / 50") and _details().contains("95"), "profile missing current-level and total experience")
	_check_copy()
	page.show_secondary(&"statistics")
	page._set_long_term_card_selected(1)
	_check(_details().contains("1 / 4") and _details().contains("25%"), "outcome statistics missing denominator or rate")
	_check(_details().contains("7×7 普通") and not _details().contains("13×13 困难"), "statistic doesn't show the latest matching record")
	page._set_long_term_card_selected(4)
	_check(page.content_record_body_label.text.contains("金币"), "empty wallet detail")
	for id in [&"title", &"badge"]:
		page.show_secondary(id)
		_check(_details().contains("70") and not page.content_action_button.visible, "award missing qualification threshold or exposes equip action")
		_check_copy()
	page.show_module(&"collection_appearance")
	_check(page.record_sheet.progress.visible and _details().contains("0 / 8"), "collection set lacks progress")
	page._set_long_term_card_selected(1)
	var items: Array = meta.collection_sets[1].item_ids
	meta.collection_discoveries = [items[0]]
	page.apply_snapshot({"meta_progress_summary": meta})
	page.show_secondary(&"display_content")
	await _settle()
	var known := Catalog.item_definition(str(items[0]), meta)
	var unknown := Catalog.item_definition(str(items[1]), meta)
	_check(page.selected_content_card_index == 1 and _details().contains(str(known.display_name)), "display lost collection group or known item")
	_check(not _details().contains(str(unknown.display_name)), "display revealed an undiscovered collectible")
	_check_copy()
	meta.run_count = 0
	meta.extract_count = 0
	page.apply_snapshot({"meta_progress_summary": meta})
	page.show_module(&"profile")
	page.show_secondary(&"statistics")
	page._set_long_term_card_selected(1)
	_check(not page.record_sheet.progress.visible and page.content_record_body_label.text.contains("结算"), "empty stats lack guidance")
	await _settle()
	page.show_module(&"collection_appearance")


func _check_motion() -> void:
	page.set_reduced_motion_enabled(false)
	page.show_module(&"task_archive")
	await create_timer(0.14).timeout
	_check(page.displayed_module_id == &"task_archive", "previous module stays interactive during switch")
	await create_timer(0.16).timeout
	_check(page.module_group.modulate.a > 0.95 and not page.switch_running, "module switch leaves a blank desk")
	page.open_from_entry(&"task_archive")
	page.show_secondary(&"achievement")
	await process_frame
	page.set_page_active(false)
	page.set_page_active(true)
	await _settle()
	_check(is_equal_approx(page.content_list_scroll.modulate.a, 1.0), "interrupted secondary transition left faded contents")
	page.show_module(&"research")
	page.set_reduced_motion_enabled(true)
	await _settle()
	_check(page.displayed_module_id == &"research" and not page.switch_running and page.module_group.scale == Vector2.ONE, "reduced motion lost requested page")


func _check_copy() -> void:
	for label: Label in page.record_sheet.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree() or label.text.is_empty():
			continue
		_check(label.get_visible_line_count() == label.get_line_count() and label.get_meta("runtime_text_fit").fits, "clipped %s at %.2f" % [label.name, page.get_ui_scale_factor()])


func _check_claim(meta: Dictionary) -> void:
	meta.tutorial_completed = true
	meta.profile_level = 1
	meta.red_dot_state = {"claimable_rewards": 1}
	meta.task_states = {
		"M01": {"status": "claimable", "progress": 1, "target": 1},
		"M02": {"status": "active", "progress": 0, "target": 1},
	}
	page.set_ui_scale_factor(1.5)
	page.apply_snapshot({"meta_progress_summary": meta})
	page.open_from_entry(&"task_archive")
	await _settle()
	_check(page.content_action_button.visible and page.selected_content_card_index == 0, "return ignored claimable first task")
	_check(page.long_term_card_buttons[0].has_focus(), "Right hint shown but first claim focus is still on tabs")
	page.set_page_active(false)
	page.set_page_active(true)
	page.apply_snapshot({"meta_progress_summary": meta})
	page.set_reduced_motion_enabled(true)
	await _settle()
	_key(KEY_RIGHT)
	_check(page.content_action_button.has_focus(), "Right did not reach claim")
	_key(KEY_ENTER)
	_check(requests.size() == 1 and page.content_action_button.disabled, "claim did not lock pending action")
	if requests.is_empty():
		return
	meta.task_states.M01.status = "claimed"
	meta.red_dot_state.claimable_rewards = 0
	meta.gold = 10
	meta.profile_exp = 10
	page.apply_snapshot({"meta_progress_summary": meta})
	var receipt := page.pending_meta_action.duplicate()
	receipt.merge({"ok": true, "status": "claimed", "result": {"reward": meta.task_definitions[0].reward}})
	_check(page.apply_meta_action_result(receipt), "receipt rejected")
	await _settle()
	var target: Button = page.long_term_card_buttons[page.selected_content_card_index]
	_check(target.has_focus() and target.text.contains("首次出勤"), "receipt lost keyboard target after reorder")
	_check(not page.content_action_button.visible and _details().contains("奖励已领取"), "claim state not final")
	_check(_details().contains("+10 资历经验") and _details().contains("+10 金币"), "receipt missing committed gains")
	page.apply_snapshot({"meta_progress_summary": meta})
	await _settle()
	_check(_details().contains("+10 资历经验"), "identical snapshot erased the receipt")
	page._set_long_term_card_selected(page._content_card_index("M02"))
	page._set_long_term_card_selected(page._content_card_index("M01"))
	_check(page.content_record_state_label.get_theme_color("font_color") == page.record_sheet.TEAL, "claimed reward loses completed styling on revisit")


func _check_tiers(meta: Dictionary) -> void:
	meta.red_dot_state.claimable_rewards = 1
	meta.achievement_states = {"A08": {"status": "claimable", "progress": 100, "target": 200, "claimable_tiers": [2], "claimed_tiers": [1]}}
	page.apply_snapshot({"meta_progress_summary": meta})
	var notice := page.notification_route_for_module(&"task_archive")
	_check(notice.get("card_id") == "A08", "red dot ignored tier-only reward")
	page.show_secondary(&"achievement")
	await _settle()
	page._set_long_term_card_selected(page._content_card_index("A08"))
	_key(KEY_RIGHT)
	var tier := page.goal_tier_actions.get_node("ClaimGoalTier2") as Button
	_check(tier.has_focus(), "Right did not skip unavailable tiers")
	tier.pressed.emit()
	var failure := page.pending_meta_action.duplicate()
	failure.merge({"ok": false, "status": "save_failed"})
	_check(page.apply_meta_action_result(failure), "matching failed request dropped")
	await _settle()
	var feedback := page.content_record_state_label
	_check(feedback.text.contains("保存失败") and feedback.get_meta("runtime_text_fit").fits, "failure message clipped")
	_check(not (page.goal_tier_actions.get_node("ClaimGoalTier2") as Button).disabled, "failed tier cannot retry")
	_check((page.goal_tier_actions.get_node("ClaimGoalTier2") as Button).has_focus(), "failed tier lost keyboard retry focus")
	_check(page.content_detail_meta_label.text.contains("已领 1 份"), "partial claim omitted from reward total")
	meta.achievement_states.A08.claimable_tiers = [1, 2]
	meta.achievement_states.A08.claimed_tiers = []
	meta.admission = {"run_id": "active"}
	page.apply_snapshot({"meta_progress_summary": meta})
	await _settle()
	_check(page.content_detail_meta_label.text.contains("可领 2 份"), "two tiers counted as one claim")
	tier = page.goal_tier_actions.get_node("ClaimGoalTier2") as Button
	_check(not tier.disabled, "active run suppressed an allowed claim")
	tier.pressed.emit()
	var receipt := page.pending_meta_action.duplicate()
	receipt.merge({"ok": true, "status": "claimed", "result": {"reward": {"gold": 40}, "tier": 2}})
	meta.achievement_states.A08.claimable_tiers = [1]
	meta.achievement_states.A08.claimed_tiers = [2]
	page.apply_snapshot({"meta_progress_summary": meta})
	_check(page.apply_meta_action_result(receipt), "tier receipt rejected")
	await _settle()
	_check(feedback.text.contains("第2档") and _details().contains("+40 金币"), "receipt implies all tiers claimed")
	_check(page.content_detail_meta_label.text.contains("可领 1 份"), "remaining tier lost")
	_check_copy()
	meta.admission = {}
	meta.write_blocked = true
	page.apply_snapshot({"meta_progress_summary": meta})
	await _settle()
	_check((page.goal_tier_actions.get_node("ClaimGoalTier1") as Button).disabled and _details().contains("只读"), "read-only profile can still claim")
	_check(not page.content_detail_body_label.text.contains("→"), "keyboard hint targets disabled tier")
	meta.write_blocked = false
	page.apply_snapshot({"meta_progress_summary": meta})
	page.set_archive_collapsed(true, false)
	_check(page.lever_button.has_focus(), "collapse retained hidden focus")
	page.tab_buttons[&"research"].pressed.emit()
	await _settle()
	_check(not page.archive_collapsed and page.get_selected_module_id() == &"research", "tab did not reopen collapsed archive")


func _check_availability(meta: Dictionary) -> void:
	var recipe: Dictionary = meta.research_catalog[0]
	meta.gold = recipe.gold_cost
	meta.red_dot_state.research_available = 1
	meta.warehouse_items = [{"item_id": recipe.material_item_id}]
	meta.reserved_warehouse_items = []
	meta.admission = {"run_id": "active"}
	meta.profile_level = 3
	meta.talent_earned = 120
	meta.talent_spent = 100
	meta.talent_points = 20
	meta.talent_flags = ["z2_talent_01"]
	meta.talent_catalog = Talents.projection(meta)
	page.apply_snapshot({"meta_progress_summary": meta})
	page._set_long_term_card_selected(0)
	await _settle()
	_check(not page.content_action_button.visible and _details().contains("探索"), "active run still offers crafting")
	_check(page.notification_route_for_module(&"research").is_empty(), "blocked recipe red dot")
	page.show_module(&"talent")
	page._set_long_term_card_selected(1)
	_check(not page.content_action_button.visible and _details().contains("探索"), "active run still offers ordinary talent")
	meta.admission = {}
	page.apply_snapshot({"meta_progress_summary": meta})
	_check(page.content_action_button.visible, "eligible talent not restored")
	page.show_module(&"research")
	_check(page.content_action_button.visible, "eligible recipe not restored")
	meta.reserved_warehouse_items = meta.warehouse_items
	meta.warehouse_items = []
	recipe.has_material = true
	recipe.can_complete = true
	page.apply_snapshot({"meta_progress_summary": meta})
	_check(not page.content_action_button.visible and _details().contains("占用"), "reserved ingredient counted as usable")
	meta.warehouse_items = meta.reserved_warehouse_items.duplicate(true)
	page.apply_snapshot({"meta_progress_summary": meta})
	_check(page.content_action_button.visible, "spare ingredient ignored")
	meta.tutorial_completed = false
	meta.profile_level = 0
	meta.tutorial_purchase_available = true
	meta.talent_flags = []
	meta.talent_spent = 0
	meta.talent_points = meta.talent_earned
	meta.talent_catalog = Talents.projection(meta)
	page.apply_snapshot({"meta_progress_summary": meta})
	_check(not page.content_action_button.visible and _details().contains("教学"), "newcomer offered crafting before tutorial")
	meta.admission = {"run_id": "tutorial"}
	page.apply_snapshot({"meta_progress_summary": meta})
	page.show_module(&"talent")
	page._set_long_term_card_selected(0)
	_check(page.content_action_button.visible, "tutorial flag purchase was incorrectly blocked")
	await _settle()
