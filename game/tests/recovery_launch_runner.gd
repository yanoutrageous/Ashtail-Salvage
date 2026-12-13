extends SceneTree
## One admission may produce a command signal and a routing reply. Render it once.
const Intent := preload("res://scripts/ui/app_shell/navigation_intent.gd")
var failures: Array[String] = []
var checks := 0
var changes := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(valid: bool, message: String) -> void:
	checks += 1
	if not valid:
		failures.append(message)

func _run() -> void:
	var base := OS.get_environment("Z2_FORMAL_QA_HOME").replace("\\", "/").trim_suffix("/")
	if not base.is_absolute_path() or not OS.get_user_data_dir().replace("\\", "/").begins_with(base + "/"):
		push_error("Run with a fresh, isolated Z2_FORMAL_QA_HOME and APPDATA")
		quit(2)
		return
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var scene = main.get_node("RunScene")
	await process_frame
	var shell = scene.ui_shell
	var payload: Dictionary = shell._quick_departure_payload({"quick_departure": true})
	if payload.is_empty() or scene.run_context.run_active:
		push_error("Requires a fresh profile")
		quit(2)
		return
	var route := Intent.make_run(&"main_menu", payload)
	scene.command_bus.state_changed.connect(func(_state: Dictionary): changes += 1)
	var before: Dictionary = shell.get_snapshot_refresh_counts()
	scene.reset_refresh_metrics()
	scene._start_run_from_route(route)
	var first: int = scene._full_refresh_count()
	var active_id: String = scene.run_context.run_id
	print("DEPARTURE full=", first, " signals=", changes, " menu=", before, " -> ", shell.get_snapshot_refresh_counts())
	_check(changes > 0, "start did not notify observers")
	_check(first == 1, "duplicate departure refresh: %s" % first)
	_check(shell.get_snapshot_refresh_counts() == before, "rebuilt an outgoing page")
	_check(not shell.visible and scene.screen_state == scene.SCREEN_RUN, "did not enter field")
	_check(scene.run_context.run_active and not active_id.is_empty(), "lost new run")
	_check(scene.run_surface.visible, "surface hidden")
	_check(scene.last_combat_texture_prewarm_report.get("ok", false), "missing actor texture")
	_check(scene.room_runtime_view.latest_room_snapshot.get("run_id") == active_id, "wrong room")
	_check(scene.room_runtime_view.latest_room_snapshot.position == Vector2i.ZERO, "wrong starting cell")
	_check(not scene.run_context.tutorial_popup.is_empty(), "tutorial lost")
	scene._start_run_from_route(route)
	_check(not scene.last_command_result.get("ok", true), "second start accepted")
	_check(scene.run_context.run_id == active_id, "second start replaced first")
	scene._show_main_menu()
	_check(shell.visible and shell.current_snapshot.get("run_id", "") == active_id, "menu did not catch up")
	scene.reset_refresh_metrics()
	scene._start_run_from_route(Intent.make_run(&"main_menu", {"continue_active_run": true}))
	_check(scene._full_refresh_count() == 1 and scene.run_context.run_id == active_id, "resume did not refresh")
	_check(not shell.visible and scene.screen_state == scene.SCREEN_RUN, "resume page wrong")
	var landing := {"current_room": &"Normal", "search_state_data": {"reason": "spawn"}}
	var world: G41RoomRuntimeView = scene.room_runtime_view
	var start: Dictionary = world._voxel_room_entry([], landing)
	landing.position = Vector2i(4, 2)
	_check(start == world._voxel_room_entry([], landing), "turntable rebuilt for each map cell")
	landing.search_state_data.clear()
	_check(start != world._voxel_room_entry([], landing), "plain room reuses turntable")
	before = shell.get_snapshot_refresh_counts()
	scene._show_deploy_shell()
	var after: Dictionary = shell.get_snapshot_refresh_counts()
	_check(after[&"main_menu"] == before[&"main_menu"], "resume page rebuilt menu on the way to prep")
	_check(after[&"deploy_prep"] == before[&"deploy_prep"] + 1, "stale prep data")
	_check(shell.deploy_page.visible and shell.current_snapshot.run_active, "prep lost current run")
	scene._show_long_term_shell()
	_check(shell.get_snapshot_refresh_counts()[&"deploy_prep"] == after[&"deploy_prep"], "archive also refreshed outgoing prep")
	_check(shell.long_term_page.visible and shell.current_snapshot.run_id == active_id, "archive lost current run")
	for failure in failures:
		push_error(failure)
	main.queue_free()
	for step in 4:
		await process_frame
	print("RECOVERY_LAUNCH=%s checks=%d failures=%d" % ["PASS" if failures.is_empty() else "FAIL", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

