extends Window
## Dedicated lobby inventory and loadout views. Authority stays in the host.
const Arsenal := preload("res://scripts/gameplay/combat/field_weapons.gd")
const PlatformView := preload("res://scripts/presentation/station/platform_view.gd")
const StoresView := preload("res://scripts/presentation/station/stores_view.gd")
const SkinKit := preload("res://scripts/presentation/art10_ui_skin_kit.gd")
const Desk := preload("res://scripts/ui/deploy_prep/dispatch_desk_art.gd")
const Prep := preload("res://scripts/ui/deploy_prep/deploy_config.gd")
const StationStyle := preload("res://scripts/ui/shell/station_ui_skin.gd")
const WEAPONS_PER_PAGE := 3
var weapon_page := 0
var rack_ids: Array[StringName] = []
const CATEGORIES := {"all":"全部", "equipment":"装备", "consumable":"补给", "collectible":"藏品", "repair":"可修道具", "special":"其他物资"}
const INK := Color("#efe2c4")
const MUTED := Color("#afbcaf")
const GOLD := Color("#e5b876")
signal equip_requested(id: StringName)
signal manage_requested(tab: StringName)
var fitting: PlatformView
var stores: StoresView
var previous_focus: WeakRef
var data: Dictionary
var page_kind: String
var chosen: StringName
var category := "all"
var selected_item := ""
var canvas: Control
var stock_page := 0
const STOCK_COLUMNS := 8
const STOCK_ROWS := 3
const STOCK_PAGE_SIZE := STOCK_COLUMNS * STOCK_ROWS
const ASYNC_STOCK_ROWS := 256
const StockData := preload("res://scripts/ui/main_menu/warehouse_stock.gd")
var stock_source_rows: Array = []
var stock_revision := 0
var stock_ready_revision := 0
var stock_worker: Thread
var worker_revision := 0
var stock_items: Array[Dictionary] = []
var stock_matches := {}
var stock_categories := {}
var category_revision := -1
var stock_keys: Array[String] = []
var stock_total := 0
var stock_query := ""
var stock_sort := 0
var stock_body: Control
const StockIcons := preload("res://scripts/presentation/art24/art24_item_visual_catalog.gd")

var _phone_view := OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch-ui")

func _ready() -> void:
	set_process(false)
	borderless = true
	transient = true
	exclusive = true
	close_requested.connect(hide)
	visibility_changed.connect(_restore_input)
	window_input.connect(func(event: InputEvent):
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("cancel"):
			set_input_as_handled()
			hide())
	canvas = Control.new()
	canvas.name = "Page"
	add_child(canvas)
	canvas.size = Vector2(960,540)
	size_changed.connect(_fit_page)

func display(kind: String, snapshot: Dictionary) -> void:
	var origin := get_parent().get_viewport().gui_get_focus_owner()
	previous_focus = weakref(origin) if origin != null else null
	page_kind = kind
	title = "装备" if page_kind == "gear" else "仓库"
	data = snapshot
	if kind == "gear":
		rack_ids = Arsenal.owned_ids(data.get("meta_progress_summary",{}).get("unlocked_weapon_ids",[]))
		chosen = equipped() if rack_ids.has(equipped()) else Arsenal.AXE
		weapon_page = floori(float(rack_ids.find(chosen)) / WEAPONS_PER_PAGE)
	category = "all"
	selected_item = ""
	stock_page = 0
	if kind == "warehouse":
		stock_query = ""
		stock_sort = 0
		_read_stock(snapshot.get("meta_progress_summary",{}).get("warehouse_items",[]))
		_index_stock()
	var available := get_parent().get_viewport_rect().size as Vector2
	content_scale_size = Vector2i.ZERO
	content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	popup_centered(Vector2i(available))
	_fit_page()
	render()


func _restore_input() -> void:
	if visible:
		return
	if fitting != null:
		fitting.set_process(false)
	if previous_focus != null:
		var control := previous_focus.get_ref() as Control
		previous_focus = null
		if is_instance_valid(control) and control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE:
			control.grab_focus()

func _fit_page() -> void:
	var factor := minf(size.x / 960.0, size.y / 540.0)
	if factor <= 0.0: return
	canvas.scale = Vector2.ONE * factor
	canvas.position = (Vector2(size) - canvas.size * factor) * 0.5

func equipped() -> StringName:
	if data.get("run_active",false):
		return StringName(data.get("combat_runtime",{}).get("field_weapons",{}).get("selected","axe"))
	return StringName(data.get("meta_progress_summary",{}).get("departure_weapon","axe"))

