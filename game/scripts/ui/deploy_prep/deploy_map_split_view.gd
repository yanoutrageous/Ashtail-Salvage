extends Control
class_name DeployMapSplitView

const Desk := preload("res://scripts/ui/deploy_prep/dispatch_desk_art.gd")
const StationSkin := preload("res://scripts/ui/shell/station_ui_skin.gd")

const DeployPrepLayoutContractScript := preload("res://scripts/ui/deploy_prep/deploy_prep_layout_contract.gd")
const Art09ManifestAssetMappingScript := preload("res://scripts/presentation/art09_manifest_asset_mapping.gd")
const Art10UISkinKitScript := preload("res://scripts/presentation/art10_ui_skin_kit.gd")
const Art22DeployPrepAssetContractScript := preload("res://scripts/presentation/art22_deploy_prep_asset_contract.gd")
const Art25ContentAssetContractScript := preload("res://scripts/presentation/art25_content_asset_contract.gd")

signal scale_requested(scale_id: StringName)
signal map_requested(map_config_id: StringName)

const EXPECTED_SCALE_IDS := [&"5x5", &"7x7", &"10x10", &"13x13"]
const MAP_GRID_CELL_PITCH := 3
const MAP_SCALE_PLATE_TEXT_MARGIN := 56
const MAP_PREVIEW_RIM := Color("#bb9559")

var current_projection: Dictionary = {}
var scale_options: Array = []
var difficulty_options: Array = []
var selected_detail: Dictionary = {}
var selected_scale_id: StringName = &""
var selected_map_id: StringName = &""
var active_run_locked := false
var selection_exact := false
var reduced_motion := false
var page_active := true
var built := false
var last_focus_key: StringName = &""
var ui_scale_factor := 1.0

var scale_button_group := ButtonGroup.new()
var difficulty_button_group := ButtonGroup.new()
var scale_buttons: Dictionary = {}
var difficulty_buttons: Dictionary = {}
var focus_button_by_key: Dictionary = {}

var scale_status_label: Label
var detail_title_label: Label
var detail_artwork: TextureRect
var detail_description_label: Label
var metric_captions: Dictionary = {}
var metric_values: Dictionary = {}
var tutorial_goal_label: Label
var select_action_button: Button
var empty_state_panel: Panel
var empty_state_title: Label
var empty_state_body: Label
var detail_content_nodes: Array[Control] = []


func _ready() -> void:
	if not built:
		build()


func build(projection: Dictionary = {}) -> void:
	built = true
	_clear_children()
	ui_scale_factor = Art10UISkinKitScript.runtime_ui_scale_factor()
	set_meta("runtime_ui_scale_factor", ui_scale_factor)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_add_panel("MapScaleColumn", DeployPrepLayoutContractScript.MAP_SCALE_COLUMN, &"surface")
	_add_panel("MapDetailColumn", DeployPrepLayoutContractScript.MAP_DETAIL_COLUMN, &"surface")
	_add_color_rect("MapSplitDivider", Rect2(484, 120, 1, 522), Color(0.46, 0.36, 0.20, 0.42))
	_add_label("MapScaleTitle", DeployPrepLayoutContractScript.MAP_SCALE_TITLE, "地图规模", 20, Art10UISkinKitScript.color(&"gold"))
	_add_label("MapScaleCaption", DeployPrepLayoutContractScript.MAP_SCALE_CAPTION, "选择规模查看难度", 14, StationSkin.MUTED)
	scale_status_label = _add_label("MapScaleStatus", DeployPrepLayoutContractScript.MAP_SCALE_STATUS, "", 13, Art10UISkinKitScript.color(&"caption"))
	scale_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scale_status_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP

	detail_title_label = _add_label("MapDetailTitle", DeployPrepLayoutContractScript.MAP_DETAIL_TITLE, "难度", 20, Art10UISkinKitScript.color(&"gold"))
	var state := _add_label("MapDetailState", Rect2(732, 116, 158, 35), "", 17, Desk.INK)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	detail_content_nodes.append(state)
	_add_panel("MapDetailArtFrame", DeployPrepLayoutContractScript.MAP_DETAIL_ART_FRAME, &"slot")
	detail_artwork = TextureRect.new()
	detail_artwork.name = "MapDetailArtwork"
	detail_artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	detail_artwork.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	detail_artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_rect(detail_artwork, DeployPrepLayoutContractScript.MAP_DETAIL_ART)
	add_child(detail_artwork)
	detail_content_nodes.append(detail_artwork)

	# Danger and exits sit alongside the route illustration. Room composition and
	# rewards each have a separate baseline so values scan down their columns.
	_add_metric(&"mine", "雷房", Rect2(697, 215, 190, 26), Rect2(697, 245, 190, 44), 29)
	_add_metric(&"exit", "出口", Rect2(697, 291, 190, 28), Rect2(697, 323, 190, 48), 21)
	_add_metric(&"event", "事件房", Rect2(518, 378, 117, 27), Rect2(518, 406, 117, 39), 23)
	_add_metric(&"monster", "怪物房", Rect2(647, 378, 117, 27), Rect2(647, 406, 117, 39), 23)
	_add_metric(&"chest", "宝箱房", Rect2(776, 378, 114, 27), Rect2(776, 406, 114, 39), 23)
	detail_content_nodes.append(_add_color_rect("MapRewardDivider", Rect2(518, 455, 371, 1), Color("#77634877")))
	_add_metric(&"cap", "经验上限", Rect2(518, 469, 111, 36), Rect2(629, 467, 60, 38), 19)
	_add_metric(&"bonus", "经验加成", Rect2(704, 469, 95, 36), Rect2(805, 467, 89, 38), 19)
	tutorial_goal_label = _add_label("MapTutorialGoal", Rect2(518, 160, 371, 42), "", 17, Desk.INK)
	detail_description_label = _add_label("MapDetailDescription", Rect2(518, 521, 373, 116), "", 15, Desk.INK)
	detail_description_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	select_action_button = _add_button("MapSelectAction", DeployPrepLayoutContractScript.MAP_DETAIL_ACTION, "采用此难度", &"primary", &"button")
	select_action_button.pressed.connect(_on_select_action_pressed)
	_register_focus_button(select_action_button, &"action:select_map")

	empty_state_panel = _add_panel("MapEmptyState", DeployPrepLayoutContractScript.MAP_EMPTY_STATE, &"deep")
	empty_state_title = _add_label("MapEmptyStateTitle", Rect2(536, 330, 332, 44), "暂无地图", 21, Art10UISkinKitScript.color(&"warning"))
	empty_state_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_state_body = _add_label("MapEmptyStateBody", Rect2(536, 380, 332, 100), "", 14, Art10UISkinKitScript.color(&"caption"))
	empty_state_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_state_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	empty_state_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	for node in [tutorial_goal_label, detail_description_label, select_action_button, get_node("MapDetailArtFrame")]:
		detail_content_nodes.append(node as Control)

	apply_projection(projection)
	_refresh_ui_scale_metrics()
	set_active(page_active)


