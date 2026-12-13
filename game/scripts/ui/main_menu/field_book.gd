extends Window
## Read-only field catalogue. Only the long-term projection decides what is known.
signal return_requested

const Catalog := preload("res://scripts/ui/main_menu/field_book_catalog.gd")
const Exhibit := preload("res://scripts/ui/main_menu/field_book_exhibit.gd")
const UISkin := preload("res://scripts/presentation/art10_ui_skin_kit.gd")
const Desk := preload("res://scripts/ui/deploy_prep/dispatch_desk_art.gd")
const FONT := preload("res://assets/fonts/PlayerUIFont.tres")
const GROUPS := {"map":"地图", "monster":"怪物", "collectible":"藏品", "equipment":"装备", "consumable":"补给", "event":"事件", "rule":"规则", "lore":"世界观"}
const MARKS := [
	preload("res://assets/ui/salvage_skin/map.png"),
	preload("res://assets/ui/minimap/monster_icon.png"),
	preload("res://assets/ui/salvage_skin/chest.png"),
	preload("res://assets/items/equipment/item_equipment_goggles.png"),
	preload("res://assets/ui/salvage_skin/medkit.png"),
	preload("res://assets/ui/hall_insignia/briefing.png"),
	preload("res://assets/ui/salvage_skin/contract.png"),
	preload("res://assets/ui/salvage_skin/book.png"),
]
const DESIGN := Vector2(1280, 720)
const INK := Color("#382315")
const FADED := Color("#684825")
const RED := Color("#883920")
const CREAM := Color("#fff0c7")

var canvas := Control.new()
var tabs := Control.new()
var entries := VBoxContainer.new()
var scroll := ScrollContainer.new()
var paper := Control.new()
var page := VBoxContainer.new()
var reading_font := FONT.duplicate() as FontVariation
var heading: Label
var details: Label
var notes := ScrollContainer.new()
var body := VBoxContainer.new()
var search := LineEdit.new()
var count_label: Label
var reminder: Control
var hint: Label
var clear_search: Button
var total_label: Label
var shortcuts: Label
var page_number: Label
var prev: Button
var next: Button
var back: Button
var groups: Dictionary = {}
var group := ""
var selected := ""
var item_buttons: Array[Button] = []
var _cards: Array = []
var _index := -1
var _scale := 1.0
var _row_height := 58
var _page_card: Dictionary = {}


func _ready() -> void:
	borderless = true
	transient = true
	exclusive = true
	title = "回收图鉴"
	add_child(canvas)
	canvas.size = DESIGN
	_image(canvas, preload("res://assets/ui/outfitter/workshop.webp"), Rect2(Vector2.ZERO, DESIGN), false).modulate = Color("#555455")
	_bind_book()
	Desk.panel(canvas, "TitleBoard", Rect2(21, 6, 262, 59), Desk.surface(Desk.WOOD, 14))
	_image(canvas, preload("res://assets/ui/hall_insignia/Codex.png"), Rect2(42, 9, 53, 53))
	_text(canvas, "回收图鉴", Rect2(100, 7, 164, 54), 32, CREAM)
	total_label = _text(canvas, "", Rect2(308, 10, 221, 48), 20, CREAM)
	shortcuts = _text(canvas, "← → 分类    ↑ ↓ 条目    Ctrl+F 查找", Rect2(531, 10, 490, 48), 18, Color("#e6d5b1"))
	back = _button("BookReturn", "Esc  返回大厅")
	_place(canvas, back, Rect2(1035, 10, 207, 48))
	_wood(back)
	back.pressed.connect(_back)
	_build_tabs()
	_build_index()
	_build_reader()
	close_requested.connect(_back)
	size_changed.connect(_fit)
	visibility_changed.connect(func():
		if not visible:
			_empty(body))
	if get_parent().has_signal("ui_scale_changed"):
		get_parent().connect("ui_scale_changed", _set_scale, CONNECT_DEFERRED)


