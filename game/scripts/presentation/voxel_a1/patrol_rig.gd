extends RefCounted
## The patrol GLB packs the helmet, tunic and eyes into one mesh, and each shoe
## into its trouser leg. Keep the authored surfaces and animate their pivots.
const Art := preload("res://scripts/presentation/voxel_a1/voxel_enemy_art.gd")
static var pieces: Dictionary = {}
static var enamel: Dictionary = {}


# A warm rim identifies the moving head from the overhead camera. Preserve
# the source materials for all other instances of the imported model.
static func _finish(source: Material, part: StringName) -> Material:
	var metal := source as StandardMaterial3D
	if not metal:
		return source
	var key := String(part) + ":" + metal.resource_name
	if enamel.has(key):
		return enamel[key]
	var tone := Color("#635b60")
	var radiance := .13
	match part:
		&"helmet":
			match metal.resource_name:
				"Basalt 1": tone = Color("#854432")
				"Basalt 2": tone = Color("#c7894d")
				"Basalt 0": tone = Color("#231f27")
				"Ember":
					tone = Color("#ffc156")
					radiance = .87
		&"sleeve": tone = Color("#775147")
		&"trouser": tone = Color("#423e4d")
		&"glove", &"shoe": tone = Color("#b57543")
		&"tunic": tone = Color("#d59148") if metal.resource_name.begins_with("Oxidized") else Color("#72443c")
		&"tool": tone = Color("#b0703d") if metal.resource_name.begins_with("Oxidized") else Color("#cab9a1")
	var coat := metal.duplicate() as StandardMaterial3D
	coat.albedo_color = tone
	coat.roughness = .58
	coat.metallic = .27
	coat.emission_enabled = true
	coat.emission = tone
	coat.emission_energy_multiplier = radiance
	enamel[key] = coat
	return coat


static func _section(source: Mesh, name: StringName, upper: bool, cut: float) -> ArrayMesh:
	if pieces.has(name):
		return pieces[name]
	var section := ArrayMesh.new()
	for i in source.get_surface_count():
		var arrays := source.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var top := -INF
		for v in points:
			top = maxf(top, v.y)
		if (top > cut) == upper:
			section.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			section.surface_set_material(section.get_surface_count() - 1, _finish(source.surface_get_material(i), name))
	pieces[name] = section
	return section