func apply_projection(projection: Dictionary) -> void:
	if not built:
		build(projection)
		return
	var normalized_projection := _normalize_projection(projection)
	if normalized_projection == current_projection:
		return
	var focus_was_inside := _focus_is_inside()
	current_projection = normalized_projection
	scale_options = _array_copy(current_projection.get("scale_options", []))
	selected_scale_id = StringName(current_projection.get("selected_scale_id", &""))
	selected_map_id = StringName(current_projection.get("selected_map_id", &""))
	active_run_locked = bool(current_projection.get("active_run_locked", false))
	selection_exact = bool(current_projection.get("selection_exact", true))
	difficulty_options = _array_copy(current_projection.get("difficulty_options", []))
	selected_detail = _dictionary_copy(current_projection.get("selected_detail", {}))
	if not selection_exact:
		selected_detail.clear()
	elif selected_detail.is_empty() and not selected_map_id.is_empty():
		selected_detail = _find_map_option(difficulty_options, selected_map_id)
	_rebuild_scale_buttons()
	_rebuild_difficulty_buttons()
	_refresh_detail()
	_wire_focus_neighbors()
	if focus_was_inside:
		call_deferred("restore_focus", last_focus_key)


func set_active(value: bool) -> void:
	page_active = value
	visible = value
	process_mode = Node.PROCESS_MODE_INHERIT if value else Node.PROCESS_MODE_DISABLED
	if not value and _focus_is_inside() and is_inside_tree():
		get_viewport().gui_release_focus()


func is_active() -> bool:
	return page_active


func set_reduced_motion_enabled(value: bool) -> void:
	reduced_motion = value
	if reduced_motion:
		modulate = Color.WHITE


func is_reduced_motion_enabled() -> bool:
	return reduced_motion


func set_ui_scale_factor(value: float) -> void:
	ui_scale_factor = Art10UISkinKitScript.normalize_runtime_ui_scale_factor(value)
	set_meta("runtime_ui_scale_factor", ui_scale_factor)
	_refresh_ui_scale_metrics()
	if built:
		_refresh_detail()


func get_ui_scale_factor() -> float:
	return ui_scale_factor


func focus_buttons() -> Array[Button]:
	var result: Array[Button] = []
	for scale_id in EXPECTED_SCALE_IDS:
		var scale_button := scale_buttons.get(scale_id) as Button
		if _is_focus_candidate(scale_button):
			result.append(scale_button)
	for raw_option in difficulty_options:
		var option := _dictionary_copy(raw_option)
		var map_id := StringName(option.get("map_config_id", option.get("id", &"")))
		var difficulty_button := difficulty_buttons.get(map_id) as Button
		if _is_focus_candidate(difficulty_button):
			result.append(difficulty_button)
	if _is_focus_candidate(select_action_button):
		result.append(select_action_button)
	return result


func restore_focus(preferred_key: StringName = &"") -> bool:
	if not page_active or not is_visible_in_tree():
		return false
	var key := preferred_key if not preferred_key.is_empty() else last_focus_key
	var preferred := focus_button_by_key.get(key) as Button
	if preferred == null and not key.is_empty():
		preferred = focus_button_by_key.get(StringName("scale:%s" % String(key))) as Button
	if preferred == null and not key.is_empty():
		preferred = focus_button_by_key.get(StringName("map:%s" % String(key))) as Button
	if _is_focus_candidate(preferred):
		preferred.grab_focus()
		return true
	var candidates := focus_buttons()
	if candidates.is_empty():
		return false
	candidates[0].grab_focus()
	return true


func get_selected_scale_id() -> StringName:
	return selected_scale_id


func get_preview_map_id() -> StringName:
	return StringName(selected_detail.get("map_config_id", selected_detail.get("id", &"")))


func is_empty_state_visible() -> bool:
	return empty_state_panel != null and empty_state_panel.visible


