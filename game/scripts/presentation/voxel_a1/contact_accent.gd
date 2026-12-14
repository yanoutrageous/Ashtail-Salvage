extends Node2D
## World-anchored impact beats: compression, forward break, delayed material gag.
## A hard target loses a tumbling nut; soft targets shed bouncing droplets.
const PAPER := Color("#ffebb2")
const AMBER := Color("#d68c39")
const LIME := Color("#a6ce5a")
var age := 0.0
var life := 0.0
var axis := Vector2.RIGHT
var pigment := AMBER
var mode := &""
var flip := 1.0
var heavy := false
# Decorative take attached to a confirmed strike, never a projectile or a reward.
# Plot the floor in room coordinates separately from the airborne silhouette.
var comic := false
var floor_drop := 0.0
var outward := Vector2.ZERO
var landing := Vector2.ZERO
var height := 0.0
var shadow: Sprite2D
var _verts := PackedVector2Array()
var _colors := PackedColorArray()
var _faces := PackedInt32Array()

func cue(kind: StringName, at: Vector2, direction: Vector2, tone: Color, size: float, depth: int, power: bool, play_take := false, foot := Vector2.ZERO, pad: Sprite2D = null) -> void:
	mode = kind
	age = 0.0
	heavy = power
	position = at
	z_as_relative = false
	z_index = depth
	axis = direction.normalized() if direction.length_squared() > 0.01 else Vector2.RIGHT
	flip = -1.0 if axis.x < 0.0 else 1.0
	pigment = tone
	life = 0.32 if kind == &"scuff" else (0.49 if kind in [&"gel",&"armor",&"rubber"] or heavy else 0.31)
	comic = play_take and kind in [&"rubber", &"armor", &"payroll"]
	clear_shadow()
	shadow = pad
	if comic:
		life = 0.76 if kind == &"payroll" else (0.64 if kind == &"rubber" else 0.57)
		floor_drop = clampf((foot.y-at.y)/maxf(size,1.0),0.0,1.4)
		# A sideways pop leaves the space between attacker and target clear.
		var across := axis.orthogonal()
		if across.y > 0.0:
			across = -across
		var away := (across * 0.80 - axis * 0.58) if kind == &"rubber" else (across * 0.87 + axis * 0.47)
		# Keep the landing beside the silhouette rather than behind its head.
		if absf(away.x)<.67:
			away.x = .78*flip*(-1.0 if kind==&"rubber" else 1.0)
		if kind==&"payroll":
			away = Vector2(flip*1.08,-0.32)
		if kind==&"armor":
			# Loose metal rolls to the lit front lip, not under the hovering body.
			away = Vector2(signf(away.x)*1.14,.48+.17*absf(away.y))
		else:
			away = Vector2(away.x,clampf(away.y,-.46,.55)).normalized()*.96
		# Leave the last few pixels empty at the wall so a chip cannot jump
		# through an unopened doorway. The starting foot can already be at the edge.
		var bounds := G41RuntimeLayout.ROOM_RECT.size * 0.5 - Vector2.ONE*size*0.30
		var dest := (foot + away * size).clamp(-bounds,bounds)
		if absf(dest.x-foot.x) < size*.58:
			dest.x = clampf(foot.x-away.x*size,-bounds.x,bounds.x)
		outward = (dest-foot)/maxf(size,1.0)
		flip = signf(outward.x) if absf(outward.x)>0.03 else flip
	scale = Vector2.ONE * size
	show()
	queue_redraw()

func clear_shadow() -> void:
	if shadow != null:
		shadow.hide()
		shadow = null

func tick(dt: float) -> void:
	age += dt
	if age >= life:
		clear_shadow()
		hide()
	elif dt > 0.0:
		if comic:
			_plot_take()
		queue_redraw()

