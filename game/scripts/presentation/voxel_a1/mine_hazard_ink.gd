extends RefCounted
## Painted ground cues below the actor pass. All distances here are projected pixels.
## The outer edge stays still while the material behind it gathers or recoils.
const Works := preload("res://assets/voxel/hostile_m3/works.svg")
const Stroke := preload("res://scripts/presentation/voxel_a1/voxel_attack_textures.gd")
enum Row { CAST, GEL, FLUX, FORK, TRACK, PIKE, CURRENT, SLIP }
const SHEETS := 8.0


# The model is rendered in a separate viewport. This small glint uses the
# projected tip after the GLB pose has been applied, over the metal itself.
class PointHeat:
	extends Node2D
	var reach := Vector2.ZERO
	var axis := Vector2.RIGHT
	var heat := 0.0
	var peak := 0.0

	func track(tip: Vector2, grip: Vector2, energy: float, delta: float) -> void:
		position = tip
		axis = grip.direction_to(tip)
		peak = maxf(0.0, peak - delta)
		heat = energy
		visible = heat > 0.015 or peak > 0.001
		if visible:
			queue_redraw()

	func strike(contact: Vector2) -> void:
		reach = contact
		peak = 0.145
		show()
		queue_redraw()

	func _draw() -> void:
		var burst := smoothstep(0.0, 0.13, peak)
		var gleam := maxf(heat, burst)
		var gold := Color("#ff942e", gleam * 0.84)
		var core := Color("#fffcc8", gleam)
		var size := lerpf(1.3, 4.7, gleam) + burst * 1.3
		var tip := reach - position
		if burst > 0.01 and tip.length() > 3.0:
			var side := tip.normalized().orthogonal()
			var mid := tip * 0.38
			var edge := Color("#ff952f", 0.02)
			var white := Color("#fff3b0", burst)
			var fire := Color("#ff9636", 0.73 * burst)
			for sign_x: float in [-1.0, 1.0]:
				var ridges := side * sign_x * size
				draw_polygon(PackedVector2Array([Vector2.ZERO, mid + ridges * 1.58, tip, mid]),
					PackedColorArray([fire, edge, fire, fire]))
				draw_polygon(PackedVector2Array([Vector2.ZERO, mid + ridges * 0.50, tip, mid]),
					PackedColorArray([white, fire, white, white]))
		var cross_axis := axis.orthogonal().rotated(-0.38)
		for direction: Vector2 in [axis, -axis, cross_axis, -cross_axis]:
			var width := direction.orthogonal() * size * 0.53
			var length := size * (2.6 if direction == -axis else 1.88)
			draw_polygon(PackedVector2Array([-width, direction * length, width, Vector2.ZERO]),
				PackedColorArray([gold, Color(gold, 0.0), gold, core]))
		draw_circle(Vector2.ZERO, size * 0.43, core)


