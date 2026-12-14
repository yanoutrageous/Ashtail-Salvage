extends RefCounted
## Body-only acting. The actor anchor, hit tests and warning clocks belong to combat.

# Lower contours of the two imported belly and tail meshes in pivot space (Y,Z).
# Pitch about the supporting voxel instead of burying the tail when leaning back.
const WIDE := [Vector2(.0155,-.7285),Vector2(.0155,.5115),Vector2(.0465,-.8215),Vector2(.0775,-.8835),Vector2(.0775,.7595),Vector2(.1085,.8215),Vector2(.1705,.9145),Vector2(.2015,-1.0075),Vector2(.3875,1.1315)]
const TALL := [Vector2(.0145,-.4495),Vector2(.0145,.3335),Vector2(.0435,-.5365),Vector2(.0435,.4785),Vector2(.0725,-.5945),Vector2(.0725,.5945),Vector2(.1015,-.6235),Vector2(.2175,.8555),Vector2(.4495,1.0585)]
const WIDE_TAIL := [Vector2(-.1395,-.5115),Vector2(-.1395,-.3565),Vector2(-.1085,-.7285),Vector2(-.1085,-.0155),Vector2(-.0775,-.8215),Vector2(-.0775,.1085),Vector2(-.0465,-.8835),Vector2(-.0465,.1705),Vector2(-.0155,-.9145),Vector2(-.0155,.2015)]
const TALL_TAIL := [Vector2(-.1305,-.5945),Vector2(-.1305,-.2755),Vector2(-.1015,-.7395),Vector2(-.1015,.0145),Vector2(-.0725,-.8265),Vector2(-.0725,.1305),Vector2(-.0435,-.8845),Vector2(-.0145,-.9135),Vector2(-.0145,.1885)]


const Motion := preload("res://scripts/presentation/art24/art24_motion_settings.gd")
const PatrolRig := preload("res://scripts/presentation/voxel_a1/patrol_rig.gd")


static func bind_rank(row: Dictionary, shape: Node3D) -> void:
	var player := row.rank_animation as AnimationPlayer
	var root := player.get_node(player.root_node)
	var motion := player.get_animation(&"attack")
	var rest := {}
	player.seek(0.0, true)
	for track in motion.get_track_count():
		if motion.track_get_type(track) not in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var joint := root.get_node_or_null(motion.track_get_path(track)) as Node3D
		if joint != null:
			rest[joint] = joint.transform
	row.rest_pose = rest
	row.clip_length = motion.length
	row.unit_scale = shape.scale.x
	if row.type in [&"field_rush", &"field_slam"]:
		var pivot := shape.find_child("*Body squash pivot*", true, false) as Node3D
		var tail := shape.find_child("*Paddle tail*", true, false) as Node3D
		var left := shape.find_child("*Paddle L*", true, false) as Node3D
		var right := shape.find_child("*Paddle R*", true, false) as Node3D
		if pivot and tail and left and right:
			row.belly = pivot
			row.tail = tail
			row.tail_home = tail.position
			row.flippers = [left, right]
		return
	var hades: bool = row.type == &"field_hades"
	var first := shape.find_child("*Leg L*" if hades else "*Infantry foot 1*", true, false) as Node3D
	var second := shape.find_child("*Leg R*" if hades else "*Infantry foot -1*", true, false) as Node3D
	if first and second:
		row.boots = [first, second]
		row.fixed_foot = first.transform
	row.spine = shape.find_child("*Chest pivot*" if hades else "*Quilted kit pivot*", true, false)
	if hades:
		row.cloak = shape.find_child("*Basalt mantle*", true, false)
		row.head = shape.find_child("*Head pivot*", true, false)
		row.counter_arm = shape.find_child("*Arm R*", true, false)
		row.carry_arm = shape.find_child("*Arm L*", true, false)
		row.carry_elbow = shape.find_child("*Forearm pivot L*", true, false)
		row.sash = shape.find_child("*Wine-red sash*", true, false)
	else:
		PatrolRig.bind(row, shape)


