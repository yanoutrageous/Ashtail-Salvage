extends Control
## Full-screen touch calibration. Input and drawings use the same viewport
## coordinates as the live controls, including on a letterboxed display.
const Layout := preload("res://scripts/ui/run_surface/touch_layout.gd")
const Ink := preload("res://assets/fonts/PlayerUIFont.tres")
const CanvasArt := preload("res://assets/voxel/station/ledger.png")
const Btn := preload("res://assets/ui/salvage_skin/button_normal.png")
const Primary := preload("res://assets/ui/salvage_skin/button_primary.png")
const GOLD := Color("#ffd185")
const CREAM := Color("#faedd6")
const GREEN := Color("#94f2ca")
const LINE := Color("#58736e")
var pad
var preview
var area := Rect2()
var selected := "attack"
var regions := {}
var handle := -100
var action := ""
var offset := Vector2.ZERO
var message := ""
var _timer := 0.0
var _prior := Rect2()
var _prior_size := 1.0
var _prior_alpha := 1.0

func setup(source) -> void:
	pad = source
	name = "TouchLayoutEditor"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	area = source.safe
	preview = pad.get_script().new()
	preview.name = "PadPreview"
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.set_process(false)
	preview.is_preview = true
	preview.verb = "交互"
	preview._skill = {"name":"武器技"}
	preview.weapon = source.weapon
	add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview.safe = area
	preview.cells = source.cells.duplicate()
	preview.sizes = source.sizes.duplicate()
	preview.opacity = source.opacity.duplicate()
	var origin := Vector2(area.get_center().x-272,area.position.y+8)
	regions = {
		"size":Rect2(origin+Vector2(110,47),Vector2(324,54)),
		"opacity":Rect2(origin+Vector2(110,101),Vector2(324,54)),
		"reset":Rect2(origin+Vector2(15,159),Vector2(163,55)),
		"cancel":Rect2(origin+Vector2(190,159),Vector2(154,55)),
		"save":Rect2(origin+Vector2(356,159),Vector2(173,55)),
	}
	queue_redraw()

func _notice(text: String) -> void:
	message = text
	_timer = 2.1
	queue_redraw()

func _process(delta: float) -> void:
	if _timer > 0.0:
		_timer -= delta
		if _timer <= 0.0:
			message = ""
			queue_redraw()