# Both burning tips are re-projected from the posed fork each frame.
# Points contain the two prongs and their root, head first on the real swing.
class ForkHeat:
	extends Node2D
	var where := PackedVector2Array()
	var heat := 0.0
	var moving := false
	var flare := 0.0
	var after := 0.0
	var old := PackedVector2Array()
	# The cast on the floor is a preview, not the striking edge. Project the
	# same clipped, time-stamped blade strip used by the 3D pass. No arc is
	# invented between the actor and the player, even at a column or doorway.
	const LEAF := preload("res://assets/voxel_a1/weapon_ink/axe_drybrush.png")
	const ROWS := 26
	const RAILS := 7
	var _iron := PackedVector2Array()
	var _ink := PackedColorArray()
	var _strokes := PackedInt32Array()
	var _scuff := PackedVector2Array()
	var _grain := PackedVector2Array()
	var _ash := PackedColorArray()
	var _slips := PackedInt32Array()
	var _curl := false

	func _init() -> void:
		_iron.resize(ROWS*RAILS)
		_ink.resize(ROWS*RAILS)
		_scuff.resize(ROWS*2)
		_ash.resize(ROWS*2)
		for j in ROWS:
			_grain.append(Vector2(j/float(ROWS-1),.0))
			_grain.append(Vector2(j/float(ROWS-1),1.))
			if j>0:
				var m := 2*j
				_slips.append_array(PackedInt32Array([m-2,m-1,m,m,m-1,m+1]))
				for k in range(1,RAILS):
					var a := j*RAILS+k
					_strokes.append_array(PackedInt32Array([a-RAILS-1,a-RAILS,a-1,a-1,a-RAILS,a]))

	func engrave(samples: Array, now: float) -> void:
		if samples.size()<2 or heat < .08:
			return
		var viewport := get_parent()
		var end := samples.size()-1
		var start := maxi(end-ROWS+1,0)
		var last: Vector3 = samples[end].blade[1]
		var first: Vector3 = samples[start].blade[1]
		var load_factor := smoothstep(.026,.38,first.distance_to(last))
		if load_factor<.025:
			return
		_curl = true
		var offset := ROWS-1-end+start
		var outer := Vector2.ZERO
		for i in range(start,end+1):
			var j := offset+i-start
			var age := now-float(samples[i].at)
			var alive := 1.-smoothstep(.0,.188,age)
			var taper := sqrt(alive) * smoothstep(.0,.38,float(i-start)/(end-start))
			var pts: PackedVector3Array=samples[i].blade
			outer = viewport.picture_position(pts[1])
			var radial: Vector2 = outer-viewport.picture_position(pts[0])
			var broad := radial * taper * (1.01+.113*sin(float(i)*2.5))
			var scale := heat*load_factor*alive
			var lip := outer + radial.normalized()*2.7*taper
			var v := j*RAILS
			_iron[v] = lip
			_iron[v+1] = lip-broad*.076
			_iron[v+2] = lip-broad*.175
			_iron[v+3] = lip-broad*.36
			_iron[v+4] = lip-broad*.56
			_iron[v+5] = lip-broad*.68
			_iron[v+6] = lip-broad
			_ink[v] = Color("#d35316",.08*scale)
			_ink[v+1] = Color("#fff5b4",.99*scale)
			_ink[v+2] = Color("#ffb139",.97*scale)
			_ink[v+3] = Color("#e55415",.65*scale)
			_ink[v+4] = Color("#762425",.22*scale)
			_ink[v+5] = Color("#ffb236",.54*scale)
			_ink[v+6] = Color("#6c2416",.017*scale)
			_scuff[2*j]=lip-broad*.12
			_scuff[2*j+1]=lip-broad*.93
			_ash[j*2]=Color("#fff5ac",scale*.90)
			_ash[j*2+1]=Color("#ff9e3d",scale*.32)
		# Reuse a fixed-size, indexed strip. Collapse only the empty tail.
		for i in offset:
			for k in RAILS:
				_iron[i*RAILS+k]=_iron[offset*RAILS]
				_ink[i*RAILS+k]=Color.TRANSPARENT
			for k in 2:
				_scuff[2*i+k]=_scuff[offset*2]
				_ash[2*i+k]=Color.TRANSPARENT


	func track(points: PackedVector2Array, progress: float, firing: bool, delta: float, still: bool) -> void:
		_curl=false
		if not firing and not moving and progress<=.001 and after<=0.0:
			hide()
			return
		if moving and not firing:
			after = .103
		after=maxf(0.,after-delta)
		old = where
		where = points
		moving = firing
		var u := clampf(progress,0.,1.)
		heat = .30+.70*smoothstep(.08,.99,u) if progress>0. else 0.
		if firing:
			heat = 1.-.32*smoothstep(.24,1.,u)
		heat = maxf(heat,.65*smoothstep(.0,.10,after))
		flare = 0.0 if still else (1.0-smoothstep(.18,.81,u) if firing else .44*smoothstep(.60,.97,u))
		visible = heat>.007
		if visible:
			queue_redraw()

	func _draw() -> void:
		if where.size()!=3:
			return
		if _curl:
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),_strokes,_iron,_ink)
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),_slips,_scuff,_ash,_grain,PackedInt32Array(),PackedFloat32Array(),LEAF.get_rid())
		var heat0 := Color("#ff9f30",heat)
		var glow := Color("#fff8bd",.55+.45*heat)
		var back := Color("#b12d0b",.12*heat)
		for i in 2:
			var tip := where[i]
			var dir := where[2].direction_to(tip)
			if dir.length_squared()<.5:
				continue
			var width := 1.5+heat*1.03+flare*1.13
			var n := dir.orthogonal()*width
			var start := tip.lerp(where[2],.49)
			var tip_end := tip + dir*(2.0+flare*5.)
			if moving and old.size()==3:
				var run := old[i]-tip
				if run.length()>1. and run.length()<56.:
					var side := run.normalized().orthogonal()*width
					draw_polygon(PackedVector2Array([old[i],tip+side*1.42,tip-side*1.42]),
						PackedColorArray([back,heat0,glow]))
			draw_polygon(PackedVector2Array([start,tip+n*1.38,tip_end+dir*3.,tip-n*1.38]),
				PackedColorArray([back,heat0,glow,heat0]))
			draw_polygon(PackedVector2Array([start,tip+n*.5,tip_end,tip-n*.5]),
				PackedColorArray([heat0,glow,glow,glow]))
			if i==0 and flare>.12:
				for side in [-1.,1.]:
					draw_polygon(PackedVector2Array([tip-dir*1.6,tip+n*float(side)*(2.75+2.*flare),tip+dir*1.6]),
						PackedColorArray([glow,back,glow]))