# No replay of a strike when hurt. Blend the interrupted frame straight back
# toward its first key before combat releases the stun.
static func _recover(row: Dictionary, state: StringName, clock: float) -> void:
	var neutral := 0.0
	# The heavy sweep has a much longer arc than the stun. Crossfade the
	# interrupted pose into the start of the next clip, even on a quick re-aim.
	if row.has("cloak"):
		var rest: Dictionary = row.rest_pose
		if state == &"hurt" and row.get("visible_state") != &"hurt":
			var previous := float(row.get("neutral", 0.0))
			var snapshot := {}
			for joint: Node3D in rest:
				snapshot[joint] = joint.transform.interpolate_with(rest[joint], previous)
			row.interrupted = snapshot
			row.stun_at = clock
			row.stun_drape = Vector2(row.cloak.get_blend_shape_value(0),row.sash.get_blend_shape_value(0)) * (1.0 - previous)
		if row.has("interrupted"):
			var progress := smoothstep(.0,.248,clock - float(row.stun_at))
			if progress >= 1.0 or state == &"active":
				row.erase("interrupted")
			else:
				for joint: Node3D in rest:
					var target: Transform3D = rest[joint] if state == &"hurt" else joint.transform
					joint.transform = (row.interrupted[joint] as Transform3D).interpolate_with(target,progress)
				var drape := Vector2.ZERO if state == &"hurt" else Vector2(row.cloak.get_blend_shape_value(0),row.sash.get_blend_shape_value(0))
				drape = Vector2(row.stun_drape).lerp(drape,progress)
				row.cloak.set_blend_shape_value(0,drape.x)
				row.sash.set_blend_shape_value(0,drape.y)
				row.neutral = 0.0
				return
	if state == &"cooldown":
		var progress := 1.0 - (float(row.clip_length) - float(row.attack_pose_time)) / maxf(.001, float(row.clip_length) - float(row.recovery_origin))
		neutral = smoothstep(.36, .98, progress)
	elif state == &"hurt":
		if row.get("visible_state") != &"hurt":
			row.stun_at = clock
			row.stun_from = float(row.get("neutral", 0.0))
		neutral = lerpf(float(row.stun_from), 1.0, smoothstep(.0, .104, clock - float(row.stun_at)))
	row.neutral = neutral
	if neutral > 0.0:
		var rest: Dictionary = row.rest_pose
		for joint: Node3D in rest:
			joint.transform = joint.transform.interpolate_with(rest[joint], neutral)


# A gait cycle measures actual displacement in model space. Obstacles, hit stop
# and a stationary turn cannot advance the cycle, nor can the initial spawn.
static func _walk(row: Dictionary, travel: bool, delta: float, cycle: float) -> float:
	var anchor := row.node as Node3D
	var now := anchor.position
	var offset := anchor.basis.inverse() * (now - Vector3(row.get("last_step_at", now)))
	row.last_step_at = now
	var distance := Vector2(offset.x, offset.z).length() / float(row.get("unit_scale", 1.0))
	var stepping := travel and distance > .00001 and distance < .48 * cycle
	var phase := float(row.get("step_phase", .26))
	if stepping and delta > .0:
		phase = fposmod(phase + distance / cycle, 1.0)
	row.step_phase = phase
	if row.has("boots") or row.has("boss_legs"):
		if not stepping and row.get("in_stride", false):
			row.stop_age = 0.0
			row.stop_weight = float(row.walking)
		row.stop_age = .24 if stepping else minf(.24, float(row.get("stop_age", .24)) + delta)
		row.in_stride = stepping
	row.walking = lerpf(float(row.get("walking", .0)), 1.0 if stepping else .0, 1.0 - exp(-delta * (26.0 if stepping else 16.0)))
	return phase


