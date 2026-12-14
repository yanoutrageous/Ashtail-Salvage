extends Control

# Lives above the field, but never steals a native Control's focus. Each finger
# owns one action until release. A room or modal change cancels pending attacks.
const Layout := preload("res://scripts/ui/run_surface/touch_layout.gd")
const Editor := preload("res://scripts/ui/run_surface/touch_layout_editor.gd")
const Gear := preload("res://scripts/gameplay/combat/field_weapons.gd")
const Ink := preload("res://assets/fonts/PlayerUIFont.tres")
const Icons := {
	"axe": preload("res://assets/ui/salvage_skin/axe.png"),
	"rifle": preload("res://assets/ui/salvage_skin/rifle.png"),
	"scattergun": preload("res://assets/ui/salvage_skin/scattergun.png"),
	"bag": preload("res://assets/ui/salvage_skin/backpack.png"),
	"chest": preload("res://assets/ui/salvage_skin/chest.png"),
}
const GOLD := Color("#ffd48b")
const MINT := Color("#9aeecc")
const IVORY := Color("#f7e5c4")
const EDGE := Color("#081316")
const MOUSE := -9
var host
var editing := false
var is_preview := false
var opacity := {}
var sizes := {}
var _edit_layer: CanvasLayer
var _editor: Control
var _alpha := 1.0
var safe := Rect2()
var cells := {}
var fingers := {}
var move := Vector2.ZERO
var aiming := Vector2.ZERO
var weapon: StringName = &"axe"
var verb := ""

var _room := ""
var _skill := {}
var _skill_left := 0
var _reload := false
var _tutorial := false
var _combat := false
var _delayed := {}
var _reserves: Array[Control] = []

func mount(scene) -> void:
	host = scene
	name = "TouchFieldPad"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 105
	hide()
	host.ui_root.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_to_group("gray_touch_pad")
	for i in Layout.SIZE.size():
		var blocker := Control.new()
		blocker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(blocker)
		blocker.add_to_group(&"run_popup_exclusion")
		_reserves.append(blocker)

func set_safe(bounds: Rect2) -> void:
	if bounds == safe:
		return
	cancel_all()
	safe = bounds
	if editing:
		close_editor()
	apply_layout()

func apply_layout() -> void:
	cancel_all()
	var resolved := Layout.resolve(safe,Layout.read())
	cells = resolved.cells
	sizes = resolved.sizes
	opacity = resolved.opacity
	var i := 0
	for key in cells:
		if i >= _reserves.size():
			break
		_reserves[i].position = cells[key].position
		_reserves[i].size = cells[key].size
		i += 1
	queue_redraw()

func open_editor() -> void:
	if editing or not safe.has_area() or not is_instance_valid(host):
		return
	cancel_all()
	hide()
	editing = true
	_edit_layer = CanvasLayer.new()
	_edit_layer.layer = 124
	_edit_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(_edit_layer)
	_editor = Editor.new()
	_edit_layer.add_child(_editor)
	_editor.setup(self)

func close_editor() -> void:
	editing = false
	cancel_all()
	if is_instance_valid(_edit_layer):
		_edit_layer.hide()
		_edit_layer.queue_free()
	_edit_layer = null
	_editor = null

func _around(center: Vector2, d: float) -> Rect2:
	return Rect2((center - Vector2.ONE * d * 0.5).round(),Vector2.ONE * d)

func rect_for(key: String) -> Rect2:
	return cells.get(key,Rect2())

func _has(key: String) -> bool:
	if is_preview:
		return true
	match key:
		"skill": return not _skill.is_empty() and not _tutorial
		"reload": return weapon != Gear.AXE and not _tutorial
		"swap": return not _tutorial
		"use": return not verb.is_empty()
		_: return true