func label(parent: Control, caption: String, points: int, color := INK) -> Label:
	var l := Label.new()
	l.text = caption
	l.add_theme_font_override("font",StationStyle.FONT)
	l.add_theme_font_size_override("font_size",points)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l

func button(parent: Control, caption: String, action: Callable, selected := false) -> Button:
	var b := Button.new()
	b.text = caption
	StationStyle.style_button(b, &"normal", &"selected" if selected else &"normal")
	b.add_theme_font_size_override("font_size",18)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func render() -> void:
	for page in canvas.get_children():
		canvas.remove_child(page)
		page.queue_free()
	if page_kind == "warehouse":
		show_stock()
		var first := stock_body.get_node_or_null("FirstItem") as Button
		if first:
			first.grab_focus()
		elif stock_body.has_node("Manage"):
			stock_body.get_node("Manage").grab_focus()
		else:
			canvas.get_node("Stockroom/Back").grab_focus()
	else:
		show_gear()
		canvas.get_node("Outfitter/" + String(chosen)).grab_focus()

const STUDIO := "res://assets/ui/outfitter/"
const INK_ON_PAPER := Color("#33291f")

func picture(parent: Control, texture: Texture2D, rect: Rect2, stretch := TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var view := TextureRect.new()
	view.texture = texture
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = stretch
	view.position = rect.position
	view.size = rect.size
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(view)
	return view

func studio_label(parent: Control, caption: String, rect: Rect2, points: int, color: Color) -> Label:
	var node := label(parent,caption,points,color)
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

func studio_control(parent: Control, text_value: String, rect: Rect2, callback: Callable, plain := false) -> Button:
	var node := button(parent,text_value,callback)
	node.position = rect.position
	node.size = rect.size
	if plain:
		for state in ["normal","hover","pressed","hover_pressed"]:
			node.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	return node

func record_lines(caption: String, width: float, points: int) -> String:
	var lines := PackedStringArray()
	var line := ""
	for glyph in caption:
		if not line.is_empty() and StationStyle.FONT.get_string_size(line+glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x > width:
			lines.append(line)
			line = ""
		line += glyph
	lines.append(line)
	return "\n".join(lines)

func _inspect_weapon(id: StringName) -> void:
	chosen = id
	render()

func _weapon_turn(first: int) -> void:
	var ids := rack_ids
	if first < 0 or first >= ids.size():
		return
	weapon_page = floori(float(first) / WEAPONS_PER_PAGE)
	_inspect_weapon(ids[first])


func show_gear() -> void:
	var page := Control.new()
	page.name = "Outfitter"
	canvas.add_child(page)
	page.size = canvas.size
	picture(page,preload("res://assets/ui/outfitter/rack.webp"),Rect2(0,0,306,540),TextureRect.STRETCH_SCALE)
	if not PlatformView.available():
		picture(page,preload("res://assets/ui/outfitter/workshop.webp"),Rect2(306,0,302,540),TextureRect.STRETCH_SCALE)
	picture(page,preload("res://assets/ui/outfitter/record.webp"),Rect2(608,0,352,540),TextureRect.STRETCH_SCALE)
	picture(page,preload("res://assets/ui/outfitter/tool_sign.webp"),Rect2(0,0,194,69),TextureRect.STRETCH_SCALE)
	picture(page,preload("res://assets/ui/outfitter/return_sign.webp"),Rect2(810,0,150,55),TextureRect.STRETCH_SCALE)
	var back := studio_control(page,"返回大厅",Rect2(812,6,137,44),hide,true)
	back.name = "Back"
	back.tooltip_text = "返回大厅"
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		back.add_theme_color_override(key,Color.TRANSPARENT)
	var current := equipped()
	var ids := rack_ids
	var page_count := ceili(float(ids.size()) / WEAPONS_PER_PAGE)
	var first := weapon_page * WEAPONS_PER_PAGE
	if page_count > 1:
		picture(page,preload("res://assets/ui/outfitter/action_plate.webp"),Rect2(37,477,232,37),TextureRect.STRETCH_SCALE)
		var previous := _stock_button(page,"上一页",Rect2(42,478,72,34),_weapon_turn.bind(first-WEAPONS_PER_PAGE),13,INK)
		var next := _stock_button(page,"下一页",Rect2(191,478,72,34),_weapon_turn.bind(first+WEAPONS_PER_PAGE),13,INK)
		previous.name = "WeaponPrev"
		next.name = "WeaponNext"
		previous.disabled = weapon_page == 0
		next.disabled = weapon_page == page_count-1
		for arrow in [previous,next]:
			arrow.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())
			arrow.add_theme_color_override("font_disabled_color",MUTED.darkened(0.36))
		_stock_caption(page,"%d / %d" % [weapon_page+1,page_count],Rect2(114,478,77,34),14,INK,HORIZONTAL_ALIGNMENT_CENTER)
	for index in mini(WEAPONS_PER_PAGE,ids.size()-first):
		var id := ids[first+index]
		var y := [116,238,360][index] as int
		var tag_y := [191,313,436][index] as int
		picture(page,load(STUDIO+String(Arsenal.visual_id(id))+"_model.webp"),Rect2(34,y,238,71))
		var caption: String = Arsenal.profile(id).name
		var tag := preload("res://assets/ui/outfitter/brass_tag.webp") if chosen==id else preload("res://assets/ui/outfitter/bone_tag.webp")
		var width := 115 if id!=&"axe" else 83
		picture(page,tag,Rect2(153-width*0.5,tag_y-2,width,27) if _phone_view else Rect2(153-width*0.5,tag_y,width,23),TextureRect.STRETCH_SCALE)
		var cell := studio_control(page,caption,Rect2(25,y-4,256,tag_y-y+27),_inspect_weapon.bind(id),true)
		cell.name = String(id)
		cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cell.tooltip_text = caption + ("  ·  已装备" if id==current else "")
		cell.add_theme_font_size_override("font_size",17 if _phone_view else 13)
		for state in ["normal","hover","pressed","hover_pressed"]:
			var dock := StyleBoxEmpty.new()
			dock.content_margin_top = tag_y-y+4
			if state == "normal":
				cell.add_theme_stylebox_override(state,dock)
			else:
				var highlight := StyleBoxFlat.new()
				highlight.bg_color = Color("#ffd08926") if state == "hover" else Color("#1b161058")
				highlight.content_margin_top = dock.content_margin_top
				cell.add_theme_stylebox_override(state,highlight)
		for state in ["font_color","font_hover_color","font_focus_color","font_pressed_color","font_hover_pressed_color"]:
			cell.add_theme_color_override(state,INK_ON_PAPER)
	if PlatformView.available():
		if fitting == null:
			fitting = PlatformView.new()
			fitting.name = "Turntable"
			add_child(fitting)
			fitting.prepare(&"fitting", Vector2i(604, 1080))
		var actor := picture(page, fitting.get_texture(), Rect2(306,0,302,540),TextureRect.STRETCH_SCALE)
		actor.name = "WeaponPose"
		fitting.fit_character(actor, chosen, SkinKit.reduce_motion_enabled())
		var hint := _stock_caption(page,"拖动转身",Rect2(358,503,198,23),17 if _phone_view else 13,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
		hint.add_theme_constant_override("outline_size", 3)
		hint.add_theme_color_override("font_outline_color", Color("#111a21"))
	else:
		picture(page,load(STUDIO+String(Arsenal.visual_id(chosen))+"_pose.webp"),Rect2(309,117,295,347)).name = "WeaponPose"
	if chosen != current:
		var preview := _stock_caption(page,"试装预览  ·  当前持%s" % Arsenal.profile(current).name,Rect2(308,471,298,27),17 if _phone_view else 14,INK,HORIZONTAL_ALIGNMENT_CENTER)
		preview.add_theme_constant_override("outline_size",4)
		preview.add_theme_color_override("font_outline_color",Color("#202322"))
	var profile := Arsenal.profile(chosen)
	if chosen==&"rifle":
		picture(page,preload("res://assets/ui/outfitter/rifle_title.webp"),Rect2(645,92,170,34),TextureRect.STRETCH_SCALE)
	else:
		studio_label(page,profile.name,Rect2(647,88,276,41),30,INK_ON_PAPER)
	picture(page,preload("res://assets/ui/outfitter/ink_rule.webp"),Rect2(643,129,283,6),TextureRect.STRETCH_SCALE)
	picture(page,load(STUDIO+String(Arsenal.visual_id(chosen))+"_model.webp"),Rect2(643,135,285,63) if _phone_view else Rect2(643,140,285,73))
	var stat_y := 201 if _phone_view else 215
	if profile.has("magazine"):
		_paper_stat(page, Vector2(648,stat_y), 86, "弹匣", "%d 发" % profile.magazine)
		_paper_stat(page, Vector2(742,stat_y), 86, "装填", "%.2f 秒" % profile.reload)
		_paper_stat(page, Vector2(836,stat_y), 90, "射击间隔", "%.2f 秒" % profile.cooldown)
	else:
		_paper_stat(page, Vector2(648,stat_y), 135, "攻击方式", "近身横斩")
		_paper_stat(page, Vector2(796,stat_y), 125, "弹药", "无需弹药")
	var y := 250 if _phone_view else 271
	for ability_name in ["passive","skill"]:
		var ability := Arsenal.passive(chosen) if ability_name == "passive" else Arsenal.skill(chosen)
		if ability.is_empty(): continue
		picture(page,preload("res://assets/ui/outfitter/ink_rule.webp"),Rect2(646,y,280,3),TextureRect.STRETCH_SCALE)
		var prefix := "被动" if ability_name == "passive" else "技能"
		var heading := prefix + ("·" if _phone_view else "  ·  ") + str(ability.name)
		studio_label(page,heading,Rect2(648,y+3 if _phone_view else y+6,277,24 if _phone_view else 22),18 if _phone_view else 16,INK_ON_PAPER)
		if ability_name == "skill":
			var cost := ("%d发 / 冷却%.1f秒" if _phone_view else "%d 发  /  %.1f 秒冷却") % [int(ability.get("ammo_cost",0)),float(ability.get("cooldown_seconds",0))]
			_stock_caption(page,cost,Rect2(785,y+6,140,22),14 if _phone_view else 12,Color("#6c5941"),HORIZONTAL_ALIGNMENT_RIGHT)
		var description := str(ability.description)
		if _phone_view and ability.get("id") == &"piercing_shot" and int(ability.get("penetration",0)) == 3:
			description = "直线穿透最多 3 名敌人，无法穿过掩体。"
		var px := 17 if _phone_view else 14
		if _phone_view:
			var area := ScrollContainer.new()
			area.position = Vector2(648,y+30)
			area.size = Vector2(278,55)
			area.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			page.add_child(area)
			var text := label(area,description,px,INK_ON_PAPER)
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			studio_label(page,record_lines(description,276,px),Rect2(648,y+30,278,45),px,INK_ON_PAPER)
		y += 86 if _phone_view else 76
	var active := bool(data.get("run_active",false))
	var names := MainMenuModel.equipped_names(data)
	if not names.is_empty():
		var wearing := _stock_caption(page,"随身  ·  "+"、".join(names),Rect2(647,472,278,20) if _phone_view else Rect2(647,470,278,18),15 if _phone_view else 12,INK_ON_PAPER)
		wearing.tooltip_text = wearing.text
		wearing.mouse_filter = Control.MOUSE_FILTER_PASS
	picture(page,preload("res://assets/ui/outfitter/action_plate.webp"),(Rect2(665,425,242,46) if _phone_view else Rect2(685,431,211,39)),TextureRect.STRETCH_SCALE)
	var action := studio_control(page,"探索中，配装已锁定" if active else ("已装备" if chosen==current else "装备此武器"),(Rect2(665,425,242,46) if _phone_view else Rect2(685,431,211,39)),func(): equip_requested.emit(chosen),true)
	action.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())
	action.add_theme_color_override("font_disabled_color",INK)
	action.name = "Equip"
	action.disabled = active or chosen == current
	if not action.disabled:
		Desk.button_face(action, false, true)
		action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var focused := page.get_node(String(chosen)) as Button
		focused.focus_neighbor_right = focused.get_path_to(action)
		action.focus_neighbor_left = action.get_path_to(focused)

func _paper_stat(page: Control, at: Vector2, width: float, caption: String, value: String) -> void:
	_stock_caption(page, caption, Rect2(at, Vector2(width, 20 if _phone_view else 17)), 16 if _phone_view else 12, Color("#68543e"))
	_stock_caption(page, value, Rect2(at + Vector2(0, 18 if _phone_view else 16), Vector2(width, 26)), 20 if _phone_view else 18, INK_ON_PAPER)


func _stock_caption(parent: Control, caption: String, rect: Rect2, points: int, tint: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := studio_label(parent,caption,rect,points,tint)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size = rect.size
	return l

func _stock_button(parent: Control, caption: String, rect: Rect2, action: Callable, points: int, tint: Color) -> Button:
	var b := studio_control(parent,caption,rect,action,true)
	b.add_theme_font_size_override("font_size",points)
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,tint)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.set_border_width_all(1)
	ring.border_color = Color("#dca958")
	b.add_theme_stylebox_override("focus",ring)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b

func refresh_stock(snapshot: Dictionary) -> void:
	if not visible or page_kind != "warehouse": return
	var rows: Array = snapshot.get("meta_progress_summary",{}).get("warehouse_items",[])
	data = snapshot
	if not _read_stock(rows): return
	_index_stock()
	_draw_stock_body()

func _read_stock(rows: Array) -> bool:
	if is_same(rows,stock_source_rows) or rows == stock_source_rows: return false
	# The host publishes a new snapshot for each change. The worker only reads it.
	stock_source_rows = rows
	stock_revision += 1
	_begin_stock_build()
	return true

func _begin_stock_build() -> void:
	if stock_ready_revision == stock_revision: return
	if stock_source_rows.size() >= ASYNC_STOCK_ROWS:
		if stock_worker != null: return
		stock_worker = Thread.new()
		worker_revision = stock_revision
		if stock_worker.start(StockData.build.bind(stock_source_rows)) == OK:
			set_process(true)
			return
		stock_worker = null
	stock_items = StockData.build(stock_source_rows)
	stock_ready_revision = stock_revision

func _process(_delta: float) -> void:
	if stock_worker == null or stock_worker.is_alive(): return
	var ready: Array[Dictionary] = stock_worker.wait_to_finish()
	stock_worker = null
	set_process(false)
	if worker_revision == stock_revision:
		stock_items = ready
		stock_ready_revision = worker_revision
	else:
		_begin_stock_build()
	if visible and page_kind == "warehouse" and is_instance_valid(stock_body):
		_index_stock()
		_draw_stock_body()

func _exit_tree() -> void:
	if stock_worker != null:
		stock_worker.wait_to_finish()
		stock_worker = null

func _index_stock() -> void:
	if stock_ready_revision != stock_revision: return
	var matches: Array[Dictionary] = []
	if category_revision != stock_revision:
		category_revision = stock_revision
		stock_categories.clear()
		for entry in stock_items:
			stock_categories[entry.kind] = true
			if entry.repairable: stock_categories["repair"] = true
	if category != "all" and not stock_categories.has(category): category = "all"
	var needle := stock_query.strip_edges().to_lower()
	for entry in stock_items:
		if category != "all" and category != entry.kind and not (category == "repair" and entry.repairable):
			continue
		var haystack := str(entry.item.get("display_name",entry.item.get("item_id",""))) + " " + str(entry.variant_label)
		if needle.is_empty() or haystack.to_lower().contains(needle):
			matches.append(entry)
	if stock_sort == 1:
		matches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if a.count != b.count: return a.count > b.count
			return str(a.key) < str(b.key))
	stock_matches.clear()
	stock_keys.clear()
	stock_total = 0
	for entry in matches:
		stock_matches[entry.key] = entry
		stock_keys.append(entry.key)
		stock_total += int(entry.count)
	stock_page = clampi(stock_page,0,_stock_pages()-1)
	if not selected_item.is_empty():
		var position_in_stock := stock_keys.find(selected_item)
		if position_in_stock < 0: selected_item = ""
		else: stock_page = floori(float(position_in_stock) / _stock_page_size())