# The planted foot retreats at exactly the anchor speed. A short two-foot
# support window leads into toe-off, knee lift and a flatter heel strike.
static func _step(p: float) -> float:
	return .26 - p + smoothstep(.52, 1.0, p)


static func _lift(p: float) -> float:
	return _beat(p, .52, .755, 1.0)



# Fold the airborne leg under the belt first, then lift and set the other
# foot. Simply fading both offsets at once drags the soles as the actor stops.
static func _plant(row: Dictionary, i: int) -> Vector2:
	if row.in_stride:
		return Vector2(float(row.walking), 0)
	if float(row.stop_age) >= .24:
		return Vector2.ZERO
	var first := 0 if float(row.step_phase) >= .5 else 1
	var t := (float(row.stop_age) - (.12 if i != first else .0)) / .12
	var start := float(row.stop_weight)
	return Vector2(1.0 - smoothstep(.0, 1.0, t), .47 * _beat(t, .0, .45, 1.0)) * start


static func _sole(b: Basis, points: Array) -> float:
	var low := INF
	for p: Vector2 in points:
		low = minf(low, b.y.y * p.x + b.z.y * p.y)
	return low


static func _beat(t: float, start: float, peak: float, end: float) -> float:
	if t <= start or t >= end:
		return 0.0
	return smoothstep(start, peak, t) if t < peak else 1.0 - smoothstep(peak, end, t)


static func _flinch(row: Dictionary, clock: float) -> float:
	var age := clock + .16 - float(row.get("hit_until", -1.0))
	var strength := .40 if Motion.reduce_motion_enabled() else 1.0
	return strength * (_beat(age, -.008, .035, .154) - .32 * _beat(age, .154, .21, .35))


static func _since(row: Dictionary, key: String, active: bool, clock: float) -> float:
	if active and not row.get(key, false):
		row[key + "_at"] = clock
	row[key] = active
	return clock - float(row.get(key + "_at", -1.0))


# Preserve the GLB's contact key. The second half of the wind-up gets a held breath.
static func windup(t: float) -> float:
	return t - .15 * _beat(t, .45, .84, 1.0)


static func frog(row: Dictionary, state: StringName, clock: float, delta: float, charge: float) -> void:
	_recover(row, state, clock)
	var pivot := row.belly as Node3D
	var tail := row.tail as Node3D
	var wide: bool = row.type == &"field_slam"
	var hit := _flinch(row, clock)
	var age := _since(row, "launch", state == &"active", clock)
	var brake := _since(row, "braking", state == &"cooldown", clock)
	var phase := _walk(row, state == &"move", delta, 2.27 if wide else 1.97)
	var sway := .30 if Motion.reduce_motion_enabled() else 1.0
	var paddle := sin(TAU * phase) * float(row.walking) * sway
	var push := cos(TAU * phase * 2.0) * float(row.walking) * sway
	var inhale := _beat(charge, .05, .53, .995) + .35 * _beat(charge, .58, .77, .93)
	var spring := _beat(age, .055, .17, .27) - .52 * _beat(age, .27, .32, .44) if wide else _beat(brake, 0, .095, .27) - .42 * _beat(brake, .27, .36, .53)
	var bob := sin(clock * 4.3) * .023 + (.5 * float(row.walking) * sway - .5 * push) * .074
	var puff := inhale * (.115 if wide else .055)
	var squeeze := .15 * hit - .17 * spring - bob
	# AnimationPlayer.seek refreshes the authored pose before this secondary pass.
	pivot.scale *= Vector3(1.0 + puff + squeeze * .52, 1.0 - squeeze, 1.0 + puff * .55 + squeeze * .38)
	pivot.position.x += (.060 if wide else .044) * paddle
	pivot.rotation = Vector3(-.067 * push + pivot.rotation.x * (.90 if wide else .73) - hit * .20 - spring * (.11 if wide else .38), pivot.rotation.y + paddle * .105, 0.0)
	pivot.position.y = -_sole(pivot.basis, WIDE if wide else TALL)
	for i in 2:
		var fin := row.flippers[i] as Node3D
		var side := 1.0 if i == 0 else -1.0
		var flap := _beat(age, .015 * i, .078 + .015 * i, .22 + .015 * i) if wide else spring
		fin.rotation.z += side * (.50 * inhale + .76 * flap + .40 * hit) + paddle * .28
		fin.rotation.x += -.32 * inhale + .21 * flap + .64 * paddle * side - .11 * push
	tail.position = row.tail_home
	tail.rotation = Vector3(tail.rotation.x * .44 - pivot.rotation.x * .70 + .55 * _beat(age, .01, .105, .285) + .29 * hit + .16 * absf(paddle), -.15 * paddle, 0)
	var low := (pivot.transform * tail.position).y + _sole(pivot.basis * tail.basis, WIDE_TAIL if wide else TALL_TAIL)
	if low < 0:
		tail.position.y -= low / pivot.basis.y.y


