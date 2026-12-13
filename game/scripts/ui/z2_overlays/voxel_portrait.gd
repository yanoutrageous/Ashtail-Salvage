extends SubViewport
## One offscreen exposure per speaker or expression. No rig tick or readback.

const Blocks := preload("res://scripts/ui/z2_overlays/voxel_portrait_blocks.gd")
const Locals := preload("res://scripts/ui/z2_overlays/voxel_portrait_locals.gd")
const Devices := preload("res://scripts/ui/z2_overlays/voxel_portrait_devices.gd")
const Miner := preload("res://scripts/ui/z2_overlays/voxel_portrait_miner.gd")

const HUD_PIXELS := 160
const MAX_LIGHTS := 5  # Matches the arrays in FINISH.

static var _finish_shader: Shader
var _finish := ShaderMaterial.new()
var _lens := Camera3D.new()
var _figure := MultiMeshInstance3D.new()
var _miner: Node3D
var _speaker := ""
var _mood := ""


func _init(compact := false) -> void:
	size = Vector2i.ONE * (HUD_PIXELS if compact else 300)
	own_world_3d = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_lens.set_orthogonal(62.0 if size.x == HUD_PIXELS else 66.0, 1.0, 161.0)
	if size.x == HUD_PIXELS:
		_lens.position.y = 1.0
	_lens.position.z = 80.0
	_lens.environment = Environment.new()
	_lens.environment.background_mode = Environment.BG_COLOR
	_lens.environment.background_color = Color("#020205")
	add_child(_lens)
	add_child(_figure)
	if not _finish_shader:
		_finish_shader = Shader.new()
		_finish_shader.code = FINISH
	_finish.shader = _finish_shader
	var plate := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(68, 68)
	plate.mesh = quad
	plate.material_override = _finish
	plate.position.z = 64
	add_child(plate)


func depict(speaker: String, mood: String) -> bool:
	if speaker == _speaker and mood == _mood and _figure.multimesh:
		return true
	var subject: Blocks
	if speaker == "玩家":
		var face := Miner.new()
		face.build(mood)
		subject = face
		if not _miner:
			_miner = Miner.bust()
			_figure.add_child(_miner)
	else:
		var local := Locals.new()
		if local.build(speaker, mood):
			subject = local
		else:
			var machine := Devices.new()
			if not machine.build(speaker, mood):
				return false
			subject = machine
	if _miner:
		_miner.visible = speaker == "玩家"
	_figure.transform = subject.framing
	_figure.multimesh = subject.mesh()
	_set_lights(subject)
	_speaker = speaker
	_mood = mood
	render_target_update_mode = SubViewport.UPDATE_ONCE
	return true


# Soft spill around the lamp, coils and candles, in the same orthographic
# projection as the model. Only the shader is shared by the HUD and dialogue.
func _set_lights(subject: Blocks) -> void:
	var count := mini(subject.bulbs.size(), MAX_LIGHTS)
	_finish.set_shader_parameter("bulb_count", count)
	if count == 0:
		return
	var lights := PackedVector3Array()
	lights.resize(MAX_LIGHTS)
	for i in count:
		var bulb := subject.bulbs[i]
		var pos := subject.framing * Vector3(bulb.x, bulb.y, bulb.z) - _lens.position
		lights[i] = Vector3(0.5 + pos.x / _lens.size, 0.5 - pos.y / _lens.size, _lens.size / bulb.w)
	subject.energy.resize(MAX_LIGHTS)
	_finish.set_shader_parameter("lights", lights)
	_finish.set_shader_parameter("energy", subject.energy)


# Orthographic reverse Z is linear over 160 units. Two sampling distances
# separate fine ink at overlaps from the soft shade cast under a hat or jaw.
const FINISH := """
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled;

uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D relief : hint_depth_texture, repeat_disable, filter_nearest;

uniform vec3 lights[5];
uniform vec3 energy[5];
uniform int bulb_count;

vec4 around(vec2 uv, float radius) {
	vec2 d = vec2(radius, 0.0);
	return vec4(textureLod(relief, uv - d, 0.0).r, textureLod(relief, uv + d, 0.0).r,
			textureLod(relief, uv - d.yx, 0.0).r, textureLod(relief, uv + d.yx, 0.0).r);
}

float peak(vec4 values) {
	return max(max(values.x, values.y), max(values.z, values.w));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 base = textureLod(picture, uv, 0.0).rgb;
	float z = textureLod(relief, uv, 0.0).r;
	vec4 close_up = around(uv, 0.010);
	if (z < 0.0001 && max(max(base.r, base.g), base.b) < 0.08) {
		float wash = max(0.0, 1.0 - length(uv - vec2(0.5, 0.54)) * 1.35);
		base = vec3(0.035, 0.086, 0.110) + wash * vec3(0.14, 0.255, 0.238);
		if (peak(close_up) > 0.001) {
			base = vec3(0.094, 0.059, 0.086);
		}
	} else if (z > 0.0001) {
		vec4 far_z = around(uv, 0.023);
		vec4 step_z = (far_z - z) * 160.0;
		vec4 shade = clamp((step_z - 0.4) * 1.15, 0.0, 1.0) * clamp(1.23 - step_z * 0.03, 0.0, 1.0);
		float line = clamp(((peak(close_up) - z) * 160.0 - 1.4) * 0.38, 0.0, 1.0);
		base *= (1.0 - dot(shade, vec4(0.092, 0.123, 0.156, 0.055))) * (1.0 - 0.50 * line);
		float rim = close_up.x < 0.001 ? 1.0 : (far_z.x < 0.001 ? 0.42 : 0.0);
		rim = max(rim, close_up.z < 0.001 ? 0.70 : 0.0);
		base += vec3(0.18, 0.62, 0.68) * rim * (1.0 - uv.x);
		base += vec3(0.34, 0.22, 0.12) * rim * uv.x;
	}
	for (int i = 0; i < bulb_count; i++) {
		float f = max(0.0, 1.0 - distance(uv, lights[i].xy) * lights[i].z);
		base += energy[i] * f * f;
	}
	ALBEDO = base;
	ALPHA = 1.0;
}
"""
