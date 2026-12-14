extends RefCounted
## Keep touch preferences entirely separate from campaign saves. Coordinates
## are relative to the safe viewport and resolved again after a resize.
const FILE := "user://field_touch_v1.cfg"
const SIZE := {"move":232,"attack":138,"jump":92,"skill":94,"use":102,"bag":68,"pause":68,"swap":82,"reload":82}
const TITLE := {"move":"移动摇杆","attack":"普通攻击","jump":"跳跃","skill":"武器技能","use":"场景交互","bag":"背包","pause":"暂停","swap":"切换武器","reload":"装填"}
const MAX_SCALE := 1.4
const MIN_ALPHA := 0.4
const GAP := 5.0

static func minimum(key: String) -> float:
	return maxf(0.75,ceilf(60.0 / SIZE[key] * 20.0)/20.0)

static func limits(area: Rect2) -> Array[Rect2]:
	var mid := area.get_center()
	var start := area.position
	var end := area.end
	return [
		Rect2(start,Vector2(286,396)),
		Rect2(mid.x-276,start.y,552,236),
		Rect2(end.x-282,start.y,196,239),
		Rect2(end.x-80,start.y,80,80),
		Rect2(mid.x-144,end.y-71,288,71),
		Rect2(mid.x-93,mid.y-90,186,180)
	]

static func defaults(area: Rect2) -> Dictionary:
	var br := area.end
	var tr := Vector2(br.x,area.position.y)
	return {
		"move":Vector2(area.position.x+141,br.y-141),
		"attack":br-Vector2(121,126),
		"jump":br-Vector2(248,80),
		"skill":br-Vector2(86,256),
		"use":br-Vector2(253,208),
		"bag":tr+Vector2(-44,199),
		"pause":tr+Vector2(-44,122),
		"swap":Vector2(area.get_center().x+197,br.y-51),
		"reload":Vector2(area.get_center().x-197,br.y-51)
	}

static func _valid(rect: Rect2, obstacles: Array[Rect2]) -> bool:
	for block in obstacles:
		if rect.intersects(block):
			return false
	return true

# The closest free position is either the requested position, a corner, or
# a projection onto an obstacle edge. Try edges instead of scanning pixels.
static func fit(key: String, center: Vector2, scale: float, area: Rect2, cells: Dictionary) -> Rect2:
	var extent := Vector2.ONE * (roundf(float(SIZE[key])*scale*0.5)*2.0)
	var blocks := limits(area)
	for other in cells:
		if other != key:
			blocks.append(Rect2(cells[other]).grow(GAP))
	var lo := area.position.ceil()+Vector2.ONE*5
	var hi := area.end.floor()-extent-Vector2.ONE*5
	if hi.x < lo.x or hi.y < lo.y:
		return Rect2()
	var at := (center-extent*0.5).round().clamp(lo,hi)
	var requested := Rect2(at,extent)
	if _valid(requested,blocks):
		return requested
	var xs := [at.x,lo.x,hi.x]
	var ys := [at.y,lo.y,hi.y]
	for block in blocks:
		xs.append(clampf(floorf(block.position.x-extent.x),lo.x,hi.x))
		xs.append(clampf(ceilf(block.end.x),lo.x,hi.x))
		ys.append(clampf(floorf(block.position.y-extent.y),lo.y,hi.y))
		ys.append(clampf(ceilf(block.end.y),lo.y,hi.y))
	var best := Rect2()
	var score := INF
	for x: float in xs:
		if (at.x-x)**2 > score:
			continue
		for y: float in ys:
			var delta := at.distance_squared_to(Vector2(x,y))
			if delta < score:
				var rect := Rect2(Vector2(x,y),extent)
				if _valid(rect,blocks):
					score = delta
					best = rect
	return best

static func resolve(area: Rect2, prefs: Dictionary) -> Dictionary:
	var cells := {}
	var opacity := {}
	var sizes := {}
	var centers := defaults(area)
	for key: String in centers:
		var data: Vector4 = prefs.get(key,Vector4(-1,-1,1,1))
		var center: Vector2 = centers[key] if data.x < 0 else area.position + area.size * Vector2(data.x,data.y)
		var scale := clampf(data.z,minimum(key),MAX_SCALE)
		var rect := fit(key,center,scale,area,cells)
		while not rect.has_area() and scale > minimum(key):
			scale = maxf(scale-0.05,minimum(key))
			rect = fit(key,center,scale,area,cells)
		if not rect.has_area() and not prefs.is_empty():
			return resolve(area,{})
		if not rect.has_area():
			rect = Rect2(Vector2(center)-Vector2.ONE*float(SIZE[key])*0.5,Vector2.ONE*float(SIZE[key]))
		cells[key] = rect
		opacity[key] = clampf(data.w,MIN_ALPHA,1.0)
		sizes[key] = scale
	return {"cells":cells,"opacity":opacity,"sizes":sizes}

static func read() -> Dictionary:
	var result := {}
	var file := ConfigFile.new()
	if not FileAccess.file_exists(FILE) or file.load(FILE) != OK:
		return result
	for key in SIZE:
		var v: Variant = file.get_value("pad",key,null)
		if v is Vector4 and v.is_finite() and v.x >= 0 and v.x <= 1 and v.y >= 0 and v.y <= 1:
			result[key] = v
	return result

static func write(area: Rect2, cells: Dictionary, sizes: Dictionary, opacity: Dictionary) -> bool:
	var file := ConfigFile.new()
	for key in SIZE:
		var pos: Vector2 = (cells[key].get_center()-area.position)/area.size
		file.set_value("pad",key,Vector4(pos.x,pos.y,sizes[key],opacity[key]))
	var temp := FILE+".tmp"
	if file.save(temp) != OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(FILE)) == OK
