extends Control
class_name MapOverlayPanel

const RunUIViewModel := preload("res://scripts/ui/shell/run_ui_view_model.gd")
const UILayerContractScript := preload("res://scripts/ui/shell/ui_layer_contract.gd")
const StationSkin := preload("res://scripts/ui/shell/station_ui_skin.gd")
const RunVectorSkin := preload("res://scripts/ui/run_surface/run_vector_skin.gd")
const Art10UISkinKitScript := preload("res://scripts/presentation/art10_ui_skin_kit.gd")
const Art24MapOverlayLayoutScript := preload("res://scripts/presentation/art24/art24_map_overlay_layout.gd")
const SemanticActionHintScript := preload("res://scripts/core/input/semantic_action_hint.gd")
const MapCellLayerLayoutScript := preload("res://scripts/ui/map_shared/map_cell_layer_layout.gd")
const TITLE_BOARD := preload("res://assets/voxel/station/inscription.png")

signal cell_action_requested(marker: Dictionary)
signal close_requested

var view_model: MiniMapViewModel
var selected_feedback_text: String = ""
var selected_marker: Dictionary = {}
var layout_profile: Dictionary = {}
var layout_metrics: Dictionary = {}
var marker_size: Vector2 = Vector2(42, 42)
var title_font_size: int = 20
var footer_font_size: int = 13
var previous_focus_owner: Control
var ui_scale_factor := 1.0
const LEGACY_MAP_OVERLAY_VALIDATION_MARKER := "Click hidden cells to flag"


var _pending_projection_layout: Dictionary = {}
var _inventory_preview := false
var _last_open_origin := Vector2i(-1, -1)


func apply_run_projection(next_view_model: MiniMapViewModel, profile: Dictionary) -> void:
	# Changing input device refreshes the projection between button down and up.
	# Keep the actual pressed control alive if its public data did not change.
	var same_cells := visible and view_model != null and next_view_model != null \
		and view_model.room_markers == next_view_model.room_markers
	view_model = next_view_model
	if visible:
		apply_layout_profile(profile, same_cells)
	else:
		_pending_projection_layout = profile


func apply_view_model(next_view_model: MiniMapViewModel) -> void:
	view_model = next_view_model
	if not layout_profile.is_empty():
		apply_layout_profile(layout_profile)
	else:
		_rebuild_grid()


func apply_layout_profile(profile: Dictionary, same_cells := false) -> void:
	# An explicit layout update supersedes a snapshot deferred while closed.
	_pending_projection_layout = {}
	layout_profile = profile.duplicate(true)
	ui_scale_factor = Art10UISkinKitScript.normalize_runtime_ui_scale_factor(
		float(layout_profile.get("ui_scale_factor", ui_scale_factor))
	)
	layout_profile["ui_scale_factor"] = ui_scale_factor
	if is_inside_tree():
		layout_profile["actual_viewport_size"] = Vector2i(UILayerContractScript.viewport_size_from_profile(layout_profile).max(get_viewport_rect().size))
	set_meta("runtime_ui_scale_factor", ui_scale_factor)
	var is_low := bool(layout_profile.get("is_low_resolution", false))
	var is_high := bool(layout_profile.get("is_high_resolution", false))
	var grid_size := Vector2i(
		maxi(1, view_model.width if view_model != null else 10),
		maxi(1, view_model.height if view_model != null else 10)
	)
	var metrics := Art24MapOverlayLayoutScript.calculate(layout_profile, grid_size)
	if same_cells and metrics == layout_metrics:
		_refresh_footer_text()
		return
	layout_metrics = metrics
	title_font_size = Art10UISkinKitScript.scaled_font_size(20 if is_low else (24 if is_high else 22), ui_scale_factor)
	footer_font_size = Art10UISkinKitScript.scaled_font_size(15, ui_scale_factor)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	var dimmer := get_node_or_null("Dimmer") as ColorRect
	if dimmer != null:
		dimmer.color = Color(0.025, 0.043, 0.047, 0.56)
	var panel := get_node_or_null("Panel") as Control
	if panel != null:
		# Budget the real M7 grid dimensions plus title, feedback and frame
		# padding. This keeps 7x7, 10x10 and 13x13 maps inside the same ART24
		# fullscreen composition without returning to a narrow dialog.
		var cell_size := float(layout_metrics.get("marker_size", 36.0))
		marker_size = Vector2(cell_size, cell_size)
		panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_set_rect(panel, layout_metrics.get("panel_rect", Rect2(120, 18, 1040, 604)))
		_apply_overlay_panel_style(panel)
	var content := get_node_or_null("Panel/Content") as VBoxContainer
	if content != null:
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", int(layout_metrics.get("content_gap", 5)))
	_rebuild_grid()


func set_ui_scale_factor(value: float) -> void:
	var resolved := Art10UISkinKitScript.normalize_runtime_ui_scale_factor(value)
	ui_scale_factor = resolved
	set_meta("runtime_ui_scale_factor", resolved)
	if layout_profile.is_empty():
		_rebuild_grid()
		return
	layout_profile["ui_scale_factor"] = resolved
	apply_layout_profile(layout_profile)


func get_ui_scale_factor() -> float:
	return ui_scale_factor


