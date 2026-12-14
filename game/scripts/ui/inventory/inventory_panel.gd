extends PanelContainer
class_name InventoryPanel

const Desk := preload("res://scripts/ui/deploy_prep/dispatch_desk_art.gd")
const RunUIViewModel := preload("res://scripts/ui/shell/run_ui_view_model.gd")
const PresentationMappingScript := preload("res://scripts/presentation/presentation_mapping.gd")
const Art09ManifestAssetMappingScript := preload("res://scripts/presentation/art09_manifest_asset_mapping.gd")
const Art10UISkinKitScript := preload("res://scripts/presentation/art10_ui_skin_kit.gd")
const RunVectorSkin := preload("res://scripts/ui/run_surface/run_vector_skin.gd")
const Art24ItemVisualCatalogScript := preload("res://scripts/presentation/art24/art24_item_visual_catalog.gd")
const ItemRarityDescriptorScript := preload("res://scripts/presentation/item_rarity_descriptor.gd")
const UILayerContractScript := preload("res://scripts/ui/shell/ui_layer_contract.gd")
const Hints := preload("res://scripts/core/input/semantic_action_hint.gd")
const WOOD := preload("res://assets/voxel/station/inscription.png")
const OpeningOffer := preload("res://scripts/core/progression/z2_opening_offer.gd")

signal drop_item_requested(instance_id: String)
signal use_item_requested(instance_id: String)
signal close_requested
signal opening_action_requested(command: StringName, payload: Dictionary)

var title_label: Label
var summary_label: Label
var money_label: Label
var _input_hint: Label
var item_list: VBoxContainer
var item_scroll: ScrollContainer
var item_backdrop: TextureRect
var opaque_content_backing: ColorRect
var detail_column: VBoxContainer
var detail_scroll: ScrollContainer
var tooltip_label: Label
var icon_preview: TextureRect
var item_name: Label
var item_flavor: Label
var item_hint: Label
var _full_health := false
var _selected_item: Button
var _last_items: Array = []
var last_result_label: Label
var close_button: Button
var first_item_button: Button
var item_focus_targets: Dictionary = {}
var item_stack_focus_targets: Dictionary = {}
var item_button_minimum_size := Vector2(124, 54)
var _ui_scale_factor := 1.0
var _last_layout_profile: Dictionary = {}
var opening_controls: VBoxContainer
var opening_item_choice: OptionButton
var _opening_pending := false


var _phone_view := OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch-ui")

func _ready() -> void:
	_ui_scale_factor = Art10UISkinKitScript.runtime_ui_scale_factor()
	build()


