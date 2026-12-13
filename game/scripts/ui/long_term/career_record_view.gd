extends Panel
## Paper insert in the archive. All availability and action payloads stay with the model.

const Catalog := preload("res://scripts/core/content/m7_content_catalog.gd")
const Rules := preload("res://scripts/core/progression/z2_progression_rules.gd")
const Talents := preload("res://scripts/core/progression/z2_talent_catalog.gd")
const Deploy := preload("res://scripts/ui/deploy_prep/deploy_config.gd")
const Desk := preload("res://scripts/ui/deploy_prep/dispatch_desk_art.gd")
const StationSkin := preload("res://scripts/ui/shell/station_ui_skin.gd")
const TEAL := Color("#194e42")
const RUST := Color("#813818")
const RULE := Color("#78452280")

var header: Label
var title: Label
var state: Label
var body: Label
var facts: Label
var hint: Label
var progress: Label
var _fraction := 0.0
var _has_footer := false
var _collection_icons: Array[Texture2D] = []


func _init() -> void:
	name = "ArchiveCaseFile"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", Desk.sheet())
	header = _label("Header", Rect2(26, 13, 176, 33), 16, Desk.OCHRE)
	state = _label("State", Rect2(204, 13, 360, 33), 16, Desk.INK)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title = _label("Title", Rect2(26, 47, 538, 46), 25, Desk.INK)
	body = _label("Body", Rect2(26, 112, 538, 81), 17, Desk.INK, true)
	title.set_meta("long_term_max_font_size", 32)
	facts = _label("Facts", Rect2(26, 199, 538, 155), 17, Desk.INK, true)
	progress = _label("Progress", Rect2(26, 194, 538, 34), 17, TEAL)
	hint = _label("Hint", Rect2(26, 365, 538, 70), 16, Desk.OCHRE, true)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _label(suffix: String, rect: Rect2, font_size: int, ink: Color, wrap := false) -> Label:
	var label := Label.new()
	label.name = "LongTermContentRecord" + suffix
	label.position = rect.position
	label.size = rect.size
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP if wrap else VERTICAL_ALIGNMENT_CENTER
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.set_meta("long_term_base_font_size", font_size)
	label.add_theme_constant_override("line_spacing", 1)
	StationSkin.apply_label(label, ink)
	add_child(label)
	return label


func present(card: Dictionary, workspace: Dictionary, meta: Dictionary) -> void:
	var empty := bool(card.get("empty_state", false))
	var key := str(workspace.get("group_key", ""))
	var actionable := card.has("action") or card.has("tier_actions")
	header.text = str(workspace.get("detail_label", "档案详情"))
	header.visible = not empty
	title.text = str(card.get("title", "档案条目"))
	state.text = "" if empty else str(card.get("state", "已登记"))
	body.text = str(card.get("description", ""))
	hint.text = ""
	hint.size.x = 270 if actionable else 538
	hint.add_theme_color_override("font_color", Desk.OCHRE)
	progress.visible = false
	_collection_icons.clear()
	facts.text = ""
	facts.position.y = 199
	facts.add_theme_color_override("font_color", Desk.INK)
	title.position.y = 20 if empty else 47
	body.position.y = 76 if empty else 112
	title.size.x = size.x - 52
	body.size.x = size.x - 52
	if empty:
		if key == "task_archive/commission_record":
			body.text = "在「出发探索」中选择本局委托。探索结算后，可在这里回看委托要求与结果。"
		elif key == "profile/history" or key == "collection_appearance/settlement_display":
			body.text = "完成一次正式探索并结算后，可在这里查看带回的物资和金币。"
	elif key in ["task_archive/task", "task_archive/achievement"]:
		_goal(card, meta)
	elif key == "talent/tree":
		_talent(card, meta)
	elif card.has("recipe") and card.recipe.get("repeatable", false):
		_recipe(card, meta, key == "research/research_entry")
	else:
		_archive(card, key, meta)
	match state.text:
		"档案只读": state.text = "档案只读，暂时无法保存"
		"探索中": hint.text = "请先结算当前探索。"
		"待教学": hint.text = "从「出发探索」完成 5×5 教学演练后即可合成。"
		"材料占用": hint.text = "材料已被出勤配置占用，请换用仓库中的材料。"
	_has_footer = actionable or not hint.text.is_empty()
	hint.visible = not hint.text.is_empty()
	facts.size.y = (354 if _has_footer else 422) - facts.position.y
	var ink := Desk.OCHRE
	if actionable and (card.has("action") or state.text == "可领取"):
		ink = RUST
	elif state.text.ends_with("已领取") or state.text in ["已完成", "已解锁", "已达成", "已获得"]:
		ink = TEAL
	state.add_theme_color_override("font_color", ink)
	queue_redraw()


