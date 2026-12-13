extends RefCounted
class_name TutorialService

const SemanticActionHintScript := preload("res://scripts/core/input/semantic_action_hint.gd")

const FIRST_RECOVERY_COPY := {
	&"spawn_intro": ["1/4 首次回收", "先拾取一件练习物资，再从信标撤离。旗子标出危险的房间。"],
	&"number_rule": ["2/4 读懂雷数", "右上角的 1 表示周围有一间雷房，斜角也算。\n左下是雷房，绕开它。"],
	&"mine_rule": ["踩中雷险", "受到伤害，封锁压力升高。可以出门绕行。"],
	&"chest_rule": ["3/4 打开物资箱", "雷数为 0，周围没有雷。\n靠近红箱，按 {interact} 打开。"],
	&"monster_rule": ["3/4 清理敌人", "避开红圈，绕到右侧。\n对准震胶，按 {attack}。"],
	&"drill_loot_exit": ["清理完成", "走到发光的掉落物旁按 {open_ground_loot} 拾取，\n再从右门去撤离点。"],
	&"exit_goal": ["4/4 从信标撤离", "靠近信标，按 {request_extract} 确认撤离。"],
}
## The first-recovery drill mine that the scanner flags for the player when the
## flag lesson is claimed. Keep in sync with TutorialMapCatalog's 3x2 layout.
const FIRST_RECOVERY_FLAGGED_MINE := Vector2i(0, 1)
const FIRST_RECOVERY_MONSTER_ROOM := Vector2i(1, 1)

const POPUP_DEFS := {
	&"spawn_intro": {
		"title": "新员工说明",
		"message_template": "欢迎入职灰尾回收。\n\n你是封锁区临时回收员。本次目标是读取区域扫描图，避开雷险，搜刮物资，并找到撤离信标。\n\n移动：{move_up} / {move_down} / {move_left} / {move_right}\n\n调度台 A-7：公司建议你带回物资。更建议你带回自己。",
		"blocking": true,
		"once": true,
		"room_scoped": false,
		"confirm_text": "开始作业",
		"confirm_action": &"ui_accept",
		"action_ids": [&"move_up", &"move_down", &"move_left", &"move_right"],
	},
	&"number_rule": {
		"title": "区域扫描图",
		"message_template": "房间数字表示周围 8 个区域中的雷险数量。\n\n上下左右和斜向都会计入数字。异常体、物资、事件和撤离信标不计入该数字。\n\n调度台 A-7：数字通常不会骗人。公司系统另行计算。",
		"blocking": false,
		"once": false,
		"room_scoped": true,
		"action_ids": [],
	},
	&"mine_rule": {
		"title": "雷险区",
		"message_template": "雷险区会造成伤害，并提高封锁压力。封锁压力升高时，五四三二一撤离协议可能下降。\n\n已触发的雷险会被记录，再次经过不会重复触发。\n\n调度台 A-7：协议下降不是惩罚。只是公司提前声明提醒过你。",
		"blocking": false,
		"once": false,
		"room_scoped": true,
		"show_after_room_effect": true,
		"action_ids": [],
	},
	&"event_rule": {
		"title": "狐狸旅商",
		"message_template": "旅商可以将异常回收物折价出售为已锁定收益。已锁定收益即使作业失败也会保留。\n\n使用 {interact} 查看当前事件选项。\n\n调度台 A-7：公司不会知道，大概。",
		"blocking": false,
		"once": false,
		"room_scoped": true,
		"action_ids": [&"interact"],
	},
	&"dice_rule": {
		"title": "赌徒",
		"message_template": "赌徒会用一局骰子赌你的待结算收益。押注赢了能翻倍入账，输了则折损一部分。\n\n使用 {interact} 查看当前事件选项。\n\n调度台 A-7：公司不参与赌博。公司只统计结果。",
		"blocking": false,
		"once": false,
		"room_scoped": true,
		"action_ids": [&"interact"],
	},
	&"altar_rule": {
		"title": "异常祭坛",
		"message_template": "祭坛可以献祭生命值，换取已锁定收益。献祭不会让你当场倒下，但每献一次都更贵。\n\n使用 {interact} 查看当前事件选项。\n\n调度台 A-7：虔诚也是一种成本。",
		"blocking": false,
		"once": false,
		"room_scoped": true,
		"action_ids": [&"interact"],
	},
	&"trap_rule": {
		"title": "机关装置",
		"message_template": "机关需要你动手拆解。战斗力足够时拆解成功，能拿到奖励；失败会受伤并升压。\n\n使用 {interact} 查看当前事件选项。\n\n调度台 A-7：拆解手册第一页写着：先确认值不值。",
		"blocking": false,
		"once": false,
		"room_scoped": true,
		"action_ids": [&"interact"],
	},
	&"monster_rule": {
		"title": "异常体区域",
		"message_template": "异常体区域可以绕行，也可以清理。靠近后使用 {attack} 攻击。清理异常体会获得奖励，但也会提高封锁压力。\n\n调度台 A-7：高收益区和高事故区通常是同一个地方。",
		"blocking": false,
		"once": false,
		"room_scoped": true,
		"action_ids": [&"attack"],
	},
	&"chest_rule": {
		"title": "物资箱",
		"message_template": "发现物资箱时，使用 {interact} 开启。物资箱通常比普通搜索更有价值，但收益仍需成功撤离后结算。\n\n调度台 A-7：箱子归你，风险也归你。",
		"blocking": false,
		"once": false,
		"room_scoped": true,
		"action_ids": [&"interact"],
	},
	&"map_rule": {
		"title": "区域扫描图操作",
		"message_template": "使用 {open_map} 打开区域扫描图。左键单击未知格可标记或取消标记；键盘/手柄聚焦格子后使用 {ui_accept} 执行同一操作。单击已探索且可回传的安全格即可回传。\n\n调度台 A-7：回头不是失败。失联才是。",
		"blocking": false,
		"once": false,
		"room_scoped": true,
		"action_ids": [&"open_map", &"ui_accept"],
	},
	&"mine_review": {
		"title": "雷险复查",
		"message_template": "再次遇到雷险时，先观察周围数字。如果路线风险过高，可以使用 {open_map} 重新规划，或回传到已探索且可回传的安全格。\n\n调度台 A-7：第二次踩中同类风险时，系统会将其归类为经验不足。",
		"blocking": false,
		"once": false,
		"room_scoped": true,
		"show_after_room_effect": true,
		"action_ids": [&"open_map"],
	},
	&"route_rule": {
		"title": "路线规划",
		"message_template": "区域扫描图可以帮助你重新规划路线。使用 {open_map} 后，可以单击已探索且可回传的安全格完成回传，适合在协议下降后调整路径。\n\n调度台 A-7：合理返程不影响绩效。失联会。",
		"blocking": false,
		"once": false,
		"room_scoped": true,
		"action_ids": [&"open_map"],
	},
	&"exit_goal": {
		"title": "撤离信标",
		"message_template": "到达撤离信标后，使用 {request_extract} 打开撤离确认。\n\n教程撤离只记录完成状态，不结算收益或回收物。五四三二一撤离协议表示当前封锁区风险；数字越低，调度台越不建议继续深入。\n\n调度台 A-7：撤离是建议。不撤离是自主选择。相关条款已说明。",
		"blocking": true,
		"once": true,
		"room_scoped": false,
		"confirm_text": "我知道了",
		"confirm_action": &"ui_accept",
		"action_ids": [&"request_extract"],
	},
}