func _context() -> String:
	var popup = host.room_runtime_view.context_popup
	if popup != null and popup.is_visible_in_tree():
		if popup.replacement_ground_id != "":
			return ""
		if popup.context_kind == &"chest" and not popup.current_context.get("container_open",false):
			return "开箱"
		if not popup.context_items.is_empty() and popup.context_kind in [&"ground_loot",&"chest"]:
			return "拾取"
		match popup.context_kind:
			&"exit": return "撤离"
			&"event": return "交互"
			&"chest": return ""
			&"mine": return "查看"
	var actions: Dictionary = host.run_surface.action_guidance_data
	if _combat:
		if not _tutorial and actions.get(&"extract",{}).get("enabled",false) and host._combat_flee_direction_for_player() != Vector2i.ZERO:
			return "逃离"
		return ""
	if actions.get(&"interact",{}).get("enabled",false):
		return "搜索"
	return ""

func _process(_dt: float) -> void:
	if editing:
		if not host.owns_menu_pause:
			close_editor()
		return
	if not is_instance_valid(host) or safe.size.x <= 0:
		return
	var live: bool = not host.owns_menu_pause and not host._confirming_extraction and not host._gameplay_input_blocked() and host.run_surface.is_visible_in_tree()
	if not live:
		if visible or not fingers.is_empty():
			cancel_all()
			hide()
		return
	if not visible:
		show()
	var world = host.in_run_runtime
	var state: Dictionary = world.field_weapons
	var w := StringName(state.selected)
	var room := String(host.room_runtime_view.room_key)
	var tutorial: bool = host.run_context.mode == &"tutorial"
	if _room != room or weapon != w or _tutorial != tutorial:
		if _room != room:
			# Keep walking naturally through the doorway, drop a stale aimed strike.
			for id in fingers.keys():
				if fingers[id].key != "move":
					fingers.erase(id)
			aiming = Vector2.ZERO
		_room = room
		weapon = w
		_tutorial = tutorial
		_skill = Gear.skill(weapon)
		queue_redraw()
	_combat = world.has_active_combat()
	if not _delayed.is_empty() and not host.runtime_controller.has_pending_combat_save():
		var pending := _delayed
		_delayed = {}
		if _combat and weapon == pending.weapon and room == pending.room and world.simulation.encounter_id == pending.encounter and Time.get_ticks_msec()-pending.at <= 150:
			_strike(pending.action,pending.aim)
	var next := _context()
	var time_left := ceili(float(state.skill_cooldowns.get(String(weapon),0.0)))
	var loading := float(state.reload) > 0.0
	if next != verb or loading != _reload or time_left != _skill_left:
		verb = next
		_reload = loading
		_skill_left = time_left
		queue_redraw()

func cancel_all() -> void:
	fingers.clear()
	_delayed.clear()
	move = Vector2.ZERO
	aiming = Vector2.ZERO
	queue_redraw()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		cancel_all()

func _at(point: Vector2) -> String:
	for key: String in cells:
		if _has(key) and rect_for(key).has_point(point):
			return key
	return ""

func _down(key: String) -> bool:
	for id in fingers:
		if fingers[id].key == key:
			return true
	return false

