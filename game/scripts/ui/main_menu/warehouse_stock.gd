extends RefCounted
## A read-only catalogue of the available instances in the lobby save summary.

const KIND_ORDER := ["equipment", "consumable", "collectible", "repair", "special"]
const ItemRarity := preload("res://scripts/presentation/item_rarity_descriptor.gd")
const RECEIPT_FIELDS := {
	"instance_id": null, "quantity": null, "source": null, "source_label": null, "location_state": null,
	"origin_action_id": null, "origin_run_id": null, "room_pos": null, "acquired_sequence": null
}
const PARAM_LABELS := {
	"max_hits":"抵挡次数", "max_reduction":"减免上限", "per_source":"按来源结算",
	"departure_shield":"入场护盾", "per_clear_capacity":"每次清场容量", "shield_cap":"护盾上限",
	"duration_seconds":"持续秒数", "pressure_cost":"压力代价", "max_hp_cost":"生命上限代价", "distance":"距离",
	"pressure_reduction":"压力减免", "next_pressure_reduction":"下次压力减免", "min_block":"最低抵挡",
	"max_items":"件数上限", "cleanse_count":"净化次数", "life_saves":"保命次数", "life_save_hp":"保命后生命",
	"min_remaining_damage":"最低承伤", "max_hp_delta":"生命上限变化", "min_gold_gain":"最低金币",
	"max_black_currency":"黑币上限", "max_collectible_tier":"藏品品阶上限", "min_salvage_weight":"最低抢救重量",
	"backpack_capacity_delta":"背包容量变化", "total_capacity_bonus_cap":"容量加成上限", "reward_cap":"收益上限",
	"per_room_limit":"每房间上限", "ordinary_clear_pressure":"清场压力", "requires_max_hp_above":"所需生命上限",
	"required_hp_below_percent":"触发生命百分比", "predicted_hp_below_percent":"预计生命百分比",
	"healing_reduce_percent":"治疗削减百分比", "pressure_bonus_after_reduction":"减免后追加压力",
	"pressure_increase_after_trigger":"触发后追加压力", "heaviest_selected_collectible_weight_reduction":"最重藏品减重"
}

static func build(rows: Array) -> Array[Dictionary]:
	var stacks := {}
	var last_by_id := {}
	for raw in rows:
		if not raw is Dictionary: continue
		var item: Dictionary = raw
		var id := str(item.get("item_id", item.get("id", item.get("instance_id", "")))).strip_edges()
		var count := int(item.get("quantity", 1))
		if id.is_empty() or count <= 0: continue
		# The complete frozen record is normally repeated with different receipts.
		# Native dictionary comparison is only a fast path; any difference still
		# goes through the full canonical key below.
		var comparable := item.merged(RECEIPT_FIELDS, true)
		var previous: Array = last_by_id.get(id, [])
		if not previous.is_empty() and previous[0] == comparable:
			previous[1].count += count
			continue
		var kind := str(item.get("main_type", item.get("item_type", "special")))
		if not kind in KIND_ORDER: kind = "special"
		var tags: Array = item.tags.duplicate() if item.get("tags") is Array else []
		tags.sort()
		var repairable := kind == "repair" or bool(item.get("can_repair", false)) or tags.has("repairable")
		var identity := _identity(item, id, kind, tags, repairable)
		var key := JSON.stringify(_canonical(identity), "", true, true)
		if stacks.has(key):
			stacks[key].count += count
		else:
			stacks[key] = {"key": key, "item": item.duplicate(true), "count": count, "kind": kind,
				"repairable": repairable, "variant_label": "", "variant_badge": ""}
		last_by_id[id] = [comparable, stacks[key]]
	var result: Array[Dictionary] = []
	result.assign(stacks.values())
	result.sort_custom(_before)
	var groups := {}
	for entry in result:
		var name := str(entry.item.get("display_name", entry.item.get("item_id", entry.key)))
		if not groups.has(name): groups[name] = []
		groups[name].append(entry)
	for variants: Array in groups.values():
		if variants.size() > 1:
			_label_variants(variants)
	return result

static func _identity(item: Dictionary, id: String, kind: String, tags: Array, repairable: bool) -> Array:
	# Use actual frozen values. A purchase receipt or room where it dropped does not
	# change an item, whereas e.g. a spent trigger, different effect or price does.
	var counters: Dictionary = item.counters.duplicate(true) if item.get("counters") is Dictionary else {}
	var uses := maxi(int(item.get("use_count", 0)), int(counters.get("uses", 0)))
	counters.erase("uses")
	counters.erase("departure_shield_run_id") # Only suppresses a second shield inside the same run.
	return [
		id, kind, str(item.get("display_name", id)), str(item.get("rarity", "")),
		int(item.get("tier", 0)), int(item.get("collectible_level", 0)),
		str(item.get("equipment_slot", "")), str(item.get("effect_kind", "")),
		int(item.get("effect_amount", 0)), item.get("effect_params", {}), int(item.get("pressure_amount", 0)),
		counters, uses, bool(item.get("used", false)) or uses > 0,
		int(item.get("weight", item.get("base_weight", 0))), int(item.get("base_weight", item.get("weight", 0))),
		int(item.get("base_value", item.get("value", 0))), int(item.get("purchase_price", -1)),
		str(item.get("value_state", "")), bool(item.get("is_unique", false)), bool(item.get("visual_only", false)),
		bool(item.get("can_equip", kind == "equipment")), bool(item.get("can_consume", kind == "consumable")),
		bool(item.get("can_store", true)), bool(item.get("can_sell", kind == "collectible")), repairable, tags
	]