# Trace the existing trim and bookmark so the tabletop outside the binding
# doesn't leave a second rectangular background over the workshop.
func _bind_book() -> void:
	var binding := Polygon2D.new()
	binding.texture = preload("res://assets/ui/field_desk/field_book.webp")
	binding.position = Vector2(90, 65)
	binding.scale = Vector2(1172, 650) / binding.texture.get_size()
	binding.polygon = PackedVector2Array([
		Vector2(15, 41), Vector2(23, 18), Vector2(38, 11), Vector2(628, 10),
		Vector2(659, 20), Vector2(691, 10), Vector2(1284, 11), Vector2(1297, 20),
		Vector2(1304, 39), Vector2(1304, 810), Vector2(1295, 831), Vector2(1280, 838),
		Vector2(700, 838), Vector2(677, 846), Vector2(677, 871), Vector2(659, 859),
		Vector2(640, 871), Vector2(640, 846), Vector2(610, 838), Vector2(37, 838),
		Vector2(21, 828), Vector2(15, 809)])
	binding.uv = binding.polygon
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://assets/ui/field_desk/paper_finish.gdshader")
	binding.material = finish
	canvas.add_child(binding)


func _build_tabs() -> void:
	_place(canvas, tabs, Rect2(10, 110, 143, 524))
	for i in GROUPS.size():
		var key: String = GROUPS.keys()[i]
		var tab := _button("BookTab_" + key, "")
		tab.toggle_mode = true
		_place(tabs, tab, Rect2(0, i * 66, 142, 60))
		_wood(tab)
		_image(tab, MARKS[i], Rect2(12, 10, 39, 39))
		_text(tab, GROUPS[key], Rect2(51, 1, 83, 30), 20, CREAM).name = "Caption"
		_text(tab, "", Rect2(51, 28, 83, 27), 16, Color("#e3c493")).name = "Progress"
		tab.pressed.connect(_choose_group.bind(key))


func _build_index() -> void:
	count_label = _text(canvas, "", Rect2(169, 116, 212, 47), 28, INK)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	search.name = "BookSearch"
	search.placeholder_text = "搜索本类已登记项"
	search.clear_button_enabled = true
	search.add_theme_font_override("font", FONT)
	search.add_theme_color_override("font_color", CREAM)
	search.add_theme_color_override("font_placeholder_color", Color("#dac6a8"))
	search.add_theme_color_override("caret_color", CREAM)
	search.add_theme_color_override("clear_button_color", CREAM)
	var inset := Desk.surface(Desk.IRON, 9)
	inset.content_margin_left = 14
	inset.content_margin_right = 12
	search.add_theme_stylebox_override("normal", inset)
	search.add_theme_stylebox_override("focus", _outline(Color("#f6c161")))
	_place(canvas, search, Rect2(385, 118, 249, 43))
	search.text_changed.connect(func(_value: String): _show_entries())
	_rule(canvas, Rect2(161, 171, 477, 5))
	_setup_scroll(canvas, scroll, entries, Rect2(164, 186, 475, 430))
	scroll.name = "BookIndex"
	scroll.follow_focus = true
	entries.add_theme_constant_override("separation", 4)
	clear_search = _button("BookClear", "清空搜索")
	_place(canvas, clear_search, Rect2(310, 248, 184, 46))
	_wood(clear_search)
	clear_search.pressed.connect(func():
		search.text = ""
		_show_entries()
		search.grab_focus())
	reminder = Control.new()
	_place(canvas, reminder, Rect2(169, 488, 455, 124))
	reminder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rule(reminder, Rect2(0, 0, 451, 4))
	_image(reminder, preload("res://assets/ui/salvage_skin/book.png"), Rect2(6, 24, 68, 72))
	hint = _text(reminder, "", Rect2(89, 10, 362, 107), 18, FADED)
	hint.name = "Hint"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _build_reader() -> void:
	_place(canvas, paper, Rect2(711, 114, 473, 525))
	_place(paper, page, Rect2(0, 0, 473, 457))
	heading = _label("", 32, INK)
	heading.name = "BookTitle"
	details = _label("", 17, RED)
	for caption in [heading, details]:
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.add_theme_font_override("font", reading_font)
		page.add_child(caption)
	_setup_scroll(page, notes, body, Rect2())
	notes.name = "ReadingNotes"
	notes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rule(paper, Rect2(0, 462, 473, 5))
	prev = _button("BookPrevious", "‹ 上一条")
	next = _button("BookNext", "下一条 ›")
	for b in [prev, next]:
		_place(paper, b, Rect2(0 if b == prev else 331, 476, 142, 42))
		b.add_theme_stylebox_override("normal", Desk.surface(Desk.WOOD, 10))
		b.add_theme_stylebox_override("hover", Desk.surface(Desk.GOLD, 9))
		b.add_theme_stylebox_override("pressed", Desk.surface(Desk.IRON, 9))
		b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		b.add_theme_stylebox_override("focus", _outline(Color("#a1521b")))
		b.add_theme_color_override("font_color", CREAM)
		b.add_theme_color_override("font_focus_color", CREAM)
		b.add_theme_color_override("font_hover_color", INK)
		b.add_theme_color_override("font_pressed_color", CREAM)
		b.add_theme_color_override("font_disabled_color", Color("#846346"))
		b.pressed.connect(_step.bind(-1 if b == prev else 1))
	page_number = _text(paper, "", Rect2(147, 474, 179, 46), 18, FADED)
	page_number.add_theme_font_override("font", reading_font)
	page_number.add_theme_constant_override("line_spacing", 0)
	notes.get_v_scroll_bar().changed.connect(_pagination)