func projection_snapshot() -> Dictionary:
	return {
		"selected_scale_id": selected_scale_id,
		"selected_map_id": selected_map_id,
		"preview_map_id": get_preview_map_id(),
		"active_run_locked": active_run_locked,
		"selection_exact": selection_exact,
		"scale_count": scale_options.size(),
		"difficulty_count": difficulty_options.size(),
		"empty": is_empty_state_visible(),
	}


func _clear_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	scale_buttons.clear()
	difficulty_buttons.clear()
	focus_button_by_key.clear()
	metric_captions.clear()
	metric_values.clear()
	detail_content_nodes.clear()
	scale_button_group = ButtonGroup.new()
	difficulty_button_group = ButtonGroup.new()
	scale_button_group.allow_unpress = false
	difficulty_button_group.allow_unpress = false
	scale_status_label = null
	detail_title_label = null
	detail_artwork = null
	detail_description_label = null
	select_action_button = null
	empty_state_panel = null
	empty_state_title = null
	empty_state_body = null


func _rebuild_scale_buttons() -> void:
	for raw_button in scale_buttons.values():
		var old_button := raw_button as Button
		if old_button != null:
			focus_button_by_key.erase(StringName("scale:%s" % String(_button_scale_id(old_button))))
			remove_child(old_button)
			old_button.queue_free()
	scale_buttons.clear()
	scale_button_group = ButtonGroup.new()
	scale_button_group.allow_unpress = false
	for index in range(mini(scale_options.size(), DeployPrepLayoutContractScript.MAP_SCALE_BUTTON_RECTS.size())):
		var option := _dictionary_copy(scale_options[index])
		var scale_id := StringName(option.get("scale_id", &""))
		if scale_id.is_empty():
			continue
		var button := _add_button(
			"MapScale_%s" % String(scale_id),
			DeployPrepLayoutContractScript.MAP_SCALE_BUTTON_RECTS[index],
			_scale_button_text(option),
			&"secondary",
			&"body_small"
		)
		button.toggle_mode = true
		button.button_group = scale_button_group
		button.set_meta("scale_id", scale_id)
		_add_scale_grid(button, int(option.get("width", String(scale_id).get_slice("x", 0).to_int())))
		button.tooltip_text = "%s 地图与解锁条件" % _scale_label(option)
		button.pressed.connect(_on_scale_pressed.bind(scale_id))
		scale_buttons[scale_id] = button
		_register_focus_button(button, StringName("scale:%s" % String(scale_id)))
	_refresh_scale_buttons()
	_refresh_scale_status()


func _rebuild_difficulty_buttons() -> void:
	for raw_button in difficulty_buttons.values():
		var old_button := raw_button as Button
		if old_button != null:
			var old_map_id := StringName(old_button.get_meta("map_config_id", &""))
			focus_button_by_key.erase(StringName("map:%s" % String(old_map_id)))
			remove_child(old_button)
			old_button.queue_free()
	difficulty_buttons.clear()
	difficulty_button_group = ButtonGroup.new()
	difficulty_button_group.allow_unpress = false
	for index in range(difficulty_options.size()):
		var option := _dictionary_copy(difficulty_options[index])
		var map_id := StringName(option.get("map_config_id", option.get("id", &"")))
		if map_id.is_empty():
			continue
		var button := _add_button(
			"MapDifficulty_%s" % String(map_id),
			DeployPrepLayoutContractScript.map_difficulty_button_rect(index, difficulty_options.size()),
			_difficulty_button_text(option),
			&"secondary",
			&"body_small"
		)
		button.toggle_mode = true
		button.button_group = difficulty_button_group
		button.set_meta("map_config_id", map_id)
		button.tooltip_text = _difficulty_tooltip(option)
		button.pressed.connect(_on_difficulty_pressed.bind(map_id))
		difficulty_buttons[map_id] = button
		_register_focus_button(button, StringName("map:%s" % String(map_id)))


func _refresh_scale_buttons() -> void:
	for raw_option in scale_options:
		var option := _dictionary_copy(raw_option)
		var scale_id := StringName(option.get("scale_id", &""))
		var button := scale_buttons.get(scale_id) as Button
		if button == null:
			continue
		var has_open_map := _scale_unlocked_count(option) > 0
		_apply_map_choice_skin(button, &"normal" if has_open_map else &"locked", scale_id == selected_scale_id)


func _refresh_difficulty_buttons() -> void:
	var preview_map_id := get_preview_map_id()
	for raw_option in difficulty_options:
		var option := _dictionary_copy(raw_option)
		var map_id := StringName(option.get("map_config_id", option.get("id", &"")))
		var button := difficulty_buttons.get(map_id) as Button
		if button == null:
			continue
		var state := &"normal"
		if not _map_unlocked(option):
			state = &"locked"
		elif map_id == selected_map_id:
			state = &"selected"
		_apply_map_choice_skin(button, state, map_id == preview_map_id)


func _refresh_scale_status() -> void:
	if scale_status_label == null:
		return
	if active_run_locked:
		scale_status_label.text = "探索中，地图已锁定"
	elif not selected_detail.is_empty() and selected_map_id != get_preview_map_id():
		var adopted := _find_map_across_scales(selected_map_id)
		scale_status_label.text = "已选地图\n%s" % str(adopted.get("display_name", "尚未选择"))
	else:
		scale_status_label.text = ""
	scale_status_label.visible = not scale_status_label.text.is_empty()
	_apply_scaled_control_font(scale_status_label)


