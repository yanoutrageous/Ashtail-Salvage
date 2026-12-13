extends Control
class_name DeployPrepCardView

const Desk := preload("res://scripts/ui/deploy_prep/dispatch_desk_art.gd")
const StationSkin := preload("res://scripts/ui/shell/station_ui_skin.gd")

const Art09ManifestAssetMappingScript := preload("res://scripts/presentation/art09_manifest_asset_mapping.gd")
const Art24ItemVisualCatalogScript := preload("res://scripts/presentation/art24/art24_item_visual_catalog.gd")
const Art10UISkinKitScript := preload("res://scripts/presentation/art10_ui_skin_kit.gd")
const Art22DeployPrepAssetContractScript := preload("res://scripts/presentation/art22_deploy_prep_asset_contract.gd")
const Art25ContentAssetContractScript := preload("res://scripts/presentation/art25_content_asset_contract.gd")
const ItemRarityDescriptorScript := preload("res://scripts/presentation/item_rarity_descriptor.gd")
const DeployPrepLayoutContractScript := preload("res://scripts/ui/deploy_prep/deploy_prep_layout_contract.gd")

signal card_pressed(card_id: StringName)
signal quantity_delta_requested(card_id: StringName, delta: int)

var card_id: StringName = &""
var card_data: Dictionary = {}
var selected := false
var button: Button
var artwork: TextureRect
var title_label: Label
var summary_label: Label
var state_label: Label
var state_panel: Panel
var selection_mark: ColorRect
var quantity_minus_button: Button
var quantity_plus_button: Button
var quantity_value_label: Label
var batch_selection_active := false
var batch_checked := false
var batch_eligible := false
var batch_reason := ""
var ui_scale_factor := 1.0


func setup(card: Dictionary, tab_id: StringName, is_selected: bool) -> void:
	card_data = card.duplicate(true)
	card_id = StringName(card_data.get("id", &""))
	selected = is_selected
	ui_scale_factor = Art10UISkinKitScript.runtime_ui_scale_factor()
	set_meta("runtime_ui_scale_factor", ui_scale_factor)
	custom_minimum_size = Vector2(294, 76)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_nodes(tab_id)
	apply_selected(is_selected)
	_refresh_ui_scale_metrics()


func set_ui_scale_factor(value: float) -> void:
	var next := Art10UISkinKitScript.normalize_runtime_ui_scale_factor(value)
	if is_equal_approx(ui_scale_factor, next):
		return
	ui_scale_factor = next
	set_meta("runtime_ui_scale_factor", ui_scale_factor)
	_refresh_ui_scale_metrics()


func get_ui_scale_factor() -> float:
	return ui_scale_factor


func apply_selected(value: bool) -> void:
	selected = value
	if button == null:
		return
	var state := StringName(card_data.get("state", &"normal"))
	_set_card_face(selected, _card_surface_state(state))
	button.tooltip_text = Art10UISkinKitScript.sanitize_player_copy(String(card_data.get("detail", card_data.get("description", ""))))
	var mark := _display_state(state)
	if card_data.get("detail_kind") in [&"loadout_item", &"loadout_map", &"loadout_objective", &"opening_offer"]:
		mark = ""
	elif mark == "已选" and card_data.get("detail_kind") == &"warehouse_item":
		mark = "已携带"
	elif state == &"claimed":
		mark = "已领取"
	_show_state(mark if mark in ["已选", "已携带", "已领取", "未解锁", "已超限", "金币不足", "已配置", "探索中", "不可用"] else "")
	_refresh_quantity_projection()
	if batch_selection_active:
		_apply_batch_selection_visual()


func apply_batch_selection(active: bool, checked: bool, eligible: bool, reason: String = "") -> void:
	if not active and not batch_selection_active:
		return
	if active == batch_selection_active and checked == batch_checked and eligible == batch_eligible and reason == batch_reason:
		return
	batch_selection_active = active
	batch_checked = checked
	batch_eligible = eligible
	batch_reason = reason
	if not batch_selection_active:
		apply_selected(selected)
		return
	_apply_batch_selection_visual()


func update_quantity_row(row: Dictionary) -> void:
	card_data = row.duplicate(true)
	apply_selected(true)