func build() -> void:
	name = "InventoryPanel"
	UILayerContractScript.apply_layer(self, &"modal")
	Art10UISkinKitScript.apply_player_ui_theme(self)
	visible = false
	offset_left = 390.0
	offset_top = 98.0
	offset_right = 930.0
	offset_bottom = 610.0
	_apply_art21_panel_frame()
	if get_child_count() > 0:
		return
	opaque_content_backing = ColorRect.new()
	opaque_content_backing.name = "InventoryOpaqueContentBacking"
	opaque_content_backing.color = Color(0.045, 0.050, 0.042, 0.99)
	opaque_content_backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(opaque_content_backing)
	var root := VBoxContainer.new()
	root.name = "InventoryPanelContent"
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var header_panel := PanelContainer.new()
	header_panel.name = "InventoryTitlePlate"
	header_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var wood := Desk.surface(WOOD, 16)
	wood.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	wood.set_content_margin_all(7)
	wood.content_margin_left = 22
	wood.content_margin_right = 22
	header_panel.add_theme_stylebox_override("panel", wood)
	root.add_child(header_panel)
	var header := HBoxContainer.new()
	header.name = "InventoryPanelHeader"
	header.add_theme_constant_override("separation", 14)
	header_panel.add_child(header)
	title_label = Label.new()
	title_label.name = "InventoryPanelTitle"
	title_label.text = "回收背包"
	title_label.add_theme_color_override("font_color", PresentationTheme.color_for_key(&"ui.accent"))
	title_label.add_theme_font_size_override("font_size", 20)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Art10UISkinKitScript.apply_composition_label(title_label, &"title", 20, Color(0.92, 0.82, 0.61))
	title_label.add_theme_constant_override("outline_size", 3)
	title_label.add_theme_color_override("font_outline_color", Color("#28160c"))
	RunVectorSkin.emblem(header, RunVectorSkin.BAG, 42)
	header.add_child(title_label)
	money_label = Label.new()
	money_label.name = "InventoryCurrency"
	Art10UISkinKitScript.apply_label(money_label, 15, Color("#ffe4a0"))
	_set_scaled_font(money_label, 15)
	money_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	money_label.hide()
	header.add_child(money_label)
	close_button = Button.new()
	close_button.name = "InventoryCloseButton"
	close_button.focus_mode = Control.FOCUS_ALL
	close_button.text = "关闭"
	close_button.custom_minimum_size = Vector2(142, 56) if _phone_view else Vector2(112, 34)
	_apply_art21r2_modal_button(close_button, &"art21r2.modal.button.secondary", &"secondary", 15)
	Desk.button_face(close_button, false)
	RunVectorSkin.set_icon(close_button, RunVectorSkin.CLOSE)
	close_button.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_button)

	var summary_panel := PanelContainer.new()
	summary_panel.name = "InventorySummaryPanel"
	_apply_art21r2_modal_panel(summary_panel, &"art21r2.modal.section.panel", 7)
	root.add_child(summary_panel)
	var summary_line := HBoxContainer.new()
	summary_line.add_theme_constant_override("separation", 20)
	summary_panel.add_child(summary_line)
	summary_label = Label.new()
	summary_label.name = "InventorySummary"
	summary_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	summary_label.clip_text = true
	summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_label.custom_minimum_size = Vector2(0, 28)
	summary_label.add_theme_font_size_override("font_size", 15)
	summary_label.add_theme_constant_override("line_spacing", 2)
	summary_line.add_child(summary_label)
	_input_hint = Label.new()
	_input_hint.name = "InventoryNavigationHint"
	Art10UISkinKitScript.apply_label(_input_hint, 14, Color("#d4c7a1"))
	_set_scaled_font(_input_hint, 14)
	_input_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_input_hint.hide()
	summary_line.add_child(_input_hint)

	var item_list_panel := PanelContainer.new()
	item_list_panel.name = "InventoryItemListPanel"
	item_list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_apply_art21r2_modal_panel(item_list_panel, &"art21r2.modal.section.panel", 10)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	root.add_child(body)
	item_list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_list_panel.size_flags_stretch_ratio = 1.40
	body.add_child(item_list_panel)
	item_backdrop = TextureRect.new()
	item_backdrop.name = "InventoryBackpackWatermark"
	item_backdrop.texture = RunVectorSkin.BAG
	item_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	item_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_backdrop.modulate = Color(0.72, 0.96, 0.91, 0.12)
	item_list_panel.add_child(item_backdrop)
	var list_column := VBoxContainer.new()
	list_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item_list_panel.add_child(list_column)
	item_scroll = ScrollContainer.new()
	item_scroll.name = "InventoryItemScroll"
	item_scroll.follow_focus = true
	item_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	item_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	item_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_column.add_child(item_scroll)
	var gutter := MarginContainer.new()
	gutter.add_theme_constant_override("margin_right", 6)
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item_scroll.add_child(gutter)
	item_list = VBoxContainer.new()
	item_list.name = "InventoryItemList"
	item_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_list.add_theme_constant_override("separation", 5)
	gutter.add_child(item_list)
	item_scroll.resized.connect(_reveal_item_focus, CONNECT_DEFERRED)

	var tooltip_panel := PanelContainer.new()
	tooltip_panel.name = "InventoryTooltipPanel"
	var paper := Desk.sheet()
	paper.set_content_margin_all(16)
	tooltip_panel.add_theme_stylebox_override("panel", paper)
	tooltip_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(tooltip_panel)
	detail_column = VBoxContainer.new()
	detail_column.name = "InventoryDetailColumn"
	detail_column.add_theme_constant_override("separation", 5)
	tooltip_panel.add_child(detail_column)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 12)
	detail_column.add_child(heading)
	icon_preview = TextureRect.new()
	icon_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_preview.custom_minimum_size = Vector2(64, 64)
	heading.add_child(icon_preview)
	item_name = Label.new()
	item_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Art10UISkinKitScript.apply_label(item_name, 17, Desk.INK)
	_set_scaled_font(item_name, 17)
	heading.add_child(item_name)
	var rule := ColorRect.new()
	rule.color = Color("#946932a0")
	rule.custom_minimum_size.y = 2
	detail_column.add_child(rule)
	item_hint = Label.new()
	item_hint.name = "InventoryItemHint"
	Art10UISkinKitScript.apply_label(item_hint, 14, Color("#812e18"))
	_set_scaled_font(item_hint, 14)
	item_hint.hide()
	detail_scroll = ScrollContainer.new()
	detail_scroll.name = "InventoryItemDetailScroll"
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.custom_minimum_size.y = 112.0
	detail_column.add_child(detail_scroll)
	var detail_content := VBoxContainer.new()
	detail_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_content.add_theme_constant_override("separation", 5)
	detail_scroll.add_child(detail_content)
	# Wrapped text can resize after ScrollContainer calculated the previous item's range.
	detail_content.resized.connect(detail_scroll.queue_sort, CONNECT_DEFERRED)
	detail_content.add_child(item_hint)
	tooltip_label = Label.new()
	tooltip_label.name = "InventoryItemTooltip"
	tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tooltip_label.clip_text = false
	tooltip_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tooltip_label.custom_minimum_size = Vector2(0, 54)
	tooltip_label.add_theme_font_size_override("font_size", 15)
	tooltip_label.add_theme_constant_override("line_spacing", 2)
	detail_content.add_child(tooltip_label)
	item_flavor = Label.new()
	item_flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item_flavor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Art10UISkinKitScript.apply_label(item_flavor, 14, Desk.OCHRE)
	_set_scaled_font(item_flavor, 14)
	detail_content.add_child(item_flavor)

	last_result_label = Label.new()
	last_result_label.name = "InventoryCommandResult"
	last_result_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	last_result_label.clip_text = false
	last_result_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	last_result_label.custom_minimum_size = Vector2(0, 22)
	last_result_label.add_theme_font_size_override("font_size", 14)
	last_result_label.hide()
	last_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	last_result_label.max_lines_visible = 2
	list_column.add_child(last_result_label)
	_refresh_ui_scale_metrics()


