extends Node3D
## Rigid Blender parts use rest-space transforms baked by the existing exporter.

const Arsenal := preload("res://scripts/gameplay/combat/field_weapons.gd")
const ASSETS := "res://assets/voxel_a1/"
const GEAR_FINISH := preload("res://scripts/presentation/voxel_a1/voxel_gear_finish.gdshader")
const EnemyArt := preload("res://scripts/presentation/voxel_a1/voxel_enemy_art.gd")
const AXIS := Basis(Vector3.RIGHT, -PI / 2.0)
const ACTOR_SCALE := 0.84
var axes: Node3D
var pieces: Array[Array] = []
var clips: Dictionary = {}
var blade: Array[Vector3] = []
var blade_heel := Vector3.ZERO
var hand_index := -1
var hair_phase := 0.0
var gait := 0.0
var run_weight := 0.0
var head_bone := -1
var tail_bone := -1
var bracing_foot := -1
var stride_settle := 0.0
var aim_weight := 0.0
var gait_weight := 0.0
var jump_weight := 0.0
var hit_weight := 0.0
var pose_initialized := false
var upper_body: Dictionary = {}
var last_pose: Array[Transform3D] = []
var axe_parts: Array[MeshInstance3D] = []
var axe_sleeves: Array[MeshInstance3D] = []
var axe_hand_bones := PackedInt32Array()
var axe_arm_bones := PackedInt32Array()
var chest_bone := -1
var leg_hips := {}
var stride_yaw := 0.0
var boots: Array[MeshInstance3D] = []
var sole_probes: Array[PackedVector3Array] = []
var coat_skeleton: Skeleton3D
var coat_drivers := PackedInt32Array()
var coat_bind_offsets: Array[Transform3D] = []
var shin_bones := PackedInt32Array()
var scarf_skeleton: Skeleton3D
static var fitted_scarves: Dictionary = {}
static var fitted_coats: Dictionary = {}
var arms: Array[MeshInstance3D] = []
var firearm: Node3D
var weapon_models := {}
var held_model: Node3D
var gun_arms: Array[MeshInstance3D] = []
var muzzle: Node3D
var shell_port: Node3D
var discharge_age := 1.0
var discharge_weapon: StringName = &""
var support_feet := PackedInt32Array()
var sole_centers: Array[Vector3] = []
var current_weapon: StringName = &"axe"


# Performance layer, in Blender's Z-up bind space. Keep the locomotion
# controller, attack samples and floor contacts entirely outside this layer.
static var fitted_heads: Dictionary = {}
var feature_rig: Skeleton3D
var _act: StringName = &""
var _age := 0.0
signal cloth_cue(cue: StringName)
var can_doze := true
var next_idle: StringName = &"doze"
# The four-second UI loop needs an integral number of tail swishes.
var bake_idle_loop := false
const MinerRelief := preload("res://scripts/presentation/voxel_a1/miner_relief.gd")
var _mouth: MeshInstance3D
var voice_energy := 0.0
var expression_cell := 0
const Desk := preload("res://scripts/presentation/voxel_a1/reaction_desk.gd")

var _stand_time := 0.0
var _doze_at := 6.7
var _again_at := {}
var _chin := Vector3.ZERO
var _rib := Vector3.ZERO
var _fluff := Vector3.ZERO
var _scoop := Vector3.ZERO
var _ears := Vector2.ZERO
var _lash := 0.0
var _squint := 0.0
var _keepsake: MeshInstance3D
static var _scrap_mesh: ArrayMesh
static var _parcel_mesh: ArrayMesh
var _staged := false
var _wait_until := 0.0
const ACT_SPANS := {&"found":1.18, &"prize":1.81, &"hurt":0.88, &"pack":0.95, &"spring":0.84, &"doze":2.43, &"watch":2.78, &"full":3.04, &"home":2.56, &"rest":2.15, &"mine":2.15, &"shift":2.15, &"repair":2.15}
const REST_GAPS := {&"found":1.55, &"prize":2.05, &"hurt":1.12, &"pack":2.45, &"spring":3.15}


func build(gameplay_finish := false) -> void:
	var model := (load(ASSETS + "raccoon.glb") as PackedScene).instantiate() as Node3D
	axes = Node3D.new()
	axes.basis = AXIS.scaled(Vector3.ONE * ACTOR_SCALE)
	add_child(axes)
	axes.add_child(model)
	var mapping: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ASSETS + "rig_bindings.json"))
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ASSETS + "motion.json"))
	var bones: Array = data["bones"]
	var finish_cache: Dictionary = {}
	hand_index = bones.find("Hand.R")
	chest_bone = bones.find("Chest")
	head_bone = bones.find("Head")
	tail_bone = bones.find("Tail")
	for driver in ["Pelvis", "Thigh.L", "Thigh.R"]:
		coat_drivers.append(bones.find(driver))
	for side in ["L", "R"]:
		shin_bones.append(bones.find("Shin." + side))
		for section in ["Thigh.", "Shin.", "Foot."]:
			leg_hips[bones.find(section + side)] = Vector3(0.201 if side == "L" else -0.201, 0.009, 0.575)
		axe_hand_bones.append(bones.find("Hand." + side))
		axe_arm_bones.append(bones.find("Arm." + side))
	for i in bones.size():
		pieces.append([])
		last_pose.append(Transform3D.IDENTITY)
		if String(bones[i]).begins_with("Arm.") or String(bones[i]).begins_with("Hand.") or String(bones[i]) in ["Chest", "Head"]:
			upper_body[i] = true
	for piece in model.find_children("Piece_*", "MeshInstance3D", true, false):
		var mesh := piece as MeshInstance3D
		if mesh.name == &"Piece_00":
			_bind_features(mesh)
		if mesh.name == &"Piece_09":
			_bind_scarf(mesh)
		if mesh.name == &"Piece_10":
			_bind_coat_hem(mesh)
		if gameplay_finish:
			_finish_surfaces(mesh, finish_cache)
		var bone := bones.find(mapping[String(mesh.name)]["bone"])
		mesh.set_meta("rest", mesh.transform)
		pieces[bone].append(mesh)
		if bones[bone] in ["Foot.L", "Foot.R"]:
			if bones[bone] == "Foot.R":
				bracing_foot = boots.size()
			boots.append(mesh)
			support_feet.append(bone)
			var center := mesh.get_aabb().get_center()
			center.z = mesh.get_aabb().position.z
			sole_centers.append(mesh.transform * center)
			var probes := PackedVector3Array()
			var bounds := mesh.get_aabb()
			for corner in 8:
				probes.append(bounds.get_endpoint(corner))
			sole_probes.append(probes)
		if String(mesh.name) in ["Piece_01", "Piece_03", "Piece_05", "Piece_06", "Piece_08", "Piece_11", "Piece_13", "Piece_15", "Piece_16"]:
			axe_parts.append(mesh)
		if String(mapping[String(mesh.name)]["bone"]) in ["Arm.L", "Arm.R", "Hand.L", "Hand.R"]:
			if String(mesh.name) in ["Piece_12", "Piece_14"]:
				mesh.hide()
			elif mesh not in axe_parts:
				arms.append(mesh)
	_mouth = MinerRelief.dress(model.get_node("Piece_00"), model.get_node("Piece_10"), model.get_node("Piece_09"))
	_build_axe_sleeves()
	_make_keepsake()
	clips["idle"] = [_decode_frame(data["idle"])]
	for key in ["walk", "run", "attack"]:
		var frames: Array = []
		for frame in data[key]:
			frames.append(_decode_frame(frame))
		clips[key] = frames
	for v in data["edge"]:
		blade.append(Vector3(float(v[0]), float(v[1]), float(v[2])))
	var heel: Array = data["heel"]
	blade_heel = Vector3(heel[0], heel[1], heel[2])
	for i in bones.size():
		last_pose[i] = clips["idle"][0][i]
	# The cloth was cut against the displayed idle pose. Transfer only each
	# driver's change from that pose; the rigid pieces have distinct bind axes.
	for driver in coat_drivers:
		coat_bind_offsets.append(last_pose[driver].affine_inverse() * last_pose[chest_bone])
	_pose_coat_hem()
	_pose_axe_sleeves()


