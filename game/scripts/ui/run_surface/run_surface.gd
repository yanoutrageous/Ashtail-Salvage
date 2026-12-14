extends Control
class_name RunSurface

const ScanCell := preload("res://scripts/ui/map_shared/map_cell_layer_layout.gd")
const Desk := preload("res://scripts/ui/deploy_prep/dispatch_desk_art.gd")
const RunVectorSkin := preload("res://scripts/ui/run_surface/run_vector_skin.gd")
const WeaponPanelScript := preload("res://scripts/ui/run_surface/run_weapon_panel.gd")
const PlayerHealthHudScript := preload("res://scripts/ui/run_surface/player_health_hud.gd")

const HUDScene := preload("res://scenes/ui/hud/hud.tscn")
const MiniMapScene := preload("res://scenes/ui/minimap/minimap_panel.tscn")
const PresentationTheme := preload("res://scripts/presentation/presentation_theme.gd")
const PresentationMapping := preload("res://scripts/presentation/presentation_mapping.gd")
const RunUIViewModel := preload("res://scripts/ui/shell/run_ui_view_model.gd")
const UILayerContractScript := preload("res://scripts/ui/shell/ui_layer_contract.gd")
const Art09ManifestAssetMappingScript := preload("res://scripts/presentation/art09_manifest_asset_mapping.gd")
const Art10UISkinKitScript := preload("res://scripts/presentation/art10_ui_skin_kit.gd")
const Art21UIPlacementContractScript := preload("res://scripts/presentation/art21_ui_placement_contract.gd")
const Art24ItemVisualCatalog := preload("res://scripts/presentation/art24/art24_item_visual_catalog.gd")
const ItemRarityDescriptor := preload("res://scripts/presentation/item_rarity_descriptor.gd")
const RunSurfaceModelScript := preload("res://scripts/ui/run_surface/run_surface_model.gd")
const SemanticActionHintScript := preload("res://scripts/core/input/semantic_action_hint.gd")
const PROTOCOL_LEVEL_ASSET_PREFIX := "ui.art24.ui.protocol.level_"
const PROTOCOL_LEVEL_FALLBACK_ASSET := &"ui.art24.ui.protocol.level_5"
const PROTOCOL_PRESSURE_MAX := 100.0
const COMMAND_FEEDBACK_TOAST_SECONDS := 2.2
const REDUNDANT_ENCOUNTER_OPTION_IDS := [&"search", &"open_chest", &"attack_basic"]
const EVENT_MODAL_ENCOUNTER_TYPES := [&"trader", &"dice", &"altar", &"trap"]
const FOCUSED_MODAL_IDS := [
	&"event",
	&"loot_result",
	&"extract_confirm",
	&"combat_flee_confirm",
	&"pause",
	&"settings",
	&"abandon_confirm",
	&"inventory",
	&"map",
	&"result",
]
const PROTOCOL_LEVEL_COLORS := {
	1: Color(0.94, 0.22, 0.18, 0.96),
	2: Color(0.96, 0.44, 0.18, 0.96),
	3: Color(0.96, 0.68, 0.20, 0.96),
	4: Color(0.48, 0.78, 0.54, 0.96),
	5: Color(0.28, 0.82, 0.58, 0.96),
}

signal field_weapon_requested(weapon: StringName)
signal field_reload_requested
signal interact_requested
signal inventory_requested
signal ground_loot_requested
signal map_requested(source: StringName)
signal combat_requested
signal extract_requested
signal pause_requested
signal encounter_option_selected(option_id: StringName, command_payload: Dictionary)

var hud: Hud
var minimap_panel: MiniMapPanel
var overlay_slot: Control
var modal_slot: Control
var feedback_slot: Control
var run_game_stage_root: Control
var run_room_viewport_root: Control
var run_left_info_rail_root: Control
var run_top_right_status_root: Control
var run_floating_info_root: Control
var run_interaction_prompt_root: Control
var run_action_overlay_root: Control
var run_overlay_root: Control
var run_modal_root: Control

var left_backdrop: PanelContainer
var center_backdrop: PanelContainer
var encounter_backdrop: PanelContainer
var right_backdrop: PanelContainer
var bottom_backdrop: PanelContainer
var resource_backdrop: PanelContainer
var room_background_layer: TextureRect
var scanner_text_mask: PanelContainer
var room_text_mask: PanelContainer
var threat_mask: PanelContainer
var event_mask: PanelContainer
var reward_mask: PanelContainer
var player_tag_mask: ColorRect
var room_hint_softener: ColorRect
var scanner_glow_layer: ColorRect
var room_glow_layer: ColorRect
var protocol_glow_layer: ColorRect
var protocol_level_plate: TextureRect
var player_health_hud: PlayerHealthHudScript
var gray_aside := preload("res://scripts/ui/run_surface/gray_aside.gd").new()
var weapon_panel: WeaponPanelScript
var protocol_pressure_track: ColorRect
var protocol_pressure_fill: ColorRect
var bottom_key_glow_layer: ColorRect
var right_game_fill_layer: ColorRect
var left_rail_art: NinePatchRect
var status_card_art: NinePatchRect
var bottom_overlay_art: NinePatchRect
var mine_risk_tag_art: NinePatchRect
var mine_risk_icon: TextureRect
var pressure_icon: TextureRect
var player_sprite_layer: TextureRect
var scanner_title_label: Label
var scanner_summary_label: Label
var scanner_legend_label: Label
var currency_text := ""
var scanner_detail_label: Label
var backpack_scroll: ScrollContainer
var backpack_strip: GridContainer
var backpack_empty_watermark: TextureRect
var backpack_detail_label: Label
var backpack_capacity_label: Label
var backpack_supplies_header: Label
var backpack_tools_header: Label
var docket_panel: PanelContainer
const DocketMotion := preload("res://scripts/presentation/art24/art24_motion_settings.gd")
var _last_order_key: Array = []
var _last_order_count := 0
var _docket_flash: Tween
var docket_progress: Label
var room_action: Label
var room_title_label: Label
var room_body_label: Label
var room_description_scroll: ScrollContainer
var command_feedback_scroll: ScrollContainer
var objective_label: Label
var player_tag_label: Label
var encounter_title_label: Label
var encounter_body_label: Label
var encounter_result_label: Label
var first_recovery_drill := false
var resource_label: Label
var mine_risk_label: Label
var first_recovery_scan_guide: Node2D
var right_title_label: Label
var right_body_label: Label
var event_label: Label
var reward_label: Label
var command_feedback_art: TextureRect
var command_feedback_label: Label
var layout_label: Label
var action_hint_label: Label
var encounter_options_box: GridContainer
var action_bar: HBoxContainer
var action_buttons: Dictionary = {}
var active_modal_visibility_policy: StringName = &""
var encounter_option_buttons: Array[Button] = []
var action_guidance_data: Dictionary = {}
var _guidance_by_action: Dictionary = {}
var default_action_guidance := ""
var active_guidance_action: StringName = &""
var encounter_option_base_rect := Rect2()
var last_backpack_signature := "__uninitialized__"
var current_backpack_item_count := 0
var current_map_dimensions := Vector2i.ZERO
var current_protocol_level := 5
var current_protocol_pressure := 0.0
var entry_difficulty: StringName = &"standard"
var command_feedback_time_remaining := 0.0
var waiting_for_pickup_range := false
var bag_shortcut: Button
var built := false
var _touch_hud := OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch-ui")
var touch_safe_area := Rect2(0, 0, 1280, 720)
var _touch_weapon_card: PanelContainer
var _touch_weapon_icon: TextureRect
var _touch_weapon_name: Label
var _touch_weapon_info: Label
var current_layout_profile: Dictionary = {}
var ui_scale_factor := 1.0
var current_has_tutorial_popup := false
var _content_layout_pending := false

const LAYER_ROOM_BACKGROUND := 0
const LAYER_SCENE_TINT := 10
const LAYER_STRUCTURAL_PANEL := 30
const LAYER_PANEL_TEXTURE := 36
const LAYER_CONTENT_MASK := 44
const LAYER_CONTENT := 60
const LAYER_INTERACTION := 78
const LAYER_BOTTOM_BAR := 90
const LAYER_OVERLAY := 120
const LAYER_MODAL := 150