func _stock_page_size() -> int:
	return 6 * STOCK_ROWS if _phone_view else STOCK_PAGE_SIZE

func _stock_pages() -> int:
	return maxi(1,ceili(float(stock_matches.size())/_stock_page_size()))

func _stock_entries() -> Dictionary:
	return stock_matches

func _stock_texture(item: Dictionary) -> Texture2D:
	var path := str(item.get("icon_path",""))
	if not path.is_empty() and ResourceLoader.exists(path): return load(path) as Texture2D
	return StockIcons.texture_for(item)

func _stock_focus(page: Control, key: String) -> void:
	for b: Node in page.find_children("*","Button",true,false):
		if str(b.get_meta("stock_key","")) == key:
			(b as Button).grab_focus()
			break

func _stock_filter(key: String) -> void:
	category = key
	stock_page = 0
	selected_item = ""
	_index_stock()
	_draw_stock_body()
	_stock_focus(stock_body,"filter/"+key)

func _stock_jump(index: int) -> void:
	stock_page = clampi(index,0,_stock_pages()-1)
	selected_item = ""
	_draw_stock_body()
	var first := stock_body.get_node_or_null("FirstItem") as Button
	if first != null: first.grab_focus()

func _stock_select(id: String) -> void:
	selected_item = "" if selected_item == id else id
	_draw_stock_body()
	_stock_focus(stock_body,"item/"+id)

