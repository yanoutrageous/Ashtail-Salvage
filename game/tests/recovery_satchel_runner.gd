extends SceneTree
## Field satchel interaction and layout checks. Uses catalog data, no saved run.

const Bag := preload("res://scripts/ui/inventory/inventory_panel.gd")
const Items := preload("res://scripts/core/content/z2_item_catalog.gd")
const Profiles := preload("res://scripts/ui/shell/ui_layout_profile.gd")

var bag: InventoryPanel
var failures := PackedStringArray()
var checks := 0
var requests := PackedStringArray()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var outside := Button.new()
	root.add_child(outside)
	bag = Bag.new()
	root.add_child(bag)
	bag.use_item_requested.connect(func(id: String): requests.append("use:" + id))
	bag.drop_item_requested.connect(func(id: String): requests.append("drop:" + id))
	var ration := _item("con_ration")
	var sample := _snapshot([ration])
	for size: Vector2i in [Vector2i(960, 540), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]:
		for factor: float in [1.0, 1.25, 1.5]:
			root.size = size
			var profile := Profiles.profile_for_size(Vector2(size))
			profile.merge({"actual_viewport_size": size, "ui_scale_factor": factor}, true)
			bag.apply_layout_profile(profile)
			bag.apply_snapshot(sample)
			bag.show_panel()
			await _frames()
			var scope := "%s @ %.2f " % [size, factor]
			var rect := bag.get_global_rect()
			_check(Rect2(Vector2.ZERO, Vector2(size)).encloses(rect) and rect.get_center().distance_to(Vector2(size) / 2) < 1, scope + "off center " + str(rect))
			_check(rect.encloses(bag.title_label.get_global_rect()) and rect.encloses(bag.close_button.get_global_rect()), scope + "header")
			_check(bag.item_scroll.get_global_rect().end.x < bag.detail_scroll.get_global_rect().position.x and bag.item_list.size.x <= bag.item_scroll.size.x + 1, scope + "clipped columns")
			_check(bag.detail_scroll.size.y >= bag.tooltip_label.size.y - 1 and bag.tooltip_label.get_theme_font_size("font_size") >= roundi(15 * factor), scope + "ordinary detail overflow")
			bag.hide_panel()

	await _check_states()
	await _check_input()
	bag.queue_free()
	outside.queue_free()
	await _frames()
	for message in failures:
		printerr("SATCHEL: ", message)
	print("RECOVERY_SATCHEL=", "PASS" if failures.is_empty() else "FAIL", " checks=", checks, " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)


func _check_states() -> void:
	var heal := {"status": "use_consumable", "item": _item("con_ration"),
		"effect_result": {"preview": {"before": {"hp": 97}, "after": {"hp": 100}}}}
	bag.show_command_result({"accepted": true, "action_result": heal})
	_check(bag.last_result_label.text.contains("压缩饼") and bag.last_result_label.text.contains("+3"), "receipt lost the actual recovery amount")
	bag.apply_snapshot(_snapshot([]))
	bag.show_panel()
	await _frames()
	_check(root.gui_get_focus_owner() == bag.close_button and bag.first_item_button == null, "empty bag focus")
	_check(bag.detail_column.is_visible_in_tree() and not bag.item_name.text.is_empty(), "empty bag lost paper guidance")
	await _tap(KEY_TAB)
	_check(root.gui_get_focus_owner() == bag.close_button, "empty bag Tab left the modal")
	var full := _snapshot([_item("con_ration"), _item("con_hemostatic_clasp"), _item("con_ledger_seal_paper"), _item("con_countdown_pill")])
	full.merge({"equipment_used": 29, "equipment_capacity": 29, "backpack_used": 81, "backpack_capacity": 81}, true)
	bag.apply_snapshot(full)
	await _frames()
	_check(bag.summary_label.text.contains("29/29") and bag.summary_label.text.contains("81/81") and bag.summary_label.text.count("已满") == 2, "independent full loads")
	_check(_button(0, "Use").disabled and _button(1, "Use").disabled and _button(2, "Use").disabled, "full HP / conditional heal / insufficient coins")
	_button(0, "Item").grab_focus()
	await _tap(KEY_RIGHT)
	_check(root.gui_get_focus_owner() == _button(0, "Drop"), "Right left a row with disabled Use")
	await _tap(KEY_LEFT)
	_check(root.gui_get_focus_owner() == _button(0, "Item"), "Left selected a disabled action")
	await _click(_button(0, "Use").get_global_rect().get_center())
	_check(requests.is_empty() and bag.detail_column.is_visible_in_tree() and _has_copy("生命已满"), "blocked use sent command or lacked a reason")
	_button(3, "Item").grab_focus()
	await _frames()
	_check(_has_copy("生命上限") and _has_copy("15") and _has_copy("压力") and _has_copy("12"), "use costs missing")
	_check(_has_copy("限用") and _has_copy("1 次"), "one-use item has no advance warning")
	full.settlement_log = [{"type": &"drop", "item_id": "con_countdown_pill"}, {"type": &"consume_item", "item_id": "con_salvage_seal"}]
	bag.apply_snapshot(full)
	await _frames()
	_check(not _button(3, "Use").disabled, "drop or other item consumed a use")
	full.settlement_log.append({"type": &"consume_item", "item_id": "con_countdown_pill", "instance_id": "other_copy"})
	bag.apply_snapshot(full)
	await _frames()
	_check(_button(3, "Use").disabled and _has_copy("使用上限"), "already spent per-run use still enabled on another copy")
	full.settlement_log = []
	bag.apply_snapshot(full)
	await _frames()
	_check(not _button(3, "Use").disabled, "per-run limit leaked into a fresh ledger")
	full.hp = 50
	full.run_black_coin = 1
	bag.apply_snapshot(full)
	await _frames()
	_check(not _button(0, "Use").disabled and _button(1, "Use").disabled and _button(2, "Use").disabled, "half-health or currency rounding boundary")
	full.hp = 49
	full.run_black_coin = 2
	bag.apply_snapshot(full)
	await _frames()
	_check(not _button(1, "Use").disabled and not _button(2, "Use").disabled, "usable item remained disabled")
	var unbound := _item("con_ration")
	unbound.erase("instance_id")
	bag.set_ui_scale_factor(1.0)
	bag.apply_snapshot(_snapshot([_item("con_ration"), _item("con_ration", "2")]))
	bag.set_ui_scale_factor(1.5)
	await _frames()
	var row := _button(0, "Item")
	var amount := row.get_node("InventoryStackWeight") as Label
	_check(row.get_global_rect().encloses(amount.get_global_rect()) and row.get_theme_stylebox("normal").content_margin_right >= amount.get_minimum_size().x + 12, "changing scale did not reserve space for stacked weight")
	var partial := _snapshot([unbound])
	partial.hp = 60
	partial.equipped_items = [_item("eq_old_vest")]
	bag.apply_snapshot(partial)
	await _frames()
	_check(_button(0, "Drop").disabled and _button(0, "Use").disabled, "unbound item could dispatch a default target")
	_check(not _button(1, "Drop").visible and not _button(1, "Use").visible, "equipped item exposes actions")
	var long_item := _item("col_01")
	long_item.display_name = "远征回收队遗失的超长物品名称".repeat(7)
	long_item.short_description = "藏品说明".repeat(90) + "末行"
	var snapshot := _snapshot([long_item])
	bag.apply_snapshot(snapshot)
	bag.apply_opening_state({"status": "selected", "selected": "dismantle", "effect_state": {}}, snapshot.inventory_items)
	await _frames()
	_check(bag.get_global_rect().end.x <= root.size.x and bag.item_scroll.get_global_rect().encloses(_button(0, "Drop").get_global_rect()), "long name pushed actions off screen")
	_check(bag.tooltip_label.text.contains(long_item.display_name) and bag.tooltip_label.text.contains("末行"), "full name or description lost")
	_check(bag.opening_item_choice.selected == 0 and bag.find_child("DismantleOpening_scan", true, false).disabled, "implicit dismantle target")
	_button(0, "Item").grab_focus()
	await _tap(KEY_PAGEDOWN)
	_check(bag.detail_scroll.scroll_vertical > 0, "keyboard cannot read long detail")
	_button(0, "Drop").grab_focus()
	await _tap(KEY_RIGHT)
	_check(root.gui_get_focus_owner() == bag.opening_item_choice, "cannot reach opening tools with arrows")
	bag.opening_item_choice.grab_focus()
	await _tap(KEY_DOWN)
	var next := root.gui_get_focus_owner() as Button
	_check(next != null and not next.disabled and bag.is_ancestor_of(next), "opening focus moved to a disabled tool")
	bag.opening_item_choice.grab_focus()
	await _tap(KEY_LEFT)
	_check(root.gui_get_focus_owner() == _button(0, "Item"), "leaving tools armed an item action")
	bag.opening_item_choice.grab_focus()
	bag.apply_opening_state({"status": "selected", "selected": "dismantle", "effect_state": {}}, snapshot.inventory_items)
	await _frames()
	_check(root.gui_get_focus_owner() == bag.opening_item_choice, "opening selector lost focus on refresh")
	var tool_calls: Array = []
	bag.opening_action_requested.connect(func(command: StringName, payload: Dictionary):
		tool_calls.append([command, payload.get("instance_id"), payload.get("tool")]))
	bag.opening_item_choice.select(1)
	bag.opening_item_choice.item_selected.emit(1)
	var dismantle := bag.find_child("DismantleOpening_scan", true, false) as Button
	_check(not dismantle.disabled, "explicit tool target did not enable dismantling")
	await _click(dismantle.get_global_rect().get_center())
	await _click(dismantle.get_global_rect().get_center(), true)
	_check(tool_calls == [[&"dismantle_opening_item", long_item.instance_id, "scan"]], "pending dismantle targeted the wrong item or repeated")
	var tools := {"status": "selected", "selected": "dismantle", "effect_state": {"uses": 3}}
	bag.apply_opening_state(tools, snapshot.inventory_items)
	await _frames()
	_check(bag.opening_item_choice.disabled and bag.find_child("DismantleOpening_scan", true, false).disabled, "spent tool still enabled")
	tools.effect_state.uses = 0
	bag.apply_opening_state(tools, [_item("con_ration")])
	await _frames()
	_check(bag.opening_item_choice.disabled and bag.opening_item_choice.item_count == 1, "offered a consumable for dismantling")
	bag.apply_opening_state(tools, snapshot.inventory_items)
	var small := Vector2i(960, 540)
	bag.apply_layout_profile({"actual_viewport_size": small, "ui_scale_factor": 1.5, "is_low_resolution": true})
	bag.apply_snapshot(_snapshot([_item("con_countdown_pill"), long_item]))
	bag.show_command_result({"ok": true, "action_result": {"status": "dropped", "item": long_item}})
	await _frames()
	_check(Rect2(Vector2.ZERO, Vector2(small)).encloses(bag.get_global_rect()) and bag.get_global_rect().encloses(bag.last_result_label.get_global_rect()), "small layout overflows with tools and a long receipt")
	bag.apply_opening_state({}, [])
	bag.show_command_result({})
	bag.apply_snapshot(_snapshot([_item("con_scan_pin"), _item("con_ledger_seal_paper")]))
	_button(0, "Item").grab_focus()
	await _frames()
	await _tap(KEY_PAGEDOWN)
	_button(1, "Item").grab_focus()
	await _frames()
	_check(bag.detail_scroll.scroll_vertical == 0, "new item did not start at the top")
	_check(bag.detail_scroll.get_v_scroll_bar().max_value >= bag.detail_scroll.get_child(0).size.y - 1, "stale scroll range after a longer description")
	await _tap(KEY_PAGEDOWN)
	_check(bag.item_flavor.get_global_rect().end.y <= bag.detail_scroll.get_global_rect().end.y + 1, "page down used the previous item's scroll range")
	bag.hide_panel()
	var profile := Profiles.profile_for_resolution(&"1280x720")
	profile.ui_scale_factor = 1.5
	bag.apply_layout_profile(profile)


func _check_input() -> void:
	requests.clear()
	var items := [_item("con_hard_shell_patch"), _item("col_01")]
	for i in 14:
		items.append(_item("col_04", str(i)))
		items.back().display_name += str(i)
	bag.apply_snapshot(_snapshot(items))
	bag.show_panel()
	await _frames()
	bag.close_button.grab_focus()
	await _tap(KEY_DOWN)
	_check(root.gui_get_focus_owner() == _button(0, "Item"), "Down from close armed an action")
	await _tap(KEY_RIGHT)
	_check(root.gui_get_focus_owner() == _button(0, "Use"), "Right went to another row instead of Use")
	await _tap(KEY_RIGHT)
	_check(root.gui_get_focus_owner() == _button(0, "Drop"), "Right did not reach the same item's Drop")
	await _tap(KEY_LEFT)
	_check(root.gui_get_focus_owner() == _button(0, "Use"), "Left did not return to the same item's Use")
	var use := _button(0, "Use")
	use.grab_focus()
	await _hover(_button(1, "Item").get_global_rect().get_center())
	await _tap(KEY_ENTER)
	_check(requests.is_empty() and bag.tooltip_label.text.contains("旧螺母"), "mouse preview left a different action armed")
	await _hover(Vector2(10, 10))
	_button(0, "Item").grab_focus()
	for index in items.size() - 1:
		await _tap(KEY_DOWN)
	var last := items.size() - 1
	_check(root.gui_get_focus_owner() == _button(last, "Item") and bag.item_scroll.get_global_rect().grow(1).encloses(_button(last, "Item").get_global_rect()), "arrows cannot reach the last complete row")
	_button(last, "Drop").grab_focus()
	await _tap(KEY_TAB)
	_check(root.gui_get_focus_owner() == bag.close_button, "Tab left the modal")
	_button(last, "Drop").grab_focus()
	bag.item_scroll.scroll_vertical = 0
	await _frames()
	await _tap(KEY_ENTER)
	_check(requests.is_empty() and root.gui_get_focus_owner() == _button(last, "Item") and bag.item_scroll.scroll_vertical > 0, "Enter dispatched an offscreen action")
	_button(last, "Drop").grab_focus()
	bag.apply_snapshot(_snapshot(items))
	bag.apply_snapshot(_snapshot(items))
	await _frames()
	_check(root.gui_get_focus_owner() == _button(last, "Drop") and bag.item_scroll.scroll_vertical > 0, "refresh lost action or scroll position")
	items.pop_back()
	bag.apply_snapshot(_snapshot(items))
	await _frames()
	_check(root.gui_get_focus_owner() == _button(last - 1, "Item"), "removal should select the closest information row")
	var at := _button(last - 1, "Drop").get_global_rect().get_center()
	requests.clear()
	await _click(at)
	await _click(at, true)
	_check(requests == PackedStringArray(["drop:col_0412"]), "double click submitted multiple drops " + str(requests))
	await _click(at)
	_check(requests.size() == 2, "deliberate next action was swallowed")


func _item(id: String, suffix := "") -> Dictionary:
	var item := Items.definition(id)
	item.instance_id = id + suffix
	return item


func _snapshot(items: Array) -> Dictionary:
	return {"hp": 100, "max_hp": 100, "run_black_coin": 0, "inventory_items": items,
		"equipment_used": 4, "equipment_capacity": 100, "backpack_used": 0, "backpack_capacity": 100}


func _button(index: int, action: String) -> Button:
	return bag.item_list.get_child(index).get_node("Inventory" + action + "Button") as Button


func _has_copy(text: String) -> bool:
	for label: Label in bag.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.text.contains(text):
			return true
	return false


func _tap(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = down
		root.push_input(event, true)
		await process_frame


func _hover(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2.ONE
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	await process_frame


func _click(point: Vector2, twice := false) -> void:
	await _hover(point)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.double_click = twice and down
		event.position = point
		event.global_position = point
		root.push_input(event, true)
		await process_frame


func _frames() -> void:
	for i in 5:
		await process_frame


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