func _text(c: Vector2, text: String, px: int, color: Color) -> void:
	var span := Ink.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
	draw_string(Ink,(c+Vector2(-span.x*0.5,px*0.35)).round(),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _draw() -> void:
	if not is_instance_valid(preview):
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0e1a1d"))
	draw_texture_rect(CanvasArt,area,false,Color(0.91,0.94,0.96,0.55))
	var zones := Layout.limits(area)
	for i in zones.size():
		if i == 1:
			continue
		var reserve := zones[i].grow(-7)
		draw_rect(reserve,Color("#07151a78"))
		draw_rect(reserve,Color("#344b4c"),false,2)
		_text(reserve.get_center(),["生命 · 任务","","小地图","音乐","武器 · 弹药","人物"][i],19,LINE.lightened(0.12))
	var origin := Vector2(area.get_center().x-272,area.position.y+8)
	var box := Rect2(origin,Vector2(544,225))
	draw_rect(box,Color("#112528"))
	draw_rect(box,LINE,false,2)
	_text(origin+Vector2(92,27),"按键布局",26,GOLD)
	_text(origin+Vector2(354,28),"选中并拖动按键，滑动调节",20,CREAM)
	for key in ["size","opacity"]:
		var bar: Rect2 = regions[key]
		var is_size: bool = key == "size"
		var pct: float = preview.sizes[selected] if is_size else preview.opacity[selected]
		var fraction := inverse_lerp(Layout.minimum(selected),Layout.MAX_SCALE,pct) if is_size else inverse_lerp(Layout.MIN_ALPHA,1.0,pct)
		var tone := GOLD if is_size else GREEN
		var a := Vector2(bar.position.x,bar.get_center().y)
		var b := a+Vector2(bar.size.x,0)
		var thumb := a.lerp(b,fraction)
		_text(a-Vector2(55,0),"大小" if is_size else "不透明度",21,CREAM)
		_text(b+Vector2(56,0),"%d%%" % roundi(pct*100),24,tone)
		draw_line(a,b,LINE,7)
		draw_line(a,thumb,tone,7)
		draw_rect(Rect2(thumb-Vector2(11,16),Vector2(22,32)),tone)
		draw_rect(Rect2(thumb-Vector2(4,7),Vector2(8,14)),Color("#43372a"))
	for key in ["reset","cancel","save"]:
		var rect: Rect2 = regions[key]
		draw_texture_rect(Primary if key=="save" else Btn,rect,false,Color("#d3cdb1") if action==key else Color.WHITE)
		_text(rect.get_center(),{"reset":"恢复默认","cancel":"取消","save":"保存布局"}[key],23,Color("#251608") if key=="save" else CREAM)
	var focus: Rect2 = preview.cells[selected]
	for x in [-1,1]:
		for y in [-1,1]:
			var at := focus.get_center()+focus.size*0.5*Vector2(x,y)
			draw_polyline(PackedVector2Array([at-Vector2(12*x,0),at,at-Vector2(0,12*y)]),GOLD,4)
	var center := area.get_center()
	_text(center-Vector2(0,31),"正在调整",21,GREEN)
	_text(center+Vector2(0,5),Layout.TITLE[selected],29,GOLD)
	_text(center+Vector2(0,44),message if not message.is_empty() else "自动避让",18,CREAM)

func _change(pos: Vector2) -> void:
	if action == "move_key":
		var rect := Layout.fit(selected,pos+offset,preview.sizes[selected],area,preview.cells)
		if rect.has_area():
			preview.cells[selected] = rect
	elif action == "size" or action == "opacity":
		var bar: Rect2 = regions[action]
		var fraction := clampf((pos.x-bar.position.x)/bar.size.x,0.0,1.0)
		if action == "size":
			var scale_factor := snappedf(lerpf(Layout.minimum(selected),Layout.MAX_SCALE,fraction),0.05)
			var rect := Layout.fit(selected,_prior.get_center(),scale_factor,area,preview.cells)
			if rect.has_area():
				preview.cells[selected] = rect
				preview.sizes[selected] = scale_factor
			else:
				_notice("此处空间不足")
		else:
			preview.opacity[selected] = snappedf(lerpf(Layout.MIN_ALPHA,1.0,fraction),0.05)
	preview.queue_redraw()
	queue_redraw()

func _stop(cancelled: bool) -> void:
	if cancelled and action in ["move_key","size","opacity"]:
		preview.cells[selected] = _prior
		preview.sizes[selected] = _prior_size
		preview.opacity[selected] = _prior_alpha
		preview.queue_redraw()
	handle = -100
	action = ""
	queue_redraw()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		_stop(true)

func _input(event: InputEvent) -> void:
	if is_instance_valid(pad) and pad.editing:
		get_viewport().set_input_as_handled()
		consume(event)

func consume(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("cancel"):
		pad.close_editor()
		return
	var id := -9
	var down := false
	var up := false
	var cancelled := false
	if event is InputEventScreenTouch:
		id = event.index
		down = event.pressed
		up = not down
		cancelled = event.canceled
	elif event is InputEventScreenDrag:
		id = event.index
	elif event is InputEventMouseButton or event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event is InputEventMouseButton:
			if event.button_index != MOUSE_BUTTON_LEFT:
				return
			down = event.pressed
			up = not down
	else:
		return
	var pos: Vector2 = event.position
	if down and handle == -100:
		for key: String in regions:
			if regions[key].has_point(pos):
				action = key
				break
		if action.is_empty():
			for key: String in preview.cells:
				if preview.cells[key].has_point(pos):
					selected = key
					action = "move_key"
					offset = preview.cells[key].get_center()-pos
					break
		if action.is_empty():
			return
		handle = id
		_prior = preview.cells[selected]
		_prior_size = preview.sizes[selected]
		_prior_alpha = preview.opacity[selected]
	if handle != id:
		return
	if cancelled:
		_stop(true)
		return
	_change(pos)
	if up:
		var button := action
		_stop(false)
		if not regions.has(button) or not regions[button].has_point(pos):
			return
		match button:
			"reset":
				var initial := Layout.resolve(area,{})
				preview.cells = initial.cells
				preview.opacity = initial.opacity
				preview.sizes = initial.sizes
				preview.queue_redraw()
				_notice("保存后生效")
			"cancel": pad.close_editor()
			"save":
				if Layout.write(area,preview.cells,preview.sizes,preview.opacity):
					pad.apply_layout()
					pad.close_editor()
				else:
					_notice("未保存，请重试")
