extends Control
class_name TutorialPopupPanel

const UILayoutProfileScript := preload("res://scripts/ui/shell/ui_layout_profile.gd")
const UILayerContractScript := preload("res://scripts/ui/shell/ui_layer_contract.gd")
const SemanticActionHintScript := preload("res://scripts/core/input/semantic_action_hint.gd")
const Art10UISkinKitScript := preload("res://scripts/presentation/art10_ui_skin_kit.gd")
const RunVectorSkin := preload("res://scripts/ui/run_surface/run_vector_skin.gd")
const PresentationThemeScript := preload("res://scripts/presentation/presentation_theme.gd")
const RunSurfaceModelScript := preload("res://scripts/ui/run_surface/run_surface_model.gd")

signal confirmed
signal cancelled

var popup: Dictionary = {}
var layout_profile: Dictionary = {}
var ui_scale_factor := 1.0
var _last_popup_id: StringName = &""
var _presentation_occluded := false
var _confirm_nudge: Tween
var _step_bars: Array[ColorRect] = []


func apply_popup(next_popup: Dictionary) -> void:
	var next_id := StringName(next_popup.get("id", &""))
	var popup_changed := next_id != _last_popup_id
	popup = next_popup.duplicate(true)
	_last_popup_id = next_id
	_refresh(popup_changed)


func set_presentation_occluded(occluded: bool) -> void:
	if _presentation_occluded == occluded:
		return
	_presentation_occluded = occluded
	_refresh(false)


func apply_layout_profile(next_profile: Dictionary) -> void:
	layout_profile = next_profile.duplicate(true)
	if layout_profile.has("ui_scale_factor"):
		ui_scale_factor = clampf(float(layout_profile.get("ui_scale_factor", 1.0)), 1.0, 1.5)
	else:
		layout_profile["ui_scale_factor"] = ui_scale_factor
	_refresh(false)


func set_ui_scale_factor(value: float) -> void:
	ui_scale_factor = Art10UISkinKitScript.normalize_runtime_ui_scale_factor(value)
	set_meta("runtime_ui_scale_factor", ui_scale_factor)
	layout_profile["ui_scale_factor"] = ui_scale_factor
	_refresh(false)


func layout_snapshot() -> Dictionary:
	var panel := get_node_or_null("Panel") as Panel
	var message := get_node_or_null("Panel/Content/Message") as RichTextLabel
	var button := get_node_or_null("Panel/Content/ConfirmButton") as Button
	var blocking := bool(popup.get("blocking", false))
	var profile := _resolved_layout_profile()
	return {
		"visible": visible,
		"blocking": blocking,
		"presentation_occluded": _presentation_occluded,
		"ui_scale_factor": ui_scale_factor,
		"panel_rect": panel.get_global_rect() if panel != null else Rect2(),
		"message_rect": message.get_global_rect() if message != null else Rect2(),
		"message_content_height": message.get_content_height() if message != null else 0.0,
		"message_scroll_active": message.scroll_active if message != null else false,
		"button_rect": button.get_global_rect() if button != null and button.visible else Rect2(),
		"button_text": button.text if button != null else "",
		"button_tooltip": button.tooltip_text if button != null else "",
		"geometry": _tutorial_geometry(profile),
	}


func _ready() -> void:
	ui_scale_factor = Art10UISkinKitScript.runtime_ui_scale_factor()
	Art10UISkinKitScript.apply_player_ui_theme(self)
	var panel := get_node_or_null("Panel") as Panel
	if panel != null:
		panel.add_theme_stylebox_override("panel", RunVectorSkin.frame(RunVectorSkin.PANEL, Vector4.ONE * 20.0))
		for i in 4:
			var segment := ColorRect.new()
			segment.name = "RecoveryStep%d" % (i + 1)
			segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
			panel.add_child(segment)
			_step_bars.append(segment)
	var button := get_node_or_null("Panel/Content/ConfirmButton") as Button
	if button != null:
		Art10UISkinKitScript.apply_button(button, &"primary")
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		button.pressed.connect(func() -> void: confirmed.emit())
	var cancel := Button.new()
	cancel.name = "CancelButton"
	cancel.text = "取消" if SemanticActionHintScript.touch_active() else "取消 · Esc"
	cancel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cancel.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	Art10UISkinKitScript.apply_button(cancel, &"secondary")
	cancel.pressed.connect(func() -> void: cancelled.emit())
	get_node("Panel/Content").add_child(cancel)
	_refresh(true)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not bool(popup.get("blocking", false)):
		return
	var confirm_action := StringName(popup.get("confirm_action", &"ui_accept"))
	if event.is_action_pressed(String(confirm_action)):
		confirmed.emit()
		get_viewport().set_input_as_handled()


