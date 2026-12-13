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
	_build_axe_sleeves()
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
	gait_weight = lerpf(gait_weight, moving, 1.0 - exp(-delta * (12.0 if moving > gait_weight else 9.0)))
	jump_weight = lerpf(jump_weight, smoothstep(0.04, 0.42, airborne), 1.0 - exp(-delta * 21.0))
	hit_weight = move_toward(hit_weight, 1.0 if state == &"hurt" else 0.0, delta * (17.0 if state == &"hurt" else 7.5))
	hair_phase += delta
	run_weight = lerpf(run_weight, running, 1.0 - exp(-delta * 9.0))
	gait = fposmod(gait + delta * ground_speed / lerpf(2.6, 2.23, run_weight), 1.0)
	var walk: Array = clips["walk"]
	var run: Array = clips["run"]
	var idle: Array = clips["idle"][0]
	var swing: Array = clips["attack"]
	var aiming := weapon != &"axe"
	var swing_active := attack >= 0.0 and not aiming
	stride_yaw = lerp_angle(stride_yaw, travel_yaw if aiming else 0.0, 1.0 - exp(-delta * 17.0))
	var stride_frame := Basis(Vector3.BACK, stride_yaw)
	axes.transform = _strike_base(attack, variation) if swing_active else Transform3D(AXIS.scaled(Vector3.ONE * ACTOR_SCALE), Vector3.ZERO)
	axes.position += Vector3(-hit_weight * 0.051, 0.0, -hit_weight * 0.12)
	var stride := sin(gait * TAU) * gait_weight * (1.0 - jump_weight)
	var pivot := Vector3(0, 0.01, 0.67)
	var shoulder_turn := Basis(Vector3.BACK, stride * lerpf(0.052, 0.096, run_weight))
	var lean := Basis(Vector3.RIGHT, gait_weight * lerpf(0.025, 0.074, run_weight))
	# At rest the pelvis and feet retain their authored transforms. Rotate the
	# rib cage and head about their own pivots rather than moving the root.
	var rest_weight := (1.0 - gait_weight) * (1.0 - jump_weight) * (1.0 - hit_weight)
	var phase := hair_phase * TAU / 4.0
	var breath := sin(phase)
	var glance := (0.5 - 0.5 * cos(phase))
	glance *= glance
	var balance := lean * shoulder_turn * Basis(Vector3.BACK, 0.029 * glance * rest_weight) * Basis(Vector3.RIGHT, 0.013 * breath * rest_weight)
	var neck := Vector3(0.0, 0.0, 1.06)
	var look := Basis(Vector3.BACK, 0.116 * glance * rest_weight) * Basis(Vector3.RIGHT, 0.028 * sin(phase - 0.25) * rest_weight)
	var recoil := _recoil_weight() if aiming and weapon == discharge_weapon else 0.0
	if recoil != 0.0:
		var heavy := Arsenal.shotgun_grip(weapon)
		# Stock-to-shoulder compression carries through the ribs; the head
		# counter-rotates to hold the sight line while the hips keep stepping.
		balance = Basis(Vector3.RIGHT, (-0.065 if heavy else -0.030) * recoil) * balance
		look = Basis(Vector3.RIGHT, (0.028 if heavy else 0.015) * recoil) * look
	var head_shift := Transform3D(look, neck - look * neck)
	var chest_shift := Transform3D(balance, pivot - balance * pivot + Vector3(stride * 0.021, 0, 0))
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
			if upper_body.has(i):
				if i == head_bone:
					pose = head_shift * pose
				pose.origin.z += breath * rest_weight * 0.012
				pose.origin.y += hit_weight * 0.12
				pose = chest_shift * pose
		if pose_initialized and (not swing_active or attack < 0.18):
			pose = last_pose[i].interpolate_with(pose, 1.0 - exp(-delta * (51.0 if attack >= 0.0 else 28.0)))
		last_pose[i] = pose
		for part in pieces[i]:
			part.transform = pose * (part.get_meta("rest") as Transform3D)
	_pose_coat_hem()
	var knot := Vector3(-0.365, 0.245, 1.105)
	var loose_motion := 0.095 * sin(phase - 0.6) * rest_weight + (0.15 + 0.10 * run_weight) * gait_weight * sin(gait * TAU - 0.72)
	if swing_active:
		loose_motion += (0.32 if variation != 1 else -0.32) * sin(clampf((attack - 0.35) / 0.65, 0.0, 1.0) * TAU)
	var cloth := Basis(Vector3.BACK, loose_motion) * Basis(Vector3.RIGHT, 0.35 * gait_weight + 0.10 * recoil)
	scarf_skeleton.set_bone_pose(1, Transform3D(cloth, knot - cloth * knot))
	if not aiming:
		_pose_axe_sleeves()
	pose_initialized = true
	if current_weapon != weapon:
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
			_pose_firearm(weapon, attack, reload, ground_speed)
	discharge_age += delta