# Twin gold seams press into the floor along the two faces of the fork.
# The dark plate remains inside the exact warning fan, including columns.
static func _cast_iron(canvas: Node2D, center: Vector2, outline: PackedVector2Array, reach: float,
		t: float, fire: bool, still: bool) -> void:
	var count := outline.size()-1
	var pull := .68 if still else (1. if fire else smoothstep(.01,.985,t))
	var apex := .56 if still else (.58-.56*smoothstep(-.04,.64,t) if fire else 1.-.42*pow(pull,2.2))
	var heat := (1.-smoothstep(.14,.96,t)) if fire else .45+.43*pull
	# The last active tick can evaluate exactly to 0. Avoid projecting
	# zero-width blades at the end of the fade, especially at 60/120 Hz.
	if heat < .015 or reach < .5:
		return
	# A single connected cast. Five ridges form a crown on the inner margin.
	var pos := PackedVector2Array()
	var colors := PackedColorArray()
	var idx := PackedInt32Array()
	var prev := 0.0
	for i in count+1:
		var f := float(i)/count
		var delta := outline[i]-center
		var d := delta.length()
		var h := smoothstep(0.,.35,sin(PI*f))
		var peak := 1.-smoothstep(.0,.16,absf(f-.5))
		var tooth := 1.-smoothstep(.0,.088,absf(.203-absf(f-.5)))
		var glint := 1.-smoothstep(.0,.20,absf(f-apex))
		var a := heat*h*clampf(d/reach,0.,1.)
		var l := .27+.21*absf(f-.5)
		var m := .61-.202*peak-.14*tooth-.07*glint
		var crest := .701+.104*glint
		var wrinkle := .05*sin(f*56.)+.045*cos(f*21.)
		var b := pos.size()
		pos.append(center+delta*.11)
		pos.append(center+delta*l)
		pos.append(center+delta*m)
		pos.append(center+delta*(m+.049+.077*glint))
		pos.append(center+delta*maxf(crest+wrinkle, m+.063+.077*glint))
		pos.append(outline[i])
		colors.append(Color("#e07924",.0))
		colors.append(Color("#712422",.37*a))
		colors.append(Color("#4c1720",.68*a))
		colors.append(Color("#ff8732",(.35+.62*glint)*a))
		colors.append(Color("#fe4c14",.30*a))
		colors.append(Color("#d8351c",.05*a))
		if i>0 and d>5.0 and absf(d-prev)<10.:
			for j in 5:
				var q := b+j
				idx.append_array(PackedInt32Array([q-6,q-5,q,q,q-5,q+1]))
		prev = d
	if idx.size()>0:
		RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),idx,pos,colors)
	# These are polished grooves on the metal, not an additional hit radius.
	for j in 3:
		var f := clampf(apex+.082*(j-1),.0,1.)
		var i := mini(count-1,int(f*count))
		var D := outline[i].lerp(outline[i+1],f*count-i)-center
		if D.length()<reach*.4 or outline[i].distance_to(outline[i+1])>reach*.24:
			continue
		var n := D.normalized().orthogonal()
		var p := center+D*(.32+.082*j)
		var tip := center+D*(.79+.036*j)
		var elbow := p.lerp(tip,.65)
		var w := heat*(1.28 if not fire else 2.35)
		var pale := Color("#ffe297",heat*.82)
		var dark := Color("#bd5016",heat*.31)
		canvas.draw_polygon(PackedVector2Array([p,elbow+n*w,tip,elbow-n*w]),PackedColorArray([dark,pale,pale,dark]))