func restore_confirmation_focus() -> void:
	# Returning from the hall can reveal an unchanged blocking prompt. Wait
	# for the navigation event to finish before assigning it the next press.
	call_deferred("_grab_confirm_focus_if_valid", _last_popup_id)


func nudge_confirmation() -> void:
	if not visible or not bool(popup.get("blocking", false)):
		return
	var button := get_node_or_null("Panel/Content/ConfirmButton") as Button
	if button == null or not button.visible or button.disabled:
		return
	button.grab_focus()
	if ProjectSettings.get_setting("accessibility/reduce_motion", false) or (_confirm_nudge != null and _confirm_nudge.is_running()):
		return
	_confirm_nudge = create_tween()
	_confirm_nudge.tween_property(button, "self_modulate", Color(1.25, 1.16, 0.94), 0.11)
	_confirm_nudge.tween_property(button, "self_modulate", Color.WHITE, 0.24)


# Resolve the lesson at display time. A run resumed on another device
# still holds the original wording and descriptors in its save.
func _touch_message(original: String) -> String:
	var lesson := StringName(popup.get("id", &""))
	if bool(popup.get("compact", false)):
		match lesson:
			&"spawn_intro":
				if original.contains("教学天赋点"):
					return original + "\n拖动左下摇杆移动，推满冲刺。"
				return "带一件物资到撤离信标。黄旗标记危险房间。\n拖动左下摇杆移动，推满冲刺。"
			&"number_rule": return "数字是周围八格的雷房数，斜角也算。\n黄旗在左下，右门和下门都能走。"
			&"drill_walk": return "左下摇杆向右推，\n跟着光点穿过门。"
			&"drill_route": return "右门开箱，下门战斗。\n选一路，拿一件物资。"
			&"chest_rule": return "雷数为零，周围安全。\n靠近红箱点「开箱」。"
			&"monster_rule": return "绕过石台，避开亮区。\n点攻击自动选近敌，\n拖动攻击键瞄准。"
			&"drill_pickup": return "靠近发光的物资，\n点「拾取」装包。"
			&"drill_loot_exit": return "靠近掉落物点「拾取」，\n再走右门去撤离点。"
			&"drill_recover_loot": return "上门回物资房，\n左门回战斗房。\n拿一件物资再来。"
			&"exit_goal": return "靠近信标点「撤离」，\n核对清单后确认。"
		return original
	match lesson:
		&"spawn_intro":
			if original.contains("教学天赋点"):
				return original
			return "拖动左下摇杆移动，推满冲刺。\n看地图避开雷房，拾取物资后从信标撤离。\n\n调度台 A-7：公司建议你带回物资。更建议你带回自己。"
		&"number_rule": return "数字表示周围八格的雷房数，斜角也算。怪物和物资不计入。"
		&"mine_rule": return "踩雷扣血，封锁压力升高。同一雷房只触发一次。"
		&"event_rule": return "靠近旅商点「交互」，可治疗、买情报或卖物资。练习黑币带不出教学。"
		&"dice_rule": return "点「交互」下注，每次 20 黑币，输了全扣。也可直接离开。"
		&"altar_rule": return "点「交互」献祭，用生命换黑币和物资。每次消耗递增，可以随时离开。"
		&"trap_rule": return "靠近后点「交互」查看战力要求。战力不足可离开，强拆扣血并升压。"
		&"monster_rule": return "点攻击自动选近敌，拖动可瞄准。击败敌人能拿奖励，也会升压。"
		&"chest_rule": return "靠近物资箱点「开箱」，再点「拾取」。成功撤离后才能结算。"
		&"map_rule": return "点地图，再点未知格插旗或收旗。点可回传的安全格返回。"
		&"route_rule", &"mine_review": return "先看雷数。路线太险时，点地图选可回传的安全格返回。"
		&"exit_goal": return "靠近信标，点「撤离」核对清单，再确认撤离。\n\n教程只记录完成状态，不结算收益或回收物。撤离协议数字越低，继续深入的风险越大。"
	return original


