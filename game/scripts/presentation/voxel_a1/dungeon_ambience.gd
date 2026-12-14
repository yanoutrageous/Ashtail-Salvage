extends Node
## In-room sound only. The run controller owns pause, visibility and room identity.
## Shared hearth + one stereo acoustic profile; a second deck runs only on a cut.
const FIRE := preload("res://assets/audio/ashtail_ambience/fire.ogg")
const CISTERN := preload("res://assets/audio/ashtail_ambience/cistern.ogg")
const HOIST := preload("res://assets/audio/ashtail_ambience/hoist.ogg")
const CRYPT := preload("res://assets/audio/ashtail_ambience/crypt.ogg")
const EXIT_DRAFT := preload("res://assets/audio/ashtail_ambience/exit.ogg")
const BUS := &"Effects"
const FIRE_LEVEL := 0.0891   # -43 dBFS rms before user bus settings
const ROOM_LEVEL := 0.1698   # -37.4 dBFS rms before user bus settings
const BLEND_SECONDS := 0.69
var _fire: AudioStreamPlayer
var _decks: Array[AudioStreamPlayer] = []
var _room := ""
var _kind := ""
var _current := 0
var _x := 0.0
var _gain := 0.0
var _live := false
var _bus := -1
var _resume := 0.0
var _offsets := {}


func _ready() -> void:
	_fire = _player("Hearth")
	_fire.stream = FIRE
	for track: AudioStreamOggVorbis in [FIRE, CISTERN, HOIST, CRYPT, EXIT_DRAFT]:
		# Dedicated resources; looping works on a clean import without editor metadata.
		track.loop = true
		track.loop_offset = 0.0
	_decks.append(_player("RoomA"))
	_decks.append(_player("RoomB"))


func _player(label: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = label
	p.bus = BUS
	p.volume_db = -80.0
	add_child(p)
	return p


func _profile(room_key: String, kind: String) -> AudioStreamOggVorbis:
	match kind:
		"Spawn", "Chest":
			return HOIST
		"Monster", "Combat", "Boss", "Mine":
			return CRYPT
		"Exit":
			return EXIT_DRAFT
		"Event":
			return HOIST if (room_key.hash() & 1) == 0 else CISTERN
	return CISTERN


func _open_deck(index: int, track: AudioStreamOggVorbis, room_key: String) -> void:
	var p := _decks[index]
	if p.playing and p.stream == track:
		return
	_stop_deck(p)
	p.volume_db = -80.0
	p.stream = track
	# No gameplay RNG consumed. Revisited profiles pick up where they left off.
	var first := float(room_key.hash() % 997) / 997.0 * track.get_length()
	p.play(float(_offsets.get(track, first)))


func _stop_deck(p: AudioStreamPlayer) -> void:
	if p.playing:
		_offsets[p.stream] = p.get_playback_position()
		p.stop()


func update_room(room_key: String, room_kind: String, combat: bool, speaking: bool, delta: float) -> void:
	if not is_node_ready() or delta <= 0.0:
		return
	if _bus < 0 or _bus >= AudioServer.bus_count or AudioServer.get_bus_name(_bus) != BUS:
		_bus = AudioServer.get_bus_index(BUS)
	# Never bypass the player's volume settings, even during early boot.
	if _bus < 0 or AudioServer.is_bus_mute(_bus) or AudioServer.is_bus_mute(0):
		silence()
		return
	var dt := minf(delta, 0.075)
	if not _live:
		_live = true
		_fire.bus = BUS
		_decks[0].bus = BUS
		_decks[1].bus = BUS
		_fire.volume_db = -80.0
		_fire.play(_resume)
		_current = 0
		_x = 0.0
		_room = room_key
		_kind = room_kind
		_open_deck(0, _profile(_room, _kind), _room)
	elif room_key != _room or room_kind != _kind:
		_room = room_key
		_kind = room_kind
		var track := _profile(room_key, room_kind)
		if _decks[_current].stream != track:
			var other := 1 - _current
			# Backtracking reverses the fade. On a third change keep the louder deck.
			if _decks[other].stream == track or not _decks[other].playing:
				_current = other
			else:
				_current = 0 if _x > 0.5 else 1
			_open_deck(_current, track, room_key)
	var target := (0.61 if combat else 1.0) * (0.51 if speaking else 1.0)
	if _x == float(_current) and absf(_gain - target) < 0.0001:
		return
	var response := 18.0 if _gain > target else 3.3
	_gain = lerpf(_gain, target, 1.0 - exp(-response * dt))
	_fire.volume_db = linear_to_db(maxf(_gain * FIRE_LEVEL, 0.0001))
	_x = move_toward(_x, float(_current), dt / BLEND_SECONDS)
	for i in 2:
		var p := _decks[i]
		if not p.playing:
			continue
		var w := _x if i == 1 else 1.0 - _x
		if w == 0.0 and i != _current:
			_stop_deck(p)
			continue
		p.volume_db = linear_to_db(maxf(_gain * ROOM_LEVEL * sin(w * PI * 0.5), 0.0001))


func silence() -> void:
	if not _live:
		return
	_live = false
	_gain = 0.0
	_resume = _fire.get_playback_position()
	_fire.stop()
	for p in _decks:
		_stop_deck(p)
