extends SceneTree

const Shell := preload("res://scripts/ui/long_term/long_term_shell.gd")
const Catalog := preload("res://scripts/core/progression/z2_quest_catalog.gd")
const Rules := preload("res://scripts/core/progression/z2_progression_rules.gd")
const Opening := preload("res://scripts/core/progression/z2_opening_offer.gd")

var page := Shell.new()
var meta := Rules.default_fields()
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)


func _show(id: String, words: Array, status := "active") -> void:
	var goal := Catalog.definition(id)
	var done := status in ["claimable", "claimed"]
	meta.task_states = {id: {"status": status, "progress": goal.target if done else 0, "target": goal.target}}
	var snapshot := {"meta_progress_summary": meta}
	var before := snapshot.duplicate(true)
	page.apply_snapshot(snapshot)
	page._set_long_term_card_selected(page._content_card_index(id))
	var sheet := page.record_sheet
	_check(sheet.title.text == goal.display_name and sheet.body.text == goal.description, id + " condition changed")
	for word: String in words:
		_check(sheet.hint.visible and sheet.hint.text.contains(word), id + " missing " + word)
	_check(page.content_action_button.visible == (status == "claimable"), id + " wrong claim visibility")
	if done:
		_check(not sheet.hint.visible and sheet.hint.text.is_empty(), id + " kept active hint after completion")
		_check(sheet.state.text == ("可领取" if status == "claimable" else "奖励已领取"), id + " wrong reward state")
	_check(snapshot == before, id + " browsing modified the summary")
	for scale_value in [1.0, 1.25, 1.5]:
		page.set_ui_scale_factor(scale_value)
		await process_frame
		if sheet.hint.visible:
			_check(sheet.hint.get_line_count() <= 2, "%s hint too long at %s" % [id, scale_value])
		for label: Label in sheet.get_children():
			if not label.is_visible_in_tree() or label.text.is_empty():
				continue
			var fits: bool = label.get_meta("runtime_text_fit").fits and label.get_line_count() == label.get_visible_line_count()
			_check(fits and sheet.get_global_rect().encloses(label.get_global_rect()), "%s %s clipped at %s" % [id, label.name, scale_value])
			if page.content_action_button.visible:
				_check(not label.get_global_rect().intersects(page.content_action_button.get_global_rect()), id + " overlaps claim")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	meta.merge({"ruleset_id": "z2", "profile_id": "guidance", "run_count": 8, "profile_level": 10, "gold": 0,
		"tutorial_completed": true, "task_definitions": Catalog.definitions("main") + Catalog.definitions("side")}, true)
	root.add_child(page)
	page.build({}, {"meta_progress_summary": meta})
	page.set_reduced_motion_enabled(true)
	page.open_from_entry(&"task_archive")
	await process_frame
	await _show("M02", ["区域图", "插旗"])
	await _show("M03", ["解锁后", "累计"])
	await _show("M04", ["天赋", "插旗标记"])
	await _show("M05", ["仓库", "设为出勤", "申领"])
	await _show("M06", ["解锁后", "隐藏出口"])
	await _show("M07", ["解锁后"])
	await _show("M08", ["解锁后", "无需出售"])
	await _show("M11", ["Lv.%d" % Rules.map_overrides("classic_13x13_normal").min_profile_level])
	meta.profile_level = 17
	await _show("M11", ["解锁后"])
	await _check_opening()
	await _show("M13", ["宝箱", "有机会", "收藏等级"])
	await _show("M14", ["地图", "隐藏出口总数", "本局", "走进"])
	await _show("M15", ["祭坛", "4、5", "献祭", "有机会", "生命"])
	await _show("M15", ["备用退路"], "locked")
	_check(not page.record_sheet.hint.text.contains("祭坛"), "locked goal revealed source")
	await _show("M15", [], "claimable")
	await _show("M15", [], "claimed")
	await _show("S01", ["领取奖励"])
	page.queue_free()
	await process_frame
	for message in failures:
		print("GUIDANCE_FAIL ", message)
	print("RECOVERY_GUIDANCE=%s checks=%d" % ["PASS" if failures.is_empty() else "FAIL", checks])
	quit(0 if failures.is_empty() else 1)


func _check_opening() -> void:
	await _show("M12", ["天赋", "解锁第一批开局效果"])
	meta.talent_flags = ["z2_talent_15"]
	await _show("M12", ["出发探索", "携带清单", "开局准备", "查看三选一", "选择此效果"])
	var prepared := Opening.execute(meta, "prepare", {"request_id": "prepare"})
	_check(prepared.ok, "opening fixture cannot prepare")
	if not prepared.ok:
		return
	meta.z2_opening_offer = prepared.meta.z2_opening_offer
	await _show("M12", ["携带清单", "选择此效果"])
	_check(not page.record_sheet.hint.text.contains("查看三选一"), "prepared offer points to a missing button")
	var choose := {"request_id": "pick", "offer_id": meta.z2_opening_offer.offer_id, "effect_id": meta.z2_opening_offer.candidates[0]}
	meta.z2_opening_offer = Opening.execute(prepared.meta, "choose", choose).meta.z2_opening_offer
	await _show("M12", ["已选", "10×10"])
	meta.admission = {"run_id": "in_progress"}
	await _show("M12", ["已锁定", "结算后"])
	meta.admission = {}
	meta.z2_opening_offer = Opening.execute(prepared.meta, "skip", {"request_id": "skip"}).meta.z2_opening_offer
	await _show("M12", ["已跳过", "结算后"])
	meta.run_count += 1
	await _show("M12", ["查看三选一"])