func show_overlay() -> void:
	if visible:
		return
	# The modal stack hides the drawer immediately after show_overlay returns.
	# KnownMap.read_only describes every snapshot, including interactive maps.
	var drawer := get_node_or_null("../InventoryPanel") as Control
	_inventory_preview = drawer != null and drawer.is_visible_in_tree()
	# Keep a selection when reopening in place. After walking, start on the
	# player so pressing confirm cannot act on an old flag or return target.
	if view_model != null:
		for marker in view_model.room_markers:
			if marker.get("is_current", false):
				if _last_open_origin != marker.pos:
					selected_marker = {}
				_last_open_origin = marker.pos
				break
	selected_feedback_text = ""
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner != null and focus_owner != self and not is_ancestor_of(focus_owner):
		previous_focus_owner = focus_owner
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if get_parent() != null:
		get_parent().move_child(self, get_parent().get_child_count() - 1)
	if _pending_projection_layout.is_empty():
		_rebuild_grid()
	else:
		var profile := _pending_projection_layout
		_pending_projection_layout = {}
		apply_layout_profile(profile)
	call_deferred("_focus_preferred_control")


func hide_overlay() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().gui_release_focus()
	var focus_target := previous_focus_owner
	previous_focus_owner = null
	if is_instance_valid(focus_target):
		call_deferred("_restore_focus_reference_if_valid", weakref(focus_target))


func _restore_focus_reference_if_valid(reference: WeakRef) -> void:
	var focus_target: Variant = reference.get_ref() if reference != null else null
	if (
		focus_target is Control
		and is_instance_valid(focus_target)
		and not (focus_target as Control).is_queued_for_deletion()
		and (focus_target as Control).is_inside_tree()
		and (focus_target as Control).is_visible_in_tree()
		and (focus_target as Control).focus_mode != Control.FOCUS_NONE
	):
		(focus_target as Control).grab_focus()


func toggle_overlay() -> void:
	if visible:
		hide_overlay()
	else:
		show_overlay()


func _ready() -> void:
	Art10UISkinKitScript.apply_player_ui_theme(self)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Keep directional focus on cells rather than the full-screen backdrop.
	focus_mode = Control.FOCUS_NONE
	_apply_layer_order()
	$Panel.draw.connect(_draw_ledger)
	_rebuild_grid()


