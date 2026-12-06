extends Window
## Read-only field catalogue. Both pages use the same discovery records as progression.
signal return_requested

const Art := preload("res://scripts/presentation/art25_content_asset_contract.gd")
const StationStyle := preload("res://scripts/ui/shell/station_ui_skin.gd")
const GROUPS := {"map":"地图", "monster":"怪物", "collectible":"藏品", "equipment":"装备", "consumable":"补给", "event":"事件", "rule":"规则", "lore":"世界观"}
const NOTES := {"map":"进入新的区域后登记。", "monster":"遭遇怪物或完成相关研究后登记。", "collectible":"把藏品带回基地后登记。", "rule":"探索或研究会解锁新的规则。"}
const INK := Color("#362c21")
const FADED := Color("#66513a")
const CREAM := Color("#fff0d4")
const DESIGN := Vector2(1280,720)
var canvas := Control.new()
var tabs := HBoxContainer.new()
var entries := VBoxContainer.new()
var scroll := ScrollContainer.new()
var paper := Control.new()
var count_label: Label
var search := LineEdit.new()
var groups: Dictionary = {}
var group := ""
var selected := ""
var item_buttons: Array[Button] = []

func _ready() -> void:
	borderless = true
	transient = true
	exclusive = true
	title = "回收图鉴"
	add_child(canvas)
	canvas.size = DESIGN
	_image(canvas, preload("res://assets/ui/outfitter/workshop.webp"), Rect2(0,0,1280,720))
	var shade := ColorRect.new()
	shade.color = Color(0.035,0.06,0.057,0.67)
	shade.size = DESIGN
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(shade)
	var binding := _image(canvas, preload("res://assets/ui/field_desk/field_book.webp"), Rect2(66,77,1148,616))
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://assets/ui/field_desk/paper_finish.gdshader")
	binding.material = finish
	_image(canvas, preload("res://assets/ui/hall_insignia/Codex.png"), Rect2(78,15,51,51), true)
	_text(canvas, "回收图鉴", Rect2(141,17,300,45), 32, CREAM)
	var back := _button("返回大厅", true)
	back.name = "BookReturn"
	_place(canvas, back, Rect2(1052,21,146,40))
	back.pressed.connect(_back)
	_place(canvas, tabs, Rect2(135,126,453,76))
	tabs.add_theme_constant_override("separation", 6)
	var columns := [VBoxContainer.new(),VBoxContainer.new(),VBoxContainer.new(),VBoxContainer.new()]
	for col: VBoxContainer in columns:
		tabs.add_child(col)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var i := 0
	for id: String in GROUPS:
		var tab := _button(GROUPS[id])
		tab.name = "BookTab_" + id
		tab.toggle_mode = true
		tab.custom_minimum_size.y = 33
		tab.pressed.connect(_choose_group.bind(id))
		columns[i % 4].add_child(tab)
		i += 1
	count_label = _text(canvas, "", Rect2(136,214,242,32), 17, FADED)
	search.name = "BookSearch"
	search.placeholder_text = "在本类已登记条目中查找"
	search.clear_button_enabled = true
	search.add_theme_font_override("font",StationStyle.FONT)
	search.add_theme_font_size_override("font_size",15)
	var inset := StyleBoxFlat.new()
	inset.bg_color = Color("#433d32")
	inset.content_margin_left = 8
	search.add_theme_stylebox_override("normal",inset)
	_place(canvas,search,Rect2(382,214,205,32))
	search.text_changed.connect(func(_value: String):
		scroll.scroll_vertical = 0
		_show_entries())
	_place(canvas, scroll, Rect2(136,255,450,345))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entries.add_theme_constant_override("separation", 5)
	scroll.add_child(entries)
	_place(canvas, paper, Rect2(695,134,426,479))
	window_input.connect(func(event: InputEvent):
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("cancel"):
			set_input_as_handled()
			_back())
	close_requested.connect(_back)
	size_changed.connect(_fit)

func _fit() -> void:
	var factor := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	canvas.scale = Vector2.ONE * factor
	canvas.position = (Vector2(size) - DESIGN * factor) * 0.5

func open_book(records: Dictionary) -> void:
	groups = records
	group = "map"
	for key: String in GROUPS:
		var list: Array = groups.get("codex/" + key, [])
		if list.any(func(c: Dictionary) -> bool: return c.get("known",false)):
			group = key
			break
	selected = ""
	popup_centered(Vector2i(get_parent().get_viewport_rect().size))
	_fit()
	_choose_group(group)
	var current := tabs.find_child("BookTab_" + group, true, false) as Button
	current.call_deferred("grab_focus")

func update_records(records: Dictionary) -> void:
	if records == groups: return
	groups = records
	_show_entries()

func _back() -> void:
	hide()
	return_requested.emit()

func _choose_group(key: String) -> void:
	group = key
	selected = ""
	search.text = ""
	for tab: Node in tabs.find_children("BookTab_*","Button",true,false):
		(tab as Button).set_pressed_no_signal(String(tab.name) == "BookTab_" + key)
	scroll.scroll_vertical = 0
	_show_entries()

