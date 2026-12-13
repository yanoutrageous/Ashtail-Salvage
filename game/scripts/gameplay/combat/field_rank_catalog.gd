extends RefCounted
## Enemy tuning in room-local units. Attack and warning share the same hazard geometry.
const PROFILES := {
	&"field_pike": {"display_name": "巡岗枪兵", "behavior_id": &"field_thrust", "model_scale": 0.74, "max_hp": 42, "damage": 7, "move_speed": 0.20, "body_radius": 0.033, "engage": 0.185, "range": 0.206, "half_width": 0.030, "warning_seconds": 0.81, "active_seconds": 0.13, "cooldown_seconds": 0.82, "contact_frame": 20, "end_frame": 40},
	&"field_rush": {"display_name": "三等 · 高身奶蛙", "behavior_id": &"field_rush", "model_scale": 0.56, "max_hp": 66, "damage": 10, "move_speed": 0.16, "body_radius": 0.044, "engage": 0.37, "range": 0.392, "charge_speed": 0.86, "warning_seconds": 0.86, "active_seconds": 0.46, "cooldown_seconds": 1.08, "contact_frame": 22, "end_frame": 40},
	&"field_slam": {"display_name": "二等 · 宽身奶蛙", "behavior_id": &"field_slam", "model_scale": 0.65, "max_hp": 91, "damage": 12, "move_speed": 0.14, "body_radius": 0.064, "engage": 0.162, "range": 0.179, "warning_seconds": 1.09, "active_seconds": 0.16, "cooldown_seconds": 1.18, "contact_frame": 22, "end_frame": 40},
	&"field_hades": {"display_name": "一等 · 哈迪斯", "behavior_id": &"field_sweep", "model_scale": 0.42, "max_hp": 138, "damage": 16, "move_speed": 0.17, "body_radius": 0.066, "engage": 0.198, "range": 0.232, "half_angle": 0.96, "warning_seconds": 1.24, "active_seconds": 0.19, "cooldown_seconds": 1.43, "contact_frame": 26, "end_frame": 46},
}

static func profile(kind: StringName) -> Dictionary:
	var value: Dictionary = PROFILES.get(kind, {})
	if value.is_empty():
		return {}
	var result := value.duplicate()
	result["monster_type"] = kind
	result["source_id"] = String(kind)
	result["visual_key"] = StringName("runtime.monster.%s" % kind)
	result["idle_seconds"] = 0.0
	result["attack_radius"] = float(result["range"])
	return result


static func pick(seed_value: int, room: Vector2i, power: int) -> StringName:
	var roll := posmod(hash(Vector3i(seed_value & 0x7fffffff, room.x, room.y)), 100)
	if power >= 20 and roll < 36:
		return &"field_hades"
	if power >= 15 and roll < 39:
		return &"field_slam"
	if power >= 9 and roll < 40:
		return &"field_rush"
	if roll < 42:
		return &"field_pike"
	return &""


static func is_behavior(key: StringName) -> bool:
	return key in [&"field_thrust", &"field_rush", &"field_slam", &"field_sweep"]
