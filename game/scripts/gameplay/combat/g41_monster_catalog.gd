extends RefCounted
class_name G41MonsterCatalog

const Z1Catalog := preload("res://scripts/gameplay/combat/z1_monster_catalog.gd")
const FieldRanks := preload("res://scripts/gameplay/combat/field_rank_catalog.gd")
const TYPE_SLIME := &"slime"
const TYPE_SLIMELING := &"slimeling"
const TYPE_BAT := &"bat"
const TYPE_DRONE := &"drone"
const ENTRY_GRACE_SECONDS := 0.45


const BEGINNER_ORDER := [&"rookie_pulse", &"rookie_melee", &"rookie_bat", &"field_pike"]
const BEGINNERS := {
	&"rookie_pulse": {"base_type": &"slime", "display_name": "驻地震胶", "max_hp": 24, "damage": 4, "move_speed": 0.0, "attack_radius": 0.20, "idle_seconds": 0.0, "warning_seconds": 1.20, "active_seconds": 0.48, "cooldown_seconds": 2.40},
	&"rookie_melee": {"base_type": &"slimeling", "display_name": "迟步胶怪", "max_hp": 30, "damage": 5, "move_speed": 0.085, "attack_radius": 0.125, "idle_seconds": 0.10, "warning_seconds": 1.25, "active_seconds": 0.15, "cooldown_seconds": 2.40},
	&"rookie_bat": {"base_type": &"bat", "display_name": "怯翼蝠", "max_hp": 26, "damage": 4, "move_speed": 0.085, "ideal_distance": 0.34, "aim_seconds": 1.0, "attack_interval": 2.30, "spread_count": 1, "projectile_speed": 0.24},
}

static func definition(monster_type: StringName, teaching: bool = false) -> Dictionary:
	if teaching and TEACHING_DEFINITIONS.has(monster_type):
		var taught := definition(monster_type)
		taught.merge(TEACHING_DEFINITIONS[monster_type], true)
		return taught
	if BEGINNERS.has(monster_type):
		var overrides: Dictionary = BEGINNERS[monster_type]
		var rookie := definition(overrides["base_type"])
		rookie.merge(overrides, true)
		rookie["monster_type"] = monster_type
		return rookie
	if FieldRanks.PROFILES.has(monster_type):
		return FieldRanks.profile(monster_type)
	if Z1Catalog.supports(monster_type):
		var extension := Z1Catalog.definition(monster_type)
		var result := definition(StringName(extension["base_type"]))
		result.merge(extension, true)
		return result
	match monster_type:
		TYPE_SLIME:
			return {
				"monster_type": TYPE_SLIME,
				"max_hp": 72,
				"move_speed": 0.18,
				"damage_multiplier": 1.30,
				"body_radius": 0.036,
				"attack_radius": 0.20,
				"idle_seconds": 1.10,
				"warning_seconds": 0.75,
				"active_seconds": 0.28,
				"cooldown_seconds": 0.55,
				"split_count": 2,
				"split_power_multiplier": 0.45,
			}
		TYPE_SLIMELING:
			return {
				"monster_type": TYPE_SLIMELING,
				"max_hp": 18,
				"move_speed": 0.30,
				"damage_multiplier": 0.60,
				"body_radius": 0.023,
				"attack_radius": 0.20,
				"idle_seconds": 1.10,
				"warning_seconds": 0.75,
				"active_seconds": 0.28,
				"cooldown_seconds": 0.55,
				"split_count": 0,
			}
		TYPE_BAT:
			return {
				"monster_type": TYPE_BAT,
				"max_hp": 48,
				"move_speed": 0.28,
				"damage_multiplier": 1.0,
				"body_radius": 0.038,
				"ideal_distance": 0.34,
				"aim_seconds": 0.50,
				"attack_interval": 1.50,
				"spread_count": 3,
				"spread_half_angle_degrees": 25.0,
			}
		TYPE_DRONE:
			return {
				"monster_type": TYPE_DRONE,
				"max_hp": 112,
				"move_speed": 0.10,
				"damage_multiplier": 1.50,
				"body_radius": 0.034,
				"ideal_distance": 0.50,
				"aim_seconds": 0.50,
				"attack_interval": 2.50,
				"laser_seconds": 1.20,
				"laser_tick_seconds": 0.30,
				"laser_turn_speed_degrees": 24.0,
				"dash_seconds": 0.50,
				"dash_speed_multiplier": 2.0,
			}
	return {}


static func default_encounter() -> Array[StringName]:
	return [TYPE_SLIME, TYPE_BAT, TYPE_DRONE]


static func all_runtime_types() -> Array[StringName]:
	var result: Array[StringName] = [TYPE_SLIME, TYPE_SLIMELING, TYPE_BAT, TYPE_DRONE]
	result.append_array(Z1Catalog.all_runtime_types())
	for kind: StringName in BEGINNERS:
		result.append(kind)
	for kind: StringName in FieldRanks.PROFILES:
		result.append(kind)
	return result