static func _canonical(value: Variant) -> Variant:
	# Godot's JSON parser reads whole numbers as floats; in-memory definitions use
	# ints. Give equal values the same representation, including nested effect params.
	if value is Dictionary:
		var result := {}
		for key in value: result[str(key)] = _canonical(value[key])
		return result
	if value is Array:
		var result := []
		for element in value: result.append(_canonical(element))
		return result
	if value is float and value == floorf(value): return int(value)
	if value is StringName: return str(value)
	return value

static func _before(a: Dictionary, b: Dictionary) -> bool:
	if a.kind != b.kind: return KIND_ORDER.find(a.kind) < KIND_ORDER.find(b.kind)
	var a_name := str(a.item.get("display_name", a.item.get("item_id", "")))
	var b_name := str(b.item.get("display_name", b.item.get("item_id", "")))
	var order := a_name.naturalnocasecmp_to(b_name)
	return order < 0 if order != 0 else str(a.key) < str(b.key)

static func _variant_facts(entry: Dictionary, param_columns: Array) -> Array:
	var item: Dictionary = entry.item
	var counters: Dictionary = item.counters if item.get("counters") is Dictionary else {}
	var params: Dictionary = item.effect_params if item.get("effect_params") is Dictionary else {}
	var spent := maxi(int(item.get("use_count", 0)), int(counters.get("uses", 0)))
	var maximum := int(params.get("max_uses", 0))
	var used := bool(item.get("used", false)) or spent > 0
	var use := ["已使用", "已用"] if used else ["未使用", "未用"]
	if maximum > 0 and entry.kind == "equipment":
		var remaining := maxi(0, maximum - spent)
		use = ["剩余次数 %d/%d" % [remaining, maximum], "余%d/%d" % [remaining, maximum]]
		if used and spent == 0: use = ["已使用 · 上限 %d 次" % maximum, "已用"]
	elif spent > 0:
		use = ["已用 %d 次" % spent, "用%d次" % spent]
	var tier := int(item.get("tier", 0))
	var rarity := str(ItemRarity.LABELS[ItemRarity.normalize(item.get("rarity", "unknown"))])
	var effect := int(item.get("effect_amount", 0))
	var facts := [use, ["品阶 %d 阶" % tier, "%d阶" % tier] if tier > 0 else ["品阶未登记", ""],
		["品质 " + rarity, rarity], ["效果数值 %d" % effect, "%+d" % effect]]
	for field in [["weight", "重量", "重"], ["base_value", "价值", "值"], ["purchase_price", "购价", "价"],
		["collectible_level", "藏品等级", "藏"], ["pressure_amount", "压力变化", "压"]]:
		var value := int(item.get(field[0], -1))
		facts.append([str(field[1]) + "未登记", ""] if value < 0 else
			["%s %d" % [field[1], value], "%s%d" % [field[2], value]])
	for field in param_columns:
		var value: Variant = params.get(field)
		var shown := "无" if value == null else str(value)
		if value is bool: shown = "是" if value else "否"
		elif value is float and value == floorf(value): shown = str(int(value))
		facts.append(["%s %s" % [PARAM_LABELS[field], shown], ""])
	if item.get("equipment_slot", "") != "":
		var slot := str(item.equipment_slot)
		var slots := {"armor":"护甲", "head":"头部", "gear":"随身装备", "rig":"背具", "device":"装置", "tool":"工具"}
		facts.append(["部位 " + str(slots.get(slot, slot)), str(slots.get(slot, ""))])
	else: facts.append(["无装备部位", ""])
	facts.append(["可维修", "可修"] if entry.repairable else ["不可维修", ""])
	facts.append(["可出售", "可售"] if item.get("can_sell", entry.kind == "collectible") else ["不可出售", ""])
	return facts

static func _label_variants(variants: Array) -> void:
	# Fixed display fields and frequency tables keep a large group linear; its
	# position already comes from the single overall inventory sort in build().
	var all_facts := []
	var frequency := []
	var labels := {}
	var parameters := {}
	for entry: Dictionary in variants:
		var params: Dictionary = entry.item.effect_params if entry.item.get("effect_params") is Dictionary else {}
		for field in params:
			if PARAM_LABELS.has(field): parameters[field] = true
	var columns := parameters.keys()
	columns.sort()
	for entry: Dictionary in variants:
		var facts := _variant_facts(entry, columns)
		all_facts.append(facts)
		if frequency.is_empty():
			for pair in facts: frequency.append({})
		for i in facts.size():
			var values: Dictionary = frequency[i]
			var caption: String = facts[i][0]
			values[caption] = int(values.get(caption, 0)) + 1
	for index in variants.size():
		var entry: Dictionary = variants[index]
		var facts: Array = all_facts[index]
		var differences := PackedStringArray()
		for i in facts.size():
			var values: Dictionary = frequency[i]
			if values.size() < 2: continue
			var caption: String = facts[i][0]
			var badge: String = facts[i][1]
			differences.append(caption)
			if entry.variant_badge.is_empty() and values[caption] == 1 and badge.length() <= 7:
				entry.variant_badge = badge
		entry.variant_label = " · ".join(differences)
		labels[entry.variant_label] = int(labels.get(entry.variant_label, 0)) + 1
	for index in variants.size():
		var entry: Dictionary = variants[index]
		var spec := "规格%d" % (index + 1)
		var caption: String = entry.variant_label
		if entry.variant_badge.is_empty(): entry.variant_badge = spec
		if caption.is_empty() or labels[caption] > 1:
			entry.variant_label = spec if caption.is_empty() else (caption + " · " + spec)