func build() -> void:
	if built:
		return
	built = true
	name = "RunSurface"
	ui_scale_factor = Art10UISkinKitScript.runtime_ui_scale_factor()
	Art10UISkinKitScript.apply_player_ui_theme(self)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_as_relative = false
	z_index = 180

	left_backdrop = _add_panel("RunScannerRail", PresentationTheme.panel_color(), PresentationTheme.color_for_key(&"ui.accent"))
	left_backdrop.add_theme_stylebox_override("panel", _panel_style(Color(0.006, 0.014, 0.016, 0.72), PresentationTheme.color_for_key(&"ui.accent"), 2))
	Art10UISkinKitScript.apply_panel(left_backdrop, &"deep")
	left_rail_art = _add_vector_frame("Art21RunLeftInfoRail", RunVectorSkin.RAIL)
	left_rail_art.add_to_group(&"run_popup_exclusion")
	left_rail_art.draw_center = true
	center_backdrop = _add_panel("RunRoomSignalPanel", Color(0.006, 0.012, 0.014, 0.10), PresentationTheme.color_for_key(&"mini.normal"))
	center_backdrop.add_theme_stylebox_override("panel", _panel_style(Color(0.006, 0.012, 0.014, 0.10), PresentationTheme.color_for_key(&"mini.normal"), 1))
	room_background_layer = _add_texture_rect_from_ref("RunRoomBackgroundFill", _room_background_ref(&"Normal"), 1.0)
	room_background_layer.visible = false
	encounter_backdrop = _add_panel("RunEncounterSlot", Color(0.018, 0.034, 0.038, 0.88), PresentationTheme.color_for_key(&"ui.warning"))
	encounter_backdrop.add_theme_stylebox_override("panel", _panel_style(Color(0.006, 0.012, 0.014, 0.72), PresentationTheme.color_for_key(&"ui.accent"), 1))
	right_backdrop = _add_panel("RunProtocolRail", Color(0.035, 0.04, 0.042, 0.90), PresentationTheme.color_for_key(&"ui.warning"))
	right_backdrop.add_theme_stylebox_override("panel", _panel_style(Color(0.006, 0.014, 0.016, 0.68), PresentationTheme.color_for_key(&"ui.warning"), 2))
	Art10UISkinKitScript.apply_panel(right_backdrop, &"summary")
	status_card_art = _add_vector_frame("Art21RunStatusCard", RunVectorSkin.PANEL)
	protocol_level_plate = _add_texture_rect_from_ref("RunProtocolLevelPlate", _protocol_level_ref(5), 0.48)
	protocol_level_plate.stretch_mode = TextureRect.STRETCH_SCALE
	protocol_level_plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pressure_icon = _add_vector_icon("RunProtocolPressureIcon", RunVectorSkin.PRESSURE)
	protocol_pressure_track = _add_color_layer("RunProtocolPressureTrack", Color(0.01, 0.02, 0.022, 0.92))
	protocol_pressure_fill = _add_color_layer("RunProtocolPressureFill", _protocol_level_color(5))
	bottom_backdrop = _add_panel("RunActionBarSurface", PresentationTheme.panel_color(), PresentationTheme.color_for_key(&"ui.accent"))
	bottom_backdrop.add_theme_stylebox_override("panel", _panel_style(Color(0.006, 0.014, 0.016, 0.70), PresentationTheme.color_for_key(&"ui.accent"), 2))
	Art10UISkinKitScript.apply_panel(bottom_backdrop, &"summary")
	bottom_overlay_art = _add_vector_frame("Art21RunBottomOverlay", RunVectorSkin.RAIL)
	mine_risk_tag_art = _add_vector_frame("RunMineRiskTagArt", RunVectorSkin.ALERT_FRAME)
	mine_risk_tag_art.visible = false
	mine_risk_icon = _add_vector_icon("RunMineRiskIcon", RunVectorSkin.ALERT)
	mine_risk_icon.visible = false
	resource_backdrop = _add_panel("RunResourcePocket", Color(0.035, 0.055, 0.055, 0.92), PresentationTheme.color_for_key(&"mini.chest"))
	resource_backdrop.add_theme_stylebox_override("panel", _interior_band_style(Color(0.006, 0.014, 0.016, 0.44)))
	scanner_text_mask = _add_panel("RunScannerTextMask", Color(0.012, 0.026, 0.030, 0.72), PresentationTheme.color_for_key(&"ui.accent"))
	scanner_text_mask.add_theme_stylebox_override("panel", _interior_band_style(Color(0.006, 0.014, 0.016, 0.34)))
	room_text_mask = _add_panel("RunRoomTextMask", Color(0.012, 0.026, 0.030, 0.82), PresentationTheme.color_for_key(&"mini.normal"))
	threat_mask = _add_panel("RunThreatMask", Color(0.040, 0.046, 0.042, 0.74), PresentationTheme.color_for_key(&"ui.warning"))
	event_mask = _add_panel("RunEventMask", Color(0.026, 0.042, 0.046, 0.68), PresentationTheme.color_for_key(&"ui.accent"))
	reward_mask = _add_panel("RunRewardMask", Color(0.036, 0.052, 0.046, 0.90), PresentationTheme.color_for_key(&"mini.chest"))
	player_tag_mask = _add_color_layer("RunPlayerTagMask", Color(0.004, 0.010, 0.012, 0.96))
	room_hint_softener = _add_color_layer("RunRoomHintSoftener", Color(0.0, 0.0, 0.0, 0.34))
	scanner_glow_layer = _add_color_layer("RunScannerGlow", Color(0.58, 0.93, 0.76, 0.08))
	room_glow_layer = _add_color_layer("RunRoomFocusGlow", Color(0.58, 0.93, 0.76, 0.025))
	protocol_glow_layer = _add_color_layer("RunProtocolWarningGlow", Color.WHITE)
	var gauge := ShaderMaterial.new()
	gauge.shader = preload("res://scripts/ui/run_surface/pressure_band.gdshader")
	protocol_glow_layer.material = gauge
	bottom_key_glow_layer = _add_color_layer("RunBottomKeyGlow", Color(0.58, 0.93, 0.76, 0.06))
	right_game_fill_layer = _add_color_layer("RunRightGameAreaFill", Color(0.012, 0.020, 0.022, 0.08))
	player_sprite_layer = _add_texture_rect_from_ref("RunPlayerSprite", Art09ManifestAssetMappingScript.player_sprite_ref(&"idle"), 1.0)
	if player_sprite_layer != null:
		player_sprite_layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		player_sprite_layer.visible = false

	scanner_title_label = _add_label("RunScannerTitle", "小地图", 18, PresentationTheme.color_for_key(&"ui.accent"))
	scanner_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scanner_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scanner_title_label.add_theme_color_override("font_outline_color", Color(0.005, 0.01, 0.012, 0.98))
	scanner_title_label.add_theme_constant_override("outline_size", 2)
	scanner_summary_label = _add_label("RunScannerSummary", "", 13, PresentationTheme.text_color())
	scanner_legend_label = _add_label("RunScannerLegend", "P 当前 | ? 未知 | F 标记 | X 撤离", 13, PresentationTheme.color_for_key(&"ui.muted"))

	scanner_detail_label = _add_label("RunScannerDetail", "共享负重 0/100", 13, PresentationTheme.color_for_key(&"ui.muted"))
	backpack_supplies_header = _add_label("RunBackpackSuppliesHeader", "物资", 13, PresentationTheme.text_color())
	backpack_tools_header = _add_label("RunBackpackToolsHeader", "道具", 13, PresentationTheme.text_color())
	backpack_scroll = ScrollContainer.new()
	backpack_scroll.name = "RunBackpackScroll"
	backpack_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	backpack_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	backpack_scroll.follow_focus = true
	backpack_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backpack_scroll)
	backpack_strip = GridContainer.new()
	backpack_strip.name = "RunBackpackStrip"
	backpack_strip.columns = 1
	backpack_strip.add_theme_constant_override("h_separation", 0)
	backpack_strip.add_theme_constant_override("v_separation", 4)
	backpack_strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	backpack_strip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	backpack_strip.mouse_filter = Control.MOUSE_FILTER_PASS
	backpack_scroll.add_child(backpack_strip)
	backpack_empty_watermark = TextureRect.new()
	backpack_empty_watermark.name = "RunBackpackEmptyWatermark"
	backpack_empty_watermark.texture = RunVectorSkin.BAG
	backpack_empty_watermark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backpack_empty_watermark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	backpack_empty_watermark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	backpack_empty_watermark.modulate = Color(0.58, 0.72, 0.64, 0.16)
	backpack_empty_watermark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backpack_empty_watermark)
	backpack_detail_label = _add_label("RunBackpackDetail", "暂无物资", 13, PresentationTheme.color_for_key(&"ui.muted"))
	backpack_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	backpack_detail_label.max_lines_visible = 3
	backpack_detail_label.clip_text = true
	backpack_capacity_label = _add_label("RunBackpackCapacity", "0 / 0", 13, PresentationTheme.color_for_key(&"ui.muted"))
	backpack_capacity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	backpack_capacity_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for counter: Label in [scanner_detail_label, backpack_capacity_label]:
		var channel := ColorRect.new()
		channel.name = "LoadMeter"
		channel.color = Color("#30433f")
		channel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		counter.add_child(channel)
		channel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		channel.offset_top = -3.0
		var mark := ColorRect.new()
		mark.name = "Fill"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		channel.add_child(mark)
		mark.anchor_bottom = 1.0

	minimap_panel = MiniMapScene.instantiate() as MiniMapPanel
	minimap_panel.name = "RunScannerMiniMap"
	minimap_panel.clip_contents = true
	minimap_panel.open_map_requested.connect(func() -> void: map_requested.emit(&"surface_minimap"))
	add_child(minimap_panel)

	docket_panel = PanelContainer.new()
	docket_panel.name = "RoomCommissionCard"
	docket_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	docket_panel.add_to_group(&"run_popup_exclusion")
	docket_panel.add_theme_stylebox_override("panel", RunVectorSkin.frame(RunVectorSkin.PANEL, Vector4(12, 7, 10, 7)))
	add_child(docket_panel)
	# Autowrapped labels can report one line per glyph while their parent
	# HBox still has zero width. Refit once the real column width settles.
	if _touch_hud:
		docket_panel.minimum_size_changed.connect(_fit_touch_docket, CONNECT_DEFERRED)
		docket_panel.visibility_changed.connect(_fit_touch_docket, CONNECT_DEFERRED)
	var docket_row := HBoxContainer.new()
	docket_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	docket_row.add_theme_constant_override("separation", 10)
	docket_panel.add_child(docket_row)
	RunVectorSkin.emblem(docket_row, preload("res://assets/ui/salvage_skin/contract.png"), 28)
	var docket_lines := VBoxContainer.new()
	docket_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	docket_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	docket_lines.add_theme_constant_override("separation", 1)
	docket_row.add_child(docket_lines)
	room_title_label = Label.new()
	room_title_label.name = "RunRoomTitle"
	room_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	docket_lines.add_child(room_title_label)
	docket_progress = Label.new()
	docket_progress.name = "CommissionProgress"
	docket_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	docket_progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	docket_progress.add_theme_color_override("font_color", Color("#f3dfad"))
	docket_lines.add_child(docket_progress)
	room_action = Label.new()
	room_action.name = "RoomAction"
	room_action.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	room_action.add_theme_color_override("font_color", Color("#a3dfc4"))
	docket_lines.add_child(room_action)
	room_body_label = _add_label("RunRoomBody", "等待探索快照。", 13, PresentationTheme.text_color())
	room_body_label.visible = false
	objective_label = _add_label("RunObjectiveLine", "目标：等待输入。", 13, PresentationTheme.color_for_key(&"ui.warning"))
	objective_label.visible = false
	player_tag_label = _add_label("RunPlayerTag", "回收员", 12, PresentationTheme.color_for_key(&"ui.accent"))
	player_tag_label.visible = false

	encounter_title_label = _add_label("RunEncounterTitle", "遭遇提示", 18, PresentationTheme.color_for_key(&"ui.warning"))
	encounter_body_label = _add_label("RunEncounterBody", "当前没有可处理的目标。", 13, PresentationTheme.text_color())
	encounter_result_label = _add_label("RunEncounterResult", "最近结果：暂无遭遇结果。", 12, PresentationTheme.color_for_key(&"ui.muted"))
	# These labels are retained as compatibility probes only. Encounter choices
	# now live in a bounded option strip or focused world modal; a zero-width
	# visible label wraps one glyph per line and can leak at the viewport edge.
	encounter_title_label.visible = false
	encounter_body_label.visible = false
	encounter_result_label.visible = false
	encounter_options_box = GridContainer.new()
	encounter_options_box.name = "RunEncounterOptions"
	encounter_options_box.columns = 1
	encounter_options_box.add_theme_constant_override("h_separation", 6)
	encounter_options_box.add_theme_constant_override("v_separation", 6)
	encounter_options_box.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(encounter_options_box)

	resource_label = _add_label("RunResourceSummary", "资源：等待数据", 13, PresentationTheme.text_color())
	# Keep the historical resource_label property as a read-only compatibility
	# probe, but present the authoritative count in the UE-aligned plate below
	# the room. The left rail must not duplicate the same risk signal.
	resource_label.visible = false
	player_health_hud = PlayerHealthHudScript.new()
	player_health_hud.name = "RunPlayerHealthHUD"
	add_child(player_health_hud)
	add_child(gray_aside)
	mine_risk_label = _add_label("RunMineRiskText", "", 16, Color(0.91, 0.87, 0.78, 1.0))
	mine_risk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mine_risk_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mine_risk_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	mine_risk_label.clip_text = false
	mine_risk_label.visible = false

	right_title_label = _add_label("RunProtocolTitle", "协议状态", 18, PresentationTheme.color_for_key(&"ui.warning"))
	right_body_label = _add_label("RunProtocolBody", "协议：--\n压力：--\n危险：--", 13, PresentationTheme.text_color())
	right_body_label.mouse_filter = Control.MOUSE_FILTER_PASS
	right_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right_body_label.add_theme_constant_override("outline_size", 2)
	right_body_label.add_theme_color_override("font_outline_color", Color("#0b171e"))
	right_title_label.mouse_filter = Control.MOUSE_FILTER_PASS
	event_label = _add_label("RunEventStatus", "事件：无待处理事件。", 13, PresentationTheme.text_color())
	reward_label = _add_label("RunRewardSummary", "奖励：等待记录。", 12, PresentationTheme.color_for_key(&"ui.muted"))
	reward_label.visible = false
	reward_mask.visible = false
	# The run bottom-bar brush contains several painted key slots. Reusing it for
	# player guidance created fake empty controls underneath live copy, so the
	# information band uses the approved continuous modal section instead.
	command_feedback_art = _add_texture_rect_from_ref("RunCommandFeedbackArt", Art21UIPlacementContractScript.component_ref(&"art21r2.modal.section.panel", &"ui.art19.bar.summary_dark"), 0.94)
	command_feedback_art.stretch_mode = TextureRect.STRETCH_SCALE
	command_feedback_label = _add_label("RunCommandFeedback", "等待行动。", 13, PresentationTheme.color_for_key(&"ui.accent"))
	command_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	command_feedback_label.clip_text = false
	command_feedback_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	command_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	command_feedback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	command_feedback_label.add_theme_color_override("font_outline_color", Color(0.005, 0.01, 0.012, 0.98))
	command_feedback_label.add_theme_constant_override("outline_size", 1)
	command_feedback_art.visible = false
	command_feedback_label.visible = false
	layout_label = _add_label("RunLayoutProfileStatus", "", 11, PresentationTheme.color_for_key(&"ui.muted"))
	layout_label.visible = false

	action_hint_label = _add_label("RunActionHint", _default_action_hint_text(), 13, PresentationTheme.color_for_key(&"ui.muted"))
	action_hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	action_hint_label.clip_text = true
	action_hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	action_hint_label.visible = false

	action_bar = HBoxContainer.new()
	action_bar.visible = not _touch_hud
	action_bar.name = "RunBottomActionButtons"
	action_bar.add_theme_constant_override("separation", 5)
	action_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(action_bar)
	_add_action_button(&"interact", "搜索", func() -> void: interact_requested.emit())
	_add_action_button(&"ground_loot", "拾取", func() -> void: ground_loot_requested.emit())
	_add_action_button(&"combat", "攻击", func() -> void: combat_requested.emit())
	_add_action_button(&"extract", "撤离", func() -> void: extract_requested.emit())
	var separator := Control.new()
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	separator.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_bar.add_child(separator)
	_add_action_button(&"inventory", "背包", func() -> void: inventory_requested.emit())
	_add_action_button(&"map", "地图", func() -> void: map_requested.emit(&"surface_button"))
	_add_action_button(&"pause", "菜单", func() -> void: pause_requested.emit())
	bag_shortcut = action_buttons[&"inventory"]

	hud = HUDScene.instantiate() as Hud
	hud.name = "RunSurfaceHUD"
	hud.visible = false
	add_child(hud)

	feedback_slot = _add_slot("RunFeedbackSlot")
	overlay_slot = _add_slot("RunOverlaySlot")
	modal_slot = _add_slot("RunModalSlot")
	weapon_panel = WeaponPanelScript.new()
	weapon_panel.add_to_group(&"run_popup_exclusion")
	weapon_panel.name = "RunWeaponPanel"
	weapon_panel.weapon_requested.connect(func(weapon: StringName) -> void: field_weapon_requested.emit(weapon))
	weapon_panel.reload_requested.connect(func() -> void: field_reload_requested.emit())
	add_child(weapon_panel)
	_apply_layer_order()
	room_description_scroll = _wrap_text_scroll(room_body_label, "RunRoomBodyScroll")
	command_feedback_scroll = _wrap_text_scroll(command_feedback_label, "RunCommandFeedbackScroll")
	command_feedback_scroll.visible = false
	if _touch_hud:
		weapon_panel.hide()
		_build_touch_weapon_card()
		for hud_block: Control in [status_card_art, left_rail_art, command_feedback_scroll]:
			hud_block.add_to_group(&"run_popup_exclusion")
	_update_protocol_presentation(5, 0)


func _process(delta: float) -> void:
	advance_command_feedback(delta)


var _last_text_profile: Dictionary = {}
var _text_styled := false