static func _boots(row: Dictionary, phase: float, cycle: float, hades: bool) -> void:
	for i in 2:
		var plant := _plant(row, i)
		var walk := plant.x
		var boot := row.boots[i] as Node3D
		if not hades:
			if i == 0:
				boot.transform = row.fixed_foot
			else:
				# Only translation is keyed for the lead foot in the GLB.
				boot.basis = Basis.IDENTITY
		var p := fposmod(phase + i * .5, 1.0)
		var up := maxf(_lift(p) * walk, plant.y)
		var dz := _step(p) * cycle * walk
		if hades:
			# Keep the greave connected at the hip with a planted, flat sole.
			var lateral := (-1.0 if i == 0 else 1.0) * .068 * up
			var neutral_z := .25 if i == 0 else -.23
			dz -= neutral_z * walk
			var bottom := 2.265 * boot.basis.y.y
			var gap := maxf(.0, boot.position.y - bottom - .0105)
			var rise := gap + .328 * up
			boot.basis = Basis(boot.basis.x, Vector3(-lateral, boot.position.y - rise, -dz) / 2.265, boot.basis.z)
		else:
			var offset := Vector3(0, -.609, .078)
			var toe := (.31 * _beat(p,.52,.662,.793) - .155 * _beat(p,.793,.91,1.0)) * walk
			var hinge := boot.position + offset
			hinge.z += dz
			hinge.y = maxf(0, hinge.y) + .151 * up + .207 * absf(sin(toe))
			boot.basis = Basis(Vector3.RIGHT, toe)
			boot.position = hinge - boot.basis * offset