func route(event: InputEvent) -> bool:
	if editing:
		_editor.consume(event)
		return true
	if not visible or not is_visible_in_tree():
		return false
	var id := MOUSE
	var pos := Vector2.ZERO
	var press := false
	var up := false
	var canceled := false
	if event is InputEventScreenTouch:
		id = event.index
		pos = event.position
		press = event.pressed and not event.canceled
		canceled = event.canceled
		up = not press
	elif event is InputEventScreenDrag:
		id = event.index
		pos = event.position
	elif event is InputEventMouseButton or event is InputEventMouseMotion:
		pos = event.position
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return not _at(pos).is_empty() or fingers.has(0)
		if event is InputEventMouseButton:
			if event.button_index != MOUSE_BUTTON_LEFT:
				return false
			press = event.pressed
			up = not press
	else:
		return false
	if press:
		var key := _at(pos)
		if key.is_empty():
			return false
		if host._gameplay_input_blocked() or _down(key) or (key in ["attack","skill"] and (_down("attack") or _down("skill"))):
			return true
		fingers[id] = {"key":key, "origin":pos, "verb":verb, "weapon":weapon, "cursor":pos}
	if not fingers.has(id):
		return false
	var f: Dictionary = fingers[id]
	var action := String(f.key)
	var rect := rect_for(action)
	f.cursor = pos
	var drag: Vector2 = pos - Vector2(f.origin)
	if action == "move":
		var v := (pos - rect.get_center()) / (rect.size.x * 76.0 / 232.0)
		move = Vector2.ZERO if up or v.length() <= 0.15 else v.normalized() * clampf((v.length()-0.15)/0.85,0.0,1.0)
		if absf(move.x) < absf(move.y)*0.16:
			move.x = 0
		elif absf(move.y) < absf(move.x)*0.16:
			move.y = 0
	elif action in ["attack","skill"]:
		aiming = drag.normalized() if drag.length() > clampf(rect.size.x * 0.13, 12.0, 22.0) else Vector2.ZERO
	if up:
		fingers.erase(id)
		var aim := aiming
		if action in ["attack","skill"]:
			aiming = Vector2.ZERO
		if not canceled and not host._gameplay_input_blocked():
			if host.runtime_controller.has_pending_combat_save():
				if action in ["attack","skill"] and host.in_run_runtime.has_active_combat():
					_delayed = {"action":action, "aim":aim, "at":Time.get_ticks_msec(), "weapon":f.weapon, "room":_room, "encounter":host.in_run_runtime.simulation.encounter_id}
				queue_redraw()
				return true
			if action in ["attack","skill"] and f.weapon == weapon:
				_strike(action,aim)
			elif action != "move" and rect.grow(8).has_point(pos):
				_tap(action, f.verb)
	queue_redraw()
	return true

func _strike(action: String, aim: Vector2) -> void:
	var runtime = host.in_run_runtime
	var me: Vector2 = host.player_controller.get_local_position()
	if aim == Vector2.ZERO and runtime.has_active_combat():
		var best := INF
		for enemy in runtime.simulation.enemies:
			if int(enemy.hp) <= 0:
				continue
			var distance := me.distance_squared_to(enemy.pos)
			if distance < best:
				aim = me.direction_to(enemy.pos)
				best = distance
	if aim == Vector2.ZERO:
		aim = host.player_controller.get_facing_vector()
	if action == "attack":
		host._fight_and_show_result(aim)
	elif _has("skill"):
		host._use_weapon_skill(aim)

func _tap(action: String, original: String) -> void:
	match action:
		"jump": host.player_controller.start_jump()
		"pause": host._show_pause_panel()
		"bag": host._show_inventory_panel()
		"reload":
			if not _reload:
				host._request_field_reload()
		"swap":
			var owned := Gear.owned_ids(host.in_run_runtime._weapon_unlocks())
			if not owned.is_empty():
				host._request_field_weapon(owned[(owned.find(weapon)+1)%owned.size()])
		"use":
			if original != _context():
				return
			match original:
				"拾取": host._pickup_nearby_from_ui()
				"撤离","逃离": host._request_extract_from_ui()
				"开箱","交互","搜索","查看": host._handle_interact_pressed()

func _ink(tone: Color) -> Color:
	return Color(tone,tone.a * _alpha)

func _plate(c: Vector2, radius: float, tone: Color, color: Color) -> void:
	var p := PackedVector2Array()
	for k in 8:
		p.push_back((c+Vector2.from_angle((k+0.5)*PI/4.0)*radius).round())
	draw_colored_polygon(p,_ink(color))
	p.append(p[0])
	draw_polyline(p,_ink(tone),2.0,true)

func _label(c: Vector2, value: String, px: int, tone: Color) -> void:
	var x := Ink.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var pos := (c+Vector2(-x*0.5,px*0.34)).round()
	draw_string_outline(Ink,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,_ink(EDGE))
	draw_string(Ink,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,_ink(tone))

func _pic(key: String, c: Vector2, side: float) -> void:
	draw_texture_rect(Icons.get(key,Icons.axe),_around(c,side),false,_ink(Color.WHITE))

