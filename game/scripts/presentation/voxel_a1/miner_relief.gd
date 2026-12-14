extends RefCounted

## Rigid relief built once per mesh. Points are in the authored (Z-up) piece
## frame. All wearer details go through the same lights and depth as the body.
static var cap: ArrayMesh
static var folded: ArrayMesh
static var uniform: ArrayMesh
static var jaw: ArrayMesh

static func dress(head: MeshInstance3D, coat: MeshInstance3D, scarf: MeshInstance3D) -> MeshInstance3D:
	if cap == null:
		cap = _cap()
		uniform = _uniform()
		folded = _fold()
		jaw = _jaw()
	_mount(head, cap, "Helmet fittings")
	if scarf != null:
		_mount(scarf, folded, "Pressed scarf")
	if coat != null:
		_mount(coat, uniform, "Clerk pocket")
	var lips := _mount(head, jaw, "Mouth")
	lips.position = Vector3(0,-.513,1.286)
	lips.hide()
	return lips


static func _mount(parent: Node3D, mesh: ArrayMesh, title: String) -> MeshInstance3D:
	var object := MeshInstance3D.new()
	object.name = title
	object.mesh = mesh
	object.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(object)
	return object


static func _start(rough: float) -> SurfaceTool:
	var mat := StandardMaterial3D.new()
	mat.roughness = rough
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	return st


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: Color) -> void:
	st.set_normal((c-a).cross(b-a).normalized())
	st.set_color(tone)
	for q in [a,b,c,a,c,d]:
		st.add_vertex(q)


static func _plate(st: SurfaceTool, at: Vector3, wide: float, high: float, depth: float, cut: float, col: Color, tilt := 0.0) -> void:
	var face := PackedVector3Array()
	var base := PackedVector3Array()
	var r := Basis(Vector3.BACK, tilt)
	var bevel := minf(depth*.64, minf(high,wide)*.105)
	for q: Vector2 in [Vector2(-.5+cut,.5), Vector2(.5-cut,.5), Vector2(.5,.5-cut),Vector2(.5,-.5+cut), Vector2(.5-cut,-.5),Vector2(-.5+cut,-.5), Vector2(-.5,-.5+cut),Vector2(-.5,.5-cut)]:
		face.append(at + r*Vector3(q.x*(wide-2*bevel),-depth,q.y*(high-2*bevel)))
		base.append(at + r*Vector3(q.x*wide,0,q.y*high))
	for i in 8:
		var j := (i+1)%8
		_quad(st,base[i],base[j],face[j],face[i],col.lightened(.12) if i in [0,7,1] else col.darkened(.19))
	for i in [1,3,5]:
		_quad(st,face[0],face[i],face[i+1],face[i+2],col)


static func _cap() -> ArrayMesh:
	var st := _start(.46)
	# The reflector overlaps the old texel highlight. Warm core, short white
	# glint. No glow sprite or real-time shadow-casting spot light.
	_plate(st,Vector3(0,-.553,1.746),.206,.184,.007,.225, Color("#fba740"))
	_plate(st,Vector3(0,-.559,1.746),.148,.133,.006,.22,Color("#ffe09b"))
	_plate(st,Vector3(0,-.564,1.75),.091,.085,.005,.19,Color("#fff6d4"))
	_plate(st,Vector3(-.070,-.562,1.794),.049,.016,.003,.18,Color("#fff8e2"))
	_plate(st,Vector3(-.014,-.537,1.354),.026,.008,.003,.2,Color("#795f56"))
	for side:float in [-1.,1.]:
		# Buttoned keepers on the leather band, tucked into the shell.
		_plate(st, Vector3(.198*side,-.378,1.705),.087,.102,.053,.10, Color("#6b4528"),side*.42)
		_plate(st, Vector3(.197*side,-.434,1.710),.032,.033,.016,.24,Color("#d79b4a"),side*.42)
		# Narrow brass chime at the side, catching the lantern without outlining it.
		_plate(st, Vector3(.151*side,-.523,1.741),.021,.075,.008,.15,Color("#b57932"))
		# Two stitched ridges over the crown. A ribbon follows the actual
		# facets, so the helmet reads from the high dungeon camera.
		var points := [Vector3(.122,-.419,1.695),Vector3(.104,-.351,1.826),Vector3(.069,-.232,1.924),Vector3(.038,-.118,1.971),Vector3(.018,-.048,1.988)]
		var edges := [Vector3(.456,-.112,1.695),Vector3(.389,-.088,1.826),Vector3(.258,-.051,1.924),Vector3(.144,-.018,1.971),Vector3(.068,.001,1.988)]
		for i in 4:
			var a:Vector3 = points[i]*Vector3(side,1,1)
			var b:Vector3 = points[i+1]*Vector3(side,1,1)
			var delta := Vector3(.010*side,.004,0)
			var h := Vector3(.000,-.005,.005)
			_quad(st, a+h-delta,b+h-delta,b+h+delta,a+h+delta,Color("#a79551"))
			_quad(st, a+h+delta,b+h+delta,b+delta,a+delta,Color("#5a5127"))
			var ear:Vector3 = edges[i]*Vector3(side,1,1)
			var end:Vector3 = edges[i+1]*Vector3(side,1,1)
			var lip := Vector3(.005*side,-.005,.004)
			_quad(st, ear+lip-Vector3(0,.021,0),end+lip-Vector3(0,.021,0),end+lip,ear+lip, Color("#665c2a"))
	# A slim ochre lip above the brow, anchored to the octagonal brim.
	var brow := [Vector3(-.530,-.037,1.647),Vector3(-.459,-.263,1.647),Vector3(-.265,-.429,1.647),Vector3(0,-.489,1.647),Vector3(.265,-.429,1.647),Vector3(.459,-.263,1.647),Vector3(.53,-.037,1.647)]
	for i in 6:
		var a:Vector3 = brow[i]*Vector3(1.005,1.006,1)
		var b:Vector3 = brow[i+1]*Vector3(1.005,1.006,1)
		_quad(st,a,b,b*Vector3(1.01,1.016,.9945),a*Vector3(1.01,1.016,.9945),Color("#ae9346"))
	st.index()
	return st.commit()