func _plot_take() -> void:
	var soft := mode == &"rubber"
	var a := clampf((age-0.045)/(life-0.045),0.0,1.0)
	var coast := 1.0-pow(1.0-a,2.35)
	# A machine part hits the end of its tether, hangs there, pops loose.
	if not soft:
		coast = 0.66*smoothstep(0.0,0.21,a)-0.07*smoothstep(0.21,0.33,a)+0.41*smoothstep(0.33,0.82,a)
	var hop := clampf(a/0.63,0.0,1.0)
	var bounce := clampf((a-0.63)/0.245,0.0,1.0)
	landing = outward*coast + Vector2.DOWN*floor_drop
	height = floor_drop*(1.0-hop) + (0.78 if soft else 0.87)*4.0*hop*(1.0-hop) + 0.19*4.0*bounce*(1.0-bounce)
	if not soft:
		# The pin recoils on its spring; the frontward roll starts on release.
		landing.y -= outward.y*coast*(1.0-smoothstep(.366,.61,a))
		height += .18*smoothstep(.02,.18,a)*(1.0-smoothstep(.3,.60,a))
	if shadow:
		shadow.visible = a>0.05 and a<0.98
		shadow.position = position + landing*scale
		shadow.scale = scale * Vector2(0.53,0.22)*(1.0+0.36*height)/shadow.texture.get_width()
		shadow.self_modulate = Color(0.10,0.044,0.027,0.61*(1.0-smoothstep(0.83,0.99,a))*smoothstep(.05,.20,a)/(1.0+1.9*height))

# Populate one indexed draw per stamp. All faces below are convex.
func _face(points: PackedVector2Array, tint: Color) -> void:
	var base := _verts.size()
	_verts.append_array(points)
	for i in points.size():
		_colors.append(tint)
		if i>1:
			_faces.append(base)
			_faces.append(base+i-1)
			_faces.append(base+i)

func _ribbon(start: Vector2, end: Vector2, width: float, taper: float, shade: Color) -> void:
	var n := (end-start).normalized().orthogonal()
	_face(PackedVector2Array([start+n*width,end+n*taper,end-n*taper,start-n*width]),shade)

func _splat(base: Vector2, u: float, tint: Color) -> void:
	if u<=0.0 or u>=1.0:
		return
	for s in [-1.0,1.0]:
		var d := Vector2(s,-0.48).normalized()
		_shard(base+d*(0.20+0.12*u),d,.205*(1.-u),.066*(1.-u),tint)

func _taffy(u: float) -> void:
	var in_air := smoothstep(0.015, 0.135, u)
	if in_air < 0.001:
		return
	var slap := maxf(0.0,1.0-absf(u-0.63)*15.0)
	var flat := maxf(slap,smoothstep(0.83,0.97,u))
	var alpha := 1.0-smoothstep(0.87,1.0,u)
	var stretch := smoothstep(.04,.13,u)*(1.0-smoothstep(.14,.25,u))
	var w := .195*in_air*(1.0+.47*flat-.18*stretch)
	var h := .245*in_air*(1.0-.78*flat+.29*stretch)
	var top := landing-Vector2(0,height+h)
	var body := Color("#f2a12c",alpha)
	if u<0.225:
		# Narrowing neck stretches before breaking back into the main drop.
		var depart := smoothstep(0.126,.225,u)
		var n := top*depart
		_ribbon(n,top,.098*(1.0-depart),.038,body)
		_ribbon(n,top,.040*(1.0-depart),.015,Color(PAPER,alpha))
	# A miniature of the victim's face pops out of the toffee. Eye sockets
	# collapse on the second squash. No border, lettering or UI symbol.
	var drift := (.24*sin(10.0*u) - .1)*flip
	var ll := top+Vector2(-w*.65,h)
	var lr := top+Vector2(w*.64,h)
	var l := top+Vector2(-w,h*.32)
	var r := top+Vector2(w,h*.32)
	var e := top+Vector2(-w*.86,-h*.36)
	var f := top+Vector2(w*.84,-h*.38)
	var a := top+Vector2(w*(drift-.48),-h*.81)
	var b := top+Vector2(w*(drift+.34),-h*.81)
	var tip := top+Vector2(w*(drift-.33*flip),-h*(1.12+.34*stretch))
	var split := top+Vector2(w*.55,h*.20)
	_face(PackedVector2Array([ll,lr,r,f,b,a,e,l]),Color("#a14d21",alpha))
	_face(PackedVector2Array([l,split,f,b,a,e]),body)
	_face(PackedVector2Array([split,r,f]),Color("#c57826",alpha))
	_face(PackedVector2Array([e,f,b,a]),Color("#ffcd57",alpha))
	_face(PackedVector2Array([a,b,tip]),Color("#ffc959",alpha))
	_face(PackedVector2Array([l,ll,lr,r]),Color("#d17929",alpha))
	_face(PackedVector2Array([l,ll.lerp(l,.36),lr.lerp(top,.19),split,top-Vector2(0,h*.033)]),Color("#ffe19a",alpha))
	_ribbon(e.lerp(a,.29),a.lerp(b,.43),h*.115,h*.105,Color("#fff8d1",alpha))
	if u>.08 and flat<.95:
		var squeeze := maxf(flat,maxf(0.0,1.0-absf(u-0.30)*22.0))
		var look := .17*flip*cos(u*PI*1.69)
		for s in [-1.0,1.0]:
			var eye := top+Vector2(w*(s*.416+look),-h*.095)
			var length := h*lerpf(.21,.055,squeeze)
			_ribbon(eye-Vector2(0,length),eye+Vector2(0,length),w*.149,w*.149,Color("#502d25",alpha))
		var mouth := top+Vector2(w*look,.33*h)
		_ribbon(mouth-Vector2(w*.139,0),mouth+Vector2(w*.139,0),h*.057,h*.057,Color("#713f24",alpha))
	_splat(landing,(u-.615)*7.1,Color("#ffda6b",alpha))

