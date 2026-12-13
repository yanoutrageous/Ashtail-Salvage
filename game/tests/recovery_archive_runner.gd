extends SceneTree

const Meta := preload("res://scripts/core/save/meta_progress_adapter.gd")
const Save := preload("res://scripts/core/save/save_adapter.gd")
const Snapshot := preload("res://scripts/core/run/run_state_snapshot.gd")

var failures := 0


func _initialize() -> void:
	var path := "user://archive_%d/meta_progress.json" % Time.get_ticks_usec()
	var meta := Meta.new()
	meta.set_active_profile_path(path, "archive")
	_check(bool(meta.initialize_z2_profile().get("ok")), "initialized")
	var history: Array = []
	for i in range(50):
		var log_rows: Array = []
		for j in range(20):
			log_rows.append({"item": "重型齿轮", "count": j, "pressure": 1.235, "literal": {"$type": "i64", "value": "123"}})
		history.append({"seed": 9223372036854775806 - i, "settlement_log": log_rows, "history_id": str(i)})
	meta.data.history_records = history.duplicate(true)
	if not meta.save():
		printerr("FAIL save full history ", meta.last_error)
		quit(1)
		return
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(raw.get("terminal_storage_version") == 2, "uses compact format")
	_check(meta.data.history_records == history, "saving leaves live rows alone")
	var reloaded := Meta.new()
	reloaded.set_active_profile_path(path, "archive")
	_check(not reloaded.write_blocked and reloaded.data.history_records == history, "all fifty records round trip")
	_check(reloaded.data.history_records.size() == 50 and reloaded.data.history_records[49].get("seed") is int, "full-width seed")
	var old := raw.duplicate(true)
	old.terminal_storage_version = 1
	for i in range(history.size()):
		old.history_records[i] = Snapshot.encode(history[i])
	var old_size := JSON.stringify(old).length()
	var new_size := JSON.stringify(raw).length()
	print("ARCHIVE sizes ", old_size, " -> ", new_size)
	_check(new_size * 3 < old_size, "smaller history")
	var previous := Meta.new()
	previous.data = JSON.parse_string(JSON.stringify(old))
	_check(previous._restore_terminal_storage() and previous.data.history_records == history, "version one readable")
	if raw.get("terminal_storage_version") == 2:
		for damage in [{"sha256": "bad"}, {"byte_count": Snapshot.MAX_CHECKPOINT_BYTES}, {"codec": "unknown"}, {"byte_count": "bad"}]:
			var broken := raw.duplicate(true)
			broken.history_records[49].merge(damage, true)
			var archive := Meta.new()
			archive.data = broken.duplicate(true)
			_check(not archive._restore_terminal_storage() and archive.data == broken, "reject malformed last row atomically")
	raw.terminal_storage_version = 3
	_check(Save.z2_meta_error(raw) == "unknown_terminal_storage_version", "reject future version")
	print("ARCHIVE ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)


func _check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", note)