func _stock_background_input(event: InputEvent) -> void:
	if selected_item.is_empty(): return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		selected_item = ""
		_draw_stock_body()
		set_input_as_handled()

func _stock_tile(page: Control, pos: Vector2, entry: Dictionary, id: String, is_first: bool) -> void:
	var name_text := str(entry.item.get("display_name",entry.item.get("item_id","物资")))
	var chosen_item := selected_item == id
	var tw := 86 if _phone_view else 66
	var tile := _stock_button(page,"",Rect2(pos,Vector2(tw,85 if _phone_view else 83)),_stock_select.bind(id),15,INK)
	tile.tooltip_text = "%s  ×%d" % [name_text,entry.count]
	if not str(entry.variant_label).is_empty(): tile.tooltip_text += "\n" + str(entry.variant_label)
	tile.set_meta("stock_key","item/"+id)
	if is_first: tile.name = "FirstItem"
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color("#ab955425")
	hover.set_corner_radius_all(3)
	tile.add_theme_stylebox_override("hover",hover)
	var image := _stock_texture(entry.item)
	if image:
		var icon := picture(tile,image,Rect2(15,9,55,55) if _phone_view else Rect2(6,13,49,49))
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var badge := str(entry.get("variant_badge",""))
	if not badge.is_empty():
		_stock_caption(tile,badge,Rect2(0,0,tw,16 if _phone_view else 14),13 if _phone_view else 11,Color("#cebd99"),HORIZONTAL_ALIGNMENT_CENTER)
	if chosen_item:
		picture(tile,preload("res://assets/ui/outfitter/brass_tag.webp"),Rect2(1,62,tw-2,23 if _phone_view else 20),TextureRect.STRETCH_SCALE)
	_stock_caption(tile,name_text,Rect2(1,62,tw-2,23 if _phone_view else 20),16 if _phone_view else 12,INK_ON_PAPER if chosen_item else INK,HORIZONTAL_ALIGNMENT_CENTER)
	if entry.count > 1:
		var badge_text := "×%d" % entry.count
		if entry.count >= 1000000:
			badge_text = "×%d万" % floori(float(entry.count) / 10000)
			if int(entry.count) % 10000 != 0: badge_text += "+"
		var count := _stock_caption(tile,badge_text,Rect2(0,40,tw-2,22) if _phone_view else Rect2(0,42,64,20),17 if _phone_view else 13,Color("#fff2ce"),HORIZONTAL_ALIGNMENT_RIGHT)
		count.add_theme_constant_override("outline_size",4)
		count.add_theme_color_override("font_outline_color",Color("#1c211df5"))

