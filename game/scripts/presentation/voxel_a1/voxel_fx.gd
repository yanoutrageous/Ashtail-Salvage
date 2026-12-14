extends Node3D
## A trail section is a diamond cross-section following the real blade in world space.

const WeaponInk := preload("res://scripts/presentation/voxel_a1/weapon_ink.gd")
const DRYBRUSH := preload("res://assets/voxel_a1/weapon_ink/axe_drybrush.png")
var ink: WeaponInk

const TTL := 0.19
const SECTIONS := 19
const BLADE_PAINT := """
shader_type canvas_item;
varying vec4 ribbon_color;
void vertex() {
	ribbon_color = COLOR;
}
void fragment() {
	float ink = texture(TEXTURE, UV).a;
	float shape = smoothstep(0.01, 0.29, UV.y) * (1.0 - smoothstep(0.67, 0.99, UV.y));
	float tooth = sin(42.0*UV.x+8.0*UV.y)*0.045+sin(15.0*UV.x-9.0*UV.y)*0.058;
	float tear = smoothstep(0.24,0.81,UV.y) * (1.0-UV.x);
	shape *= smoothstep(0.04,0.34,ink + tooth - 0.36*tear);
	float grain = ink * ink;
	float leading_edge = smoothstep(0.30, 0.67, UV.x);
	float interrupted_paint = mix(smoothstep(0.19, 0.75, ink), 0.83, leading_edge * 0.76);
	float inner_falloff = mix(0.50, 1.0, smoothstep(0.10, 0.64, UV.y));
	COLOR = vec4(ribbon_color.rgb * (0.63 + 0.36 * grain + 0.13 * leading_edge),
		ribbon_color.a * shape * inner_falloff * interrupted_paint);
}
"""
var crop_center := Vector3.ZERO
var draw_radius := 0.0
var clock := 0.0
var samples: Array[Dictionary] = []
var blade_canvas: Array[MeshInstance2D] = []
var blade_projection_y := Vector3.ZERO
var blade_pixels := 1.0
var has_particles := false
var batchable := true
var flat_particles: Node2D
var flat_meshes: Dictionary = {}
var flat_parts: Array[Dictionary] = []
var trails: Array[MeshInstance3D] = []
var pools: Dictionary = {}
var rng := RandomNumberGenerator.new()
var flash: OmniLight3D
var flash_until := -1.0
# The shared service owns the low attack body, contact and player hurt.
# Pre-rendered layers add movement, material and short mine reflections.
const FOLEY := {
	&"clockwarn": [preload("res://assets/audio/gray_foley/clockwarn.wav"), -16.4],
	&"coilwarn": [preload("res://assets/audio/gray_foley/coilwarn.wav"), -16.5],
	&"flick": [preload("res://assets/audio/gray_foley/flick.wav"), -16.0],
	&"switchbank": [preload("res://assets/audio/gray_foley/switchbank.wav"), -12.6],
	&"slipgear": [preload("res://assets/audio/gray_foley/slipgear.wav"), -13.0],
	&"soda": [preload("res://assets/audio/gray_foley/soda.wav"), -13.9],
	&"hiss": [preload("res://assets/audio/gray_foley/hiss.wav"), -16.9],
	&"timecard": [preload("res://assets/audio/gray_foley/timecard.wav"), -10.5],
	&"swish0": [preload("res://assets/audio/gray_foley/swish0.wav"), -11.5],
	&"swish1": [preload("res://assets/audio/gray_foley/swish1.wav"), -12.0],
	&"swish2": [preload("res://assets/audio/gray_foley/swish2.wav"), -11.25],
	&"hit": [preload("res://assets/audio/gray_foley/hit.wav"), -9.5],
	&"metal_hit": [preload("res://assets/audio/gray_foley/metal_hit.wav"), -10.0],
	&"gel_hit": [preload("res://assets/audio/gray_foley/gel_hit.wav"), -9.0],
	&"puff": [preload("res://assets/audio/gray_foley/puff.wav"), -10.0],
	&"puff_b": [preload("res://assets/audio/gray_foley/puff_b.wav"), -10.0],
	&"puff_c": [preload("res://assets/audio/gray_foley/puff_c.wav"), -10.0],
	&"wall": [preload("res://assets/audio/gray_foley/wall.wav"), -16.0],
	&"rifle": [preload("res://assets/audio/gray_foley/rifle.wav"), -11.0],
	&"scatter": [preload("res://assets/audio/gray_foley/scatter.wav"), -10.5],
	&"pierce": [preload("res://assets/audio/gray_foley/pierce.wav"), -11.0],
	&"volley": [preload("res://assets/audio/gray_foley/volley.wav"), -11.0],
	&"flop": [preload("res://assets/audio/gray_foley/flop.wav"), -10.0],
	&"slam": [preload("res://assets/audio/gray_foley/slam.wav"), -10.0],
	&"bat": [preload("res://assets/audio/gray_foley/bat.wav"), -13.0],
	&"beam": [preload("res://assets/audio/gray_foley/beam.wav"), -15.0],
	&"surge": [preload("res://assets/audio/gray_foley/surge.wav"), -13.0],
	&"winch": [preload("res://assets/audio/gray_foley/winch.wav"), -15.5],
	&"relay": [preload("res://assets/audio/gray_foley/relay.wav"), -16.5],
	&"inflate": [preload("res://assets/audio/gray_foley/inflate.wav"), -14.75],
	&"rush": [preload("res://assets/audio/gray_foley/rush.wav"), -12.0],
	&"lance": [preload("res://assets/audio/gray_foley/lance.wav"), -12.0],
	&"furnace": [preload("res://assets/audio/gray_foley/furnace.wav"), -9.75],
	&"step0": [preload("res://assets/audio/gray_foley/step0.wav"), -22.0],
	&"step1": [preload("res://assets/audio/gray_foley/step1.wav"), -22.0],
	&"land": [preload("res://assets/audio/gray_foley/land.wav"), -15.0],
	&"stash": [preload("res://assets/audio/gray_foley/stash.wav"), -11.0],
	&"wake": [preload("res://assets/audio/gray_foley/wake.wav"), -14.0],
	&"chest": [preload("res://assets/audio/gray_foley/chest.wav"), -14.0],
}
const PITCH_STEPS := [1.0, 0.952, 1.032, 0.978, 1.057]
const GAIN_STEPS := [0.0, -0.65, -0.1, -0.85, -0.55]
const SWISHES := [&"swish0", &"swish1", &"swish2"]
const COMMENTS := {
	&"wake": preload("res://assets/audio/gray_foley/gray_wake.wav"),
	&"watch": preload("res://assets/audio/gray_foley/gray_watch.wav"),
	&"full": preload("res://assets/audio/gray_foley/gray_full.wav"),
	&"mine": preload("res://assets/audio/gray_foley/gray_mine.wav"),
	&"home": preload("res://assets/audio/gray_foley/gray_home.wav"),
	&"rest": preload("res://assets/audio/gray_foley/gray_rest.wav"),
	&"shift": preload("res://assets/audio/gray_foley/gray_shift.wav"),
	&"tail": preload("res://assets/audio/gray_foley/gray_tail.wav"),
	&"found": preload("res://assets/audio/gray_foley/gray_found.wav"),
	&"prize": preload("res://assets/audio/gray_foley/gray_prize.wav"),
	&"spring": preload("res://assets/audio/gray_foley/gray_soft2.wav"),
	&"hurt": preload("res://assets/audio/gray_foley/gray_hurt1.wav"),
	&"pack": preload("res://assets/audio/gray_foley/gray_multi.wav"),
	&"carry": preload("res://assets/audio/gray_foley/gray_group.wav"),
}
const Desk := preload("res://scripts/presentation/voxel_a1/reaction_desk.gd")
var reaction := AudioStreamPlayer.new()
var voice_key := &""
var voice_tile := &""
var voice_age := 0.0
var voice_started := 0.0
var reply_after := 0.0
var reply_kind := &""
var quiet_until := -1.0
var said_until := {}
var pack_variant := false
var hurt_variant := false
var look_at_watch := false
var talk_allowed := true
var _speech_fade := 0.0
const VOICE_DB := -5.4
var elastic_index := 0
var voices: Array[AudioStreamPlayer] = []
var last_cue: Dictionary = {}
var play_index: Dictionary = {}
var next_foot := false
var trail_style := 0

