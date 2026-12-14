extends Node2D
## Pressure wakes cut from steel foil, in the same perspective as the room.
## One pooled canvas draw covers a whole shot, even the split fan.
var _a := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()
var rays := PackedVector2Array()
var forward := Vector2.RIGHT
var wide := false
var heavy := false
var still := false
var size_px := 1.0
var age := 0.0
var life := 0.25
var body := Color.WHITE
var hot := Color.WHITE
var shadow := Color.WHITE
var limit := 0.0

func cue(at: Vector2, axis: Vector2, vectors: PackedVector2Array, size: float, layer: int, scatter: bool, charged: bool) -> void:
	if axis.length_squared() < .001:
		hide()
		return
	age = 0.0
	wide = scatter
	heavy = charged
	still = bool(ProjectSettings.get_setting("accessibility/reduce_motion",false))
	life = .116 if still else (.285 if heavy else .19)
	size_px = size
	position = at
	forward = axis
	rays = vectors
	z_as_relative = false
	z_index = layer
	shadow = Color("#722c20") if wide else Color("#244045")
	body = Color("#f18b39") if wide else Color("#62baac")
	hot = Color("#ffe39e") if wide else Color("#daffec")
	limit = size_px*(1.17 if wide else .99)
	if heavy:
		limit *= 1.27
	for ray in rays:
		if ray.normalized().dot(forward)>.93:
			limit = minf(limit,ray.dot(forward))
	if limit < 1.25:
		hide()
		return
	show()
	queue_redraw()

func step(dt: float) -> void:
	age += dt
	if age>=life:
		hide()
	else:
		queue_redraw()

func _tri(a: Vector2, b: Vector2, c: Vector2, c0: Color, c1: Color, c2: Color) -> void:
	var j := _a.size()
	_a.append(a)
	_a.append(b)
	_a.append(c)
	_c.append(c0)
	_c.append(c1)
	_c.append(c2)
	_i.append(j)
	_i.append(j+1)
	_i.append(j+2)

func _draw() -> void:
	_a.clear()
	_c.clear()
	_i.clear()
	var u := clampf(age/life,0.,1.)
	var peel := 1.-pow(1.-u,3.)
	var light := 1.-smoothstep(.06,.76,u)
	var fold := 1.-smoothstep(.34,1.,u)
	var side := forward.orthogonal()
	# Two pressed brass jaws part to either side. Their tips stay behind
	# the leading edge, so the flash never claims distance past cover.
	var gape := minf(limit*.47,size_px*(.216 if wide else .115))*(1.24 if heavy else 1.)
	for sign_dir in [-1.,1.]:
		var n := side*float(sign_dir)
		var root := forward*limit*(.02+.16*peel)
		var heel := forward*limit*(.115+.26*peel) + n*gape*(.49+peel)
		var tooth := forward*limit*(.34+.48*peel) + n*gape*(1.1+.28*peel)
		var lip := forward*limit*(.76+.08*peel) + n*gape*.34
		var seam := heel.lerp(lip,.38)+n*gape*.28
		_tri(root,heel,tooth,Color(shadow,.67*light),Color(body,.94*light),Color(hot,.21*light))
		_tri(root,seam,lip,Color(hot,.97*light),Color(body,.92*light),Color(body,0.03*light))
		_tri(root,lip,forward*limit,Color(hot,light),Color(hot,.74*light),Color(hot,.04*light))
		if wide:
			_tri(heel,heel+forward*gape*.74+n*gape*.50,heel+forward*gape,Color(body,.17*fold),Color(hot,.9*fold),Color(body,.6*fold))
		if still:
			continue
		# The dark roll of smoke folds back into itself like air from
		# an old mine compressor. It is anchored to this shot, never the HUD.
		var prev := root
		var lower := root
		var wing := peel*peel*(1.22 if wide else 1.)
		for k in range(1,8):
			var f := float(k)/7.
			var span := (.08+.58*f-.20*f*f)*limit
			var drift := forward*span*(.7+.75*peel)
			var angle := f*PI*(.78+.92*peel)
			var offset := n*gape*(.26+f*.5+wing*(.6-.50*cos(angle))) + forward*gape*wing*.81*sin(angle)
			var point := drift+offset
			var edge := point-n*gape*(.18+.12*peel)*sin(PI*f)
			var pigment := body.lerp(Color("#ac8971") if wide else Color("#85988d"),.78*peel)
			var alpha := (.73 if heavy else .48)*fold
			var lit := Color(pigment,alpha)
			var ash := Color(shadow,.18*fold)
			_tri(prev,point,lower,lit,lit,ash)
			_tri(point,edge,lower,lit,ash,ash)
			prev=point
			lower=edge
	# A travelling change in width down each real ray. On a piercing
	# shot the opposed vanes briefly form the lozenge on Graytail's buckle.
	if not still and fold>.015:
		for k in rays.size():
			var ray := rays[k]
			var length := ray.length()
			if length < 5.0 or ray.dot(forward)<0.0:
				continue
			var s := ray/length
			var finish := minf(1.0,.20+.82*(1.-pow(1.-u,4.0)))
			var dist := minf(length*.23,size_px*(.57 if heavy else .37))
			var apex := ray*finish
			var flare := apex - s*dist*.48
			var tail := apex - s*minf(length*finish,dist*(1.47-.43*peel))
			var far := apex-s*dist*.86
			var width := minf(dist*.24,size_px*(.093 if heavy else .057))*(1.-.42*peel)
			if wide:
				width*=.73
			for mirror in [-1.,1.]:
				var side_tip := flare+s.orthogonal()*width*float(mirror)
				_tri(tail,side_tip,apex,Color(shadow,0.0),Color(body,fold*.9),Color(hot,.97*fold))
				_tri(far,side_tip.lerp(flare,.62),apex,Color(body,.24*fold),Color(hot,.94*fold),Color(hot,.92*fold))
				if heavy and length>size_px*.65:
					var back := side_tip+float(mirror)*s.orthogonal()*width*.9-s*dist*.28
					_tri(back,side_tip,apex,Color(shadow,.19*fold),Color(hot,.84*fold),Color(body,.28*fold))
	if not _i.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),_i,_a,_c)