func _refresh(reset_scroll: bool = false) -> void:
	var touch := SemanticActionHintScript.touch_active()
	var blocking := bool(popup.get("blocking", false))
	visible = not popup.is_empty() and (blocking or not _presentation_occluded)
	if not visible or not is_inside_tree():
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if is_inside_tree():
			var focus_owner := get_viewport().gui_get_focus_owner()
			if focus_owner != null and (focus_owner == self or is_ancestor_of(focus_owner)):
				get_viewport().gui_release_focus()
		return
	var title := get_node_or_null("Panel/Content/Title") as Label
	var message := get_node_or_null("Panel/Content/Message") as RichTextLabel
	var button := get_node_or_null("Panel/Content/ConfirmButton") as Button
	var panel := get_node_or_null("Panel") as Panel
	var content := get_node_or_null("Panel/Content") as Control
	var profile := _resolved_layout_profile()
	var geometry := _tutorial_geometry(profile)

	mouse_filter = Control.MOUSE_FILTER_STOP if blocking else Control.MOUSE_FILTER_IGNORE
	UILayerContractScript.apply_layer(self, &"modal" if blocking else &"overlay", 4)
	if panel != null:
		# Non-blocking guidance does not own keyboard focus, but its visible
		# card still stops pointer clicks from reaching an obscured world target.
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		_set_rect(panel, geometry.get("panel_rect", Rect2(304, 12, 260, 520)))
	if content != null and panel != null:
		var step := str(popup.get("title", "")).get_slice("/4 ", 0).to_int() if bool(popup.get("compact", false)) else 0
		var unit_width := (panel.size.x - 52.0) / 4.0
		for i in _step_bars.size():
			var segment := _step_bars[i]
			segment.visible = step in [1, 2, 3, 4]
			segment.color = Color("#415154")
			if i < step:
				segment.color = Color("#ffca76") if blocking and i == step - 1 else Color("#82dbba")
			_set_rect(segment, Rect2(20 + i * (unit_width + 4.0), 13, unit_width, 3))
		var content_inset := 20.0 + 4.0 * ((ui_scale_factor - 1.0) / 0.5)
		if touch and not blocking:
			content_inset = 20.0
		_set_rect(
			content,
			Rect2(
				Vector2(content_inset, content_inset),
				Vector2(
					maxf(1.0, panel.size.x - content_inset * 2.0),
					maxf(1.0, panel.size.y - content_inset * 2.0)
				)
			)
		)

	if title != null:
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Art10UISkinKitScript.apply_player_ui_font(title, &"display")
		title.add_theme_color_override("font_color", Color("#ffd68a") if blocking else PresentationThemeScript.color_for_key(&"ui.accent"))
		title.add_theme_font_size_override(
			"font_size",
			Art10UISkinKitScript.scaled_font_size(
				36,
				ui_scale_factor
			)
		)
		title.text = String(popup.get("title", "教程：%s" % String(popup.get("id", ""))))
	if message != null:
		message.mouse_filter = Control.MOUSE_FILTER_STOP
		message.add_theme_color_override("default_color", PresentationThemeScript.text_color())
		var body_font := Art10UISkinKitScript.readable_font()
		if body_font is Font:
			message.add_theme_font_override("normal_font", body_font as Font)
			message.add_theme_font_override("bold_font", body_font as Font)
		message.add_theme_font_override("italics_font", body_font as Font)
		var body_size := maxi(17, Art10UISkinKitScript.scaled_font_size(Art10UISkinKitScript.font_size(&"body"), ui_scale_factor))
		if touch:
			body_size = 24 if blocking else 21
		message.add_theme_font_size_override("normal_font_size", body_size)
		message.add_theme_font_size_override("bold_font_size", body_size)
		message.add_theme_font_size_override("italics_font_size", body_size)
		message.add_theme_constant_override("line_separation", maxi(2, int(round(3.0 * ui_scale_factor))))
		var original := String(popup.get("message", ""))
		message.text = _touch_message(original) if touch else original
		message.scroll_active = true
		message.scroll_following = false
		if reset_scroll:
			call_deferred("_reset_message_scroll", _last_popup_id)
	if button != null:
		button.visible = blocking or not bool(popup.get("compact", false))
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		Art10UISkinKitScript.apply_button(button, &"primary" if blocking else &"secondary")
		_reserve_button_focus_inset(button)
		if blocking:
			for color_name in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
				button.add_theme_color_override(color_name, Color("#281e13"))
		button.focus_mode = Control.FOCUS_ALL if blocking else Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0.0, round(40.0 * minf(ui_scale_factor, 1.25)))
		button.add_theme_font_size_override(
			"font_size",
			Art10UISkinKitScript.scaled_font_size(
				Art10UISkinKitScript.font_size(&"body"),
				ui_scale_factor
			)
		)
		if blocking:
			var confirm_hint := popup.get("confirm_action_hint", {}) as Dictionary
			var compact_hint := SemanticActionHintScript.compact_label_from_descriptor(
				confirm_hint,
				SemanticActionHintScript.current_device()
			)
			var full_hint := str(confirm_hint.get("display_label", ""))
			var confirm_text := str(popup.get("confirm_text", "继续"))
			button.text = "%s · %s" % [confirm_text, compact_hint] if not compact_hint.is_empty() else confirm_text
			button.tooltip_text = "确认操作：%s" % full_hint if not full_hint.is_empty() else confirm_text
		else:
			button.text = "点击关闭"
			button.tooltip_text = "关闭当前教程提示"
		if touch:
			button.text = str(popup.get("confirm_text", "继续")) if blocking else "关闭"
			button.tooltip_text = ""
			button.add_theme_font_size_override("font_size", 26)
		if blocking and reset_scroll:
			call_deferred("_grab_confirm_focus_if_valid", _last_popup_id)
	_layout_content()
	# Wrapped Button minima settle after text/width changes. Reflow once after
	# Godot has shaped the new text so the bottom action keeps its safe inset.
	call_deferred("_layout_content")