func _refresh_detail() -> void:
	_refresh_difficulty_buttons()
	var empty := selected_detail.is_empty()
	if empty_state_panel != null:
		empty_state_panel.visible = empty
	if empty_state_title != null:
		empty_state_title.visible = empty
	if empty_state_body != null:
		empty_state_body.visible = empty
	for node in detail_content_nodes:
		if node != null:
			node.visible = not empty
	if empty:
		detail_title_label.text = "难度"
		_refresh_empty_copy()
		_refresh_scale_status()
		return

	var map_id := StringName(selected_detail.get("map_config_id", selected_detail.get("id", &"")))
	var unlocked := _map_unlocked(selected_detail)
	var is_selected := map_id == selected_map_id
	detail_artwork.texture = _resolve_map_texture(map_id, selected_detail)
	var tutorial := bool(selected_detail.get("tutorial_map", false))
	detail_title_label.text = "5×5  综合演练" if tutorial else "%s  ·  难度" % str(selected_detail.get("scale_label", ""))
	var state := get_node("MapDetailState") as Label
	state.text = "本次出发" if is_selected else ("预览" if unlocked else "预览 · 未解锁")
	state.add_theme_color_override("font_color", Color("#15534a") if is_selected else Color("#8b371a"))
	_apply_scaled_control_font(state)
	for button: Button in difficulty_buttons.values():
		button.visible = not tutorial or difficulty_options.size() > 1
	tutorial_goal_label.visible = tutorial
	tutorial_goal_label.text = "读雷数选路，搜集物资，从信标撤离。"
	_show_room_metrics()
	if tutorial:
		(metric_captions[&"cap"] as Label).text = "演练记录"
		_show_metric(&"cap", "完成" if selected_detail.get("tutorial_completed", false) else "未完成")
	else:
		(metric_captions[&"cap"] as Label).text = "经验上限"
	if not unlocked:
		detail_description_label.text = "解锁条件\n" + _map_lock_reason(selected_detail).replace(" · ", "\n")
	elif tutorial and is_selected:
		detail_description_label.text = "基地配发，不消耗库存。\n演练物品不入库。"
	elif is_selected:
		detail_description_label.text = "可在携带清单核对装备和委托。"
	else:
		detail_description_label.text = ""
	detail_description_label.visible = not detail_description_label.text.is_empty()
	detail_description_label.add_theme_color_override("font_color", Color("#72391f"))

	var action := _dictionary_copy(selected_detail.get("select_action", {}))
	var action_enabled := bool(action.get("enabled", false)) and unlocked and not active_run_locked and not is_selected
	select_action_button.visible = action_enabled
	select_action_button.disabled = not action_enabled
	select_action_button.text = ("选用教程" if tutorial else "选用此图") if action_enabled else ""
	select_action_button.tooltip_text = ""
	_apply_button_skin(select_action_button, &"primary" if action_enabled else &"disabled", &"button", &"action", &"normal" if action_enabled else &"disabled")
	_refresh_scale_status()
	_refit_dynamic_controls()


func _refresh_empty_copy() -> void:
	if empty_state_title == null or empty_state_body == null:
		return
	if scale_options.is_empty():
		empty_state_title.text = "暂无地图资料"
	elif not selection_exact:
		empty_state_title.text = "请重新选择地图"
	elif difficulty_options.is_empty():
		empty_state_title.text = "该地图暂无难度"
	else:
		empty_state_title.text = "请选择难度"
	empty_state_body.hide()
	_refit_dynamic_controls()


func _on_scale_pressed(scale_id: StringName) -> void:
	var option := _find_scale_option(scale_id)
	if option.is_empty():
		return
	selected_scale_id = scale_id
	difficulty_options = _maps_for_scale(option)
	var selected_in_scale := _find_map_option(difficulty_options, selected_map_id)
	selected_detail = selected_in_scale if not selected_in_scale.is_empty() else (_dictionary_copy(difficulty_options[0]) if not difficulty_options.is_empty() else {})
	_refresh_scale_buttons()
	_rebuild_difficulty_buttons()
	_refresh_detail()
	_wire_focus_neighbors()
	scale_requested.emit(scale_id)
	if not reduced_motion:
		Art10UISkinKitScript.play_feedback_pulse(scale_buttons.get(scale_id) as Control, &"success", 0.20)


func _on_difficulty_pressed(map_id: StringName) -> void:
	var option := _find_map_option(difficulty_options, map_id)
	if option.is_empty():
		return
	selected_detail = option
	_refresh_detail()
	_wire_focus_neighbors()
	if not reduced_motion:
		Art10UISkinKitScript.play_feedback_pulse(difficulty_buttons.get(map_id) as Control, &"success" if _map_unlocked(option) else &"warning", 0.18)


func _on_select_action_pressed() -> void:
	if active_run_locked or selected_detail.is_empty() or not _map_unlocked(selected_detail):
		return
	var map_id := StringName(selected_detail.get("map_config_id", selected_detail.get("id", &"")))
	if map_id.is_empty() or map_id == selected_map_id:
		return
	var action := _dictionary_copy(selected_detail.get("select_action", {}))
	if action.is_empty() or not bool(action.get("enabled", false)):
		return
	if StringName(action.get("action", action.get("id", &""))) != &"select_map" or not action.has("map_config_id"):
		return
	var action_map_id := StringName(action.get("map_config_id", &""))
	if action_map_id != map_id:
		return
	map_requested.emit(map_id)
	if not reduced_motion:
		Art10UISkinKitScript.play_feedback_pulse(select_action_button, &"success", 0.32)