func apply_opening_state(state: Dictionary, items: Array, pending: bool = false) -> void:
	var selected := str(state.get("selected", ""))
	var effect: Dictionary = state.get("effect_state", {})
	var active := selected == "dismantle" or (selected in ["avoidance", "power_life"] and bool(effect.get("active", false)))
	active = active and str(state.get("status", "")) == "selected"
	if not active and not is_instance_valid(opening_controls):
		return
	var focus := get_viewport().gui_get_focus_owner()
	var restore := focus.name if focus != null and is_instance_valid(opening_controls) and opening_controls.is_ancestor_of(focus) else &""
	var selected_id := ""
	if is_instance_valid(opening_item_choice) and opening_item_choice.selected > 0:
		selected_id = str(opening_item_choice.get_item_metadata(opening_item_choice.selected))
	if is_instance_valid(opening_controls):
		opening_controls.get_parent().remove_child(opening_controls)
		opening_controls.queue_free()
	opening_controls = null
	opening_item_choice = null
	call_deferred("_refresh_opening_layout", restore)
	_opening_pending = pending
	if not active:
		return
	opening_controls = VBoxContainer.new()
	opening_controls.name = "OpeningEffectControls"
	opening_controls.add_theme_constant_override("separation", 4)
	detail_column.add_child(opening_controls)
	var title := Label.new()
	title.text = OpeningOffer.LABELS[OpeningOffer.IDS.find(selected)]
	title.add_theme_color_override("font_color", Desk.INK)
	_set_scaled_font(title, 14)
	opening_controls.add_child(title)
	if selected != "dismantle":
		_opening_button(opening_controls, "EndOpeningEffect", "主动解除此效果", &"end_opening_effect", {}, true)
		return
	title.text += " · 已拆解 %d / 3" % int(effect.get("uses", 0))
	opening_item_choice = OptionButton.new()
	opening_item_choice.name = "OpeningDismantleItem"
	if _phone_view: opening_item_choice.custom_minimum_size.y = 48
	opening_item_choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	opening_item_choice.fit_to_longest_item = false
	_set_scaled_font(opening_item_choice, 14)
	opening_item_choice.add_item("选择要拆解的物品")
	opening_controls.add_child(opening_item_choice)
	for item: Dictionary in items:
		if bool(item.get("can_equip", false)) or bool(item.get("can_consume", false)) or bool(item.get("is_unique", false)) or str(item.get("item_type", "")) not in ["collectible", "material"]:
			continue
		if str(item.get("instance_id", "")).is_empty():
			continue
		opening_item_choice.add_item(RunUIViewModel.item_display_name(item))
		var index := opening_item_choice.item_count - 1
		opening_item_choice.set_item_metadata(index, str(item.get("instance_id", "")))
		if str(item.get("instance_id", "")) == selected_id:
			opening_item_choice.select(index)
	if opening_item_choice.item_count == 1:
		opening_item_choice.set_item_text(0, "暂无可拆解的藏品或材料")
	opening_item_choice.disabled = pending or int(effect.get("uses", 0)) >= 3 or opening_item_choice.item_count == 1
	var dismantle_row := HBoxContainer.new()
	opening_controls.add_child(dismantle_row)
	var use_row := HBoxContainer.new()
	opening_controls.add_child(use_row)
	for tool in ["scan", "trap"]:
		var label := "扫描" if tool == "scan" else "破机关"
		var dismantle := _opening_button(dismantle_row, "DismantleOpening_" + tool, "拆为" + label, &"dismantle_opening_item", {"tool": tool}, int(effect.get("uses", 0)) < 3 and opening_item_choice.selected > 0)
		opening_item_choice.item_selected.connect(func(index: int) -> void: dismantle.disabled = _opening_pending or int(effect.get("uses", 0)) >= 3 or index <= 0)
		var count := int(effect.get("tools", {}).get(tool, 0))
		_opening_button(use_row, "UseOpening_" + tool, "使用%s ×%d" % [label, count], &"use_opening_tool", {"tool": tool}, count > 0)
	opening_item_choice.item_selected.connect(func(_index: int) -> void: _sync_focus_cycle())


func _refresh_opening_layout(restore: StringName) -> void:
	_refresh_preview_size()
	_sync_focus_cycle()
	if restore != &"" and is_visible_in_tree():
		var target := find_child(restore, true, false) as Button
		if not _can_restore_focus(target):
			target = opening_item_choice if _can_restore_focus(opening_item_choice) else close_button
		target.grab_focus()


func _sync_focus_cycle() -> void:
	# Tab must stay inside this modal, including an empty bag or disabled tools.
	var controls: Array[Button] = [close_button]
	var first_tool: Button
	for button: Button in find_children("*", "Button", true, false):
		if button != close_button and button.visible and not button.disabled:
			controls.append(button)
			if first_tool == null and is_instance_valid(opening_controls) and opening_controls.is_ancestor_of(button):
				first_tool = button
	for i in controls.size():
		var button := controls[i]
		var previous := controls[i - 1]
		var next := controls[(i + 1) % controls.size()]
		button.focus_previous = button.get_path_to(previous)
		button.focus_next = button.get_path_to(next)
		if item_list.is_ancestor_of(button):
			# Different row widths make geometric navigation jump between items.
			button.focus_neighbor_left = button.focus_previous if previous.get_parent() == button.get_parent() else ^"."
			button.focus_neighbor_right = button.focus_next if next.get_parent() == button.get_parent() else (button.get_path_to(first_tool) if first_tool else ^".")
		elif button != close_button:
			var back := _selected_item if is_instance_valid(_selected_item) else close_button
			var same_left := previous.get_parent() == button.get_parent()
			var same_right := next.get_parent() == button.get_parent()
			button.focus_neighbor_left = button.focus_previous if same_left else button.get_path_to(back)
			button.focus_neighbor_right = button.focus_next if same_right else ^"."
			var above := controls[i - 2] if same_left else previous
			var below := controls[(i + 2) % controls.size()] if same_right else next
			button.focus_neighbor_top = button.get_path_to(close_button if button == first_tool or item_list.is_ancestor_of(above) else above)
			button.focus_neighbor_bottom = button.get_path_to(below) if below != close_button else ^"."
	close_button.focus_neighbor_bottom = close_button.focus_next
	close_button.focus_neighbor_top = ^"."
	close_button.focus_neighbor_left = ^"."
	close_button.focus_neighbor_right = ^"."


func _reveal_item_focus() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and item_list.is_ancestor_of(focus):
		item_scroll.ensure_control_visible(focus)