func _layout_content() -> void:
	if not visible or not is_inside_tree():
		return
	var content := get_node_or_null("Panel/Content") as Control
	var title := get_node_or_null("Panel/Content/Title") as Label
	var message := get_node_or_null("Panel/Content/Message") as RichTextLabel
	var button := get_node_or_null("Panel/Content/ConfirmButton") as Button
	if content != null:
		var gap := 8.0 + 4.0 * ((ui_scale_factor - 1.0) / 0.5)
		var touch_card := SemanticActionHintScript.touch_active() and not bool(popup.get("blocking", false))
		if touch_card:
			gap = 8.0
		# Measure using the new width: Label's old wrapped minimum can otherwise
		# survive a resize until the next frame and overlap the message.
		var title_height := 30.0
		if title != null:
			title.size.x = content.size.x
			var font := title.get_theme_font(&"font")
			var base_size := 24 if bool(popup.get("compact", false)) else 30
			var title_size := mini(38, Art10UISkinKitScript.scaled_font_size(base_size, ui_scale_factor))
			if touch_card:
				title_size = mini(title_size, 28)
			while title_size > 23 and font.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x > content.size.x - 2.0:
				title_size -= 1
			title.add_theme_font_size_override(&"font_size", title_size)
			title_height = maxf(title_height, title.get_minimum_size().y)
		var cancel := get_node_or_null("Panel/Content/CancelButton") as Button
		var has_cancel := cancel != null and str(popup.get("id", "")) == "flag_entry_confirm"
		var stacked_actions := false
		var action_width := content.size.x
		if cancel != null:
			cancel.visible = has_cancel
			cancel.add_theme_font_size_override("font_size", button.get_theme_font_size("font_size"))
			_reserve_button_focus_inset(cancel)
		if has_cancel:
			var half_width := (content.size.x - gap) / 2.0
			stacked_actions = _single_line_button_width(button) > half_width or _single_line_button_width(cancel) > half_width
			if not stacked_actions:
				action_width = half_width
		var button_height := 0.0
		if button != null and button.visible:
			button_height = _wrapped_button_height(button, action_width)
		var cancel_height := _wrapped_button_height(cancel, action_width) if has_cancel else 0.0
		var actions_height := button_height
		if has_cancel:
			actions_height = button_height + gap + cancel_height if stacked_actions else maxf(button_height, cancel_height)
		if message != null:
			# Reserve room for the shaped paragraph before allowing it to scroll.
			message.size.x = content.size.x
			var body_height := float(message.get_content_height()) + 4.0
			var action_space := actions_height + gap if button != null and button.visible else 0.0
			var extra := title_height + gap + body_height + action_space - content.size.y
			if extra > 0.0:
				var panel := content.get_parent() as Panel
				var layout := _tutorial_geometry(_resolved_layout_profile())
				var top_limit := Rect2(layout.left_hud_rect).end.y + 8.0
				var rect := panel.get_rect()
				var up := minf(extra, maxf(0.0, rect.position.y - top_limit))
				var down := minf(extra - up, maxf(0.0, float(layout.bottom_limit) - rect.end.y))
				rect.position.y -= up
				rect.size.y += up + down
				_set_rect(panel, rect)
				content.size.y = panel.size.y - 2.0 * content.position.y
		if title != null:
			_set_rect(title, Rect2(0.0, 0.0, content.size.x, title_height))
		if message != null:
			var message_top := title_height + gap
			var message_bottom := content.size.y - (
				actions_height + gap
				if button != null and button.visible
				else 0.0
			)
			message.custom_minimum_size.y = 0.0
			_set_rect(
				message,
				Rect2(
					0.0,
					message_top,
					content.size.x,
					maxf(1.0, message_bottom - message_top)
				)
			)
		if button != null and button.visible:
			_set_rect(
				button,
				Rect2(
					action_width + gap if has_cancel and not stacked_actions else 0.0,
					content.size.y - button_height,
					action_width,
					button_height
				)
			)
		if has_cancel:
			_set_rect(cancel, Rect2(0.0, content.size.y - actions_height, action_width, cancel_height))