func _normalize_projection(projection: Dictionary) -> Dictionary:
	var source := projection.duplicate(true)
	for key in [&"map_projection", &"deploy_map_projection", &"map_split_projection"]:
		var nested := _dictionary_copy(source.get(key, {}))
		if not nested.is_empty():
			source = nested
			break
	if source.has("config"):
		var config := _dictionary_copy(source.get("config", {}))
		for key in [&"deploy_map_projection", &"map_projection"]:
			var nested_config := _dictionary_copy(config.get(key, {}))
			if not nested_config.is_empty():
				source = nested_config
				break

	var normalized := source.duplicate(true)
	var normalized_scales := _array_copy(source.get("scale_options", []))
	if normalized_scales.is_empty():
		var flat_maps := _array_copy(source.get("map_definitions", source.get("maps", source.get("options", []))))
		normalized_scales = _group_flat_maps(flat_maps)
	normalized["scale_options"] = normalized_scales
	normalized["selected_map_id"] = StringName(source.get("selected_map_id", source.get("map_config_id", &"")))
	normalized["selected_scale_id"] = StringName(source.get("selected_scale_id", source.get("scale_id", &"")))
	normalized["active_run_locked"] = bool(source.get("active_run_locked", source.get("locked", false)))
	normalized["selection_exact"] = bool(source.get("selection_exact", false))
	var options := _array_copy(source.get("difficulty_options", []))
	if options.is_empty() and not StringName(normalized["selected_scale_id"]).is_empty():
		for raw_scale in normalized_scales:
			var scale := _dictionary_copy(raw_scale)
			if StringName(scale.get("scale_id", &"")) == StringName(normalized["selected_scale_id"]):
				options = _maps_for_scale(scale)
				break
	normalized["difficulty_options"] = options
	normalized["selected_detail"] = _dictionary_copy(source.get("selected_detail", source.get("detail", {})))
	return normalized


func _group_flat_maps(maps: Array) -> Array:
	var result: Array = []
	for expected_id in EXPECTED_SCALE_IDS:
		var grouped: Array = []
		for raw_map in maps:
			var map := _dictionary_copy(raw_map)
			if _scale_id_for(map) == expected_id:
				grouped.append(map)
		if grouped.is_empty():
			continue
		result.append({
			"scale_id": expected_id,
			"scale_label": String(expected_id).replace("x", "×"),
			"map_name": "常规扫雷",
			"display_name": "常规扫雷",
			"maps": grouped,
			"map_count": grouped.size(),
		})
	return result


func _scale_id_for(map: Dictionary) -> StringName:
	var explicit := StringName(map.get("scale_id", &""))
	if not explicit.is_empty():
		return explicit
	var width := int(map.get("width", 0))
	var height := int(map.get("height", width))
	return StringName("%dx%d" % [width, height]) if width > 0 and height > 0 else &""


func _find_scale_option(scale_id: StringName) -> Dictionary:
	for raw_option in scale_options:
		var option := _dictionary_copy(raw_option)
		if StringName(option.get("scale_id", &"")) == scale_id:
			return option
	return {}


func _find_map_option(options: Array, map_id: StringName) -> Dictionary:
	for raw_option in options:
		var option := _dictionary_copy(raw_option)
		if StringName(option.get("map_config_id", option.get("id", &""))) == map_id:
			return option
	return {}


func _find_map_across_scales(map_id: StringName) -> Dictionary:
	for raw_scale in scale_options:
		var found := _find_map_option(_maps_for_scale(_dictionary_copy(raw_scale)), map_id)
		if not found.is_empty():
			return found
	return {}


func _maps_for_scale(option: Dictionary) -> Array:
	return _array_copy(option.get("maps", option.get("difficulty_options", option.get("options", []))))


func _scale_label(option: Dictionary) -> String:
	var label := String(option.get("scale_label", ""))
	if label.is_empty():
		label = String(option.get("scale_id", "")).replace("x", "×")
	return label


func _scale_button_text(option: Dictionary) -> String:
	if StringName(option.get("scale_id", &"")) == &"5x5":
		return "%s 教程" % _scale_label(option)
	return "%s\n未解锁" % _scale_label(option) if _scale_unlocked_count(option) == 0 else _scale_label(option)


func _scale_unlocked_count(option: Dictionary) -> int:
	if option.has("unlocked_count"):
		return int(option["unlocked_count"])
	var count := 0
	for raw_map in _maps_for_scale(option):
		if _map_unlocked(raw_map as Dictionary):
			count += 1
	return count


func _add_scale_grid(button: Button, side: int) -> void:
	if side <= 0:
		return
	var grid_extent := side * MAP_GRID_CELL_PITCH + 1
	var texture_extent := grid_extent + 6
	var pixels := Image.create_empty(texture_extent, texture_extent, false, Image.FORMAT_RGBA8)
	pixels.fill(Color("524431"))
	pixels.fill_rect(Rect2i(1, 1, texture_extent - 2, texture_extent - 2), Color("162827"))
	pixels.fill_rect(Rect2i(3, 3, grid_extent, grid_extent), Color("678780"))
	for row in range(side):
		for column in range(side):
			var x := 4 + column * MAP_GRID_CELL_PITCH
			var y := 4 + row * MAP_GRID_CELL_PITCH
			var landmark := (row == 0 and column == 0) or (row == side - 1 and column == side - 1)
			pixels.fill_rect(Rect2i(x, y, 2, 2), Color("ffda86") if landmark else Color("172e2a"))
	var grid := TextureRect.new()
	grid.name = "MapScaleGrid"
	grid.texture = ImageTexture.create_from_image(pixels)
	grid.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.position = Vector2(
		floorf((MAP_SCALE_PLATE_TEXT_MARGIN - texture_extent) * 0.5) + 1.0,
		floorf((button.size.y - texture_extent) * 0.5)
	)
	button.add_child(grid)