func _show_progress(caption: String, current: int, target: int, show_rate := false) -> void:
	if target <= 0:
		return
	_fraction = clampf(float(current) / target, 0.0, 1.0)
	progress.text = "%s   %d / %d" % [caption, current, target]
	if show_rate:
		progress.text += "    %d%%" % roundi(_fraction * 100.0)
	progress.visible = true
	facts.position.y = 263


func _goal(card: Dictionary, meta: Dictionary) -> void:
	var definition: Dictionary = card.get("goal", {})
	var values: Dictionary = card.get("goal_state", {})
	var kind := str(definition.get("kind", ""))
	header.text = {"main": "主线任务", "side": "支线任务", "achievement": "成就"}.get(kind, "进度与奖励")
	var lines := PackedStringArray()
	for line: String in card.get("facts", []):
		if line.begins_with("奖励：") or line.begins_with("第"):
			lines.append(line.replace(" 经验", " 资历经验"))
	facts.text = "\n".join(lines)
	if card.has("tier_actions"):
		header.text = "分档成就"
		if state.text == "未解锁" and meta.get("tutorial_completed") == false:
			body.text = "从「出发探索」完成 5×5 教学演练后开启。\n" + body.text
		return
	var target := int(values.get("target", definition.get("target", 0)))
	_show_progress("进度", mini(int(values.get("progress", 0)), target), target)
	facts.add_theme_color_override("font_color", TEAL)
	match state.text:
		"未解锁":
			var gates := PackedStringArray()
			if meta.get("tutorial_completed") == false:
				gates.append("完成教学")
			var required := int(definition.get("required_main", 0))
			var prerequisite := "M%02d" % required
			if required > 0 and not meta.get("task_states", {}).get(prerequisite, {}).get("achieved", false):
				for main: Dictionary in meta.get("task_definitions", []):
					if main.get("id") == prerequisite:
						gates.append("完成主线「%s」" % main.display_name)
						break
			var opened: bool = meta.get("first_opening_batch_unlocked", false) or meta.get("talent_flags", []).has("z2_talent_15")
			if definition.get("requires_opening_batch_one", false) and not opened:
				gates.append("在天赋中解锁第一批开局效果")
			if gates.size() == 1 and gates[0] == "完成教学":
				hint.text = "从「出发探索」进入 5×5 教学演练，完成后解锁。"
			elif not gates.is_empty():
				hint.text = "解锁条件   " + "、".join(gates)
		"进行中":
			if kind == "main" and Rules.applies_to(meta):
				hint.text = _main_hint(str(card.id), meta)
			if hint.text.is_empty():
				hint.text = "达成目标后，回到这里领取奖励。"
		"已领取":
			state.text = "奖励已领取"


