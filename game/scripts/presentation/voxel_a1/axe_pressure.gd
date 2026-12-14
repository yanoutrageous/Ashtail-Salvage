extends Node2D
## Secondary wind front. The rim is sampled from the arena-clipped attack cone.
## Draw behind upright objects. The physical blade ribbon remains above this wash.
const COUNT := 30
const BRUSH := preload("res://assets/voxel_a1/weapon_ink/axe_drybrush.png")
const STEEL := Color("#84baab")
var _hot_front := 0.0
var _socket_mark := 0.0
var _socket_radius := 0.0
var _socket_last := -1.0
var _socket_delta := Vector2.ZERO
var _carry := PackedVector2Array()
var _carry_colors := PackedColorArray()
var _carry_uv := PackedVector2Array()
var _carry_faces := PackedInt32Array()
var _contact_mark := 0.5
var _etch := PackedVector2Array()
var _etch_uv := PackedVector2Array()
var _etch_colors := PackedColorArray()
var _etch_faces := PackedInt32Array()
const TONES := [Color("#eb732e"),Color("#e99539"),Color("#cf502c")]
const ROOTS := [Color("#632f27"),Color("#744026"),Color("#602a26")]
var rim := PackedVector2Array()
var hub := Vector2.ZERO
var elapsed := 1.0
var connected := false
var palette := 0
var root_radius := 0.35
var floor_shift := Vector2.ZERO
var floor_spill: Sprite2D
const LAYERS := 8
const RIDGE_VERTS := (COUNT+1)*LAYERS
const GLINT := Color("#ffda7b")
const WHITE_HOT := Color("#fff0b4")
var _points := PackedVector2Array()
var _shades := PackedColorArray()
var _indices := PackedInt32Array()
var _profiles := PackedFloat32Array()
var _flecks := PackedFloat32Array()

func _init() -> void:
	# All wind fronts have identical topology. Reuse the folded strip and
	# three small, asymmetric shavings in one canvas draw per active frame.
	# A tattered fold reaches from the actual iron to the pressure lip.
	# Keep it registered to the blade even on a frame before the save settles.
	_carry.resize(5*13)
	_carry_colors.resize(5*13)
	for row in 13:
		for k in 5:
			_carry_uv.append(Vector2(row/12.,k*.25))
			if k>0 and row>0:
				var a := row*5+k
				_carry_faces.append_array(PackedInt32Array([a-6,a-5,a-1,a-1,a-5,a]))
	_points.resize(RIDGE_VERTS+9)
	_shades.resize(_points.size())
	_etch.resize(2*(COUNT+1))
	_etch_colors.resize(_etch.size())
	for i in COUNT+1:
		_etch_uv.append(Vector2(float(i)/COUNT,0.0))
		_etch_uv.append(Vector2(float(i)/COUNT,1.0))
		if i>0:
			var w := i*2
			_etch_faces.append_array(PackedInt32Array([w-2,w-1,w,w,w-1,w+1]))
		_profiles.append(pow(maxf(0.0,sin(PI*float(i)/COUNT)),0.73))
		for style in 3:
			_flecks.append(sin(i*1.88+style)*0.072+cos(i*2.84)*0.055)
		if i==0:
			continue
		for k in range(1,LAYERS):
			var q := i*LAYERS+k
			_indices.append_array(PackedInt32Array([q-9,q-8,q-1,q-1,q-8,q]))
	for i in 9:
		_indices.append(RIDGE_VERTS+i)

func launch(center: Vector2, edge: PackedVector2Array, style: int, grip_radius: float, initial_age: float) -> void:
	hub = center
	rim = edge
	root_radius = clampf(grip_radius,0.29,0.58)
	elapsed = initial_age
	_hot_front = 0.0
	_socket_mark = 0.0
	_socket_last = -1.0
	_socket_radius = 0.0
	_socket_delta = Vector2.ZERO
	_contact_mark = 0.5
	connected = false
	palette = clampi(style, 0, 2)
	show()
	_move_spill()
	queue_redraw()

# The simulation reports contact once. Follow the actual target bearing
# on that frame even if this is the first displayed frame after a hitch.
func strike(contact: Vector2 = Vector2.INF) -> void:
	if not visible or rim.size() < COUNT+1:
		return
	if contact.is_finite():
		var direction := hub.direction_to(contact)
		var closest := -2.0
		var position_i := 0
		for i in rim.size():
			var match_dir := direction.dot(hub.direction_to(rim[i]))
			if match_dir > closest:
				closest = match_dir
				position_i = i
		_contact_mark = float(position_i)/COUNT
	_hot_front = maxf(_hot_front, minf(1.0,_contact_mark+0.125))
	connected = true
	elapsed = maxf(elapsed,0.075)
	_move_spill()
	queue_redraw()

