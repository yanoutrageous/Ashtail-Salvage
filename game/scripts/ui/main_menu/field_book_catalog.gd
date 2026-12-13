extends RefCounted
## Presentation only. Resolve subjects after the discovery check, never from a search query.

const Art := preload("res://scripts/presentation/art25_content_asset_contract.gd")
const Maps := preload("res://scripts/core/content/m7_content_catalog.gd")
const Events := preload("res://scripts/core/content/z1_event_catalog.gd")
const EventCopy := preload("res://scripts/ui/run_surface/z1_event_room_presentation.gd")
const LOCK := preload("res://assets/ui/art22/deploy_prep/icons/claim_locked.png")

const HINTS := {
	"map": "探索新区域后，在这里查阅已登记的地图。",
	"monster": "战斗或研究后，可查阅新登记的怪物特征。",
	"collectible": "把藏品带回基地，翻阅它留下的故事。",
	"equipment": "在基地购买装备，或从探索中带回装备。",
	"consumable": "在基地购买补给，或从探索中带回补给。",
	"event": "探索时遇到事件，做出选择后可在这里回顾。",
	"rule": "继续探索或完成相关研究，解锁更多规则。",
	"lore": "带回特殊物件，查阅它们留下的线索。",
}

# The old generic tile set uses the same emblem for every rule and event.
const ICONS := {
	"map:tutorial_5x5": "ui/salvage_skin/map",
	"monster:slime": "art24/actors/slime/ue_idle",
	"monster:slimeling": "art24/actors/slime/ue_slimeling_idle",
	"monster:bat": "art24/actors/bat/ue_idle_0",
	"monster:drone": "art24/actors/drone/ue_idle_0",
	"rule:mines_and_movement": "ui/minimap/flag_marker",
	"rule:extraction_right": "ui/minimap/extract_icon",
	"rule:protocol_pressure": "items/z1/talent_pressure_reading",
	"rule:backpack_and_salvage": "ui/salvage_skin/backpack",
	"rule:settlement_outcomes": "ui/salvage_skin/contract",
	"event:trader": "props/art07/04_shangren_tai",
	"event:altar": "props/art07/05_yichang_hexin",
	"event:trap": "props/mine_trap",
	"item:eq_goggles": "items/equipment/item_equipment_goggles",
	"item:eq_recovery_bag": "art24/items/world/salvage_satchel",
	"item:eq_old_vest": "ui/deploy/icons/ui_icon_armor",
	"item:con_med_patch": "ui/deploy/icons/ui_icon_bandage",
	"item:con_scan_pin": "art24/items/world/scanner_probe",
	"item:con_stabilizer": "items/consumable/item_consumable_syringe",
	"item:mon_broken_patrol_badge": "items/loadout/company_badge",
	"item:mon_overheated_core": "items/z1/col_20",
	"item:mon_abnormal_instruction": "items/recovered/damaged_circuit",
}

# Only used for registered records whose projection has no reading note.
const NOTES := {
	"rule:mines_and_movement": "房间数字表示周围八格里的雷房数，斜角也算。数字为 0 时，周围没有雷房。\n学会插旗后，在区域图上标出可疑的房间，选另一条路绕开。",
	"rule:extraction_right": "找到撤离点，靠近信标申请撤离。\n先核对携带的物资与预计保全情况。确认撤离才会结束本局。",
	"rule:protocol_pressure": "触雷会让封锁压力升高，撤离协议的数字也可能随之下降。\n协议数字越低，继续深入的风险越高。提前在区域图上找好回程路线。",
	"rule:backpack_and_salvage": "背包容量限制能带多少物资。失败或主动放弃时，抢救容量决定能保住多少。\n结算时选择要保全的物资，留意总重量。消耗品无法保全。",
	"rule:settlement_outcomes": "正式探索中，确认撤离后结算收益和回收物。失败或主动放弃时，已锁定的安全收益仍会保留。\n教学演练单独记录完成进度，演练物资不会带回仓库。",
	"monster:slime": "会靠近回收员，蓄力后在近处发起攻击。\n大个体散开后，还要留意身边的小个体。",
	"monster:slimeling": "从大个体分裂出来的小团块，喜欢贴身追赶。留出移动空间，别被围在墙角。",
	"monster:bat": "会在远处瞄准。看清它面朝的方向，向侧面移动。",
	"monster:drone": "短暂瞄准后放出持续光束，随后退开。等光束消失再穿过。",
	"monster:z1_monster_m01": "近处震动刚停，外圈还会再震一次。留意脚下的环形标记。",
	"monster:z1_monster_m02": "飞出的光点会折返。让开去路后，先看清它的回程。",
	"monster:z1_monster_m03": "会沿着标出的直线冲过来。看准方向，往轨迹两侧让开。",
	"monster:z1_monster_m04": "正面的护板会挡下大部分伤害。它转身时，侧面会露出来。",
	"monster:z1_monster_m05": "会把刚才站过的位置框起来。方框消失前，别急着走回头路。",
	"monster:z1_monster_m06": "受到连续打击后会反击。留意它面前的扇形区域。",
	"monster:z1_monster_m07": "光束沿上、下、左、右四个方向同时展开。斜角处留着空隙。",
	"monster:z1_monster_m08": "磁力会把前方扇形范围内的回收员拉近。往侧面离开吸引区。",
	"monster:z1_monster_m09": "广播沿直线传出，命中会增加封锁压力。留意广播口朝向。",
	"monster:z1_monster_m10": "受损后会找插座修理自己。站到插座旁可以打断修理。",
	"monster:z1_monster_m11": "地面会出现一条传送带，把站在上面的人推开。横向走出带面。",
	"monster:z1_monster_m12": "会在身前横拉一段通电缆索。沿着缆索绕到尽头再通过。",
	"monster:z1_monster_m13": "跳起前会标出落点。先离开圆圈，再看它落在哪里。",
	"monster:z1_monster_m14": "回收员一出手，倒影也会跟着动。留意它身前的扇形区域。",
}