func _apply_layer_order() -> void:
	# The production input shield uses MODAL - 1 even for the read-only map.
	# Keep the whole map above it; lifting only cell icons leaves text dimmed.
	UILayerContractScript.apply_layer(self, &"modal")
	var dimmer := get_node_or_null("Dimmer") as CanvasItem
	if dimmer != null:
		dimmer.z_as_relative = true
		dimmer.z_index = 0
		if dimmer is Control:
			(dimmer as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := get_node_or_null("Panel") as CanvasItem
	if panel != null:
		panel.z_as_relative = true
		panel.z_index = 10
		if panel is Control:
			(panel as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	for path in ["Panel/Content", "Panel/Content/Title", "Panel/Content/Grid", "Panel/Content/Footer"]:
		var passthrough := get_node_or_null(path) as Control
		if passthrough != null:
			passthrough.mouse_filter = Control.MOUSE_FILTER_PASS


func _input(event: InputEvent) -> void:
	if not visible:
		return
	# A held Tab is also ui_focus_next. It must not advance the cursor.
	if event.is_echo() and (event.is_action_pressed("open_map", true) or event.is_action_pressed("ui_accept", true)):
		get_viewport().set_input_as_handled()
		return
	var right_click := event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT and (event as InputEventMouseButton).pressed
	var toggle_map := event.is_action_pressed("open_map")
	if event.is_action_pressed("cancel") or toggle_map or right_click:
		_request_user_close()
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventMouseButton):
		return
	var mouse_event := event as InputEventMouseButton
	if mouse_event.button_index != MOUSE_BUTTON_LEFT or not mouse_event.pressed:
		return
	if _point_hits_map_content(mouse_event.position):
		_focus_preferred_control()
		accept_event()
		return
	_request_user_close()
	accept_event()


func _point_hits_map_content(local_point: Vector2) -> bool:
	var root_rect := get_global_rect()
	for path in [
		"Panel/Content/Title",
		"Panel/Content/Grid",
		"Panel/Content/Detail",
		"Panel/Content/SelectedAction",
		"Panel/Content/Legend",
		"Panel/Content/Footer",
	]:
		var control := get_node_or_null(path) as Control
		if control == null or not control.visible:
			continue
		var global_rect := control.get_global_rect()
		var local_rect := Rect2(global_rect.position - root_rect.position, global_rect.size)
		if local_rect.has_point(local_point):
			return true
	return false


func _request_user_close() -> void:
	if not visible:
		return
	hide_overlay()
	close_requested.emit()


func preferred_focus_control() -> Control:
	var grid := get_node_or_null("Panel/Content/Grid") as GridContainer
	if grid != null:
		var preferred_pos := Vector2i(selected_marker.get("pos", Vector2i(-1, -1)))
		if preferred_pos.x >= 0 and preferred_pos.y >= 0:
			var preferred := grid.get_node_or_null("MapCell_%d_%d" % [preferred_pos.x, preferred_pos.y]) as Button
			if preferred != null and not preferred.is_queued_for_deletion():
				return preferred
		for child in grid.get_children():
			if child is Button and not child.is_queued_for_deletion():
				return child as Button
	return self


func _focus_preferred_control() -> void:
	if not visible:
		return
	var control := preferred_focus_control()
	if control != null and control.is_inside_tree():
		control.grab_focus()


func _rebuild_grid() -> void:
	# Hidden snapshots still update view_model and layout_profile. Opening the
	# overlay builds the latest cells once instead of rebuilding every run tick.
	if not is_visible_in_tree():
		return
	var grid := get_node_or_null("Panel/Content/Grid") as GridContainer
	var title := get_node_or_null("Panel/Content/Title") as Label
	var detail := _ensure_detail_label()
	var action_button := _ensure_action_button()
	_setup_legend()
	var footer := get_node_or_null("Panel/Content/Footer") as Label
	_order_content_sections()
	if grid == null:
		return
	var focus_pos := Vector2i(-1, -1)
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner != null and grid.is_ancestor_of(focus_owner) and focus_owner.has_meta("map_pos"):
		focus_pos = Vector2i(focus_owner.get_meta("map_pos", focus_pos))
	elif not selected_marker.is_empty():
		focus_pos = Vector2i(selected_marker.get("pos", focus_pos))
	var grid_gap := int(layout_metrics.get("grid_gap", 3 if marker_size.x <= 38.0 else 5))
	grid.add_theme_constant_override("h_separation", grid_gap)
	grid.add_theme_constant_override("v_separation", grid_gap)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not grid.draw.is_connected(_draw_scan_marks):
		grid.draw.connect(_draw_scan_marks)

	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

	_synchronize_selected_marker()
	_apply_overlay_text_hierarchy(title, detail, action_button, footer)
	if title != null:
		Art10UISkinKitScript.apply_composition_label(title, &"title", title_font_size, Color("#ffedbd"))
		title.add_theme_color_override("font_outline_color", Color("#321d12"))
		title.add_theme_constant_override("outline_size", 2)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.autowrap_mode = TextServer.AUTOWRAP_OFF
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.text = "区域扫描图"
		_setup_header(title)
	if detail != null:
		detail.visible = true
		Art10UISkinKitScript.apply_composition_label(detail, &"body", maxi(18, title_font_size - 4), PresentationTheme.text_color())
		detail.autowrap_mode = TextServer.AUTOWRAP_OFF
		detail.max_lines_visible = 1
		detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		detail.text = _selected_detail_text()
	if footer != null:
		Art10UISkinKitScript.apply_composition_label(footer, &"status", footer_font_size, Color("#cfdfd6"))
		footer.autowrap_mode = TextServer.AUTOWRAP_OFF
		footer.max_lines_visible = 1
		footer.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		footer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_refresh_footer_text()

	if view_model == null:
		return

	grid.columns = max(1, view_model.width)
	if view_model.width > 0 and view_model.height > 0:
		var markers_by_pos := _markers_by_position(view_model.room_markers)
		for y in range(view_model.height):
			for x in range(view_model.width):
				_add_marker_node(grid, _public_marker_or_unknown(markers_by_pos, Vector2i(x, y)))
	else:
		for marker in view_model.room_markers:
			_add_marker_node(grid, marker)
	_wire_action_focus_neighbors(grid, action_button)
	_refresh_selection_presentation()
	if visible and focus_pos != Vector2i(-1, -1):
		call_deferred("_focus_marker_position", focus_pos)


func _draw_scan_marks() -> void:
	var grid := $Panel/Content/Grid as GridContainer
	if view_model == null or grid.get_child_count() == 0:
		return
	var frame := Rect2(Vector2.ZERO, grid.size)
	grid.draw_rect(frame.grow(2.0), Color("#071514"))
	# Only the number publicly visible on the selected tile may reveal a range.
	# Clip the eight neighbors against real board edges, including 3 by 2.
	if _public_adjacent_mines(selected_marker) >= 0:
		var cell: Vector2i = selected_marker.pos
		var stride := marker_size + Vector2.ONE * float(layout_metrics.get("grid_gap", 2))
		var area := Rect2(Vector2(cell - Vector2i.ONE) * stride, stride * 2.0 + marker_size)
		var ring := area.intersection(frame)
		if ring.has_area():
			grid.draw_rect(ring.grow(1.0), Color("#406b62"))
			grid.draw_rect(ring.grow(1.0), Color("#80cdb2"), false, 2.0)
	# Brass registration marks and the selected row's pair of pointers are
	# outside the cells. They never cover a digit or become click targets.
	for edge: float in [0.0, grid.size.x]:
		var direction := -1.0 if edge == 0.0 else 1.0
		var inset := Vector2(edge + direction * 5, 0)
		var extent := clampf(grid.position.x - 11.0, 6.0, 74.0)
		for y: float in [0.0, grid.size.y]:
			var at := inset + Vector2(0, y)
			grid.draw_line(at, at + Vector2(direction * extent, 0), Color("#91734b"), 2.0)
			grid.draw_line(at, at + Vector2(0, 12 if y == 0 else -12), Color("#ddb573"), 2.0)
		for row in view_model.height:
			var py := floorf(row * (marker_size.y + float(layout_metrics.get("grid_gap", 2))) + marker_size.y * 0.5)
			var here := row == Vector2i(selected_marker.get("pos", Vector2i(-1, -1))).y
			var at := inset + Vector2(0, py)
			if here:
				var tail := at + Vector2(direction * minf(10, extent), 0)
				grid.draw_colored_polygon(PackedVector2Array([at, tail + Vector2.UP * 6, tail + Vector2.DOWN * 6]), StationSkin.BRASS)
			else:
				grid.draw_line(at, at + Vector2(direction * minf(5, extent), 0), Color("#57776d"))


func _add_marker_node(grid: GridContainer, marker: Dictionary) -> void:
	var theme_key := StringName(marker.get("theme_key", &"mini.normal"))
	var label_text := String(marker.get("label", "?"))
	var button := Button.new()
	var marker_pos: Vector2i = marker.get("pos", Vector2i.ZERO)
	var state := PresentationMapping.map_marker_state(marker)
	button.name = "MapCell_%d_%d" % [marker_pos.x, marker_pos.y]
	button.set_meta("map_pos", marker_pos)
	button.set_meta("map_marker", marker.duplicate(true))
	button.set_meta("map_marker_state", state)
	button.custom_minimum_size = marker_size
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_ALL
	button.text = ""
	button.clip_contents = true
	button.tooltip_text = String(marker.get("detail_text", marker.get("tooltip", "")))
	if _can_act_on(marker):
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.tooltip_text += "\n点击%s" % String(marker.get("action_label", ""))
	var marker_color := PresentationTheme.color_for_key(theme_key)
	if label_text == "?":
		marker_color = Color(0.58, 0.72, 0.68, 0.74)
	button.add_theme_color_override("font_color", marker_color)
	button.add_theme_font_size_override("font_size", maxi(13, int(min(marker_size.x, marker_size.y) * 0.52)))
	var selected := _is_selected_marker(marker)
	var adjacent := _public_adjacent_mines(marker)
	var layer_layout := MapCellLayerLayoutScript.calculate(marker_size, adjacent >= 0)
	button.set_meta("map_cell_layer_layout", layer_layout.duplicate(true))
	button.set_meta("map_cell_clip_contract", true)
	_apply_marker_button_style(button, state)
	var texture := RunVectorSkin.map_symbol(state, Rect2(layer_layout.semantic_rect).size.x)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if texture != null:
		var semantic_icon := TextureRect.new()
		semantic_icon.name = "SemanticMarker"
		semantic_icon.texture = texture
		if texture.get_width() <= Rect2(layer_layout.semantic_rect).size.x:
			semantic_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		semantic_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		semantic_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		semantic_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		semantic_icon.z_index = int(layer_layout.get("semantic_z", 20))
		MapCellLayerLayoutScript.apply_rect(semantic_icon, Rect2(layer_layout.get("semantic_rect", Rect2())))
		button.add_child(semantic_icon)
		button.set_meta("semantic_texture", texture)
	elif state not in [&"unknown", &"scanned", &"explored"]:
		var semantic_fallback := Label.new()
		semantic_fallback.name = "SemanticFallback"
		semantic_fallback.text = label_text
		semantic_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		semantic_fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		semantic_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		semantic_fallback.z_index = int(layer_layout.get("semantic_z", 20))
		semantic_fallback.add_theme_color_override("font_color", marker_color)
		semantic_fallback.add_theme_font_size_override("font_size", maxi(11, int(min(marker_size.x, marker_size.y) * 0.42)))
		MapCellLayerLayoutScript.apply_rect(semantic_fallback, Rect2(layer_layout.get("semantic_rect", Rect2())))
		button.add_child(semantic_fallback)
	var focus_outline := Control.new()
	focus_outline.name = "FocusSelectionOutline"
	focus_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_outline.z_index = int(layer_layout.get("focus_z", 40))
	focus_outline.visible = selected
	focus_outline.draw.connect(_draw_selection.bind(focus_outline, state))
	MapCellLayerLayoutScript.apply_rect(focus_outline, Rect2(layer_layout.get("focus_rect", Rect2())))
	button.add_child(focus_outline)
	button.self_modulate = _modulate_for_marker_state(state, selected)
	button.pressed.connect(func() -> void: _activate_marker(marker))
	button.focus_entered.connect(_select_marker.bind(marker))
	_add_adjacent_mine_count(button, marker, layer_layout)
	grid.add_child(button)


func _add_adjacent_mine_count(button: Button, marker: Dictionary, layer_layout: Dictionary = {}) -> void:
	var adjacent := _public_adjacent_mines(marker)
	if adjacent < 0:
		return
	if layer_layout.is_empty():
		layer_layout = MapCellLayerLayoutScript.calculate(button.custom_minimum_size, true)
	var count_rect := Rect2(layer_layout.get("count_rect", Rect2()))
	var badge_background := ColorRect.new()
	badge_background.name = "AdjacentMineBadgeBackground"
	badge_background.color = Color(0.015, 0.025, 0.028, 0.92)
	badge_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_background.z_index = int(layer_layout.get("count_z", 30))
	MapCellLayerLayoutScript.apply_rect(badge_background, count_rect)
	button.add_child(badge_background)
	var count_label := Label.new()
	count_label.name = "AdjacentMineCount"
	button.add_child(count_label)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count_label.z_index = int(layer_layout.get("count_z", 30)) + 1
	var count_font := MapCellLayerLayoutScript.count_font()
	count_label.add_theme_font_override("font", count_font)
	count_label.add_theme_font_size_override("font_size", MapCellLayerLayoutScript.count_font_size(count_font, count_rect.size.y, 32))
	count_label.add_theme_constant_override("line_spacing", 0)
	count_label.add_theme_color_override("font_color", MapCellLayerLayoutScript.count_color(adjacent))
	count_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.03, 1.0))
	count_label.add_theme_constant_override("outline_size", 1)
	count_label.text = str(adjacent)
	MapCellLayerLayoutScript.apply_rect(count_label, count_rect)
	# Entering the themed tree can temporarily retain Label's previous minimum
	# height. Re-assert the authored badge extent at idle before the next draw.
	count_label.set_deferred("size", count_rect.size)