func _main_hint(id: String, meta: Dictionary) -> String:
	match id:
		"M02":
			return "数字是周围八格的雷数。在区域图选暗格插旗。"
		"M03":
			return "任务解锁后可分多局累计，三类都要达标。"
		"M04":
			return "到「天赋」解锁节点。\n除「插旗标记」外，先前解锁的也算。"
		"M05":
			return "出发探索 → 仓库 → 设为出勤\n装备不够时，可在「申领」里购买。"
		"M06":
			return "任务解锁后，选有「隐藏出口」的地图出发。"
		"M07":
			return "只累计任务解锁后的撤离，无需连续。"
		"M08":
			return "任务解锁后可分多局累计，无需出售藏品。"
		"M11":
			var level := int(Rules.map_overrides("classic_13x13_normal").min_profile_level)
			if int(meta.get("profile_level", level)) < level:
				return "达到 Lv.%d 后，选 13×13 普通出发。" % level
			return "只计任务解锁后出发的探索。"
		"M12":
			return _opening_hint(meta)
		"M13":
			return "宝箱有机会开出 4 档藏品，同名的也算。\n在背包里核对「收藏等级」。"
		"M14":
			return "在「出发探索」的「地图」看隐藏出口总数。\n本局要走进每个出口房，光看到标记不算。"
		"M15":
			return "祭坛第 4、5 阶段有机会获得 6 档藏品。\n献祭会消耗生命，可带上治疗补给。"
	return ""


func _opening_hint(meta: Dictionary) -> String:
	var state := Deploy.opening_offer_state({"meta_progress_summary": meta})
	if state.locked:
		return "本局开局准备已锁定，结算后才能重新选择。"
	if not state.qualified:
		var node := Talents.definition("z2_talent_15")
		return "天赋 → 天赋树 → %s · 第 %d 层\n学习「%s」。" % [node.branch_label, node.tier, node.display_name]
	match state.offer.get("status", ""):
		"offered":
			return "出发探索 → 携带清单\n选中一项开局效果，再点「选择此效果」。"
		"selected":
			return "已选开局效果。选 10×10 或 13×13 出发。"
		"skipped":
			return "本次已跳过。结算后回「携带清单」再选。"
	return "出发探索 → 携带清单 → 开局准备\n点「查看三选一」，选中后点「选择此效果」。"


func _recipe(card: Dictionary, meta: Dictionary, archive: bool) -> void:
	var recipe: Dictionary = card.recipe
	var product: Dictionary = card.product
	header.text = "成品用途" if archive else "研究配方"
	if not product.is_empty():
		body.text = str(product.get("short_description", card.description))
		if not archive:
			body.text = body.text.get_slice("\n", 0)
	var lines := PackedStringArray()
	if not recipe.get("prerequisite", "").is_empty():
		lines.append("前置研究   " + str(card.prerequisite_title))
	if not product.is_empty():
		var kind := "装备" if product.item_type == "equipment" else "消耗品"
		if archive:
			lines.append("%s   ·   %d 档   ·   重量 %d" % [kind, int(product.tier), int(product.weight)])
		else:
			lines.append("成品   %s ×%d   ·   %s" % [product.display_name, int(recipe.get("output_count", 1)), kind])
	var gold := int(recipe.get("gold_cost", 0))
	var missing := maxi(0, gold - int(meta.get("gold", 0)))
	lines.append("费用   %d 金币%s" % [gold, "  （还差 %d）" % missing if missing else ""])
	var material := Catalog.item_definition(str(recipe.material_item_id), meta)
	var ready := bool(recipe.get("has_material", card.state != "材料不足"))
	var supply := "已占用" if card.state == "材料占用" else ("已备齐" if ready else "缺少")
	lines.append("材料   %s ×%d  （%s）" % [material.get("display_name", "未知材料"), int(recipe.get("material_count", 1)), supply])
	if recipe.get("material_channel") == "monster" and not ready:
		var maps := PackedStringArray()
		for id in recipe.get("material_map_ids", []):
			var zone := Catalog.map_definition_exact(str(id))
			if not zone.is_empty():
				maps.append(zone.display_name)
		lines.append("掉落   %s" % ("正式探索中的怪物" if maps.is_empty() else "、".join(maps) + "的怪物"))
	facts.text = "\n".join(lines)
	if meta.get("tutorial_completed") == false:
		hint.text = "从「出发探索」完成 5×5 教学演练后即可合成。"
	elif card.has("action"):
		hint.text = "可重复合成，成品入库"
	else:
		hint.text = "研究专属成品，可重复合成。材料需放在仓库中。"