func _stock_ledger(page: Control, entry: Dictionary) -> void:
	# The card owns clicks on its paper as well as on the scrollable description.
	var paper := Control.new()
	paper.name = "StockDetail"
	paper.position = Vector2(628,88)
	paper.size = Vector2(283,355)
	paper.mouse_filter = Control.MOUSE_FILTER_STOP
	page.add_child(paper)
	# Show only the painted board and brass clip; the surrounding workshop belongs to the armory.
	var src := PackedVector2Array([Vector2(6,127),Vector2(20,109),Vector2(261,109),Vector2(264,95),
		Vector2(260,85),Vector2(261,77),Vector2(265,70),Vector2(272,66),Vector2(282,65),
		Vector2(292,70),Vector2(298,78),Vector2(298,89),Vector2(294,97),Vector2(295,109),
		Vector2(588,109),Vector2(606,126),Vector2(606,873),Vector2(593,888),Vector2(18,888),Vector2(5,875)])
	var folio := Polygon2D.new()
	folio.texture = preload("res://assets/ui/outfitter/record.webp")
	folio.uv = src
	folio.polygon = src
	folio.scale = Vector2(288.0/616.0,350.0/813.0)
	folio.position = Vector2(626,92-75*folio.scale.y) - paper.position
	paper.add_child(folio)
	var left := 649
	var width := 245
	_stock_caption(page,str(CATEGORIES[entry.kind]),Rect2(left,128,width,22 if _phone_view else 20),16 if _phone_view else 12,Color("#765b37"))
	picture(page,preload("res://assets/ui/outfitter/ink_rule.webp"),Rect2(left,154,width,3),TextureRect.STRETCH_SCALE)
	var item: Dictionary = entry.item
	picture(page,_stock_texture(item),Rect2(left+73,161,96,88))
	var caption := str(item.get("display_name",item.get("item_id","物资")))
	var title_label := _stock_caption(page,caption,Rect2(left,246,width,31),22,INK_ON_PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	title_label.tooltip_text = caption
	_paper_stat(page, Vector2(left, 277), 119, "库存", "%d 件" % entry.count)
	if item.has("weight"):
		_paper_stat(page, Vector2(left + 133, 277), 112, "单件重量", str(int(item.weight)))
	picture(page,preload("res://assets/ui/outfitter/ink_rule.webp"),Rect2(left,321,width,2),TextureRect.STRETCH_SCALE)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(left,328) - paper.position
	scroll.size = Vector2(width,82)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",6)
	scroll.add_child(body)
	var desc := str(item.get("short_description","")).strip_edges()
	var flavor := str(item.get("flavor","")).strip_edges()
	for line in [str(entry.variant_label), desc, flavor if flavor != desc else ""]:
		if line.is_empty(): continue
		var copy := label(body,line,(18 if line==desc else 16) if _phone_view else (14 if line==desc else 13),INK_ON_PAPER if line==desc else Color("#6c5941"))
		copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		copy.mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_stock() -> void:
	var page := Control.new()
	page.name = "Stockroom"
	page.size = canvas.size
	page.gui_input.connect(_stock_background_input)
	canvas.add_child(page)
	if DisplayServer.get_name() != "headless" and ResourceLoader.exists(StoresView.SETS + "stores.scn"):
		if stores == null:
			stores = StoresView.new()
			stores.name = "Stores"
			add_child(stores)
			stores.prepare()
		var shop := picture(page, stores.get_texture(), Rect2(Vector2.ZERO,canvas.size), TextureRect.STRETCH_SCALE)
		shop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		picture(page,preload("res://assets/ui/salvage_skin/warehouse.webp"),Rect2(Vector2.ZERO,canvas.size),TextureRect.STRETCH_SCALE)
	picture(page,preload("res://assets/ui/outfitter/nameplate.webp"),Rect2(19,6,177,50),TextureRect.STRETCH_SCALE)
	picture(page,preload("res://assets/ui/hall_insignia/Warehouse.png"),Rect2(33,11,40,39))
	_stock_caption(page,"仓库",Rect2(81,6,94,48),28,INK)
	picture(page,preload("res://assets/ui/outfitter/return_sign.webp"),Rect2(810,0,150,55),TextureRect.STRETCH_SCALE)
	var back := _stock_button(page,"返回大厅",Rect2(813,6,137,44),hide,16,Color.TRANSPARENT)
	back.tooltip_text = "返回大厅"
	back.name = "Back"
	var search := LineEdit.new()
	search.name = "StockSearch"
	search.placeholder_text = "搜索物品名称"
	search.clear_button_enabled = true
	search.text = stock_query
	_stock_field(page,search,Rect2(212,6,222,46) if _phone_view else Rect2(233,13,208,32))
	search.text_changed.connect(func(value: String):
		stock_query = value
		_stock_restart())
	var sorting := OptionButton.new()
	sorting.name = "StockSort"
	sorting.add_item("按类别",0)
	sorting.add_item("按数量",1)
	sorting.select(stock_sort)
	sorting.tooltip_text = "更改物品排列顺序"
	_stock_field(page,sorting,Rect2(445,6,138,46) if _phone_view else Rect2(451,13,116,32))
	sorting.item_selected.connect(func(index: int):
		stock_sort = index
		_stock_restart())
	stock_body = Control.new()
	stock_body.name = "Shelves"
	stock_body.size = canvas.size
	stock_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(stock_body)
	_draw_stock_body()

func _stock_field(parent: Control, field: Control, bounds: Rect2) -> void:
	field.position = bounds.position
	field.size = bounds.size
	field.add_theme_font_override("font",StationStyle.FONT)
	field.add_theme_font_size_override("font_size",18 if _phone_view else 14)
	field.add_theme_color_override("font_color",INK)
	field.add_theme_color_override("font_placeholder_color",Color("#baa88e"))
	for state in ["normal","hover","pressed","focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#182425")
		box.border_color = Color("#be995f") if state == "focus" else Color("#746754")
		box.draw_center = state != "focus"
		box.set_border_width_all(1)
		box.set_corner_radius_all(2)
		box.content_margin_left = 8
		box.content_margin_right = 7
		field.add_theme_stylebox_override(state,box)
	parent.add_child(field)

func _stock_restart() -> void:
	selected_item = ""
	stock_page = 0
	_index_stock()
	_draw_stock_body()

func _draw_stock_body() -> void:
	var page := stock_body
	for node in page.get_children():
		page.remove_child(node)
		node.queue_free()
	var x := 48
	for key: String in CATEGORIES:
		if stock_categories.size() < 2 or (key != "all" and not stock_categories.has(key)): continue
		var w := 80 if key in ["repair","special"] else 68
		if _phone_view: w = 96 if key in ["repair","special"] else 78
		var tag := preload("res://assets/ui/outfitter/brass_tag.webp") if category==key else preload("res://assets/ui/outfitter/action_plate.webp")
		picture(page,tag,Rect2(x,60,w,42) if _phone_view else Rect2(x,64,w,29),TextureRect.STRETCH_SCALE)
		var filter := _stock_button(page,CATEGORIES[key],Rect2(x,58,w,46) if _phone_view else Rect2(x,61,w,35),_stock_filter.bind(key),17 if _phone_view else 14,INK_ON_PAPER if category==key else INK)
		filter.set_meta("stock_key","filter/"+key)
		x+=w+7
	if stock_ready_revision != stock_revision:
		var loading := _stock_caption(page,"正在清点库存…",Rect2(52,136,532,38),16,INK,HORIZONTAL_ALIGNMENT_CENTER)
		loading.name = "StockLoading"
		return
	var first := stock_page * _stock_page_size()
	var end := mini(first + _stock_page_size(),stock_keys.size())
	for index in range(first,end):
		var i := index - first
		var pos := Vector2(49 + (i % STOCK_COLUMNS) * 68,119 + floori(float(i) / STOCK_COLUMNS) * 95)
		if _phone_view:
			pos = Vector2(49 + (i % 6) * 90,118 + floori(float(i) / 6) * 95)
		var id := stock_keys[index]
		_stock_tile(page,pos,stock_matches[id],id,i == 0)
	if _stock_pages() > 1:
		_stock_pager(page)
	if not stock_keys.is_empty():
		var count_text := "%d 件" % stock_total if stock_total == stock_keys.size() else "%d 组  ·  %d 件" % [stock_keys.size(),stock_total]
		_stock_caption(page,count_text,Rect2(603,13,195,32),16 if _phone_view else 14,INK)
	if stock_matches.has(selected_item):
		_stock_ledger(page,stock_matches[selected_item])
	elif stock_keys.is_empty():
		var empty_text := "仓库暂无物资，成功撤离可带回物品。" if stock_items.is_empty() else "没有找到匹配的物品。"
		if stock_items.is_empty() and not bool(data.get("meta_progress_summary", {}).get("tutorial_completed", false)):
			empty_text = "仓库还是空的。完成新手演练后，可领取首次补给。"
		var empty := _stock_caption(page,empty_text,Rect2(50,119,523,66),17,INK,HORIZONTAL_ALIGNMENT_CENTER)
		empty.name = "StockEmpty"
		empty.add_theme_constant_override("outline_size",3)
		empty.add_theme_color_override("font_outline_color",Color("#102028"))
	_manage_link(page)


func _manage_link(page: Control) -> void:
	var meta: Dictionary = data.get("meta_progress_summary", {})
	if bool(data.get("run_active", false)):
		_stock_caption(page,"探索结束后可调整携带",Rect2(635,443,280,38),15,INK,HORIZONTAL_ALIGNMENT_CENTER)
		return
	if not bool(meta.get("tutorial_completed", false)):
		return
	var claim := bool(Prep.initial_supply_claim_state({"meta_progress_summary": meta}).enabled)
	var tab := &"claim" if claim else &"warehouse"
	var go := studio_control(page,"领取首次补给" if claim else "前往出发整备",Rect2(649,438,245,54) if _phone_view else Rect2(668,438,217,43),func():
		hide()
		manage_requested.emit(tab))
	go.name = "Manage"
	go.tooltip_text = "进入申领页，查看首次补给。" if claim else "进入出发整备，在仓库选择要携带的物资。"
	go.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Desk.button_face(go,false,true)


func _stock_pager(page: Control) -> void:
	picture(page,preload("res://assets/ui/outfitter/action_plate.webp"),Rect2(115,432,425,54) if _phone_view else Rect2(146,439,363,41),TextureRect.STRETCH_SCALE)
	var prev := _stock_button(page,"上一页",Rect2(120,433,112,52) if _phone_view else Rect2(153,441,86,37),_stock_jump.bind(stock_page-1),18 if _phone_view else 14,INK)
	var next := _stock_button(page,"下一页",Rect2(424,433,112,52) if _phone_view else Rect2(412,441,86,37),_stock_jump.bind(stock_page+1),18 if _phone_view else 14,INK)
	prev.name = "StockPrev"
	next.name = "StockNext"
	prev.disabled = stock_page == 0
	next.disabled = stock_page == _stock_pages()-1
	for ctrl in [prev,next]:
		ctrl.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())
		ctrl.add_theme_color_override("font_disabled_color",Color("#928975"))
	var jump := LineEdit.new()
	jump.name = "StockJumpPage"
	jump.text = str(stock_page+1)
	jump.select_all_on_focus = true
	jump.alignment = HORIZONTAL_ALIGNMENT_CENTER
	jump.tooltip_text = "输入页码后按回车跳转"
	if _phone_view:
		jump.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
		jump.tooltip_text = "输入页码"
	_stock_field(page,jump,Rect2(240,437,72,44) if _phone_view else Rect2(247,446,62,26))
	_stock_caption(page,"/ %d 页" % _stock_pages(),Rect2(317,443,86,32),17 if _phone_view else 14,INK)
	jump.text_submitted.connect(func(value: String):
		if value.strip_edges().is_valid_int():
			_stock_jump(value.strip_edges().to_int()-1)
		else:
			jump.text = str(stock_page+1)
			jump.select_all())