func _set_rect(control: Control, rect: Rect2) -> void:
	if control == null:
		return
	control.offset_left = rect.position.x
	control.offset_top = rect.position.y
	control.offset_right = rect.position.x + rect.size.x
	control.offset_bottom = rect.position.y + rect.size.y


func _setup_header(title: Label) -> void:
	var dimensions := title.get_node_or_null("Dimensions") as Label
	var close := title.get_node_or_null("Close") as Button
	var plaque := title.get_node_or_null("ScanBoard") as NinePatchRect
	if dimensions == null:
		plaque = StationSkin.add_plate(title, "ScanBoard", Rect2(), TITLE_BOARD)
		plaque.show_behind_parent = true
		plaque.draw.connect(_draw_lamps.bind(plaque))
		RunVectorSkin.emblem(title, RunVectorSkin.MAP, 30).name = "ScanEmblem"
		dimensions = Label.new()
		dimensions.name = "Dimensions"
		dimensions.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dimensions.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.add_child(dimensions)
		close = Button.new()
		close.name = "Close"
		close.text = "关闭"
		close.focus_mode = Control.FOCUS_ALL
		close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		StationSkin.style_button(close, &"normal", &"normal", 18, 18)
		close.pressed.connect(_request_user_close)
		title.add_child(close)
	var width := float(layout_metrics.get("text_width", 620.0))
	var height := float(layout_metrics.get("title_height", 42.0))
	var close_w := roundf(108 * minf(ui_scale_factor, 1.2))
	var plaque_w := roundf(190 * minf(ui_scale_factor, 1.4))
	_set_rect(plaque, Rect2(floorf((width - plaque_w) * 0.5), 0, plaque_w, height))
	_set_rect(title.get_node("ScanEmblem"), Rect2(7, floorf((height - 30) * 0.5), 30, 30))
	dimensions.text = "%d × %d" % [view_model.width, view_model.height] if view_model != null else ""
	Art10UISkinKitScript.apply_composition_label(dimensions, &"body", footer_font_size + 1, StationSkin.INK)
	dimensions.autowrap_mode = TextServer.AUTOWRAP_OFF
	_set_rect(dimensions, Rect2(48, 0, 166, height))
	close.add_theme_font_size_override("font_size", footer_font_size + 1)
	RunVectorSkin.set_icon(close, RunVectorSkin.CLOSE, roundi(20 * minf(1.3, ui_scale_factor)))
	_set_rect(close, Rect2(width - close_w - 4, 1, close_w, height - 2))


