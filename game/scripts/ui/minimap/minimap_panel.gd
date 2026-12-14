extends Control
class_name MiniMapPanel

const RunVectorSkin := preload("res://scripts/ui/run_surface/run_vector_skin.gd")
const RuntimeInputProfileScript := preload("res://scripts/core/input/runtime_input_profile.gd")
const SemanticActionHintScript := preload("res://scripts/core/input/semantic_action_hint.gd")
const MapCellLayerLayoutScript := preload("res://scripts/ui/map_shared/map_cell_layer_layout.gd")
const Art10UISkinKitScript := preload("res://scripts/presentation/art10_ui_skin_kit.gd")

# UI reads MiniMapViewModel only. UI must not read TruthMap directly.

signal open_map_requested

var view_model: MiniMapViewModel
var layout_profile: Dictionary = {}
var marker_size: Vector2 = Vector2(28, 28)
var marker_font_size: int = 13
var visible_map_rect: Rect2i = Rect2i()
var _last_scan_position := Vector2i(-1, -1)
var _layout_size := Vector2.ZERO
var _touch_hud := OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch-ui")
const LEGACY_MINIMAP_VALIDATION_MARKER := "MiniMap: icons fallback to text"
const G10_MINIMAP_CLICK_VALIDATION_MARKER := "MiniMapPanel click opens MapOverlay"
const UNKNOWN_CELL_ASSET_ID := &"ui.art21.map.cell.unknown"











func apply_view_model(next_view_model: MiniMapViewModel) -> void:
	view_model = next_view_model
	refresh_input_hints()
	_rebuild_grid()
	queue_redraw()


func apply_layout_profile(profile: Dictionary) -> void:
	if layout_profile == profile:
		return
	layout_profile = profile.duplicate(true)
	var is_low := bool(layout_profile.get("is_low_resolution", false))
	var is_high := bool(layout_profile.get("is_high_resolution", false))
	marker_size = Vector2(30, 30) if is_low else (Vector2(42, 42) if is_high else Vector2(36, 36))
	marker_font_size = 13 if is_low else (17 if is_high else 15)
	_rebuild_grid()
	queue_redraw()


func clear() -> void:
	_last_scan_position = Vector2i(-1, -1)
	view_model = null
	_rebuild_grid()
	queue_redraw()


func _ready() -> void:
	add_to_group(RuntimeInputProfileScript.HINT_CONSUMER_GROUP)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	refresh_input_hints()
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	resized.connect(_on_panel_resized, CONNECT_DEFERRED)
	var placeholder := get_node_or_null("PlaceholderLabel") as Label
	if placeholder != null:
		placeholder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rebuild_grid()


func _on_panel_resized() -> void:
	# The HUD writes four offsets in sequence. Ignore intermediate sizes.
	if size != _layout_size:
		_rebuild_grid()
		queue_redraw()


func refresh_input_hints() -> void:
	if _touch_hud:
		tooltip_text = ""
		return
	var map_hint := SemanticActionHintScript.current_binding_label(&"open_map")
	tooltip_text = (
		"区域地图 · %s / 点击展开" % map_hint
		if not map_hint.is_empty()
		else "区域地图 · 点击展开"
	)


func _gui_input(event: InputEvent) -> void:
	_emit_open_map_from_mouse_event(event)


func _draw() -> void:
	if has_focus():
		draw_rect(Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)), Color(0.88, 0.64, 0.24, 0.95), false, 2.0)
	# On dense boards the public count occupies much of the player's cell.
	# Keep the locator in the side margins, off the scan and number layers.
	var grid := $Grid as GridContainer
	if view_model == null or marker_size.x >= 32 or grid.position.x < 8:
		return
	for marker in view_model.room_markers:
		if not marker.get("is_current", false):
			continue
		var y := floorf(grid.position.y + (Vector2i(marker.pos).y + 0.5) * marker_size.y)
		for edge: float in [grid.position.x, grid.get_rect().end.x]:
			var direction := -1 if edge == grid.position.x else 1
			var tip := Vector2(edge + direction, y)
			var back := tip + Vector2(6 * direction, 0)
			draw_colored_polygon(PackedVector2Array([tip, back + Vector2.UP * 4, back + Vector2.DOWN * 4]), Color("#ffce68"))
		break