# Company payroll spits out a tiny punched time card on the first solid
# hit. It gets stamped red, folds midair and shreds. No standing pickup icon.
func _overtime_slip(u: float) -> void:
	if u<.01:
		return
	var pop := smoothstep(0.0,.137,u)
	var cancel := smoothstep(.20,.252,u)
	var punch := 1.0-smoothstep(.0,.11,absf(u-.25))
	var break_up := smoothstep(.57,.94,u)
	var fade := 1.-smoothstep(.66,.99,u)
	var turn := flip*(-.38+(1.-pop)*1.45-.53*cancel+.14*sin(u*7.)+2.65*break_up)
	var w := Vector2.from_angle(turn)*pop*(.168+.047*punch)
	var h := w.orthogonal()*(-1.45+.44*punch)
	var pos := landing-Vector2(0.0,height*.76+.28)
	var lift := .026*smoothstep(.12,.32,u)
	var layer := Vector2(.020,.026)
	for j in 3:
		var f := float(j)-1.
		var frag := pos + h*f*(.66+break_up*.76) + w*(break_up*(.88 if j==1 else -.50))
		var e := w.rotated(f*.94*break_up)*(1.-break_up*.58)
		var v := h.rotated(f*.94*break_up)*.348*(1.-break_up*.86)
		_face(PackedVector2Array([frag-e-v+layer,frag+e-v+layer,frag+e+v+layer,frag-e+v+layer]),Color("#482a24",.86*fade))
		_face(PackedVector2Array([frag-e-v,frag+e-v,frag+e+v,frag-e+v]),Color("#f4d292" if j!=2 else "#c7925c",fade))
		if j==0:
			_ribbon(frag-e*.78,frag+e*.34,.021*pop,.021*pop,Color("#804335",fade))
			_ribbon(frag+e*.54,frag+e*.79,.022*pop,.022*pop,Color("#4b3428",fade))
		elif j==1:
			_ribbon(frag-e*.66-v*.4,frag+e*.64-v*.4,.012*pop,.012*pop,Color("#985437",fade))
			if cancel>.01:
				var spot := frag+e*.16+v*.7
				var stamp := e.rotated(-0.59)*cancel*.60
				var bar := stamp.orthogonal()*.48
				_face(PackedVector2Array([spot-stamp-bar,spot+stamp-bar,spot+stamp+bar,spot-stamp+bar]),Color("#b33620",fade))
				_ribbon(spot-stamp*.62,spot+stamp*.62,.015*pop,.015*pop,Color("#ffddb0",fade))
		else:
			_ribbon(frag-e*.78+v*.18,frag+e*.82+v*.18,lift,lift,Color("#724234",.85*fade))
	if punch>.035:
		for i in 3:
			var dir := Vector2.from_angle(-1.5+flip*.84*float(i))
			_shard(pos+dir*.25,dir,.19*punch,.040*punch,Color("#ffe39a"))