static func _piece(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	parent.add_child(part)
	return part


static func bind(row: Dictionary, shape: Node3D) -> void:
	var kit := shape.find_child("*Iron brim*", true, false) as MeshInstance3D
	var glove := shape.find_child("*Closed glove*", true, false) as MeshInstance3D
	var grip := shape.find_child("*Spear grip*", true, false) as Node3D
	var chest := row.spine as Node3D
	if not kit or not glove or not grip or not chest or not row.has("boots"):
		return
	# Split at the top of each material surface. The front eye slits sit lower
	# than the brim, so keep them with the cap as well.
	var head := Node3D.new()
	head.name = "Patrol visor"
	chest.add_child(head)
	head.position = Vector3(0, .606, 0)
	_piece(head, _section(kit.mesh, &"helmet", true, .639)).position = -head.position
	kit.mesh = _section(kit.mesh, &"tunic", false, .639)
	# The folded stock label is clipped to the rear helmet band. It springs up
	# as the guard rushes to stamp and settles a beat after the visor.
	var docket := Node3D.new()
	head.add_child(docket)
	docket.position = Vector3(.02,.266,-.266)
	Art.armor(docket,Vector3(0,0,-.152),Vector3(.164,.041,.33),Color("#f2cd88"),.79,false)
	Art.armor(docket,Vector3(0,.021,-.245),Vector3(.128,.023,.056),Color("#a82d27"),.71,false)
	Art.armor(head,Vector3(.02,.260,-.235),Vector3(.196,.091,.145),Color("#623c37"))
	Art.armor(head,Vector3(0,.362,0),Vector3(.091,.046,.416),Color("#684036"))
	for side in [-1.0,1.0]:
		Art.armor(head,Vector3(.258 * side,.218,.017),Vector3(.133,.133,.32),Color("#422f34"))
		Art.faceted(head,Vector3(.274 * side,.288,.052),Vector3(.102,.045,.147),Color("#f8b450"),"plate",true)
		Art.armor(chest,Vector3(.383 * side,.483,-.037),Vector3(.225,.122,.30),Color("#c16f3f"))
	var tool := grip.find_child("*Iron pike*", true, false) as MeshInstance3D
	if tool:
		for i in tool.mesh.get_surface_count():
			tool.set_surface_override_material(i,_finish(tool.mesh.surface_get_material(i),&"tool"))
	var sleeve := _section(glove.mesh, &"sleeve", true, .10)
	glove.mesh = _section(glove.mesh, &"glove", false, .10)
	var hand := _piece(chest, glove.mesh)
	var sleeves := [_piece(chest, sleeve), _piece(chest, sleeve), _piece(chest, sleeve), _piece(chest, sleeve)]
	var legs := []
	for boot: Node3D in row.boots:
		var shoe := boot.get_child(0) as MeshInstance3D
		var cloth := _section(shoe.mesh, &"trouser", true, -.3)
		shoe.mesh = _section(shoe.mesh, &"shoe", false, -.3)
		legs.append([_piece(boot.get_parent(), cloth), _piece(boot.get_parent(), cloth)])
	# Belt, work pass and clip sit under the existing buckle.
	Art.armor(chest, Vector3(0,.058,0), Vector3(.565,.193,.408), Color("#3a3238"), .89, false)
	var pass_clip := Node3D.new()
	pass_clip.position = Vector3(.177,.175,.257)
	chest.add_child(pass_clip)
	Art.armor(pass_clip, Vector3(0,-.105,0), Vector3(.155,.211,.036), Color("#885333"))
	Art.armor(pass_clip, Vector3(0,-.110,.024), Vector3(.108,.131,.017), Color("#e3ba7e"), .73, false)
	Art.armor(pass_clip, Vector3(0,-.012,.006), Vector3(.062,.079,.061), Color("#635b55"))
	row.patrol = {"head":head, "docket":docket, "grip":grip, "hand":hand, "sleeves":sleeves, "legs":legs, "clip":pass_clip}


# Each link keeps its GLB cross-section. Both ends overlap the adjacent joint
# slightly so the shoulder and glove stay connected at full reach.
static func _link(part: Node3D, a: Vector3, b: Vector3, sleeve: bool) -> void:
	var axis := a - b
	var length := maxf(.01, axis.length())
	var frame := Basis(Quaternion(Vector3.UP, axis / length))
	var offset := Vector3(0, .167, -.085) if sleeve else Vector3(0,-.25,0)
	frame.y *= (length + .077) / (.36 if sleeve else .49)
	part.transform = Transform3D(frame, (a + b) * .5 - frame * offset)


static func pose(row: Dictionary, stride: float, weight: float, lift: float, wind: float, reach: float, back: float, hit: float, breath: float) -> void:
	var rig: Dictionary = row.patrol
	var chest := row.spine as Node3D
	var head := rig.head as Node3D
	var grip := rig.grip as Node3D
	var hand := rig.hand as Node3D
	var clip := rig.clip as Node3D
	var docket := rig.docket as Node3D
	docket.rotation = Vector3(.13 + .33 * lift - .17 * weight + .59 * reach - .35 * back + .83 * hit + .065 * breath, .27 * stride, -.14 * weight)
	# Look over the brim, stamp, then glance down at the time card on recovery.
	head.rotation = Vector3(-.44 * chest.rotation.x + .084 * lift - .13 * wind + .21 * back - .18 * hit + .026 * breath,
		-.55 * chest.rotation.y + .082 * wind + .21 * back, -.47 * chest.rotation.z + .15 * hit - .17 * back)
	grip.rotation.x += .071 * lift + .050 * weight - .16 * wind + .072 * back - .16 * hit
	grip.rotation.y += -.083 * stride - .055 * wind
	grip.position += Vector3(0, .057 * lift + .052 * wind + .026 * breath, .132 * stride - .113 * wind - .064 * hit)
	hand.position = Vector3(.42 + .083 * reach, .084 + .136 * absf(stride) + .29 * wind + .19 * back + .15 * hit,
		.046 - .338 * stride + .286 * wind - .367 * reach + .204 * back)
	hand.rotation = Vector3(.54 * stride - .38 * wind + .46 * reach,0,.14 * weight)
	clip.rotation = Vector3(-.215 - .32 * lift - .49 * reach - .19 * hit, .21 * weight, -.33 * stride + .29 * wind - .34 * back)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var shoulder := Vector3(side * .326, .49, -.006)
		var palm := grip.position if i == 0 else hand.position
		var elbow := (shoulder + palm) * .5 + Vector3(side * .083,-.102,-.114)
		_link(rig.sleeves[2*i], shoulder, elbow, true)
		_link(rig.sleeves[2*i+1], elbow, palm, true)
		var boot := row.boots[i] as Node3D
		var hip := chest.transform * Vector3(-side * .148,.055,0)
		var ankle := boot.transform * Vector3(0,-.475,0)
		var bend := clampf(.69 - hip.distance_to(ankle), .0, .29)
		var knee := (hip + ankle) * .5 + Vector3(-side * .018,.012,.032 + .70 * bend)
		_link(rig.legs[i][0], hip, knee, false)
		_link(rig.legs[i][1], knee, ankle, false)