func _bind_features(head: MeshInstance3D) -> void:
	# Piece_00 also carries the helmet. These islands are disconnected from
	# the face in the GLB. Rigid vertices avoid drawing a second pair of eyes.
	var source := head.mesh
	if not fitted_heads.has(source):
		var fitted := ArrayMesh.new()
		var ears := 0
		var eyes := 0
		for surface in source.get_surface_count():
			var arrays := source.surface_get_arrays(surface)
			var material := source.surface_get_material(surface)
			var label := material.resource_name
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var joints := PackedInt32Array()
			var weights := PackedFloat32Array()
			joints.resize(points.size()*4)
			weights.resize(joints.size())
			for i in points.size():
				var p := points[i]
				var joint := 0
				# Top cap is coplanar at 1.739. The other fur islands and
				# the warm inner panels belong to the two ears.
				if label == "mask" or (label == "fur" and absf(p.z-1.739)>0.001 and absf(p.x)>0.24):
					joint = 1 if p.x>0 else 2
					ears += 1
				elif label == "Face | brow ivory" and p.z<1.506 and absf(p.x)<0.19:
					joint = 3 if p.x>0 else 4
					eyes += 1
				elif label == "light" and p.z>1.513 and p.z<1.6:
					joint = 5 if p.x>0 else 6
				elif label == "shadow" and p.y<-.497 and absf(p.x)>.015 and p.z<1.30:
					joint = 7 if p.x>0 else 8
				if label == "fur" and absf(p.z - 1.739)<0.001:
					# The crown is tucked inside the hard hat, so no pink facets
					# show through the band from the dungeon camera.
					points[i] = p * Vector3(.901,.935,1.)
				elif label == "Face | forehead sable" and absf(p.z - 1.739)<0.001:
					points[i] = p * Vector3(.901,.935,1.)
				elif label == "Face | temple ash" and absf(p.z - 1.739)<0.001:
					points[i] = p * Vector3(.901,.935,1.)
				joints[4*i] = joint
				weights[4*i] = 1.0
			arrays[Mesh.ARRAY_VERTEX] = points
			arrays[Mesh.ARRAY_BONES] = joints
			arrays[Mesh.ARRAY_WEIGHTS] = weights
			fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			fitted.surface_set_material(surface, material)
		# Unknown replacement meshes keep their original unskinned head.
		if ears == 0 or eyes == 0:
			return
		fitted_heads[source] = fitted
	head.mesh = fitted_heads[source]
	feature_rig = Skeleton3D.new()
	head.add_child(feature_rig)
	var skin := Skin.new()
	for key in ["Skull", "Ear.L", "Ear.R", "Blink.L", "Blink.R", "Brow.L", "Brow.R", "Smile.L", "Smile.R"]:
		skin.add_bind(feature_rig.add_bone(key), Transform3D.IDENTITY)
	head.skeleton = head.get_path_to(feature_rig)
	head.skin = skin


func react_to(kind: StringName) -> void:
	if kind == &"reset":
		_act = &""
		_stand_time = 0.0
		voice_energy = 0.0
		_age = 0.0
		_doze_at = 6.7
		_again_at.clear()
		_zero_gesture()
		if _keepsake != null:
			_keepsake.hide()
		_pose_features()
		return
	if not ACT_SPANS.has(kind) or bool(ProjectSettings.get_setting("accessibility/reduce_motion",false)):
		return
	# Repeated hits and coins in the same pile do not retrigger the windup.
	if hair_phase < float(_again_at.get(kind, -1.0)):
		return
	if (_age<0.34 and _act == &"hurt") or (_act == &"prize" and kind==&"found"):
		return
	_again_at[kind] = hair_phase + float(REST_GAPS.get(kind,0.0))
	_stand_time = 0.0
	_age = 0.0
	_wait_until = hair_phase + 0.26
	_act = kind


func _zero_gesture() -> void:
	_chin = Vector3.ZERO
	_rib = Vector3.ZERO
	_fluff = Vector3.ZERO
	_scoop = Vector3.ZERO
	_ears = Vector2.ZERO
	_lash = 0.0
	_squint = 0.0


func _beat(a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a,b,_age)*(1.0-smoothstep(c,d,_age))


