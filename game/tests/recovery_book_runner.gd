extends SceneTree
## Read-only checks through the lobby and the real long-term projection.
const Shell := preload("res://scripts/ui/app_shell/app_shell.gd")
const Catalog := preload("res://scripts/core/content/m7_content_catalog.gd")
const Rules := preload("res://scripts/core/progression/z2_progression_rules.gd")

var app := Shell.new()
var book
var failures: Array[String] = []
var checks := 0
var returns := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.add_child(app)
	app.build()
	var meta := Rules.default_fields()
	meta.ruleset_id = "z2"
	meta.codex_discoveries = Catalog.initial_codex_discoveries()
	app.apply_snapshot({"meta_progress_summary": meta})
	await _settle()
	var dock := app.main_menu_shell.find_child("Codex", true, false) as Button
	await _open(dock)
	if not _check(book != null and book.visible, "lobby click opens the field book"):
		await _finish()
		return
	book.return_requested.connect(func(): returns += 1)
	_check(book.group == "equipment" and book.selected == "item:eq_goggles", "fresh account starts on a readable entry")
	_check(book.item_buttons.size() == 3 and _copy().contains("基础扫描"), "two starter records and a single undiscovered row")
	var rendered := DisplayServer.get_name() != "headless"
	if rendered:
		var figure = _named("BookIllustration")
		if _check(_views() == 1 and figure != null, "only the selected item creates an exhibit"):
			var original_angle: float = figure.pivot.rotation.y
			await _click(figure, Vector2(73, 0))
			_check(absf(figure.pivot.rotation.y - original_angle) > 0.9 and not figure.dragging, "drag rotates the model, then releases it")
			original_angle = figure.pivot.rotation.y
			await _click(figure.get_parent(), Vector2(-62, 0), Vector2(0.89, 0.9))
			_check(absf(figure.pivot.rotation.y - original_angle) > 0.9, "dragging the rotation hint also rotates the model")
	app._apply_runtime_settings_to_pages({"ui_scale_percent": 125, "reduce_motion": true})
	await _settle()
	_check(book.heading.get_theme_font_size("font_size") == 40 and book.selected == "item:eq_goggles", "live scale changes keep the record")
	if rendered:
		var scaled = _named("BookIllustration")
		_check(scaled.stage != null and not scaled.turn, "live scale honors the same settings update's reduced motion")
	app._apply_runtime_settings_to_pages({"ui_scale_percent": 100, "reduce_motion": false})
	await _settle()
	await _key(KEY_F, true)
	await _key(KEY_A, false, 97)
	_check(book.search.has_focus() and book.search.text == "a" and book.item_buttons.is_empty() and _views() == 0, "Ctrl+F accepts typing and clears the old exhibit")
	await _click(_named("BookClear"))
	_check(book.search.has_focus() and book.search.text.is_empty() and book.selected == "item:eq_goggles", "clear search restores the index")
	await _key(KEY_ENTER)
	_check(_focused_id() == book.selected, "Enter returns from search to the active record")
	var baseline: int = book.item_buttons[0].get_theme_font_size("font_size")
	await _click(book.item_buttons[1])
	_check(book.selected == "item:eq_insulated_sleeve" and book.item_buttons[1].button_pressed, "click selects the same record on both pages")
	await _key(KEY_UP)
	_check(book.selected == "item:eq_goggles" and book.item_buttons[0].has_focus(), "arrow keys move selection and focus together")
	await _click(_named("BookNext"))
	_check(book.selected == "item:eq_insulated_sleeve" and _named("BookNext").disabled, "next stops at the last known record")
	await _click(_named("BookPrevious"))
	_check(book.selected == "item:eq_goggles" and _named("BookPrevious").disabled, "previous returns to the first record")
	await _click(_named("BookTab_rule"))
	_check(_copy().contains("斜角") and _copy().contains("雷"), "registered rules explain the nearby mine count")
	_check(book.item_buttons[0].icon != book.item_buttons[1].icon, "rule symbols distinguish their subjects")
	await _click(_named("BookTab_monster"))
	_check(_views() == 0, "undiscovered records never create models")
	_check(book.item_buttons.size() == 1 and book.selected == "locked" and not _copy().contains("史莱姆"), "unknown monsters stay grouped")
	var records: Dictionary = book.groups.duplicate(true)
	var first: Dictionary = records["codex/monster"][0]
	first.title = "受限样本"
	first.reading_note = "受限描述"
	first.facts = ["受限参数"]
	book.update_records(records)
	await _settle()
	_check(not _copy().contains("受限") and not _copy().contains("monster:"), "unknown data is never rendered")
	_search("受限")
	await _settle()
	_check(book.item_buttons.is_empty() and book.selected.is_empty() and not _copy().contains("受限"), "search only matches registered titles")
	_search("")
	await _settle()
	meta.codex_discoveries.append("monster:slime")
	app.apply_snapshot({"meta_progress_summary": meta})
	await _settle()
	_check(book.selected == "monster:slime" and book.item_buttons.size() == 2, "first discovery immediately replaces an empty category")
	var grown: Dictionary = book.groups.duplicate(true)
	for card in grown["codex/monster"]:
		card.known = true
	grown["codex/monster"].append(grown["codex/monster"].pop_front())
	book.update_records(grown)
	await _settle()
	_check(book.selected == "monster:slime" and book.scroll.get_global_rect().encloses(book.item_buttons.back().get_global_rect()), "a retained selection stays visible after reordering")
	await _click(_named("BookTab_equipment"))
	await _click(book.item_buttons[1])
	meta.codex_discoveries = Catalog.all_codex_entry_ids()
	app.apply_snapshot({"meta_progress_summary": meta})
	await _settle()
	_check(book.selected == "item:eq_insulated_sleeve" and _focused_id() == book.selected, "snapshot refresh retains focus by id")
	await _click(_named("BookTab_collectible"))
	_check(book.item_buttons.size() == book.groups["codex/collectible"].size(), "all registered collectibles are listed")
	await _key(KEY_END)
	var last: Button = book.item_buttons.back()
	_check(_focused_id() == last.get_meta("entry_id") and book.scroll.get_global_rect().encloses(last.get_global_rect()), "keyboard reaches the last record")
	await _click(_named("BookTab_rule"))
	_check(not book.scroll.get_v_scroll_bar().visible and book.scroll.scroll_vertical == 0, "short index resets a previously scrolled category")
	await _key(KEY_LEFT)
	_check(book.group == "event" and _named("BookTab_event").has_focus(), "left moves to the previous category")
	await _click(_named("BookTab_collectible"))
	_search("旧螺母")
	await _settle()
	_check(book.item_buttons.size() == 1 and book.selected == "item:col_01", "title search selects the matching collectible")
	var changed: Dictionary = book.groups.duplicate(true)
	for card in changed["codex/collectible"]:
		if card.id == book.selected:
			card.reading_note = "一页很长的回收笔记。\n".repeat(28) + "尾注在这里"
	var saved := changed.duplicate(true)
	book.update_records(changed)
	await _settle()
	var notes := _named("ReadingNotes") as ScrollContainer
	_check(book.page_number.text.contains("PgDn"), "the footer advertises paging on a long article")
	await _key(KEY_PAGEDOWN)
	_check(notes.scroll_vertical > 0 and book.selected == "item:col_01", "PageDown scrolls long notes independently")
	_check(book.paper.get_global_rect().encloses(_named("BookTitle").get_global_rect()), "the record title stays on paper while reading")
	var offset := notes.scroll_vertical
	changed = changed.duplicate(true)
	changed["codex/map"][0].title = "更新后的地图"
	book.update_records(changed)
	await _settle()
	_check(book.search.text == "旧螺母" and (_named("ReadingNotes") as ScrollContainer).scroll_vertical == offset, "updates to another category keep reading position")
	_check(changed["codex/collectible"] == saved["codex/collectible"] and _copy().contains("尾注在这里"), "notes are complete and source records remain untouched")
	await _key(KEY_PAGEUP)
	_check((_named("ReadingNotes") as ScrollContainer).scroll_vertical == 0, "PageUp returns to the beginning")
	await _click(_named("BookIllustration"), Vector2.ZERO, Vector2(0.5, 0.5), MOUSE_BUTTON_WHEEL_DOWN)
	_check(notes.scroll_vertical > 0, "the mouse wheel scrolls notes over the model")
	for i in 4:
		await _key(KEY_PAGEDOWN)
	_check(notes.scroll_vertical + notes.size.y >= book.body.size.y - 1, "the final line of a long note is reachable")
	for card in changed["codex/collectible"]:
		if card.id == book.selected:
			card.reading_note = "更新后的内容"
	book.update_records(changed)
	await _settle()
	_check(_copy().contains("更新后的内容") and not notes.get_v_scroll_bar().visible, "in-place update replaces the long record")
	await _key(KEY_ESCAPE)
	_check(_views() == 0, "closing frees the active viewport")
	_check(not book.visible and app.main_menu_shell.visible and not app.exit_confirm_panel.visible and returns == 1, "Esc returns to the lobby exactly once")
	_check(dock.has_focus(), "return restores the lobby codex shortcut")
	# Let the existing lobby lift complete before the next pointer event.
	await create_timer(0.5).timeout
	app.set_ui_scale_factor(1.5)
	await _open(dock)
	_check(book.visible and book.item_buttons[0].get_theme_font_size("font_size") > baseline, "reopening honors large text")
	_check(book.search.text.is_empty(), "reopening clears the previous filter")
	app._apply_runtime_settings_to_pages({"ui_scale_percent": 150, "reduce_motion": true})
	meta.codex_discoveries = Catalog.initial_codex_discoveries()
	app.apply_snapshot({"meta_progress_summary": meta})
	await _click(_named("BookTab_equipment"))
	_check(not notes.get_v_scroll_bar().visible and notes.get_global_rect().encloses(_named("BookIllustration").get_global_rect()), "large starter entry fits its page")
	_check(book.reminder.get_global_rect().encloses(book.reminder.get_node("Hint").get_global_rect()), "large ownership hint stays on paper")
	if rendered:
		var figure = _named("BookIllustration")
		_check(figure.stage != null and not figure.turn and figure.stage.render_target_update_mode != SubViewport.UPDATE_ALWAYS, "reduced motion uses a static on-demand view")
	var previous: Dictionary = book.groups.duplicate(true)
	book.update_records({})
	await _settle()
	_check(book.item_buttons.is_empty() and book.selected.is_empty() and _views() == 0 and not _copy().contains("护目镜"), "an empty projection clears stale text and models")
	book.update_records(previous)
	await _settle()
	_check(book.selected == "item:eq_goggles" and book.item_buttons.size() == 3, "the first readable record returns with the data")
	await _click(_named("BookReturn"))
	_check(not book.visible and dock.has_focus() and returns == 2, "return button restores lobby focus")
	await _finish()


