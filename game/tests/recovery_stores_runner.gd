extends SceneTree
const Inventory := preload("res://scripts/ui/main_menu/hall_inventory_window.gd")
const InputProfile := preload("res://scripts/core/input/runtime_input_profile.gd")
const Arsenal := preload("res://scripts/gameplay/combat/field_weapons.gd")
var failures := {}
var checks := 0
var target := &""


func _initialize() -> void:
	_run.call_deferred()


func _expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures[message] = int(failures.get(message, 0)) + 1


func _settle() -> void:
	for i in 4:
		await process_frame


func _run() -> void:
	InputProfile.install()
	root.gui_embed_subwindows = true
	var menu := Control.new()
	root.add_child(menu)
	var win := Inventory.new()
	win.visible = false
	menu.add_child(win)
	if win.has_signal(&"manage_requested"):
		win.connect(&"manage_requested", func(id: StringName): target = id)
	else:
		_expect(false, "no link to preparation")
	var meta := {"tutorial_completed": false, "unlocked_weapon_ids": Arsenal.weapon_ids(), "warehouse_items": []}
	var snapshot := {"meta_progress_summary": meta, "run_active": false}
	win.display("gear", snapshot)
	await _settle()
	_expect(win.gui_get_focus_owner() == win.canvas.get_node("Outfitter/axe"), "no default keyboard focus")
	for id in win.rack_ids:
		win._weapon_turn(win.rack_ids.find(id))
		await _settle()
		_expect(win.chosen == id, "selection lost")
		_expect(win.gui_get_focus_owner() == win.canvas.get_node("Outfitter/" + id), "focus lost")
		var action := win.canvas.get_node_or_null("Outfitter/Equip") as Button
		_expect(action != null and action.disabled == (id == Arsenal.AXE), "selected status unclear")
		var view := win.canvas.get_node_or_null("Outfitter/WeaponPose")
		_expect(view is TextureRect and view.texture != null, "character missing")
		if win.get("fitting") != null:
			_expect(win.fitting.body.current_weapon == id, "3D preview stale")
	win.hide()
	win.display("warehouse", snapshot)
	await _settle()
	_expect(win.canvas.get_node_or_null("Stockroom/Shelves/Manage") == null, "premature supply link")
	_expect(win.gui_get_focus_owner() != null, "empty shelves keyboard dead end")
	meta.tutorial_completed = true
	meta.profile_level = 2
	for index in 25:
		meta.warehouse_items.append({"item_id": "part_%d" % index, "quantity": index + 1,
			"display_name": "零件%d" % index, "main_type": "equipment" if index % 2 else "consumable"})
	win.hide()
	win.display("warehouse", snapshot)
	await _settle()
	_expect(win._stock_pages() == 2 and win.stock_total == 325, "incorrect stock count")
	_expect(win.gui_get_focus_owner() == win.stock_body.get_node("FirstItem"), "missing first item focus")
	win._stock_jump(1)
	await _settle()
	_expect(win.stock_page == 1, "last page missing")
	var first := win.stock_body.get_node("FirstItem") as Button
	first.pressed.emit()
	await _settle()
	_expect(win.stock_body.has_node("StockDetail") and win.selected_item != "", "stock selection missing")
	win._stock_filter("equipment")
	await _settle()
	_expect(win.stock_page == 0 and win.stock_keys.size() == 12, "type filter")
	win.stock_query = "零件1"
	win._stock_restart()
	await _settle()
	_expect(win.stock_keys.size() == 6 and win.selected_item.is_empty(), "filter + search mismatch")
	var manage := win.stock_body.get_node_or_null("Manage") as Button
	_expect(manage != null and not manage.disabled, "no route to manage supplies")
	if manage != null:
		manage.pressed.emit()
		await _settle()
		_expect(target == &"warehouse" and not win.visible, "wrong dock or opening behind window")
	snapshot.run_active = true
	win.hide()
	win.display("warehouse", snapshot)
	await _settle()
	_expect(not win.stock_body.has_node("Manage"), "management while exploring")
	win.hide()
	win.display("gear", snapshot)
	await _settle()
	win._inspect_weapon(Arsenal.RIFLE)
	var locked := win.canvas.get_node_or_null("Outfitter/Equip") as Button
	_expect(locked != null and locked.disabled, "can change loadout during run")
	win.hide()
	menu.queue_free()
	await _settle()
	print("RECOVERY_STORES=%s checks=%d errors=%s" % ["PASS" if failures.is_empty() else "FAIL", checks, failures])
	quit(0 if failures.is_empty() else 1)