func _performance(delta: float, moving: float, attack: float, loading: bool, airborne: float, state: StringName) -> void:
	_zero_gesture()
	var suppress := bool(ProjectSettings.get_setting("accessibility/reduce_motion",false))
	var busy := attack>=0.0 or loading or airborne>0.01 or moving>0.1 or state==&"hurt"
	if suppress or state in [&"dead",&"defeated"]:
		_act = &""
		_stand_time = 0.0
		return
	if busy or not can_doze:
		_stand_time = 0.0
		if _act in [&"doze",&"watch"]:
			_act = &""
	elif _act == &"" and can_doze:
		_stand_time += delta
		if _stand_time >= _doze_at:
			react_to(next_idle)
			_doze_at = 14.6 + 2.1 * sin(hair_phase)
	if _act == &"":
		return
	# An attack lands before the weapon has been put away. Wait for the
	# follow-through before playing a proud nod, never before playing a hit.
	if _age<=0.0 and hair_phase<_wait_until and _act in [&"pack",&"spring"] and attack>=0.0 and attack<0.68:
		return
	var previous := _age
	_age += delta
	if _act == &"prize" and previous < 0.87 and _age >= 0.87 and attack < 0.0 and not loading and airborne < 0.01:
		cloth_cue.emit(&"stash")
	elif _act == &"doze" and previous < 1.28 and _age >= 1.28:
		cloth_cue.emit(&"wake")
	if _age >= float(ACT_SPANS[_act]):
		_act = &""
		return
	match _act:
		&"found":
			# Nose to the floor, then chin up and the free mitten presents the find.
			var peer := _beat(0,.145,.21,.35)
			var joy := _beat(.21,.365,.56,.84)
			var yes := _beat(.60,.74,.78,.98)
			_rib = Vector3(.16*peer-.113*joy, .082*joy, .15*peer-.115*joy)
			_chin = Vector3(.21*peer-.215*joy+.153*yes, .154*peer-.12*joy, .28*peer+.19*yes)
			_scoop = Vector3(.067*peer-.049*joy,-.391*joy-.16*peer,.466*joy+.105*yes)
			_ears = Vector2(.22*peer-.19*joy,.32*peer-.16*joy+.14*yes)
			_fluff = Vector3(.53*joy+.26*yes,.235*joy, .68*joy+.19*yes)
			_squint = _beat(.18,.225,.25,.32)+.76*yes
			_lash = .36*_beat(.285,.415,.52,.77)-.22*_beat(.72,.85,.90,1.12)
		&"prize":
			# Look both ways before sneaking the hand back against the pouch.
			var first := _beat(.00,.19,.38,.58)
			var other := _beat(.40,.59,.78,.96)
			var hold := _beat(.05,.23,.78,1.09)
			var tuck := _beat(.81,1.08,1.24,1.49)
			var innocent := _beat(1.22,1.39,1.54,1.78)
			_chin = Vector3(-.10*hold+.205*tuck-.096*innocent, .10*(first-other), .60*first-.67*other+.31*tuck)
			_rib = Vector3(.052*hold+.14*tuck-.083*innocent, .078*tuck, .095*(first-other)+.135*tuck)
			_scoop = Vector3(.071*hold-.164*tuck, -.23*hold-.396*tuck, .286*hold+.095*tuck)
			_ears = Vector2(.37*other+.19*tuck,.39*first+.17*tuck)
			_fluff = Vector3(.315*hold+.21*innocent,.12*other, .51*other-.14*first+.37*innocent)
			_squint = _beat(.34,.39,.42,.51)+_beat(.84,.89,.91,.98)
			_lash = .29*other-.30*first-.26*tuck+.185*innocent
		&"spring", &"hurt":
			# The tail gives away the fright first. The head reacts a beat
			# late, freezes, then deliberately straightens back up.
			var snap := _beat(0,.076,.151,.385)
			var back := _beat(.058,.154,.212,.39)
			var check := _beat(.205,.32,.485,.66)
			var settle := _beat(.335,.466,.54,.825)
			var hit := _act == &"hurt"
			_chin = Vector3(-.248*back+.128*check,.129*settle,(-.38 if hit else .30)*check)
			_rib = Vector3(-.117*back+.072*check,.043*check,-.12*back)
			_fluff = Vector3(.785*snap+.31*settle,.15*snap+.08*settle,.705*snap+.305*settle)
			_ears = Vector2(.74*back-.135*settle,.59*back+.21*check)
			_scoop = Vector3(.165*back, -.166*back, .29*back)
			_squint = _beat(.028,.074,.133,.20)
			_lash = .46*_beat(.086,.18,.26,.41)-.23*settle
			if not hit:
				# A second, smaller recoil after the rebound, like a spring.
				var echo := _beat(.327,.437,.463,.62)
				_chin.x -= .239*echo
				_ears += Vector2(.35,.30)*echo
				_rib.x -= .139*echo
				_squint += _beat(.32,.375,.43,.53)
				_fluff += Vector3(.24,.25,.41)*echo
				_lash += .46*echo
		&"pack":
			var puff := _beat(.026,.193,.345,.55)
			var nod := _beat(.31,.426,.48,.634)
			var grin := _beat(.488,.634,.69,.938)
			_chin = Vector3(-.204*puff+.16*nod-.116*grin,.137*grin,.283*puff)
			_rib = Vector3(-.12*puff+.103*nod,-.076*grin,.15*puff)
			_fluff = Vector3(.54*puff+.26*grin,.19*puff,.71*puff+.18*grin)
			_scoop = Vector3(.048*puff,-.197*puff,.15*puff)
			_ears = Vector2(-.10*puff+.16*nod,.30*nod-.10*grin)
			_squint = .83*nod
			_lash = .29*puff-.22*nod+.126*grin
		&"watch":
			# Inspect the imaginary watch, look back at the tail, then compare lengths.
			var peek := _beat(0,.33,.72,1.07)
			var turn := _beat(.86,1.29,1.82,2.23)
			var shrug := _beat(1.92,2.16,2.36,2.76)
			# In the bind pose the free paw is +X, while the raised tail
			# curves to -X. The eyes lead the head, the coat follows last.
			var shoulder := _beat(.99,1.45,1.84,2.29)
			var tip := _beat(.69,1.24,1.88,2.46)
			_chin = Vector3(.298*peek+.109*turn-.132*shrug,.172*peek-.143*turn,.356*peek-.727*turn+.072*shrug)
			_rib = Vector3(.105*peek-.064*shrug,.043*shoulder,.063*peek-.202*shoulder)
			_scoop = Vector3(-.158*peek+.108*shrug,-.346*peek-.17*shrug,.343*peek+.237*shrug)
			_fluff = Vector3(.608*tip+.084*shrug,.12*tip,.74*tip+.131*shrug)
			_ears = Vector2(.30*peek+.26*shrug,-.16*turn+.34*shrug)
			_squint = .87*_beat(1.71,1.83,1.86,2.02)
			_lash = -.24*peek+.18*turn-.26*shrug
		&"full":
			# Pat the belt pocket twice, then suggest the brim as a second pocket.
			var pat := _beat(0,.2,.27,.43)+_beat(.34,.52,.57,.87)
			var stare := _beat(0,.26,.85,1.13)
			var idea := _beat(1.16,1.44,1.63,1.92)
			var up := _beat(1.66,2.11,2.57,2.98)
			_scoop = Vector3(-.137*pat+.056*up,-.157*pat-.278*up,.055*pat+.478*up)
			_chin = Vector3(.243*stare-.18*idea-.195*up,.07*pat+.14*idea-.124*up,-.198*stare+.169*up)
			_rib = Vector3(.103*stare-.068*up,.08*pat,-.112*stare)
			_fluff = Vector3(.26*pat+.51*idea,.14*idea,.27*pat+.75*idea+.26*up)
			_ears = Vector2(.33*stare-.12*idea,.25*stare-.21*up)
			_squint = _beat(.86,.99,1.12,1.22)
		&"home":
			# Nose first. Two separate sniffs before the tail catches on.
			var sniff := _beat(.0,.123,.147,.28)+.72*_beat(.23,.32,.38,.52)
			var scent := _beat(.31,.69,.91,1.28)
			var smile := _beat(1.16,1.51,1.97,2.52)
			_chin = Vector3(-.133*sniff-.175*scent+.13*smile,.083*smile,.186*scent-.234*smile)
			_rib = Vector3(.08*sniff-.058*scent+.116*smile,0.,-.071*scent)
			_scoop = Vector3(.07*smile,-.236*smile,.21*smile)
			_fluff = Vector3(.34*scent+.59*smile,.193*smile,.49*scent+.62*smile)
			_ears = Vector2(-.14*sniff+.25*smile,.13*sniff-.154*scent)
			_squint = minf(1.,sniff+.79*smile)
		&"rest",&"shift",&"repair",&"mine":
			var groan := _act in [&"mine",&"shift"]
			var slump := _beat(0,.33,.46,.87)
			var check := _beat(.58,.91,1.18,1.58)
			var demand := _beat(1.19,1.44,1.67,2.08)
			var tilt := -1.0 if groan else 1.0
			_rib = Vector3(.132*slump-.083*check,.043*slump,.067*check*tilt)
			_chin = Vector3(.207*slump-.193*check+.092*demand,.147*demand*tilt,-.326*check*tilt)
			_scoop = Vector3(.065*check,-.287*demand,.29*demand)
			_ears = Vector2(.452*slump-.21*check,.317*slump+.233*check)
			_fluff = Vector3(.16*check+.34*demand,.11*demand,.42*demand)
			_squint = .94*slump
			_lash = .16*slump-.09*check
		&"doze":
			# First slip, half-hearted recovery, then a much deeper nod.
			var nod := .56*_beat(0,.51,.54,.78)+_beat(.58,1.21,1.276,1.425)
			var jump := _beat(1.26,1.394,1.51,1.735)
			var check := _beat(1.52,1.69,1.79,2.12)
			# Throw up the unoccupied paw in a rather unconvincing salute.
			var salute := _beat(1.335,1.563,1.90,2.41)
			_scoop = Vector3(.042*salute,-.284*salute,.487*salute)
			_chin = Vector3(.231*nod-.215*jump,.116*nod-.114*check,-.36*check)
			_rib = Vector3(.179*nod-.147*jump,.04*nod,.044*nod)
			_fluff = Vector3(.757*jump+.22*check,.178*jump,.705*jump+.11*check)
			_ears = Vector2(.54*nod-.17*jump,.495*nod+.28*check)
			_squint = minf(1.0,1.85*nod)
			_lash = .35*jump-.219*check
	var intent := (1.0-jump_weight)*(1.0-0.72*gait_weight)
	if attack>=0 or loading:
		intent = 0.0
	_chin *= intent
	_rib *= intent
	_scoop *= intent
	_fluff *= 1.0-0.58*jump_weight-0.24*gait_weight