func _draw_lamps(board: NinePatchRect) -> void:
	# A pair of short brass lamps like those over the mine doors.
	for x: float in [-25.0, board.size.x + 25.0]:
		var p := Vector2(x, floorf(board.size.y * 0.54))
		for radius in range(26, 6, -2):
			board.draw_circle(p, radius, Color(1.0, 0.57, 0.16, 0.035))
		board.draw_rect(Rect2(x - 1, -6, 2, p.y), Color("#87673d"))
		board.draw_rect(Rect2(p - Vector2(8, 12), Vector2(16, 24)), Color("#39271a"))
		board.draw_rect(Rect2(p - Vector2(6, 10), Vector2(12, 20)), Color("#b4783b"))
		board.draw_rect(Rect2(p - Vector2(9, 8), Vector2(18, 2)), Color("#f7b85a"))
		board.draw_rect(Rect2(p - Vector2(7, 6), Vector2(14, 14)), Color("#ff9835"))
		board.draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color("#fff5b7"))


func _setup_legend() -> void:
	var legend := get_node_or_null("Panel/Content/Legend") as HBoxContainer
	if legend == null:
		legend = HBoxContainer.new()
		legend.name = "Legend"
		legend.alignment = BoxContainer.ALIGNMENT_CENTER
		legend.mouse_filter = Control.MOUSE_FILTER_PASS
		$Panel/Content.add_child(legend)
		var keys := {&"player": "你在这里", &"exit": "撤离点", &"flagged": "手动标记", &"mine": "数字表示相邻雷房数（含斜角）"}
		for state: StringName in keys:
			RunVectorSkin.emblem(legend, RunVectorSkin.ALERT, 26).name = state
			var label := Label.new()
			label.text = keys[state]
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			legend.add_child(label)
	legend.custom_minimum_size = Vector2(0, float(layout_metrics.get("action_height", 50)))
	legend.add_theme_constant_override("separation", roundi(10 * ui_scale_factor))
	for child in legend.get_children():
		if child is TextureRect:
			child.custom_minimum_size = Vector2.ONE * roundf(26 * minf(ui_scale_factor, 1.25))
			if child.name != &"mine":
				var layout := MapCellLayerLayoutScript.calculate(marker_size, child.name == &"player")
				child.texture = RunVectorSkin.map_symbol(child.name, Rect2(layout.semantic_rect).size.x)
		if child is Label:
			Art10UISkinKitScript.apply_composition_label(child, &"body", footer_font_size + 1, StationSkin.INK)
			child.autowrap_mode = TextServer.AUTOWRAP_OFF


func _draw_ledger() -> void:
	# Sample the station ledger's grain without stretching its metal frame.
	var panel := $Panel as PanelContainer
	var surface := Rect2(Vector2.ZERO, panel.size).grow(-3)
	var grain := Rect2(Vector2.ZERO, RunVectorSkin.RAIL.get_size()).grow(-12)
	panel.draw_texture_rect_region(RunVectorSkin.RAIL, surface, grain, Color(1, 1, 1, 0.56))


func _apply_overlay_panel_style(control: Control) -> void:
	if not (control is PanelContainer):
		return
	var panel := control as PanelContainer
	# The host remains tightly fitted, but it must be opaque enough that protocol
	# copy and room art cannot remain legible through grid gaps.
	var plate := StationSkin.panel(Color("#0b2425"), Color("#866d4a"))
	plate.set_border_width_all(2)
	plate.shadow_color = Color(0, 0, 0, 0.55)
	plate.shadow_size = 6
	plate.content_margin_left = layout_metrics.frame_content_left
	plate.content_margin_top = layout_metrics.frame_content_top
	plate.content_margin_right = layout_metrics.frame_content_right
	plate.content_margin_bottom = layout_metrics.frame_content_bottom
	panel.add_theme_stylebox_override("panel", plate)
	panel.set_meta("map_content_backing_alpha", 1.0)