func _opening_button(parent: Control, node_name: String, text_value: String, command: StringName, payload: Dictionary, enabled: bool) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text_value
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.disabled = _opening_pending or not enabled
	_set_scaled_font(button, 14)
	Desk.button_face(button, false, command == &"use_opening_tool")
	button.add_theme_color_override("font_disabled_color", Color("#99978d"))
	button.custom_minimum_size.y = 50 if _phone_view else 36
	parent.add_child(button)
	button.pressed.connect(func() -> void:
		if button.disabled or _opening_pending:
			return
		var request := payload.duplicate(true)
		if command == &"dismantle_opening_item":
			if opening_item_choice.selected <= 0:
				return
			request["instance_id"] = str(opening_item_choice.get_item_metadata(opening_item_choice.selected))
		_opening_pending = true
		for control: Node in opening_controls.find_children("*", "BaseButton", true, false):
			(control as BaseButton).disabled = true
		opening_action_requested.emit(command, request)
	)
	return button


func set_ui_scale_factor(value: float) -> bool:
	_ui_scale_factor = Art10UISkinKitScript.normalize_runtime_ui_scale_factor(value)
	if not _last_layout_profile.is_empty():
		var profile := _last_layout_profile.duplicate(true)
		profile["ui_scale_factor"] = _ui_scale_factor
		apply_layout_profile(profile)
	else:
		_refresh_ui_scale_metrics()
	return is_equal_approx(_ui_scale_factor, Art10UISkinKitScript.normalize_runtime_ui_scale_factor(value))


func get_ui_scale_factor() -> float:
	return _ui_scale_factor


func apply_snapshot(snapshot: Dictionary) -> void:
	if summary_label == null:
		build()
	var hp := int(snapshot.get("hp", -1))
	var max_hp := int(snapshot.get("max_hp", 0))
	var black_coin := int(snapshot.get("run_black_coin", snapshot.get("black_coin", -1)))
	var gold := int(snapshot.get("gold_coin", snapshot.get("safe_yield", 0)))
	_full_health = max_hp > 0 and hp >= max_hp
	var loads := PackedStringArray()
	for key: String in ["equipment", "backpack"]:
		var used := int(snapshot.get(key + "_used", 0))
		var limit := int(snapshot.get(key + "_capacity", -1))
		var name_text := "共享负重" if key == "equipment" else "战利品"
		var capacity := "%s %d/%d" % [name_text, used, limit] if limit >= 0 else "%s %d" % [name_text, used]
		if limit >= 0 and used >= limit:
			capacity += " 已满" if used == limit else " 超重"
		loads.append(capacity)
	if hp >= 0:
		loads.append("生命 %d/%d" % [hp, max_hp] if max_hp > 0 else "生命 %d" % hp)
	summary_label.text = "　　".join(loads)
	Art10UISkinKitScript.apply_label(summary_label, 15, PresentationTheme.text_color())
	_set_scaled_font(summary_label, 15)
	money_label.visible = black_coin > 0 or gold > 0
	money_label.text = "黑币 %d　金币 %d" % [maxi(0, black_coin), gold]

	var inventory_items := _array_from(snapshot, "inventory_items")
	var equipped_items := _array_from(snapshot, "equipped_items")
	_refresh_input_hint(not inventory_items.is_empty() or not equipped_items.is_empty())
	# Count exact successful uses across stacks, including after reopening the run.
	var uses := {}
	for entry: Dictionary in snapshot.get("settlement_log", []):
		if entry.get("type") == &"consume_item":
			var id := str(entry.get("item_id", ""))
			uses[id] = int(uses.get(id, 0)) + 1
	# Preserve focus, scroll and a pending press when only the HUD changed.
	var items := [inventory_items, equipped_items, hp, max_hp, black_coin, uses, _ui_scale_factor, item_button_minimum_size]
	if visible and items == _last_items:
		return
	_last_items = items
	var focus_owner := get_viewport().gui_get_focus_owner()
	var restore := visible and focus_owner != null and item_list.is_ancestor_of(focus_owner)
	var instance_id := String(focus_owner.get_meta("item_instance_id", "")) if restore else ""
	var stack_key := String(focus_owner.get_meta("item_stack_key", "")) if restore else ""
	var action := StringName(focus_owner.get_meta("item_action", &"info")) if restore else &"info"
	var index := focus_owner.get_parent().get_index() if restore else 0
	_selected_item = null
	for child in item_list.get_children():
		item_list.remove_child(child)
		child.queue_free()
	first_item_button = null
	item_focus_targets.clear()
	item_stack_focus_targets.clear()
	for item: Dictionary in RunUIViewModel.aggregate_item_projection(inventory_items):
		_add_item_row(item, true, _use_block(item, hp, max_hp, black_coin, uses))
	for item: Dictionary in RunUIViewModel.aggregate_item_projection(equipped_items):
		_add_item_row(item, false, "已穿戴，无法在背包中丢弃。")
	item_backdrop.visible = item_list.get_child_count() <= 2
	item_backdrop.modulate.a = 0.12 if first_item_button == null else 0.05
	if first_item_button == null:
		var empty_label := Label.new()
		empty_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_label.text = "背包为空"
		Art10UISkinKitScript.apply_label(empty_label, 18, Desk.LIGHT)
		_set_scaled_font(empty_label, 18)
		item_list.add_child(empty_label)
		item_name.text = "拾取物品"
		item_name.add_theme_color_override("font_color", Desk.INK)
		item_hint.hide()
		icon_preview.texture = RunVectorSkin.BAG
		icon_preview.show()
		Art10UISkinKitScript.apply_label(tooltip_label, 15, Desk.INK)
		_set_scaled_font(tooltip_label, 15)
		item_flavor.hide()
		detail_scroll.scroll_vertical = 0
	_sync_focus_cycle()
	if restore:
		call_deferred("_restore_item_focus", instance_id, stack_key, action, index)


