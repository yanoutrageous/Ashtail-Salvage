extends SceneTree
## Exercise the same TextureRect as RunScene, without entering a run or saving a profile.
const Departure := preload("res://scripts/presentation/voxel_dungeon/minecart_departure.gd")
const MOTION := "accessibility/reduce_motion"
var errors := 0
var arrivals := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)


func _run() -> void:
	var old: Variant = ProjectSettings.get_setting(MOTION, null)
	ProjectSettings.set_setting(MOTION, false)
	_check(Departure.DURATION == 2.35, "Changed departure length")
	for mode in ["ride", "cancel", "ui_accept", "mouse", "reduced", "finish"]:
		var shot := Departure.new()
		arrivals = 0
		shot.arrived.connect(func(): arrivals += 1)
		root.add_child(shot)
		shot.set_process(false)
		await process_frame
		_check(shot.visible and not shot.ended and shot.elapsed == 0.0, "Stale shot on reload")
		_check(shot.voice.playing and shot.voice.stream.resource_path.ends_with("/rail.wav"), "Missing rail audio")
		_check(shot.wheels.size() == 4 and shot.rider.head_bone >= 0, "Incomplete trolley")
		match mode:
			"ride":
				_ride(shot)
			"cancel", "ui_accept":
				var action := InputEventAction.new()
				action.action = mode
				shot._input(action)
				_check(arrivals == 0, "Key release skipped the ride")
				action.pressed = true
				shot._input(action)
			"mouse":
				var click := InputEventMouseButton.new()
				click.pressed = true
				click.button_index = MOUSE_BUTTON_RIGHT
				shot._input(click)
				_check(arrivals == 0, "Secondary click skipped the ride")
				click.button_index = MOUSE_BUTTON_LEFT
				shot._input(click)
			"reduced":
				ProjectSettings.set_setting(MOTION, true)
				shot._process(0.01)
				ProjectSettings.set_setting(MOTION, false)
			"finish":
				shot.finish()
		_check(arrivals == 1 and shot.ended and not shot.visible, "Failed arrival: " + mode)
		_check(not shot.voice.playing and shot.view.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Playback continued after arrival")
		shot.finish()
		_check(arrivals == 1 and shot.is_queued_for_deletion(), "Repeated arrival or retained scene")
		await process_frame
		_check(not is_instance_valid(shot), "Shot survived cleanup")
	ProjectSettings.set_setting(MOTION, old)
	# Let the audio thread drain the last stopped stream before exiting.
	# Audio drains on a real thread, independently of --fixed-fps.
	OS.delay_msec(235)
	await process_frame
	print("RECOVERY_TROLLEY=%s errors=%d" % ["PASS" if not errors else "FAIL", errors])
	quit(0 if not errors else 1)


func _ride(shot: Departure) -> void:
	var track := shot.view.find_child("Track", true, false) as MeshInstance3D
	# Both steel heads must continue past the far corners of the entire camera sweep.
	var heads := {}
	if track != null:
		for v: Vector3 in track.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if is_zero_approx(v.y) and v.z < -45.5 and absf(absf(v.x) - 0.62) < 0.09:
				heads[signf(v.x)] = true
	_check(heads.size() == 2, "Rail ends visible through the tunnel")
	for wheel in shot.wheels:
		_check(is_equal_approx(wheel.position.y, Departure.Railway.WHEEL_RADIUS), "Wheel off rail")
		_check(wheel.mesh == shot.wheels[0].mesh, "Wheel geometry should be shared")
	_check(shot.self_modulate.r == 0 and shot.camera.position.x > 5.0, "Missing black side entry")
	var initial := shot.gear.basis
	var previous := shot.cart.position.z
	for frame in range(1, 141):
		shot._process(1.0 / 60.0)
		var t := shot.elapsed / Departure.DURATION
		var travel := 25.0 * t * (0.75 + 0.25 * t)
		_check(is_equal_approx(shot.cart.position.z, 1.0 - travel) and shot.cart.position.z < previous, "Cart drifted from rail beats")
		previous = shot.cart.position.z
		var focus := shot.camera.unproject_position(shot.cart.position + Vector3.UP * 1.45) / Vector2(shot.view.size)
		_check(Rect2(0.25, 0.20, 0.5, 0.6).has_point(focus), "Lost rider framing")
		var feet := shot.rider.sole_positions()
		_check(is_equal_approx(minf(feet[0].y, feet[1].y), Departure.Railway.DECK_Y), "Rider not on deck")
		if frame == 95:
			_check(shot.camera.position.z > previous + 3 and absf(shot.camera.position.x) < 0.3, "Lost chase view")
			_check(shot.self_modulate.r == 1 and not shot.wheels[0].basis.is_equal_approx(Basis.IDENTITY) and shot.gear.basis != initial, "Missing lit ride or moving hoist")
	_check(shot.camera.position.y > 4 and shot.self_modulate.r < 0.02, "Missing overhead fade")
	_check(arrivals == 0 and shot.voice.volume_linear < 0.02, "Arrival or audio out of sync")
	shot._process(Departure.DURATION - shot.elapsed)