static func _uv(row: int, u: float, v: float) -> Vector2:
	return Vector2(lerpf(0.0015, 0.9985, u), (float(row) + lerpf(0.011, 0.989, v)) / SHEETS)


static func _panel(canvas: Node2D, row: int, points: PackedVector2Array, tint: Color, left := 0.0, right := 1.0) -> void:
	if tint.a < 0.01 or absf((points[1] - points[0]).cross(points[3] - points[0])) < 0.02:
		return
	canvas.draw_polygon(points, PackedColorArray([tint]), PackedVector2Array([
		_uv(row, left, 0), _uv(row, right, 0), _uv(row, right, 1), _uv(row, left, 1)]), Works)


static func strip(canvas: Node2D, row: int, a: Vector2, b: Vector2, width: float, tint: Color) -> void:
	if a.distance_squared_to(b) < 0.40:
		return
	var side := a.direction_to(b).orthogonal() * (0.5 * width)
	_panel(canvas, row, PackedVector2Array([a - side, b - side, b + side, a + side]), tint)


# A clipped sector used to switch from a solid polygon to the atlas and
# back for every ray. Adjacent sectors share an edge, not an area. Submit
# their fills first, then the painted rim, keeping the two end caps on top.
# Retain Godot triangulation for clipped quads so their UV diagonal is
# identical to draw_polygon even when the winding is reversed.
class SectorBatch:
	var points := PackedVector2Array()
	var tints := PackedColorArray()
	var faces := PackedInt32Array()
	var uv := PackedVector2Array()

	func triangle(a: Vector2, b: Vector2, c: Vector2, ca: Color, cb: Color, cc: Color) -> void:
		var at := points.size()
		points.append(a)
		points.append(b)
		points.append(c)
		tints.append(ca)
		tints.append(cb)
		tints.append(cc)
		faces.append(at)
		faces.append(at + 1)
		faces.append(at + 2)

	func quad(corners: PackedVector2Array, edge: Color, core: Color) -> void:
		var at := points.size()
		for index in Geometry2D.triangulate_polygon(corners):
			faces.append(at + index)
		points.append_array(corners)
		tints.append(edge)
		tints.append(core)
		tints.append(core)
		tints.append(edge)

	func print_to(canvas: Node2D, atlas := RID()) -> void:
		if not faces.is_empty():
			RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), faces, points,
				tints, uv, PackedInt32Array(), PackedFloat32Array(), atlas)


static func _rim(batch: SectorBatch, row: int, points: PackedVector2Array, tint: Color, left: float, right: float) -> void:
	if tint.a < 0.01 or absf((points[1] - points[0]).cross(points[3] - points[0])) < 0.02:
		return
	batch.quad(points, tint, tint)
	batch.uv.append(_uv(row, left, 0))
	batch.uv.append(_uv(row, right, 0))
	batch.uv.append(_uv(row, right, 1))
	batch.uv.append(_uv(row, left, 1))