const EVENT_POPUP_IDS := {
	&"trader": &"event_rule",
	&"dice": &"dice_rule",
	&"altar": &"altar_rule",
	&"trap": &"trap_rule",
}


static func popup_definitions() -> Dictionary:
	return POPUP_DEFS.duplicate(true)


static func popup_definition(popup_id: StringName) -> Dictionary:
	return (POPUP_DEFS.get(popup_id, {}) as Dictionary).duplicate(true)


static func trigger_for(context: RunContext, pos: Vector2i) -> StringName:
	if context == null or context.mode != &"tutorial":
		return &""
	var trigger_id := StringName(context.tutorial_triggers.get(context.cell_key(pos), &""))
	if trigger_id == &"event_rule":
		var event_type := StringName(context.event_state.get("event_type", &"trader"))
		trigger_id = StringName(EVENT_POPUP_IDS.get(event_type, &"event_rule"))
	if trigger_id == &"":
		context.tutorial_popup = {}
		return &""
	if context.tutorial_shown.has(String(trigger_id)):
		context.tutorial_popup = {}
		return &""
	var popup_def := popup_definition(trigger_id)
	if popup_def.is_empty():
		context.tutorial_popup = {}
		return &""
	var action_ids: Array[StringName] = []
	for raw_action_id in popup_def.get("action_ids", []):
		action_ids.append(StringName(raw_action_id))
	var confirm_action := StringName(popup_def.get("confirm_action", &"ui_accept"))
	context.tutorial_popup = {
		"id": trigger_id,
		"title": str(popup_def.get("title", String(trigger_id))),
		"blocking": bool(popup_def.get("blocking", false)),
		"once": bool(popup_def.get("once", false)),
		"room_scoped": bool(popup_def.get("room_scoped", true)),
		"show_after_room_effect": bool(popup_def.get("show_after_room_effect", false)),
		"message": SemanticActionHintScript.replace_tokens_compact(str(popup_def.get("message_template", "")), action_ids),
		"action_hints": _action_hints(action_ids),
		"confirm_text": str(popup_def.get("confirm_text", "继续")),
		"confirm_action": confirm_action,
		"confirm_action_hint": SemanticActionHintScript.descriptor(confirm_action),
	}
	var teaching_purchase: bool = trigger_id == &"spawn_intro" and context.profile_fields.get("z2_progression_version") == 1 and not context.profile_fields.get("flag_unlocked", false)
	var cost := 0
	if teaching_purchase:
		cost = int(Z2TalentCatalog.definition(Z2TalentCatalog.TALENT_FLAG_MARKING).cost)
		context.tutorial_popup["title"] = "学习插旗标记"
		context.tutorial_popup["message"] = "花费%d点教学天赋点学习插旗，可在区域图上标记可能有风险的房间。进入插旗房间前需要再次确认。\n\n完成教学后到达Lv1，再前往营地申领首次物资。" % cost
		context.tutorial_popup["confirm_text"] = "%d点 · 学习插旗" % cost

	if StringName(context.run_start_config.get("run_origin", &"")) == TutorialMapCatalog.FIRST_RECOVERY_ORIGIN:
		var copy: Array = FIRST_RECOVERY_COPY.get(trigger_id, [])
		if not copy.is_empty():
			context.tutorial_popup["compact"] = true
			context.tutorial_popup["title"] = copy[0]
			context.tutorial_popup["message"] = SemanticActionHintScript.replace_tokens_compact(copy[1], action_ids)
			if teaching_purchase:
				context.tutorial_popup["message"] = "拾取一件物资，再撤离。\n用 %d 点教学天赋点学插旗，标出危险房间。" % cost
				context.tutorial_popup["confirm_text"] = "学习插旗"
			if trigger_id == &"number_rule":
				# Stop the player here once: holding a direction key used to carry
				# them straight through the only number-reading lesson.
				context.tutorial_popup["blocking"] = true
				context.tutorial_popup["once"] = true
				context.tutorial_popup["confirm_text"] = "继续选路"
			if trigger_id == &"exit_goal":
				context.tutorial_popup["blocking"] = false
				context.tutorial_popup["room_scoped"] = true
	return trigger_id