const TRAIL_EMBERS := [Color("#9e3a21"), Color("#a75325"), Color("#8b322b")]
const TRAIL_EDGES := [Color("#ffae36"), Color("#ffce55"), Color("#ff9150")]
const TRAIL_CORNERS := [0.66, 1.0, 0.44, 0.28]
var trail_sections: Array[Vector4] = []


func build() -> void:
	rng.seed = 71923
	for i in SECTIONS:
		var along := float(i) / float(SECTIONS - 1)
		var taper := pow(maxf(0.0, sin(PI * along)), 0.73)
		var width := (0.014 + 0.71 * taper) * (1.0 + 0.16 * sin(i * 2.8) + 0.08 * cos(i * 1.51))
		trail_sections.append(Vector4(along, taper, width, smoothstep(0.14, 0.72, along)))
	_build_contacts()
	var tint := _material(Color.WHITE)
	tint.vertex_color_use_as_albedo = true
	for _i in 2:
		var layer := MeshInstance3D.new()
		layer.mesh = _trail_mesh()
		layer.hide()
		var layer_tint := tint.duplicate() as StandardMaterial3D
		layer_tint.render_priority = _i - 1
		if _i == 0:
			layer_tint.albedo_texture = DRYBRUSH
		layer.material_override = layer_tint
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(layer)
		trails.append(layer)
	var voxel := BoxMesh.new()
	var shard := _wedge()
	for spec in [["stone", 46, voxel], ["shell", 8, voxel], ["spark", 32, shard], ["wind", 20, shard], ["beam", 12, voxel], ["smoke", 16, voxel]]:
		var pool: Array[Dictionary] = []
		for _i in int(spec[1]):
			var n := MeshInstance3D.new()
			n.mesh = spec[2]
			var material := _material(Color.WHITE)
			if spec[0] == "shell":
				material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
				material.metallic = 0.64
				material.roughness = 0.35
			n.material_override = material
			n.visible = false
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(n)
			pool.append({"node": n})
		pools[spec[0]] = pool
		var arrays: Array = spec[2].get_mesh_arrays() if spec[2] is PrimitiveMesh else spec[2].surface_get_arrays(0)
		flat_meshes[spec[0]] = [arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX]]
	flash = OmniLight3D.new()
	flash.light_color = Color("#ffbe73")
	flash.omni_range = 2.2
	flash.light_energy = 0.0
	add_child(flash)