static func soldier(row: Dictionary, state: StringName, clock: float, delta: float, tilt: float, bank: float) -> void:
	var chest := row.get("spine") as Node3D
	if not chest:
		return
	_recover(row, state, clock)
	var hades: bool = row.type == &"field_hades"
	var cycle := 3.85 if hades else 1.58
	var phase := _walk(row, state == &"move", delta, cycle)
	var walk := float(row.walking) * (.42 if Motion.reduce_motion_enabled() else 1.0)
	var stride := _step(phase) * walk / .26
	var weight := sin(TAU * phase) * walk
	var lift := (_lift(phase) + _lift(fposmod(phase + .5,1.0))) * walk
	if row.has("boots"):
		_boots(row, phase, cycle, hades)
	var hit := _flinch(row, clock)
	var recovery := _since(row, "straighten", state == &"cooldown", clock)
	var spring := _beat(recovery, 0, .155, .36) - .4 * _beat(recovery, .36, .43, .61)
	var time := float(row.attack_pose_time)
	var wind := _beat(time,.026,.505,.785) * (1.0 - float(row.neutral))
	var reach := _beat(time,.573,.792,1.25) * (1.0 - float(row.neutral))
	var back := 0.0 if Motion.reduce_motion_enabled() else _beat(recovery,.11,.43,.80)
	var breath := sin(clock * (3.6 if hades else 4.38)) * (1.0 - walk) * (1.0 - maxf(wind,reach))
	var speed := 1.0 - exp(-delta * 22.0)
	row.lean = lerpf(float(row.get("lean", 0)), minf(tilt * .70, .019) - spring * .089, speed)
	row.follow_through = lerpf(float(row.get("follow_through", 0.0)), maxf(0.0, tilt), speed)
	chest.position.z += float(row.follow_through) * (.26 if hades else .105)
	if hades:
		var brace := _beat(time,.05,.57,.91) * (1.0 - float(row.neutral))
		if row.has("interrupted"):
			brace = 0.0
		row.brace = lerpf(float(row.get("brace",0.0)),brace,speed)
		brace = float(row.brace)
		var drag := .62 * weight - .38 * stride
		var load_side := .21 * weight + .042 * lift
		chest.position += Vector3(-load_side + .049 * brace, .186 * lift - .085 * walk + .046 * breath - .064 * brace,
			.123 * walk - .182 * hit - .086 * brace)
		chest.rotation += Vector3(minf(.023, float(row.lean) - hit * .22), -.145 * stride, .068 * weight + .25 * bank - .063 * hit)
		(row.head as Node3D).rotation += Vector3(-.102 * lift - .118 * hit + .069 * spring - .071 * brace, .13 * stride, -.104 * weight - .052 * spring)
		(row.counter_arm as Node3D).rotation += Vector3(-.375 * stride + .094 * weight - .212 * hit + .145 * spring, .13 * drag, .093 * lift)
		var arm := row.carry_arm as Node3D
		arm.rotation += Vector3(.185 * stride - .124 * walk - .088 * lift - .127 * hit, -.103 * drag, -.088 * walk - .08 * brace)
		(row.carry_elbow as Node3D).rotation.x += -.174 * lift - .126 * drag - .10 * brace + .092 * spring
		var grip := row.bident as Node3D
		grip.basis = grip.basis.rotated(Vector3.FORWARD, .102 * drag + .046 * spring - .13 * hit)
		_drape(row, walk, drag, lift, brace, hit, spring)
	else:
		chest.position += Vector3(.057 * weight + .064 * wind - .06 * reach,
			.094 * lift - .060 * walk + .016 * breath - .076 * wind - .042 * hit + .027 * back,
			.036 * walk - .071 * wind + .054 * reach - .091 * hit)
		chest.rotation += Vector3(float(row.lean) + .056 * walk - .204 * hit + .036 * back,
			.112 * stride - .097 * wind + .073 * reach, -.085 * weight - .093 * wind + .09 * hit)
		if row.has("patrol"):
			PatrolRig.pose(row,stride,weight,lift,wind,reach,back,hit,breath)


# The GLB stores the sweep as a blend shape. The cape and sash catch the
# weight change at different moments, then hang from the same shoulder seam.
static func _drape(row: Dictionary, walk: float, drag: float, lift: float, brace: float, hit: float, spring: float) -> void:
	var cloak := row.cloak as MeshInstance3D
	var sash := row.sash as MeshInstance3D
	var chest := row.spine as Node3D
	var body := chest.basis
	var authored := 1.0 - float(row.neutral)
	var billow := clampf(cloak.get_blend_shape_value(0) * authored + .23 * walk - .18 * drag + .11 * lift + .12 * brace + .13 * hit, .0, 1.0)
	cloak.set_blend_shape_value(0,billow)
	sash.set_blend_shape_value(0,clampf(sash.get_blend_shape_value(0) * authored + .24 * walk + .23 * drag + .13 * spring + .10 * hit, .0, 1.0))
	var hang := Vector3(-.104 * drag - .052 * hit,1.0,.097 * walk + .041 * lift + .064 * hit + .045 * brace)
	var low := chest.position.y + 1.1565 * body.y.y - 3.4525 * (body * hang).y - 1.413 * absf(body.x.y) - maxf(.918 * body.z.y,.0)
	hang.y -= clampf(-low / (3.4525 * body.y.y),0.0,.28)
	cloak.basis = Basis(Vector3.RIGHT,hang,Vector3.BACK)
	cloak.position = (Vector3.UP - hang) * 1.1565