static func base_damage(_player_power: int, monster_type: StringName) -> int:
	var multiplier := float(definition(monster_type).get("damage_multiplier", 1.0))
	return maxi(1, int(round(5.0 * multiplier)))


static func damage_for_power(enemy_power: int, monster_type: StringName) -> int:
	var damage_base := maxi(4, maxi(0, enemy_power) / 3)
	var multiplier := float(definition(monster_type).get("damage_multiplier", 1.0))
	return maxi(1, int(round(float(damage_base) * multiplier)))


static func runtime_profile(monster_type: StringName, enemy_power: int, enemy_name: String) -> Dictionary:
	var monster_definition := definition(monster_type)
	var clamped_power := maxi(0, enemy_power)
	var result := {
		"monster_type": monster_type,
		"enemy_name": enemy_name,
		"enemy_power": clamped_power,
		"max_hp": int(monster_definition.get("max_hp", 1)) + clamped_power * 2,
		"damage": damage_for_power(clamped_power, monster_type),
	}
	if FieldRanks.PROFILES.has(monster_type):
		result["max_hp"] = int(monster_definition["max_hp"]) + clampi(clamped_power - 10, 0, 14)
		result["damage"] = int(monster_definition["damage"])
		result["enemy_name"] = String(monster_definition["display_name"])
		result["base_power"] = clamped_power
	if BEGINNERS.has(monster_type):
		result["max_hp"] = monster_definition["max_hp"]
		result["damage"] = monster_definition["damage"]
		result["enemy_name"] = monster_definition["display_name"]
	if Z1Catalog.supports(monster_type):
		result["max_hp"] = Z1Catalog.max_hp(monster_type, clamped_power)
		result["base_power"] = clamped_power
		result["enemy_name"] = String(monster_definition["display_name"])
	return result


static func pick_type_for_cell(run_seed: int, pos: Vector2i, _adjacent_mines: int = 0, include_z1: bool = true) -> StringName:
	var hash := ((run_seed & 0xffffffff) * 2654435761) & 0xffffffff
	hash = (hash ^ (((int(pos.x) & 0xffffffff) * 73856093) & 0xffffffff)) & 0xffffffff
	hash = (hash ^ (((int(pos.y) & 0xffffffff) * 19349663) & 0xffffffff)) & 0xffffffff
	var encounter_pool: Array[StringName] = [TYPE_SLIME, TYPE_BAT, TYPE_DRONE]
	if include_z1:
		encounter_pool.append_array(Z1Catalog.all_runtime_types())
	return encounter_pool[hash % encounter_pool.size()]

const TEACHING_ROOMS := {
	Vector2i(2, 2): TYPE_SLIMELING,
	Vector2i(0, 4): &"z1_monster_m09",
	Vector2i(1, 3): TYPE_BAT,
	Vector2i(3, 1): &"z1_monster_m04",
	Vector2i(4, 0): &"z1_monster_m03",
}
const TEACHING_DEFINITIONS := {
	TYPE_SLIMELING: {
		"display_name": "慢速近战", "max_hp": 30, "move_speed": 0.11, "attack_radius": 0.16,
		"idle_seconds": 0.4, "warning_seconds": 1.2, "active_seconds": 0.15,
		"cooldown_seconds": 3.25, "attack_period": 5.0,
	},
	&"z1_monster_m09": {
		"display_name": "原地冲击波", "max_hp": 40, "behavior_id": &"teaching_shockwave",
		"spawn_position": Vector2(0.5, 0.5), "warning_seconds": 1.5,
		"active_seconds": 0.15, "cooldown_seconds": 4.35, "attack_period": 6.0,
	},
	TYPE_BAT: {
		"display_name": "慢速远程", "max_hp": 25, "move_speed": 0.08, "aim_seconds": 0.9,
		"attack_interval": 4.1, "attack_period": 5.0, "spread_count": 1, "projectile_speed": 0.23,
	},
	&"z1_monster_m04": {
		"display_name": "挡板工偶", "max_hp": 40, "move_speed": 0.11,
		"warning_seconds": 2.0, "active_seconds": 0.28, "cooldown_seconds": 3.72,
		"attack_period": 6.0, "guard_multiplier": 0.50, "guard_push_speed": 0.36,
	},
	&"z1_monster_m03": {
		"display_name": "刹不住的搬运车", "max_hp": 35, "warning_seconds": 1.5,
		"active_seconds": 1.1, "cooldown_seconds": 3.0, "charge_speed": 0.95,
		"wall_stun_seconds": 3.0, "attack_period": 7.0,
	},
}

static func teaching_profile(pos: Vector2i) -> Dictionary:
	if not TEACHING_ROOMS.has(pos):
		return {}
	var monster_type: StringName = TEACHING_ROOMS[pos]
	var taught := definition(monster_type, true)
	return {
		"monster_type": monster_type, "tutorial_enemy": true,
		"enemy_name": taught.display_name, "max_hp": taught.max_hp,
		"enemy_power": 2, "base_power": 2, "adjacent_power_bonus": 0, "damage": 1,
	}