func _difficulty_button_text(option: Dictionary) -> String:
	var label := String(option.get("difficulty_label", option.get("difficulty", "难度")))
	if not _map_unlocked(option):
		return "%s · 锁定" % label
	var map_id := StringName(option.get("map_config_id", option.get("id", &"")))
	return "✓  %s" % label if map_id == selected_map_id else label


func _difficulty_tooltip(option: Dictionary) -> String:
	if not _map_unlocked(option):
		return _map_lock_reason(option)
	return "已选用" if StringName(option.get("map_config_id", &"")) == selected_map_id else ""


func _map_unlocked(option: Dictionary) -> bool:
	if option.has("unlocked"):
		return bool(option.get("unlocked", false))
	var action := _dictionary_copy(option.get("select_action", {}))
	return bool(action.get("enabled", false)) if action.has("enabled") else false


func _map_lock_reason(detail: Dictionary) -> String:
	var reason := Art10UISkinKitScript.sanitize_player_copy(String(detail.get("lock_reason", "")))
	return reason if not reason.is_empty() else "暂未开放。"


func _resolve_map_texture(map_id: StringName, detail: Dictionary) -> Texture2D:
	if bool(detail.get("tutorial_map", false)):
		return preload("res://assets/ui/salvage_skin/map.png")
	var explicit_ref := _dictionary_copy(detail.get("asset_ref", detail.get("art_ref", {})))
	if not explicit_ref.is_empty():
		var explicit_texture := Art09ManifestAssetMappingScript.resolve_texture(explicit_ref)
		if explicit_texture != null:
			return explicit_texture
	if not map_id.is_empty():
		var exact_ref := Art25ContentAssetContractScript.deploy_card_ref(StringName("m7_map_%s" % String(map_id)))
		var exact_texture := Art09ManifestAssetMappingScript.resolve_texture(exact_ref)
		if exact_texture != null:
			return exact_texture
	return Art09ManifestAssetMappingScript.resolve_texture(Art22DeployPrepAssetContractScript.route_ref(&"map_unlocked_route"))


func _show_room_metrics() -> void:
	_show_metric(&"mine", str(selected_detail.mine_count) if selected_detail.has("mine_count") else "")
	var fixed := int(selected_detail.get("visible_exit_count", 0))
	var hidden := int(selected_detail.get("hidden_exit_count", selected_detail.get("random_exit_count", 0)))
	var exit_caption := metric_captions[&"exit"] as Label
	exit_caption.text = "出口"
	var exit_value := ""
	if fixed > 0 and hidden > 0:
		exit_value = "固定 %d · 隐藏 %d" % [fixed, hidden]
	elif fixed > 0 or hidden > 0:
		exit_caption.text = "固定出口" if fixed > 0 else "隐藏出口"
		exit_value = str(maxi(fixed, hidden))
	elif selected_detail.has("exit_count"):
		exit_value = str(selected_detail.exit_count)
	_show_metric(&"exit", exit_value)
	for id: StringName in [&"event", &"monster", &"chest"]:
		var key := "%s_room_count" % id
		_show_metric(id, str(selected_detail.get(key, selected_detail.get("content_room_count", ""))))
	var cap := int(selected_detail.get("experience_cap", 0))
	var percent := int(selected_detail.get("experience_percent", 0))
	_show_metric(&"cap", str(cap) if cap > 0 else "")
	_show_metric(&"bonus", "%+d%%" % (percent - 100) if percent > 0 and percent != 100 else "")


func _add_metric(id: StringName, caption: String, caption_rect: Rect2, value_rect: Rect2, value_size: int) -> void:
	var name_stem := "MapMetric" + String(id).capitalize()
	var key := _add_label(name_stem + "Caption", caption_rect, caption, 14, Desk.INK)
	key.add_theme_color_override("font_color", Color("#594932"))
	var value := _add_label(name_stem + "Value", value_rect, "", value_size, Desk.INK)
	value.add_theme_color_override("font_color", Color("#33291d"))
	metric_captions[id] = key
	metric_values[id] = value
	detail_content_nodes.append(key)
	detail_content_nodes.append(value)


func _show_metric(id: StringName, copy: String) -> void:
	var value := metric_values[id] as Label
	value.text = copy
	value.visible = not copy.is_empty()
	(metric_captions[id] as Label).visible = value.visible

func _add_panel(node_name: String, rect: Rect2, tone: StringName) -> Panel:
	var panel := Panel.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if node_name == "MapDetailColumn":
		panel.add_theme_stylebox_override("panel", Desk.sheet())
	elif node_name == "MapDetailMetricsPanel":
		panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else:
		panel.add_theme_stylebox_override("panel", StationSkin.panel(StationSkin.DEEP if tone == &"deep" else StationSkin.SURFACE))
	_set_rect(panel, rect)
	add_child(panel)
	return panel