func apply_surface_model(model: Dictionary) -> void:
	if not built:
		build()
	first_recovery_drill = bool(model.get("first_recovery_drill", false))
	current_layout_profile["first_recovery_drill"] = first_recovery_drill
	var map_dimensions := Vector2i(model.get("map_dimensions", Vector2i.ZERO))
	current_map_dimensions = map_dimensions
	scanner_title_label.text = "区域扫描图"
	weapon_panel.tutorial_mode = bool(model.get("tutorial_mode", false))
	currency_text = String(model.get("currency_text", _resource_lines(String(model.get("resource_summary", "")))))
	_update_vitals(model)
	# Contents live in the inventory drawer. Show the capacity on its shortcut.
	var pack := "战利品容量 %s / %s" % [model.get("backpack_used", 0), model.get("backpack_capacity", 100)]
	_load_meter(scanner_detail_label, "共享负重", model.get("equipment_used", 0), model.get("equipment_capacity", 100))
	_load_meter(backpack_capacity_label, "战利品", model.get("backpack_used", 0), model.get("backpack_capacity", 100))
	minimap_panel.tooltip_text = "" if _touch_hud else "打开 %d×%d 扫描图 · %s" % [map_dimensions.x, map_dimensions.y, SemanticActionHintScript.current_binding_label(&"open_map")]
	var room_name := str(model.get("room_title", ""))
	var commission := str(model.get("commission_text", "")).strip_edges()
	var ready_to_deliver := bool(model.get("commission_ready", false))
	var goal := str(model.get("current_objective", ""))
	var special_room := room_name.contains("封门") or StringName(model.get("room_type", &"Normal")) not in [&"Normal", &"Spawn", &"Unknown"]
	room_action.text = str(model.get("room_action", ""))
	room_action.visible = not room_action.text.is_empty()
	current_has_tutorial_popup = bool(model.get("has_tutorial_popup", false))
	var guide_uses_docket := first_recovery_drill or (_touch_hud and current_has_tutorial_popup)
	docket_panel.visible = not guide_uses_docket and (special_room or not commission.is_empty() or room_action.visible)
	if _touch_hud and guide_uses_docket:
		gray_aside.hide()
	if commission.is_empty():
		room_title_label.text = room_name
		docket_progress.text = goal if not room_action.visible else ""
	else:
		var heading := "待交付" if ready_to_deliver else "委托"
		room_title_label.text = room_name + " · " + heading if special_room else ("委托 · 待交付" if ready_to_deliver else "出勤委托")
		docket_progress.text = commission.get_slice("\n", 0)
	docket_progress.add_theme_color_override("font_color", Color("#86f0c1") if ready_to_deliver else Color("#f3dfad"))
	docket_progress.visible = not docket_progress.text.is_empty()
	# Emphasize the existing counter once, without taking space from the fight.
	var key: Array = model.get("commission_key", [])
	var progress := int(model.get("commission_count", 0))
	if _last_order_key != key or progress != _last_order_count:
		if _docket_flash != null:
			_docket_flash.kill()
		docket_progress.self_modulate = Color.WHITE
		if _last_order_key == key and progress > _last_order_count and docket_panel.visible and not first_recovery_drill and not DocketMotion.reduce_motion_enabled():
			docket_progress.self_modulate = Color(1.6, 1.35, 1.12)
			_docket_flash = docket_progress.create_tween()
			_docket_flash.tween_property(docket_progress, "self_modulate", Color.WHITE, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_last_order_count = progress
		_last_order_key = key
	docket_panel.tooltip_text = "\n".join(PackedStringArray([room_name, goal, commission])).strip_edges()
	var description_lines: Array[String] = []
	# The first lines stay visible when the player increases the UI scale.
	for text: String in [String(model.get("current_objective", "")), String(model.get("room_summary", "")), String(model.get("commission_text", ""))]:
		if not text.is_empty() and not description_lines.has(text):
			description_lines.append(text)
	room_body_label.text = "\n\n".join(description_lines)
	objective_label.text = ""
	objective_label.visible = false
	room_background_layer.visible = false
	player_sprite_layer.visible = false
	var mine_risk := _dict_variant(model.get("mine_risk", {}))
	_update_mine_risk_presentation(mine_risk.get("count", -1))
	_schedule_content_layout()
	if command_feedback_time_remaining <= 0.0:
		command_feedback_art.visible = false
		command_feedback_label.visible = false

	entry_difficulty = StringName(model.get("entry_difficulty", &"standard"))
	right_body_label.tooltip_text = str(model.get("protocol_hint", ""))
	right_title_label.tooltip_text = right_body_label.tooltip_text
	event_label.text = ""
	event_label.visible = false
	event_label.tooltip_text = String(model.get("event_panel_summary", ""))
	reward_label.text = "奖励\n%s" % _compact_line(String(model.get("reward_summary", "等待记录。")), 14)
	reward_label.tooltip_text = String(model.get("loot_panel_summary", reward_label.text))
	var action_data: Variant = model.get("action_buttons", [])
	default_action_guidance = _player_action_hint(String(model.get("action_hint", "")), action_data)
	action_hint_label.text = default_action_guidance
	action_hint_label.visible = false

	var profile: Dictionary = model.get("layout_profile", {})
	layout_label.text = ""
	_apply_actions(action_data)
	bag_shortcut.tooltip_text += "\n" + pack
	_apply_encounter_section(model.get("encounter_section", {}))
	if not _text_styled or _last_text_profile != profile:
		_text_styled = true
		_last_text_profile = profile.duplicate(true)
		_apply_art10_text_refresh()
		_apply_ue_readability_tokens(profile)
		# The font changed after the initial sizing. Measure once on the
		# deferred content pass, not at each subsequent room crossing.
		_last_layout_input.clear()
	_layout_scan_readout()
	# Shared typography tokens intentionally reset title accents. Re-apply the
	# protocol's authoritative level color after those generic tokens so room
	# danger styling cannot replace it.
	_update_protocol_presentation(model.get("protocol_level", 5), model.get("pressure", 0))


func apply_combat_snapshot(snapshot: Dictionary) -> void:
	if not built:
		return
	_update_vitals(snapshot)
	# Combat refreshes omit ledger/map fields. Preserve their last authoritative
	# projection until a snapshot explicitly supplies a new value.
	if snapshot.has("black_coin") and snapshot.has("gold_coin"):
		var wallet := "黑币 %s · 金币 %s" % [snapshot.black_coin, snapshot.gold_coin]
		if wallet != currency_text:
			currency_text = wallet
			_layout_scan_readout()
	var combat_runtime: Dictionary = snapshot.get("combat_runtime", {})
	var alive_enemies := 0
	for raw_enemy in (combat_runtime.get("enemies", []) as Array):
		if raw_enemy is Dictionary and int((raw_enemy as Dictionary).get("hp", 0)) > 0:
			alive_enemies += 1
	right_body_label.tooltip_text = "%s\n威胁 %d  ·  生命 %s/%s" % [
		RunSurfaceModelScript.protocol_hint(snapshot, entry_difficulty), alive_enemies, snapshot.get("hp", 0), snapshot.get("max_hp", 0),
	]
	right_title_label.tooltip_text = right_body_label.tooltip_text
	_update_protocol_presentation(snapshot.get("protocol_level", 5), snapshot.get("pressure", 0))
	if snapshot.has("adjacent_mines"):
		if mine_risk_tag_art.get_meta("adjacent_mine_count", -1) != int(snapshot.adjacent_mines):
			_update_mine_risk_presentation(int(snapshot.adjacent_mines))
			_layout_scan_readout()


func apply_aside(key: StringName, age: float, duration: float) -> void:
	if not built or status_card_art == null or weapon_panel == null or docket_panel == null:
		return
	if key == &"" or first_recovery_drill or current_has_tutorial_popup:
		if gray_aside.visible:
			gray_aside.hide()
		return
	var space := status_card_art.get_rect()
	var top := space.end.y + 7.0
	if docket_panel.visible:
		top = maxf(top, docket_panel.get_rect().end.y + 7.0)
	var bottom := touch_safe_area.end.y - 295.0 if _touch_hud else weapon_panel.position.y
	gray_aside.say(key, age, duration, Rect2(space.position.x, top, space.size.x, bottom-top-8.), ui_scale_factor)


func apply_portrait(index: int) -> void:
	if player_health_hud != null and player_health_hud.reaction_cell != index:
		player_health_hud.reaction_cell = index
		player_health_hud.queue_redraw()


# Rectangles use the same logical canvas space as the room and its touch controls.
func set_touch_safe_area(safe: Rect2) -> void:
	if not _touch_hud or not safe.has_area() or touch_safe_area.is_equal_approx(safe):
		return
	touch_safe_area = safe
	_last_layout_input.clear()
	if built and not current_layout_profile.is_empty():
		apply_layout_profile(current_layout_profile)


func _build_touch_weapon_card() -> void:
	_touch_weapon_card = PanelContainer.new()
	_touch_weapon_card.name = "TouchWeaponStatus"
	_touch_weapon_card.hide()
	_touch_weapon_card.add_theme_stylebox_override("panel", RunVectorSkin.frame(RunVectorSkin.PANEL, Vector4(12, 6, 12, 6)))
	_touch_weapon_card.add_to_group(&"run_popup_exclusion")
	run_action_overlay_root.add_child(_touch_weapon_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_touch_weapon_card.add_child(row)
	_touch_weapon_icon = TextureRect.new()
	_touch_weapon_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_touch_weapon_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_touch_weapon_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_touch_weapon_icon.custom_minimum_size = Vector2(50, 38)
	row.add_child(_touch_weapon_icon)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", -5)
	row.add_child(lines)
	_touch_weapon_name = Label.new()
	_touch_weapon_info = Label.new()
	for label: Label in [_touch_weapon_name, _touch_weapon_info]:
		Art10UISkinKitScript.apply_label(label, 18 if label == _touch_weapon_name else 16, Color.WHITE)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lines.add_child(label)
	for block: Control in [_touch_weapon_card, row, _touch_weapon_icon, lines, _touch_weapon_name, _touch_weapon_info]:
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _refresh_touch_weapon_card(loading: bool) -> void:
	# Reuse the live panel projection so item-specific art, names and ammo match.
	_touch_weapon_card.show()
	_touch_weapon_name.text = weapon_panel.weapon_name.text
	_touch_weapon_name.add_theme_color_override("font_color", weapon_panel.weapon_name.get_theme_color("font_color"))
	_touch_weapon_icon.texture = weapon_panel.weapon_icon.texture
	_touch_weapon_info.visible = weapon_panel.ammunition.get_parent().visible
	if _touch_weapon_info.visible:
		_touch_weapon_info.text = weapon_panel.reload_button.text if loading else weapon_panel.ammunition.text
		_touch_weapon_info.add_theme_color_override("font_color", weapon_panel.ammunition.get_theme_color("font_color"))


func apply_field_weapon_snapshot(snapshot: Dictionary) -> void:
	if is_node_ready() and weapon_panel != null:
		var previous := weapon_panel.last_projection
		weapon_panel.apply_runtime_snapshot(snapshot)
		if _touch_hud and not is_same(previous, weapon_panel.last_projection):
			_refresh_touch_weapon_card(float(snapshot.field_weapons.get("reload", 0)) > 0.0)
		var attack := action_buttons.get(&"combat") as Button
		if attack and attack.icon != weapon_panel.weapon_icon.texture:
			_apply_key_prompt_icon(attack, &"combat")


func _update_vitals(snapshot: Dictionary) -> void:
	player_health_hud.apply_vitals(
		int(snapshot.get("hp", 0)), int(snapshot.get("max_hp", 0)),
		int(snapshot.get("power", 0)), str(snapshot.get("run_id", ""))
	)


func apply_combat_attack_state(attack_input: Dictionary) -> void:
	var combat_button := action_buttons.get(&"combat") as Button
	if combat_button == null:
		return
	if attack_input.is_empty():
		combat_button.modulate = Color.WHITE
		combat_button.remove_meta("attack_cooldown_remaining")
		combat_button.remove_meta("attack_ready")
		combat_button.remove_meta("attack_buffer_window_open")
		combat_button.tooltip_text = _action_guidance_text(action_guidance_data.get(&"combat", {}))
		return
	var ready := bool(attack_input.get("ready", false))
	var buffer_window_open := bool(attack_input.get("buffer_window_open", false))
	var cooldown_remaining := maxf(
		0.0,
		float(attack_input.get("cooldown_remaining_seconds", 0.0))
	)
	combat_button.set_meta("attack_cooldown_remaining", cooldown_remaining)
	combat_button.set_meta("attack_ready", ready)
	combat_button.set_meta("attack_buffer_window_open", buffer_window_open)
	combat_button.modulate = (
		Color.WHITE
		if ready or buffer_window_open
		else Color(0.90, 0.93, 0.95, 0.94)
	)
	combat_button.tooltip_text = "攻击冷却 %.1f 秒" % cooldown_remaining if not ready and cooldown_remaining > 0.0 else _action_guidance_text(action_guidance_data.get(&"combat", {}))


func _update_mine_risk_presentation(adjacent_value: Variant) -> void:
	var descriptor := RunSurfaceModelScript.mine_risk_descriptor(adjacent_value)
	var adjacent := int(descriptor.get("count", -1))
	var known := bool(descriptor.get("known", false)) and adjacent >= 0 and adjacent <= 8
	# Historical runners inspect this property; keeping it synchronized does not
	# make the duplicate left-rail copy visible.
	if resource_label != null:
		resource_label.text = String(descriptor.get("display_text", "周围雷险 ? · 未知"))
		resource_label.visible = false
	if mine_risk_label != null:
		mine_risk_label.text = ("无相邻雷房" if adjacent == 0 else "相邻雷房 %d" % adjacent) if known else ""
		mine_risk_label.tooltip_text = "周围八格共有 %d 间雷房，包含斜角。" % adjacent if known else ""
		mine_risk_label.add_theme_color_override("font_color", ScanCell.count_color(adjacent))
		mine_risk_label.visible = known
		mine_risk_label.set_meta("adjacent_mine_count", adjacent)
	if mine_risk_tag_art != null:
		mine_risk_icon.visible = known and adjacent > 0
		mine_risk_icon.modulate = ScanCell.count_color(adjacent)
		mine_risk_tag_art.texture = RunVectorSkin.ALERT_FRAME if adjacent >= 3 else RunVectorSkin.STATUS
		mine_risk_tag_art.visible = known
		mine_risk_tag_art.set_meta("adjacent_mine_count", adjacent)


func show_first_recovery_scan_guide(active: bool) -> void:
	if first_recovery_scan_guide == null:
		if not active:
			return
		first_recovery_scan_guide = preload("res://scripts/ui/tutorial/first_recovery_guide_light.gd").new()
		first_recovery_scan_guide.name = "FirstRecoveryScanGuide"
		first_recovery_scan_guide.z_index = 1
		mine_risk_tag_art.add_child(first_recovery_scan_guide)
	first_recovery_scan_guide.show_scan_rect(Rect2(Vector2.ZERO, mine_risk_tag_art.size).grow(3.0) if active else Rect2())


func set_ui_scale_factor(value: float) -> void:
	ui_scale_factor = Art10UISkinKitScript.normalize_runtime_ui_scale_factor(value)
	Art10UISkinKitScript.apply_player_ui_theme(self)
	if not current_layout_profile.is_empty():
		current_layout_profile["ui_scale_factor"] = ui_scale_factor
		apply_layout_profile(current_layout_profile)
	_refresh_action_button_visibility()


func apply_modal_visibility_policy(modal_id: StringName) -> void:
	active_modal_visibility_policy = modal_id
	var suppress_footer := modal_id in FOCUSED_MODAL_IDS
	var suppress_all_hud := modal_id == &"result"
	if suppress_footer:
		clear_command_feedback()
	if run_floating_info_root != null:
		run_floating_info_root.visible = not suppress_footer
	if run_interaction_prompt_root != null:
		run_interaction_prompt_root.visible = not suppress_footer
	if run_action_overlay_root != null:
		run_action_overlay_root.visible = not suppress_footer
	if run_left_info_rail_root != null:
		run_left_info_rail_root.visible = not suppress_all_hud
	if run_top_right_status_root != null:
		run_top_right_status_root.visible = not suppress_all_hud
	# Keep the concrete frame/decorations synchronized as well. Some production
	# capture fixtures re-apply layout after the layer roots are established;
	# explicit visibility prevents a re-shown status-card shell from surviving
	# underneath a terminal result modal.
	for status_node in [
		status_card_art,
		player_health_hud,
		pressure_icon,
		protocol_pressure_track,
		protocol_pressure_fill,
		protocol_glow_layer,
		right_title_label,
		right_body_label,
	]:
		if status_node is CanvasItem:
			(status_node as CanvasItem).visible = not suppress_all_hud


func modal_visibility_snapshot() -> Dictionary:
	return {
		"modal_id": active_modal_visibility_policy,
		"left_rail_visible": run_left_info_rail_root == null or run_left_info_rail_root.visible,
		"status_visible": run_top_right_status_root == null or run_top_right_status_root.visible,
		"status_card_art_visible": status_card_art == null or status_card_art.visible,
		"protocol_decoration_visible": protocol_glow_layer == null or protocol_glow_layer.visible,
		"floating_info_visible": run_floating_info_root == null or run_floating_info_root.visible,
		"interaction_prompt_visible": run_interaction_prompt_root == null or run_interaction_prompt_root.visible,
		"action_bar_visible": run_action_overlay_root == null or run_action_overlay_root.visible,
	}


var _last_layout_input: Dictionary = {}
var _last_layout_viewport := Vector2(-1, -1)

func apply_layout_profile(profile: Dictionary) -> void:
	var actual_view := get_viewport_rect().size if is_inside_tree() else Vector2.ZERO
	# RunScene supplies the raw profile, while the deferred content pass
	# supplies current_layout_profile. Compare the same effective inputs.
	var effective := profile.duplicate()
	var scale_factor := Art10UISkinKitScript.normalize_runtime_ui_scale_factor(float(profile.get("ui_scale_factor", ui_scale_factor)))
	effective["ui_scale_factor"] = scale_factor
	effective["first_recovery_drill"] = first_recovery_drill
	# Canvas-items stretch already converts logical pixels to the client size.
	# A narrow OS window must not apply that reduction a second time.
	var viewport := UILayerContractScript.viewport_size_from_profile(profile).max(actual_view)
	effective["actual_viewport_size"] = Vector2i(viewport)
	if built and _last_layout_viewport == actual_view and _last_layout_input == effective:
		return
	_last_layout_viewport = actual_view
	_last_layout_input = effective.duplicate(true)
	if not built:
		build()
	current_layout_profile = effective.duplicate(true)
	ui_scale_factor = scale_factor
	var geometry := RunSurfaceModelScript.layout_geometry(current_layout_profile)
	var protocol: Rect2 = geometry.protocol_rect
	if _touch_hud:
		protocol = Rect2(touch_safe_area.position + Vector2(8, 8), Vector2(272, 133))
		_set_rect(_touch_weapon_card, Rect2(touch_safe_area.get_center().x - 140, touch_safe_area.end.y - 68, 280, 58))
	var rail: Rect2 = geometry.scanner_rail_rect
	var description: Rect2 = geometry.description_rect
	var action: Rect2 = geometry.action_rect
	var risk: Rect2 = geometry.mine_risk_rect
	_apply_ue_readability_tokens(current_layout_profile)
	if _touch_hud:
		for label: Label in [room_title_label, docket_progress, room_action, right_title_label, right_body_label]:
			label.add_theme_font_size_override("font_size", 18 if label == room_title_label else 16)
	for label in [backpack_capacity_label, room_title_label, room_body_label, scanner_title_label, right_title_label, scanner_summary_label, command_feedback_label]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.max_lines_visible = -1
		label.clip_text = false
		label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	resource_label.visible = false
	for hidden in [hud, right_backdrop, protocol_level_plate, center_backdrop, room_background_layer, player_sprite_layer, player_tag_mask, player_tag_label, room_hint_softener, scanner_glow_layer, room_glow_layer, threat_mask, event_mask, event_label, reward_mask, reward_label, right_game_fill_layer, layout_label, objective_label, backpack_detail_label]:
		hidden.visible = false
	_set_rect(status_card_art, protocol)
	status_card_art.visible = true
	var safe := protocol.grow(-11.0)
	status_card_art.set_meta("protocol_safe_rect", safe)
	status_card_art.set_meta("protocol_visible_border_thickness", RunVectorSkin.FRAME_SLICE)
	var status_line := 24.0 * ui_scale_factor
	var status_top := safe.end.y - status_line - 10.0
	_set_rect(player_health_hud, Rect2(safe.position, Vector2(safe.size.x, status_top - safe.position.y - 4.0)))
	var icon_size := roundf(14.0 * ui_scale_factor)
	var status_x := safe.position.x + 6.0
	_set_rect(pressure_icon, Rect2(Vector2(status_x, status_top + (status_line - icon_size) * 0.5), Vector2.ONE * icon_size))
	status_x += icon_size + 4.0
	right_title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	right_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var title_width := right_title_label.get_minimum_size().x + 8.0
	_set_rect(right_title_label, Rect2(status_x, status_top, title_width, status_line))
	status_x += title_width
	right_body_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	right_body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var band := Rect2(status_x, status_top, safe.end.x - status_x - 4.0, status_line)
	# Reserve room for all three digits even when the current value is zero.
	var font := right_body_label.get_theme_font("font")
	var point_size := right_body_label.get_theme_font_size("font_size")
	while point_size > 13 and font.get_string_size("压力  100/100", HORIZONTAL_ALIGNMENT_LEFT, -1, point_size).x > band.size.x - 6.0:
		point_size -= 1
	right_body_label.add_theme_font_size_override("font_size", point_size)
	_set_rect(right_body_label, band)
	_set_rect(protocol_pressure_track, Rect2(status_x, safe.end.y - 4.0, band.size.x, 4.0))
	if weapon_panel.is_node_ready():
		weapon_panel.apply_scale(ui_scale_factor)
	_set_rect(weapon_panel, geometry.weapon_rect)
	protocol_pressure_track.visible = true
	protocol_pressure_fill.visible = true
	_set_rect(protocol_glow_layer, band)
	_update_protocol_presentation(current_protocol_level, current_protocol_pressure)
	# The container follows wrapped copy when either the room or the UI scale changes.
	_set_rect(docket_panel, Rect2(protocol.position.x, protocol.end.y + 6.0, protocol.size.x, 0.0))
	room_title_label.visible = true
	_set_rect(room_text_mask, description)
	room_text_mask.visible = not current_has_tutorial_popup and not first_recovery_drill
	_set_rect(room_description_scroll, description.grow(-18.0))
	room_description_scroll.visible = not current_has_tutorial_popup and not first_recovery_drill
	room_body_label.visible = true
	room_body_label.custom_minimum_size = Vector2.ZERO
	room_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_rect(left_rail_art, rail)
	_set_rect(left_backdrop, rail.grow(-8.0))
	left_rail_art.visible = true
	left_backdrop.visible = false
	left_backdrop.add_theme_stylebox_override("panel", _interior_band_style(Color(0.060, 0.065, 0.055, 0.98)))
	scanner_summary_label.hide()
	_layout_scan_readout()
	minimap_panel.apply_layout_profile(current_layout_profile)
	for block: Control in [backpack_scroll, backpack_empty_watermark, backpack_supplies_header, backpack_tools_header]:
		block.hide()
	_set_rect(bottom_backdrop, action)
	_set_rect(bottom_overlay_art, action)
	bottom_backdrop.hide()
	bottom_overlay_art.hide()
	bottom_overlay_art.draw_center = true
	_set_rect(action_bar, action.grow_individual(0, -4, 0, -4))
	for button: Button in action_buttons.values():
		button.custom_minimum_size = Vector2(0.0, action_bar.size.y)
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_refresh_action_button_visibility()
	_layout_command_feedback(action)
	command_feedback_scroll.visible = command_feedback_label.visible
	command_feedback_art.visible = false
	_set_rect(action_hint_label, Rect2())
	action_hint_label.visible = false
	encounter_option_base_rect = Rect2(action.position.x + action.size.x * 0.35, risk.position.y - 85.0, action.size.x * 0.65, 72.0)
	if _touch_hud:
		var options_width := clampf(touch_safe_area.size.x - 680, 280, 550)
		encounter_option_base_rect = Rect2(touch_safe_area.get_center().x - options_width * 0.5, touch_safe_area.end.y - 152, options_width, 72)
	_fit_encounter_option_geometry()
	for slot in [feedback_slot, overlay_slot, modal_slot]:
		_set_rect(slot, Rect2(Vector2.ZERO, viewport))
	var weapon_height := maxf(geometry.weapon_rect.size.y, weapon_panel.get_combined_minimum_size().y)
	_set_rect(weapon_panel, Rect2(protocol.position.x, action.end.y - weapon_height, protocol.size.x, weapon_height))
	if not current_has_tutorial_popup:
		room_text_mask.hide()
		room_description_scroll.hide()
	if active_modal_visibility_policy != &"":
		apply_modal_visibility_policy(active_modal_visibility_policy)


func show_command_feedback(result: Dictionary) -> void:
	if command_feedback_label == null or result.is_empty():
		return
	var accepted := bool(result.get("accepted", result.get("ok", false)))
	var successful := accepted and bool(result.get("ok", accepted))
	# A successful action already changes an authoritative player-facing
	# consumer: the world object, context card, inventory/result panel, or combat
	# state. Repeating it in a HUD strip competes with the room and mine-risk
	# focus. Keep its audio/haptic cue and reserve this fallback for rejection.
	if successful:
		clear_command_feedback()
		return
	var text := RunUIViewModel.command_result_text(result)
	if text == "":
		text = "" if accepted else "当前条件不足，请查看下方行动条件。"
	show_field_notice(text, true)
	waiting_for_pickup_range = result.get("reason", &"") == &"no_pickup_in_range"


func show_field_notice(text: String, warning: bool = false) -> void:
	waiting_for_pickup_range = false
	var feedback_copy := _feedback_copy(text)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#2e2019f4") if warning else Color("#0e2524f5")
	style.border_color = Color("#d9a467") if warning else Color("#77b197")
	style.set_border_width_all(1)
	style.set_content_margin_all(6.0)
	style.shadow_size = 3
	style.shadow_color = Color(0, 0, 0, 0.55)
	command_feedback_scroll.add_theme_stylebox_override("panel", style)
	command_feedback_label.add_theme_color_override("font_color", Color("#ffdb9f") if warning else Color("#c5f4cc"))
	command_feedback_label.text = feedback_copy
	command_feedback_label.visible = feedback_copy != ""
	command_feedback_scroll.visible = command_feedback_label.visible
	command_feedback_scroll.scroll_vertical = 0
	_schedule_content_layout()
	command_feedback_art.visible = false
	if not command_feedback_label.visible:
		command_feedback_time_remaining = 0.0
		return
	command_feedback_time_remaining = COMMAND_FEEDBACK_TOAST_SECONDS if warning else 1.6
	_layout_command_feedback(RunSurfaceModelScript.layout_geometry(current_layout_profile).action_rect)


func _load_meter(counter: Label, caption: String, used: int, capacity: int) -> void:
	var fraction := float(used) / maxf(1.0, capacity)
	var suffix := " 超重" if used > capacity else (" 已满" if used == capacity and capacity > 0 else "")
	var ratio := "%d/%d" % [used, capacity]
	counter.text = "%s  %s%s" % [caption, _compact_stat_token(ratio), suffix]
	var bar := counter.get_node("LoadMeter/Fill") as ColorRect
	bar.anchor_right = clampf(fraction, 0.0, 1.0)
	bar.color = Color("#ff855e") if fraction >= 1.0 else (Color("#efbf6a") if fraction >= 0.8 else Color("#61beaf"))
	counter.self_modulate = Color("#ffac8e") if fraction >= 1.0 else Color.WHITE


func _layout_scan_readout() -> void:
	if minimap_panel == null or current_layout_profile.is_empty():
		return
	if _touch_hud:
		var touch_rail := Rect2(touch_safe_area.end.x - 280, touch_safe_area.position.y + 8, 192, 228)
		for block: Control in [scanner_title_label, resource_backdrop, scanner_legend_label, scanner_detail_label, scanner_text_mask, backpack_capacity_label]:
			block.hide()
		_set_rect(minimap_panel, Rect2(touch_rail.position + Vector2(10, 9), Vector2(172, 172)))
		_set_scan_frame(touch_rail, Rect2(touch_rail.position + Vector2(8, 185), Vector2(176, 34)), 20.0)
		return
	var geometry := RunSurfaceModelScript.layout_geometry(current_layout_profile)
	var radar_frame: Rect2 = geometry.scanner_rail_rect
	var inner := radar_frame.grow(-18.0)
	var heading: float = geometry.scanner_heading
	_set_rect(scanner_title_label, Rect2(inner.position, Vector2(inner.size.x, heading)))
	_set_rect(minimap_panel, Rect2(inner.position + Vector2(0, heading + 2.0), Vector2(inner.size.x, geometry.scanner_height)))
	var line: float = geometry.scanner_line
	var icon_size := roundf(18.0 * ui_scale_factor)
	var cursor := minimap_panel.get_rect().end.y + 4.0
	var risk_strip := Rect2(inner.position.x, cursor, inner.size.x, geometry.scanner_warning)
	cursor = risk_strip.end.y + 2.0
	# The drill has no persistent wallet. Give the six cells and their mine
	# count the full panel until the first real expedition.
	for block: Control in [resource_backdrop, scanner_legend_label, scanner_detail_label, scanner_text_mask, backpack_capacity_label]:
		block.visible = not first_recovery_drill
	var wallet_height := line * maxi(1, currency_text.count("\n") + 1)
	_set_rect(resource_backdrop, Rect2(inner.position.x, cursor, inner.size.x, wallet_height))
	radar_frame.size.y += wallet_height - line if not first_recovery_drill else 0.0
	scanner_legend_label.text = currency_text
	cursor += wallet_height + 2.0
	_set_rect(scanner_text_mask, Rect2(inner.position.x, cursor, inner.size.x, 2.0 * line))
	var body_size := Art10UISkinKitScript.scaled_font_size(14, ui_scale_factor)
	for label: Label in [scanner_legend_label, scanner_detail_label, backpack_capacity_label]:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var font := label.get_theme_font("font")
		var font_size := body_size
		while font_size > 13 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > inner.size.x - 6:
			font_size -= 1
		if label.get_theme_font_size("font_size") != font_size:
			label.add_theme_font_size_override("font_size", font_size)
		if label == scanner_legend_label:
			_set_rect(label, resource_backdrop.get_rect())
		else:
			_set_rect(label, Rect2(inner.position.x, cursor, inner.size.x, line))
			cursor += line
	_set_scan_frame(radar_frame, risk_strip, icon_size)


func _set_scan_frame(radar_frame: Rect2, risk_strip: Rect2, icon_size: float) -> void:
	_set_rect(left_rail_art, radar_frame)
	_set_rect(mine_risk_tag_art, risk_strip)
	_set_rect(mine_risk_icon, Rect2(risk_strip.position + Vector2(13, (risk_strip.size.y - icon_size) * 0.5), Vector2.ONE * icon_size))
	var mines := int(mine_risk_tag_art.get_meta("adjacent_mine_count", -1))
	var indent := 32.0 if mines > 0 else 8.0
	mine_risk_label.add_theme_color_override("font_color", ScanCell.count_color(mines))
	_set_rect(mine_risk_label, Rect2(risk_strip.position + Vector2(indent, 0), risk_strip.size - Vector2(indent + 8, 0)))
	_set_rect(left_backdrop, radar_frame.grow(-8))


func _layout_command_feedback(action: Rect2) -> void:
	var size_px := mini(21, Art10UISkinKitScript.scaled_font_size(16, ui_scale_factor))
	var font := command_feedback_label.get_theme_font("font")
	command_feedback_label.add_theme_font_size_override("font_size", size_px)
	var content_width := font.get_string_size(command_feedback_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var center_x := (action.end.x + 12.0) * 0.5
	var width := minf(2.0 * (center_x - action.position.x), maxf(144.0, ceilf(content_width + 54.0)))
	if _touch_hud:
		center_x = touch_safe_area.get_center().x
		width = minf(clampf(touch_safe_area.size.x - 584.0, 140.0, 450.0), maxf(144.0, ceilf(content_width + 54.0)))
	var lines := font.get_multiline_string_size(command_feedback_label.text, HORIZONTAL_ALIGNMENT_CENTER, maxf(1.0, width - 40.0), size_px)
	var height := clampf(ceilf(lines.y) + 26.0, 48.0, 100.0)
	command_feedback_label.custom_minimum_size = Vector2.ZERO
	command_feedback_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Clear the old line wrap before ScrollContainer samples the new size.
	var fits := content_width <= width - 36.0 and not command_feedback_label.text.contains("\n")
	command_feedback_label.autowrap_mode = TextServer.AUTOWRAP_OFF if fits else TextServer.AUTOWRAP_WORD_SMART
	command_feedback_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if fits else ScrollContainer.SCROLL_MODE_AUTO
	var top := touch_safe_area.position.y + 12 if _touch_hud else action.position.y - height - 5
	_set_rect(command_feedback_scroll, Rect2(roundf(center_x - width * 0.5), top, width, height))


func clear_command_feedback() -> void:
	waiting_for_pickup_range = false
	command_feedback_time_remaining = 0.0
	if command_feedback_art != null:
		command_feedback_art.visible = false
	if command_feedback_label != null:
		command_feedback_label.visible = false
	if command_feedback_scroll != null:
		command_feedback_scroll.visible = false


func advance_command_feedback(delta: float) -> void:
	if command_feedback_time_remaining <= 0.0:
		return
	command_feedback_time_remaining = maxf(0.0, command_feedback_time_remaining - maxf(0.0, delta))
	if command_feedback_time_remaining <= 0.0:
		clear_command_feedback()


func _refresh_backpack_strip(items_variant: Variant) -> void:
	if backpack_strip == null:
		return
	var items: Array = items_variant if items_variant is Array else []
	current_backpack_item_count = items.size()
	if backpack_empty_watermark != null:
		backpack_empty_watermark.visible = false
		backpack_empty_watermark.modulate.a = 0.14
	var signature_parts: Array[String] = []
	for item_variant in items:
		if item_variant is Dictionary:
			var item: Dictionary = item_variant
			var presentation := RunUIViewModel.item_presentation(item)
			signature_parts.append("%s:%s:%s:%s:%s:%s:%s:%s:%s" % [
				str(item.get("instance_ids", [item.get("instance_id", "")])),
				presentation.get("display_name", "未命名物资"),
				presentation.get("quantity", 1),
				presentation.get("weight", 0),
				presentation.get("rarity_text", "[?] 未鉴定"),
				presentation.get("collectible_level", 0),
				presentation.get("short_description", ""),
				item.get("item_type", &""),
				item.get("can_consume", false),
			])
	var signature := ",".join(signature_parts)
	if signature == last_backpack_signature:
		return
	last_backpack_signature = signature
	_last_layout_input.clear()
	for child in backpack_strip.get_children():
		backpack_strip.remove_child(child)
		child.queue_free()
	if items.is_empty():
		if backpack_detail_label != null:
			backpack_detail_label.text = "暂无物资"
			backpack_detail_label.tooltip_text = ""
		return
	var first_item: Dictionary = {}
	var columns := RunSurfaceModelScript.backpack_columns(items)
	var slots: Array = []
	for row in range(maxi(columns[0].size(), columns[1].size())):
		for column: Array in columns:
			slots.append(column[row] if row < column.size() else {})
	for index in range(slots.size()):
		if (slots[index] as Dictionary).is_empty():
			var space := Control.new()
			space.name = "BackpackColumnSpace%d" % index
			space.mouse_filter = Control.MOUSE_FILTER_IGNORE
			backpack_strip.add_child(space)
			continue
		var item: Dictionary = (slots[index] as Dictionary).duplicate(true)
		if first_item.is_empty():
			first_item = item.duplicate(true)
		var presentation := RunUIViewModel.item_presentation(item)
		var rarity: Dictionary = presentation.get("rarity", {})
		var rarity_color: Color = rarity.get("color", PresentationTheme.color_for_key(&"ui.muted"))
		var slot := Button.new()
		slot.name = "BackpackItem%d" % index
		slot.custom_minimum_size = Vector2(0, 46)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.focus_mode = Control.FOCUS_ALL
		slot.alignment = HORIZONTAL_ALIGNMENT_LEFT
		slot.text = "%s ×%d" % [String(presentation.get("display_name", "未命名物资")), int(presentation.get("quantity", 1))]
		slot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		slot.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		slot.tooltip_text = String(presentation.get("detail_text", "尚未选择物品。"))
		slot.icon = Art24ItemVisualCatalog.texture_for(item)
		slot.expand_icon = true
		slot.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		slot.add_theme_constant_override("icon_max_width", 34)
		slot.add_theme_font_size_override("font_size", 13)
		slot.add_theme_color_override("font_color", rarity_color)
		slot.add_theme_color_override("font_hover_color", rarity_color.lightened(0.08))
		slot.add_theme_color_override("font_focus_color", rarity_color.lightened(0.08))
		slot.add_theme_color_override("font_pressed_color", rarity_color)
		var rarity_border := Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.72)
		slot.add_theme_stylebox_override("normal", _panel_style(Color(0.012, 0.022, 0.026, 0.94), rarity_border, 1))
		slot.add_theme_stylebox_override("hover", _panel_style(Color(0.024, 0.044, 0.048, 0.98), rarity_border.lightened(0.10), 1))
		slot.add_theme_stylebox_override("focus", _panel_style(Color(0.024, 0.044, 0.048, 0.98), PresentationTheme.color_for_key(&"ui.accent"), 2))
		slot.add_theme_stylebox_override("pressed", _panel_style(Color(0.018, 0.034, 0.038, 0.98), rarity_border, 1))
		slot.set_meta("item_instance_id", String(item.get("instance_id", "")))
		slot.set_meta("item_instance_ids", (item.get("instance_ids", []) as Array).duplicate())
		slot.set_meta("item_stack_key", String(item.get("stack_key", "")))
		slot.set_meta("rarity_border_token", StringName(rarity.get("border_token", &"rarity.border.unknown")))
		slot.set_meta("collectible_level", int(presentation.get("collectible_level", 0)))
		var rarity_marker := ColorRect.new()
		rarity_marker.name = "BackpackItemRarityMarker"
		rarity_marker.color = rarity_color
		rarity_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rarity_marker.anchor_bottom = 1.0
		rarity_marker.offset_left = 4.0
		rarity_marker.offset_top = 5.0
		rarity_marker.offset_right = 7.0
		rarity_marker.offset_bottom = -5.0
		rarity_marker.set_meta("rarity_border_token", StringName(rarity.get("border_token", &"rarity.border.unknown")))
		slot.add_child(rarity_marker)
		slot.mouse_entered.connect(_show_backpack_item_detail.bind(item))
		slot.focus_entered.connect(_show_backpack_item_detail.bind(item))
		backpack_strip.add_child(slot)
	if not first_item.is_empty():
		_show_backpack_item_detail(first_item)


func _fit_touch_docket() -> void:
	if not is_instance_valid(docket_panel) or not docket_panel.is_visible_in_tree():
		return
	var needed := docket_panel.get_combined_minimum_size().y
	if not is_equal_approx(docket_panel.size.y, needed):
		docket_panel.size.y = needed


func _reflow_backpack_content_layout() -> void:
	_content_layout_pending = false
	if current_layout_profile.is_empty():
		return
	apply_layout_profile(current_layout_profile)
	# A new objective can be shorter and a changed weapon can reveal its
	# ammunition row even when the screen itself did not resize.
	if docket_panel.visible:
		docket_panel.size.y = docket_panel.get_combined_minimum_size().y
	var geometry := RunSurfaceModelScript.layout_geometry(current_layout_profile)
	var height := maxf(geometry.weapon_rect.size.y, weapon_panel.get_combined_minimum_size().y)
	var top: float = geometry.action_rect.end.y - height
	if not is_equal_approx(weapon_panel.position.y, top) or not is_equal_approx(weapon_panel.size.y, height):
		_set_rect(weapon_panel, Rect2(geometry.protocol_rect.position.x, top, geometry.protocol_rect.size.x, height))
	if not encounter_option_buttons.is_empty():
		_fit_encounter_option_geometry()


func _schedule_content_layout() -> void:
	if not _content_layout_pending:
		_content_layout_pending = true
		call_deferred("_reflow_backpack_content_layout")


func _wrap_text_scroll(label: Label, node_name: String) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = node_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	label.get_parent().add_child(scroll)
	scroll.z_as_relative = label.z_as_relative
	scroll.z_index = label.z_index
	label.reparent(scroll, false)
	label.z_as_relative = true
	label.z_index = 0
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return scroll


func _show_backpack_item_detail(item: Dictionary) -> void:
	if backpack_detail_label == null:
		return
	var presentation := RunUIViewModel.item_presentation(item)
	backpack_detail_label.text = String(presentation.get("detail_text", "尚未选择物品。"))
	backpack_detail_label.tooltip_text = backpack_detail_label.text


func get_hud() -> Hud:
	if not built:
		build()
	return hud


func get_minimap_panel() -> MiniMapPanel:
	if not built:
		build()
	return minimap_panel


func get_overlay_slot() -> Control:
	if not built:
		build()
	return overlay_slot


func get_modal_slot() -> Control:
	if not built:
		build()
	return modal_slot


func get_feedback_slot() -> Control:
	if not built:
		build()
	return feedback_slot


func apply_legacy_modal_style(panel: PanelContainer, theme_key: StringName = &"ui.accent", style_content := true) -> void:
	if panel == null:
		return
	var frame := RunVectorSkin.ALERT_FRAME if theme_key == &"ui.danger" else RunVectorSkin.PANEL
	var panel_style := RunVectorSkin.frame(frame, Art10UISkinKitScript.POPUP_CONTENT_INSETS)
	if panel_style != null:
		panel_style.set_meta("runtime_modal_theme_key", theme_key)
		panel.add_theme_stylebox_override("panel", panel_style)
	else:
		Art10UISkinKitScript.apply_panel(panel, &"deep")
	panel.set_meta("runtime_modal_theme_key", theme_key)
	if style_content:
		_style_modal_children(panel, theme_key)


func _apply_layer_order() -> void:
	_establish_run_layer_roots()
	for root in _run_layer_roots():
		if root == null:
			continue
		var root_name := StringName(root.name)
		if root_name == &"RunRoomViewportRoot":
			root.set_anchors_preset(Control.PRESET_FULL_RECT)
			root.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UILayerContractScript.apply_local_layer(root, 0)
		else:
			UILayerContractScript.configure_root(root, UILayerContractScript.run_root_role(root_name))
		for child in root.get_children():
			UILayerContractScript.apply_local_layer(child, _local_run_layer_for_node(child))


func _establish_run_layer_roots() -> void:
	run_game_stage_root = UILayerContractScript.ensure_root(self, &"RunGameStageRoot", &"gameplay_viewport")
	run_room_viewport_root = UILayerContractScript.ensure_root(run_game_stage_root, &"RunRoomViewportRoot", &"gameplay_viewport")
	run_room_viewport_root.z_as_relative = true
	run_room_viewport_root.z_index = 0
	run_left_info_rail_root = UILayerContractScript.ensure_root(self, &"RunLeftInfoRailRoot", &"content_panel")
	run_top_right_status_root = UILayerContractScript.ensure_root(self, &"RunTopRightStatusRoot", &"status_card")
	run_floating_info_root = UILayerContractScript.ensure_root(self, &"RunFloatingInfoRoot", &"floating_info")
	run_interaction_prompt_root = UILayerContractScript.ensure_root(self, &"RunInteractionPromptRoot", &"floating_info")
	run_action_overlay_root = UILayerContractScript.ensure_root(self, &"RunActionOverlayRoot", &"action_bar")
	run_overlay_root = UILayerContractScript.ensure_root(self, &"RunOverlayRoot", &"overlay")
	run_modal_root = UILayerContractScript.ensure_root(self, &"RunModalRoot", &"modal")

	for child in get_children().duplicate():
		if UILayerContractScript.is_run_root_name(StringName(child.name)):
			continue
		var target_root := _run_target_root_for_node(child)
		if target_root == null:
			continue
		remove_child(child)
		target_root.add_child(child)

	for root_name_variant in UILayerContractScript.RUN_ROOT_ORDER:
		var root_name := StringName(root_name_variant)
		var root := get_node_or_null(String(root_name)) as Control
		if root != null and root.get_parent() == self:
			move_child(root, get_child_count() - 1)


func _run_layer_roots() -> Array:
	return [
		run_game_stage_root,
		run_room_viewport_root,
		run_left_info_rail_root,
		run_top_right_status_root,
		run_floating_info_root,
		run_interaction_prompt_root,
		run_action_overlay_root,
		run_overlay_root,
		run_modal_root,
	]


func _run_target_root_for_node(node: Node) -> Control:
	if node == docket_panel:
		return run_floating_info_root
	if node == weapon_panel:
		return run_floating_info_root
	if node == player_health_hud:
		return run_top_right_status_root
	var target_name := UILayerContractScript.run_root_for_node(node)
	match target_name:
		&"RunRoomViewportRoot":
			return run_room_viewport_root
		&"RunLeftInfoRailRoot":
			return run_left_info_rail_root
		&"RunTopRightStatusRoot":
			return run_top_right_status_root
		&"RunFloatingInfoRoot":
			return run_floating_info_root
		&"RunInteractionPromptRoot":
			return run_interaction_prompt_root
		&"RunActionOverlayRoot":
			return run_action_overlay_root
		&"RunOverlayRoot":
			return run_overlay_root
		&"RunModalRoot":
			return run_modal_root
		_:
			return run_room_viewport_root


func _local_run_layer_for_node(node: Node) -> int:
	var node_name := String(node.name)
	if node_name.find("BackgroundFill") >= 0:
		return 0
	if node_name.find("PlayerSprite") >= 0:
		return 4
	if node_name.find("MiniMap") >= 0:
		return 5
	if node_name.find("SignalPanel") >= 0 or node_name.find("GameAreaFill") >= 0:
		return 1
	if node_name.find("Glow") >= 0 or node_name.find("Softener") >= 0:
		return 2
	if node_name.find("Mask") >= 0 or node_name.find("Backdrop") >= 0 or node_name.find("Rail") >= 0 or node_name.find("Surface") >= 0 or node_name.find("Pocket") >= 0 or node_name.find("Slot") >= 0:
		return 0
	if node is Label or node is Button or node is Container or node in [player_health_hud, pressure_icon, mine_risk_icon]:
		return 4
	return 1


func _set_layer(item: Variant, layer: int) -> void:
	if not (item is CanvasItem):
		return
	var canvas_item := item as CanvasItem
	canvas_item.z_as_relative = false
	canvas_item.z_index = layer


func apply_legacy_button_style(button: Button, tone: StringName = &"secondary") -> void:
	if button == null:
		return
	_apply_runtime_modal_button_style(button, tone)


func _add_panel(node_name: String, color: Color, border_color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style(color, border_color, 1))
	Art10UISkinKitScript.apply_panel(panel, &"surface")
	add_child(panel)
	return panel


func _add_color_layer(node_name: String, color: Color) -> ColorRect:
	var layer := ColorRect.new()
	layer.name = node_name
	layer.color = color
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	return layer


func _add_label(node_name: String, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = true
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	Art10UISkinKitScript.apply_label(label, font_size, color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func _add_texture_rect_from_ref(node_name: String, asset_ref: Dictionary, alpha: float = 1.0) -> TextureRect:
	var texture_rect := TextureRect.new()
	texture_rect.name = node_name
	texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	texture_rect.modulate = Color(1.0, 1.0, 1.0, alpha)
	_apply_texture_ref(texture_rect, asset_ref, alpha)
	add_child(texture_rect)
	return texture_rect


func _add_vector_frame(node_name: String, texture: Texture2D) -> NinePatchRect:
	var frame := NinePatchRect.new()
	frame.name = node_name
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture = texture
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_patch_margin(side, int(RunVectorSkin.FRAME_SLICE))
	add_child(frame)
	return frame


func _add_vector_icon(node_name: String, texture: Texture2D) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = node_name
	icon.texture = texture
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)
	return icon


func _apply_texture_ref(texture_rect: TextureRect, asset_ref: Dictionary, alpha: float = 1.0) -> void:
	if texture_rect == null:
		return
	var texture := Art09ManifestAssetMappingScript.resolve_texture(asset_ref)
	if texture != null:
		texture_rect.texture = texture
	texture_rect.modulate = Color(1.0, 1.0, 1.0, alpha)


func _room_background_ref(room_type: StringName) -> Dictionary:
	var visual := PresentationMapping.room_visual_from_snapshot({"current_room": room_type})
	return Art09ManifestAssetMappingScript.asset_ref(
		StringName(visual.get("background_asset_id", &"room.background.normal")),
		&"room.background.normal",
		&"room_background",
		room_type
	)


func _add_action_button(action_id: StringName, label: String, callback: Callable) -> void:
	var button := Art10UISkinKitScript.make_bottom_key_button(label, _key_label_for_action(action_id))
	button.name = "RunAction_%s" % String(action_id)
	button.add_to_group(&"run_popup_exclusion")
	button.text = "%s %s" % [_key_label_for_action(action_id), _short_action_label(action_id, label)]
	# The parent hotbar owns width. A per-button 82 px minimum forced seven
	# children to overflow the UE-scaled 480 px strip at 1280x720.
	button.custom_minimum_size = Vector2(0, 28)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(callback)
	button.mouse_entered.connect(_show_action_guidance.bind(action_id))
	button.mouse_exited.connect(_restore_action_guidance.bind(action_id))
	button.focus_entered.connect(_show_action_guidance.bind(action_id))
	button.focus_exited.connect(_restore_action_guidance.bind(action_id))
	button.add_theme_font_size_override("font_size", 13)
	var copy := Label.new()
	copy.name = "ActionCopy"
	copy.set_anchors_preset(Control.PRESET_FULL_RECT)
	copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	copy.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_theme_font_size_override("font_size", 13)
	copy.add_theme_color_override("font_color", Color(0.98, 0.91, 0.70, 1.0))
	copy.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.88))
	copy.add_theme_constant_override("outline_size", 2)
	button.add_child(copy)
	# Native Button text is the production rendering path. Keep ActionCopy as
	# a compatibility child for older theme variants, but avoid double copy.
	copy.visible = false
	_apply_action_button_style(button, &"secondary", true)
	_apply_key_prompt_icon(button, action_id)
	# Context actions stay together on the left, utility shortcuts on the right.
	var place := Control.new()
	place.name = "%sSlot" % button.name
	place.size_flags_horizontal = Control.SIZE_FILL
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_bar.add_child(place)
	place.add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.resized.connect(_fit_action_caption.bind(button))
	action_buttons[action_id] = button


func _apply_key_prompt_icon(button: Button, action_id: StringName) -> void:
	const icons := {
		&"extract": RunVectorSkin.ROUTE, &"map": RunVectorSkin.MAP,
		&"inventory": RunVectorSkin.BAG, &"combat": RunVectorSkin.WEAPON_ICONS[&"axe"],
		&"pause": preload("res://assets/ui/salvage_skin/settings.png"),
		&"interact": preload("res://assets/ui/salvage_skin/contract.png"),
		&"ground_loot": preload("res://assets/ui/salvage_skin/chest.png")
	}
	var icon: Texture2D = icons.get(action_id)
	if action_id == &"combat" and weapon_panel != null and weapon_panel.weapon_icon != null:
		icon = weapon_panel.weapon_icon.texture
	var icon_width := 28 if ui_scale_factor <= 1.25 else 30
	if button.icon != icon or not button.expand_icon or button.get_theme_constant(&"icon_max_width") != icon_width:
		RunVectorSkin.set_icon(button, icon, icon_width)
	_fit_action_caption(button)


func _fit_action_caption(button: Button) -> void:
	if button.size.x <= 0.0:
		return
	var available := button.size.x - button.get_theme_stylebox(&"normal").get_minimum_size().x
	if button.icon != null:
		available -= button.get_theme_constant(&"icon_max_width") + button.get_theme_constant(&"h_separation")
	var font := button.get_theme_font(&"font")
	var desired := mini(21, Art10UISkinKitScript.scaled_font_size(17, ui_scale_factor))
	var layout_key := [button.text, available, desired]
	if button.get_meta(&"action_caption_layout", []) == layout_key and button.get_meta(&"action_caption_size", 0) == button.get_theme_font_size(&"font_size"):
		return
	button.set_meta(&"action_caption_layout", layout_key)
	var widest := 1.0
	for line in button.text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, desired).x)
	var fitted := clampi(floori(desired * maxf(1.0, available - 2.0) / widest), 13, desired)
	button.set_meta(&"action_caption_size", fitted)
	button.add_theme_font_size_override(&"font_size", fitted)