func _refresh_input_hint(has_items: bool) -> void:
	_input_hint.visible = false
	if not has_items:
		var pickup := Hints.current_binding_label(&"open_ground_loot")
		var action := "按 %s 拾取" % pickup if not pickup.is_empty() else "选择「拾取」"
		tooltip_label.text = "关上背包，走近物品后%s。\n\n已穿戴装备与消耗品共用负重。\n战利品单独计重。" % action
		return
	if _phone_view:
		return
	var accept := Hints.current_binding_label(&"ui_accept")
	_input_hint.text = "↑↓ 选物　←→ 操作　%s 确认" % accept
	var width := summary_label.get_theme_font("font").get_string_size(summary_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, summary_label.get_theme_font_size("font_size")).x
	_input_hint.visible = not accept.is_empty() and width + _input_hint.get_minimum_size().x <= size.x - 80


func _use_block(item: Dictionary, hp: int, max_hp: int, black_coin: int, uses: Dictionary) -> String:
	if str(item.get("instance_id", "")).is_empty():
		return "物品信息不完整，暂时无法操作。"
	if not item.get("can_consume", false):
		return ""
	var params: Dictionary = item.get("effect_params", {})
	var limit := int(params.get("max_uses", 0))
	if limit > 0 and int(uses.get(str(item.get("item_id", "")), 0)) >= limit:
		return "本局已达到使用上限。"
	if max_hp > 0 and max_hp <= int(params.get("max_hp_cost", 0)):
		return "生命上限不足，暂时无法使用。"
	match str(item.get("effect_kind", "")):
		"heal":
			if _full_health and params.get("blocked_when_full", false):
				return "生命已满，受伤后可用。"
		"heal_below_half":
			if max_hp > 0 and hp * 2 >= max_hp:
				return "生命低于一半时才能使用。"
		"black_to_safe_gold_percent":
			if black_coin >= 0 and black_coin * int(item.get("effect_amount", 0)) < 100:
				return "黑币不足，无法兑换金币。"
	return ""


func show_command_result(result: Dictionary) -> void:
	if last_result_label == null:
		return
	last_result_label.text = _command_result_text(result)
	last_result_label.visible = last_result_label.text.strip_edges() != ""
	var accepted := bool(result.get("accepted", result.get("ok", false)))
	Art10UISkinKitScript.apply_label(last_result_label, 14, Color("#96e2c2") if accepted else Color("#ffbf80"))
	_set_scaled_font(last_result_label, 14)
	last_result_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if last_result_label.visible:
		Art10UISkinKitScript.play_feedback_pulse(last_result_label, &"ready" if accepted else &"warning")


func show_panel() -> void:
	last_result_label.text = ""
	last_result_label.hide()
	item_scroll.scroll_vertical = 0
	visible = true
	Art10UISkinKitScript.play_panel_open(self)
	call_deferred("_grab_preferred_focus_if_valid")


func hide_panel() -> void:
	visible = false
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and is_ancestor_of(focus):
		get_viewport().gui_release_focus()


func preferred_focus_control() -> Control:
	if first_item_button != null and is_instance_valid(first_item_button) and not first_item_button.is_queued_for_deletion():
		return first_item_button
	return close_button


func apply_layout_profile(profile: Dictionary) -> void:
	if not profile.is_empty() and _last_layout_profile == profile:
		return
	_last_layout_profile = profile.duplicate(true)
	_ui_scale_factor = Art10UISkinKitScript.normalize_runtime_ui_scale_factor(
		float(profile.get("ui_scale_factor", _ui_scale_factor))
	)
	var is_low := bool(profile.get("is_low_resolution", false))
	var is_high := bool(profile.get("is_high_resolution", false))
	var rect := _main_game_modal_rect(profile, 0.0)
	offset_left = rect.position.x
	offset_top = rect.position.y
	offset_right = rect.position.x + rect.size.x
	offset_bottom = rect.position.y + rect.size.y
	item_button_minimum_size = Vector2(142,76) if _phone_view else Vector2(124, 54 if is_low else (68 if is_high else 60))
	item_scroll.custom_minimum_size = Vector2(0, 96)
	detail_scroll.custom_minimum_size = Vector2(0, 56)
	_refresh_preview_size()
	_refresh_ui_scale_metrics()
	if visible:
		_refresh_input_hint(first_item_button != null)


func _refresh_preview_size() -> void:
	var compact := size.y < 520 or is_instance_valid(opening_controls)
	icon_preview.custom_minimum_size = Vector2.ONE * (44 if compact else 68)


func _main_game_modal_rect(profile: Dictionary, y_shift: float = 0.0) -> Rect2:
	var viewport_size := UILayerContractScript.viewport_size_from_profile(profile)
	var room := clampf(viewport_size.y / 720.0, 1.0, 1.25)
	var desired := Vector2(944 * minf(1.2, _ui_scale_factor), 552 * minf(1.14, _ui_scale_factor)) * room
	if _phone_view:
		desired = desired.max(Vector2(1120,624))
	var extent := desired.min(viewport_size - Vector2(36, 36)).round()
	return Rect2(((viewport_size - extent) * 0.5 + Vector2(0, y_shift)).floor(), extent)


func _apply_art21_panel_frame() -> void:
	var style := Desk.surface(WOOD, 14)
	style.set_content_margin_all(14)
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	add_theme_stylebox_override("panel", style)