func attach_blade_canvas(parent: Node2D, center: Vector2, pixels: float, elevation: float) -> void:
	blade_pixels = pixels
	blade_projection_y = Vector3(0.0, -cos(elevation), sin(elevation)) * pixels
	for layer in trails.size():
		var surface := MeshInstance2D.new()
		surface.mesh = _trail_mesh(true)
		if layer == 0:
			surface.texture = DRYBRUSH
			var shader := Shader.new()
			shader.code = BLADE_PAINT
			var paint := ShaderMaterial.new()
			paint.shader = shader
			surface.material = paint
		surface.position = center
		parent.add_child(surface)
		surface.hide()
		blade_canvas.append(surface)
	flat_particles = Node2D.new()
	parent.add_child(flat_particles)
	flat_particles.position = center
	flat_particles.draw.connect(_draw_flat_particles)
	flat_particles.hide()
	ink = WeaponInk.new()
	parent.add_child(ink)
	ink.configure(center, pixels, elevation)


func trace(edge: PackedVector3Array, variation: int = 0, age := 0.0) -> void:
	trail_style = clampi(variation, 0, 2)
	if edge.size() < 5:
		return
	var lip := edge[1].lerp(edge[2], 0.32)
	if not samples.is_empty() and lip.distance_squared_to(samples.back()["lip"]) < 0.0001:
		return
	samples.append({"t": clock - age, "lip": lip, "heel": edge[4]})


func prime_render_pipeline() -> void:
	samples.append({"t": clock, "lip": Vector3(-0.64, 0.83, 0.15), "heel": Vector3(-0.40, 0.68, -0.25)})
	samples.append({"t": clock, "lip": Vector3(0.28, 0.84, 0.42), "heel": Vector3(0.18, 0.68, -0.05)})
	_emit("spark", Vector3(0.6, 0.46, 0.4), Vector3.RIGHT, Vector3(0.22, 0.08, 0.12), 0.10, Color.WHITE)
	_emit("stone", Vector3(-0.4, 0.14, 0.2), Vector3.RIGHT, Vector3.ONE * 0.12, 0.10, Color.WHITE)
	step(0.0)
	present_blade(false)


func impact(point: Vector3, heading: Vector3, accent: Color = Color("#eda760"), surface: StringName = &"body") -> void:
	var armored := surface == &"armor"
	if ink != null:
		ink.impact(point, heading, accent, armored)
	var gel := surface == &"gel"
	if surface != &"player":
		var tone := &"metal_hit" if armored else (&"gel_hit" if gel else (&"puff" if surface == &"puff" else &"hit"))
		if surface == &"puff" and clock - float(last_cue.get(&"impact", -10.0)) >= 0.048:
			tone = [&"puff", &"puff_b", &"puff_c"][elastic_index]
			elastic_index = (elastic_index+1)%3
		_cue(tone, &"impact", 0.048)
	var front := heading.normalized()
	var spark_color := accent.lerp(Color("#fff0ce"), 0.38) if armored else accent
	var natural := Color("#88c55a") if gel else Color("#ab7360")
	if armored:
		var crest := _emit("spark", point, Vector3.ZERO, Vector3(0.31, 0.12, 0.13), 0.079, Color("#fff0c4"))
		if crest != null:
			crest.rotation.y = atan2(-front.z, front.x)
	for i in (11 if armored else 5):
		var sweep := rng.randf_range(-1.52, 1.52)
		var direction := (front.rotated(Vector3.UP, sweep) + Vector3.UP * rng.randf_range(0.23, 0.89)).normalized()
		var length := rng.randf_range(0.28, 0.51) if armored else rng.randf_range(0.12, 0.23)
		_emit("spark", point + direction * 0.044, direction * (4.5 if armored else 1.8),
			Vector3(length, 0.055 if armored else 0.081, 0.050), 0.11 if armored else 0.082,
			spark_color if armored else natural.lerp(accent, 0.35 if i % 2 == 0 else 0.19))
	for i in (12 if armored else 8):
		var direction := front.rotated(Vector3.UP, rng.randf_range(-1.45, 1.45))
		var size := rng.randf_range(0.036, 0.084)
		var vel := direction * rng.randf_range(0.8, 2.4) + Vector3.UP * rng.randf_range(0.45, 1.8)
		var pigment := [Color("#556673"), Color("#9ca8aa"), Color("#bc834e")][i % 3] as Color if armored else natural.darkened(rng.randf_range(0.0, 0.34))
		_emit("stone", point, vel, Vector3(1.4, 0.82, 0.7) * size, rng.randf_range(0.19, 0.32), pigment)