static func is_first_recovery(context: RunContext) -> bool:
	return context != null and context.mode == &"tutorial" and StringName(context.run_start_config.get("run_origin", &"")) == TutorialMapCatalog.FIRST_RECOVERY_ORIGIN


static func first_recovery_picked_up(context: RunContext) -> bool:
	if not is_first_recovery(context) or context.run_event_log == null:
		return false
	# A successful pickup is enough for the lesson. Consuming or dropping the
	# practice item later does not undo the input the player already learned.
	for event in context.run_event_log.events:
		if StringName(event.get("event_type", &"")) == RunEventLog.EVENT_ITEM_PICKED_UP:
			return true
	return false


static func first_recovery_door_block(context: RunContext, target: Vector2i) -> String:
	if not is_first_recovery(context):
		return ""
	return drill_gate_hint(target, first_recovery_picked_up(context))


static func drill_gate_hint(target: Vector2i, picked_up: bool) -> String:
	if target == FIRST_RECOVERY_FLAGGED_MINE:
		return "这扇门通向雷险。沿发光的安全路线走。"
	if target == Vector2i(2, 1) and not picked_up:
		return "先拾取一件练习物资，再去撤离。看房间里发光的目标。"
	return ""


## Present the next action from room, loot and inventory state. Existing saves
## can resume any step without adding a second progress record.
static func first_recovery_guide(snapshot: Dictionary) -> Dictionary:
	var popup: Dictionary = snapshot.get("tutorial_popup", {})
	var start: Dictionary = snapshot.get("run_start_config", {})
	if not bool(snapshot.get("run_active", false)) or start.get("run_origin", &"") != TutorialMapCatalog.FIRST_RECOVERY_ORIGIN:
		return popup
	if bool(popup.get("blocking", false)):
		return popup
	var picked_up := bool(snapshot.get("first_recovery_picked_up", false))
	match Vector2i(snapshot.get("position", Vector2i(-1, -1))):
		Vector2i(0, 0):
			if picked_up:
				return _guide(&"drill_return", "4/4 回到岔路", "已练习拾取。跟着光点走右门，返回岔路。", [])
			return _guide(&"drill_walk", "1/4 走到右门", "按住 {move_right} 穿过发光的门。", [&"move_right"])
		Vector2i(1, 0):
			if picked_up:
				return _guide(&"drill_return", "4/4 返回撤离点", "从右门去物资房，再走下门去撤离点。", [])
			return _guide(&"drill_route", "2/4 选择路线", "右门开箱，下门战斗。\n选一路，带回一件物资。", [])
		Vector2i(2, 0):
			var search: Dictionary = snapshot.get("search_state_data", {})
			if picked_up:
				return _guide(&"drill_carry", "4/4 前往撤离点", "跟着青色光点走下门。", [])
			if not bool(search.get("searched", false)):
				return _guide(&"chest_rule", FIRST_RECOVERY_COPY[&"chest_rule"][0], FIRST_RECOVERY_COPY[&"chest_rule"][1], [&"interact"])
			return _guide(&"drill_pickup", "3/4 拾取物资", "按 {open_ground_loot} 或点「拾取」。", [&"open_ground_loot"])
		FIRST_RECOVERY_MONSTER_ROOM:
			var enemy: Dictionary = snapshot.get("enemy_state", {})
			if not bool(enemy.get("reward_committed", false)):
				return _guide(&"monster_rule", FIRST_RECOVERY_COPY[&"monster_rule"][0], FIRST_RECOVERY_COPY[&"monster_rule"][1], [&"attack"])
			if not picked_up:
				return _guide(&"drill_pickup", "3/4 拾取掉落", "绕过石台，靠近发光的掉落物，按 {open_ground_loot} 拾取。", [&"open_ground_loot"])
			return _guide(&"drill_carry", "4/4 前往撤离点", "跟着青色光点走右门。", [])
		Vector2i(2, 1):
			if not picked_up:
				return _guide(&"drill_recover_loot", "先拾取物资", "从上门回物资房，或从左门回战斗房。拾取一件物资后再来撤离。", [])
			return _guide(&"exit_goal", FIRST_RECOVERY_COPY[&"exit_goal"][0], FIRST_RECOVERY_COPY[&"exit_goal"][1], [&"request_extract"])
	return popup