func _add_slot(node_name: String) -> Control:
	var slot := Control.new()
	slot.name = node_name
	# Slot size is assigned once by apply_layout().  Full-rect anchors plus the
	# explicit width/height offsets doubled the logical canvas and pushed simple
	# centered overlays (notably the tutorial) off the lower-right viewport.
	slot.set_anchors_preset(Control.PRESET_TOP_LEFT)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(slot)
	return slot


func _apply_actions(actions: Variant) -> void:
	action_guidance_data.clear()
	if not (actions is Array):
		_restore_default_action_guidance()
		_refresh_action_button_visibility()
		return
	var ordered_index := 0
	for action in actions:
		if not (action is Dictionary):
			continue
		var action_data: Dictionary = action
		var action_id := StringName(action_data.get("id", &""))
		if not action_buttons.has(action_id):
			continue
		var button: Button = action_buttons[action_id]
		var display_text := _action_button_text(action_id, String(action_data.get("label", "")))
		button.text = display_text
		var action_copy := button.get_node_or_null("ActionCopy") as Label
		if action_copy != null:
			action_copy.text = display_text
			action_copy.visible = false
		var enabled := bool(action_data.get("enabled", true))
		var is_primary := bool(action_data.get("is_primary", false)) and enabled
		action_guidance_data[action_id] = action_data.duplicate(true)
		button.disabled = not enabled
		button.set_meta("context_rank", int(action_data.get("context_rank", ordered_index)))
		button.set_meta("context_primary", is_primary)
		button.tooltip_text = _action_guidance_text(action_data)
		var tone := StringName(action_data.get("tone", &"secondary"))
		button.set_meta("context_tone", tone)
		var visual_tone := &"danger" if is_primary and tone == &"danger" else (&"primary" if is_primary else tone)
		_apply_action_button_style(button, visual_tone, enabled)
		button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
		_apply_key_prompt_icon(button, action_id)
		ordered_index += 1
	_refresh_action_button_visibility()
	if active_guidance_action != "":
		var active_button := action_buttons.get(active_guidance_action) as Button
		if active_button == null or active_button.disabled:
			active_guidance_action = &""
	_refresh_active_action_guidance()


