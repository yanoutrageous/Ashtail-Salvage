extends Node2D
## First recovery only. No focus changes. Only the visible lesson key accepts clicks.
const Motion := preload("res://scripts/presentation/art24/art24_motion_settings.gd")
const Keys := preload("res://scripts/core/input/semantic_action_hint.gd")
const FONT := preload("res://assets/fonts/PlayerUIFont.tres")
const BOX := preload("res://assets/ui/salvage_skin/chest.png")
const BAG := preload("res://assets/ui/salvage_skin/backpack.png")
const EXIT := preload("res://assets/ui/minimap/extract_icon.png")
const AXE := preload("res://assets/ui/salvage_skin/axe.png")
const FLAG := preload("res://assets/ui/minimap/flag_marker.png")
const GOLD := Color("#ffce75")
const MINT := Color("#87f6db")
const LIGHT := Color("#fff3d6")
const INK := Color("#091819")
const WARN := Color("#ff9766")
var host
var stage: StringName
var time := 0.0
var elapsed := 0.0
var still := false
var pickup_at := Vector2.ZERO
var loot: Texture2D
var fly := false
var waiting := false
var shortcut: Control
var finish_mark: Node2D

func _ready() -> void:
	# Mirror the existing confirmation without adding another tab stop.
	shortcut = Control.new()
	shortcut.name = "LessonKey"
	shortcut.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	shortcut.hide()
	add_child(shortcut)
	shortcut.gui_input.connect(_on_shortcut)

func _on_shortcut(event: InputEvent) -> void:
	if waiting and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var confirm := get_parent().get_node_or_null("Panel/Content/ConfirmButton") as Button
		if confirm and confirm.is_visible_in_tree() and not confirm.disabled:
			shortcut.accept_event()
			get_parent().confirmed.emit()


func present(run, data: Dictionary) -> void:
	host = run
	var next := StringName(data.get("id", &"")) if data.get("compact", false) else &""
	if next != stage:
		fly = stage in [&"drill_pickup", &"chest_rule", &"monster_rule"] and next == &"drill_carry"
		if not fly:
			pickup_at = Vector2.ZERO
			loot = null
		if is_instance_valid(finish_mark):
			finish_mark.hide()
		if next == &"exit_goal" and host.extract_confirm_button:
			if not is_instance_valid(finish_mark):
				finish_mark = Node2D.new()
				finish_mark.name = "BeaconConfirmation"
				host.extract_confirm_button.add_child(finish_mark)
				finish_mark.draw.connect(_draw_finish)
			finish_mark.show()
		stage = next
		time = 0.0
		elapsed = 0.04
		queue_redraw()
	waiting = data.get("blocking", false)
	if shortcut and (not waiting or not stage in [&"spawn_intro", &"number_rule"]):
		shortcut.hide()
	visible = waiting or stage in [&"drill_walk", &"chest_rule", &"monster_rule", &"drill_pickup", &"drill_carry", &"exit_goal"]
	set_process(visible)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	elapsed += delta
	if elapsed < 0.032:
		return
	still = Motion.reduce_motion_enabled()
	if not get_tree().paused:
		time += elapsed
	elapsed = 0.0
	queue_redraw()
	if is_instance_valid(finish_mark) and finish_mark.is_visible_in_tree():
		finish_mark.queue_redraw()

func _draw_finish() -> void:
	if stage != &"exit_goal" or host.extract_modal_mode != &"extract" or host.extract_confirm_button.disabled:
		return
	var b: Vector2 = host.extract_confirm_button.size
	var t := 0.0 if still else 3.0*cos(time*TAU)
	for s in [-1,1]:
		var mid := b/2 + Vector2(s*(b.x/2-18+t),0)
		var arrow := PackedVector2Array([mid+Vector2(7*s,-7),mid,mid+Vector2(7*s,7)])
		finish_mark.draw_polyline(arrow,INK,5)
		finish_mark.draw_polyline(arrow,LIGHT,2.5)

func _rect(node: Control) -> Rect2:
	if not is_instance_valid(node) or not node.is_visible_in_tree():
		return Rect2()
	return node.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, node.size)