static func band(canvas: Node2D, center: Vector2, outline: PackedVector2Array, inner: float,
		reach: float, id: StringName, time: float, active: bool, reduced: bool) -> void:
	var count := outline.size() - 1
	if count < 2 or reach <= inner:
		return
	var full := count >= 48
	var row := Row.GEL
	var hue := Color("#acdb49")
	var width := minf(27.0, reach * 0.42)
	match id:
		&"directional_guard", &"hit_counter":
			row = Row.CAST
			hue = Color("#f7742c")
			width = minf(40.0, reach * 0.44)
		&"field_sweep":
			row = Row.FORK
			hue = Color("#ff7030")
			width = minf(51.0, reach * 0.47)
		&"magnetic_pull", &"attack_echo", &"return_projectile":
			row = Row.FLUX
			hue = Color("#da97f2")
			width = minf(33.0, reach * 0.38)
	var gather := 0.70 if reduced else (1.0 if active else smoothstep(0.12, 0.99, time))
	var recoil := smoothstep(0.08, 1.0, time) if active else 0.0
	var front := 0.52 if reduced else (1.0 - time if row == Row.FORK else time)
	var density := (0.96 - 0.44 * recoil if active else 0.56 + gather * 0.31)
	if row == Row.FORK:
		_cast_iron(canvas,center,outline,reach,time,active,reduced)
		density *= 0.38 if active else 0.82
	var dye := Color(hue, 0.12 + gather * 0.11 - recoil * 0.09)
	var base := Color(hue.darkened(0.42), 0.064)
	if active and id == &"rookie_pulse":
		base = Color("#f9ab47", 0.71)
		dye = Color("#f5f589", 0.65)
		width = reach - inner
	var sheets := 1 if reach < 35.0 else (clampi(roundi(reach / 34.0), 2, 5) if full else 2)
	if row == Row.FORK:
		sheets = 1
	# Samples per sheet are integral. There is no interpolated UV jump between tiles.
	var per_sheet := maxi(1, floori(float(count) / sheets))
	var fill := SectorBatch.new()
	var rim := SectorBatch.new()
	var caps := SectorBatch.new()
	for i in count:
		var a := outline[i]
		var b := outline[i + 1]
		var ra := center.distance_to(a)
		var rb := center.distance_to(b)
		if minf(ra, rb) <= inner + 0.35:
			continue
		# A steep depth jump denotes a cover corner. Never bridge the two sides.
		if absf(ra - rb) > 7.0:
			a = center.move_toward(a, minf(ra, rb))
			b = center.move_toward(b, minf(ra, rb))
		if absf((a - center).cross(b - center)) < 0.12:
			continue
		var na := center.move_toward(a, inner)
		var nb := center.move_toward(b, inner)
		if inner < 0.1:
			fill.triangle(center, a, b, base, dye, dye)
		else:
			fill.quad(PackedVector2Array([na, a, b, nb]), base, dye)
		var s := float(i) / count
		var glint := 1.0 - smoothstep(0.01, 0.21, absf(s - front))
		var thick := width * (0.52 + 0.38 * gather + 0.22 * glint - 0.28 * recoil)
		var tint := Color(1.0, 0.90 + 0.13 * glint, 0.82 + 0.20 * glint, density)
		if row == Row.FLUX:
			tint = Color(1.0, 0.94, 1.0, density)
		var u := float(i % per_sheet) / per_sheet
		var v := float((i % per_sheet) + 1) / per_sheet
		# Keep the texture pinned to the actual outer edge. At cover it is cut, not folded.
		var wa := clampf(thick - maxf(0.0, reach - ra), 0.0, a.distance_to(na) * 0.97)
		var wb := clampf(thick - maxf(0.0, reach - rb), 0.0, b.distance_to(nb) * 0.97)
		if minf(wa, wb) > 0.6:
			_rim(rim, row, PackedVector2Array([a, b, b.move_toward(nb, wb), a.move_toward(na, wa)]), tint, u, v)
		if inner > 1.5 and id != &"rookie_pulse":
			var lip := minf((reach - inner) * 0.35, thick * 0.61)
			_rim(rim, row, PackedVector2Array([nb, na, na.move_toward(a, lip), nb.move_toward(b, lip)]), Color(tint, density * 0.88), u, v)
		if full and not active and inner < 0.1 and not reduced and row == Row.GEL:
			# Time-to-impact dial: the gathered meniscus travels beneath the fixed lip.
			var dial := lerpf(reach * 0.28, reach - 4.0, time)
			if minf(ra, rb) > dial + 1.0 and dial > 5.0:
				var ca := center.move_toward(a, dial)
				var cb := center.move_toward(b, dial)
				_rim(rim, Row.GEL, PackedVector2Array([ca, cb, cb.move_toward(center, 4.2), ca.move_toward(center, 4.2)]), Color(1, 1, 0.9, 0.78), u, v)
		if not full and (i == 0 or i == count - 1):
			var corner := a if i == 0 else b
			var side := b if i == 0 else a
			var k := corner.lerp(side, 0.64)
			caps.triangle(center, corner, k, Color(hue, 0.04), Color(hue.lightened(0.34), density), Color(hue, 0.12))
	fill.print_to(canvas)
	rim.print_to(canvas, Works.get_rid())
	caps.print_to(canvas)
	# Debris moves inside the already clipped footprint. Magnetic fragments travel
	# inward, the gel bulges up to the rim and the casting sheds two banks of slag.
	if reduced or reach < 36.0 or (id == &"rookie_pulse" and active):
		return
	var chunks := 8 if full else 5
	for j in chunks:
		var edge := outline[clampi(roundi((j + 0.5) * count / chunks), 0, count)]
		var span := center.distance_to(edge) - inner
		if span < 14.0:
			continue
		var cycle := fposmod(time * (1.44 if active else 1.0) + 0.37 * j, 1.0)
		var tip := center.move_toward(edge, inner + span * (0.48 + 0.49 * cycle))
		var opacity := sin(PI * cycle) * (0.87 if active else 0.61)
		if row == Row.FLUX:
			tip = center.move_toward(edge, inner + span * (0.94 - 0.75 * cycle))
			_filing(canvas, tip, cycle * 4.7 + j, 2.4 + (j % 3), opacity)
		elif row == Row.CAST:
			Stroke.draw_strip(canvas, Stroke.SHALE, tip.move_toward(center, minf(span * 0.44, 40.0)), tip, 11.0 + (j % 2) * 6.0, Color(1, 0.76, 0.61, opacity))
		elif row == Row.GEL:
			_bead(canvas, tip, (2.4 + (j % 3)) * (0.58 + cycle), opacity)