func _pose_features() -> void:
	if feature_rig == null:
		return
	var eye := 0.0
	var open := voice_energy
	var lift := 0.0
	var glance := 0.0
	var grin := 0.0
	var brow_difference := 0.0
	var squeeze := clampf(_squint,0.,1.)
	if not bool(ProjectSettings.get_setting("accessibility/reduce_motion",false)):
		match _act:
			&"prize":
				glance = .014*(_beat(0,.080,.35,.48)-_beat(.36,.48,.77,.91))
				lift = .013*_beat(0,.13,.78,.95)
				brow_difference = glance*.72
				open = maxf(open,.36*_beat(.8,.87,.92,1.06))
				grin = _beat(1.04,1.26,1.45,1.74)
			&"found":
				eye = .14*_beat(.21,.32,.56,.77)
				grin = _beat(.22,.346,.75,1.12)
				open = maxf(open,.58*_beat(.24,.33,.45,.61))
				lift = .018*grin
				glance = .012*_beat(.19,.28,.52,.73)
			&"hurt",&"spring":
				var surprise := _beat(.048,.12,.236,.36)
				eye = surprise*.29
				lift = .021*surprise
				open = maxf(open,_beat(.045,.127,.22,.367))
				glance = -.014*_beat(.196,.29,.4,.52)
				squeeze *= 1.0-.90*surprise
				if _act == &"spring":
					open = maxf(open,.43*_beat(.30,.39,.44,.60))
			&"pack":
				grin = _beat(.11,.26,.68,.9)
				brow_difference = .015*grin
				open = maxf(open, .71*_beat(.5,.61,.7,.88))
			&"full":
				lift = .024*_beat(1.18,1.43,2.51,2.85)
				glance = -.011*_beat(0,.21,.78,1.0)
				eye = .123*_beat(1.15,1.26,1.6,1.85)
			&"watch":
				brow_difference = .026*_beat(.7,1.13,2.11,2.53)
				glance = .012*_beat(.0,.19,.63,.895)-.018*_beat(.71,1.04,1.77,2.04)
			&"home":
				grin = _beat(.61,.9,2.,2.39)
				lift = .023*grin
			&"rest",&"shift",&"repair",&"mine":
				brow_difference = -.021*_beat(.68,.96,1.83,2.13)
				eye = .16*_beat(.47,.82,1.31,1.6)
			&"doze":
				var jolt := _beat(1.26,1.365,1.525,1.70)
				eye = .3*jolt
				open = maxf(open,.34*_beat(.69,1.10,1.23,1.27))
				open = maxf(open,.87*jolt)
				lift = .018*jolt
				glance = -.014*_beat(1.52,1.62,1.83,2.07)
			_:
				var beat := fmod(hair_phase,5.674)
				squeeze = smoothstep(3.91,3.967,beat)*(1.0-smoothstep(3.993,4.079,beat))
	if _mouth != null:
		var wide := open>.07
		_mouth.visible = wide
		if wide:
			_mouth.scale = Vector3(.86 + .22*grin+.1*open,1.,maxf(.12,open))
	expression_cell = Desk.frame(_act,_age) if _act!=&"" else (2 if squeeze>.71 else (1 if squeeze>.24 else 0))
	var staged := squeeze>.0001 or not _ears.is_zero_approx() or absf(glance)+absf(lift)+absf(grin)+absf(eye)>.0001
	if staged or _staged:
		for side in 2:
			var direction := 1.0 if side==0 else -1.0
			var root := Vector3(0.355*direction,0.020,1.746)
			var turn := Basis(Vector3.UP,direction*_ears[side]) * Basis(Vector3.RIGHT,-_ears[side]*0.45)
			feature_rig.set_bone_pose(1+side,Transform3D(turn,root-turn*root))
			# Both eyes follow a single fixation point. The small depth
			# correction keeps each inset on its own sloping cheek plane.
			var blink := Basis.from_scale(Vector3(1.0+1.55*squeeze+.83*eye,1.0,1.0-.85*squeeze+.56*eye))
			var mid := Vector3(0.167*direction,-.441,1.434)
			var shift := Vector3(glance,direction*.139*glance-.006*squeeze-.012*eye,.007*grin-.008*eye)
			feature_rig.set_bone_pose(3+side,Transform3D(blink,mid-blink*mid+shift))
			var arch := Vector3(.155*direction,-.431,1.526)
			var raise := lift + direction*brow_difference
			var tilt := Basis(Vector3.UP, direction*raise*3.1)
			feature_rig.set_bone_pose(5+side,Transform3D(tilt,arch-tilt*arch+Vector3(0,-absf(raise)*.29,raise)))
			var smile := Basis(Vector3.UP, -direction*.37*grin)
			var hinge := Vector3(0,-.509,1.286)
			feature_rig.set_bone_pose(7+side,Transform3D(smile,hinge-smile*hinge))
	_staged = staged


# A single borrowed prop rides the glove or, if both hands are occupied,
# the belt. Nothing is spawned into the world or the player's inventory.
func _make_keepsake() -> void:
	if _scrap_mesh == null:
		_scrap_mesh = _turned_prop(6, [
			Vector3(.072,-.052,0),Vector3(.148,-.052,0),Vector3(.174,-.032,0),
			Vector3(.174,.032,0),Vector3(.147,.054,0),Vector3(.091,.054,0),
			Vector3(.072,.035,0),Vector3(.072,-.052,0)],
			["935530","bd7144","ae673f","e49252","ffc885","ae5934","67391f"])
		_parcel_mesh = _turned_prop(12, [
			Vector3(.001,-.173,0),Vector3(.135,-.155,.008),Vector3(.178,-.090,.013),
			Vector3(.158,.023,.018),Vector3(.067,.118,.02),Vector3(.083,.118,0),
			Vector3(.083,.150,0),Vector3(.070,.150,0),Vector3(.109,.216,.031),
			Vector3(.001,.180,0)],
			["70412a","af6031","d18a48","efab58","8e351c","bd3a1e","ef7836","f6bc68","98582e"])
	_keepsake = MeshInstance3D.new()
	_keepsake.name = "PocketProp"
	_keepsake.mesh = _scrap_mesh
	_keepsake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_keepsake.hide()
	axes.add_child(_keepsake)


static func _turned_prop(sides: int, profile: Array, tints: Array) -> ArrayMesh:
	# Low-sided cross sections, with alternate vertices tucked in for pleats.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .63
	st.set_material(mat)
	var ring := PackedVector3Array()
	for layer in profile.size():
		var row: Vector3 = profile[layer]
		var prev := ring
		ring = PackedVector3Array()
		for i in sides:
			var a := TAU*float(i)/sides
			var r := row.x-row.z*(i%2)
			ring.append(Vector3(cos(a)*r,sin(a)*r,row.y))
		if layer==0:
			continue
		var tint := Color(String(tints[layer-1])).srgb_to_linear()
		for i in sides:
			var j := (i+1)%sides
			st.set_color(tint)
			st.set_normal((prev[j]-prev[i]).cross(ring[i]-prev[i]).normalized())
			for vertex in [prev[i],ring[i],prev[j],prev[j],ring[i],ring[j]]:
				st.add_vertex(vertex)
	st.index()
	return st.commit()


func _pose_keepsake(aiming: bool) -> void:
	var prize := _act==&"prize"
	if (not prize and _act!=&"found") or _scoop.is_zero_approx():
		if _keepsake.visible:
			_keepsake.hide()
		return
	var enter := smoothstep(.065,.225,_age) if prize else smoothstep(.205,.35,_age)
	var tuck := smoothstep(.895,1.166,_age) if prize else smoothstep(.608,.838,_age)
	var size := enter * (1.0-tuck)
	if size<.035:
		_keepsake.hide()
		return
	var hand := last_pose[axe_hand_bones[0]]
	var chest := last_pose[chest_bone]
	var pouch := chest*Vector3(.344,-.291,.629)
	var point := hand*Vector3(.54,-.229,.594)
	if aiming:
		# With both gloves occupied the little tied bag stays on the belt.
		point = chest*Vector3(.432,-.305,.608)
		size *= .8
	else:
		point = point.lerp(pouch,tuck)
	var axis := Basis(Vector3.RIGHT,.30 if prize else .89) * Basis(Vector3.BACK,1.22*enter+1.4*tuck)
	_keepsake.transform = Transform3D(axis.scaled(Vector3.ONE*size), point)
	var mesh := _parcel_mesh if prize else _scrap_mesh
	if _keepsake.mesh != mesh:
		_keepsake.mesh = mesh
	_keepsake.show()