func _add_item_row(item: Dictionary, carried: bool, block_reason: String) -> void:
	var row := HBoxContainer.new()
	row.name = "InventoryItemRow"
	row.add_theme_constant_override("separation", 7)
	item_list.add_child(row)
	var instance_id := String(item.get("instance_id", ""))
	var stack_key := String(item.stack_key)
	var instance_ids: Array = item.instance_ids
	var item_button := Button.new()
	item_button.name = "InventoryItemButton"
	item_button.toggle_mode = true
	item_button.text = ("" if carried else "已穿戴 · ") + RunUIViewModel.item_display_name(item)
	item_button.accessibility_name = _item_summary_text(item)
	item_button.custom_minimum_size = item_button_minimum_size
	item_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(item_button)
	_apply_art09_item_icon(item_button, item)
	var amount := Label.new()
	amount.name = "InventoryStackWeight"
	amount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	amount.text = "×%d 共重%d" % [item.quantity, item.total_weight] if item.quantity > 1 else "重%d" % item.total_weight
	_set_scaled_font(amount, 14)
	amount.add_theme_color_override("font_color", Desk.LIGHT)
	amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	item_button.add_child(amount)
	amount.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	amount.offset_right = -12
	_apply_art21r2_modal_button(item_button, &"art21r2.modal.item_row.normal", &"secondary", 15)
	amount.minimum_size_changed.connect(func() -> void:
		var extent := ceili(amount.get_minimum_size().x)
		amount.offset_left = -extent - 12
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
			item_button.get_theme_stylebox(state).content_margin_right = extent + 17
	)
	item_button.add_theme_constant_override("h_separation", 7)
	item_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item_button.add_theme_constant_override("icon_max_width", 44 if _phone_view else roundi(32 * minf(_ui_scale_factor, 1.25)))
	item_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_apply_rarity_row_style(item_button, item)
	_register_item_focus_target(item_button, instance_id, instance_ids, stack_key, &"info")
	var show_detail := _show_item_detail.bind(item_button, item, carried, block_reason)
	item_button.pressed.connect(show_detail)
	if first_item_button == null:
		first_item_button = item_button
		show_detail.call()

	var use_button := Button.new()
	use_button.name = "InventoryUseButton"
	use_button.text = "使用"
	use_button.visible = carried and item.get("can_consume", false)
	use_button.disabled = not use_button.visible or not block_reason.is_empty()
	use_button.tooltip_text = block_reason if use_button.disabled else "使用一件。"
	var drop_button := Button.new()
	drop_button.name = "InventoryDropButton"
	drop_button.text = "丢弃"
	drop_button.visible = carried
	drop_button.disabled = not carried or instance_id.is_empty()
	drop_button.tooltip_text = block_reason if drop_button.disabled else "放下一件，留在当前房间，可重新拾取。"
	for button: Button in [use_button, drop_button]:
		var use := button == use_button
		button.custom_minimum_size = Vector2(92, 76) if _phone_view else Vector2(76 if size.x < 1000 else roundf(72 * minf(_ui_scale_factor, 1.25)), item_button_minimum_size.y)
		_apply_art21r2_modal_button(button, &"art21r2.modal.button.primary" if use else &"art21r2.modal.button.danger", &"primary" if use else &"danger", 14)
		if use:
			Desk.button_face(button, false, true)
		else:
			Desk.danger_button(button)
		if button.disabled:
			button.focus_mode = Control.FOCUS_NONE
		_register_item_focus_target(button, instance_id, instance_ids, stack_key, &"use" if use else &"drop")
		row.add_child(button)
		button.pressed.connect(func() -> void:
			if button.disabled or not button.is_visible_in_tree():
				return
			if use:
				use_item_requested.emit(instance_id)
			else:
				drop_item_requested.emit(instance_id)
		)
	for button: Button in [item_button, use_button, drop_button]:
		button.focus_entered.connect(show_detail)
		button.gui_input.connect(_row_input.bind(button, item_button))


func _row_input(event: InputEvent, source: Button, info: Button) -> void:
	if event is InputEventMouseMotion:
		# Hover previews only. Never leave Enter armed on a different item.
		if not source.has_focus() and not info.has_focus() and event.button_mask == 0:
			item_scroll.follow_focus = false
			info.grab_focus()
			item_scroll.follow_focus = true
		return
	if event is InputEventMouseButton:
		# A double click can land on the next item after the first is removed.
		if event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			source.accept_event()
		return
	if event.is_action_pressed(&"ui_page_down", true) or event.is_action_pressed(&"ui_page_up", true):
		var step := maxi(1, int(detail_scroll.size.y) - tooltip_label.get_line_height())
		detail_scroll.scroll_vertical += step if event.is_action_pressed(&"ui_page_down", true) else -step
		source.accept_event()
	elif event.is_action_pressed(&"ui_down", true) or event.is_action_pressed(&"ui_up", true):
		# Automatic spatial focus search skips rows clipped by the scroll viewport.
		var index := source.get_parent().get_index() + (1 if event.is_action_pressed(&"ui_down", true) else -1)
		if index < 0:
			close_button.grab_focus()
		elif index < item_list.get_child_count():
			var row := item_list.get_child(index)
			var target := row.get_node(NodePath(source.name)) as Button
			if target.disabled:
				target = row.get_child(0) as Button
			target.grab_focus()
		source.accept_event()
	elif event.is_action_pressed(&"ui_accept") and not item_scroll.get_global_rect().grow(1).encloses(source.get_global_rect()):
		info.grab_focus()
		item_scroll.ensure_control_visible(info)
		source.accept_event()


func _register_item_focus_target(control: Control, instance_id: String, instance_ids: Array, stack_key: String, item_action: StringName) -> void:
	control.set_meta("item_instance_id", instance_id)
	control.set_meta("item_instance_ids", instance_ids.duplicate())
	control.set_meta("item_stack_key", stack_key)
	control.set_meta("item_action", item_action)
	if instance_id != "":
		item_focus_targets[_item_focus_key(instance_id, item_action)] = control
	if stack_key != "":
		item_stack_focus_targets[_item_focus_key(stack_key, item_action)] = control