var _next_cell_index := 0

func _trim_grid(grid: GridContainer) -> void:
	while grid.get_child_count() > _next_cell_index:
		var child := grid.get_child(-1)
		grid.remove_child(child)
		child.queue_free()
	# Removed cells still constrain GridContainer's minimum size until this point.
	_apply_child_layout()


func _rebuild_grid() -> void:
	var grid := get_node_or_null("Grid") as GridContainer
	var placeholder := get_node_or_null("PlaceholderLabel") as Label
	if grid == null:
		return
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_next_cell_index = 0

	if view_model == null:
		visible_map_rect = Rect2i()
		if placeholder != null:
			placeholder.visible = true
			placeholder.add_theme_color_override("font_color", PresentationTheme.color_for_key(&"ui.accent"))
			placeholder.add_theme_font_size_override("font_size", marker_font_size)
			placeholder.text = "点击展开地图"
		_trim_grid(grid)
		return

	if view_model.room_markers.is_empty():
		if view_model.width > 0 and view_model.height > 0:
			visible_map_rect = Rect2i(Vector2i.ZERO, Vector2i(view_model.width, view_model.height))
			_apply_marker_scale_for_view_model(visible_map_rect.size)
			grid.columns = max(1, visible_map_rect.size.x)
			for y in range(visible_map_rect.position.y, visible_map_rect.end.y):
				for x in range(visible_map_rect.position.x, visible_map_rect.end.x):
					_add_marker_node(grid, {
						"pos": Vector2i(x, y),
						"label": "?",
						"asset_id": UNKNOWN_CELL_ASSET_ID,
						"theme_key": &"mini.normal",
						"display_only": true,
						"read_only": true,
					}, marker_size)
			if placeholder != null:
				placeholder.visible = false
			_trim_grid(grid)
			return
		visible_map_rect = Rect2i()
		if placeholder != null:
			placeholder.visible = true
			placeholder.add_theme_color_override("font_color", PresentationTheme.color_for_key(&"ui.muted"))
			placeholder.add_theme_font_size_override("font_size", marker_font_size)
			placeholder.text = "地图未公开"
		_trim_grid(grid)
		return

	visible_map_rect = Rect2i(Vector2i.ZERO, Vector2i(view_model.width, view_model.height))
	_apply_marker_scale_for_view_model(visible_map_rect.size)
	grid.columns = max(1, visible_map_rect.size.x)
	if view_model.width > 0 and view_model.height > 0:
		var markers_by_pos := _markers_by_position(view_model.room_markers)
		for y in range(visible_map_rect.position.y, visible_map_rect.end.y):
			for x in range(visible_map_rect.position.x, visible_map_rect.end.x):
				var pos := Vector2i(x, y)
				var marker := _public_marker_or_unknown(markers_by_pos, pos)
				_add_marker_node(grid, marker, marker_size)
	else:
		for marker in view_model.room_markers:
			_add_marker_node(grid, marker, marker_size)

	if placeholder != null:
		placeholder.visible = false
		placeholder.add_theme_color_override("font_color", PresentationTheme.color_for_key(&"ui.muted"))
		placeholder.add_theme_font_size_override("font_size", marker_font_size)
		placeholder.text = ""
	_trim_grid(grid)
	_paint_scan_neighbors(false)


func show_scan_neighbors(center: Vector2i) -> void:
	if center == _last_scan_position:
		return
	var animate := not Art10UISkinKitScript.reduce_motion_enabled()
	_last_scan_position = center
	_paint_scan_neighbors(animate)