func _draw() -> void:
	if not is_instance_valid(host) or stage == &"" or not host.run_context or not host.run_context.run_active:
		return
	draw_set_transform_matrix(get_global_transform_with_canvas().affine_inverse())
	var size := get_viewport_rect().size
	var c := Vector2(roundf(size.x * 0.51), roundf(size.y * 0.122))
	if waiting:
		var button := get_parent().get_node_or_null("Panel/Content/ConfirmButton") as Button
		var b := _rect(button)
		if not b.has_area():
			return
		_tap(b, GOLD)
		if stage in [&"spawn_intro", &"number_rule"]:
			if Keys.touch_active():
				# The real confirm button is the only touch target.
				shortcut.hide()
				var card := _rect(get_parent().get_node_or_null("Panel") as Control)
				var origin := Vector2(card.get_center().x, card.position.y - 72.0)
				draw_set_transform_matrix(get_global_transform_with_canvas().affine_inverse() * Transform2D(0.0, origin))
				if stage == &"spawn_intro":
					_intro()
				else:
					_scan()
					draw_set_transform_matrix(get_global_transform_with_canvas().affine_inverse())
					_map_ping()
				return
			var scale_factor := clampf((size.x - 560.0) / 410.0, 0.72, 1.0)
			if size.x < 820.0:
				shortcut.hide()
				return
			draw_set_transform_matrix(get_global_transform_with_canvas().affine_inverse() * Transform2D(0, Vector2(scale_factor,scale_factor), 0, c))
			if stage == &"spawn_intro":
				_intro()
			else:
				_scan()
			var key_width := _key(button.text)
			var screen_box := Rect2(c + Vector2(-key_width/2,45)*scale_factor, Vector2(key_width,37)*scale_factor)
			var local_box := get_global_transform_with_canvas().affine_inverse() * screen_box
			shortcut.position = local_box.position
			shortcut.size = local_box.size
			shortcut.visible = not button.disabled
			draw_set_transform_matrix(get_global_transform_with_canvas().affine_inverse())
			if stage == &"number_rule":
				_map_ping()
		return
	if host._gameplay_input_blocked():
		return
	if Keys.touch_active():
		_touch_prompt(c)
		return
	match stage:
		&"drill_walk":
			if time < 2.2:
				_map_ping()
		&"monster_rule":
			_fight(c)
		&"drill_carry":
			if fly and time < 1.1 and host.run_surface:
				var dest := _rect(host.run_surface.action_buttons.get(&"inventory"))
				if dest.has_area():
					_catch(dest, c)
		&"drill_pickup", &"chest_rule", &"exit_goal":
			_context()

func _touch_target(key: String, verb := "") -> Rect2:
	var pad := get_tree().get_first_node_in_group("gray_touch_pad") as Control
	if not is_instance_valid(pad) or not pad.is_visible_in_tree() or not pad.has_method("rect_for"):
		return Rect2()
	if key == "move" and Vector2(pad.get("move")).length_squared() > 0.04:
		return Rect2()
	# The same thumb button also offers generic search away from an object.
	# Only highlight it when it would actually advance the current lesson.
	if not verb.is_empty() and pad.get("verb") != verb:
		return Rect2()
	return pad.call("rect_for", key)


func _touch_prompt(c: Vector2) -> void:
	match stage:
		&"drill_walk":
			if time < 2.2:
				_map_ping()
			var stick := _touch_target("move")
			if not stick.has_area():
				return
			# Demonstrate a rightward drag. Keep the real stick unobstructed.
			var u := 1.0 if still else smoothstep(0.25, 1.12, fmod(time, 1.8))
			var start := Vector2(stick.get_center().x - 42.0, stick.position.y - 19.0)
			var tip := start + Vector2(84.0 * u, 0)
			draw_line(start, start + Vector2(84,0), INK, 7)
			draw_line(start, tip, GOLD, 4)
			_arrow(start + Vector2(96,0), 0.0, LIGHT, 1.4)
			draw_circle(tip, 12, INK)
			draw_circle(tip, 9, GOLD)
			draw_circle(tip, 5, LIGHT)
		&"monster_rule":
			var card := _rect(get_parent().get_node_or_null("Panel") as Control)
			_fight(Vector2(card.get_center().x, card.end.y + 54))
			var attack := _touch_target("attack")
			if attack.has_area() and time < 5.4:
				_tap(attack, GOLD)
		&"drill_carry":
			if fly and time < 1.1:
				var bag := _touch_target("bag")
				if bag.has_area():
					_catch(bag, c)
		&"drill_pickup", &"chest_rule", &"exit_goal":
			var verb := "拾取" if stage == &"drill_pickup" else ("开箱" if stage == &"chest_rule" else "撤离")
			var use := _touch_target("use", verb)
			if use.has_area():
				_tap(use, MINT if stage == &"exit_goal" else GOLD)
				if stage == &"drill_pickup":
					pickup_at = use.get_center()
			else:
				_context()


