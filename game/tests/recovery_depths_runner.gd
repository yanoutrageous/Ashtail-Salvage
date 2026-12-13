extends SceneTree
## Repeated room refreshes must reuse the shot, including when motion is reduced.
const Backdrop := preload("res://scripts/presentation/art25_gameplay_backdrop.gd")
const MOTION := "accessibility/reduce_motion"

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
	var previous = ProjectSettings.get_setting(MOTION, null)
	ProjectSettings.set_setting(MOTION, false)
	var backdrop := Backdrop.new()
	root.add_child(backdrop)
	backdrop.apply_layout(Vector2(1280, 720), 272)
	var view := backdrop.get_node_or_null("MineDepths") as SubViewport
	var image := backdrop.atmosphere.texture
	_check(view != null and image is ViewportTexture, "missing 3D shaft projection")
	_check(backdrop.z_index < 0 and not backdrop.z_as_relative, "shaft covers room layer")
	_check(backdrop.mouse_filter == Control.MOUSE_FILTER_IGNORE and backdrop.atmosphere.mouse_filter == Control.MOUSE_FILTER_IGNORE, "shaft takes input")
	if view != null:
		var rock := view.get_node_or_null("OldWorkings") as MultiMeshInstance3D
		_check(view.world_3d != root.world_3d and view.size == Vector2i(1280, 720), "shared world or unexpected target size")
		_check(view.get_camera_3d() != null and view.get_camera_3d().projection == Camera3D.PROJECTION_PERSPECTIVE, "missing perspective")
		_check(rock != null and rock.multimesh.instance_count > 0 and rock.multimesh.instance_count <= 3000, "invalid block batch")
		_check(backdrop._lamps.size() == 3, "lost one of the exposed lamps")
		# The right lamp sits below the 150% scanner (y=340) and above the
		# standard exit card (y=413). The larger card covers the wick at y=357.
		var openings := [Rect2(20, 175, 235, 135), Rect2(1064, 368, 188, 27), Rect2(305, 10, 740, 55)]
		for i in mini(openings.size(), backdrop._lamps.size()):
			var lamp := backdrop._lamps[i]
			var p := Vector2(lamp.x, lamp.y)
			_check(openings[i].has_point(p) and lamp.z > 0.0, "lamp %d crowds the HUD at %s" % [i, p])
		backdrop.apply_room_type(&"Monster")
		var danger := backdrop.atmosphere.modulate
		backdrop.apply_room_type(&"Exit")
		_check(danger != Color.WHITE and backdrop.atmosphere.modulate != danger, "room tint missing")
		backdrop.apply_room_type(&"Chest")
		_check(backdrop.atmosphere.modulate == Color.WHITE, "stale exit tint")
		backdrop.apply_layout(Vector2(1920, 1080), 360)
		_check(backdrop.atmosphere.size == Vector2(1920, 1080) and backdrop._air.scale == Vector2(1.5, 1.5), "halo moved off lamp after resize")
		_check(backdrop.atmosphere.texture == image and view.size == Vector2i(1280, 720), "rebuilt projection on refresh")
		await process_frame
		await process_frame
		_check(view.render_target_update_mode in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED], "continuous 3D redraw")
		_check(backdrop._elapsed > 0.0, "active light is static")
		ProjectSettings.set_setting(MOTION, true)
		await process_frame
		await process_frame
		_check(backdrop._still and backdrop._elapsed == 0.0, "reduced motion did not stop light and dust")
		ProjectSettings.set_setting(MOTION, false)
		await process_frame
		_check(not backdrop._still and backdrop._elapsed > 0.0, "motion did not resume")
		backdrop.hide()
		_check(not backdrop.is_processing(), "hidden shaft still ticking")
		backdrop.show()
		_check(backdrop.is_processing(), "shaft did not wake up")
	ProjectSettings.set_setting(MOTION, previous)
	backdrop.queue_free()
	await process_frame
	print("RECOVERY_DEPTHS=%s checks=%d failures=%d" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