func _paint_scan_neighbors(animate: bool) -> void:
	var grid := get_node_or_null("Grid") as GridContainer
	if grid == null:
		return
	var center := _last_scan_position
	for cell in grid.get_children():
		var existing := cell.get_node_or_null("ScanNeighbor") as Panel
		if existing != null:
			cell.remove_child(existing)
			existing.queue_free()
		var offset: Vector2i = cell.get_meta("scan_cell_pos", Vector2i(-9, -9)) - center
		if not visible_map_rect.has_point(center) or offset == Vector2i.ZERO or absi(offset.x) > 1 or absi(offset.y) > 1:
			continue
		var outline := Panel.new()
		outline.name = "ScanNeighbor"
		outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		outline.z_index = 39
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.23, 0.72, 0.63, 0.14)
		style.border_color = Color(0.53, 0.94, 0.79, 0.78)
		style.set_border_width_all(1 if marker_size.x < 22 else 2)
		outline.add_theme_stylebox_override("panel", style)
		cell.add_child(outline)
		MapCellLayerLayoutScript.apply_rect(outline, Rect2(Vector2.ONE, marker_size - Vector2.ONE * 2))
		if animate:
			outline.modulate.a = 0.0
			outline.create_tween().tween_property(outline, "modulate:a", 1.0, 0.22).set_delay(float(offset.x + offset.y + 2) * 0.054)


func _apply_marker_scale_for_view_model(grid_size: Vector2i) -> void:
	if view_model == null:
		return
	var panel_size := size
	if panel_size.x <= 0.0:
		panel_size.x = 260.0
	if panel_size.y <= 0.0:
		panel_size.y = 220.0
	var columns: float = float(max(1, grid_size.x))
	var rows: float = float(max(1, grid_size.y))
	# The HUD rail already supplies the outer margin. At 720p the extra row
	# of pixels is what lets the full 13 × 13 scan fit readable digits.
	var cell_width: float = floor(panel_size.x / columns)
	var cell_height: float = floor(panel_size.y / rows)
	marker_size = Vector2.ONE * clampf(minf(cell_width, cell_height), 1.0, 56.0)
	marker_font_size = clampi(int(min(marker_size.x, marker_size.y) * 0.62), 9, 20)