func _refresh_action_button_visibility() -> void:
	var shown := 0
	for action_id: StringName in action_buttons:
		var button: Button = action_buttons[action_id]
		var data: Dictionary = action_guidance_data.get(action_id, {})
		button.visible = action_id in [&"inventory", &"map", &"pause"] or (data.get("enabled", false) and not data.get("shares_extract", false))
		button.clip_text = true
		var slot := button.get_parent() as Control
		slot.visible = button.visible
		if button.visible:
			shown += 1
	# Keep the utility keys fixed when entering or leaving pickup range.
	var usable := maxf(0, action_bar.size.x - 5.0 * shown)
	var shortcut_width := floorf(minf(121.0 + 36.0 * (ui_scale_factor - 1.0), usable / maxf(1, shown)))
	var command_width := floorf(minf(156.0 + 54.0 * (ui_scale_factor - 1.0), (usable - shortcut_width * 3.0) / maxf(1, shown - 3)))
	for id: StringName in action_buttons:
		var slot := action_buttons[id].get_parent() as Control
		slot.custom_minimum_size.x = shortcut_width if id in [&"inventory", &"map", &"pause"] else command_width


func _action_button_text(action_id: StringName, fallback: String) -> String:
	var key_label := _key_label_for_action(action_id)
	if action_id == &"combat" and key_label == "鼠标左键":
		key_label = "左键"
	var label := _short_action_label(action_id, fallback)
	return "%s %s" % [key_label, label] if not key_label.is_empty() else label