static func _guide(id: StringName, title: String, message: String, actions: Array[StringName]) -> Dictionary:
	return {
		"id": id,
		"title": title,
		"compact": true,
		"blocking": false,
		"room_scoped": true,
		"message": SemanticActionHintScript.replace_tokens_compact(message, actions, SemanticActionHintScript.current_device()),
		"action_hints": _action_hints(actions),
	}


## Marks the drill's known mine on the scanner so the number lesson in (1,0)
## can be solved by reading it, instead of by following the door arrows.
static func flag_first_recovery_mine(context: RunContext) -> void:
	if not is_first_recovery(context) or context.intel_map == null:
		return
	if not context.intel_map.is_flagged(FIRST_RECOVERY_FLAGGED_MINE):
		context.intel_map.toggle_flag(FIRST_RECOVERY_FLAGGED_MINE)


## After the drill monster is cleared, replace the stale "clear the monster"
## hint with where to go next.
static func show_first_recovery_loot_exit(context: RunContext) -> void:
	if not is_first_recovery(context) or context.get_current_pos() != FIRST_RECOVERY_MONSTER_ROOM:
		return
	if context.tutorial_shown.has("drill_loot_exit"):
		return
	context.tutorial_shown["drill_loot_exit"] = true
	var action_ids: Array[StringName] = [&"open_ground_loot"]
	var copy: Array = FIRST_RECOVERY_COPY[&"drill_loot_exit"]
	context.tutorial_popup = {
		"id": &"drill_loot_exit",
		"title": copy[0],
		"compact": true,
		"blocking": false,
		"once": true,
		"room_scoped": true,
		"show_after_room_effect": false,
		"message": SemanticActionHintScript.replace_tokens_compact(copy[1], action_ids),
		"action_hints": _action_hints(action_ids),
		"confirm_text": "继续",
		"confirm_action": &"ui_accept",
		"confirm_action_hint": SemanticActionHintScript.descriptor(&"ui_accept"),
	}


static func confirm_popup(context: RunContext) -> void:
	if context == null:
		return
	var popup_id := String(context.tutorial_popup.get("id", ""))
	if popup_id != "" and bool(context.tutorial_popup.get("once", false)):
		context.tutorial_shown[popup_id] = true
	context.tutorial_popup = {}


static func _action_hints(action_ids: Array[StringName]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for action_id in action_ids:
		result.append(SemanticActionHintScript.descriptor(action_id))
	return result