func _open(dock: Button) -> void:
	await _click(dock)
	book = app.field_book
	# The dummy display driver clamps popup_centered to its 1x1 screen.
	if book != null and DisplayServer.get_name() == "headless":
		book.size = root.size
		await _settle()


func _copy() -> String:
	var parts := PackedStringArray()
	for node: Label in book.paper.find_children("*", "Label", true, false):
		if node.is_visible_in_tree():
			parts.append(node.text)
	for button: Button in book.item_buttons:
		parts.append(button.text)
	return "\n".join(parts)


func _views() -> int:
	return book.find_children("*", "SubViewport", true, false).size()


func _focused_id() -> String:
	var owner: Control = book.gui_get_focus_owner()
	return str(owner.get_meta("entry_id", "")) if owner != null else ""


func _named(id: String) -> Control:
	return book.find_child(id, true, false) as Control


func _search(value: String) -> void:
	book.search.text = value
	book.search.text_changed.emit(value)


func _click(control: Control, drag := Vector2.ZERO, point := Vector2(0.5, 0.5), button := MOUSE_BUTTON_LEFT) -> void:
	var pos := control.get_global_transform_with_canvas() * (control.size * point)
	if control.get_window() != root:
		pos += Vector2(control.get_window().position)
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion, true)
	await process_frame
	for down in [true, false]:
		if not down and drag != Vector2.ZERO:
			pos += drag
			motion.position = pos
			motion.global_position = pos
			motion.relative = drag
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(motion, true)
			await process_frame
		var event := InputEventMouseButton.new()
		event.position = pos
		event.global_position = pos
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down and button == MOUSE_BUTTON_LEFT else 0
		event.button_index = button
		event.pressed = down
		root.push_input(event, true)
		await process_frame
	await _settle()


func _key(code: Key, ctrl := false, unicode := 0) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.ctrl_pressed = ctrl
		event.unicode = unicode
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event, true)
	await _settle()


func _settle() -> void:
	for i in 4:
		await process_frame


func _check(ok: bool, description: String) -> bool:
	checks += 1
	if not ok:
		failures.append(description)
	return ok


func _finish() -> void:
	app.queue_free()
	await _settle()
	for failure in failures:
		push_error("RECOVERY_BOOK: " + failure)
	print("RECOVERY_BOOK checks=%d failed=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