func shot(muzzle: Vector3, port: Vector3, endpoints: PackedVector3Array, heading: Vector3, scatter: bool, skill: StringName = &"") -> void:
	var source_sound := &"scatter" if scatter else &"rifle"
	if skill != &"":
		source_sound = &"volley" if scatter else &"pierce"
	_cue(source_sound, &"shot", 0.055)
	var hot := Color("#ffe0a4") if scatter else Color("#d1f5fa")
	var warm := Color("#cb743a") if scatter else Color("#6db9d6")
	var empowered := skill != &""
	if ink != null:
		ink.shot(muzzle, endpoints, heading, scatter, empowered)
	if empowered:
		hot = Color("#fff2c5") if scatter else Color("#b3fff5")
		warm = Color("#f9954f") if scatter else Color("#3cb4b5")
	var side := Vector3.UP.cross(heading)
	flash.position = muzzle
	flash.light_color = Color("#ffc77f") if scatter else Color("#a2d9ea")
	flash.light_energy = 1.14 if empowered else (0.92 if scatter else 0.66)
	flash_until = clock + 0.07
	for i in (3 if scatter else 2):
		var direction := (heading + Vector3.UP * rng.randf_range(-0.47, 0.45) + side * rng.randf_range(-0.52, 0.52)).normalized()
		_emit("spark", muzzle + direction * 0.07, direction * 2.9, Vector3(rng.randf_range(0.27, 0.48), 0.09, 0.095), 0.075, hot if i % 2 == 0 else warm)
	# Standalone 3D previews have no room canvas; keep their world-space tracers.
	for end in endpoints:
		if ink != null:
			break
		var span := end - muzzle
		if span.dot(heading) <= 0.06:
			continue
		var thickness := (0.055 if scatter else 0.092) if empowered else 0.025
		var lifetime := (0.125 if scatter else 0.16) if empowered else (0.095 if scatter else 0.13)
		var beam := _emit("beam", (muzzle + end) * 0.5, Vector3.ZERO, Vector3(span.length(), thickness, thickness), lifetime, Color(hot, 0.90))
		if beam != null:
			beam.rotation.y = atan2(-span.z, span.x)
			beam.rotation.z = atan2(span.y, Vector2(span.x, span.z).length())
	for i in (5 if scatter else 3):
		_emit("smoke", muzzle + heading * (0.05 + i * 0.07), Vector3.UP * 0.63 + heading * 0.63, Vector3.ONE * (0.09 + i * 0.023), 0.24 + i * 0.029, Color(0.54, 0.48, 0.38, 0.34))
	_emit("shell", port, -side * 2.15 + Vector3.UP * 1.45, Vector3(0.093, 0.038, 0.042), 0.43, Color("#b89049"))


func obstruction_hit(point: Vector3, outward: Vector3) -> void:
	_cue(&"wall", &"wall", 0.085)
	if ink != null:
		ink.impact(point, outward, Color("#ffc981"), true)
	for i in 5:
		var direction := (outward.rotated(Vector3.UP, rng.randf_range(-0.68, 0.68)) + Vector3.UP * rng.randf_range(0.25, 0.85)).normalized()
		var tint := Color("#c6b89b") if i % 3 == 0 else Color("#877b66")
		_emit("spark", point, direction * rng.randf_range(1.35, 2.15), Vector3(0.14, 0.038, 0.04), 0.088, tint)
	_emit("smoke", point + outward * 0.05, outward * 0.33 + Vector3.UP * 0.44,
		Vector3(0.132, 0.102, 0.126), 0.18, Color(0.54, 0.49, 0.42, 0.28))