func _talent(card: Dictionary, meta: Dictionary) -> void:
	header.text = "天赋效果"
	body.text = str(card.get("effect_label", ""))
	var lines := PackedStringArray()
	for line: String in card.get("facts", []):
		if line.begins_with("精确效果"):
			continue
		if line.begins_with("消耗"):
			line = "%s   %d 天赋点" % ["已投入" if card.unlocked else "解锁消耗", int(card.cost)]
		lines.append(line)
	facts.text = "\n".join(lines)
	if not card.unlocked and not card.available:
		hint.text = str(card.description)
		if card.reason_code == &"insufficient_talent_points" and str(card.branch_id).begins_with("z2_"):
			var missing := int(card.cost) - int(meta.get("talent_points", 0))
			hint.text = "还差 %d 天赋点。探索新房间和搜索物资可获得天赋点。" % missing
	elif card.available and card.effect_kind == &"opening_effect_batch_unlock":
		hint.text = "仅解锁选择资格"


func _archive(card: Dictionary, key: String, meta: Dictionary) -> void:
	var lines := PackedStringArray()
	for line: String in card.get("facts", []):
		if line != "状态：" + state.text and not line.is_empty():
			lines.append(line)
	match key:
		"task_archive/commission_record":
			header.text = "委托结果"
		"profile/history":
			header.text = "出勤记录"
		"profile/qualification_level":
			header.text = "资历概览"
			var level := int(meta.get("profile_level", 0))
			var base := Catalog.profile_exp_for_level(level, meta)
			var next := Catalog.profile_exp_for_level(level + 1, meta)
			if level > 0 and next > base:
				_show_progress("本级经验", maxi(0, int(meta.get("profile_exp", 0)) - base), next - base)
			elif level == 0 and meta.get("tutorial_completed") == false:
				hint.text = "从「出发探索」进入 5×5 教学演练。"
		"profile/statistics":
			_statistics(card, meta, lines)
		"profile/milestone":
			header.text = "资历里程碑"
			if meta.get("tutorial_completed") == false:
				state.text = "尚未达成"
				body.text = "先完成 5×5 教学演练，再累计资历经验。"
		"profile/title", "profile/badge", "collection_appearance/badge_title":
			_award(card, meta, lines)
		"collection_appearance/unique_display", "collection_appearance/display_content":
			_collection(card, meta, lines, key == "collection_appearance/display_content")
	facts.text = "\n".join(lines)


func _statistics(card: Dictionary, meta: Dictionary, lines: PackedStringArray) -> void:
	var stat := str(card.id).trim_prefix("profile_stat_")
	header.text = "出勤统计"
	if stat == "long_term_gold":
		header.text = "金币余额"
		body.text = "当前持有的金币可用于购买物资和研究合成。"
		var history: Array = meta.get("history_records", [])
		if not history.is_empty() and history.back().has("gold_delta"):
			lines.append("最近一次结算   %+d 金币" % int(history.back().gold_delta))
		return
	var total := int(meta.get("run_count", 0))
	if total == 0:
		body.text = "完成一次正式探索并结算后，可在这里查看各类结果的占比。"
		return
	if stat == "run_count":
		body.text = "已结算 %d 次正式探索。" % total
		_show_progress("成功撤离", int(meta.get("extract_count", 0)), total, true)
		lines.append("成功撤离    %d 次" % int(meta.get("extract_count", 0)))
		lines.append("失败结算    %d 次" % int(meta.get("fail_count", 0)))
		lines.append("主动放弃    %d 次" % int(meta.get("abandon_count", 0)))
		return
	body.text = {
		"extract_count": "成功撤离后，带回的物资会存入仓库。",
		"fail_count": "可在历史战绩中查看保全和损失的物资。",
		"abandon_count": "主动结束的探索会单独计数。",
	}.get(stat, "")
	_show_progress(title.text, int(meta.get(stat, 0)), total, true)
	if card.has("latest_record"):
		var latest: Dictionary = card.latest_record
		lines.append("最近一次   " + str(latest.title))
		for fact: String in latest.get("facts", []):
			if fact.begins_with("记录时间") or fact.begins_with("委托"):
				lines.append(fact)
	else:
		lines.append("当前保留的战绩中暂无此类记录。")


