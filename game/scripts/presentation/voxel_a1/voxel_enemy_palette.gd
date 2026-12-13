extends RefCounted

const SCOUT := Color("#6ac8c7")
const PYLON := Color("#e4b46e")
const CABLE := Color("#d47d62")
const MAGNET := Color("#b88acb")
const BAT := Color("#af8cdb")
const GEL := Color("#b8cb83")
const RAIL := Color("#88b8a2")
const REPAIR := Color("#91ba87")


static func cue(behavior: StringName) -> Color:
	match behavior:
		&"four_way_laser":
			return PYLON
		&"live_cable":
			return CABLE
		&"magnetic_pull":
			return MAGNET
		&"field_sweep", &"field_thrust", &"directional_guard":
			return Color("#ed9e55")
		&"return_projectile", &"attack_echo":
			return BAT
		&"rookie_pulse", &"aftershock", &"marked_jump":
			return GEL
		&"conveyor", &"rail_charge":
			return RAIL
		&"socket_repair":
			return REPAIR
		&"delayed_archive":
			return Color("#d8ab72")
		&"pressure_pulse":
			return Color("#ce735b")
	return Color("#df8b65")


static func lamp(kind: StringName, behavior: StringName) -> Color:
	if behavior != &"":
		return cue(behavior)
	match kind:
		&"drone":
			return SCOUT
		&"bat":
			return BAT
	return GEL