func _restore_item_focus(instance_id: String, stack_key: String, item_action: StringName, index: int) -> void:
	if not is_visible_in_tree():
		return
	var target := item_focus_targets.get(_item_focus_key(instance_id, item_action)) as Control
	if not _can_restore_focus(target):
		target = item_stack_focus_targets.get(_item_focus_key(stack_key, item_action)) as Control
	if not _can_restore_focus(target):
		# A depleted stack must not arm another item's use/drop action.
		target = close_button if first_item_button == null else item_list.get_child(mini(index, item_list.get_child_count() - 1)).get_child(0) as Control
	target.grab_focus()


func _item_focus_key(instance_id: String, item_action: StringName) -> String:
	return "%s:%s" % [instance_id, String(item_action)]


func _can_restore_focus(control: Control) -> bool:
	if control == null or not is_instance_valid(control) or control.is_queued_for_deletion():
		return false
	if not control.is_inside_tree() or not control.is_visible_in_tree():
		return false
	if control.focus_mode == Control.FOCUS_NONE:
		return false
	return not (control is BaseButton and (control as BaseButton).disabled)


func _grab_preferred_focus_if_valid() -> void:
	if not visible:
		return
	var target := preferred_focus_control()
	if _can_restore_focus(target):
		target.grab_focus()


func _show_item_detail(button: Button, item: Dictionary, carried: bool, block_reason: String) -> void:
	button.set_pressed_no_signal(true)
	if _selected_item == button:
		return
	if is_instance_valid(_selected_item):
		_selected_item.set_pressed_no_signal(false)
	_selected_item = button
	if is_instance_valid(opening_controls):
		_sync_focus_cycle()
	var view := RunUIViewModel.item_presentation(item)
	var shared := not carried or bool(item.get("can_consume", false)) or str(item.get("item_type", "")) == "consumable"
	var category := str(item.get("category_label", view.type_label)) if carried else "装备"
	var rarity: Dictionary = view.rarity
	var name_color := Desk.INK
	if rarity.normalized_key not in [ItemRarityDescriptorScript.TIER_1, ItemRarityDescriptorScript.UNKNOWN]:
		var rarity_color: Color = rarity.color
		name_color = rarity_color.darkened(0.60)
	item_name.text = "%s · %s" % [category, rarity.label]
	item_name.add_theme_color_override("font_color", name_color)
	icon_preview.texture = button.icon
	icon_preview.visible = icon_preview.texture != null
	item_hint.text = block_reason
	if block_reason.is_empty() and carried and item.get("can_consume", false):
		var costs := PackedStringArray()
		var params: Dictionary = item.get("effect_params", {})
		if int(params.get("max_hp_cost", 0)) > 0:
			costs.append("生命上限 −%d" % int(params.max_hp_cost))
		if int(params.get("pressure_cost", 0)) > 0:
			costs.append("压力 +%d" % int(params.pressure_cost))
		item_hint.text = "　".join(costs)
		if int(params.get("max_uses", 0)) > 0:
			if not costs.is_empty():
				item_hint.text += "\n"
			item_hint.text += "每局限用 %d 次" % int(params.max_uses)
	item_hint.visible = not item_hint.text.is_empty()
	var load_text := "共享负重" if shared else "战利品负重"
	if item.quantity > 1:
		load_text += " · 单件重%d" % item.unit_weight
	var details := PackedStringArray([view.display_name, load_text])
	if not str(view.effect_text).is_empty():
		details.append(view.effect_text)
	if carried and not str(view.slot_text).is_empty():
		details.append(view.slot_text)
	tooltip_label.text = "\n".join(details)
	item_flavor.text = Art10UISkinKitScript.sanitize_player_copy(str(item.get("flavor", "")))
	item_flavor.visible = not item_flavor.text.is_empty() and item_flavor.text != view.effect_text
	Art10UISkinKitScript.apply_label(tooltip_label, 15, Desk.INK)
	_set_scaled_font(tooltip_label, 15)
	detail_scroll.scroll_vertical = 0


func _item_summary_text(item: Dictionary) -> String:
	return String(RunUIViewModel.item_presentation(item).get("summary_text", "暂无物资"))


func _item_detail_text(item: Dictionary) -> String:
	return RunUIViewModel.item_tooltip(item)


func _command_result_text(result: Dictionary) -> String:
	if result.is_empty():
		return ""
	var feedback := RunUIViewModel.command_result_text(result)
	if not bool(result.get("accepted", result.get("ok", false))):
		if _full_health and feedback.contains("生命已满"):
			return "生命已满，治疗物品已保留。"
		return Art10UISkinKitScript.sanitize_player_copy(feedback.replace("操作受阻：", ""))
	var action: Dictionary = result.get("action_result", result)
	if str(action.get("status", "")) == "use_consumable":
		var preview: Dictionary = action.get("effect_result", {}).get("preview", {})
		var before: Dictionary = preview.get("before", {})
		var after: Dictionary = preview.get("after", {})
		var changes := PackedStringArray()
		var names := {"max_hp": "生命上限", "hp": "生命", "shield": "护盾", "pressure": "压力",
			"black_coin": "黑币", "safe_gold": "金币", "salvage_capacity": "抢救容量"}
		for key: String in names:
			if before.has(key) and after.has(key) and before[key] != after[key]:
				changes.append("%s %+d" % [names[key], int(after[key]) - int(before[key])])
		if not changes.is_empty():
			return "已使用%s　%s" % [RunUIViewModel.item_display_name(action.get("item", {})), "　".join(changes)]
	if str(action.get("status", "")) == "dropped":
		var dropped := RunUIViewModel.item_display_name(action.get("item", {}))
		if dropped.length() > 14:
			dropped = dropped.left(13) + "…"
		return "已放下%s，可在原处重新拾取。" % dropped
	return Art10UISkinKitScript.sanitize_player_copy(feedback)