func blocks_world_pointer(viewport_position: Vector2) -> bool:
	if _touch_hud and left_rail_art != null and left_rail_art.is_visible_in_tree() and left_rail_art.get_global_rect().has_point(viewport_position):
		return true
	# These surfaces can overlap the room plate while remaining presentation
	# overlays. Treat their visible pixels as UI so a click cannot attack an
	# obscured target underneath.
	for control in [
		left_backdrop,
		status_card_art,
		weapon_panel,
		weapon_panel.info_card,
		bottom_backdrop,
		bottom_overlay_art,
		mine_risk_tag_art,
		encounter_backdrop,
		command_feedback_art,
		command_feedback_scroll,
		room_description_scroll,
	] + action_buttons.values():
		if (
			control != null
			and is_instance_valid(control)
			and control.is_visible_in_tree()
			and control.get_global_rect().has_point(viewport_position)
		):
			return true
	return false


func _show_action_guidance(action_id: StringName) -> void:
	var action_data := _dict_variant(action_guidance_data.get(action_id, {}))
	if action_data.is_empty() or action_hint_label == null:
		return
	active_guidance_action = action_id
	action_hint_label.text = _action_guidance_text(action_data)
	action_hint_label.visible = false


func _restore_action_guidance(action_id: StringName) -> void:
	var button := action_buttons.get(action_id) as Button
	if button != null and (button.has_focus() or button.is_hovered()):
		return
	if active_guidance_action == action_id:
		active_guidance_action = &""
		_restore_default_action_guidance()