func _fit() -> void:
	var factor := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	canvas.scale = Vector2.ONE * factor
	canvas.position = (Vector2(size) - DESIGN * factor) * 0.5


func open_book(records: Dictionary) -> void:
	_set_scale(UISkin.runtime_ui_scale_factor())
	_index_groups(records)
	group = "map"
	for key: String in GROUPS:
		if _known(key).size() > 0:
			group = key
			break
	popup_centered(Vector2i(get_parent().get_viewport_rect().size))
	_fit()
	_choose_group(group)
	_tab(group).grab_focus.call_deferred()


func _set_scale(factor: float) -> void:
	_scale = factor
	_page_card = {}
	for key: String in GROUPS:
		var tab := _tab(key)
		tab.get_node("Caption").add_theme_font_size_override("font_size", _points(19, 24))
		tab.get_node("Progress").add_theme_font_size_override("font_size", _points(15, 19))
	search.add_theme_font_size_override("font_size", _points(17, 24))
	count_label.add_theme_font_size_override("font_size", _points(28, 34))
	total_label.add_theme_font_size_override("font_size", _points(20, 24))
	shortcuts.add_theme_font_size_override("font_size", _points(18, 22))
	page_number.add_theme_font_size_override("font_size", _points(18, 20))
	heading.add_theme_font_size_override("font_size", _points(32, 40))
	details.add_theme_font_size_override("font_size", _points(17))
	var large := factor >= 1.25
	_row_height = 68 if large else 58
	scroll.size.y = (_row_height + 4) * (6 if large else 7) - 4
	# Tighten only the page leading. Keep the actual pixel glyphs at the requested size.
	reading_font.spacing_top = -3 if large else 0
	reading_font.spacing_bottom = reading_font.spacing_top
	for section in [page, body]:
		section.add_theme_constant_override("separation", 4 if large else 11)
	hint.add_theme_font_size_override("font_size", _points(18, 22))
	for b in [prev, next, back, clear_search]:
		b.add_theme_font_size_override("font_size", _points(19, 24))
	if visible and not group.is_empty():
		_show_entries(true)


func _index_groups(records: Dictionary) -> bool:
	var current_changed := false
	var total := 0
	var known := 0
	for key: String in GROUPS:
		var name_key := "codex/" + key
		var all: Array = records.get(name_key, [])
		var count := 0
		for card: Dictionary in all:
			if card.get("known", false):
				count += 1
		total += all.size()
		known += count
		if groups.get(name_key) == all:
			continue
		groups[name_key] = all.duplicate(true)
		current_changed = current_changed or key == group
		var tab := _tab(key)
		tab.get_node("Progress").text = "%d / %d" % [count, all.size()]
		tab.accessibility_name = "%s，已登记 %d 项，共 %d 项" % [GROUPS[key], count, all.size()]
	total_label.text = "已登记  %d / %d" % [known, total]
	return current_changed


func update_records(records: Dictionary) -> void:
	if _index_groups(records) and visible:
		_show_entries(true)


func _back() -> void:
	if not visible:
		return
	hide()
	return_requested.emit()
	# The lobby queues its default focus while processing return_requested.
	var menu := get_parent().get_node_or_null("MainMenuShell") as Control
	if menu and menu.is_visible_in_tree():
		var shortcut := menu.find_child("Codex", true, false) as Button
		if shortcut and shortcut.is_visible_in_tree():
			shortcut.grab_focus.call_deferred()


func _tab(key: String) -> Button:
	return tabs.get_node("BookTab_" + key) as Button


func _choose_group(key: String) -> void:
	group = key
	_page_card = {}
	selected = ""
	search.text = ""
	for id: String in GROUPS:
		var tab := _tab(id)
		tab.set_pressed_no_signal(id == group)
		tab.position.x = 8 if id == group else 0
		tab.get_node("Caption").add_theme_color_override("font_color", INK if id == group else CREAM)
		tab.get_node("Progress").add_theme_color_override("font_color", INK if id == group else Color("#e3c493"))
	_show_entries()