static func _bead(canvas: Node2D, point: Vector2, size: float, opacity: float) -> void:
	canvas.draw_circle(point + Vector2.DOWN * 1.2, size, Color("#394324", opacity))
	canvas.draw_circle(point, size, Color("#b4dd45", opacity))
	canvas.draw_circle(point - Vector2.ONE * size * 0.34, size * 0.46, Color("#ffffcb", opacity))


static func _filing(canvas: Node2D, point: Vector2, spin: float, size: float, opacity: float) -> void:
	var a := Vector2.from_angle(spin) * size
	var b := a.orthogonal() * 0.64
	canvas.draw_polygon(PackedVector2Array([point - a - b, point + a - b, point + a + b, point - a + b]),
		PackedColorArray([Color("#fff3dc", opacity), Color("#f3bbff", opacity), Color("#542858", opacity), Color("#632d6c", opacity)]))


# Pressure builds along the projected thrust. The broad rust reflection is
# pinned to the entire reach, while the white-hot part travels only once.
static func _pike(canvas: Node2D, a: Vector2, b: Vector2, radius: float, time: float, active: bool, reduced: bool) -> void:
	var axis := a.direction_to(b)
	var side := axis.orthogonal()
	var ready := 0.68 if reduced else smoothstep(0.04, 0.99, time)
	var front := 1.0 if active else lerpf(0.18, 0.92, ready)
	var energy := 1.0 - smoothstep(0.24, 1.0, time) * 0.67 if active else 0.53 + ready * 0.39
	var bright := Color("#ffbc59").lerp(Color("#ffefae"), ready)
	var dim := Color("#b44b28", 0.05)
	var fragments := 14
	var old := PackedVector2Array()
	var colors := PackedColorArray()
	for i in range(fragments + 1):
		var u := float(i) / fragments
		var crest := 1.0 - smoothstep(0.0, 0.35, absf(u - front))
		var hub := a.lerp(b, u)
		var shape := sin(u * PI)
		var bulge := shape * (0.25 + crest * 0.40)
		var width := radius * (0.88 + bulge * 0.16)
		var fold := side * width * (0.28 + bulge * 0.77)
		var c := Color(bright, energy * (0.21 + 0.73 * crest))
		var hot := Color("#ff8333", energy * (0.17 + 0.65 * crest))
		var current := PackedVector2Array([hub - side * width, hub - fold, hub, hub + fold * 0.78, hub + side * width])
		var fresh := PackedColorArray([dim, hot, c, hot, dim])
		if i > 0:
			for k in 4:
				canvas.draw_polygon(PackedVector2Array([old[k], current[k], current[k + 1], old[k + 1]]),
					PackedColorArray([colors[k], fresh[k], fresh[k + 1], colors[k + 1]]))
		old = current
		colors = fresh
	# Single ridge with a long leading glint. The wider amber trail catches
	# the warm floor through its transparent gaps, without a black silhouette.
	var contact := a.lerp(b, front)
	var tail := contact.move_toward(a, a.distance_to(b) * (0.95 if active else 0.67))
	Stroke.draw_strip(canvas, Stroke.EMBER, tail, contact, radius * (1.86 if active else 1.31), Color(1.26, 1.24, 1.11, energy * 0.87))
	var flange := b.move_toward(a, minf(14.0, a.distance_to(b) * 0.21))
	var tip_height := side * radius * 0.83
	var amber := Color("#ffb148", energy * 0.84)
	canvas.draw_polygon(PackedVector2Array([flange - tip_height, b - side * radius * 0.49, b + side * radius * 0.49, flange + tip_height]),
		PackedColorArray([dim, amber, Color("#fff7bb", energy), dim]))
	if reduced:
		return
	for j in 3:
		var t := fposmod(time + j * 0.39, 1.0)
		var ember := a.lerp(b, t) + side * radius * (0.76 if j % 2 else -0.74)
		var flake := Color("#ffe7a2", sin(PI * t) * energy)
		canvas.draw_line(ember - axis * minf(9.0, t * a.distance_to(b)), ember, flake, 1.46, true)