func _apply_overlay_text_hierarchy(title: Label, detail: Label, action_button: Button, footer: Label) -> void:
	var text_width := float(layout_metrics.get("text_width", 620.0))
	if title != null:
		title.custom_minimum_size = Vector2(text_width, float(layout_metrics.get("title_height", 32)))
		title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		title.add_theme_stylebox_override("normal", Art10UISkinKitScript.transparent_style_box(0))
	if detail != null:
		detail.custom_minimum_size = Vector2(text_width, float(layout_metrics.get("detail_height", 36)))
		detail.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		detail.add_theme_stylebox_override("normal", Art10UISkinKitScript.transparent_style_box(0))
	if action_button != null:
		action_button.custom_minimum_size = Vector2(
			roundf(220.0 * ui_scale_factor),
			float(layout_metrics.get("action_height", 50))
		)
		action_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var inset := roundf(50.0 * ui_scale_factor)
		StationSkin.style_button(action_button, &"primary", &"normal", inset, inset)
		action_button.add_theme_font_size_override("font_size", mini(22, roundi(17 * ui_scale_factor)))
	if footer != null:
		footer.custom_minimum_size = Vector2(text_width, float(layout_metrics.get("footer_height", 26)))
		footer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		footer.add_theme_stylebox_override("normal", Art10UISkinKitScript.transparent_style_box(0))


func _apply_marker_button_style(button: Button, state: StringName) -> void:
	# Hover, press and focus retain the same public room art. The gold cursor
	# survives the move from the grid to its action button.
	var tile := Art10UISkinKitScript.style_box_from_texture_with_insets(
		RunVectorSkin.map_tile(state), Vector4.ONE * 4.0, Vector4.ONE * 4.0)
	var hover := tile.duplicate() as StyleBoxTexture
	hover.modulate_color = Color(1.40, 1.53, 1.52)
	var pressed := tile.duplicate() as StyleBoxTexture
	pressed.modulate_color = Color(0.80, 0.86, 0.82)
	button.add_theme_stylebox_override("normal", tile)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _icon_width_for_marker_state(state: StringName, size: Vector2) -> int:
	var base: float = minf(size.x, size.y)
	var desired: int
	match state:
		&"flagged", &"event":
			desired = int(base * 0.92)
		&"player", &"exit", &"mine", &"monster", &"chest":
			desired = int(base * 0.82)
		&"scanned":
			desired = int(base * 0.72)
		&"unknown":
			desired = int(base * 0.58)
		_:
			desired = int(base * 0.70)
	# Four rendered pixels on both sides belong to the tile border, not the icon.
	return mini(desired, maxi(8, int(base) - 8))


func _modulate_for_marker_state(state: StringName, selected: bool) -> Color:
	if selected:
		return Color(1.10, 1.10, 1.06, 1.0)
	match state:
		&"unknown":
			return Color(0.94, 1.0, 1.0, 0.90)
		&"explored":
			return Color(0.88, 0.96, 0.91, 0.82)
		&"scanned":
			return Color(0.94, 1.0, 0.96, 0.96)
		&"flagged", &"event", &"player":
			return Color(1.0, 1.0, 1.0, 1.0)
		_:
			return Color(0.96, 1.0, 0.96, 0.92)


func _public_adjacent_mines(marker: Dictionary) -> int:
	return PresentationMapping.public_adjacent_mines(marker)


func _is_selected_marker(marker: Dictionary) -> bool:
	if selected_marker.is_empty():
		return false
	var marker_pos: Vector2i = marker.get("pos", Vector2i(-9999, -9999))
	var selected_pos: Vector2i = selected_marker.get("pos", Vector2i(-8888, -8888))
	return marker_pos == selected_pos


func _draw_selection(cursor: Control, state: StringName) -> void:
	var rect := Rect2(Vector2.ZERO, cursor.size)
	if state == &"unknown":
		cursor.draw_rect(rect, Color(1.0, 0.67, 0.23, 0.18))
	cursor.draw_rect(rect, Color("#ffbf57"), false, 1.0)
	var arm := clampf(roundf(cursor.size.x * 0.22), 6, 15)
	var ink := Color("#fff0ad")
	for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		var horizontal := Vector2(arm, 3)
		var vertical := Vector2(3, arm)
		cursor.draw_rect(Rect2(corner * (cursor.size + Vector2.ONE * 2 - horizontal) - Vector2.ONE, horizontal), ink)
		cursor.draw_rect(Rect2(corner * (cursor.size + Vector2.ONE * 2 - vertical) - Vector2.ONE, vertical), ink)


func show_action_feedback(marker: Dictionary, result: Dictionary) -> void:
	var pos: Vector2i = marker.get("pos", Vector2i.ZERO)
	var refreshed_marker := _marker_at_position(pos)
	selected_marker = refreshed_marker if not refreshed_marker.is_empty() else marker.duplicate(true)
	var accepted := bool(result.get("accepted", true)) and bool(result.get("ok", result.get("accepted", false)))
	var reason: String = String(result.get("reason_code", result.get("reason", "")))
	if accepted:
		selected_feedback_text = ""
		if marker.get("action_id") == &"toggle_flag" and marker.get("flagged") != selected_marker.get("flagged"):
			_play_flag_change(pos)
	else:
		var message := RunUIViewModel.reason_label(reason)
		match reason:
			"flag_not_learned":
				message = "请先在新手教程中学习插旗"
			"combat_door_locked":
				message = "战斗中无法回传"
			"not_ready":
				message = "地图尚未就绪，请稍后再试"
		selected_feedback_text = "(%d,%d) · %s" % [pos.x, pos.y, message]
	_refresh_selection_presentation()
	call_deferred("_focus_marker_position", pos)


