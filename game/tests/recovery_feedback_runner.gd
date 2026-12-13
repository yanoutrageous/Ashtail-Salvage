extends SceneTree
## Regression cases for feedback at the frame / command boundary.
const Score := preload("res://scripts/presentation/station_score.gd")
const Marks := preload("res://scripts/presentation/voxel_a1/combat_impacts.gd")
const Overlay := preload("res://scripts/presentation/voxel_a1/voxel_combat_overlay.gd")
const InRun := preload("res://scripts/core/run/g41_in_run_runtime.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(reason)


func _run() -> void:
	_impacts()
	_ammo()
	_mix()
	await process_frame
	# Audio drains on a real thread, independently of --fixed-fps.
	OS.delay_msec(235)
	await process_frame
	await process_frame
	print("RECOVERY_FEEDBACK %s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _impacts() -> void:
	var overlay := Overlay.new()
	overlay.encounter_id = "one"
	overlay.last_event = -1
	var event := {"encounter_id": "one", "event_index": 3, "event_type": &"enemy_damaged", "damage": 4, "enemy_id": "x"}
	var visible_events := overlay._take_visual_events([{"encounter_id": "two", "event_index": 5}, event, event])
	_check(visible_events == [event], "other encounter / duplicate")
	_check(overlay._take_visual_events([event]).is_empty(), "repeated frame")
	overlay.impacts.free()
	overlay.free()
	var marks := Marks.new()
	var body := Vector2(240, 120)
	var fight := {"active": true, "enemies": [{"enemy_id": "x", "pos": Vector2(0.6, 0.5)}],
		"attack_input": {"cooldown_remaining_seconds": 0.1, "cooldown_maximum_seconds": 0.5, "buffered": true}}
	marks.advance(0.0, [{"event_type": &"guard_blocked", "enemy_id": "x"}, event], fight, body, Vector2.UP)
	_check(marks.marks.size() == 1 and marks.marks.front().label == "格挡 4", "one mark per blocked contact")
	_check(marks.buffered and is_equal_approx(marks.recovery, 0.8), "buffer / cooldown ring")
	marks.advance(0.02, [{"event_type": &"player_damaged", "absorbed": 7, "actual_hp_loss": 0}], fight, body, Vector2.UP)
	_check(marks.marks.size() == 2 and marks.marks.back().label == "护盾 -7", "shield presented as HP damage")
	event.merge({"critical": true, "damage": 9, "hp": 0}, true)
	marks.advance(0.02, [event], {}, body, Vector2.UP)
	_check(marks.marks.size() == 3 and marks.marks.back().label == "暴击 9" and marks.marks.back().defeated, "lost final contact")
	_check(marks.marks.back().at == marks.marks.front().at, "last enemy anchor")
	var old_setting = ProjectSettings.get_setting("accessibility/reduce_motion", null)
	ProjectSettings.set_setting("accessibility/reduce_motion", true)
	for n in 20:
		marks.advance(0.002, [{"event_type": &"player_damaged", "actual_hp_loss": 3}], {}, body, Vector2.UP)
	_check(marks.marks.size() == Marks.LIMIT and marks.still and marks.marks.back().label == "-3", "burst limit / reduced motion")
	marks.advance(0.7, [], {}, body, Vector2.UP)
	_check(marks.marks.is_empty() and not marks.visible, "stale damage on screen")
	ProjectSettings.set_setting("accessibility/reduce_motion", old_setting)
	marks.free()


func _ammo() -> void:
	var runtime := InRun.new()
	runtime.context = RunContext.new()
	runtime.field_weapons.selected = &"rifle"
	runtime.field_weapons.magazines.rifle = 0
	for reserve in [0, 1, 2]:
		runtime.field_weapons.reserve = reserve
		for skill in [false, true]:
			var result := runtime._weapon_shot_rejection(&"rifle", skill)
			var enough: bool = reserve >= (2 if skill else 1)
			_check(result.reason == &"magazine_empty" and result.message.contains("按 R") == enough, "incorrect reload advice " + str(result))
	runtime.field_weapons.reserve = 0
	_check(str(runtime.reload_field_weapon().message).contains("战斧"), "offer a usable alternative when out of reserve")


func _mix() -> void:
	for bus in [&"Effects", &"Music"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var score = Score.new()
	root.add_child(score)
	score.set_process(false)
	for layer: AudioStreamPlayer in [score.station, score.below, score.pulse]:
		_check(layer.bus == &"Music" and layer.stream.loop, "score loop routing")
	_check(score.feet.bus == &"Effects" and score.flourish.bus == &"Music", "music and effects separation")
	_check(absf(score.below.stream.get_length() - score.pulse.stream.get_length() * 4) < 0.02, "drum bar length")
	score.follow(&"station", false, false)
	score._process(1.0)
	_check(score.station.playing and score.station.volume_linear > 0.3, "station theme")
	score.follow(&"mine", false, false)
	score._process(1.0)
	_check(score.station.stream_paused and score.below.playing, "mine arrangement")
	_check(score.pulse.playing and not score.pulse.stream_paused and score.pulse.volume_linear < 0.001, "percussion must keep time before combat")
	score.follow(&"mine", true, false)
	score._process(0.5)
	_check(score.pulse.volume_linear > 0.3, "battle percussion")
	score.follow(&"mine", true, true)
	score._process(0.5)
	_check(score.pulse.volume_linear < 0.001 and not score.pulse.stream_paused and score.below.volume_linear < 0.15, "reading mix must keep phase")
	score.travel(0.6, false)
	_check(not score.feet.playing, "room transition triggered a step")
	score.travel(0.01, false)
	_check(score.feet.playing and score.step_index == 1, "walking")
	score.travel(0.01, true)
	_check(score.step_index == 1, "airborne")
	score.travel(0.0, false)
	_check(score.step_index == 2 and score.feet.pitch_scale < 0.9, "landing")
	_check(score.has_method("follow_reload"), "reload feedback unavailable")
	if score.has_method("follow_reload"):
		score.begin_reload()
		score.follow_reload(0.24)
		_check(score.mechanics.stream.resource_path.ends_with("slide.wav"), "reload motion")
		score.follow_reload(0.0)
		_check(score.mechanics.stream.resource_path.ends_with("ready.wav"), "reload completed")
		score.open_latch()
		score.follow_reload(0.0)
		_check(score.mechanics.stream == Score.LATCH, "reload replayed")
		score.begin_reload()
		score.follow(&"station", false, false)
		score.follow(&"mine", false, false)
		score.open_latch()
		score.follow_reload(0.0)
		_check(score.mechanics.stream == Score.LATCH, "previous session reloaded")
	score.follow(&"arrival", false, false)
	score._process(1.0)
	_check(score.flourish.stream == Score.HOME and score.below.stream_paused and score.pulse.stream_paused, "return chord / tail")
	score.follow(&"loss", false, false)
	_check(score.flourish.stream == Score.LOSS, "loss chord")
	score.queue_free()