func _refresh_active_action_guidance() -> void:
	if active_guidance_action == &"" or not action_guidance_data.has(active_guidance_action):
		active_guidance_action = &""
		_restore_default_action_guidance()
		return
	_show_action_guidance(active_guidance_action)


func _restore_default_action_guidance() -> void:
	if action_hint_label == null:
		return
	action_hint_label.text = default_action_guidance
	action_hint_label.visible = false


func _action_guidance_text(action_data: Dictionary) -> String:
	var action_id := StringName(action_data.get("id", &""))
	var label := _short_action_label(action_id, String(action_data.get("label", "行动"))).strip_edges()
	var key_label := _key_label_for_action(action_id)
	var prefix := "%s %s" % [key_label, label] if not key_label.is_empty() else label
	var description := String(action_data.get("description", "")).strip_edges()
	var disabled_reason := String(action_data.get("disabled_reason", "")).strip_edges()
	var enabled := bool(action_data.get("enabled", true))
	var detail := description
	if not enabled and not disabled_reason.is_empty():
		if detail.is_empty() or detail == disabled_reason:
			detail = "暂不可用：%s" % disabled_reason
		else:
			detail = "%s；暂不可用：%s" % [detail, disabled_reason]
	if detail.is_empty():
		detail = "当前没有补充说明。"
	if action_id == &"combat":
		var keyboard := SemanticActionHintScript.DEVICE_KEYBOARD_MOUSE
		detail += "\n%s 跳跃 · 按住 %s 加速" % [
			SemanticActionHintScript.display_label(&"jump", keyboard),
			SemanticActionHintScript.display_label(&"sprint", keyboard),
		]
	# Cache only the sanitised string. Key changes, remapping and disabled
	# reasons all reach raw_text. One entry per action, never per cooldown.
	var raw_text := "%s：%s" % [prefix, detail]
	var memo: Dictionary = _guidance_by_action.get(action_id, {})
	if memo.get("raw") == raw_text:
		return memo["value"]
	var display := Art10UISkinKitScript.sanitize_player_copy(raw_text).strip_edges()
	_guidance_by_action[action_id] = {"raw":raw_text, "value":display}
	return display


func _key_label_for_action(action_id: StringName) -> String:
	var input_action := _input_action_for_surface_action(action_id)
	if input_action == &"":
		return ""
	return SemanticActionHintScript.current_binding_label(input_action)


func _input_action_for_surface_action(action_id: StringName) -> StringName:
	match action_id:
		&"interact":
			return &"interact"
		&"inventory":
			return &"open_inventory"
		&"ground_loot":
			return &"open_ground_loot"
		&"map":
			return &"open_map"
		&"combat":
			return &"attack"
		&"extract":
			return &"request_extract"
		&"pause":
			return &"pause"
		_:
			return &""


func _default_action_hint_text() -> String:
	var parts: Array[String] = []
	for fixture in [
		{"action_id": &"interact", "label": "交互"},
		{"action_id": &"open_inventory", "label": "背包"},
		{"action_id": &"open_ground_loot", "label": "拾取"},
		{"action_id": &"open_map", "label": "地图"},
		{"action_id": &"attack", "label": "攻击"},
		{"action_id": &"pause", "label": "菜单"},
	]:
		var key_label := SemanticActionHintScript.current_binding_label(StringName(fixture["action_id"]))
		parts.append(
			"%s %s" % [key_label, String(fixture["label"])]
			if not key_label.is_empty()
			else String(fixture["label"])
		)
	return "  ".join(parts)


func _short_action_label(action_id: StringName, fallback: String) -> String:
	match action_id:
		&"interact":
			return fallback
		&"inventory":
			return "背包"
		&"ground_loot":
			return "拾取"
		&"map":
			return "地图"
		&"combat":
			return "攻击"
		&"extract":
			return fallback
		&"pause":
			return "菜单"
		_:
			return fallback


func _apply_encounter_section(section_variant: Variant) -> void:
	var section := _dict_variant(section_variant)
	encounter_title_label.text = _compact_line(String(section.get("title", "事件行动")), 10)
	encounter_body_label.text = _compact_line(String(section.get("body", "当前没有可处理的目标。")), 22)
	encounter_result_label.text = "结果  %s" % _compact_line(String(section.get("result_summary", "暂无结果。")), 18)
	_clear_encounter_option_buttons()
	# Event decisions have one player-facing route: approach the world marker,
	# open its focused modal, then submit through RunScene/CommandBus. Keeping
	# these options in the steady HUD duplicated that route (including "leave")
	# and allowed the strip to compete with the world-context card.
	if _encounter_uses_event_modal(section):
		encounter_backdrop.visible = false
		encounter_options_box.visible = false
		return
	var options := _array_variant(section.get("options", []))
	for option_variant in options:
		if not (option_variant is Dictionary):
			continue
		var option: Dictionary = option_variant
		var option_id := StringName(option.get("id", &""))
		if REDUNDANT_ENCOUNTER_OPTION_IDS.has(option_id):
			continue
		var button := Button.new()
		var disabled := bool(option.get("disabled", false))
		var requires_confirm := bool(option.get("requires_confirm", false))
		var title := _encounter_option_title(option_id, String(option.get("title", String(option_id))))
		button.name = "RunEncounterOption_%s" % String(option_id)
		button.text = "%s%s" % [_compact_line(title, 9), "  确认" if requires_confirm else ""]
		button.custom_minimum_size = Vector2(0, 28)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_ALL
		button.disabled = disabled
		# The default project tooltip has no reliable backing panel and visually
		# floats over the room. Keep the full copy as data for a future detail
		# view, but make the in-run action a bounded, readable control.
		button.tooltip_text = ""
		button.set_meta(&"art24_detail_copy", _encounter_option_tooltip(option))
		button.add_theme_font_size_override("font_size", 13)
		Art10UISkinKitScript.apply_button(button, &"primary" if not disabled else &"secondary", 13, &"key")
		if not disabled:
			var payload := _dict_variant(option.get("command_payload", {}))
			button.pressed.connect(_on_encounter_option_pressed.bind(option_id, payload))
		encounter_options_box.add_child(button)
		encounter_option_buttons.append(button)
	encounter_options_box.columns = clampi(encounter_option_buttons.size(), 1, 3)
	encounter_backdrop.visible = not encounter_option_buttons.is_empty()
	encounter_options_box.visible = not encounter_option_buttons.is_empty()


func _encounter_uses_event_modal(section: Dictionary) -> bool:
	var encounter_type := StringName(section.get("encounter_type", &"none"))
	if encounter_type in EVENT_MODAL_ENCOUNTER_TYPES:
		return true
	for raw_tag in _array_variant(section.get("encounter_tags", [])):
		if StringName(raw_tag) == &"event_like":
			return true
	return false


func _encounter_option_title(option_id: StringName, fallback: String) -> String:
	match option_id:
		&"sell_best_item":
			return "出售背包物资"
		&"confirm_high_value_sale":
			return "出售贵重物"
		&"buy_treatment":
			return "购买治疗"
		&"buy_info":
			return "购买路线情报"
		&"bet_small":
			return "押注黑币"
		&"offer_hp":
			return "献祭生命"
		&"disarm":
			return "尝试解除机关"
		&"leave":
			return "离开当前遭遇"
	return fallback


func _encounter_option_tooltip(option: Dictionary) -> String:
	var summary := String(option.get("summary", ""))
	var disabled := bool(option.get("disabled", false))
	if disabled:
		var reason := String(option.get("disabled_reason", ""))
		if reason != "":
			return "%s\n禁用：%s" % [summary, reason]
	return summary


func _on_encounter_option_pressed(option_id: StringName, command_payload: Dictionary) -> void:
	if option_id == &"" or not command_payload.has("option_id"):
		return
	encounter_option_selected.emit(option_id, command_payload.duplicate(true))


func _clear_encounter_option_buttons() -> void:
	for child in encounter_options_box.get_children():
		encounter_options_box.remove_child(child)
		child.queue_free()
	encounter_option_buttons.clear()


func _apply_art10_text_refresh() -> void:
	for label in [
		scanner_title_label,
		scanner_summary_label,
		scanner_legend_label,
		scanner_detail_label,
		backpack_detail_label,
		backpack_capacity_label,
		room_title_label,
		room_body_label,
		objective_label,
		player_tag_label,
		encounter_title_label,
		encounter_body_label,
		encounter_result_label,
		resource_label,
		right_title_label,
		right_body_label,
		event_label,
		reward_label,
		command_feedback_label,
		layout_label,
		action_hint_label,
	]:
		if label is Label:
			Art10UISkinKitScript.apply_label_token(label, &"hud_small", &"text")
			label.add_theme_font_size_override(
				"font_size",
				Art10UISkinKitScript.scaled_font_size(
					Art10UISkinKitScript.font_size(&"hud_small"),
					ui_scale_factor
				)
			)
			label.clip_text = true
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for title_label in [scanner_title_label, room_title_label, encounter_title_label, right_title_label]:
		if title_label is Label:
			Art10UISkinKitScript.apply_composition_label(
				title_label,
				&"status",
				Art10UISkinKitScript.scaled_font_size(
					Art10UISkinKitScript.font_size(&"hud"),
					ui_scale_factor
				),
				Art10UISkinKitScript.color(&"accent")
			)
			title_label.clip_text = true
			title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if mine_risk_label is Label:
		Art10UISkinKitScript.apply_composition_label(
			mine_risk_label,
			&"status",
			Art10UISkinKitScript.scaled_font_size(16, ui_scale_factor),
			Color(0.91, 0.87, 0.78, 1.0)
		)
		mine_risk_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		mine_risk_label.clip_text = false
		mine_risk_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	for pixel_label: Label in [scanner_title_label, scanner_legend_label, mine_risk_label]:
		Art10UISkinKitScript.apply_player_ui_font(pixel_label, &"display")
	if command_feedback_label is Label:
		command_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		command_feedback_label.clip_text = false
		command_feedback_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		command_feedback_label.size = Vector2(command_feedback_label.size.x, maxf(22.0, command_feedback_label.get_combined_minimum_size().y))
	if action_hint_label is Label:
		action_hint_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		action_hint_label.clip_text = true
		action_hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		action_hint_label.size = Vector2(action_hint_label.size.x, maxf(22.0, action_hint_label.get_combined_minimum_size().y))
	if backpack_detail_label is Label:
		backpack_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		backpack_detail_label.max_lines_visible = 3
		backpack_detail_label.clip_text = true
	for left_label in [scanner_summary_label, scanner_legend_label, scanner_detail_label, resource_label]:
		if left_label is Label:
			left_label.clip_text = true
			left_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for action_id in action_buttons.keys():
		var action_button := action_buttons[action_id] as Button
		action_button.custom_minimum_size = Vector2(
			0.0,
			Art10UISkinKitScript.scaled_control_minimum(
				Vector2(0.0, 30.0),
				minf(ui_scale_factor, 1.25)
			).y
		)
		var tone := StringName(action_button.get_meta("context_tone", &"secondary"))
		var is_primary := bool(action_button.get_meta("context_primary", false)) and not action_button.disabled
		var visual_tone := &"danger" if is_primary and tone == &"danger" else (&"primary" if is_primary else tone)
		_apply_action_button_style(action_button, visual_tone, not action_button.disabled)
		action_button.focus_mode = Control.FOCUS_NONE if action_button.disabled else Control.FOCUS_ALL
		_apply_key_prompt_icon(action_button, StringName(action_id))
	for button in encounter_option_buttons:
		Art10UISkinKitScript.apply_transparent_button(
			button,
			&"primary" if button != null and not button.disabled else &"secondary",
			Art10UISkinKitScript.scaled_font_size(13, ui_scale_factor),
			&"key",
			0
		)
	_fit_encounter_option_geometry()


func _fit_encounter_option_geometry() -> void:
	if encounter_backdrop == null or encounter_options_box == null:
		return
	var panel_rect := encounter_option_base_rect
	if panel_rect.size.x <= 0.0 or panel_rect.size.y <= 0.0:
		return
	if encounter_option_buttons.is_empty():
		_set_rect(encounter_backdrop, panel_rect)
		_set_rect(
			encounter_options_box,
			Rect2(panel_rect.position + Vector2(5.0, 5.0), panel_rect.size - Vector2(10.0, 10.0))
		)
		return
	var columns := maxi(1, encounter_options_box.columns)
	var rows := ceili(float(encounter_option_buttons.size()) / float(columns))
	var row_height := 0.0
	for button in encounter_option_buttons:
		if button == null:
			continue
		row_height = maxf(
			row_height,
			maxf(button.custom_minimum_size.y, button.get_combined_minimum_size().y)
		)
	var vertical_separation := float(encounter_options_box.get_theme_constant("v_separation"))
	var required_height := 10.0 + float(rows) * row_height + float(maxi(0, rows - 1)) * vertical_separation
	if required_height > panel_rect.size.y:
		var preserved_bottom := panel_rect.end.y
		panel_rect.size.y = required_height
		panel_rect.position.y = preserved_bottom - required_height
	_set_rect(encounter_backdrop, panel_rect)
	_set_rect(
		encounter_options_box,
		Rect2(panel_rect.position + Vector2(5.0, 5.0), panel_rect.size - Vector2(10.0, 10.0))
	)