func swing_sound(variation: int) -> void:
	_cue(SWISHES[posmod(variation, 3)], &"swing", 0.080)


func windup_sound(kind: StringName, remaining: float) -> void:
	# Only called on the edge of a real warning/aim. The sound has no impact
	# baked in, so interruptions never play a false release.
	if remaining < 0.19:
		return
	var cue := &"winch"
	match kind:
		&"drone", &"reel", &"magnet":
			cue = &"relay"
		&"field_hades":
			cue = &"clockwarn"
		&"pylon":
			cue = &"coilwarn"
		&"bat":
			cue = &"flick"
		&"slime", &"slimeling":
			cue = &"hiss"
		&"field_slam", &"field_rush":
			cue = &"inflate"
	# One warning across the group. Aim its crest just ahead of the release.
	var rate := clampf(0.39 / remaining, 0.70, 1.55)
	_cue(cue, &"windup", 0.285, 0.0, rate)


func clock_out() -> void:
	# Same instant as the slip release. A short pick-up before the clamp
	# means the main hit and the paper gag don't fight for the same transient.
	_cue(&"timecard",&"payroll",1.88,0.0,1.0)


func rank_sound(kind: StringName) -> void:
	match kind:
		&"field_pike":
			enemy_sound(&"lance")
		&"field_rush":
			enemy_sound(&"rush")
		&"field_slam":
			enemy_sound(&"flop")
		&"field_hades":
			enemy_sound(&"furnace")
		_:
			enemy_sound(&"surge")


func enemy_sound(cue: StringName) -> void:
	# Keep distinct releases audible during crowds without stacking full peaks.
	var crowded := clock - float(last_cue.get(&"hostile", -1.0)) < 0.105
	_cue(cue, cue, 0.090, -4.5 if crowded else 0.0)
	if float(last_cue.get(cue, -1.0)) == clock:
		last_cue[&"hostile"] = clock


func gesture_sound(cue: StringName) -> void:
	if cue == &"stash" or cue == &"wake":
		_cue(cue, &"cloth", 0.44)


func quip(kind: StringName) -> void:
	# Only confirmed events enter here. A multi-hit takes precedence over a material gag.
	if not talk_allowed or not COMMENTS.has(kind) or reaction.playing or clock < float(said_until.get(kind, -1.0)):
		return
	# Allow the first rare find to interrupt the silence after a common trinket.
	# Never interrupt an actual line, delay a warning or queue chatter for later.
	if clock < quiet_until and not (kind == &"prize" and clock - voice_started > 3.84):
		return
	if reply_kind != &"" and not (kind == &"hurt" or (kind == &"prize" and reply_kind == &"found")):
		return
	reply_kind = kind
	reply_after = clock if kind == &"wake" else clock + float(Desk.DELAY.get(kind, 0.27))


func _build_contacts() -> void:
	reaction.bus = &"Effects" if AudioServer.get_bus_index(&"Effects") >= 0 else &"Master"
	reaction.volume_db = VOICE_DB
	add_child(reaction)
	# The pool is ready before room entry. Never allocate audio nodes or synthesize
	# samples on an impact frame. Quiet effects can only occupy the first 7 slots.
	for i in 10:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Effects" if AudioServer.get_bus_index(&"Effects") >= 0 else &"Master"
		add_child(voice)
		voices.append(voice)


func _cue(key: StringName, family: StringName, cooldown: float, trim := 0.0, rate := 1.0) -> void:
	# All pellets in a volley and all enemies in an axe arc share one onset.
	if clock - float(last_cue.get(family, -10.0)) < cooldown:
		return
	var primary := family == &"impact" or family == &"shot" or family == &"swing"
	var slots := voices.size() if primary else mini(7, voices.size())
	for i in slots:
		var voice := voices[i]
		if voice.playing:
			continue
		var spec: Array = FOLEY[key]
		var index := int(play_index.get(family, 0))
		var gain := float(spec[1]) + float(GAIN_STEPS[index]) + trim
		if family == &"impact":
			gain -= 1.50 if clock - float(last_cue.get(&"shot", -1.0)) < 0.055 else 0.75
		if reaction.playing:
			gain -= 3.5 if primary else 2.8
		if family == &"foot" and clock - float(last_cue.get(&"impact", -1.0)) < 0.13:
			gain -= 5.0
		voice.stream = spec[0]
		voice.pitch_scale = float(PITCH_STEPS[index]) * rate
		voice.volume_db = gain
		voice.play()
		play_index[family] = (index + 1) % PITCH_STEPS.size()
		last_cue[family] = clock
		return


func boot_sound(burst: bool, walking := false) -> void:
	next_foot = not next_foot
	var step_key := &"step0" if next_foot else &"step1"
	_cue(&"land" if burst else step_key, &"foot", 0.090, -4.0 if walking else 0.0)


