extends Node
## These cues have different tempi. Fade between full arrangements and
## hold the exploration playhead during combat. Keep UI/foley on Effects.
const COMBAT_SECTION := 8.0 * 4.0 * 60.0 / 148.0

const DIR := "res://assets/audio/ropeway/"
const FOOTSTEPS := [
	preload(DIR + "step1.wav"), preload(DIR + "step2.wav"), preload(DIR + "step3.wav")
]
const RATCHET := preload(DIR + "ratchet.wav")
const FOLD := preload(DIR + "fold.wav")
const SLIDE := preload(DIR + "slide.wav")
const READY := preload(DIR + "ready.wav")
const LATCH := preload(DIR + "latch.wav")
const HOME := preload(DIR + "arrival.wav")
const LOSS := preload(DIR + "empty.wav")

var station: AudioStreamPlayer
var below: AudioStreamPlayer
var pulse: AudioStreamPlayer
var flourish: AudioStreamPlayer
var mechanics: AudioStreamPlayer
var paper: AudioStreamPlayer
var feet: AudioStreamPlayer
var location: StringName = &""
var elapsed := 0.0
var step_index := 0
var stride := 0.0
var airborne := false
var combat := false
var quiet := false
var pending_reload := false
var next_section := 0
var new_encounter := false
var speaker: AudioStreamPlayer
var voice_gain := 1.0


const MusicSwitch := preload("res://scripts/presentation/music_switch.gd")
var music_switch: MusicSwitch


func mount_music_switch(host: Node) -> void:
	if is_instance_valid(music_switch):
		return
	var controls := CanvasLayer.new()
	controls.name = "MusicControls"
	controls.layer = 95
	controls.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(controls)
	music_switch = MusicSwitch.new()
	music_switch.hide()
	controls.add_child(music_switch)


func set_switch_context(_in_match: bool, touch: bool, safe: Rect2, blocked: bool) -> void:
	if is_instance_valid(music_switch):
		music_switch.place(touch, safe, blocked)


func music_switch_contains(pos: Vector2) -> bool:
	return is_instance_valid(music_switch) and music_switch.is_visible_in_tree() and music_switch.get_global_rect().has_point(pos)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"station_score")
	station = _make(&"Music", preload(DIR + "station.ogg"))
	below = _make(&"Music", preload(DIR + "below.ogg"))
	pulse = _make(&"Music", preload(DIR + "pulse.ogg"))
	flourish = _make(&"Music")
	mechanics = _make(&"Effects")
	paper = _make(&"Effects")
	feet = _make(&"Effects")


func _make(bus: StringName, clip: AudioStream = null) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = clip
	player.bus = bus
	player.volume_linear = 0.0
	add_child(player)
	return player


func _exit_tree() -> void:
	for player: AudioStreamPlayer in get_children():
		player.stop()
		player.stream = null


func follow(place: StringName, fighting: bool, reading: bool) -> void:
	if fighting and not combat:
		new_encounter = true
	elif not fighting:
		new_encounter = false
	combat = fighting
	quiet = reading
	if place == location:
		return
	if place in [&"arrival", &"loss"]:
		_play(flourish, HOME if place == &"arrival" else LOSS, 0.49)
	elif location in [&"arrival", &"loss"]:
		# The last chord can decay over the returning station.
		if place != &"station":
			flourish.stop()
	location = place
	pending_reload = false
	elapsed = 0.0
	airborne = false
	stride = 0.0


func lower_for_voice(source: AudioStreamPlayer) -> void:
	speaker = source


func _process(delta: float) -> void:
	elapsed += delta
	var hush := get_tree().paused or quiet
	var yard := location == &"station" or (location == &"arrival" and elapsed > 2.9)
	var cavern := location == &"mine" or (location == &"loss" and elapsed > 2.2)
	var battle := combat and location == &"mine"
	var speaking := is_instance_valid(speaker) and speaker.playing and not speaker.stream_paused
	voice_gain = move_toward(voice_gain, 0.60 if speaking else 1.0, delta * (7.5 if speaking else 1.12))
	var intensity := (0.32 if hush else 1.0) * voice_gain
	var song := 0.34 if yard else 0.0
	if flourish.playing:
		song *= 0.32
	if new_encounter and battle and not hush:
		# Rotate phrase starts between encounters. A momentary state flicker
		# during the release must never retrigger the first beat.
		if not pulse.playing or pulse.stream_paused:
			pulse.stream_paused = false
			pulse.volume_linear = 0.00001
			pulse.play(next_section * COMBAT_SECTION)
			next_section = (next_section + 1) % 4
		new_encounter = false
	_fade(station, song * intensity, delta * (0.65 if yard else 1.25))
	var mine_gain := 0.27 * intensity if cavern and not battle else 0.0
	_fade(below, mine_gain, delta * (3.8 if battle else 0.81))
	var fight_gain := 0.325 * intensity if battle and not new_encounter else 0.0
	_fade(pulse, fight_gain, delta * (4.1 if battle and pulse.volume_linear < 0.08 else 1.7))


func _fade(player: AudioStreamPlayer, target: float, amount: float) -> void:
	if target > 0.0:
		if player.stream_paused:
			player.stream_paused = false
		if not player.playing:
			player.play()
	elif not player.playing or player.stream_paused:
		return
	var gain := move_toward(player.volume_linear, target, amount)
	player.volume_linear = gain
	if target == 0.0 and gain < 0.0001:
		player.stream_paused = true


func _play(player: AudioStreamPlayer, clip: AudioStream, gain: float, pitch := 1.0) -> void:
	player.stream = clip
	player.volume_linear = gain
	player.pitch_scale = pitch
	player.play()


func gate(opening: bool) -> void:
	_play(mechanics, RATCHET, 0.60, 1.0 if opening else 0.85)


func turn_page() -> void:
	if not paper.playing or paper.get_playback_position() > 0.09:
		_play(paper, FOLD, 0.59)


func open_latch() -> void:
	_play(mechanics, LATCH, 0.72)


func begin_reload() -> void:
	pending_reload = true
	_play(mechanics, SLIDE, 0.64)


func follow_reload(remaining: float) -> void:
	if pending_reload and remaining <= 0.0:
		pending_reload = false
		_play(mechanics, READY, 0.60)


func travel(distance: float, in_air: bool) -> void:
	# Count actual floor displacement, never held keys, teleports or camera drift.
	if in_air:
		airborne = true
		return
	if distance > 0.15 or location != &"mine":
		airborne = false
		stride = 0.0
		return
	if distance < 0.00001 and not airborne:
		stride = 0.0
		return
	if stride <= 0.0 or airborne:
		_play(feet, FOOTSTEPS[step_index], 0.65 if airborne else 0.34, 0.83 if airborne else 1.0)
		step_index = (step_index + 1) % FOOTSTEPS.size()
		stride = 0.174
	airborne = false
	stride -= distance

