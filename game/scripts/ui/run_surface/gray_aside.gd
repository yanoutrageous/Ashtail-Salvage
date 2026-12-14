extends PanelContainer
## A short, non-interactive aside in the HUD margin. Never steals an input or
## covers a target. Text is driven by the same audio clock as the actor's mouth.
const CaseArt := preload("res://scripts/ui/run_surface/run_vector_skin.gd")
const Type := preload("res://scripts/presentation/art10_ui_skin_kit.gd")
# Keep the punchline off the screen until the pause has actually happened.
const PARTS := {
	&"wake": ["没睡！", .79, "我在闭眼巡逻！"],
	&"watch": ["哎？这班……", .91, "怎么比我尾巴还长啊？"],
	&"home": ["我闻到了！", 1.39, "下班的味儿！"],
	&"full": ["塞不下啦！", 1.16, "要不，塞帽子里？"],
	&"mine": ["嘶……", .47, "踩雷也算事假啊？"],
	&"rest": ["压力小了。", 1.34, "工资呢？"],
	&"shift": ["呼……", .53, "这得算加班啊！"],
	&"tail": ["轻点儿！", .85, "这条尾巴是我自己的！"],
	&"spring": ["嘿！", .37, "还带回弹的？"],
	&"pack": ["嘿！", .32, "一块儿打包！"],
	&"carry": ["好嘞！", .56, "打包带走！"],
	&"hurt": ["哎哟！", .59, "这算工伤吧？"],
	&"found": ["嘿，", .31, "这个还能用！"],
	&"prize": ["嘘！", .53, "没人看见吧？"],
}
var heading := Label.new()
var words := Label.new()
var last_kind := &""
var layout_scale := 0.0
var last_width := 0.0


func _init() -> void:
	name = "GrayAside"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	add_theme_stylebox_override(&"panel", CaseArt.frame(CaseArt.PANEL,Vector4(12,8,10,9)))
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation",2)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rows)
	for line: Label in [heading,words]:
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.autowrap_mode = TextServer.AUTOWRAP_OFF
		rows.add_child(line)
	hide()


func say(key: StringName, age: float, duration: float, rail: Rect2, factor: float) -> void:
	if not PARTS.has(key) or rail.size.x < 144.0 or rail.size.y < 66.0:
		if visible:
			hide()
		last_kind = &""
		return
	var entry: Array = PARTS[key]
	var second := age >= float(entry[1])
	if last_kind != key or layout_scale != factor or last_width != rail.size.x:
		layout_scale = factor
		last_width = rail.size.x
		last_kind = key
		var base_size := mini(17, maxi(12,floori((rail.size.x-22.0)/11.0)))
		var font_px := mini(base_size,Type.scaled_font_size(16,factor))
		heading.text = "灰尾   /   " + String(entry[0])
		Type.apply_label(heading, mini(14,font_px), Color("#ffcc7f"))
		heading.autowrap_mode = TextServer.AUTOWRAP_OFF
		Type.apply_label(words, font_px, Color("#fff2d7"))
		words.autowrap_mode = TextServer.AUTOWRAP_OFF
		words.text = String(entry[2])
		for l: Label in [heading,words]:
			l.add_theme_font_size_override(&"font_size",mini(14,font_px) if l == heading else font_px)
			var fs := l.get_theme_font_size(&"font_size")
			while fs > 10 and l.get_theme_font(&"font").get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x > rail.size.x-24.:
				fs -= 1
			l.add_theme_font_size_override(&"font_size",fs)
		custom_minimum_size.x = rail.size.x
		size = Vector2(rail.size.x, 24.0+font_px*2.4)
		words.modulate.a = 0.0
	if size.y > rail.size.y or size.x > rail.size.x + 1.0:
		hide()
		return
	var still := bool(ProjectSettings.get_setting("accessibility/reduce_motion",false))
	var reveal := smoothstep(0.0,.09,age)
	position = (rail.position+Vector2(0., 0. if still else 5.*(1.-reveal))).round()
	modulate.a = reveal*(1.0-smoothstep(duration-.12,duration,age))
	words.modulate.a = smoothstep(float(entry[1])-.065,float(entry[1])+.045,age) if second else 0.0
	show()