func put_edge(at: Vector2) -> void:
	if not visible or rim.size() < COUNT+1:
		return
	var dir := hub.direction_to(at)
	var nearest := -1.0
	var bearing := 0.0
	for i in rim.size():
		var value := dir.dot(hub.direction_to(rim[i]))
		if value > nearest:
			nearest = value
			bearing = float(i)/COUNT
	if nearest < .86 or bearing < _socket_mark - .075:
		return
	_socket_mark = maxf(bearing,_socket_mark)
	_socket_last = elapsed
	_socket_delta = at-hub
	_socket_radius = clampf(_socket_delta.length()/maxf(1., _sample(_socket_mark).length()),.13,.97)


func _front() -> float:
	var travel := .07+.93*smoothstep(-.012,.148,elapsed)
	if _socket_last >= 0. and not connected:
		var release := smoothstep(.016,.079,elapsed-_socket_last)
		travel = minf(travel,lerpf(_socket_mark+.11,1.,release))
	return maxf(_hot_front, travel)


func _carry_fold(front: float, fade: float, tone: Color, glint: Color) -> void:
	if _socket_last < 0. or _socket_radius > .80 or fade < .012:
		return
	var elapsed_since := maxf(0.,elapsed-_socket_last)
	var force := fade * smoothstep(.002,.05,elapsed) * (1.-smoothstep(.01,.085,elapsed_since))
	if force < .004:
		return
	var trail := minf(_socket_mark,.265)
	for i in 13:
		var s := float(i)/12.
		# Curl the trailing brush towards the rim, then break it up. The tip
		# nearest the target stays on the inside of the same obstructed cone.
		var f := clampf(_socket_mark-trail*(1.-s)+.054*pow(s,3.),.0,front)
		var v := _sample(f)
		var taper := sin(PI*s)
		var radius := _socket_radius+.09*(1.-s)
		var base := v * radius
		base = base.lerp(_socket_delta,.83*s*s)
		var rim_t := clampf(f+.078*taper+.018,.0,front)
		var dest := _sample(rim_t)*(.78+.094*sin(i*3.8)+.073*s)
		var row := i*5
		var glow := force*taper
		var lead := force*smoothstep(.55,1.,s)
		_carry[row]=hub+base*.86
		_carry[row+1]=hub+base.lerp(dest,.11)
		_carry[row+2]=hub+base.lerp(dest,.37+.08*sin(i*1.72))
		_carry[row+3]=hub+base.lerp(dest,.72+.09*cos(i*2.85))
		_carry[row+4]=hub+dest
		_carry_colors[row]=Color(tone,.02*glow)
		_carry_colors[row+1]=Color(glint,.56*glow+.25*lead)
		_carry_colors[row+2]=Color(tone.lerp(glint,s),.81*glow+.24*lead)
		_carry_colors[row+3]=Color(tone,.45*glow+.34*lead)
		_carry_colors[row+4]=Color(glint,.08*glow)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),_carry_faces,_carry,_carry_colors)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),_carry_faces,_carry,_carry_colors,_carry_uv,PackedInt32Array(),PackedFloat32Array(),BRUSH.get_rid())

func advance(dt: float) -> void:
	if not visible:
		return
	elapsed += dt
	if elapsed >= 0.244:
		hide()
	else:
		_move_spill()
		queue_redraw()

func _sample(fraction: float) -> Vector2:
	var at := clampf(fraction,0.0,1.0)*COUNT
	var j := mini(int(at),COUNT-1)
	return rim[j].lerp(rim[j+1],at-j)-hub

func _move_spill() -> void:
	if not floor_spill or rim.size() < COUNT+1:
		return
	var travel := _front()
	var d := _sample(travel*0.83)
	var energy := smoothstep(0.0,0.065,elapsed)*(1.0-smoothstep(0.122,0.239,elapsed))
	floor_spill.position = hub + d*0.80 + floor_shift
	floor_spill.self_modulate = Color(TONES[palette],energy*(0.29 if connected else 0.19))
	floor_spill.scale = Vector2(1.14,0.85)*d.length()/floor_spill.texture.get_width()