func _add_marker_node(grid: GridContainer, marker: Dictionary, size: Vector2) -> void:
	var pos: Vector2i = marker.get("pos", Vector2i.ZERO)
	var cell_name := "MiniMapCell_%d_%d" % [pos.x, pos.y]
	var index := _next_cell_index
	_next_cell_index += 1
	var existing := grid.get_node_or_null(NodePath(cell_name)) as Control
	if existing != null:
		var old: Dictionary = existing.get_meta("public_marker")
		# Distance and action hints change at every step. Reuse identical artwork
		# while keeping the public marker and its current tooltip synchronized.
		if existing.custom_minimum_size == size and existing.get_meta("marker_font") == marker_font_size and (
			old == marker or (
				existing.get_meta("map_marker_state") == PresentationMapping.map_marker_state(marker)
				and _public_adjacent_mines(old) == _public_adjacent_mines(marker)
				and old.get("theme_key") == marker.get("theme_key")
				and old.get("label") == marker.get("label")
				and old.get("is_current") == marker.get("is_current")
			)
		):
			if old != marker:
				existing.set_meta("public_marker", marker.duplicate(true))
				var updated := String(marker.get("detail_text", marker.get("tooltip", "")))
				existing.tooltip_text = (updated + "\n" if not updated.is_empty() else "") + "点击展开区域图"
			if existing.get_index() != index:
				grid.move_child(existing, index)
			return
		grid.remove_child(existing)
		existing.queue_free()
	var state := PresentationMapping.map_marker_state(marker)
	var asset_ref := RunVectorSkin.map_tile(state)
	var theme_key := StringName(marker.get("theme_key", &"mini.normal"))
	var cell := Control.new()
	cell.name = cell_name
	cell.set_meta("marker_font", marker_font_size)
	cell.set_meta("public_marker", marker.duplicate(true))
	cell.set_meta("scan_cell_pos", pos)
	cell.set_meta("map_marker_state", state)
	cell.custom_minimum_size = size
	cell.clip_contents = true
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var detail := String(marker.get("detail_text", marker.get("tooltip", "")))
	cell.tooltip_text = (detail + "\n" if not detail.is_empty() else "") + "点击展开区域图"
	cell.gui_input.connect(Callable(self, "_emit_open_map_from_mouse_event"))
	var adjacent := _public_adjacent_mines(marker)
	var compact := minf(size.x, size.y) < 32.0
	var layer_layout := MapCellLayerLayoutScript.calculate(size, adjacent >= 0 and not compact)
	layer_layout["base_rect"] = Rect2(Vector2.ZERO, size)
	if compact:
		layer_layout["semantic_rect"] = Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)
		if adjacent >= 0:
			var count_font := MapCellLayerLayoutScript.count_font()
			var count_font_size := MapCellLayerLayoutScript.count_font_size(count_font, minf(size.x, size.y), 12)
			var count_size := Vector2(count_font.get_string_size(str(adjacent), HORIZONTAL_ALIGNMENT_LEFT, -1, count_font_size).x + 2.0, count_font.get_height(count_font_size)).ceil()
			layer_layout["count_rect"] = Rect2(size - count_size, count_size)
			layer_layout["count_font_size"] = count_font_size
	cell.set_meta("map_cell_layer_layout", layer_layout.duplicate(true))
	cell.set_meta("map_cell_clip_contract", true)
	if asset_ref is Texture2D:
		var base_icon := TextureRect.new()
		base_icon.name = "CellBase"
		base_icon.texture = asset_ref
		base_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		base_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		base_icon.stretch_mode = TextureRect.STRETCH_SCALE
		MapCellLayerLayoutScript.apply_rect(base_icon, Rect2(layer_layout.get("base_rect", Rect2())))
		base_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		base_icon.z_index = int(layer_layout.get("base_z", 0))
		cell.add_child(base_icon)
	var overlay_ref := RunVectorSkin.map_symbol(state, Rect2(layer_layout.semantic_rect).size.x)
	if overlay_ref is Texture2D:
		var overlay_icon := TextureRect.new()
		overlay_icon.name = "SemanticMarker"
		overlay_icon.texture = overlay_ref
		overlay_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		overlay_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		overlay_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		MapCellLayerLayoutScript.apply_rect(overlay_icon, Rect2(layer_layout.get("semantic_rect", Rect2())))
		overlay_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay_icon.z_index = int(layer_layout.get("semantic_z", 20))
		cell.add_child(overlay_icon)
	elif not (asset_ref is Texture2D) or state not in [&"unknown", &"scanned", &"explored"]:
		var label := Label.new()
		label.name = "SemanticFallback"
		var label_text := String(marker.get("label", "?"))
		MapCellLayerLayoutScript.apply_rect(label, Rect2(layer_layout.get("semantic_rect", Rect2())))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.z_index = int(layer_layout.get("semantic_z", 20))
		var marker_color := PresentationTheme.color_for_key(theme_key)
		if label_text == "?":
			marker_color = Color(0.72, 0.94, 0.82, 0.92)
		label.add_theme_color_override("font_color", marker_color)
		label.add_theme_font_size_override("font_size", marker_font_size)
		label.text = label_text
		cell.add_child(label)
	_add_adjacent_mine_count(cell, marker, layer_layout)
	if bool(marker.get("is_current", false)):
		var current_ring := Panel.new()
		current_ring.name = "CurrentPositionRing"
		current_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		current_ring.z_index = int(layer_layout.get("focus_z", 40))
		var ring_style := StyleBoxFlat.new()
		ring_style.bg_color = Color.TRANSPARENT
		ring_style.border_color = Color(1.0, 0.79, 0.31, 1.0)
		ring_style.set_border_width_all(1 if compact else 2)
		current_ring.add_theme_stylebox_override("panel", ring_style)
		MapCellLayerLayoutScript.apply_rect(current_ring, Rect2(Vector2.ZERO, size) if compact else Rect2(layer_layout["focus_rect"]))
		cell.add_child(current_ring)
	grid.add_child(cell)
	if cell.get_index() != index:
		grid.move_child(cell, index)