static func floor_end(a: Vector2, b: Vector2, rect: Rect2) -> Vector2:
	if rect.has_point(b):
		return b
	var direction := b - a
	var end := 1.0
	for i in 2:
		if absf(direction[i]) > 0.0001:
			var limit := rect.end[i] if direction[i] > 0.0 else rect.position[i]
			end = minf(end, (limit - a[i]) / direction[i])
	return a.lerp(b, clampf(end, 0.0, 1.0))


static func lane(canvas: Node2D, id: StringName, a: Vector2, b: Vector2, radius: float,
		time: float, active: bool, reduced: bool, floor_rect: Rect2) -> void:
	var span := a.distance_to(b)
	if span < 1.0 or radius <= 0.1:
		return
	var axis := a.direction_to(b)
	var wing := axis.orthogonal() * radius
	var rail := id in [&"rail_charge", &"conveyor"]
	if id == &"field_thrust" and floor_rect.has_point(a):
		var end := floor_end(a, b, floor_rect)
		if a.distance_to(end) > 4.0:
			_pike(canvas, a, end, radius, time, active, reduced)
		return
	var row := Row.TRACK if rail else Row.CURRENT
	var phase := 0.67 if reduced else time
	var heat := smoothstep(0.12, 0.94, phase)
	var fade := 1.0 - smoothstep(0.62, 1.0, time) * 0.62 if active else 1.0
	var tint := Color(1, 0.97, 0.94, (0.54 + 0.3 * heat if not active else 0.80 * fade))
	if id == &"conveyor":
		tint = Color(0.53, 1.22, 1.15, tint.a)
	var tiles := clampi(roundi(span / 119.0), 1, 4) if rail else 1
	for i in tiles:
		var start := a.lerp(b, float(i) / tiles)
		var finish := a.lerp(b, float(i + 1) / tiles)
		var quad := PackedVector2Array([start - wing, finish - wing, finish + wing, start + wing])
		var clipped := false
		for point in quad:
			if not floor_rect.has_point(point):
				clipped = true
				break
		if not clipped:
			_panel(canvas, row, quad, tint)
			continue
		var lower := floor_rect.end
		var upper := floor_rect.position
		var pieces := Geometry2D.intersect_polygons(quad, PackedVector2Array([upper, Vector2(lower.x, upper.y), lower, Vector2(upper.x, lower.y)]))
		for shape: PackedVector2Array in pieces:
			if shape.size() < 3:
				continue
			var coords := PackedVector2Array()
			for point in shape:
				coords.append(_uv(row, (point - start).dot(axis) * tiles / span, 0.5 + (point - start).dot(axis.orthogonal()) / (2.0 * radius)))
			canvas.draw_polygon(shape, PackedColorArray([tint]), coords, Works)
	var progress := phase
	if id == &"conveyor" and active and not reduced:
		progress = fposmod(time * 2.8, 1.0)
	var head := a.lerp(b, lerpf(0.10, 1.0, progress))
	var tail := head.move_toward(a, minf(span * 0.60, 84.0))
	var ink := Stroke.FROST if rail else Stroke.EMBER
	if not floor_rect.has_point(head) or not floor_rect.has_point(tail):
		return
	Stroke.draw_strip(canvas, ink, tail, head, radius * (1.66 if active else 1.13), Color(1, 1, 1, fade * (0.98 if active else 0.74)))
	if rail:
		for sign_value: float in [-1.0, 1.0]:
			var spark := wing * sign_value * 0.81
			if floor_rect.has_point(head + spark) and floor_rect.has_point(tail + spark):
				Stroke.draw_strip(canvas, Stroke.EMBER, tail + spark, head + spark, 8.1, Color(1, 1, 1, fade))