func chest_burst(point: Vector3, tier: int) -> void:
	_cue(&"chest", &"chest", 0.060)
	var accent := Color("#ffdda1") if tier < 3 else Color("#c6c0f9")
	flash.position = point + Vector3.UP * 0.35
	flash.light_energy = 0.66
	flash_until = clock + 0.14
	for i in (18 if tier == 3 else 11):
		var d := Vector3(cos(i * 2.4), rng.randf_range(0.45, 0.95), sin(i * 2.4)).normalized()
		_emit("spark", point, d * rng.randf_range(0.8, 2.0), Vector3(rng.randf_range(0.095, 0.25), 0.041, 0.064), rng.randf_range(0.32, 0.65), accent)


func footstep(point: Vector3, heading: Vector3, burst: bool) -> void:
	boot_sound(burst)
	if ink != null and burst:
		ink.punch(point,heading,Color("#f6d89b"),&"scuff",false)
	var cross := Vector3.UP.cross(heading)
	for i in (5 if burst else 2):
		var p := point - heading * rng.randf_range(0.06, 0.31) + cross * rng.randf_range(-0.37, 0.37)
		p.y = rng.randf_range(0.07, 0.13)
		var direction := -heading.rotated(Vector3.UP, rng.randf_range(-0.27, 0.27))
		_emit("wind", p, direction * rng.randf_range(1.5, 2.8), Vector3(rng.randf_range(0.42, 0.85), 0.035, 0.085), rng.randf_range(0.18, 0.28), Color(0.76, 0.65, 0.47, 0.53))
	for _i in (7 if burst else 4):
		var p := point + cross * rng.randf_range(-0.40, 0.40)
		p.y = 0.075
		var vel := -heading.rotated(Vector3.UP, rng.randf_range(-0.65, 0.65)) * rng.randf_range(0.8, 2.4) + Vector3.UP * rng.randf_range(0.4, 1.1)
		_emit("stone", p, vel, Vector3(0.072, 0.045, 0.064), rng.randf_range(0.20, 0.31), Color("#9f8564"))


func yield_to_panel() -> void:
	# Never replay the end of a gag when closing the map or an NPC dialogue.
	# The pause menu already suspends the whole tree and resumes mid-word.
	reply_kind = &""
	if voice_key == &"":
		return
	voice_key = &""
	voice_tile = &""
	voice_age = 0.0
	_speech_fade = .082


func finish_aside() -> void:
	# The result screen no longer advances the gameplay fade clock. Stop only
	# the spoken line here; do not cut the last impact or the settlement cue.
	reply_kind = &""
	_speech_fade = 0.0
	reaction.stop()
	voice_key = &""
	voice_tile = &""
	voice_age = 0.0


func clear(preserve_speaking := false) -> void:
	reply_kind = &""
	if not preserve_speaking:
		finish_aside()
	last_cue.clear()
	for voice in voices:
		if voice.playing:
			voice.stop()
	if ink != null:
		ink.reset()
	samples.clear()
	if flash != null:
		flash.light_energy = 0.0
	for t in trails:
		t.visible = false
	for surface in blade_canvas:
		surface.hide()
	for pool in pools.values():
		for item in pool:
			item["node"].visible = false


func begin_frame(delta: float) -> void:
	clock += delta
	if _speech_fade > 0.0:
		_speech_fade = maxf(0.0,_speech_fade-delta)
		reaction.volume_db = VOICE_DB + linear_to_db(maxf(.0001, _speech_fade/.082))
		if _speech_fade == 0.0:
			reaction.stop()
	if not talk_allowed:
		reply_kind = &""
	if reply_kind != &"" and delta > 0.0 and clock >= reply_after:
		var pick := reply_kind
		if pick == &"pack":
			if pack_variant:
				pick = &"carry"
			pack_variant = not pack_variant
		elif pick == &"hurt":
			if hurt_variant:
				pick = &"tail"
			hurt_variant = not hurt_variant
		voice_key = pick
		voice_tile = StringName("say_" + String(pick))
		voice_started = clock
		voice_age = 0.0
		_speech_fade = 0.0
		reaction.volume_db = VOICE_DB
		reaction.stream = COMMENTS[pick]
		reaction.play()
		if is_inside_tree():
			get_tree().call_group(&"station_score", &"lower_for_voice", reaction)
		quiet_until = clock + (10.0 if pick in [&"wake",&"watch"] else 8.2)
		said_until[reply_kind] = clock + (111.0 if reply_kind == &"found" else 82.0)
		reply_kind = &""
	if voice_key != &"":
		if reaction.playing:
			# In a real frame hitch, mouth timing follows the audio buffer.
			# The movie writer runs at fixed simulation time, not wall time.
			if OS.has_feature("movie"):
				voice_age = clock - voice_started
			else:
				voice_age = maxf(voice_age, reaction.get_playback_position())
		else:
			voice_key = &""
			voice_tile = &""
			voice_age = 0.0
	if ink != null:
		ink.advance(delta)
	flash.light_energy = move_toward(flash.light_energy, 0.0, delta * (8.0 if clock > flash_until else 2.0))