func _known(key: String) -> Array:
	return groups["codex/" + key].filter(func(c: Dictionary) -> bool: return c.get("known", false))


func _show_entries(refresh := false) -> void:
	var owner_control := gui_get_focus_owner()
	var focused := owner_control is Button and item_buttons.has(owner_control)
	var old_offset := notes.scroll_vertical
	var old_id := selected
	var was_undiscovered := selected == "locked" and _cards.size() == 1
	_empty(entries)
	item_buttons.clear()
	_cards = _known(group)
	var remaining: int = groups["codex/" + group].size() - _cards.size()
	var needle := search.text.strip_edges()
	count_label.text = GROUPS[group] + "目录"
	if not needle.is_empty():
		_cards = _cards.filter(func(c: Dictionary) -> bool: return str(c.title).containsn(needle))
		count_label.text = "找到 %d 项" % _cards.size()
	elif remaining > 0:
		_cards.append({"id":"locked", "title":"待发现条目", "known":false, "remaining":remaining})
	for card: Dictionary in _cards:
		_add_entry(card)
	clear_search.visible = _cards.is_empty() and not needle.is_empty()
	var locked_only: bool = _cards.size() == 1 and not _cards[0].known
	var inventory := group in ["equipment", "consumable", "collectible", "lore"]
	reminder.visible = locked_only or (inventory and needle.is_empty() and _cards.size() in [2, 3, 4])
	if locked_only:
		hint.text = "左侧书签标着已登记数和总数。\n点选有记录的分类即可翻阅。"
	elif reminder.visible:
		hint.text = "物品售出或用完后，档案仍会保留。\n当前数量请到仓库查看。"
	if not refresh:
		scroll.scroll_vertical = 0
	_index = _cards.find_custom(func(c: Dictionary) -> bool: return c.id == selected)
	if _cards.is_empty():
		selected = ""
		_page_card = {}
		_empty(body)
		notes.scroll_vertical = 0
		var empty_art := _image(body, preload("res://assets/ui/art22/deploy_prep/icons/objective_scan.png"), Rect2(0, 0, 122, 122))
		empty_art.custom_minimum_size.y = 167
		heading.text = "没有匹配的已登记条目" if not needle.is_empty() else "本类暂无条目"
		details.hide()
		if not needle.is_empty():
			_paragraph("换个名称试试，或清空搜索框查看本类目录。", 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_paragraph(Catalog.HINTS[group], 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
		_pagination()
		if focused:
			search.grab_focus()
		return
	if was_undiscovered and _cards.size() > 1:
		_index = 0
	_select(maxi(_index, 0), focused)
	if refresh and selected == old_id:
		notes.scroll_vertical = old_offset
	# The row may move when a new discovery changes the order. Wait for the
	# rebuilt column's scroll limits, even when focus belongs to the search box.
	await get_tree().process_frame
	if visible and _index >= 0:
		scroll.ensure_control_visible(item_buttons[_index])


func _add_entry(card: Dictionary) -> void:
	var index := item_buttons.size()
	var b := _button("BookEntry_%d" % index, card.title)
	b.set_meta("entry_id", card.id)
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = _row_height
	b.toggle_mode = true
	b.icon = Catalog.icon(group, card)
	b.add_theme_constant_override("icon_max_width", 43)
	b.add_theme_constant_override("h_separation", 16)
	b.add_theme_font_size_override("font_size", _points(21))
	_entry_face(b)
	entries.add_child(b)
	b.pressed.connect(_select.bind(index))
	var mark := "%02d" % (index + 1) if card.known else "余 %d" % card.remaining
	b.draw.connect(_mark.bind(b, mark))
	item_buttons.append(b)


func _mark(b: Button, mark: String) -> void:
	if b.icon == null:
		Catalog.draw_stamp(b, b.get_meta("entry_id"))
	var x := b.size.x - 74.0
	var point := _points(16, 20)
	var y := (b.size.y - FONT.get_height(point)) * 0.5 + FONT.get_ascent(point)
	b.draw_string(FONT, Vector2(x, roundf(y)), mark, HORIZONTAL_ALIGNMENT_CENTER, 65, point, CREAM if b.button_pressed else FADED)


func _select(index: int, focus := true) -> void:
	_index = index
	var card: Dictionary = _cards[index]
	selected = card.id
	for i in item_buttons.size():
		item_buttons[i].set_pressed_no_signal(i == index)
	var row := item_buttons[index]
	if focus:
		row.grab_focus()
	if _page_card == card:
		_pagination()
		return
	_page_card = card
	_empty(body)
	notes.scroll_vertical = 0
	heading.text = card.title
	var facts: Array[String] = []
	if card.known:
		for fact: String in card.get("facts", []):
			if not fact.begins_with("发现状态"):
				facts.append(fact)
	else:
		facts.append("还有 %d 条待发现" % card.remaining)
	var stamp: String = "已登记" if card.known else GROUPS[group]
	if not facts.is_empty():
		stamp += " · " + " · ".join(facts)
	details.text = stamp
	details.show()
	var mount := Control.new()
	mount.custom_minimum_size.y = 126 if _scale >= 1.4 else 175
	mount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(mount)
	var figure := Exhibit.new()
	figure.name = "BookIllustration"
	mount.add_child(figure)
	var archive := get_parent().get_node_or_null("LongTermShell")
	var reduced: bool = UISkin.reduce_motion_enabled() or (archive != null and archive.is_reduced_motion_enabled())
	figure.depict(selected if card.known else "", row.icon, reduced)
	figure.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mount.draw.connect(_draw_mount.bind(mount, figure.stage != null))
	var text := Catalog.reading(group, card)
	var parts := text.split("\n", true, 1)
	var align := HORIZONTAL_ALIGNMENT_CENTER if not card.known or group == "map" else HORIZONTAL_ALIGNMENT_LEFT
	if not text.is_empty():
		_paragraph(parts[0], 20, INK, align)
	if parts.size() > 1:
		_paragraph(parts[1], 19, FADED, align)
	_pagination()


func _paragraph(value: String, points: int, color: Color, align: HorizontalAlignment) -> void:
	var line := _label(value, _points(points), color)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.horizontal_alignment = align
	line.add_theme_font_override("font", reading_font)
	line.add_theme_constant_override("line_spacing", 0 if _scale >= 1.25 else 2)
	if align == HORIZONTAL_ALIGNMENT_LEFT:
		var margin := StyleBoxEmpty.new()
		margin.content_margin_left = 14
		margin.content_margin_right = 12
		line.add_theme_stylebox_override("normal", margin)
	body.add_child(line)


func _draw_mount(node: Control, rotatable: bool) -> void:
	var center := (node.size * 0.5).round()
	var faint := Color("#87522242")
	var radius := center.y - 5
	for r in [radius - 4, radius]:
		node.draw_arc(center, r, 0, TAU, 96, faint, 1.0, true)
	for i in 32:
		var axis := Vector2.from_angle(i * TAU / 32.0)
		node.draw_line(center + axis * (radius - 9), center + axis * (radius if i % 4 == 0 else radius - 5), faint, 1.2, true)
	for side in [-1.0, 1.0]:
		var at := center + Vector2(178 * side, 0)
		node.draw_line(at + Vector2(-34, 0), at + Vector2(34, 0), faint)
		node.draw_colored_polygon(PackedVector2Array([at + Vector2(-6,0), at + Vector2(0,-4), at + Vector2(6,0), at + Vector2(0,4)]), Color("#844a2599"))
	if rotatable:
		node.draw_set_transform(center + Vector2(0, radius * 0.72), 0, Vector2(1, 0.11))
		for r in [100, 80, 65]:
			node.draw_circle(Vector2.ZERO, r, Color("#56281612"))
		node.draw_set_transform(Vector2.ZERO)
		node.draw_string(FONT, Vector2(node.size.x - 104, node.size.y - 10), "拖动旋转", HORIZONTAL_ALIGNMENT_CENTER, 100, _points(15, 20), FADED)


func _pagination() -> void:
	var count := _cards.size()
	if count > 0 and not _cards.back().known:
		count -= 1
	prev.visible = count > 0 and (count > 1 or selected == "locked")
	next.visible = prev.visible
	prev.disabled = _index <= 0
	next.disabled = _index >= count - 1
	page_number.text = "%d / %d" % [_index + 1, count] if _index >= 0 and _index < count else ""
	if notes.get_v_scroll_bar().visible:
		page_number.text += "\nPgUp / PgDn 翻页"


func _step(delta: int) -> void:
	if _index + delta >= 0 and _index + delta < _cards.size():
		_select(_index + delta)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("cancel"):
		set_input_as_handled()
		_back()
		return
	if not event is InputEventKey or not event.pressed:
		return
	if event.ctrl_pressed and event.keycode == KEY_F:
		search.grab_focus()
		search.select_all()
	elif event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		notes.scroll_vertical += roundi(notes.size.y * 0.82) * (1 if event.keycode == KEY_PAGEDOWN else -1)
	elif search.has_focus():
		if event.keycode not in [KEY_DOWN, KEY_ENTER, KEY_KP_ENTER] or _cards.is_empty():
			return
		_select(maxi(0, _index))
	elif event.keycode in [KEY_UP, KEY_DOWN]:
		_step(1 if event.keycode == KEY_DOWN else -1)
	elif event.keycode in [KEY_LEFT, KEY_RIGHT]:
		var i := GROUPS.keys().find(group) + (1 if event.keycode == KEY_RIGHT else -1)
		_choose_group(GROUPS.keys()[posmod(i, GROUPS.size())])
		_tab(group).grab_focus()
	elif event.keycode in [KEY_HOME, KEY_END] and not _cards.is_empty():
		_select(0 if event.keycode == KEY_HOME else _cards.size() - 1)
	else:
		return
	set_input_as_handled()


func _setup_scroll(parent: Control, pane: ScrollContainer, column: VBoxContainer, rect: Rect2) -> void:
	_place(parent, pane, rect)
	pane.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pane.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.add_child(column)
	# A scroll reset can be sorted before the new children have their minimum size.
	column.minimum_size_changed.connect(pane.queue_sort, CONNECT_DEFERRED)
	var bar := pane.get_v_scroll_bar()
	bar.custom_minimum_size.x = 10
	bar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["scroll", "grabber", "grabber_highlight", "grabber_pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#693c1d30") if state == "scroll" else (Color("#95643b") if state == "grabber" else RED)
		box.set_corner_radius_all(4)
		box.set_content_margin_all(5)
		bar.add_theme_stylebox_override(state, box)


func _button(id: String, caption: String) -> Button:
	var b := Button.new()
	b.name = id
	b.text = caption
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", FONT)
	return b


func _wood(b: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var active: bool = state.contains("pressed")
		var box := Desk.surface(Desk.GOLD if active else Desk.WOOD, 12)
		if state.contains("hover"):
			box.modulate_color = Color(1.25, 1.22, 1.17)
		b.add_theme_stylebox_override(state, box)
		b.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", INK if active else CREAM)
	b.add_theme_color_override("font_focus_color", CREAM)
	b.add_theme_stylebox_override("focus", _outline(Color("#ffe1a0")))


func _entry_face(b: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var active: bool = state.contains("pressed")
		var box: StyleBox
		if active:
			var leather := Desk.surface(Desk.IRON, 10)
			leather.modulate_color = Color(0.70, 1.72, 1.58) if state == "pressed" else Color(0.89, 2.14, 2.03)
			box = leather
		else:
			var rule := StyleBoxFlat.new()
			rule.bg_color = Color("#a56a2c50") if state == "hover" else Color("#9a602013")
			rule.border_color = Color("#865d3866")
			rule.border_width_bottom = 1
			box = rule
		box.content_margin_left = 14 if b.icon != null else 73
		box.content_margin_right = 78
		b.add_theme_stylebox_override(state, box)
		b.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", CREAM if active else INK)
	b.add_theme_color_override("font_focus_color", INK)
	b.add_theme_stylebox_override("focus", _outline(Color("#ac5c1d")))


func _outline(color: Color) -> StyleBoxFlat:
	var outline := StyleBoxFlat.new()
	outline.draw_center = false
	outline.set_border_width_all(2)
	outline.border_color = color
	return outline


func _rule(parent: Control, rect: Rect2) -> void:
	var rule := _image(parent, preload("res://assets/ui/outfitter/ink_rule.webp"), rect, false)
	rule.modulate = Color(1, 1, 1, 0.54)


func _points(base: int, cap := 48) -> int:
	return mini(cap, roundi(base * _scale))


func _place(parent: Control, node: Control, rect: Rect2) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size


func _label(value: String, points: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size", points)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _text(parent: Control, value: String, rect: Rect2, points: int, tint: Color) -> Label:
	var label := _label(value, points, tint)
	_place(parent, label, rect)
	return label


func _image(parent: Control, texture: Texture2D, rect: Rect2, fit := true) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if fit else TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent, art, rect)
	return art


func _empty(node: Control) -> void:
	for old in node.get_children():
		node.remove_child(old)
		old.queue_free()