func _strike_base(phase: float, variant: int) -> Transform3D:
	# Rotate around the heel of the bracing boot. Cancel its horizontal
	# drift during contact, then release the pivot as the actor stands up.
	var wind := smoothstep(0.0, 0.28, phase) * (1.0 - smoothstep(0.33, 0.50, phase))
	var follow := smoothstep(0.32, 0.63, phase) * (1.0 - smoothstep(0.72, 1.0, phase))
	var yaw := deg_to_rad(float([-13.0, 14.0, -21.0][variant]) * wind + float([19.0, -17.0, 27.0][variant]) * follow)
	var base := Basis(Vector3.UP, yaw) * AXIS.scaled(Vector3.ONE * ACTOR_SCALE)
	var foot := 1 if variant == 1 else 0
	var shift := Vector3.ZERO
	if foot < support_feet.size():
		var bone := support_feet[foot]
		var anchor: Vector3 = AXIS.scaled(Vector3.ONE * ACTOR_SCALE) * (clips["idle"][0][bone] * sole_centers[foot])
		var live := _strike_pose(clips["attack"], clips["idle"][0], bone, phase, variant)
		shift = anchor - base * (live * sole_centers[foot])
		shift.y = 0.0
		shift *= smoothstep(0.0, 0.18, phase) * (1.0 - smoothstep(0.76, 1.0, phase))
	return Transform3D(base, shift)


func _strike_pose(swing: Array, idle: Array, bone: int, phase: float, variant: int) -> Transform3D:
	var spline := clampf(phase + float([-0.025, 0.055, -0.066][variant]) * sin(PI * phase), 0.0, 1.0)
	var pose := _sample(swing, spline, bone)
	var compression := smoothstep(0.0, 0.28, phase) * (1.0 - smoothstep(0.36, 0.66, phase))
	var transfer := smoothstep(0.31, 0.60, phase) * (1.0 - smoothstep(0.70, 0.98, phase))
	if upper_body.has(bone) or bone == coat_drivers[0]:
		var pivot := Vector3(0.0, 0.01, 0.65)
		var shoulder_load := Basis(Vector3.RIGHT, 0.085 * compression - 0.055 * transfer)
		var across := -1.0 if variant == 1 else 1.0
		var weight := Vector3(across * (-0.029 * compression + 0.052 * transfer), 0.025 * compression - 0.045 * transfer, -0.087 * compression - 0.027 * transfer)
		pose = Transform3D(shoulder_load, pivot - shoulder_load * pivot + weight) * pose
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
		var bend_height := sqrt(maxf(0.0016, 0.26 * 0.26 - half_reach * half_reach))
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


func _pose_firearm(weapon: StringName, attack: float, reload: float, speed: float) -> void:
	var shotgun := Arsenal.shotgun_grip(weapon)
	var recoil := _recoil_weight() * (0.157 if shotgun else 0.076) if discharge_weapon == weapon else 0.0
	var reload_tilt := sin(clampf(reload / float(Arsenal.profile(weapon).reload), 0.0, 1.0) * PI)
	# Keep both sleeve heads on the coat's clavicle line as the chest moves.
	var bind_axes := Transform3D(AXIS.scaled(Vector3.ONE * ACTOR_SCALE), Vector3.ZERO)
	var chest := axes.transform * last_pose[int(firearm.get_meta("chest_bone"))] * bind_axes.affine_inverse()
	var mounted_scale := Vector3.ONE * 0.81
	var carry_origin := Vector3(-0.10, 0.775, 0.235)
	var carry_angles := Vector3(-0.14, 1.20, 0.0)
	var presentation := Transform3D(Basis.from_euler(carry_angles).scaled(mounted_scale), carry_origin)
	var aim := 0.0
	if attack >= 0.0:
		aim = smoothstep(0.0, 0.30, attack) * (1.0 - smoothstep(0.72, 1.0, attack))
	if discharge_weapon == weapon and discharge_age < 0.38:
		aim = maxf(aim, 1.0 - smoothstep(0.19, 0.38, discharge_age))
	var angles := carry_angles.lerp(Vector3(-0.065, 0.0, 0.0), aim)
	angles += Vector3(-recoil * 1.20 + reload_tilt * 0.58, -reload_tilt * 0.30, reload_tilt * 0.23)
	var bob := sin(gait * TAU * 2.0) * minf(speed * 0.004, 0.018) * (1.0 - 0.70 * aim)
	var gun_basis := Basis.from_euler(angles)
	var gun_local := Transform3D(gun_basis.scaled(mounted_scale), carry_origin + Vector3(0, bob, 0) - gun_basis.z * recoil)
	firearm.transform = chest * gun_local
	# The carbine has a straight stock wrist. The scattergun's wrapped grip
	# drops behind the breech, so its trigger hand sits farther back and down.
	var trigger_grip := Vector3(-0.045, -0.035, -0.033) if not shotgun else Vector3(-0.047, -0.060, -0.120)
	for side in 2:
		var handed := 1.0 if side == 0 else -1.0
		var sleeve_socket := Vector3(handed * 0.244, 0.830, 0.030)
		var contact := Vector3(0.07, -0.068, 0.49) if side == 0 else trigger_grip
		var hand_shift := gun_local * contact - presentation * contact
		# Keep the upper sleeve at a fixed length. The elbow follows the stock
		# and fore-end independently during recoil and loading.
		var down_arm := Vector3(handed * 0.064, -0.192, 0.157)
		var elbow_vector := (down_arm + hand_shift * 0.49).normalized() * down_arm.length()
		var shoulder := chest * sleeve_socket
		var elbow := chest * (sleeve_socket + elbow_vector)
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