func _apply_rarity_row_style(button: Button, item: Dictionary) -> void:
	var descriptor: Dictionary = ItemRarityDescriptorScript.describe_item(item)
	var rarity_color: Color = descriptor.get("color", Color(0.64, 0.72, 0.68, 1.0))
	button.set_meta("rarity_border_token", StringName(descriptor.get("border_token", &"rarity.unknown")))
	button.set_meta("rarity_display_text", String(descriptor.get("label", "未鉴定")))
	for color_name in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(color_name, rarity_color.lerp(Color.WHITE, 0.35))
	var marker := ColorRect.new()
	marker.name = "InventoryItemRarityMarker"
	marker.color = rarity_color
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.z_index = 2
	marker.anchor_top = 0.0
	marker.anchor_bottom = 1.0
	marker.offset_left = 8.0
	marker.offset_top = 8.0
	marker.offset_right = 12.0
	marker.offset_bottom = -8.0
	marker.set_meta("rarity_border_token", button.get_meta("rarity_border_token"))
	button.add_child(marker)


func _array_from(source: Dictionary, key: String) -> Array:
	var raw: Variant = source.get(key, [])
	if raw is Array:
		return (raw as Array).duplicate(true)
	return []


func _apply_art09_item_icon(button: Button, item: Dictionary) -> void:
	var texture := Art24ItemVisualCatalogScript.texture_for(item)
	if texture == null:
		var asset_ref := PresentationMappingScript.inventory_item_icon_ref(item)
		texture = Art09ManifestAssetMappingScript.resolve_texture(asset_ref)
	if texture == null:
		return
	button.icon = texture
	Art10UISkinKitScript.controlled_button_icon(button, &"slot")


func _apply_art21r2_modal_panel(panel: PanelContainer, visual_key: StringName, padding: int = 10) -> void:
	# The admitted outer modal frame carries the material. Inner sections use
	# one divider, leaving the full content width available to text and actions.
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#162826")
	style.border_color = Color("#5e5b43")
	style.border_width_bottom = 1
	if String(visual_key).contains("title"):
		style.bg_color = Color("#304139")
	style.content_margin_left = padding + 2
	style.content_margin_right = padding + 2
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	panel.add_theme_stylebox_override("panel", style)


func _apply_art21r2_modal_button(button: Button, visual_key: StringName, tone: StringName, font_size_value: int, padding: int = 8) -> void:
	var font_role := &"readable" if visual_key == &"art21r2.modal.item_row.normal" else &"display"
	Art10UISkinKitScript.apply_button(
		button,
		tone,
		_inventory_font(font_size_value),
		&"button",
		font_role
	)
	button.set_meta("ui_scale_base_font_size", font_size_value)
	var size_class := &"compact" if button.custom_minimum_size.x <= 96.0 else &"regular"
	var inset_profile := Art10UISkinKitScript.control_inset_profile(size_class)
	var content_insets: Vector4 = inset_profile.get("content", Vector4(padding, padding, padding, padding))
	if visual_key == &"art21r2.modal.item_row.normal":
		content_insets = Vector4(18, 8, padding, 8)
	var normal := tone if tone in [&"primary", &"danger"] else &"normal"
	if visual_key == &"art21r2.modal.item_row.normal":
		normal = &"slot"
	RunVectorSkin.apply_button(button, content_insets, normal)
	button.set_meta("ui_control_size_class", size_class)
	button.add_theme_color_override("font_color", Color(0.92, 0.95, 0.88, 1.0))
	button.add_theme_color_override("font_disabled_color", Color(0.48, 0.54, 0.51, 1.0))


func _inventory_font(base_size: int) -> int:
	var px := Art10UISkinKitScript.scaled_font_size(base_size, _ui_scale_factor)
	if _phone_view:
		return maxi(px, 24 if base_size >= 17 else (21 if base_size >= 15 else 19))
	return px


func _set_scaled_font(control: Control, base_size: int) -> void:
	control.set_meta("ui_scale_base_font_size", base_size)
	control.add_theme_font_size_override(
		"font_size",
		_inventory_font(base_size)
	)


func _set_scaled_minimum(control: Control, base_size: Vector2) -> void:
	control.set_meta("ui_scale_base_minimum_size", base_size)
	control.custom_minimum_size = Art10UISkinKitScript.scaled_control_minimum(
		base_size,
		minf(_ui_scale_factor, 1.25)
	)


func _refresh_ui_scale_metrics(node: Node = self) -> void:
	if node is Control:
		var control := node as Control
		if control.has_meta("ui_scale_base_font_size"):
			_set_scaled_font(control, int(control.get_meta("ui_scale_base_font_size")))
		if control.has_meta("ui_scale_base_minimum_size"):
			var base_minimum: Vector2 = control.get_meta("ui_scale_base_minimum_size")
			_set_scaled_minimum(control, base_minimum)
	if node == self:
		if title_label != null:
			_set_scaled_font(title_label, 20)
		if close_button != null:
			_set_scaled_font(close_button, 15)
			_set_scaled_minimum(close_button, Vector2(142, 56) if _phone_view else Vector2(112, 34))
		if summary_label != null:
			_set_scaled_font(summary_label, 15)
		if tooltip_label != null:
			_set_scaled_font(tooltip_label, 15)
		if last_result_label != null:
			_set_scaled_font(last_result_label, 14)
	for child in node.get_children():
		_refresh_ui_scale_metrics(child)