static func icon(group: String, card: Dictionary) -> Texture2D:
	if not card.get("known", false):
		return LOCK
	if card.id in ["item:con_ration", "item:con_tape_roll", "item:con_calm_candy", "item:eq_edge_opener", "item:eq_signal_pin", "event:dice"]:
		return null
	if ICONS.has(card.id):
		return load("res://assets/%s.png" % ICONS[card.id])
	var projected := card.duplicate()
	projected.visual_key = Art.long_term_visual_key("codex/" + group, card)
	return Art.texture_for_long_term_card(projected)


# Tiny ink symbols for the entries without a matching inventory icon. The
# full-size specimens live only on the open page, never on every list row.
static func draw_stamp(row: Button, id: String) -> void:
	const INK := Color("#381e17")
	const GOLD := Color("#e4a445")
	const CREAM := Color("#ffe395")
	const BLUE := Color("#368481")
	row.draw_set_transform(Vector2(36, row.size.y * 0.5), -0.24)
	match id:
		"item:con_ration":
			row.draw_rect(Rect2(-20, -11, 40, 24), INK)
			row.draw_rect(Rect2(-18, -9, 36, 19), GOLD)
			row.draw_rect(Rect2(-17, -10, 33, 16), CREAM)
			for x in [-3, 4, 11]:
				for y in [-6, 2]:
					row.draw_rect(Rect2(x, y, 3, 3), INK)
			row.draw_rect(Rect2(-16, -11, 9, 23), BLUE)
		"item:con_tape_roll":
			row.draw_rect(Rect2(-4, -14, 25, 12), INK)
			row.draw_rect(Rect2(-4, -12, 23, 7), GOLD)
			row.draw_circle(Vector2(0, 1), 16, INK)
			row.draw_circle(Vector2(-4, 0), 15, INK)
			row.draw_arc(Vector2(-4, 0), 9, 0, TAU, 12, GOLD, 9)
			row.draw_arc(Vector2(-4, 0), 6, 0, TAU, 12, CREAM, 3)
		"item:con_calm_candy":
			for s in [-1,1]:
				row.draw_colored_polygon(PackedVector2Array([Vector2(0,0), Vector2(18*s,-10), Vector2(18*s,10)]), GOLD)
			row.draw_circle(Vector2.ZERO, 12, INK)
			row.draw_circle(Vector2.ZERO, 10, BLUE)
			row.draw_circle(Vector2(-3,-3), 3, CREAM)
		"item:eq_signal_pin":
			row.draw_set_transform(Vector2(36, row.size.y * 0.5), -0.74)
			row.draw_rect(Rect2(-20, -2, 36, 4), INK)
			row.draw_rect(Rect2(-13, -8, 25, 16), INK)
			row.draw_rect(Rect2(-12, -7, 23, 14), GOLD)
			row.draw_rect(Rect2(-8, -7, 14, 14), Color("#534747"))
			row.draw_rect(Rect2(-5, -3, 8, 6), Color("#ff7052"))
			row.draw_arc(Vector2(16, 0), 4, 0, TAU, 8, INK, 4)
			row.draw_arc(Vector2(16, 0), 4, 0, TAU, 8, GOLD, 2)
		"item:eq_edge_opener":
			row.draw_rect(Rect2(-19, -8, 38, 22), INK)
			row.draw_rect(Rect2(-17, -6, 34, 17), GOLD)
			row.draw_rect(Rect2(-13, -10, 26, 15), Color("#616673"))
			row.draw_rect(Rect2(-11, -8, 22, 6), Color("#cfd9ce"))
		"event:dice":
			row.draw_rect(Rect2(-15, -14, 30, 31), INK)
			row.draw_rect(Rect2(-13, -12, 26, 25), CREAM)
			for p in [Vector2(-7,-7), Vector2(-7,7), Vector2(7,-7), Vector2(7,7), Vector2.ZERO]:
				row.draw_circle(p, 2.6, Color("#922d1b"))
	row.draw_set_transform(Vector2.ZERO)


static func reading(group: String, card: Dictionary) -> String:
	if not card.get("known", false):
		return HINTS[group]
	var note := str(card.get("reading_note", "")).strip_edges()
	if not note.is_empty():
		return note.replace("不是 unique", "不属于唯一物品").replace("后续图鉴/研究接口材料", "可作研究材料")
	var description := str(card.get("description", ""))
	if not description.is_empty() and description != "该条目已永久登记。":
		return description
	var subject := StringName(str(card.id).get_slice(":", 1))
	if group == "event":
		var event := Events.definition(subject)
		return EventCopy.near_summary(subject, event.get("description", description))
	if group == "map":
		var area := Maps.map_definition_exact(subject)
		if not area.is_empty():
			return "%d × %d 格　雷房 %d 间\n固定撤离点 %d 处　隐藏撤离点 %d 处" % [
				area.width, area.height, area.mine_count, area.visible_exit_count, area.hidden_exit_count]
	return NOTES.get(card.id, description)