func _add_adjacent_mine_count(cell: Control, marker: Dictionary, layer_layout: Dictionary = {}) -> void:
	var adjacent := _public_adjacent_mines(marker)
	if adjacent < 0:
		return
	if layer_layout.is_empty():
		layer_layout = MapCellLayerLayoutScript.calculate(cell.custom_minimum_size, true)
	var count_rect := Rect2(layer_layout.get("count_rect", Rect2()))
	if not count_rect.has_area():
		return
	var compact := minf(cell.custom_minimum_size.x, cell.custom_minimum_size.y) < 32.0
	var badge_background := ColorRect.new()
	badge_background.name = "AdjacentMineBadgeBackground"
	badge_background.color = Color(0.015, 0.025, 0.028, 0.68 if compact else 0.92)
	badge_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_background.z_index = int(layer_layout.get("count_z", 30))
	MapCellLayerLayoutScript.apply_rect(badge_background, count_rect)
	cell.add_child(badge_background)
	var count_label := Label.new()
	count_label.name = "AdjacentMineCount"
	cell.add_child(count_label)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if compact else VERTICAL_ALIGNMENT_CENTER
	count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count_label.z_index = int(layer_layout.focus_z if compact else layer_layout.count_z) + 1
	var count_font := MapCellLayerLayoutScript.count_font()
	count_label.add_theme_font_override("font", count_font)
	count_label.add_theme_font_size_override("font_size", int(layer_layout.get("count_font_size", MapCellLayerLayoutScript.count_font_size(count_font, count_rect.size.y, 15))))
	count_label.add_theme_constant_override("line_spacing", 0)
	count_label.add_theme_color_override("font_color", MapCellLayerLayoutScript.count_color(adjacent))
	count_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.03, 1.0))
	count_label.add_theme_constant_override("outline_size", 1)
	count_label.text = str(adjacent)
	MapCellLayerLayoutScript.apply_rect(count_label, count_rect)
	# Entering the themed tree can temporarily retain Label's previous minimum
	# height. Re-assert the authored badge extent at idle before the next draw.
	count_label.set_deferred("size", count_rect.size)


func _markers_by_position(markers: Array[Dictionary]) -> Dictionary:
	var result: Dictionary = {}
	for marker in markers:
		var pos: Vector2i = marker.get("pos", Vector2i(-1, -1))
		if pos.x < 0 or pos.y < 0:
			continue
		result[_pos_key(pos)] = marker.duplicate(true)
	return result


func _public_marker_or_unknown(markers_by_pos: Dictionary, pos: Vector2i) -> Dictionary:
	var key := _pos_key(pos)
	if markers_by_pos.has(key):
		return (markers_by_pos[key] as Dictionary).duplicate(true)
	return {
		"pos": pos,
		"label": "?",
		"asset_id": UNKNOWN_CELL_ASSET_ID,
		"theme_key": &"mini.normal",
		"display_only": true,
		"read_only": true,
		"preview": true,
	}


func _pos_key(pos: Vector2i) -> String:
	return "%d,%d" % [pos.x, pos.y]


func _emit_open_map_from_mouse_event(event: InputEvent) -> void:
	# A second finger on the map has no mouse counterpart while moving.
	# Ignore only synthesized mouse clicks so a single tap cannot toggle twice.
	if _touch_hud and event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			open_map_requested.emit()
			accept_event()
		return
	if _touch_hud and event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event
		if mouse_button.button_index == MOUSE_BUTTON_LEFT and mouse_button.pressed:
			open_map_requested.emit()
			accept_event()
		return
	if (
		RuntimeInputProfileScript.event_pressed(event, RuntimeInputProfileScript.ACTION_OPEN_MAP)
		or event.is_action_pressed("ui_accept")
	):
		open_map_requested.emit()
		accept_event()


func _public_adjacent_mines(marker: Dictionary) -> int:
	return PresentationMapping.public_adjacent_mines(marker)


func _apply_child_layout() -> void:
	_layout_size = size
	var grid := get_node_or_null("Grid") as GridContainer
	var placeholder := get_node_or_null("PlaceholderLabel") as Label
	var panel_size := size
	if panel_size.x <= 0.0:
		panel_size.x = 220.0
	if panel_size.y <= 0.0:
		panel_size.y = 220.0
	if grid != null:
		var grid_size := Vector2(visible_map_rect.size) * marker_size
		grid.add_theme_constant_override("h_separation", 0)
		grid.add_theme_constant_override("v_separation", 0)
		grid.set_anchors_preset(Control.PRESET_TOP_LEFT)
		grid.position = ((panel_size - grid_size) * 0.5).floor()
		grid.size = grid_size
	if placeholder != null:
		placeholder.offset_left = 8.0
		placeholder.offset_top = panel_size.y - 30.0
		placeholder.offset_right = panel_size.x - 8.0
		placeholder.offset_bottom = panel_size.y - 4.0