func _bind_scarf(part: MeshInstance3D) -> void:
	# Only the free, rear-left end bends. The collar and knot remain on the
	# chest bone and keep their authored vertices in contact with the neck.
	var source := part.mesh
	if not fitted_scarves.has(source):
		var fitted := ArrayMesh.new()
		for surface in source.get_surface_count():
			var arrays := source.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var joints := PackedInt32Array()
			var weights := PackedFloat32Array()
			joints.resize(verts.size() * 4)
			weights.resize(joints.size())
			for i in verts.size():
				var v := verts[i]
				var free := smoothstep(0.33, 0.55, -v.x) * smoothstep(0.16, 0.31, v.y) * (1.0 - smoothstep(1.09, 1.15, v.z))
				joints[i * 4 + 1] = 1
				weights[i * 4] = 1.0 - free
				weights[i * 4 + 1] = free
			arrays[Mesh.ARRAY_BONES] = joints
			arrays[Mesh.ARRAY_WEIGHTS] = weights
			fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			fitted.surface_set_material(surface, source.surface_get_material(surface))
		fitted_scarves[source] = fitted
	part.mesh = fitted_scarves[source]
	scarf_skeleton = Skeleton3D.new()
	part.add_child(scarf_skeleton)
	var skin := Skin.new()
	for joint in ["Collar", "LooseEnd"]:
		skin.add_bind(scarf_skeleton.add_bone(joint), Transform3D.IDENTITY)
	part.skeleton = part.get_path_to(scarf_skeleton)
	part.skin = skin


func _bind_coat_hem(coat: MeshInstance3D) -> void:
	# Preserve the imported surfaces, UVs and vertex colors. Only the cloth
	# below the belt bends; rigid jacket details use the identity bone.
	var original := coat.mesh
	if not fitted_coats.has(original):
		var fitted := ArrayMesh.new()
		for surface in original.get_surface_count():
			var arrays := original.surface_get_arrays(surface)
			var source := original.surface_get_material(surface)
			var is_hem := source.resource_name.begins_with("Jacket |")
			var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices := PackedInt32Array()
			var weights := PackedFloat32Array()
			indices.resize(positions.size() * 4)
			weights.resize(indices.size())
			for i in positions.size():
				var slot := i * 4
				weights[slot] = 1.0
				if is_hem:
					var waist := smoothstep(0.535, 0.651, positions[i].z)
					indices[slot] = 1
					indices[slot + 1] = 2 if positions[i].x > 0.0 else 3
					weights[slot] = waist
					weights[slot + 1] = 1.0 - waist
			arrays[Mesh.ARRAY_BONES] = indices
			arrays[Mesh.ARRAY_WEIGHTS] = weights
			fitted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			fitted.surface_set_material(surface, source)
		fitted_coats[original] = fitted
	coat.mesh = fitted_coats[original]
	coat_skeleton = Skeleton3D.new()
	coat.add_child(coat_skeleton)
	var binding := Skin.new()
	for name_ in ["Chest", "Pelvis", "Thigh.L", "Thigh.R"]:
		var index := coat_skeleton.add_bone(name_)
		binding.add_bind(index, Transform3D.IDENTITY)
	coat.skeleton = coat.get_path_to(coat_skeleton)
	coat.skin = binding


func _pose_coat_hem() -> void:
	var chest_inverse := last_pose[chest_bone].affine_inverse()
	var pelvis := last_pose[coat_drivers[0]]
	coat_skeleton.set_bone_pose(1, chest_inverse * pelvis * coat_bind_offsets[0])
	for side in 2:
		var thigh_id := coat_drivers[side + 1]
		var thigh := last_pose[thigh_id]
		var sign_x := 1.0 if side == 0 else -1.0
		var cuff := Vector3(sign_x * 0.217, 0.009, 0.282)
		var hip := Vector3(sign_x * 0.201, 0.009, 0.575)
		var ankle := last_pose[shin_bones[side]] * cuff
		# At extreme knee flexion the old rigid thigh places the trouser cuff
		# above its own boot. Fit the visible cloth between the planted boot
		# and hip while keeping its authored pose throughout ordinary strides.
		var lift := pelvis.basis.z.dot(thigh * cuff - ankle)
		var correction := smoothstep(0.040, 0.120, lift)
		if correction > 0.0:
			var span := pelvis * hip - ankle
			var up := span.normalized()
			var across := pelvis.basis.x.slide(up).normalized()
			var frame := Basis(across, up.cross(across), span / (hip.z - cuff.z))
			var fitted := Transform3D(frame, ankle - frame * cuff)
			thigh = thigh.interpolate_with(fitted, correction)
			for part in pieces[thigh_id]:
				part.transform = thigh * (part.get_meta("rest") as Transform3D)
		coat_skeleton.set_bone_pose(side + 2, chest_inverse * thigh * coat_bind_offsets[side + 1])


func _finish_surfaces(part: MeshInstance3D, cache: Dictionary) -> void:
	for surface in part.mesh.get_surface_count():
		var source := part.mesh.surface_get_material(surface) as StandardMaterial3D
		if source == null:
			continue
		if not cache.has(source):
			var label := source.resource_name
			var variety := -1
			var roughness := 0.86
			var metalness := 0.0
			if source.metallic >= 0.50:
				variety = 3
				roughness = 0.23 if "磨亮" in label else (0.34 if "刃面" in label else 0.38)
				metalness = 0.68 if "铜" in label else 0.58
			elif "皮革" in label or "靴手套" in label:
				variety = 1
				roughness = 0.59
			elif "橡木" in label or "木纹" in label:
				variety = 2
				roughness = 0.74
			elif "帽" in label or "围巾" in label or "外套" in label or "长裤" in label:
				variety = 0
				roughness = 0.86
			if variety >= 0:
				cache[source] = _gear_material(source.albedo_color, variety, roughness, metalness)
			else:
				cache[source] = source
		if cache[source] != source:
			part.set_surface_override_material(surface, cache[source])