func step(delta: float) -> bool:
	while not samples.is_empty() and clock - float(samples.front()["t"]) > TTL:
		samples.pop_front()
	draw_radius = 0.0
	for sample: Dictionary in samples:
		draw_radius = maxf(draw_radius, crop_center.distance_to(sample["lip"]) + 1.0)
	has_particles = false
	batchable = true
	flat_parts.clear()
	var drawing := samples.size() > 1
	for key in pools:
		for item in pools[key]:
			var n := item["node"] as MeshInstance3D
			if not n.visible:
				continue
			var age := clock - float(item["at"])
			var u := age / float(item["life"])
			if u >= 1.0:
				n.visible = false
				continue
			drawing = true
			has_particles = true
			var velocity: Vector3 = item["vel"]
			var start: Vector3 = item["pos"]
			var p := start + velocity * age
			if key in ["stone", "shell"]:
				p.y = maxf(0.06, p.y - 4.7 * age * age)
				n.rotate_z(delta * 8.0)
			n.position = p
			n.scale = (item["size"] as Vector3) * (1.0 + 1.6 * u if key == "smoke" else (1.0 if key == "beam" else 1.0 - 0.54 * u))
			draw_radius = maxf(draw_radius, crop_center.distance_to(p) + n.scale.length())
			if key not in ["stone", "spark", "wind"]:
				batchable = false
			var color: Color = item["color"]
			color.a *= 1.0 - smoothstep(0.24, 1.0, u)
			(n.material_override as StandardMaterial3D).albedo_color = color
			flat_parts.append({"type": key, "pose": n.transform, "color": color, "depth": p.dot(Vector3(0, blade_projection_y.z, -blade_projection_y.y))})
	return drawing


# The local impact materials are unlit. Orthographic projection lets the
# canvas draw their original mesh triangles without an extra render target.
func _draw_flat_particles() -> void:
	if flat_parts.is_empty():
		return
	flat_parts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.depth < b.depth)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for item in flat_parts:
		var geometry: Array = flat_meshes[item.type]
		var vertices: PackedVector3Array = geometry[0]
		var base := points.size()
		var pose: Transform3D = item.pose
		for vertex in vertices:
			var world := pose * vertex
			points.append(Vector2(world.x * blade_pixels, world.dot(blade_projection_y)))
			colors.append(item.color)
		if geometry[1] != null and not geometry[1].is_empty():
			for index in geometry[1]:
				indices.append(base + index)
		else:
			for index in vertices.size():
				indices.append(base + index)
	RenderingServer.canvas_item_add_triangle_array(flat_particles.get_canvas_item(), indices, points, colors)