func _play_flag_change(pos: Vector2i) -> void:
	if not is_visible_in_tree() or Art10UISkinKitScript.reduce_motion_enabled():
		return
	var tile := get_node_or_null("Panel/Content/Grid/MapCell_%d_%d" % [pos.x, pos.y]) as Button
	if tile == null:
		return
	# Only raise a real flag. Confirmed hazards retain their own symbol.
	var flag := tile.get_node_or_null("SemanticMarker") as TextureRect
	if flag != null and tile.get_meta("map_marker_state") == &"flagged":
		flag.pivot_offset = Vector2(flag.size.x * 0.36, flag.size.y)
		flag.scale = Vector2.ONE * 0.65
		flag.create_tween().tween_property(flag, "scale", Vector2.ONE, 0.19).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		tile.modulate = Color(1.9, 1.65, 1.3)
		tile.create_tween().tween_property(tile, "modulate", Color.WHITE, 0.18)


func show_open_feedback(_source: StringName) -> void:
	# The UE overview keeps its status row quiet until the player acts. Opening
	# the map is already visually explicit; repeating it added an unnecessary
	# second footer line and competed with the control hint.
	selected_feedback_text = ""
	_refresh_selection_presentation()


func _select_marker(marker: Dictionary) -> void:
	if _is_selected_marker(marker):
		return
	selected_marker = marker.duplicate(true)
	selected_feedback_text = ""
	_refresh_selection_presentation()


func _activate_marker(marker: Dictionary) -> void:
	# Match the production UE overview: activating a cell is the cell action.
	# Pointer clicks and ui_accept both arrive through BaseButton.pressed, so
	# there is one shared route and no pointer-specific command path to double
	# submit. Focus movement remains selection-only for keyboard/gamepad review.
	_select_marker(marker)
	_execute_selected_marker()


func _can_act_on(marker: Dictionary) -> bool:
	return not _inventory_preview and bool(marker.get("action_enabled", false))


func _execute_selected_marker() -> void:
	if is_visible_in_tree() and _can_act_on(selected_marker):
		cell_action_requested.emit(selected_marker.duplicate(true))


func _refresh_footer_text() -> void:
	var footer := get_node_or_null("Panel/Content/Footer") as Label
	if footer == null:
		return
	var confirm_hint := SemanticActionHintScript.current_binding_label(&"ui_accept")
	var map_hint := SemanticActionHintScript.current_binding_label(&"open_map")
	var cancel_hint := SemanticActionHintScript.current_binding_label(&"cancel")
	var gamepad := SemanticActionHintScript.current_device() == SemanticActionHintScript.DEVICE_GAMEPAD
	var move := "摇杆或十字键选格" if gamepad else "方向键选格"
	var action := "选暗格按 %s 插旗" % confirm_hint if gamepad else "点暗格插旗，再点拔旗"
	if _inventory_preview:
		action = "只读 · 关闭后回到背包"
	elif _can_act_on(selected_marker):
		var verb := "拔旗" if selected_marker.get("flagged", false) else "插旗"
		if selected_marker.get("action_id") == &"fast_return":
			verb = "回传"
		action = "%s%s %s" % ["" if gamepad else "左键 / ", confirm_hint, verb]
	var back := "%s / %s %s关闭" % [map_hint, cancel_hint, "" if gamepad else "或点击外部"]
	footer.text = "    ".join([move, action, back])
	if OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch-ui"):
		footer.text = "点外侧返回背包" if _inventory_preview else "点暗格插旗，再点拔旗    点外侧关闭"
		if not _inventory_preview and selected_marker.get("action_id") == &"fast_return":
			footer.text = "点目标房间回传    点外侧关闭"


func _focus_marker_position(pos: Vector2i) -> void:
	if not visible:
		return
	var button := get_node_or_null("Panel/Content/Grid/MapCell_%d_%d" % [pos.x, pos.y]) as Button
	if button != null and button.is_visible_in_tree() and not button.disabled:
		button.grab_focus()
		return
	var fallback := preferred_focus_control()
	if fallback != null:
		fallback.grab_focus()


func _ensure_detail_label() -> Label:
	var content := get_node_or_null("Panel/Content") as VBoxContainer
	if content == null:
		return null
	var detail := get_node_or_null("Panel/Content/Detail") as Label
	if detail != null:
		return detail
	detail = Label.new()
	detail.name = "Detail"
	detail.visible = false
	detail.custom_minimum_size = Vector2.ZERO
	detail.mouse_filter = Control.MOUSE_FILTER_PASS
	content.add_child(detail)
	return detail


func _ensure_action_button() -> Button:
	var content := get_node_or_null("Panel/Content") as VBoxContainer
	if content == null:
		return null
	var action_button := get_node_or_null("Panel/Content/SelectedAction") as Button
	if action_button != null:
		return action_button
	action_button = Button.new()
	action_button.name = "SelectedAction"
	action_button.focus_mode = Control.FOCUS_ALL
	action_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	action_button.mouse_filter = Control.MOUSE_FILTER_STOP
	action_button.pressed.connect(_execute_selected_marker)
	content.add_child(action_button)
	return action_button


func _order_content_sections() -> void:
	var content := get_node_or_null("Panel/Content") as VBoxContainer
	if content == null:
		return
	var ordered_names := [&"Title", &"Grid", &"Detail", &"SelectedAction", &"Legend", &"Footer"]
	for index in range(ordered_names.size()):
		var child := content.get_node_or_null(String(ordered_names[index]))
		if child != null:
			content.move_child(child, index)


func _selected_detail_text() -> String:
	if selected_marker.is_empty():
		return "点击格子查看状态。"
	# Keep the scan grid dominant. Technical models may provide four diagnostic
	# lines, but the UE overlay presents selection status as one compact band.
	return String(selected_marker.get("detail_text", "选中格详情不可用。")).replace("\n", " · ")