func _wrapped_button_height(button: Button, width: float) -> float:
	button.size.x = width
	return maxf(76.0 if SemanticActionHintScript.touch_active() else 40.0 * minf(ui_scale_factor, 1.25), button.get_minimum_size().y)


func _single_line_button_width(button: Button) -> float:
	return button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x + button.get_theme_stylebox("normal").get_minimum_size().x


func _reserve_button_focus_inset(button: Button) -> void:
	# Leave room for the corner marks without consuming a line of action text.
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := button.get_theme_stylebox(state).duplicate() as StyleBox
		style.content_margin_left = 12.0
		style.content_margin_right = 12.0
		button.add_theme_stylebox_override(state, style)


func _resolved_layout_profile() -> Dictionary:
	var profile := layout_profile.duplicate(true)
	if profile.is_empty():
		var viewport_size := get_viewport_rect().size
		profile = UILayoutProfileScript.profile_for_size(viewport_size)
		profile["actual_viewport_size"] = Vector2i(int(round(viewport_size.x)), int(round(viewport_size.y)))
	profile["ui_scale_factor"] = ui_scale_factor
	if is_inside_tree():
		profile["actual_viewport_size"] = Vector2i(UILayerContractScript.viewport_size_from_profile(profile).max(get_viewport_rect().size))
	return profile