func _add_color_rect(node_name: String, rect: Rect2, color: Color) -> ColorRect:
	var node := ColorRect.new()
	node.name = node_name
	node.color = color
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_rect(node, rect)
	add_child(node)
	return node


func _add_label(node_name: String, rect: Rect2, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	var composition_role := &"body"
	if node_name.ends_with("Title") or node_name.ends_with("Name"):
		composition_role = &"title"
	elif node_name.ends_with("Status") or node_name.ends_with("State") or node_name.ends_with("Role"):
		composition_role = &"status"
	Art10UISkinKitScript.apply_composition_label(label, composition_role, font_size, color)
	var is_record := node_name.begins_with("MapDetail") or node_name.begins_with("MapMetric") or node_name == "MapTutorialGoal"
	StationSkin.apply_label(label, Desk.INK if is_record else (StationSkin.BRASS if composition_role == &"title" else StationSkin.INK))
	label.set_meta("deploy_map_base_font_size", font_size)
	label.set_meta("deploy_map_composition_role", composition_role)
	label.set_meta("deploy_map_max_font_size", maxi(font_size, int(floor(rect.size.y - 4.0))))
	var max_lines := _label_max_lines(node_name)
	label.set_meta("deploy_map_max_lines", max_lines)
	label.set_meta("deploy_map_multiline", max_lines > 1)
	label.set_meta("deploy_map_text_padding", Vector2(4, 2))
	label.set_meta("deploy_map_text_bounds", rect.size)
	_apply_label_flow_policy(label)
	_apply_scaled_control_font(label)
	_set_rect(label, rect)
	add_child(label)
	return label


func _add_button(node_name: String, rect: Rect2, text: String, tone: StringName, token: StringName) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.set_meta("deploy_map_font_token", token)
	button.set_meta(
		"deploy_map_max_font_size",
		maxi(Art10UISkinKitScript.font_size(token), int(floor(rect.size.y - 10.0)))
	)
	button.set_meta("deploy_map_text_bounds", rect.size)
	_set_rect(button, rect)
	add_child(button)
	_apply_button_skin(button, tone, token, &"filter", &"normal")
	return button


func _apply_map_choice_skin(button: Button, state: StringName, previewed: bool) -> void:
	button.set_pressed_no_signal(previewed)
	var left_margin := MAP_SCALE_PLATE_TEXT_MARGIN if button.has_meta("scale_id") else 12
	var right_margin := 10 if button.has_meta("scale_id") else 12
	StationSkin.style_button(button, &"normal", state, left_margin, right_margin)
	button.set_meta("deploy_map_text_bounds", button.size - Vector2(left_margin + right_margin, 0))
	button.set_meta("deploy_map_text_padding", Vector2(0, 4))
	_apply_scaled_control_font(button)

	var rim := button.get_node_or_null("MapPreviewRim") as Panel
	if rim == null:
		rim = Panel.new()
		rim.name = "MapPreviewRim"
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rim.add_theme_stylebox_override("panel", _choice_rim(MAP_PREVIEW_RIM))
		button.add_child(rim)
		_set_rect(rim, Rect2(Vector2(3, 3), button.size - Vector2(6, 6)))
	rim.visible = previewed


func _choice_rim(color: Color) -> StyleBoxFlat:
	var rim := StyleBoxFlat.new()
	rim.draw_center = false
	rim.border_color = color
	rim.set_border_width_all(2)
	return rim


func _apply_button_skin(button: Button, tone: StringName, token: StringName, control_id: StringName, state: StringName) -> void:
	if button == null:
		return
	StationSkin.style_button(button, tone, state, 8, 8)
	button.set_meta("deploy_map_font_token", token)
	_apply_scaled_control_font(button)


func _refresh_ui_scale_metrics() -> void:
	for control in _control_descendants(self):
		if control.has_meta("deploy_map_base_font_size") or control.has_meta("deploy_map_font_token"):
			_apply_scaled_control_font(control)


func _apply_scaled_control_font(control: Control) -> void:
	if control == null:
		return
	var base_font_size := 0
	if control.has_meta("deploy_map_base_font_size"):
		base_font_size = int(control.get_meta("deploy_map_base_font_size", 0))
	elif control.has_meta("deploy_map_font_token"):
		base_font_size = Art10UISkinKitScript.font_size(
			StringName(control.get_meta("deploy_map_font_token", &"body"))
		)
	if base_font_size <= 0:
		return
	var scaled_font_size := Art10UISkinKitScript.scaled_font_size(base_font_size, ui_scale_factor)
	var max_font_size := int(control.get_meta("deploy_map_max_font_size", scaled_font_size))
	var text := ""
	var multiline := false
	var alignment := HORIZONTAL_ALIGNMENT_LEFT
	var padding := Vector2(12, 8)
	if control is Label:
		var label := control as Label
		text = label.text
		multiline = bool(label.get_meta("deploy_map_multiline", false))
		alignment = label.horizontal_alignment
		padding = label.get_meta("deploy_map_text_padding", Vector2(4, 2))
	elif control is Button:
		var button := control as Button
		text = button.text
		multiline = text.contains("\n")
		alignment = button.alignment
		padding = button.get_meta("deploy_map_text_padding", padding)
	var fit := DeployPrepLayoutContractScript.fit_text(
		text,
		control.get_theme_font("font"),
		control.get_meta("deploy_map_text_bounds", control.size),
		base_font_size,
		ui_scale_factor,
		multiline,
		alignment,
		padding,
		max_font_size
	)
	scaled_font_size = int(fit.get("font_size", scaled_font_size))
	control.add_theme_font_size_override("font_size", scaled_font_size)
	control.set_meta("deploy_text_fit", fit)
	control.set_meta("runtime_ui_scale_factor", ui_scale_factor)
	if control is Label:
		_apply_label_flow_policy(control as Label)


func _refit_dynamic_controls() -> void:
	for control in [
		scale_status_label,
		detail_description_label,
		tutorial_goal_label,
		select_action_button,
		empty_state_title,
		empty_state_body,
	]:
		if control != null:
			_apply_scaled_control_font(control)
	for raw_label in metric_captions.values() + metric_values.values():
		var metric_label := raw_label as Label
		if metric_label != null:
			_apply_scaled_control_font(metric_label)


func _label_max_lines(node_name: String) -> int:
	match node_name:
		"MapScaleCaption":
			return 2
		"MapScaleStatus":
			return 5
		"MapTutorialGoal":
			return 1
		"MapDetailDescription":
			return 5
		"MapEmptyStateBody":
			return 4
		_:
			return 1


func _apply_label_flow_policy(label: Label) -> void:
	if label == null:
		return
	var max_lines := int(label.get_meta("deploy_map_max_lines", 1))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if max_lines > 1 else TextServer.AUTOWRAP_OFF
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.max_lines_visible = max_lines


func _control_descendants(root_node: Node) -> Array[Control]:
	var result: Array[Control] = []
	for child in root_node.get_children():
		if child is Control:
			result.append(child as Control)
		result.append_array(_control_descendants(child))
	return result


func _register_focus_button(button: Button, key: StringName) -> void:
	if button == null:
		return
	focus_button_by_key[key] = button
	button.focus_entered.connect(_remember_focus.bind(key))


func _remember_focus(key: StringName) -> void:
	last_focus_key = key


func _wire_focus_neighbors() -> void:
	var scales: Array[Button] = []
	for scale_id in EXPECTED_SCALE_IDS:
		var button := scale_buttons.get(scale_id) as Button
		if button != null:
			scales.append(button)
	var difficulties: Array[Button] = []
	for raw_option in difficulty_options:
		var option := _dictionary_copy(raw_option)
		var button := difficulty_buttons.get(StringName(option.get("map_config_id", option.get("id", &"")))) as Button
		if _is_focus_candidate(button):
			difficulties.append(button)
	var selected_scale_button := scale_buttons.get(selected_scale_id) as Button
	if selected_scale_button == null and not scales.is_empty():
		selected_scale_button = scales[0]
	for index in range(scales.size()):
		var scale_button := scales[index]
		scale_button.focus_neighbor_top = scale_button.get_path_to(scales[maxi(0, index - 1)])
		scale_button.focus_neighbor_bottom = scale_button.get_path_to(scales[mini(scales.size() - 1, index + 1)])
		if not difficulties.is_empty():
			scale_button.focus_neighbor_right = scale_button.get_path_to(difficulties[0])
		elif _is_focus_candidate(select_action_button):
			scale_button.focus_neighbor_right = scale_button.get_path_to(select_action_button)
		else:
			scale_button.focus_neighbor_right = NodePath()
	for index in range(difficulties.size()):
		var difficulty_button := difficulties[index]
		difficulty_button.focus_neighbor_left = difficulty_button.get_path_to(difficulties[maxi(0, index - 1)] if index > 0 else (selected_scale_button if selected_scale_button != null else difficulty_button))
		var right_target := select_action_button if index == difficulties.size() - 1 and _is_focus_candidate(select_action_button) else difficulties[mini(difficulties.size() - 1, index + 1)]
		difficulty_button.focus_neighbor_right = difficulty_button.get_path_to(right_target)
		difficulty_button.focus_neighbor_bottom = difficulty_button.get_path_to(select_action_button) if _is_focus_candidate(select_action_button) else NodePath()
	if select_action_button != null:
		if not difficulties.is_empty():
			var preview_button := difficulty_buttons.get(get_preview_map_id()) as Button
			select_action_button.focus_neighbor_top = select_action_button.get_path_to(preview_button if preview_button != null else difficulties[0])
		elif selected_scale_button != null:
			select_action_button.focus_neighbor_top = select_action_button.get_path_to(selected_scale_button)
		if selected_scale_button != null:
			select_action_button.focus_neighbor_left = select_action_button.get_path_to(selected_scale_button)


func _button_scale_id(button: Button) -> StringName:
	return StringName(button.get_meta("scale_id", &"")) if button != null else &""


func _focus_is_inside() -> bool:
	if not is_inside_tree():
		return false
	var focus := get_viewport().gui_get_focus_owner()
	return focus != null and (focus == self or is_ancestor_of(focus))


func _is_focus_candidate(button: Button) -> bool:
	return button != null and is_instance_valid(button) and button.visible and not button.disabled and button.focus_mode != Control.FOCUS_NONE


func _set_rect(control: Control, rect: Rect2) -> void:
	control.position = rect.position.round()
	control.size = rect.size.round()


func _array_copy(value: Variant) -> Array:
	return (value as Array).duplicate(true) if value is Array else []


func _dictionary_copy(value: Variant) -> Dictionary:
	return (value as Dictionary).duplicate(true) if value is Dictionary else {}