func _gear_material(tint: Color, finish: int, roughness: float, metalness: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GEAR_FINISH
	material.set_shader_parameter("base_tone", tint)
	material.set_shader_parameter("finish", finish)
	material.set_shader_parameter("base_roughness", roughness)
	material.set_shader_parameter("metalness", metalness)
	return material


func animate(delta: float, ground_speed: float, running: float, attack: float, weapon: StringName = &"axe", reload: float = 0.0, airborne: float = 0.0, variation: int = 0, state: StringName = &"idle", travel_yaw := 0.0) -> void:
	if clips.is_empty():
		return
	var moving := smoothstep(0.045, 1.6, ground_speed)
	var previous_gait := gait_weight
	gait_weight = lerpf(gait_weight, moving, 1.0 - exp(-delta * (12.0 if moving > gait_weight else 9.0)))
	jump_weight = lerpf(jump_weight, smoothstep(0.04, 0.42, airborne), 1.0 - exp(-delta * 21.0))
	hit_weight = move_toward(hit_weight, 1.0 if state == &"hurt" else 0.0, delta * (17.0 if state == &"hurt" else 7.5))
	hair_phase += delta
	# Catch the mass of the coat when braking. The feet stay on their baked
	# path, with no extra root offset applied to collision or shadow anchors.
	stride_settle = minf(1.0, stride_settle * exp(-delta * 8.0) + maxf(previous_gait - gait_weight, 0.0) * 1.8)
	run_weight = lerpf(run_weight, running, 1.0 - exp(-delta * 9.0))
	gait = fposmod(gait + delta * ground_speed / lerpf(2.6, 2.23, run_weight), 1.0)
	var walk: Array = clips["walk"]
	var run: Array = clips["run"]
	var idle: Array = clips["idle"][0]
	var swing: Array = clips["attack"]
	var aiming := weapon != &"axe"
	var swing_active := attack >= 0.0 and not aiming
	_performance(delta,moving,attack,reload>0.0 or (aiming and discharge_age<0.18),airborne,state)
	_pose_features()
	stride_yaw = lerp_angle(stride_yaw, travel_yaw if aiming else 0.0, 1.0 - exp(-delta * 17.0))
	var stride_frame := Basis(Vector3.BACK, stride_yaw)
	axes.transform = _strike_base(attack, variation) if swing_active else Transform3D(AXIS.scaled(Vector3.ONE * ACTOR_SCALE), Vector3.ZERO)
	axes.position += Vector3(-hit_weight * 0.051, 0.0, -hit_weight * 0.12)
	var stride := sin(gait * TAU) * gait_weight * (1.0 - jump_weight)
	var pivot := Vector3(0, 0.01, 0.67)
	var shoulder_turn := Basis(Vector3.BACK, stride * lerpf(0.064, 0.126, run_weight) * (1.0 - 0.72 * aim_weight))
	var lean := Basis(Vector3.RIGHT, gait_weight * lerpf(0.035, 0.105, run_weight) + stride_settle * 0.092)
	# At rest the pelvis and feet retain their authored transforms. Rotate the
	# rib cage and head about their own pivots rather than moving the root.
	var rest_weight := (1.0 - gait_weight) * (1.0 - jump_weight) * (1.0 - hit_weight)
	var phase := hair_phase * TAU / 4.0
	var breath := sin(phase)
	var glance := (0.5 - 0.5 * cos(phase)) * cos(phase * 0.5 - 1.23)
	var glance_direction := signf(glance)
	glance *= glance * glance_direction
	var balance := lean * shoulder_turn * Basis(Vector3.BACK, 0.029 * glance * rest_weight) * Basis(Vector3.RIGHT, 0.013 * breath * rest_weight)
	var neck := Vector3(0.0, 0.0, 1.06)
	var look := Basis(Vector3.BACK, 0.156 * glance * rest_weight - 0.043 * stride) * Basis(Vector3.RIGHT, 0.033 * sin(phase - 0.25) * rest_weight - 0.046 * stride_settle)
	look *= Basis(Vector3.UP, 0.049 * glance * rest_weight - 0.026 * stride)
	var recoil := _recoil_weight() if aiming and weapon == discharge_weapon else 0.0
	if recoil != 0.0:
		var heavy := Arsenal.shotgun_grip(weapon)
		# Stock-to-shoulder compression carries through the ribs; the head
		# counter-rotates to hold the sight line while the hips keep stepping.
		balance = Basis(Vector3.RIGHT, (-0.065 if heavy else -0.030) * recoil) * balance
		look = Basis(Vector3.RIGHT, (0.028 if heavy else 0.015) * recoil) * look
	if _act != &"":
		balance = Basis.from_euler(_rib) * balance
		look = Basis.from_euler(_chin) * look
	var head_shift := Transform3D(look, neck - look * neck)
	var chest_shift := Transform3D(balance, pivot - balance * pivot + Vector3(stride * 0.031, 0, -0.038 * stride_settle))
	var tail_root := Vector3(0.0, 0.46, 0.58)
	var swish := sin(phase * (2.0 if bake_idle_loop else 1.5) - 0.68) * rest_weight * 0.155 + 0.065 * sin(gait * TAU - 0.82) * gait_weight
	var flinch := 0.21 * hit_weight + 0.143 * recoil + 0.14 * stride_settle + 0.095 * jump_weight
	var tail_rotation := Basis(Vector3.BACK, swish) * Basis(Vector3.RIGHT, flinch + 0.027 * (1.0 + breath) * rest_weight)
	var flare := Transform3D.IDENTITY
	if not _fluff.is_zero_approx():
		# Swing the tail just outside the hips, rotating about the actual
		# root rather than the centre of its heavy charcoal tip.
		var joint := Vector3(-0.011,0.309,0.601)
		var spread := Basis(Vector3.BACK,_fluff.z) * Basis(Vector3.UP,_fluff.y) * Basis(Vector3.RIGHT,_fluff.x)
		if not swing_active:
			# Puff the rings from the root. The extra length lets the tip
			# clear the backpack in the steep dungeon view.
			var puff := smoothstep(.08,.755,_fluff.x)
			spread = spread.scaled(Vector3.ONE*(1.0 + .44*puff))
		flare = Transform3D(spread,joint-spread*joint)
	for i in pieces.size():
		var pose: Transform3D
		if swing_active:
			pose = _strike_pose(swing, idle, i, attack, variation)
		else:
			var cycle := _sample(walk, gait, i).interpolate_with(_sample(run, gait, i), run_weight)
			pose = (idle[i] as Transform3D).interpolate_with(cycle, gait_weight)
			# Borrow the authored split-leg silhouettes, then tuck toward
			# the apex. Keep foot placement independent of the ground gait.
			var flight_pose := _sample(run, lerpf(0.17, 0.30, airborne), i)
			pose = pose.interpolate_with(flight_pose, jump_weight * 0.88)
			if aiming and leg_hips.has(i):
				# Redirect the swing around each hip, preserving stance width and
				# knee/ankle continuity while the shoulders aim across the stride.
				var hip: Vector3 = leg_hips[i]
				var redirect := Transform3D(stride_frame, hip - stride_frame * hip)
				var rest: Transform3D = idle[i]
				pose = redirect * (pose * rest.affine_inverse()) * redirect.affine_inverse() * rest
			if i == tail_bone:
				pose = pose * Transform3D(tail_rotation, tail_root - tail_rotation * tail_root)
			if upper_body.has(i):
				if i == head_bone:
					pose = head_shift * pose
				elif not aiming and i == axe_hand_bones[0] and not _scoop.is_zero_approx():
					# The strapped tool stays with the right hand. The left
					# hand reaches out, then lands against the belt pouch.
					var anchor := Vector3(.518,-.018,.616)
					var turn := Basis(Vector3.RIGHT, -1.39*_scoop.z) * Basis(Vector3.UP,-_scoop.x)
					pose = Transform3D(turn, anchor-turn*anchor+_scoop) * pose
				pose.origin.z += breath * rest_weight * 0.012
				pose.origin.y += hit_weight * 0.12
				pose = chest_shift * pose
				if not aiming and i == hand_index:
					# Let the elbow absorb the running bounce instead of stretching
					# the sleeve across the full stride. Chest precedes the hands.
					pose = _fit_weapon_hand(pose, last_pose[chest_bone])
		if i == tail_bone and not _fluff.is_zero_approx():
			pose = pose * flare
		if pose_initialized and (not swing_active or attack < 0.22):
			var lag := exp(-delta * (42.0 if swing_active else 31.0))
			if swing_active:
				lag *= 1.0 - smoothstep(0.04, 0.22, attack)
			pose = last_pose[i].interpolate_with(pose, 1.0 - lag)
		last_pose[i] = pose
		for part in pieces[i]:
			part.transform = pose * (part.get_meta("rest") as Transform3D)
	_pose_coat_hem()
	_pose_keepsake(aiming)
	var knot := Vector3(-0.365, 0.245, 1.105)
	var loose_motion := 0.095 * sin(phase - 0.6) * rest_weight + (0.15 + 0.10 * run_weight) * gait_weight * sin(gait * TAU - 0.72)
	if swing_active:
		loose_motion += (0.32 if variation != 1 else 0.23) * sin(clampf((attack - 0.35) / 0.65, 0.0, 1.0) * TAU)
	loose_motion += _lash
	var cloth := Basis(Vector3.BACK, loose_motion) * Basis(Vector3.RIGHT, 0.35 * gait_weight + 0.10 * recoil)
	scarf_skeleton.set_bone_pose(1, Transform3D(cloth, knot - cloth * knot))
	if not aiming:
		_pose_axe_sleeves()
	pose_initialized = true
	if current_weapon != weapon:
		aim_weight = 0.0
		current_weapon = weapon
		if aiming:
			if firearm == null:
				_build_firearm()
			_show_firearm(weapon)
		for part in axe_parts + arms:
			part.visible = not aiming
		for part in gun_arms:
			part.visible = aiming
	if firearm != null:
		firearm.visible = aiming
		if aiming:
			_pose_firearm(weapon, attack, reload, ground_speed, delta)
	discharge_age += delta


func _strike_base(phase: float, variant: int) -> Transform3D:
	# Rotate around the heel of the bracing boot. Cancel its horizontal
	# drift during contact, then release the pivot as the actor stands up.
	var wind := smoothstep(0.0, 0.28, phase) * (1.0 - smoothstep(0.33, 0.50, phase))
	var follow := smoothstep(0.32, 0.63, phase) * (1.0 - smoothstep(0.72, 1.0, phase))
	# All three strikes start from the right hand. Inverting only the root
	# on the quick return made the chest cancel the swing: its edge never
	# crossed the aim line. Keep the planted boot and vary load and release.
	var yaw := deg_to_rad(float([-13.0, -5.0, -20.0][variant]) * wind + float([20.0, 12.0, 27.0][variant]) * follow)
	var base := Basis(Vector3.UP, yaw) * AXIS.scaled(Vector3.ONE * ACTOR_SCALE)
	# Every exported variant steps with Foot.L. Only Foot.R is planted
	# through wind-up; anchoring the raised foot pulls the whole torso back.
	var foot := bracing_foot
	var shift := Vector3.ZERO
	if foot >= 0 and foot < support_feet.size():
		var bone := support_feet[foot]
		var anchor: Vector3 = AXIS.scaled(Vector3.ONE * ACTOR_SCALE) * (clips["idle"][0][bone] * sole_centers[foot])
		var live := _strike_pose(clips["attack"], clips["idle"][0], bone, phase, variant)
		shift = anchor - base * (live * sole_centers[foot])
		shift.y = 0.0
	return Transform3D(base, shift)


func _fit_weapon_hand(pose: Transform3D, chest: Transform3D) -> Transform3D:
	# Soft reach limit keeps the original blade orientation. The VFX socket
	# samples the same transform as the glove and the attached mesh.
	var shoulder := chest * Vector3(-0.301, 0.012, 1.013)
	var offset := pose * Vector3(-0.518, -0.018, 0.616) - shoulder
	var reach := offset.length()
	if reach > 0.50:
		var length := 0.50 + 0.082 * (1.0 - exp(-(reach - 0.50) / 0.082))
		pose.origin += offset * (length / reach - 1.0)
	return pose


func _strike_pose(swing: Array, idle: Array, bone: int, phase: float, variant: int) -> Transform3D:
	var spline := clampf(phase + float([-0.025, 0.009, -0.049][variant]) * sin(PI * phase), 0.0, 1.0)
	var pose := _sample(swing, spline, bone)
	if bone == hand_index:
		pose = _fit_weapon_hand(pose, _sample(swing, spline, chest_bone))
	var compression := smoothstep(0.0, 0.28, phase) * (1.0 - smoothstep(0.36, 0.66, phase))
	var transfer := smoothstep(0.31, 0.60, phase) * (1.0 - smoothstep(0.70, 0.98, phase))
	if upper_body.has(bone) or bone == coat_drivers[0]:
		var pivot := Vector3(0.0, 0.01, 0.65)
		var settle := smoothstep(0.62, 0.78, phase) * (1.0 - smoothstep(0.78, 0.98, phase))
		var shoulder_load := Basis(Vector3.RIGHT, 0.048 * compression + 0.080 * transfer - 0.045 * settle)
		var across := 0.81 if variant == 1 else 1.0
		var weight := Vector3(across * (-0.029 * compression + 0.052 * transfer), 0.025 * compression - 0.045 * transfer, -0.087 * compression - 0.027 * transfer)
		pose = Transform3D(shoulder_load, pivot - shoulder_load * pivot + weight) * pose
	if bone == tail_bone:
		var tail_root := Vector3(0.0, 0.46, 0.58)
		var lash := Basis(Vector3.BACK, 0.215 * compression - 0.24 * transfer) * Basis(Vector3.RIGHT, 0.20 * transfer)
		pose = pose * Transform3D(lash, tail_root - lash * tail_root)
	if phase > 0.73:
		pose = pose.interpolate_with(idle[bone], smoothstep(0.73, 1.0, phase))
	return pose


func blade_points_at(phase: float, variant: int) -> PackedVector3Array:
	var hand := global_transform * _strike_base(phase, variant) * _strike_pose(clips["attack"], clips["idle"][0], hand_index, phase, variant)
	var points := PackedVector3Array()
	for tip in blade:
		points.append(hand * tip)
	points.append(hand * blade_heel)
	return points


func sole_positions() -> PackedVector3Array:
	var soles := PackedVector3Array()
	for i in boots.size():
		var foot := boots[i].global_transform
		var center := foot * boots[i].get_aabb().get_center()
		var low := INF
		for probe in sole_probes[i]:
			low = minf(low, (foot * probe).y)
		center.y = low
		soles.append(center)
	return soles


func _build_axe_sleeves() -> void:
	var sleeves := preload("res://assets/voxel_a1/gun_sleeves.glb").instantiate()
	for side in 2:
		for section in ["UpperSleeve", "ForeSleeve"]:
			var source := sleeves.find_child(section, true, false) as MeshInstance3D
			var part := MeshInstance3D.new()
			part.name = "Axe" + section + ("L" if side == 0 else "R")
			part.mesh = source.mesh
			axes.add_child(part)
			axe_sleeves.append(part)
			arms.append(part)
	sleeves.free()


func _pose_axe_sleeves() -> void:
	# The baked clip rotates the glove about a different pivot from the old
	# rigid sleeve. Attach the two sleeve sections between the actual moving
	# shoulder and the gloved wrist; the blade and hand retain their baked pose.
	var chest := last_pose[chest_bone]
	for side in 2:
		var sign_x := 1.0 if side == 0 else -1.0
		var hand := last_pose[axe_hand_bones[side]]
		var arm := last_pose[axe_arm_bones[side]]
		var shoulder := chest * Vector3(sign_x * 0.301, 0.012, 1.013)
		var wrist := hand * Vector3(sign_x * 0.518, -0.018, 0.616)
		var reach := shoulder.direction_to(wrist)
		var elbow_hint := arm * Vector3(sign_x * 0.535, 0.044, 0.814)
		var bend := (elbow_hint - shoulder).slide(reach)
		# Keep a lateral elbow at full extension instead of flipping across it.
		var pole := (chest.basis * Vector3(sign_x * 0.72, 0.69, 0.0)).slide(reach)
		var elbow_plane := (bend + pole * 0.12).normalized()
		var half_reach := 0.5 * shoulder.distance_to(wrist)
		var bend_height := sqrt(maxf(0.0025, 0.296 * 0.296 - half_reach * half_reach))
		var elbow := shoulder.lerp(wrist, 0.50) + elbow_plane * bend_height
		_fit_axe_sleeve(axe_sleeves[side * 2], shoulder, elbow, chest.basis)
		_fit_axe_sleeve(axe_sleeves[side * 2 + 1], elbow, wrist, hand.basis)


func _fit_axe_sleeve(part: MeshInstance3D, start: Vector3, end: Vector3, frame: Basis) -> void:
	var long_axis := end.direction_to(start)
	# A shortest-arc swing from the cuff's rest axis keeps its painted faces
	# from rolling abruptly when an arm points along the chest's side axis.
	var rest_frame := frame.orthonormalized()
	var sleeve_frame := Basis(Quaternion(rest_frame.z, long_axis)) * rest_frame
	var length := start.distance_to(end) + 0.040
	var fitted := Basis(sleeve_frame.x * 0.94, sleeve_frame.y * 0.94, long_axis * length)
	part.transform = Transform3D(fitted, (start + end) * 0.5)


func _build_firearm() -> void:
	firearm = Node3D.new()
	var chest := axes.find_child("Piece_10", true, false) as MeshInstance3D
	for bone in pieces.size():
		if pieces[bone].has(chest):
			firearm.set_meta("chest_bone", bone)
			break
	add_child(firearm)
	muzzle = Node3D.new()
	muzzle.position = Vector3(0, 0.04, 0.99)
	firearm.add_child(muzzle)
	shell_port = Node3D.new()
	shell_port.position = Vector3(0.12, 0.06, 0.28)
	firearm.add_child(shell_port)
	var sleeves := preload("res://assets/voxel_a1/gun_sleeves.glb").instantiate()
	for side in 2:
		for name_in_asset in ["UpperSleeve","ForeSleeve"]:
			var source := sleeves.find_child(name_in_asset,true,false) as MeshInstance3D
			var segment := MeshInstance3D.new()
			segment.mesh = source.mesh
			segment.scale = Vector3(0.88, 0.90, 1.0)
			add_child(segment)
			gun_arms.append(segment)
		var grip_anchor := MeshInstance3D.new()
		add_child(grip_anchor)
		gun_arms.append(grip_anchor)
		var hand := axes.find_child("Piece_17" if side == 0 else "Piece_18", true, false) as MeshInstance3D
		var glove := MeshInstance3D.new()
		glove.mesh = hand.mesh
		grip_anchor.add_child(glove)
		glove.basis = AXIS.scaled(Vector3.ONE * ACTOR_SCALE * 0.92)
		glove.position = -(glove.basis * glove.get_aabb().get_center())

	sleeves.free()


func _show_firearm(weapon: StringName) -> void:
	if held_model != null:
		held_model.hide()
	var visual := Arsenal.visual_id(weapon)
	if not weapon_models.has(visual):
		var scene := load(ASSETS + String(visual) + ".glb") as PackedScene
		var model := scene.instantiate() as Node3D
		firearm.add_child(model)
		weapon_models[visual] = model
	held_model = weapon_models[visual]
	held_model.show()


func kick_firearm(weapon: StringName) -> void:
	discharge_age = 0.0
	discharge_weapon = weapon


func _recoil_weight() -> float:
	var heavy := Arsenal.shotgun_grip(discharge_weapon)
	var span := 0.34 if heavy else 0.205
	if discharge_age >= span:
		return 0.0
	var t := discharge_age / span
	# A short push, a longer catch in the shoulder, then a slight settling dip.
	return lerpf(0.58, 1.0, smoothstep(0.0, 0.13, t)) * (1.0 - smoothstep(0.15, 0.75, t)) - 0.12 * sin(PI * clampf((t - 0.65) / 0.35, 0.0, 1.0))


func _pose_firearm(weapon: StringName, attack: float, reload: float, speed: float, delta: float) -> void:
	var shotgun := Arsenal.shotgun_grip(weapon)
	var recoil := _recoil_weight() * (0.157 if shotgun else 0.076) if discharge_weapon == weapon else 0.0
	var reload_tilt := sin(clampf(reload / float(Arsenal.profile(weapon).reload), 0.0, 1.0) * PI)
	# Keep both sleeve heads on the coat's clavicle line as the chest moves.
	var bind_axes := Transform3D(AXIS.scaled(Vector3.ONE * ACTOR_SCALE), Vector3.ZERO)
	var chest := axes.transform * last_pose[int(firearm.get_meta("chest_bone"))] * bind_axes.affine_inverse()
	var mounted_scale := Vector3.ONE * 0.81
	var carry_origin := Vector3(-0.10, 0.775, 0.235)
	var carry_angles := Vector3(-0.14, 1.20, 0.0)
	var aim := 0.0
	if attack >= 0.0:
		aim = smoothstep(0.0, 0.30, attack) * (1.0 - smoothstep(0.72, 1.0, attack))
	if discharge_weapon == weapon and discharge_age < 0.38:
		aim = maxf(aim, 1.0 - smoothstep(0.19, 0.38, discharge_age))
	# Do not snap from aim to carry between the active and recovery states.
	# An actual discharge still seats the gun on this exact frame.
	aim_weight = maxf(aim, aim_weight * exp(-delta * 14.0))
	aim = aim_weight
	var angles := carry_angles.lerp(Vector3(-0.065, 0.0, 0.0), aim)
	angles += Vector3(-recoil * 1.20 + reload_tilt * 0.58, -reload_tilt * 0.30, reload_tilt * 0.23)
	var bob := sin(gait * TAU * 2.0) * minf(speed * 0.004, 0.018) * (1.0 - 0.70 * aim)
	var gun_basis := Basis.from_euler(angles)
	# Keep the rear glove in front of the jacket at full recoil and seat
	# the stock against the dominant shoulder, clear of the chest centre.
	var seated := carry_origin.lerp(Vector3(-0.211, 0.787, 0.435 if shotgun else 0.385), aim)
	var setback := recoil * (0.28 if shotgun else 0.45)
	var gun_local := Transform3D(gun_basis.scaled(mounted_scale), seated + Vector3(0, bob, 0) - gun_basis.z * setback)
	firearm.transform = chest * gun_local
	# The carbine has a straight stock wrist. The scattergun's wrapped grip
	# drops behind the breech, so its trigger hand sits farther back and down.
	var trigger_grip := Vector3(-0.045, -0.035, -0.033) if not shotgun else Vector3(-0.047, -0.060, -0.120)
	for side in 2:
		var handed := 1.0 if side == 0 else -1.0
		var sleeve_socket := Vector3(handed * 0.244, 0.830, 0.030)
		var contact := Vector3(0.07, -0.068, 0.31 if shotgun else 0.352) if side == 0 else trigger_grip
		# Two connected sleeves share the reach. Solve in chest space so
		# leaning or strafing cannot leave the upper arm behind the sleeve.
		var palm := gun_local * contact
		var reach := sleeve_socket.direction_to(palm)
		var pole := Vector3(handed * 0.48, -1.0, -0.16).slide(reach).normalized()
		var half_reach := 0.5 * sleeve_socket.distance_to(palm)
		var elbow_offset := sqrt(maxf(0.0016, 0.268 * 0.268 - half_reach * half_reach))
		var shoulder := chest * sleeve_socket
		var elbow := chest * (sleeve_socket.lerp(palm, 0.50) + pole * elbow_offset)
		var grip := firearm.transform * contact
		var upper := gun_arms[side*3]
		var forearm := gun_arms[side*3+1]
		_fit_arm_segment(upper,shoulder,elbow)
		_fit_arm_segment(forearm,elbow,grip)
		var glove := gun_arms[side*3+2]
		glove.position = grip
		glove.basis = firearm.basis.orthonormalized()

func _fit_arm_segment(segment: MeshInstance3D, start: Vector3, finish: Vector3) -> void:
	segment.position = start.lerp(finish,0.5)
	var along := finish.direction_to(start)
	var right := Vector3.RIGHT.slide(along).normalized()
	if right.length_squared() < 0.001:
		right = Vector3.UP.slide(along).normalized()
	segment.basis = Basis(right * 0.88, along.cross(right) * 0.90, along * (start.distance_to(finish) + 0.065))


func _gun_box(parent: Node3D, p: Vector3, size: Vector3, tint: Color, finish := -1, beveled := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	if beveled:
		part.mesh = EnemyArt.voxel_mass("armor")
		part.scale = size
	else:
		var box := BoxMesh.new()
		box.size = size
		part.mesh = box
	if finish >= 0:
		var roughness: float = [0.86, 0.59, 0.77, 0.35][finish]
		part.material_override = _gear_material(tint, finish, roughness, 0.63 if finish == 3 else 0.0)
	else:
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.roughness = 0.78
		part.material_override = material
	part.position = p
	parent.add_child(part)
	return part


func blade_points() -> PackedVector3Array:
	var result := PackedVector3Array()
	var hand := axes.global_transform * last_pose[hand_index]
	for v in blade:
		result.append(hand * v)
	result.append(hand * blade_heel)
	return result


func _sample(frames: Array, phase: float, bone: int) -> Transform3D:
	var fi := clampf(phase, 0.0, 1.0) * float(frames.size() - 1)
	var i := int(fi)
	return (frames[i][bone] as Transform3D).interpolate_with(frames[mini(i + 1, frames.size() - 1)][bone], fi - float(i))


func _decode_frame(frame: Array) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	for v in frame:
		result.append(Transform3D(
			Basis(Vector3(v[0], v[4], v[8]), Vector3(v[1], v[5], v[9]), Vector3(v[2], v[6], v[10])).orthonormalized(),
			Vector3(v[3], v[7], v[11])
		))
	return result
