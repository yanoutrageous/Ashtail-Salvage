extends SceneTree

const Adapter := preload("res://scripts/ui/event/event_interaction_model.gd")
const Catalog := preload("res://scripts/core/run/z2_event_dialogue_catalog.gd")
const Portrait := preload("res://scripts/ui/z2_overlays/station_portrait.gd")
const Studio := preload("res://scripts/ui/z2_overlays/voxel_portrait.gd")
const Health := preload("res://scripts/ui/run_surface/player_health_hud.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var adapter := Adapter.new()
	root.add_child(adapter)
	adapter.show()
	var dialog := adapter.dialogue
	var portrait: Portrait = dialog.get("_portrait")
	var revision := 0
	var studio: Studio
	for factor in [1.0, 1.5]:
		adapter.set_ui_scale_factor(factor)
		for speaker: String in Catalog.SPEAKERS.values() + ["办事人", "玩家"]:
			revision += 1
			var tag := "%s %.1f" % [speaker, factor]
			var view := {"room_id": "portrait", "phase_id": "open", "revision": revision,
				"speaker": speaker, "lines": [{"text": "……"}]}
			_check(dialog.present_view(view), tag + " view")
			await process_frame
			await process_frame
			var rect := portrait.get_global_rect()
			_check(portrait.is_visible_in_tree() and portrait.image.texture is ViewportTexture, tag + " viewport")
			_check(dialog._dialogue_frame.get_global_rect().encloses(rect), tag + " inside paper")
			_check(not rect.intersects(dialog._body.get_global_rect()) and not rect.intersects(dialog._nameplate.get_global_rect()), tag + " margins")
			_check(rect.size.x >= 120 and is_equal_approx(rect.size.x, rect.size.y), tag + " square")
			studio = portrait._studio
			_check(studio._speaker == ("值班员" if speaker == "办事人" else speaker), tag + " speaker")
			_check(studio.gui_disable_input and studio.render_target_update_mode in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED], tag + " passive")
			_check(studio._figure.multimesh != null and studio._figure.multimesh.instance_count > 0, tag + " volume")

	_check(studio._miner.find_child("Piece_00", true, false) is MeshInstance3D, "authored head")
	var batch: MultiMesh = studio._figure.multimesh
	portrait.speak("玩家", "下一句。")
	_check(studio._figure.multimesh == batch, "same pose reused")
	portrait.speak("玩家", "？")
	_check(studio._mood == "ask" and studio._figure.multimesh != batch, "question")
	portrait.speak("玩家", "！")
	_check(studio._mood == "cheer", "cheer")
	_check_line(portrait, "mechanism.loss", 1, "玩家", "hurt")
	_check_line(portrait, "mechanism.win", 0, "玩家", "cheer")
	_check_line(portrait, "relief.open", 2, "玩家", "alarm")
	_check_line(portrait, "relief.thirty_percent", 1, "玩家", "hurt")
	_check_line(portrait, "cage.open329", 2, "玩家", "alarm")
	_check_line(portrait, "cage.open331", 0, "玩家", "alarm")
	_check_line(portrait, "consign.done", 1, "玩家", "alarm")
	_check_line(portrait, "first_aid.emergency", 3, "玩家", "alarm")
	_check_line(portrait, "first_aid.emergency", 1, "播报", "alarm")
	_check_line(portrait, "first_aid.revisit", 1, "播报", "idle")
	_check_line(portrait, "savings.open", 1, "储蓄机", "idle")
	_check_line(portrait, "savings.thanks", 0, "储蓄机", "cheer")
	_check_line(portrait, "savings.pending", 0, "储蓄机", "ask")
	_check_line(portrait, "coil.open", 2, "技师", "cheer")
	_check_line(portrait, "dice.win5", 0, "庄家", "cheer")
	_check_line(portrait, "dice.win6", 0, "庄家", "ask")
	dialog.size = Vector2(640, 480)
	_check(not portrait.visible, "narrow layout")
	dialog.size = Vector2(960, 540)
	_check(portrait.visible, "wide layout restored")
	portrait.speak("店主", "……")
	_check(not studio._miner.visible, "miner hidden after speaker switch")
	for missing in ["", "未知"]:
		portrait.speak(missing, "……")
		_check(not portrait.visible and not portrait.image.texture, "no stale face for " + missing)
	_check_health(studio)
	adapter.free()
	await process_frame
	for failure in failures:
		print("RECOVERY_PORTRAIT_FAIL ", failure)
	print("RECOVERY_PORTRAIT=%s checks=%d" % ["PASS" if failures.is_empty() else "FAIL", checks])
	quit(0 if failures.is_empty() else 1)


func _check_line(portrait: Portrait, key: String, index: int, actor: String, mood: String) -> void:
	var line: Dictionary = Catalog.FRAGMENTS[key][index]
	portrait.speak(line.speaker, line.text)
	var studio := portrait._studio
	_check(studio._speaker == actor and studio._mood == mood, "%s %s %s" % [key, actor, mood])


func _check_health(studio: Studio) -> void:
	var hud := Health.new()
	hud.size = Vector2(234, 88)
	root.add_child(hud)
	hud.apply_vitals(0, 0, 0, "")
	_check(hud._portrait._mood == "hurt", "zero health on initial projection")
	_check(studio._finish != hud._portrait._finish, "HUD lighting is independent")
	for dimensions in [Vector2(234, 88), Vector2(266, 118)]:
		hud.size = dimensions
		hud.apply_vitals(100, 100, 20, "run")
		_check(hud._portrait._mood == "idle" and hud._portrait._miner.visible, "healthy miner")
		_check(hud._portrait_rect.end.x < hud._track.position.x, "health channel clear")
		var batch := hud._portrait._figure.multimesh
		hud.apply_vitals(100, 100, 21, "run")
		_check(hud._portrait._figure.multimesh == batch, "power update keeps healthy pose")
		hud.apply_vitals(80, 100, 20, "run")
		_check(hud._portrait._mood == "hurt", "damage reaction")
		hud._process(1.0)
		_check(hud._portrait._mood == "idle", "damage trail complete")
		hud.apply_vitals(25, 100, 20, "run")
		hud._process(1.0)
		_check(hud._portrait._mood == "hurt", "quarter health persists")
		hud.apply_vitals(26, 100, 20, "run")
		_check(hud._portrait._mood == "idle" and hud._number.text == "26 / 100", "healed")
	hud.free()