func _spring_nut(u: float) -> void:
	if u<.01:
		return
	var alpha := 1.0-smoothstep(.80,1.0,u)
	var pop := smoothstep(.015,.125,u)
	var squash := maxf(0.0,1.0-absf(u-.63)*14.0)
	var r := (0.19+0.04*maxf(0.0,1.-absf(u-.255)*9.0))*pop*(1.0-.67*smoothstep(.88,1.0,u))
	var center := landing-Vector2(0,height+r*.75)
	if u<.435:
		var axis_pin := center.normalized().orthogonal()
		var snap := 1.0-smoothstep(.305,.435,u)
		var end := center*snap
		var prev := Vector2.ZERO
		for j in range(1,7):
			var d := end*float(j)/6.
			if j<6:
				d += axis_pin*(.085 if j%2 else -.078)*snap*pop
			_ribbon(prev,d,.038,.038,Color("#554642",.96))
			_ribbon(prev,d,.017,.017,Color("#f1c680",.98))
			prev = d
	var tilt := flip*(u*2.33+smoothstep(.3,.79,u)*5.84)
	var thin := .81+.15*cos(u*16.0)+.23*squash
	_chip(center,r,tilt,Color(AMBER,alpha),true,thin)
	var shine := clampf(1.0-absf(u-.305)*15.,0.,1.)
	if shine>.01:
		var at := center+Vector2(-.12,-.125)
		_shard(at-Vector2(0,.135*shine),Vector2.DOWN,.29*shine,.06*shine,Color("#fff2c0"))
		_shard(at-Vector2(.08*shine,0),Vector2.RIGHT,.18*shine,.04*shine,Color("#fff2c0"))
	_splat(landing,(u-.61)*6.95,Color("#ffc884",alpha))


func _shard(p: Vector2, d: Vector2, length: float, width: float, col: Color) -> void:
	if length < 0.004 or width < 0.002:
		return
	var n := d.orthogonal()*width
	var a := p+d*length
	var b := p+d*length*0.37
	_face(PackedVector2Array([p,b+n,a,b-n*0.77]),col.darkened(0.22))
	_face(PackedVector2Array([p,b+n,a]),col.lerp(Color(PAPER,col.a),0.56))

func _chip(at: Vector2, r: float, turn: float, tone: Color, nut := false, aspect := 1.0) -> void:
	if r < 0.006:
		return
	var vertices := PackedVector2Array()
	var tilt := Vector2(aspect,0.84)
	for j in 6:
		vertices.append(at+Vector2.from_angle(turn+j*PI/3.0)*r*tilt)
	var bottom := vertices.duplicate()
	for i in 6:
		bottom[i].y += r*0.38
	_face(bottom,tone.darkened(0.53))
	_face(vertices,tone)
	_face(PackedVector2Array([vertices[3],vertices[4],vertices[5],at]),tone.lerp(Color(PAPER,tone.a),0.64))
	if nut:
		var hole := PackedVector2Array()
		for v in vertices:
			hole.append(at+(v-at)*0.51)
		for j in 6:
			var k := (j+1)%6
			var sheen := clampf(.5-.5*sin(turn+(float(j)+.5)*PI/3.),.0,1.)
			var metal := Color("#8e5233",tone.a).lerp(Color("#ffd680",tone.a),sheen)
			if vertices[j].y+vertices[k].y>at.y*2.0:
				_face(PackedVector2Array([bottom[j],vertices[j],vertices[k],bottom[k]]),metal.darkened(.47))
			_face(PackedVector2Array([vertices[j],vertices[k],hole[k],hole[j]]),metal)
		_face(hole,Color("#4f3626",tone.a))
		_face(PackedVector2Array([hole[0],hole[1],hole[2],at]),Color("#754627",tone.a))

func _draw() -> void:
	_verts.clear()
	_colors.clear()
	_faces.clear()
	_draw_contact()
	if not _faces.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),_faces,_verts,_colors)