func _draw() -> void:
	if safe.size.x < 1:
		return
	var joy := Vector2.ZERO
	_alpha = float(opacity.get("move",1))
	draw_set_transform(rect_for("move").get_center(),0,Vector2.ONE*float(sizes.get("move",1)))
	draw_circle(joy,99,_ink(Color(0.025,0.07,0.09,0.51)))
	draw_arc(joy,96,0,TAU,48,_ink(Color(0.95,0.86,0.64,0.52)),2,true)
	for i in 4:
		var n := Vector2.from_angle(i*PI/2)
		var v := n.orthogonal()
		draw_polyline(PackedVector2Array([joy+n*73-v*12,joy+n*84,joy+n*73+v*12]),_ink(MINT if move.dot(n)>0.65 else Color(0.96,0.9,0.72,0.75)),4,true)
	var q := joy + move*62
	_plate(q,41,GOLD,Color(0.1,0.18,0.19,0.93))
	_plate(q,32,Color("#896c43"),Color("#354746"))
	if move.length()>0.87:
		_label(joy-Vector2(0,54),"加速",22,MINT)
	for key: String in cells:
		if key=="move" or not _has(key):
			continue
		var rect := rect_for(key)
		var c := Vector2.ZERO
		var factor := float(sizes.get(key,1.0))
		_alpha = float(opacity.get(key,1.0))
		draw_set_transform(rect.get_center(),0.0,Vector2.ONE*factor)
		var radius := float(Layout.SIZE[key])*0.51
		var down := _down(key)
		var accent := MINT if key == "use" else GOLD if key in ["attack","skill"] else IVORY
		if down:
			accent=Color.WHITE
		_plate(c+Vector2(0,3),radius+1,EDGE,Color(0.03,0.06,0.07,0.73))
		_plate(c,radius,accent if key in ["attack","use"] or down else Color("#617a78"),Color("#845027") if down else Color("#55321e") if key=="attack" else Color("#15483f") if key=="use" else Color(0.08,0.15,0.17,0.88))
		_plate(c,radius-5,Color(accent,0.38 if key in ["attack","skill","use"] else 0.14),Color(0,0,0,0.02))
		for side in [-1,1]:
			var pin := c + Vector2(side*(radius*0.91-3),0)
			draw_rect(Rect2(pin-Vector2.ONE*2,Vector2(4,4)),_ink(Color("#cc9659")))
		match key:
			"attack":
				draw_set_transform(rect.get_center()-Vector2(0,12*factor),-0.38,Vector2.ONE*factor)
				_pic(String(weapon),Vector2.ZERO,87)
				draw_set_transform(rect.get_center(),0.0,Vector2.ONE*factor)
				_label(c+Vector2(0,36),"攻击",24,accent)
			"bag": _pic("bag",c,49)
			"pause":
				for x in [-9,9]:
					draw_rect(Rect2(c.x+x-4,c.y-12,8,24),accent)
			"use":
				if verb in ["拾取","开箱","搜索"]:
					_pic("chest",c-Vector2(0,13),42)
					_label(c+Vector2(0,20),verb,22,accent)
				else: _label(c,verb,25,accent)
			"skill":
				_label(c-Vector2(0,12),str(_skill_left)+"s" if _skill_left>0 else "技能",22,accent)
				_label(c+Vector2(0,13),String(_skill.get("name","")).left(4),16,IVORY)
			"jump":
				for y in [-21,-10]:
					var pt := c+Vector2(0,y)
					draw_polyline(PackedVector2Array([pt+Vector2(-14,9),pt,pt+Vector2(14,9)]),_ink(accent),4,true)
				_label(c+Vector2(0,17),"跳跃",21,accent)
			"swap","reload":
				_label(c,("装填中" if _reload else "装填") if key=="reload" else "切换",19 if key=="reload" and _reload else 22,accent)
		if aiming != Vector2.ZERO and down and key in ["attack","skill"]:
			var tip := c + aiming*(radius+30)
			var e := aiming.orthogonal()*10
			draw_colored_polygon(PackedVector2Array([tip,tip-aiming*23+e,tip-aiming*23-e]),_ink(GOLD))