func _array_variant(raw: Variant) -> Array:
	if raw is Array:
		return (raw as Array).duplicate(true)
	return []


func _dict_variant(raw: Variant) -> Dictionary:
	if raw is Dictionary:
		return (raw as Dictionary).duplicate(true)
	return {}


func _panel_style(color: Color, border_color: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border_color
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	return style


func _interior_band_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	# The authored rail already supplies the only complete frame. Interior
	# sections are quiet tonal bands so they cannot read as stacked plastic
	# panels or put another outline through their headings.
	style.border_width_left = 0
	style.border_width_top = 0
	style.border_width_right = 0
	style.border_width_bottom = 0
	return style


func _apply_action_button_style(button: Button, tone: StringName, enabled: bool) -> void:
	var primary := enabled and bool(button.get_meta(&"context_primary", false))
	var appearance := [tone, enabled, primary, ui_scale_factor]
	if button.get_meta(&"applied_action_style", []) == appearance:
		return
	button.set_meta(&"applied_action_style", appearance)
	Art10UISkinKitScript.apply_player_ui_font(button, &"display")
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	button.add_theme_constant_override(&"h_separation", 4)
	button.add_theme_constant_override(&"outline_size", 0)
	if button.name == &"RunAction_extract" and not primary and tone == &"danger":
		Desk.danger_button(button)
	else:
		Desk.button_face(button, false, primary)
	button.modulate = Color.WHITE


func _apply_runtime_modal_button_style(button: Button, tone: StringName) -> void:
	var visual_tone := &"danger" if tone == &"danger" else (&"primary" if tone == &"primary" else &"secondary")
	Art10UISkinKitScript.apply_button(
		button,
		visual_tone,
		Art10UISkinKitScript.scaled_font_size(13, ui_scale_factor),
		&"button",
		&"display"
	)
	var normal := visual_tone if visual_tone != &"secondary" else &"normal"
	RunVectorSkin.apply_button(button, Vector4(12, 5, 12, 5), normal)
	button.clip_text = false
	button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	var semantic_key := _runtime_modal_theme_key_for(button)
	if visual_tone == &"danger":
		semantic_key = &"ui.danger"
	var semantic_color := PresentationTheme.color_for_key(
		semantic_key,
		PresentationTheme.color_for_key(&"ui.accent")
	)
	if visual_tone != &"secondary":
		button.add_theme_color_override("font_color", semantic_color.lightened(0.12))
		button.add_theme_color_override("font_pressed_color", semantic_color)
	button.add_theme_color_override("font_hover_color", semantic_color.lightened(0.20))
	button.add_theme_color_override("font_focus_color", semantic_color.lightened(0.20))
	button.set_meta("runtime_modal_button_tone", visual_tone)


func _runtime_modal_theme_key_for(node: Node) -> StringName:
	var current := node
	while current != null:
		if current.has_meta("runtime_modal_theme_key"):
			return StringName(current.get_meta("runtime_modal_theme_key", &"ui.accent"))
		current = current.get_parent()
	return &"ui.accent"


func _style_modal_children(node: Node, theme_key: StringName) -> void:
	if node is Label:
		var label := node as Label
		var title_like := (
			String(label.name).to_lower().contains("title")
			or label.get_theme_font_size("font_size") >= 18
		)
		var label_color := PresentationTheme.color_for_key(
			theme_key,
			PresentationTheme.color_for_key(&"ui.accent")
		) if title_like else PresentationTheme.text_color()
		Art10UISkinKitScript.apply_composition_label(
			label,
			&"title" if title_like else &"body",
			label.get_theme_font_size("font_size"),
			label_color
		)
	elif node is Button:
		var button := node as Button
		_apply_runtime_modal_button_style(button, &"secondary")
	for child in node.get_children():
		_style_modal_children(child, theme_key)


func _lines_text(lines: Variant, fallback: String, max_lines: int = 4, max_chars: int = 24) -> String:
	if not (lines is Array):
		return fallback
	var typed_lines: Array = lines
	if typed_lines.is_empty():
		return fallback
	var text := ""
	var visible_count: int = mini(typed_lines.size(), max_lines)
	for index in range(visible_count):
		if index > 0:
			text += "\n"
		text += _shorten_copy(String(typed_lines[index]), max_chars)
	if typed_lines.size() > visible_count:
		text += "\n更多已收起"
	return Art10UISkinKitScript.sanitize_player_copy(text)


func _shorten_copy(text: String, max_chars: int) -> String:
	return Art10UISkinKitScript.short_summary(text, max_chars)


func _compact_line(text: String, max_chars: int) -> String:
	return Art10UISkinKitScript.short_summary(text, max_chars)


func _feedback_copy(text: String) -> String:
	var copy := Art10UISkinKitScript.sanitize_player_copy(text).strip_edges()
	if copy in ["已确认", "已确认。", "操作已确认", "操作已确认。", "操作已完成", "操作已完成。", "待命"]:
		return ""
	return copy


func _player_action_hint(raw_hint: String, actions_variant: Variant) -> String:
	if actions_variant is Array:
		for raw_action in actions_variant as Array:
			if not (raw_action is Dictionary):
				continue
			var action := raw_action as Dictionary
			if not bool(action.get("enabled", false)):
				continue
			return Art10UISkinKitScript.sanitize_player_copy(_action_guidance_text(action)).strip_edges()
	return Art10UISkinKitScript.sanitize_player_copy(raw_hint).strip_edges()


func _threat_copy(model: Dictionary) -> String:
	return "威胁\n协议 %s | 压力 %s/100\n%s" % [
		model.get("protocol_level", "--"),
		model.get("pressure", "--"),
		_compact_line(String(model.get("danger_label", "--")), 12),
	]


func _resource_copy(model: Dictionary) -> String:
	return String(model.get("resource_summary", "生命 --/-- | 作业强度 -- | 待结算黑币 -- | 安全金币 --"))


func _resource_lines(text: String) -> String:
	var parts := text.split(" | ", false)
	if parts.size() >= 4:
		return "生命 %s    强度 %s\n黑币 %s    金币 %s" % [
			_compact_stat_token(_resource_field_value(parts[0])),
			_compact_stat_token(_resource_field_value(parts[1])),
			_compact_stat_token(_resource_field_value(parts[2])),
			_compact_stat_token(_resource_field_value(parts[3])),
		]
	if text.strip_edges() == "":
		return "生命 --/--    战力 --\n待结算 --    安全收益 --"
	return text.replace(" | ", "\n")


func _resource_field_value(field: String) -> String:
	var separator := field.find(" ")
	if separator < 0:
		return field.strip_edges()
	return field.substr(separator + 1).strip_edges()


func _compact_stat_token(token: String) -> String:
	if token.contains("/"):
		var ratio := token.split("/", false, 1)
		if ratio.size() == 2:
			return "%s/%s" % [_compact_stat_number(ratio[0]), _compact_stat_number(ratio[1])]
	return _compact_stat_number(token)


func _compact_stat_number(token: String) -> String:
	var normalized := token.strip_edges()
	if not normalized.is_valid_int():
		return normalized
	var value := normalized.to_int()
	var magnitude := absi(value)
	if magnitude < 10000:
		return str(value)
	var divisor := 100000000.0 if magnitude >= 100000000 else 10000.0
	var suffix := "亿" if magnitude >= 100000000 else "万"
	var compact := "%.1f" % (float(value) / divisor)
	if compact.ends_with(".0"):
		compact = compact.left(-2)
	return compact + suffix


func _apply_ue_readability_tokens(profile: Dictionary = {}) -> void:
	var is_low := bool(profile.get("is_low_resolution", false))
	var is_high := bool(profile.get("is_high_resolution", false))
	for label in [scanner_legend_label, scanner_detail_label, event_label]:
		if label is Label:
			label.clip_text = false
			label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# The shared status style reapplies ellipsis during gameplay refreshes.
	# Both protocol strings have measured, single-line space in this frame.
	for label: Label in [right_title_label, right_body_label]:
		label.clip_text = false
		label.max_lines_visible = 1
		label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
	resource_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	resource_label.clip_text = true
	resource_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var body_size := Art10UISkinKitScript.scaled_font_size(
		13 if is_low else (16 if is_high else 14),
		ui_scale_factor
	)
	for label in [scanner_legend_label, scanner_detail_label, backpack_capacity_label, right_body_label]:
		label.add_theme_font_size_override("font_size", body_size)
		label.add_theme_constant_override(
			"line_spacing",
			maxi(2, int(round(float(2 if is_low else 3) * ui_scale_factor)))
		)
		label.add_theme_color_override("font_color", Color(0.91, 0.94, 0.88, 1.0))
	resource_label.add_theme_font_size_override(
		"font_size",
		Art10UISkinKitScript.scaled_font_size(13 if is_low else (15 if is_high else 13), ui_scale_factor)
	)
	resource_label.add_theme_constant_override("line_spacing", 1)
	resource_label.add_theme_color_override("font_color", Color(0.91, 0.94, 0.88, 1.0))
	mine_risk_label.add_theme_font_size_override(
		"font_size",
		Art10UISkinKitScript.scaled_font_size(15 if is_low else (18 if is_high else 16), ui_scale_factor)
	)
	mine_risk_label.add_theme_color_override("font_color", ScanCell.count_color(int(mine_risk_label.get_meta("adjacent_mine_count", -1))))
	room_title_label.add_theme_font_size_override("font_size", Art10UISkinKitScript.scaled_font_size(12, ui_scale_factor))
	room_title_label.custom_minimum_size.y = room_title_label.get_line_height() + 3.0
	docket_progress.add_theme_font_size_override("font_size", Art10UISkinKitScript.scaled_font_size(16, ui_scale_factor))
	room_action.add_theme_font_size_override("font_size", Art10UISkinKitScript.scaled_font_size(14, ui_scale_factor))
	scanner_title_label.add_theme_font_size_override(
		"font_size",
		Art10UISkinKitScript.scaled_font_size(16 if is_low else (20 if is_high else 18), ui_scale_factor)
	)
	scanner_title_label.add_theme_color_override("font_color", Color(0.92, 0.82, 0.61))
	right_title_label.add_theme_font_size_override(
		"font_size",
		Art10UISkinKitScript.scaled_font_size(16 if is_low else (20 if is_high else 18), ui_scale_factor)
	)
	event_label.add_theme_font_size_override(
		"font_size",
		Art10UISkinKitScript.scaled_font_size(12 if is_low else 13, ui_scale_factor)
	)
	event_label.add_theme_color_override("font_color", Color(0.82, 0.90, 0.82, 1.0))
	for button: Button in action_buttons.values():
		_fit_action_caption(button)


func _protocol_level_ref(level: int) -> Dictionary:
	var safe_level := clampi(level, 1, 5)
	var state := StringName("level_%d" % safe_level)
	return Art09ManifestAssetMappingScript.asset_ref(
		StringName("%s%d" % [PROTOCOL_LEVEL_ASSET_PREFIX, safe_level]),
		PROTOCOL_LEVEL_FALLBACK_ASSET,
		&"protocol_panel",
		state
	)


func _update_protocol_presentation(level_value: Variant, pressure_value: Variant) -> void:
	current_protocol_level = clampi(int(level_value), 1, 5)
	current_protocol_pressure = clampf(float(pressure_value), 0.0, PROTOCOL_PRESSURE_MAX)
	if protocol_level_plate != null:
		_apply_texture_ref(protocol_level_plate, _protocol_level_ref(current_protocol_level), 0.48)
	var pressure_color := _protocol_level_color(current_protocol_level)
	if protocol_pressure_fill != null:
		protocol_pressure_fill.color = pressure_color
	if right_title_label != null:
		right_title_label.text = "协议 %d" % current_protocol_level
		right_title_label.add_theme_color_override("font_color", pressure_color.lerp(Color.WHITE, 0.24))
	if right_body_label != null:
		right_body_label.text = "压力  %d/100" % int(current_protocol_pressure)
	if pressure_icon != null:
		pressure_icon.texture = RunVectorSkin.ALERT if current_protocol_level <= 2 else RunVectorSkin.PRESSURE
	if protocol_pressure_track != null and protocol_pressure_fill != null:
		_set_rect(
			protocol_pressure_fill,
			Rect2(
				protocol_pressure_track.position,
				Vector2(protocol_pressure_track.size.x * current_protocol_pressure / PROTOCOL_PRESSURE_MAX, protocol_pressure_track.size.y)
			)
		)
	if protocol_glow_layer != null:
		var pressure_ratio := current_protocol_pressure / PROTOCOL_PRESSURE_MAX
		protocol_glow_layer.color = pressure_color
		(protocol_glow_layer.material as ShaderMaterial).set_shader_parameter("ratio", pressure_ratio)
		protocol_glow_layer.visible = true


func _protocol_level_color(level_value: Variant) -> Color:
	var level := clampi(int(level_value), 1, 5)
	return Color(PROTOCOL_LEVEL_COLORS.get(level, PROTOCOL_LEVEL_COLORS[5]))


func _set_rect(control: Control, rect: Rect2) -> void:
	if control == null:
		return
	control.offset_left = rect.position.x
	control.offset_top = rect.position.y
	control.offset_right = rect.position.x + rect.size.x
	control.offset_bottom = rect.position.y + rect.size.y