func _trail_mesh(planar := false) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	vertices.resize(SECTIONS * 4)
	colors.resize(vertices.size())
	var indices := PackedInt32Array()
	for i in SECTIONS - 1:
		for j in 4:
			var a := i * 4 + j
			var b := i * 4 + (j + 1) % 4
			indices.append_array(PackedInt32Array([a, a + 4, b, b, a + 4, b + 4]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	if planar:
		var points := PackedVector2Array()
		points.resize(vertices.size())
		arrays[Mesh.ARRAY_VERTEX] = points
	else:
		arrays[Mesh.ARRAY_VERTEX] = vertices
	var uvs := PackedVector2Array()
	for i in SECTIONS:
		var u := float(i) / float(SECTIONS - 1)
		for v: float in [0.0, 0.43, 1.0, 0.58]:
			uvs.append(Vector2(u, v))
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	var flags := Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE
	if planar:
		flags |= Mesh.ARRAY_FLAG_USE_2D_VERTICES
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	var format := mesh.surface_get_format(0)
	var stride := RenderingServer.mesh_surface_get_format_attribute_stride(format, vertices.size())
	var uv_offset := RenderingServer.mesh_surface_get_format_offset(format, vertices.size(), Mesh.ARRAY_TEX_UV)
	var buffer := PackedByteArray()
	buffer.resize(vertices.size() * stride)
	for i in uvs.size():
		buffer.encode_float(i * stride + uv_offset, uvs[i].x)
		buffer.encode_float(i * stride + uv_offset + 4, uvs[i].y)
	mesh.set_meta("blade_layout", buffer)
	mesh.set_meta("blade_stride", stride)
	# Blade coordinates are in room space. Dynamic region uploads do not
	# recompute the renderer's culling box.
	mesh.custom_aabb = AABB(Vector3(-1024, -1024, -1), Vector3(2048, 2048, 2)) if planar else AABB(Vector3(-12, -4, -12), Vector3(24, 16, 24))
	return mesh


func present_blade(use_canvas: bool) -> void:
	var drawing := samples.size() > 1
	for i in trails.size():
		trails[i].visible = drawing and not use_canvas
		if i < blade_canvas.size():
			blade_canvas[i].visible = drawing and use_canvas
		if not drawing:
			continue
		var mesh := (blade_canvas[i].mesh if use_canvas else trails[i].mesh) as ArrayMesh
		_make_trail(mesh, i, use_canvas)


func _make_trail(mesh: ArrayMesh, layer: int, planar: bool) -> void:
	var vertices := PackedVector3Array()
	vertices.resize(SECTIONS * 4)
	var ember: Color = TRAIL_EMBERS[trail_style]
	var edge: Color = TRAIL_EDGES[trail_style]
	# Godot interleaves colour and UVs in the dynamic attribute stream.
	var colors: PackedByteArray = mesh.get_meta("blade_layout")
	var stride: int = mesh.get_meta("blade_stride")
	for i in SECTIONS:
		var section := trail_sections[i]
		var u := section.x
		var f := u * float(samples.size() - 1)
		var a := samples[int(f)]
		var b := samples[mini(samples.size() - 1, int(f) + 1)]
		var p := (a["lip"] as Vector3).lerp(b["lip"], fposmod(f, 1.0))
		var heel := (a["heel"] as Vector3).lerp(b["heel"], fposmod(f, 1.0))
		var inward := heel - p
		inward.y *= 0.50
		inward = inward.normalized()
		var taper := section.y
		var width := section.z
		var fade := 1.0 - smoothstep(0.040, TTL, clock - lerpf(float(a["t"]), float(b["t"]), fposmod(f, 1.0)))
		width *= 0.62 + 0.38 * fade
		# Anchor the sharp cutting lip, leaving the ragged paint on the inside.
		var center := p + inward * width * (0.65 if layer == 0 else 0.035)
		center.y += 0.037 if layer == 1 else 0.0
		var half_width := width * (0.91 if layer == 0 else 0.085)
		var ridge := Vector3.UP * (0.012 + 0.055 * taper)
		var start := i * 4
		vertices[start] = center - inward * half_width
		vertices[start + 1] = center + ridge
		vertices[start + 2] = center + inward * half_width
		vertices[start + 3] = center - ridge
		var color_a := ember.lerp(edge, 0.12 + 0.58 * u) if layer == 0 else edge
		var color_b := ember.lerp(edge, 0.58) if layer == 0 else Color("#fff7d4")
		var age_opacity := fade * fade * section.w if layer == 1 else fade
		for j in 4:
			var color := color_a.lerp(color_b, TRAIL_CORNERS[j])
			color.a = age_opacity * (0.34 + 0.66 * taper)
			colors.encode_u32((i * 4 + j) * stride, color.to_abgr32())
	if planar:
		var points := PackedVector2Array()
		points.resize(vertices.size())
		for i in vertices.size():
			points[i] = Vector2(vertices[i].x * blade_pixels, blade_projection_y.dot(vertices[i]))
		mesh.surface_update_vertex_region(0, 0, points.to_byte_array())
	else:
		mesh.surface_update_vertex_region(0, 0, vertices.to_byte_array())
	mesh.surface_update_attribute_region(0, 0, colors)


func _emit(key: String, p: Vector3, vel: Vector3, size: Vector3, life: float, color: Color) -> MeshInstance3D:
	for item in pools[key]:
		var n := item["node"] as MeshInstance3D
		if n.visible:
			continue
		item.merge({"pos": p, "vel": vel, "at": clock, "size": size, "color": color, "life": life}, true)
		n.position = p
		n.rotation = Vector3(0.0, atan2(-vel.z, vel.x), rng.randf_range(-0.52, 0.52) if key in ["stone", "shell"] else 0.0)
		n.scale = size
		(n.material_override as StandardMaterial3D).albedo_color = color
		n.visible = true
		return n
	return null


func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	return m


func _wedge() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := [Vector3(0.75, 0, 0), Vector3(-0.6, 0, -0.5), Vector3(-0.6, 0, 0.5), Vector3(-0.28, 0.45, 0), Vector3(-0.28, -0.38, 0)]
	for i in [0, 1, 3, 1, 2, 3, 2, 0, 3, 1, 0, 4, 2, 1, 4, 0, 2, 4]:
		s.add_vertex(p[i])
	s.generate_normals()
	return s.commit()