static func _jaw() -> ArrayMesh:
	var st := _start(.77)
	_plate(st,Vector3(0,.007,-.042),.144,.093,.010,.20,Color("#351e22"))
	_plate(st,Vector3(0,-.003,-.042),.123,.072,.005,.19,Color("#762732"))
	_plate(st,Vector3(-.004,-.008,-.062),.077,.025,.004,.31,Color("#ef8168"))
	_plate(st,Vector3(.005,-.008,-.013),.061,.014,.004,.12,Color("#ffedc7"))
	st.index()
	return st.commit()


static func _fold() -> ArrayMesh:
	var st := _start(.88)
	# Follow the asymmetric collar between cheek and bandolier. Keep the
	# fold edges in the same articulated piece as the collar.
	var path := [Vector3(-.427,-.214,1.197),Vector3(-.343,-.392,1.182),
		Vector3(-.167,-.409,1.187),Vector3(.054,-.433,1.143),
		Vector3(.256,-.403,1.173),Vector3(.354,-.340,1.184),Vector3(.431,-.214,1.195)]
	var drop := [.048,.076,.135,.154,.094,.076,.049]
	for i in 6:
		var r := path[i] as Vector3
		var s := path[i+1] as Vector3
		var a := r+Vector3(0,-.012,-.013)
		var b := s+Vector3(0,-.012,-.013)
		var l := r*Vector3(.99,1.,1.)-Vector3(0.,.021,drop[i]*.68)
		var m := s*Vector3(.99,1.,1.)-Vector3(0.,.021,drop[i+1]*.68)
		var u := r*Vector3(.98,1.,1.)-Vector3(0.,.005,drop[i])
		var v := s*Vector3(.98,1.,1.)-Vector3(0.,.005,drop[i+1])
		_quad(st,r+Vector3(0,.093,-.014),s+Vector3(0,.093,-.014),s,r,Color("#a34627"))
		_quad(st,r,s,b,a,Color("#c75524"))
		_quad(st,a,b,m,l,[Color("#b44a25"),Color("#c65228"),Color("#bb4c27"),Color("#c4592e"),Color("#b84b26"),Color("#b64a28")][i])
		_quad(st,l,m,v,u,Color("#aa3e21"))
		_quad(st,u,v,v+Vector3(0,.117,.016),u+Vector3(0,.117,.016),Color("#7e2f22"))
	st.index()
	return st.commit()


static func _uniform() -> ArrayMesh:
	var st := _start(.72)
	# A brass-fastened canvas pocket on the unoccupied side of the strap.
	var a := Vector3(-.184,-.240,.865)
	var yaw := -.31
	_plate(st,a,.150,.151,.037,.084,Color("#494225"),yaw)
	_plate(st,a+Vector3(-.006,-.034,.003),.143,.134,.012,.087,Color("#645d31"),yaw)
	_plate(st,a+Vector3(.017,-.038,.067),.082,.045,.007,.046,Color("#baa474"),yaw)
	_plate(st,a+Vector3(-.008,-.043,.038),.154,.059,.012,.11,Color("#837337"),yaw)
	_plate(st,a+Vector3(-.011,-.054,.029),.033,.029,.007,.25,Color("#cf904b"),yaw)
	st.index()
	return st.commit()