static func play(row: Dictionary, clock: float, delta: float, wind: float, intent: float, travel: bool, striking: bool) -> void:
	var body := row.body as Node3D
	var age := _since(row, "launch", striking, clock)
	var hit := _flinch(row, clock)
	var kick := _beat(age, -.01, .065, .195)
	var settle := _beat(age, .13, .235, .36) - .44 * _beat(age, .36, .428, .56)
	var gait := float(row.gait)
	var follow := 1.0 - exp(-delta * 28.0)
	row.wind = lerpf(float(row.get("wind", 0)), wind, follow)
	var hold := float(row.wind)
	match row.type:
		&"slime", &"slimeling":
			# A sneeze: crouch, eyes squeezed shut, pop, then two diminishing ripples.
			var cycle := .72 if row.type == &"slimeling" else 1.29
			var phase := TAU * _walk(row, travel, delta, cycle)
			var crawl := float(row.walking) * (.35 if Motion.reduce_motion_enabled() else 1.0)
			var wobble := lerpf(.041 * sin(gait), -.162 * cos(phase * 2.0), crawl)
			var stretch := 1.0 + wobble * (1.0 - hold) - .36 * hold + .50 * kick - .24 * settle - .31 * hit
			stretch = clampf(stretch, .54, 1.55)
			var spread := 1.0 / sqrt(stretch)
			# Shear the upper gel and leave its footprint planted.
			var lean := .123 * sin(2.0 * phase - .57) * crawl + .44 * kick - .18 * hold - .16 * settle - .29 * hit
			body.basis = Basis(Vector3.RIGHT * spread, Vector3(lerpf(.06 * sin(gait), .21 * sin(phase), crawl) + .1 * hit, stretch, lean), Vector3.BACK * spread)
			var height := float(row.gel_scale)
			body.position.y = .01 * height * stretch
			for i in 2:
				var eye := row.energy_parts[i] as Node3D
				eye.scale.y = .108 * maxf(.17, 1.0 - .80 * hold + .55 * kick - .73 * hit)
			(row.gel_mouth as Node3D).scale.y = .048 * (1.0 + kick * 1.25 - hold * .47)
			(row.sprout as Node3D).rotation = Vector3(.15 + hold * .52 - kick * .96 + settle * .56, 0, lerpf(.24 * sin(gait + 1.0), -.52 * sin(phase - .55), crawl) - .65 * hit)
		&"bat":
			# Fold, clap, stall. One ear catches up after the other.
			var phase := fposmod(float(row.get("wing_phase", 0)) + delta * (14.0 + 10.0 * hold + 14.0 * maxf(0, settle)), TAU)
			row.wing_phase = phase
			var flap := (sin(phase) + .15 * sin(2.0 * phase + .66)) * (.66 - .49 * hold) * (1.0 - kick) + .51 * hold - .85 * kick
			for i in 2:
				var sign_value := -1.0 if i == 0 else 1.0
				(row.wings[i] as Node3D).rotation = Vector3(.18 + kick * .45, sign_value * (.23 + .75 * hold - .54 * kick + .26 * hit), sign_value * flap + hit * .49)
				(row.ears[i] as Node3D).rotation.z = -sign_value * (.31 + hold * .45 + .72 * _beat(age, .035*i, .09+.035*i, .28)) + hit * .57
			body.rotation = Vector3(-.22 * hold + .35 * kick - .33 * hit, 0, .12 * sin(gait) + .36 * hit - .17 * settle)
			body.position = Vector3(0, .045 * cos(phase) + .11 * hold - .105 * kick + .06 * settle, .14 * kick - .08 * hold - .14 * hit)
		&"drone", &"reel":
			var drive := row.get("rotor", row.get("winch")) as Node3D
			if row.type == &"drone":
				drive.rotation.y = fposmod(drive.rotation.y + delta * lerpf(5.0, 21.0, intent), TAU)
			else:
				drive.rotation.x = fposmod(drive.rotation.x + delta * lerpf(1.1, 23.0, intent), TAU)
			var cable: bool = row.type == &"reel"
			var coast := .147 if travel and not Motion.reduce_motion_enabled() else .031
			var bank := .33 * kick - .225 * settle + .36 * hit + coast * sin(gait * .56) * (-.7 if cable else 1.0)
			body.rotation = Vector3((-.153 if cable else .115) * hold + coast * .61 - .18 * kick - .18 * hit + .095 * settle, 0, bank + .052 * sin(gait))
			body.position = Vector3(.08 * bank, (-.12 if cable else .068) * hold - .06 * kick + .07 * settle, .07 * hold - .12 * kick - .08 * hit)
		&"ironback":
			# The turnstile guard walks like a loaded forklift. Keep the feet on
			# the floor while the furnace and the lagging arm shift their weight.
			var phase := _walk(row, travel, delta, 1.49)
			var roll := sin(TAU * phase) * float(row.walking) * (.3 if Motion.reduce_motion_enabled() else 1.0)
			var stride := _step(phase) / .26 * float(row.walking)
			var rise := (_lift(phase) + _lift(fposmod(phase + .5,1.0))) * float(row.walking)
			body.position = Vector3(-.088 * roll, .069 * rise + .03 * hold - .064 * kick, -.083 * hold + .088 * kick - .087 * hit)
			body.rotation = Vector3(-.118 * hold + .119 * kick - .137 * hit, -.136 * stride + .145 * hold, .083 * roll - .072 * hit)
			for i in 2:
				var arm := row.boss_fists[i] as Node3D
				var reach := smoothstep(.16 * i, .83, wind)
				var side := -1.0 if i == 0 else 1.0
				var lift := -1.50 * reach + .68 * kick + .15 * intent - .18 * settle - .28 * hit
				arm.rotation.x = lerpf(arm.rotation.x, lift - side * .27 * stride, follow)
				arm.rotation.z = side * (.17 * hold + .11 * hit + .066 * rise)
				arm.position.y = 1.0 - .085 * kick + .07 * settle
				var boot := row.boss_legs[i] as Node3D
				var p := fposmod(phase + .5 * i, 1.0)
				var plant := _plant(row, i)
				boot.position.y = .1 + .126 * maxf(_lift(p) * plant.x, plant.y)
				boot.position.z = .095 + 1.49 * _step(p) * plant.x
		&"pylon", &"magnet":
			body.scale.y = 1.0 - .13 * hold + .16 * kick - .071 * settle - .10 * hit
			if row.type == &"pylon":
				for i in row.emitters.size():
					var port := (row.emitters[i] as Node3D).get_parent() as Node3D
					var click := _beat(hold, .06 + i * .13,.21 + i * .13,.51 + i * .13)
					port.position.y = .12 * hold - .048 * kick + .06 * settle + .059 * click
					port.rotation.x = -.17 * click + .10 * kick
			else:
				var phase := _walk(row, travel, delta, TAU * .122)
				for wheel: Node3D in row.rollers:
					wheel.position.y = .122 / body.scale.y
					wheel.basis = Basis.from_scale(Vector3(1, 1.0 / body.scale.y, 1)) * Basis(Vector3.RIGHT, TAU * phase)
				for i in 2:
					var jaw := row.jaws[i] as Node3D
					var side := 1.0 if i == 0 else -1.0
					jaw.rotation.y = side * (.31 * hold - .21 * kick + .12 * settle + .16 * hit)
					jaw.rotation.x = -.19 * hold + .22 * kick + .088 * sin(gait + PI * i) * float(row.walking)