func _synchronize_selected_marker() -> void:
	if view_model == null or view_model.room_markers.is_empty():
		selected_marker = {}
		return
	if not selected_marker.is_empty():
		var refreshed := _marker_at_position(Vector2i(selected_marker.get("pos", Vector2i(-1, -1))))
		if not refreshed.is_empty():
			selected_marker = refreshed
			return
	for marker in view_model.room_markers:
		if bool(marker.get("is_current", false)):
			selected_marker = marker.duplicate(true)
			return
	selected_marker = view_model.room_markers[0].duplicate(true)


func _refresh_selection_presentation() -> void:
	var detail := get_node_or_null("Panel/Content/Detail") as Label
	if detail != null:
		var has_feedback := not selected_feedback_text.is_empty()
		detail.text = selected_feedback_text if has_feedback else _selected_detail_text()
		detail.add_theme_color_override(
			"font_color",
			PresentationTheme.color_for_key(&"ui.danger") if has_feedback else PresentationTheme.text_color()
		)
	var action_button := get_node_or_null("Panel/Content/SelectedAction") as Button
	if action_button != null:
		var action_label := String(selected_marker.get("action_label", "不可执行"))
		var action_enabled := _can_act_on(selected_marker)
		action_button.disabled = not action_enabled
		action_button.visible = action_enabled
		$Panel/Content/Legend.visible = not action_enabled
		action_button.mouse_filter = Control.MOUSE_FILTER_STOP if action_enabled else Control.MOUSE_FILTER_IGNORE
		action_button.text = action_label
		action_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		action_button.add_theme_constant_override("h_separation", 10)
		var icon := RunVectorSkin.MAP if selected_marker.get("action_id") == &"fast_return" else RunVectorSkin.map_symbol(&"flagged", 24)
		RunVectorSkin.set_icon(action_button, icon, mini(32, roundi(24 * ui_scale_factor)))
		action_button.tooltip_text = "" if action_enabled else RunUIViewModel.reason_label(String(selected_marker.get("disabled_reason", "")))
	var grid := get_node_or_null("Panel/Content/Grid") as GridContainer
	if grid != null:
		for child in grid.get_children():
			if not (child is Button):
				continue
			var button := child as Button
			var marker: Dictionary = button.get_meta("map_marker", {})
			var state: StringName = button.get_meta("map_marker_state")
			var selected := _is_selected_marker(marker)
			button.self_modulate = _modulate_for_marker_state(state, selected)
			(button.get_node("FocusSelectionOutline") as Control).visible = selected
		if action_button != null and not selected_marker.is_empty():
			var selected_pos: Vector2i = selected_marker.get("pos", Vector2i(-1, -1))
			var selected_button := grid.get_node_or_null("MapCell_%d_%d" % [selected_pos.x, selected_pos.y]) as Button
			if selected_button != null:
				action_button.focus_neighbor_top = action_button.get_path_to(selected_button)
		grid.queue_redraw()
	_update_bottom_neighbors(grid, action_button)
	_refresh_footer_text()


func _wire_action_focus_neighbors(grid: GridContainer, action_button: Button) -> void:
	if grid == null or action_button == null:
		return
	var buttons: Array[Button] = []
	for child in grid.get_children():
		if child is Button:
			var button := child as Button
			buttons.append(button)
	var columns := maxi(1, grid.columns)
	# Explicit grid edges keep directional focus inside the open modal.
	for index in range(buttons.size()):
		var button := buttons[index]
		button.focus_neighbor_left = button.get_path_to(buttons[index - 1 if index % columns > 0 else index])
		button.focus_neighbor_right = button.get_path_to(buttons[index + 1 if index % columns < columns - 1 and index + 1 < buttons.size() else index])
		button.focus_neighbor_top = button.get_path_to(buttons[index - columns if index >= columns else index])
		button.focus_neighbor_bottom = button.get_path_to(buttons[index + columns if index + columns < buttons.size() else index])
	action_button.focus_neighbor_left = NodePath(".")
	action_button.focus_neighbor_right = NodePath(".")
	action_button.focus_neighbor_bottom = NodePath(".")


func _update_bottom_neighbors(grid: GridContainer, action_button: Button) -> void:
	if grid == null or action_button == null:
		return
	for index in range(maxi(0, grid.get_child_count() - grid.columns), grid.get_child_count()):
		var cell := grid.get_child(index) as Button
		cell.focus_neighbor_bottom = cell.get_path_to(action_button) if action_button.visible else NodePath(".")


func _markers_by_position(markers: Array[Dictionary]) -> Dictionary:
	var result: Dictionary = {}
	for marker in markers:
		var pos: Vector2i = marker.get("pos", Vector2i(-1, -1))
		if pos.x >= 0 and pos.y >= 0:
			result[_pos_key(pos)] = marker.duplicate(true)
	return result


func _public_marker_or_unknown(markers_by_pos: Dictionary, pos: Vector2i) -> Dictionary:
	var marker: Variant = markers_by_pos.get(_pos_key(pos), null)
	if marker is Dictionary:
		return (marker as Dictionary).duplicate(true)
	return {
		"pos": pos,
		"label": "?",
		"known_state": &"unknown",
		"room_type": &"Unknown",
		"detail_text": "格子 (%d,%d) · 未知区域" % [pos.x, pos.y],
		"action_id": &"toggle_flag",
		"action_label": "标记雷险",
		"action_enabled": true,
		"display_only": true,
		"read_only": true,
	}


func _marker_at_position(pos: Vector2i) -> Dictionary:
	if view_model == null:
		return {}
	for marker in view_model.room_markers:
		if Vector2i(marker.get("pos", Vector2i(-1, -1))) == pos:
			return marker.duplicate(true)
	return {}


func _pos_key(pos: Vector2i) -> String:
	return "%d,%d" % [pos.x, pos.y]