func _draw_contact() -> void:
	var u := clampf(age/life,0.0,1.0)
	var ease := 1.0-pow(1.0-u,3.0)
	var alpha := 1.0-smoothstep(0.56,1.0,u)
	var side := axis.orthogonal()
	if mode == &"scuff":
		for j in 3:
			var s := -1.0 if j == 1 else 1.0
			var p := -axis*(0.06+(0.45+j*0.21)*ease)+side*s*(0.11+0.15*ease)
			var r := (0.067+0.032*(2-j))*(0.51+ease)*(1.0-u*u)
			_chip(p,r,j+u,Color("#98725a",alpha*0.52),false,1.37)
			_shard(p,-axis,(0.18+0.27*ease)*alpha,0.031,Color(pigment,alpha*0.65))
		return
	var pop := (0.84+0.16*smoothstep(0.0,0.038,age))*(1.0-smoothstep(0.06,0.171,age))
	var after := smoothstep(0.015,0.105,age)
	var ember := pigment.lerp(Color("#b96234"),0.18)
	if pop>0.01:
		# Squash across the contact normal before snapping into the blow.
		var forward := axis*pop*(0.14+0.42*after)
		var span := side*pop*(0.33-0.21*after)
		var core := axis*(0.15*after)
		var heel := core-forward*0.63
		var tip := core+forward
		_face(PackedVector2Array([heel,core+span,tip,core-span]),Color(ember,0.87))
		_face(PackedVector2Array([heel,core+span*0.53,tip,core-span*0.46]),Color(PAPER,0.96))
		# A punch-press dent reads at gameplay scale in the first frame.
		_shard(heel,-axis,0.36*pop,0.074*pop,ember)
		var split := axis.rotated(-1.13*flip)
		var gust := 1.0-smoothstep(.018,.117,age)
		_shard(heel,split,.49*gust,.067*gust,Color(PAPER,.94))
		_shard(heel,-split,.31*gust,.048*gust,Color(PAPER,.93))
	var dash := 1.0-smoothstep(0.076,0.257,age)
	if dash>0.012:
		for j in 5:
			var d := axis.rotated(-1.73+0.87*j+0.14*sin(j*4.3))
			var root := d*(0.06+ease*(0.51+0.113*cos(j*2.2)))
			var length := dash*(0.28+0.14*sin(j*1.8))
			_shard(root,d,length,0.064*dash,Color(pigment,dash))
	# The follow-through starts one beat late so the victim silhouette stays legible.
	if comic:
		var beat := clampf((age-.045)/(life-.045),0.,1.)
		if mode==&"payroll":
			_overtime_slip(beat)
		elif mode==&"rubber":
			_taffy(beat)
		else:
			_spring_nut(beat)
		return
	var t := clampf((age-0.042)/(life-0.042),0.0,1.0)
	if t <= 0.0 or alpha < 0.01:
		return
	var rise := 1.0-pow(1.0-t,2.0)
	var hop := sin(minf(t/0.78,1.0)*PI)+0.18*sin(maxf(0.0,(t-0.78)/0.22)*PI)
	if mode == &"rubber":
		# A pair of late, asymmetric toffee flecks. Each kicks away from the face
		# before its smaller second bounce. The victim's eyes stay readable.
		for j in 2:
			var k := clampf((t-0.12*j)*1.18,0.0,1.0)
			if k < 0.001 or k >= 1.0:
				continue
			var lift := sin(PI*minf(k/0.72,1.0))+0.28*sin(PI*maxf(k-0.72,0.0)/0.28)
			var p := -axis*(0.13+0.74*k) + side*(0.18+0.35*k)*(1.0 if j==0 else -1.0)
			var b := 0.14*alpha*(1.0-0.22*j)*smoothstep(0.0,0.12,k)
			var loc := p+Vector2.UP*lift*(0.95-0.31*j)
			_chip(loc,b,k*4.5,Color("#f7b642",alpha),false,1.48-0.73*lift)
			_chip(loc-Vector2(b*0.23,b*0.40),b*0.48,k*4.5,Color(PAPER,alpha))
	elif mode == &"gel":
		for j in 4:
			var q := axis.rotated(-1.7+1.18*j)
			var pos := q*(0.21+rise*0.65)+Vector2.UP*hop*(0.46+0.092*j)
			var r := (0.091+0.033*sin(2.3*j))*alpha
			_chip(pos,r,t+j,Color(LIME,alpha),false,1.0+0.43*(1.0-hop))
	elif mode == &"armor":
		var offset := Vector2(flip*(0.19+0.95*rise),0.12*t-0.84*hop)
		_chip(offset,0.147*alpha,flip*t*6.71,Color(AMBER,alpha),true,0.77+0.23*cos(t*11.0))
		_chip(Vector2(-flip*0.72*rise,-0.57*hop),0.085*alpha,t*6.14,Color("#8a897c",alpha))
	elif heavy:
		# Two loose warm flecks. Stagger their apex instead of an outlined star icon.
		for j in 2:
			var offset := Vector2(flip*(1.0 if j==0 else -0.84)*(0.19+0.83*rise),0.13*t-hop*(0.74-0.25*j))
			_chip(offset,0.092*alpha,flip*t*6.14,Color(ember,alpha),false,1.37)