func _plate(box: Rect2) -> void:
	var a := box.position
	var b := box.end
	var pts := PackedVector2Array([a + Vector2(9,0),Vector2(b.x-9,a.y),Vector2(b.x,a.y+9),b-Vector2(0,9),b-Vector2(9,0),Vector2(a.x+9,b.y),Vector2(a.x,b.y-9),a+Vector2(0,9),a+Vector2(9,0)])
	draw_polyline(pts, Color("#040d12aa"), 6)
	draw_colored_polygon(pts, Color("#0b1c20f6"))
	draw_polyline(pts, Color("#957043"), 1.6)
	for x in [a.x+10,b.x-10]:
		for y in [a.y+10,b.y-10]:
			draw_rect(Rect2(x-2,y-2,4,4), Color("#bc9251"))

func _label(p: Vector2, word: String, col: Color, px := 19) -> void:
	var w := FONT.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_string(FONT,(p + Vector2(-w/2.0,px*0.34)).round(),word,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func _sprite(tex: Texture2D, p: Vector2, side: float, alpha := 1.0) -> void:
	var scale_v := tex.get_size() * (side / maxf(tex.get_width(),tex.get_height()))
	draw_texture_rect(tex, Rect2((p-scale_v*0.5).round(),scale_v),false,Color(Color.WHITE,alpha))

func _star(p: Vector2, radius: float, col: Color) -> void:
	var verts := PackedVector2Array()
	for i in 8:
		verts.append(p + Vector2.RIGHT.rotated(i*PI/4.0) * radius * (1.0 if i%2==0 else 0.32))
	draw_colored_polygon(verts,col)

func _arrow(p: Vector2, angle: float, col: Color, s:=1.0) -> void:
	var u := Vector2.RIGHT.rotated(angle) * s
	var v := u.orthogonal()
	var path := PackedVector2Array([p-u*7.0-v*7.0,p,p-u*7.0+v*7.0])
	draw_polyline(path,INK,7*s)
	draw_polyline(path,col,4*s)

func _tap(b: Rect2, col: Color) -> void:
	var hop := 0.0 if still else 5.0 - 5.0*cos(time*TAU*1.15)
	var pos := Vector2(b.end.x+9+hop,b.get_center().y)
	var dir := PI
	if pos.x > get_viewport_rect().size.x-42:
		pos.x = b.position.x-9-hop
		dir = 0.0
	_arrow(pos + Vector2.RIGHT.rotated(dir)*-12, dir, Color(col,0.72),1.1)
	_arrow(pos,dir,LIGHT,1.3)
	_frame(b.grow(3+hop*0.22),col)

func _frame(b: Rect2, col: Color) -> void:
	for sx in [-1,1]:
		for sy in [-1,1]:
			var pt := b.get_center()+b.size*Vector2(sx,sy)*0.5
			var corner := PackedVector2Array([pt-Vector2(sx*11,0),pt,pt-Vector2(0,sy*9)])
			draw_polyline(corner,INK,5)
			draw_polyline(corner,col,2.7)

func _key(key: String) -> float:
	var push := 0.0 if still else 4.0*pow(maxf(0.0,cos(time*TAU)),4)
	var w := maxf(84,FONT.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+24)
	draw_rect(Rect2(-w/2-2,45,w+4,37),INK)
	draw_rect(Rect2(-w/2,47,w,32), Color("#9c682e"))
	draw_rect(Rect2(-w/2,47+push,w,27), GOLD)
	_label(Vector2(0,60+push),key,INK,17)
	return w

func _intro() -> void:
	_plate(Rect2(-194,-61,388,117))
	var seq := fmod(time*1.02,3.0)
	for i in 3:
		var p := Vector2((i-1)*123,-17)
		var lift := 1.0 if still else smoothstep(0.0,0.18,1-absf(seq-i-0.5)*2)
		var tint := MINT if i==2 else GOLD
		_sprite([BOX,BAG,EXIT][i],p-Vector2(0,lift*3),55+lift*6,0.74+lift*0.26)
		_label(p + Vector2(0,43),["找物资","装进包","撤离"][i],tint if lift>0.4 else LIGHT)
		if lift>0.01:
			_star(p+Vector2(26,-22),7*lift,LIGHT)
		if i<2:
			for j in 3:
				_arrow(p+Vector2(50+j*12,0),0,Color(tint,0.32+0.68*lift),0.8)

func _scan() -> void:
	_plate(Rect2(-184,-61,368,117))
	var u := 1.0 if still else smoothstep(0.1,1.2,fmod(time,2.36))
	for x in 3:
		for y in 2:
			var p := Vector2(-139+44*x,-26+44*y)
			var on := x==1 and y==0
			var danger := x==0 and y==1
			var box := Rect2(p-Vector2(20,20),Vector2(40,40))
			draw_rect(box,Color("#423322") if danger else Color("#21474a"))
			draw_rect(box,GOLD if on or danger else Color(MINT,0.28+0.5*u),false,2)
			if on:
				_label(p,"1",LIGHT,28)
			elif danger:
				_sprite(FLAG,p,35)
			elif x==2 and y==1:
				_sprite(EXIT,p,29)
	_star(Vector2(-107,-14).lerp(Vector2(-128,7),u),5.5,LIGHT)
	_label(Vector2(74,-21),"周围有 1 间雷房",GOLD,20)
	_label(Vector2(74,14),"斜角也算",LIGHT,19)

func _map_ping() -> void:
	var panel: Control = host.minimap_panel
	if not is_instance_valid(panel):
		return
	var cell := _rect(panel.get_node_or_null("Grid/MiniMapCell_0_1"))
	if not cell.has_area():
		return
	var u := 1.0 if still else smoothstep(0.1,1.2,fmod(time,2.36))
	if stage == &"number_rule":
		var center := _rect(panel.get_node_or_null("Grid/MiniMapCell_1_0"))
		if center.has_area():
			_frame(center.grow(-1),MINT)
			_star(center.get_center().lerp(cell.get_center(),0.22+0.53*u),7,LIGHT)
	_frame(cell.grow(3.0-3*u),GOLD)
	_star(cell.position+Vector2(6,4),7,GOLD)

func _context() -> void:
	if not host.room_runtime_view:
		return
	var ui = host.room_runtime_view.context_popup
	if not is_instance_valid(ui) or not ui.is_visible_in_tree():
		return
	if stage == &"drill_pickup":
		if not ui.item_list:
			return
		for row in ui.item_list.get_children():
			if row.get_child_count() < 2:
				continue
			var action := row.get_child(-1) as Button
			var b := _rect(action)
			if b.has_area() and not action.disabled and action.text.contains("拾取"):
				_tap(b, GOLD)
				pickup_at = b.get_center()
				var info := row.get_child(0) as Button
				if info and info.icon:
					loot = info.icon
					pickup_at = _rect(info).position + Vector2(18,20)
				return
	elif ui.primary_button and not ui.primary_button.disabled:
		var box := _rect(ui.primary_button)
		if box.has_area() and ((stage == &"exit_goal" and ui.context_kind == &"exit") or (stage == &"chest_rule" and ui.context_kind == &"chest")):
			_tap(box, MINT if stage == &"exit_goal" else GOLD)

func _catch(dest: Rect2, c: Vector2) -> void:
	var start := pickup_at if pickup_at != Vector2.ZERO else Vector2(c.x, get_viewport_rect().size.y*0.45)
	var end := dest.get_center()
	if not still and time < 0.73:
		var u := smoothstep(0.0,0.75,time)
		var ctrl := Vector2(end.x+44,minf(start.y,end.y)-22)
		for j in range(6,0,-1):
			var a := maxf(0,u-j*0.024)
			_star(start.bezier_interpolate(ctrl,ctrl,end,a),6-j*0.7,Color(GOLD,1-j*0.13))
		var pos := start.bezier_interpolate(ctrl,ctrl,end,u)
		_sprite(loot if loot != null else BAG,pos,38+14*sin(PI*u))
	else:
		_frame(dest.grow(3),MINT)
		_label(end+Vector2(0, 56 if end.y < 66 else -48),"已装包",MINT)
		if not still:
			for j in 5:
				_star(end+Vector2.RIGHT.rotated(-0.48-j*0.55)*(24+100*(time-0.7)),5,GOLD)

func _fight(c: Vector2) -> void:
	if not host.room_runtime_view:
		return
	var foes: Array = host.room_runtime_view.combat_snapshot.get("enemies", [])
	if foes.is_empty():
		return
	var dodge := false
	for foe in foes:
		if foe.get("state", &"") in [&"warning", &"active"]:
			dodge = true
	c.y -= 16
	var key := Keys.current_compact_display_label(&"attack")
	var caption := "避开亮区" if dodge else ("点按攻击" if Keys.touch_active() else key+"  攻击")
	var w := maxf(110,FONT.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x*0.5+48)
	_plate(Rect2(c-Vector2(w,28),Vector2(w*2,56)))
	var p := c-Vector2(w-42,0)
	var beat := 0.0 if still else pow(0.5-0.5*cos(time*TAU*1.5),2)
	if dodge:
		for s in [-1,1]:
			_arrow(p+Vector2(s*(12+6*beat),0),0.0 if s>0 else PI,WARN)
	else:
		draw_set_transform_matrix(get_global_transform_with_canvas().affine_inverse()*Transform2D(beat*0.9-0.4,p+Vector2(0,beat*4)))
		_sprite(AXE,Vector2.ZERO,41)
		draw_set_transform_matrix(get_global_transform_with_canvas().affine_inverse())
	_label(c+Vector2(22,0),caption,WARN if dodge else GOLD)