func apply_quantity_state(
	mode: StringName,
	current: int,
	limit: int,
	enabled: bool,
	category: String = "",
	blockers: Dictionary = {}
) -> void:
	if (
		card_data.get("quantity_mode") == mode and card_data.get("quantity_current") == current
		and card_data.get("quantity_limit") == limit and card_data.get("quantity_enabled") == enabled
		and (category.is_empty() or card_data.get("quantity_category") == category)
		and card_data.get("quantity_blockers", {}) == blockers
	):
		return
	card_data["quantity_mode"] = mode
	card_data["quantity_current"] = maxi(0, current)
	card_data["quantity_limit"] = maxi(0, limit)
	card_data["quantity_enabled"] = enabled
	card_data["quantity_blockers"] = blockers
	if not category.is_empty():
		card_data["quantity_category"] = category
	_refresh_quantity_projection()


func grab_card_focus() -> void:
	if button != null and not button.disabled:
		button.grab_focus()


func focus_button() -> Button:
	return button


func _apply_batch_selection_visual() -> void:
	if button == null:
		return
	_set_card_face(batch_checked, &"normal" if batch_eligible else &"locked")
	button.tooltip_text = "点击取消 1 件" if batch_checked else ("点击勾选 1 件" if batch_eligible else batch_reason)
	_show_state("已勾选" if batch_checked else ("可售" if batch_eligible else "不可售"))


func _set_card_face(marked: bool, state: StringName) -> void:
	selection_mark.visible = marked
	button.add_theme_stylebox_override("normal", _style(&"selected" if marked else state))
	button.add_theme_stylebox_override("hover", _style(&"selected" if marked else &"hover"))
	button.add_theme_stylebox_override("focus", _style(&"focused"))
	button.add_theme_stylebox_override("pressed", _style(&"pressed"))
	button.add_theme_stylebox_override("hover_pressed", _style(&"pressed"))


func _show_state(copy: String) -> void:
	var show_mark := not copy.is_empty()
	state_panel.visible = show_mark
	state_label.visible = show_mark
	state_label.text = copy
	var warning := copy in ["未解锁", "不可售", "已超限", "金币不足", "探索中", "不可用"]
	state_label.add_theme_color_override("font_color", Color("#ffc394") if warning else Color("#9cf0d2"))
	title_label.size.x = 142 if show_mark else 210
	var glyphs := maxi(1, title_label.text.length())
	title_label.set_meta("deploy_card_base_font_size", clampi(floori((title_label.size.x - 4) / glyphs), 14, 18))
	title_label.set_meta("deploy_card_text_bounds", title_label.size)
	_apply_scaled_label_font(title_label)
	_apply_scaled_label_font(state_label)


static func item_artwork(item: Dictionary) -> Texture2D:
	if Art24ItemVisualCatalogScript.has_explicit_mapping(String(item.get("item_id", ""))):
		var appearance := Art24ItemVisualCatalogScript.resolve(item, &"deploy_warehouse")
		if not bool(appearance.get("fallback_used", true)):
			return appearance.get("texture") as Texture2D
	return Art09ManifestAssetMappingScript.resolve_texture(Art09ManifestAssetMappingScript.inventory_item_icon_ref(item))


static func card_artwork(card: Dictionary, tab_id: StringName) -> Texture2D:
	if card.has("item_id"):
		return item_artwork(card)
	var id := StringName(card.get("id", &""))
	match id:
		&"claim_initial_supplies": return preload("res://assets/ui/hall_insignia/DepartureKit.png")
		&"loadout_map":
			if card.get("route_texture") is Texture2D:
				return card.route_texture
		&"loadout_objective":
			if str(card.get("commission_id", "")).is_empty():
				return preload("res://assets/ui/salvage_skin/contract.png")
			id = StringName("m7_commission_%s" % card.commission_id)
		&"opening_offer": return preload("res://assets/ui/salvage_skin/book.png")
		&"opening_mine_pressure": return preload("res://assets/ui/hall_insignia/token.png")
		&"opening_rebate": return preload("res://assets/ui/hall_insignia/gold.png")
		&"opening_avoidance": return preload("res://assets/ui/salvage_skin/map.png")
		&"opening_power_life": return preload("res://assets/ui/salvage_skin/medkit.png")
		&"opening_status_clear": return preload("res://assets/ui/hall_insignia/DepartureKit.png")
		&"opening_sacrifice": return preload("res://assets/ui/salvage_skin/medal.png")
		&"opening_forced_cash": return preload("res://assets/ui/salvage_skin/backpack.png")
		&"opening_dismantle": return preload("res://assets/ui/hall_insignia/Gear.png")
		&"opening_auto_clear": return preload("res://assets/ui/salvage_skin/chest.png")
	var filter_id := StringName(card.get("art_filter_id", card.get("filter_id", &"")))
	var ref := Art25ContentAssetContractScript.deploy_card_ref(id) if Art25ContentAssetContractScript.handles_deploy_card(id) else Art22DeployPrepAssetContractScript.card_art_ref(tab_id, id, filter_id)
	return Art09ManifestAssetMappingScript.resolve_texture(ref)