func _show_entries() -> void:
	_empty(entries)
	item_buttons.clear()
	var all: Array = groups.get("codex/" + group, [])
	var known := all.filter(func(c: Dictionary) -> bool: return c.get("known",false))
	count_label.text = "%s档案     已登记 %d / %d" % [GROUPS[group],known.size(),all.size()]
	var needle := search.text.strip_edges()
	var visible_records := known.filter(func(c: Dictionary) -> bool: return str(c.title).containsn(needle)) if not needle.is_empty() else known.duplicate()
	if not needle.is_empty(): count_label.text = "%s档案    找到 %d 项" % [GROUPS[group],visible_records.size()]
	if needle.is_empty() and known.size() < all.size():
		visible_records.append({"id":"locked","title":"待发现条目","known":false,"remaining":all.size()-known.size()})
	for card: Dictionary in visible_records:
		var id := str(card.id)
		var b := _button(str(card.title))
		b.name = "BookEntry_%d" % item_buttons.size()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 45
		b.toggle_mode = true
		if card.get("known",false): b.icon = _art_for(card)
		b.add_theme_constant_override("icon_max_width",34)
		b.add_theme_constant_override("h_separation",12)
		entries.add_child(b)
		item_buttons.append(b)
		b.pressed.connect(_select.bind(card))
		b.set_meta("entry_id",id)
	if visible_records.is_empty():
		_empty(paper)
		selected = ""
		var message := "没有匹配的已登记条目" if not needle.is_empty() else "此分类暂无条目"
		_text(paper,message,Rect2(0,35,426,49),25,INK)
	else:
		var index := visible_records.find_custom(func(c: Dictionary) -> bool: return str(c.id)==selected)
		_select(visible_records[maxi(0,index)])

func _art_for(card: Dictionary) -> Texture2D:
	var projected := card.duplicate()
	projected.visual_key = Art.long_term_visual_key("codex/" + group, card)
	return Art.texture_for_long_term_card(projected)

func _select(card: Dictionary) -> void:
	selected = str(card.id)
	for b in item_buttons: b.set_pressed_no_signal(b.get_meta("entry_id") == selected)
	_empty(paper)
	var known := bool(card.get("known",false))
	_text(paper, "已登记  /  " + str(GROUPS[group]) if known else "未登记  /  " + str(GROUPS[group]), Rect2(2,0,421,30),17,FADED)
	_text(paper,str(card.title),Rect2(0,35,426,49),32,INK)
	var illustration := _art_for(card) if known else preload("res://assets/ui/hall_insignia/Codex.png")
	var figure := _image(paper,illustration,Rect2(120,106,180,159),true)
	figure.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not known: figure.modulate = Color(0.52,0.46,0.37,0.67)
	var detail := str(card.get("reading_note",card.get("description","")))
	if not known:
		detail = "%s\n尚有 %d 条记录待发现。" % [NOTES.get(group,"首次接触后会在这里登记。"),int(card.get("remaining",0))]
	var facts: Array[String] = []
	for fact: String in card.get("facts",[]):
		if not fact.begins_with("发现状态"): facts.append(fact)
	var notes := ScrollContainer.new()
	notes.name = "ReadingNotes"
	notes.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place(paper,notes,Rect2(4,293,416,176))
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",16)
	notes.add_child(body)
	for paragraph in [detail, "   ·   ".join(facts)]:
		if paragraph.is_empty(): continue
		var line := Label.new()
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.text = paragraph
		line.add_theme_font_override("font",StationStyle.FONT)
		line.add_theme_font_size_override("font_size",19 if paragraph == detail else 17)
		line.add_theme_color_override("font_color",INK if paragraph == detail else FADED)
		body.add_child(line)

func _button(caption: String, dark := false) -> Button:
	var b := Button.new()
	b.text = caption
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",StationStyle.FONT)
	b.add_theme_font_size_override("font_size",18)
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		var box := StyleBoxFlat.new()
		box.content_margin_left = 12
		box.content_margin_right = 10
		box.bg_color = Color("#423b31") if dark else Color("#a8814430")
		if state in ["pressed","hover_pressed"]: box.bg_color = Color("#6a553a") if dark else Color("#b39761")
		elif state == "hover": box.bg_color = Color("#82613775") if not dark else Color("#6a553a")
		elif state == "focus": box.draw_center = false
		box.border_color = Color("#cfa15a") if dark else Color("#8e6a3e")
		if state == "focus": box.set_border_width_all(2)
		else: box.border_width_bottom = 1
		if state in ["pressed","hover_pressed"] and not dark:
			box.border_width_left = 4
			box.border_color = Color("#755635")
		b.add_theme_stylebox_override(state,box)
	for state in ["font_color","font_hover_color","font_focus_color"]:
		b.add_theme_color_override(state,CREAM if dark else INK)
	b.add_theme_color_override("font_pressed_color",CREAM if dark else INK)
	b.add_theme_color_override("font_hover_pressed_color",CREAM if dark else INK)
	return b

func _place(parent: Control, node: Control, rect: Rect2) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size

func _text(parent: Control, caption: String, rect: Rect2, points: int, tint: Color) -> Label:
	var l := Label.new()
	l.text = caption
	l.add_theme_font_override("font",StationStyle.FONT)
	l.add_theme_color_override("font_color",tint)
	l.add_theme_font_size_override("font_size",points)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(parent,l,rect)
	return l

func _image(parent: Control, tex: Texture2D, rect: Rect2, fit := false) -> TextureRect:
	var art := TextureRect.new()
	art.texture = tex
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if fit else TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent,art,rect)
	return art

func _empty(node: Control) -> void:
	for old in node.get_children():
		node.remove_child(old)
		old.queue_free()