func _award(card: Dictionary, meta: Dictionary, lines: PackedStringArray) -> void:
	var badge: bool = meta.get("badges", []).has(card.title)
	header.text = "徽章收藏" if badge else "称号收藏"
	body.text = "已收录 %d 个称号、%d 枚徽章。" % [meta.get("titles", []).size(), meta.get("badges", []).size()]
	for entry: Dictionary in Catalog.profile_levels():
		if entry.get("badge" if badge else "title", "") != card.title:
			continue
		lines.append("对应里程碑   等级 %d" % int(entry.level))
		lines.append("所需累计经验   %d" % Catalog.profile_exp_for_level(int(entry.level), meta))
		if meta.get("tutorial_completed") == false:
			hint.text = "完成教学后开始登记资历等级。"
		break


func _collection(card: Dictionary, meta: Dictionary, lines: PackedStringArray, details: bool) -> void:
	header.text = "藏品明细" if details else "藏品进度"
	var known: Array = meta.get("collection_discoveries", [])
	for group: Dictionary in meta.get("collection_sets", []):
		if group.get("id") != card.id:
			continue
		var names := PackedStringArray()
		for id in group.item_ids:
			if not known.has(id):
				continue
			var item := Catalog.item_definition(str(id), meta)
			names.append(item.get("display_name", "已登记藏品"))
			var path := str(item.get("icon_path", ""))
			if details and not path.is_empty() and ResourceLoader.exists(path):
				_collection_icons.append(load(path) as Texture2D)
		if details:
			body.text = "藏品带回后即登记，出售后仍可查看。"
			lines.append("、".join(names) if not names.is_empty() else "尚未带回这组藏品。")
			facts.position.y = 269 if not _collection_icons.is_empty() else 199
		else:
			_show_progress("已登记", names.size(), group.item_ids.size())
			var remaining: int = group.item_ids.size() - names.size()
			lines.append("再带回 %d 种未登记藏品即可集齐本组。" % remaining if remaining > 0 else "本组藏品已集齐。")
		break


func _draw() -> void:
	if not header.visible:
		return
	draw_rect(Rect2(26, 100, size.x - 52, 2), RULE)
	if state.visible and state.text.ends_with("已领取"):
		var ink_width := state.get_theme_font("font").get_string_size(state.text, HORIZONTAL_ALIGNMENT_LEFT, -1, state.get_theme_font_size("font_size")).x
		draw_rect(Rect2(state.position.x + state.size.x - ink_width - 9, 12, ink_width + 18, 35), TEAL, false, 2.0)
	for index in _collection_icons.size():
		var tile := Rect2(26 + index * 67, 199, 56, 56)
		draw_rect(tile, Color("#6a421c33"))
		draw_rect(tile, RULE, false, 1.0)
		draw_texture_rect(_collection_icons[index], tile.grow(-4), false)
	if progress.visible:
		draw_rect(Rect2(26, 235, 538, 12), Color("#694321"))
		draw_rect(Rect2(28, 237, 534, 8), Color("#bda37c"))
		if _fraction > 0.0:
			draw_rect(Rect2(28, 237, roundf(534 * _fraction), 8), TEAL)
	if _has_footer:
		draw_rect(Rect2(26, 360, size.x - 52, 2), RULE)