func _build_nodes(tab_id: StringName) -> void:
	button = Button.new()
	button.name = "CardHitTarget"
	button.text = ""
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = Art10UISkinKitScript.sanitize_player_copy(String(card_data.get("detail", card_data.get("description", ""))))
	button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.pressed.connect(func() -> void: card_pressed.emit(card_id))
	add_child(button)

	var objective := tab_id == &"objective"
	if objective:
		custom_minimum_size.y = 122
	selection_mark = _add_color_rect("CardSelectedTab", Rect2(72, 0, 38, 3), Desk.LIGHT)
	var rarity_edge := _add_color_rect("CardRarityEdge", Rect2(3, 6, 3, custom_minimum_size.y - 12), _rarity_color())
	rarity_edge.set_meta("rarity_border_token", _rarity_descriptor().get("border_token", &"rarity.border.unknown"))
	_add_asset_panel("CardArtworkFrame", Rect2(9, 9, 54, 58), &"slot", &"normal")
	artwork = TextureRect.new()
	artwork.name = "CardArtwork"
	artwork.texture = card_artwork(card_data, tab_id)
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	artwork.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art_rect := Rect2(11, 12, 48, 52)
	_set_rect(artwork, art_rect)
	add_child(artwork)

	var title_color := _rarity_color() if card_data.has("item_id") else Color(0.96, 0.86, 0.63)
	title_label = _add_label("CardTitle", Rect2(72, 4, 210, 32), _display_title(), 18, title_color, HORIZONTAL_ALIGNMENT_LEFT)
	state_panel = _add_asset_panel("CardStatePanel", Rect2(218, 7, 66, 26), &"slot", &"normal")
	state_label = _add_label("CardState", Rect2(220, 7, 62, 26), "", 13, StationSkin.INK, HORIZONTAL_ALIGNMENT_CENTER)
	if bool(card_data.get("quantity_capable", false)):
		summary_label = _add_label("CardSummary", Rect2(72, 38, 104, 32), "", 14, Color("#c0d3c8"), HORIZONTAL_ALIGNMENT_LEFT)
		_add_quantity_stepper_panel(Rect2(178, 37, 107, 34))
		quantity_minus_button = _add_quantity_button("CardQuantityMinus", Rect2(179, 38, 30, 32), "−", -1)
		quantity_value_label = _add_label("CardQuantityValue", Rect2(209, 38, 45, 32), "", 16, Desk.LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
		quantity_plus_button = _add_quantity_button("CardQuantityPlus", Rect2(254, 38, 30, 32), "+", 1)
	elif card_id == &"loadout_capacity" and card_data.has("limit"):
		summary_label = _add_label("CardSummary", Rect2(72, 38, 112, 32), _summary_text(), 14, Color("#c0d3c8"), HORIZONTAL_ALIGNMENT_LEFT)
		var meter := _add_color_rect("LoadMeter", Rect2(190, 51, 92, 6), Color("#30433f"))
		var fill := ColorRect.new()
		fill.name = "Fill"
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		meter.add_child(fill)
		fill.anchor_bottom = 1.0
		fill.anchor_right = clampf(float(card_data.used) / maxf(1.0, card_data.limit), 0.0, 1.0)
		fill.color = Color("#ff855e") if fill.anchor_right >= 1.0 else (Color("#efbf6a") if fill.anchor_right >= 0.8 else Color("#61beaf"))
	elif objective:
		var goal := _add_label("CardGoal", Rect2(72, 36, 210, 50), str(card_data.get("condition", "")), 14, StationSkin.INK, HORIZONTAL_ALIGNMENT_LEFT)
		goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		goal.max_lines_visible = 2
		_add_color_rect("CardRewardRule", Rect2(72, 88, 208, 1), StationSkin.EDGE)
		summary_label = _add_label("CardSummary", Rect2(72, 90, 210, 28), _summary_text(), 14, StationSkin.BRASS, HORIZONTAL_ALIGNMENT_LEFT)
	else:
		summary_label = _add_label("CardSummary", Rect2(72, 38, 210, 32), _summary_text(), 14, Color("#c0d3c8"), HORIZONTAL_ALIGNMENT_LEFT)


func _refresh_quantity_projection() -> void:
	if not bool(card_data.get("quantity_capable", false)) or quantity_value_label == null:
		return
	var mode := StringName(card_data.get("quantity_mode", &"none"))
	var current := maxi(0, int(card_data.get("quantity_current", 0)))
	var limit := maxi(0, int(card_data.get("quantity_limit", 0)))
	var enabled := bool(card_data.get("quantity_enabled", true))
	var category := str(card_data.get("quantity_category", card_data.get("category", "物品")))
	if summary_label != null:
		summary_label.text = str(card_data.get("summary", "")) if mode == &"purchase" else Art10UISkinKitScript.short_summary(category, 6)
		if mode == &"purchase":
			summary_label.add_theme_color_override("font_color", Color(0.93, 0.77, 0.50))
	if mode == &"sale" and not batch_eligible:
		mode = &"none"
	var interactive := mode in [&"carry", &"purchase", &"sale"]
	quantity_minus_button.visible = interactive
	quantity_plus_button.visible = interactive
	var blockers: Dictionary = card_data.get("quantity_blockers", {}) if mode == &"carry" else {}
	quantity_minus_button.disabled = not enabled or current <= (1 if mode == &"purchase" else 0) or blockers.has("minus")
	quantity_plus_button.disabled = not enabled or current >= limit or blockers.has("plus")
	var verb := "购买" if mode == &"purchase" else ("待售" if mode == &"sale" else "携带")
	quantity_minus_button.tooltip_text = blockers.get("minus", "减少%s数量" % verb)
	quantity_plus_button.tooltip_text = blockers.get("plus", "增加%s数量" % verb)
	quantity_value_label.position.x = 209 if interactive else 179
	quantity_value_label.size.x = 45 if interactive else 105
	quantity_value_label.set_meta("deploy_card_text_bounds", quantity_value_label.size)
	match mode:
		&"carry":
			# Keep short fractions readable. Longer stacks need the owned
			# count outside the narrow stepper to keep both numbers visible.
			if limit < 100:
				summary_label.text = "携带 / 持有"
				quantity_value_label.text = "%d/%d" % [current, limit]
				quantity_value_label.tooltip_text = "已携带 / 持有"
			else:
				summary_label.text = "持有%d 携带" % limit
				quantity_value_label.text = str(current)
				quantity_value_label.tooltip_text = "本次携带 %d 件，共持有 %d 件" % [current, limit]
		&"purchase":
			quantity_value_label.text = str(current)
			quantity_value_label.tooltip_text = "本次购买数量"
		&"sale":
			summary_label.text = "可售 %d 件" % limit
			quantity_value_label.text = str(current)
			quantity_value_label.tooltip_text = "待售 %d 件，共可售 %d 件" % [current, limit]
		_:
			quantity_value_label.text = "%d 件" % limit
			quantity_value_label.tooltip_text = "当前持有数量"
	_apply_scaled_label_font(summary_label)
	_apply_scaled_label_font(quantity_value_label)


func _display_title() -> String:
	match card_id:
		&"m3r_loadout_equipment": return "已选装备"
		&"m3r_loadout_consumables": return "携带消耗品"
		&"m3r_loadout_capacity": return "共享负重与战利品容量"
		&"m3r_profile_permission_protocol": return "档案 / 许可 / 协议"
		&"m3r_start_intent": return "开始常规探索"
		&"m3r_warehouse_status": return "仓库状态"
	return Art10UISkinKitScript.short_summary(String(card_data.get("title", "未命名项目")), 14)


func _summary_text() -> String:
	match card_id:
		&"m3r_loadout_equipment": return "已从真实仓库配置本次探索装备。"
		&"m3r_loadout_consumables": return "携带补给与穿戴装备共用负重，未使用物按结果结算。"
		&"m3r_loadout_capacity": return "显示共享负重、独立战利品背包与失败回收容量。"
		&"m3r_profile_permission_protocol": return "展示当前档案、许可等级与协议难度接口。"
		&"m3r_start_intent": return "使用当前地图、目标与携带配置进入现有路线。"
		&"m3r_warehouse_status": return "汇总真实仓库的装备、消耗品、藏品与特殊物。"
	if card_data.get("detail_kind") == &"loadout_item":
		return "%s · 重量 %d" % [str(card_data.get("category", "物品")), int(card_data.get("weight", 0))]
	var text := Art10UISkinKitScript.sanitize_player_copy(String(card_data.get("secondary", card_data.get("summary", ""))))
	if text.is_empty():
		text = Art10UISkinKitScript.sanitize_player_copy(String(card_data.get("detail", "")))
	return Art10UISkinKitScript.short_summary(text, 18)


func _display_state(state: StringName) -> String:
	var value := String(state).to_lower()
	if state == &"active_run":
		return "探索中"
	if state == &"unavailable":
		return "不可用"
	if value.find("unaffordable") >= 0:
		return "金币不足"
	if value.find("over_limit") >= 0 or value.find("overweight") >= 0:
		return "已超限"
	if value.find("lock") >= 0:
		return "未解锁"
	if value.find("selected") >= 0:
		return "已选"
	if value.find("configured") >= 0:
		return "已配置"
	if value.find("owned") >= 0:
		return "已拥有"
	if value.find("valid") >= 0 or value.find("ready") >= 0 or value.find("real") >= 0:
		return "可用"
	return "查看"


func _rarity_color() -> Color:
	if not card_data.has("rarity"):
		return Color(0.58, 0.62, 0.58, 0.86)
	return Color(_rarity_descriptor().get("color", Color(0.58, 0.62, 0.58, 0.86)))


func _rarity_descriptor() -> Dictionary:
	return ItemRarityDescriptorScript.describe(card_data.get("rarity", &"unknown"))


func _card_surface_state(state: StringName) -> StringName:
	var value := String(state).to_lower()
	if value.find("lock") >= 0:
		return &"locked"
	if value.find("risk") >= 0 or value.find("warning") >= 0 or value.find("over") >= 0 or value.find("unaffordable") >= 0 or value.find("insufficient") >= 0:
		return &"warning"
	return &"normal"


func _style(state: StringName) -> StyleBox:
	var box := StationSkin.panel(StationSkin.DEEP, StationSkin.EDGE)
	match state:
		&"selected", &"pressed":
			box.bg_color = Color("#23403d") if state == &"selected" else Color("#3a473a")
			box.border_color = StationSkin.BRASS
			box.set_border_width_all(2)
		&"hover":
			box.bg_color = Color("#1c3038")
			box.border_color = Color("#8bbab8")
		&"focused":
			box.draw_center = false
			box.set_expand_margin_all(-2)
			box.border_color = Color("#8ee4d2")
		&"locked":
			box.bg_color = Color("#121b23")
			box.border_color = Color("#484440")
		&"warning":
			box.border_color = Color("#986447")
	return box


func _add_label(node_name: String, rect: Rect2, text: String, font_size: int, color: Color, alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var composition_role := &"body"
	if node_name == "CardTitle":
		composition_role = &"title"
	elif node_name != "CardSummary":
		composition_role = &"status"
	Art10UISkinKitScript.apply_composition_label(label, composition_role, font_size, color)
	StationSkin.apply_label(label, color)
	label.clip_text = true
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_constant_override("line_spacing", 0)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.set_meta("deploy_card_base_font_size", font_size)
	label.set_meta("deploy_card_composition_role", composition_role)
	label.set_meta("deploy_card_max_font_size", maxi(font_size, int(floor(rect.size.y - 2.0))))
	label.set_meta("deploy_card_text_bounds", rect.size)
	_apply_scaled_label_font(label)
	_set_rect(label, rect)
	add_child(label)
	return label


func _refresh_ui_scale_metrics() -> void:
	for child in get_children():
		if child is Label and child.has_meta("deploy_card_base_font_size"):
			_apply_scaled_label_font(child as Label)


func _apply_scaled_label_font(label: Label) -> void:
	if label == null or not label.has_meta("deploy_card_base_font_size"):
		return
	var base_font_size := int(label.get_meta("deploy_card_base_font_size", 0))
	var fit := DeployPrepLayoutContractScript.fit_text(
		label.text,
		label.get_theme_font("font"),
		label.get_meta("deploy_card_text_bounds", label.size),
		base_font_size,
		ui_scale_factor,
		label.name == &"CardGoal",
		label.horizontal_alignment,
		Vector2(2, 1),
		int(label.get_meta("deploy_card_max_font_size", base_font_size))
	)
	label.add_theme_font_size_override("font_size", int(fit.get("font_size", base_font_size)))
	label.set_meta("deploy_text_fit", fit)
	label.set_meta("runtime_ui_scale_factor", ui_scale_factor)


func _add_quantity_button(
	node_name: String,
	rect: Rect2,
	text: String,
	delta: int
) -> Button:
	var control := Button.new()
	control.name = node_name
	control.text = text
	control.focus_mode = Control.FOCUS_ALL
	control.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Art10UISkinKitScript.apply_button(control, &"secondary", 18)
	control.add_theme_color_override("font_color", StationSkin.BRASS)
	control.add_theme_color_override("font_disabled_color", Color("#788d8d"))
	control.add_theme_color_override("font_hover_color", Desk.LIGHT)
	control.add_theme_stylebox_override("normal", _quantity_button_style(&"normal"))
	control.add_theme_stylebox_override("hover", _quantity_button_style(&"focused"))
	control.add_theme_stylebox_override("focus", _quantity_button_style(&"focused"))
	control.add_theme_stylebox_override("pressed", _quantity_button_style(&"pressed"))
	control.add_theme_stylebox_override("hover_pressed", _quantity_button_style(&"pressed"))
	control.add_theme_stylebox_override("disabled", _quantity_button_style(&"disabled"))
	control.add_theme_constant_override("outline_size", 0)
	control.set_meta("ui_control_size_class", &"compact")
	_set_rect(control, rect)
	control.pressed.connect(func() -> void:
		quantity_delta_requested.emit(card_id, delta)
	)
	add_child(control)
	return control


func _add_quantity_stepper_panel(rect: Rect2) -> Panel:
	var panel := Panel.new()
	panel.name = "CardQuantityStepperPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.012, 0.050, 0.052, 0.92)
	style.border_color = Color(0.43, 0.60, 0.52, 0.78)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	panel.add_theme_stylebox_override("panel", style)
	_set_rect(panel, rect)
	add_child(panel)
	return panel


func _quantity_button_style(state: StringName) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#314244")
	style.border_color = Color(0.42, 0.90, 0.84, 0.0)
	match state:
		&"focused":
			style.bg_color = Color(0.06, 0.24, 0.22, 0.88)
			style.border_color.a = 0.92
		&"pressed":
			style.bg_color = Color(0.12, 0.34, 0.30, 0.96)
			style.border_color.a = 0.92
		&"disabled":
			style.bg_color = Color(0.02, 0.04, 0.04, 0.46)
			style.border_color = Color(0.26, 0.31, 0.29, 0.36)
	style.set_border_width_all(1 if state in [&"focused", &"pressed"] else 0)
	style.set_corner_radius_all(2)
	style.content_margin_left = 1
	style.content_margin_top = 1
	style.content_margin_right = 1
	style.content_margin_bottom = 1
	return style


func _add_asset_panel(node_name: String, rect: Rect2, control_id: StringName, state: StringName) -> Panel:
	var panel := Panel.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", StationSkin.panel())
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


func _set_rect(control: Control, rect: Rect2) -> void:
	control.position = rect.position.round()
	control.size = rect.size.round()