static func current(canvas: Node2D, a: Vector2, b: Vector2, phase: float, strength: float,
		active: bool, grounded: bool, handedness: float, diameter: float, reduced: bool) -> void:
	var span := a.distance_to(b)
	if span < 2.0:
		return
	var direction := a.direction_to(b)
	var perpendicular := direction.orthogonal()
	var color := Color("#ff8558" if grounded else "#ffbc49")
	var flux := maxf(0.51 if active else 0.28, strength)
	if grounded:
		canvas.draw_line(a, b, Color("#321c24", 0.87), 6.0, true)
		canvas.draw_line(a, b, Color("#986548", 0.96), 3.2, true)
	canvas.draw_line(a, b, Color(color, 0.32 * flux), diameter, true)
	var sections := clampi(ceili(span / 77.0), 1, 8)
	for j in sections:
		var start := a.lerp(b, float(j) / sections)
		var end := a.lerp(b, float(j + 1) / sections)
		strip(canvas, Row.CURRENT, start, end, diameter * (1.37 if active else 0.85),
			Color(1.0, 0.83 if grounded else 1.0, 0.87, 0.9 * flux))
	if reduced:
		return
	var count := clampi(roundi(span / 100.0), 1, 4)
	for i in count:
		var run := fposmod(phase + float(i) / count, 1.0)
		var tip := a.lerp(b, run)
		var tail := tip.move_toward(a, minf(span * 0.44, 61.0))
		var level := flux * smoothstep(0.0, 0.14, run) * (1.0 - smoothstep(0.91, 1.0, run))
		Stroke.draw_strip(canvas, Stroke.EMBER, tail, tip, diameter * 1.27, Color(1, 1, 1, level))
		var twist := perpendicular * sin(run * 13.0 + handedness) * diameter * 0.47
		canvas.draw_polyline(PackedVector2Array([tail, tail.lerp(tip, 0.54) + twist, tail.lerp(tip, 0.66) - twist * 0.49, tip]),
			Color("#fff8bc", level), 1.6 if active else 1.0, true)
		if active and run > 0.83:
			for sign_value: float in [-1.0, 1.0]:
				var spark := b - direction * 14.0 + perpendicular * sign_value * (6.0 + run * 7.0)
				Stroke.draw_strip(canvas, Stroke.EMBER, b, spark, 6.0, Color(1, 1, 1, level))


static func docket(canvas: Node2D, center: Vector2, half: Vector2, time: float, active: bool, reduced: bool) -> void:
	var right := Vector2.RIGHT * half.x
	var down := Vector2.DOWN * half.y
	var ink := 0.8 if reduced else smoothstep(0.0, 0.99, time)
	var alpha := 0.79 - ink * 0.39 if active else 0.34 + ink * 0.29
	_panel(canvas, Row.SLIP, PackedVector2Array([center - right - down, center + right - down, center + right + down, center - right + down]), Color(1, 0.87, 0.72, alpha))
	var seam := center + down * (ink * 1.52 - 0.76)
	Stroke.draw_strip(canvas, Stroke.EMBER, seam - right, seam + right, 16.0, Color(1, 0.87, 0.76, 0.89))
	if active:
		Stroke.draw_strip(canvas, Stroke.SHALE, center - down, center + down, half.x * 0.91, Color(1, 0.71, 0.51, alpha))