func _tutorial_geometry(profile: Dictionary) -> Dictionary:
	var layout := RunSurfaceModelScript.layout_geometry(profile)
	var panel_rect: Rect2 = layout.description_rect
	var height := panel_rect.size.y + 34.0
	if bool(popup.get("compact", false)):
		height = (226.0 if bool(popup.get("blocking", false)) else 153.0) * ui_scale_factor
	var top_limit := Rect2(layout.protocol_rect).end.y + 8.0
	var weapon_top := Rect2(layout.action_rect).end.y - Rect2(layout.weapon_rect).size.y
	var bottom_limit := minf(weapon_top - 8.0, layout.viewport_size.y - 12.0)
	panel_rect.size.y = minf(height, maxf(80.0, bottom_limit - top_limit))
	panel_rect.position.y = clampf(panel_rect.position.y, top_limit, maxf(top_limit, bottom_limit - panel_rect.size.y))
	if SemanticActionHintScript.touch_active():
		var safe := get_viewport_rect()
		var run := find_parent("RunScene")
		if run != null and "run_surface" in run:
			var surface: Node = run.get("run_surface")
			if surface != null and "touch_safe_area" in surface:
				var area: Rect2 = surface.get("touch_safe_area")
				if area.has_area():
					safe = area
		safe = get_global_transform_with_canvas().affine_inverse() * safe
		var compact := bool(popup.get("compact", false))
		if bool(popup.get("blocking", false)):
			# Leave space for the animated scan diagram above the action.
			var card := Vector2(566, 278) if compact else Vector2(566, 392)
			card = card.min(safe.size - Vector2(20, 20))
			var lift := minf(64.0, (safe.size.y - card.y) / 2.0 - 8.0) if compact else 0.0
			panel_rect = Rect2((safe.get_center() - card * 0.5 + Vector2(0, lift)).round(), card)
			bottom_limit = safe.end.y - 8.0
			layout.protocol_rect = Rect2(safe.position, Vector2.ZERO)
		else:
			# The touch HUD reserves this slot below health, above the stick.
			panel_rect = Rect2(safe.position + Vector2(8, 148), Vector2(272, 178 if compact else 302))
			layout.protocol_rect = Rect2(safe.position + Vector2(8, 8), Vector2(272, 132))
			bottom_limit = panel_rect.end.y + 6.0
	return {
		"panel_rect": panel_rect,
		"bottom_limit": bottom_limit,
		"left_hud_rect": layout.protocol_rect,
		"right_status_rect": layout.scanner_rail_rect,
		"room_stage_rect": layout.room_stage_rect,
		"footer_rect": Rect2(layout.action_rect.position.x, layout.mine_risk_rect.position.y, layout.action_rect.size.x, layout.action_rect.end.y - layout.mine_risk_rect.position.y),
	}


func _reset_message_scroll(expected_popup_id: StringName) -> void:
	if expected_popup_id != _last_popup_id:
		return
	var message := get_node_or_null("Panel/Content/Message") as RichTextLabel
	if message != null:
		message.scroll_to_line(0)


func _grab_confirm_focus_if_valid(expected_popup_id: StringName) -> void:
	if (
		expected_popup_id != _last_popup_id
		or not is_visible_in_tree()
		or not bool(popup.get("blocking", false))
	):
		return
	var button := get_node_or_null("Panel/Content/ConfirmButton") as Button
	if (
		button != null
		and button.visible
		and not button.disabled
		and button.focus_mode != Control.FOCUS_NONE
	):
		button.grab_focus()


func blocks_world_pointer(viewport_position: Vector2) -> bool:
	if not visible:
		return false
	var panel := get_node_or_null("Panel") as Control
	return panel != null and panel.is_visible_in_tree() and panel.get_global_rect().has_point(viewport_position)


func _set_rect(control: Control, rect: Rect2) -> void:
	if control == null:
		return
	control.set_anchors_preset(Control.PRESET_TOP_LEFT)
	control.position = rect.position
	control.size = rect.size