func _draw() -> void:
	if rim.size() < COUNT+1:
		return
	var head := _front()
	var tail := smoothstep(0.088,0.244,elapsed)
	var fade := 1.0-smoothstep(0.116,0.244,elapsed)
	var paint: Color = TONES[palette]
	var umber: Color = ROOTS[palette]
	_carry_fold(head,fade,paint,GLINT)
	# The warm paint catches in the middle of the fold, then rolls towards
	# the tip. Wind still follows the clipped rim while the reflected flash fades.
	var crest := smoothstep(0.036,.138,elapsed)
	var pulse := (1.0-smoothstep(.115,.212,elapsed)) if connected else 0.0
	for i in COUNT+1:
		var f := float(i)/COUNT
		var bearing := lerpf(tail,head,f)
		var d := _sample(bearing)
		var heat := pulse*(1.0-smoothstep(0.015,0.255,absf(bearing-_contact_mark)))
		var fleck := _flecks[3*i+palette]
		var alpha := (1.0 if connected else 0.82)*fade*smoothstep(0.0,0.36,f)
		var fold := pulse*maxf(0.0,1.0-absf(f-(.39+.48*crest))*6.3)
		var width := (1.0-root_radius)*_profiles[i]*(0.48+0.334*fade+fleck+.09*fold+.158*heat)
		var lip := 0.993 - 0.195*(1.0-f)*(1.0-f) - 0.033*(1.0-fade)
		var split := (0.12 if (i+palette)%11 in [2,3,4] else 0.77)
		var tear := minf(0.91,0.62+0.17*sin(0.82*i+palette)+0.19*fold+fleck)
		var face := smoothstep(0.20,0.79,f)*fade
		var fire := paint.lerp(GLINT,minf(1.0,face+heat*0.37))
		var ridge := fire.lerp(WHITE_HOT,minf(1.0,face+.23*fold+heat))
		var base := i*LAYERS
		var tip := hub+d*lip
		var spread := d*width
		_points[base] = tip
		_points[base+1] = tip-spread*(.050+.024*heat)
		_points[base+2] = tip-spread*(.134+.048*fold+.069*heat)
		_points[base+3] = tip-spread*(.24+fleck*.30+.06*fold)
		_points[base+4] = tip-spread*maxf(.34,tear-.23)
		_points[base+5] = tip-spread*maxf(.38,tear-.132)
		_points[base+6] = tip-spread*tear
		_points[base+7] = tip-spread
		_shades[base] = Color(umber,.60*alpha)
		_shades[base+1] = Color(ridge,.99*alpha)
		_shades[base+2] = Color(fire,.93*alpha)
		_shades[base+3] = Color(paint,(.74+.2*heat)*alpha)
		_shades[base+4] = Color(umber,.46*alpha)
		_shades[base+5] = Color(umber,.02*alpha)
		_shades[base+6] = Color(umber.lerp(paint,.53),alpha*split*(.76+fleck))
		_shades[base+7] = Color(umber,.0)
		# A ragged bristle impression across the hot fold. Wrapping UVs to
		# the real fan keeps the copper splinters connected under tight turns.
		_etch[2*i] = tip-spread*(.086+heat*.017)
		_etch[2*i+1] = tip-spread*(.56+fleck-.13*fold)
		_etch_colors[2*i] = Color(WHITE_HOT,alpha*(.64+heat*.35))
		_etch_colors[2*i+1] = Color(paint.lerp(WHITE_HOT,heat),alpha*.54)
	for k in 3:
		var at := lerpf(tail,head,0.50+k*0.164)
		var r := 0.73+0.074*k
		var a := hub+_sample(at-(head-tail)*(0.14+0.032*k))*(r-0.035)
		var b := hub+_sample(at)*r
		var normal := (b-a).orthogonal().normalized()*minf(1.8,(b-a).length()*0.13)
		var base := RIDGE_VERTS+k*3
		_points[base] = a
		_points[base+1] = b+normal
		_points[base+2] = b-normal
		_shades[base] = Color(paint,fade*.15)
		_shades[base+1] = Color(WHITE_HOT,fade*.87)
		_shades[base+2] = Color(GLINT,fade*.72)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),_indices,_points,_shades)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),_etch_faces,_etch,_etch_colors,_etch_uv,PackedInt32Array(),PackedFloat32Array(),BRUSH.get_rid())

# A single pool of light, split like warm oxidized copper. It is brightest
# before contact and yields to the actual blade once the swing is in motion.
# Every outer point is supplied by the collision system and clipped to the floor.
static func burnish(item: RID, center: Vector2, edge: PackedVector2Array, active: bool, progress: float) -> void:
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var faces := PackedInt32Array()
	var energy := (0.44 - 0.32*progress) if active else (0.67+0.31*progress)
	var count := edge.size()-1
	if count < 1:
		return
	vertices.resize((count+1)*5)
	colors.resize(vertices.size())
	faces.resize(count*24)
	for i in count+1:
		var f := float(i)/float(count)
		var rad := edge[i]-center
		var radius := rad.length()
		var q := i*5
		var mid := sin(PI*f)
		var barb := 1.0-smoothstep(0.0,0.155,absf(f-0.5))
		var split := 1.0-smoothstep(0.013,0.085,absf(absf(f-0.50)-0.21))
		var al := energy * minf(1.0,radius/62.0) * (0.27+mid*0.73)
		var root := .37-.14*mid
		vertices[q] = center+rad*root
		vertices[q+1] = center+rad*(0.78-.206*barb-.076*split)
		vertices[q+2] = center+rad*(0.945-.09*barb-.044*split)
		vertices[q+3] = center+rad*(0.986-.026*barb)
		vertices[q+4] = edge[i]
		colors[q] = Color("#793e24",.0)
		colors[q+1] = Color("#bd692c",.156*al)
		colors[q+2] = Color("#fb9d49",.36*al)
		colors[q+3] = Color(STEEL.lerp(WHITE_HOT,mid),.77*al)
		colors[q+4] = Color(GLINT,.11*al)
		if i>0:
			for j in 4:
				var k := (i-1)*24+j*6
				var b := q+j
				faces[k]=b-5
				faces[k+1]=b-4
				faces[k+2]=b
				faces[k+3]=b
				faces[k+4]=b-4
				faces[k+5]=b+1
	RenderingServer.canvas_item_add_triangle_array(item,faces,vertices,colors)
