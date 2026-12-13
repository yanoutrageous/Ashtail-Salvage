extends SceneTree
## Survey controls consume public cells. An inventory preview must never submit a room action.
const Overlay := preload("res://scenes/ui/map_overlay/map_overlay_panel.tscn")
const Mini := preload("res://scenes/ui/minimap/minimap_panel.tscn")
const Profiles := preload("res://scripts/ui/shell/ui_layout_profile.gd")
var failures: Array[String] = []
var actions: Array[Dictionary] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures.append(why)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	for edge: int in [3, 5, 7, 10, 13]:
		for scale_factor: float in [1.0, 1.5]:
			await _survey(Vector2i(edge, 2 if edge == 3 else edge), scale_factor)
	for error in failures:
		print("SURVEY_FAILURE ", error)
	print("RECOVERY_SURVEY=%s checks=%d failures=%d" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)


func _survey(dimensions: Vector2i, factor: float) -> void:
	var scope := "%s @%d " % [dimensions, roundi(factor * 100)]
	var snapshot := {"KnownMap": {"width": dimensions.x, "height": dimensions.y, "player_pos": Vector2i.ZERO, "public_cells": [
		{"pos": Vector2i.ZERO, "known_state": &"explored", "room_type": &"Spawn", "adjacent_mines": 1},
		{"pos": Vector2i.RIGHT, "known_state": &"unknown", "room_type": &"Chest", "adjacent_mines": 8},
		{"pos": Vector2i(2, 0), "known_state": &"scanned", "room_type": &"Monster", "adjacent_mines": 0},
		{"pos": Vector2i.DOWN, "known_state": &"unknown", "flagged": true, "room_type": &"Mine", "adjacent_mines": 7},
		{"pos": Vector2i.ONE, "known_state": &"explored", "adjacent_mines": 2, "return_eligibility": {"eligible": true}},
	]}}
	var vm := MiniMapViewModel.build_from_run_map_snapshot(snapshot)
	var original := vm.room_markers.duplicate(true)
	var profile := Profiles.desktop_profile()
	profile.ui_scale_factor = factor
	var host := Control.new()
	host.size = Vector2(1280, 720)
	root.add_child(host)
	var drawer := Control.new()
	drawer.name = "InventoryPanel"
	drawer.hide()
	host.add_child(drawer)
	var mini := Mini.instantiate() as MiniMapPanel
	host.add_child(mini)
	mini.size = Vector2(163, 144)
	mini.apply_view_model(vm)
	var map := Overlay.instantiate() as MapOverlayPanel
	host.add_child(map)
	actions.clear()
	map.cell_action_requested.connect(func(marker: Dictionary): actions.append(marker))
	mini.open_map_requested.connect(map.show_overlay)
	map.apply_run_projection(vm, profile)
	await process_frame
	await process_frame
	var compact := mini.get_node("Grid") as GridContainer
	var tip := (compact.get_node("MiniMapCell_1_0") as Control).tooltip_text
	_check(tip.contains("展开") and not tip.contains("点击标记"), scope + "minimap click promises the wrong action")
	_check(Rect2(Vector2.ZERO, mini.size).encloses(compact.get_rect()), scope + "minimap clipped")
	var digit := compact.get_node("MiniMapCell_0_0/AdjacentMineCount") as Label
	_check(digit.get_theme_font_size("font_size") >= 10 and digit.size.y >= digit.get_line_height(), scope + "tiny risk digit")
	mini.offset_left += 50
	mini.offset_right += 50
	await process_frame
	_check(is_instance_valid(digit) and digit.is_inside_tree(), scope + "moving the HUD recreated the map")
	await _click(compact.get_global_rect().get_center())
	var content := map.get_node("Panel/Content")
	var grid := content.get_node("Grid") as GridContainer
	var action := content.get_node("SelectedAction") as Button
	var hidden := grid.get_node("MapCell_1_0") as Button
	_check(grid.get_child_count() == dimensions.x * dimensions.y and grid.columns == dimensions.x, scope + "wrong extent")
	_check(map.visible and map.selected_marker.pos == Vector2i.ZERO and not action.visible, scope + "open")
	_check(not hidden.has_node("SemanticMarker") and not hidden.has_node("AdjacentMineCount") and not hidden.tooltip_text.contains("宝箱"), scope + "hidden decoy")
	_check(grid.get_node("MapCell_2_0/AdjacentMineCount").text == "0" and not grid.get_node("MapCell_2_0").has_node("SemanticMarker"), scope + "scan")
	_check(grid.get_node("MapCell_0_1").get_meta("map_marker_state") == &"flagged" and not grid.get_node("MapCell_0_1").has_node("AdjacentMineCount"), scope + "flag leaks data")
	await _click(content.get_node("Legend").get_global_rect().get_center())
	await _key(KEY_RIGHT)
	_check(hidden.has_focus() and action.visible and actions.is_empty(), scope + "legend broke directional selection")
	hidden.grab_focus()
	await _key(KEY_TAB, true)
	_check(hidden.has_focus() and map.visible, scope + "held map shortcut moved focus")
	hidden.grab_focus()
	await _key(KEY_ENTER, false, func(): map.apply_run_projection(MiniMapViewModel.build_from_run_map_snapshot(snapshot), profile))
	_check(actions.size() == 1 and actions[0].pos == Vector2i.RIGHT, scope + "one accept across refresh")
	map.show_action_feedback(map.selected_marker, {"ok": false, "reason_code": "flag_not_learned"})
	map.apply_run_projection(vm, profile)
	await process_frame
	_check(content.get_node("Detail").text.contains("插旗") and not map.selected_feedback_text.is_empty(), scope + "rejection lost on refocus")
	await _key(KEY_ESCAPE)
	snapshot.KnownMap.player_pos = Vector2i.ONE
	map.apply_run_projection(MiniMapViewModel.build_from_run_map_snapshot(snapshot), profile)
	map.show_overlay()
	await process_frame
	_check(grid.get_node("MapCell_1_1").has_focus() and not action.visible, scope + "reopening after movement still targets a distant cell")
	await _key(KEY_ESCAPE)
	map.apply_run_projection(vm, profile)
	drawer.show()
	map.show_overlay()
	drawer.hide()
	await process_frame
	await _click(grid.get_node("MapCell_0_1").get_global_rect().get_center())
	await _click(grid.get_node("MapCell_1_1").get_global_rect().get_center())
	await _key(KEY_ENTER)
	_check(actions.size() == 1 and not action.visible and content.get_node("Footer").text.contains("只读"), scope + "preview submitted or advertised action")
	await _click(content.get_node("Title/Close").get_global_rect().get_center())
	_check(not map.visible and vm.room_markers == original, scope + "close mutated projection")
	var next := Vector2i(5, 5) if dimensions.x == 3 else Vector2i(3, 2)
	snapshot.KnownMap.width = next.x
	snapshot.KnownMap.height = next.y
	mini.apply_view_model(MiniMapViewModel.build_from_run_map_snapshot(snapshot))
	await process_frame
	_check(compact.size == Vector2(next) * mini.marker_size and Rect2(Vector2.ZERO, mini.size).encloses(compact.get_rect()), scope + "stale grid after map change")
	mini.size = Vector2(148, 127)
	await process_frame
	await process_frame
	_check(Rect2(Vector2.ZERO, mini.size).encloses(compact.get_rect()), scope + "stale grid after HUD resize")
	host.queue_free()
	await process_frame


func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame


func _key(code: Key, echo_only := false, refresh := Callable()) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	event.echo = echo_only
	root.push_input(event, true)
	if refresh.is_valid():
		refresh.call()
		await process_frame
		event.echo = true
		root.push_input(event, true)
	event.echo = false
	event.pressed = false
	root.push_input(event, true)
	await process_frame
