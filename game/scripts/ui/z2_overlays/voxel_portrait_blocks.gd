extends RefCounted
## Local units run from -32 to 32 across the portrait, top to bottom from 0 to 64.
## +Z faces the lens. Each part is a solid chamfered block, batched in one draw.

const CLOTH := 0
const METAL := 1
const LIT := 2
const WOOD := 3
const CRYSTAL := 4
const INK := 0x24161d
const SHADE := 0x45252a
const LEATHER := 0x8b4730
const GOLD := 0xf2a539
const BRASS := 0xab5c25
const LIGHT := 0xffe3a2
const CREAM := 0xffdea6
const WHITE := 0xfff4dc
const PINK := 0xf47a70
const IRON := 0x45404b
const STEEL := 0x85717b
const TEAL := 0x265862
const RUBY := 0xc73931

static var _die: ArrayMesh
static var _shader: Shader
var _pieces: Array[Transform3D] = []
var _colors: Array[Color] = []
var _cuts: Array[Color] = []
var _group := Transform3D.IDENTITY
var framing := Transform3D.IDENTITY
var bulbs := PackedVector4Array()
var energy := PackedVector3Array()


func frame(x: float, y: float, yaw: float, pitch: float, roll := 0.0) -> void:
	var lens := Basis(Vector3.RIGHT, deg_to_rad(pitch))
	framing = Transform3D(lens * _rotation(roll, yaw, 0), Vector3(-x, -y, 0))


func block(x: float, y: float, z: float, w: float, h: float, d: float, tone: int,
		cut := 0.4, roll := 0.0, yaw := 0.0, pitch := 0.0, finish := CLOTH) -> void:
	var edge := minf(w, h)
	var lip := minf(0.44, minf(edge, d) * 0.19)
	var corner := clampf(cut, 0.0, edge * 0.495 - lip)
	var axes := _rotation(roll, yaw, pitch) * Basis.from_scale(Vector3(w, h, d))
	_pieces.append(_group * Transform3D(axes, Vector3(x, 32.0 - y, z)))
	_colors.append(Color.hex((tone << 8) | 255))
	_cuts.append(Color(corner / 32.0, lip / 32.0, finish / 8.0, 1.0))


func _rotation(roll: float, yaw: float, pitch: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(pitch)) * Basis(Vector3.BACK, deg_to_rad(-roll))


func pivot(x: float, y: float, z: float, roll: float, yaw := 0.0, pitch := 0.0) -> void:
	var center := Vector3(x, 32.0 - y, z)
	var rotation := _rotation(roll, yaw, pitch)
	_group = Transform3D(rotation, center - rotation * center)


func reset() -> void:
	_group = Transform3D.IDENTITY


func metal(x: float, y: float, z: float, w: float, h: float, d: float, tone: int,
		cut := 0.55, roll := 0.0, yaw := 0.0, pitch := 0.0) -> void:
	block(x, y, z, w, h, d, tone, cut, roll, yaw, pitch, METAL)


func light(x: float, y: float, z: float, w: float, h: float, d: float, tone: int,
		cut := 0.25, roll := 0.0) -> void:
	block(x, y, z, w, h, d, tone, cut, roll, 0, 0, LIT)


func glow(x: float, y: float, z: float, radius: float, tone: int, power: float) -> void:
	var source := _group * Vector3(x, 32 - y, z)
	var tint := Color.hex((tone << 8) | 255)
	bulbs.append(Vector4(source.x, source.y, source.z, radius))
	energy.append(Vector3(tint.r, tint.g, tint.b) * power)


func sweat(x: float, y: float, z: float) -> void:
	block(x, y, z, 3.8, 5.5, 3.1, 0x1d5366, 1.28, 8)
	block(x + 0.3, y - 1.7, z + 0.5, 1.7, 5, 2, 0x5cd4e8, 0.71, 8)
	block(x + 0.1, y + 0.5, z + 0.8, 3.1, 4.2, 2.3, 0x5cd4e8, 1.1, 8)
	light(x - 0.2, y + 1, z + 1.95, 1.2, 1.4, 0.8, 0xb4ffff)


func stud(x: float, y: float, z: float, size := 2.0, tone := GOLD) -> void:
	metal(x, y, z, size, size, 1.2, tone, size * 0.3)


func buckle(x: float, y: float, z: float, w: float, h: float, roll := 0.0) -> void:
	block(x, y, z, w + 0.5, h + 0.5, 1.6, SHADE, 1, roll)
	metal(x, y, z + 0.6, w, h, 1.5, GOLD, 0.8, roll)
	block(x, y, z + 1.3, w - 2.1, h - 2.1, 0.5, SHADE, 0.4, roll)


func ring(x: float, y: float, z: float, radius: float, width: float, depth: float, tone: int) -> void:
	for i in 8:
		var a: float = i * 45.0
		metal(x + radius * sin(deg_to_rad(a)), y - radius * cos(deg_to_rad(a)), z,
			(radius + width * 0.5) * 0.84, width, depth, tone, 0.28, a)


func mesh() -> MultiMesh:
	if not _die:
		_die = _make_die()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = _die
	batch.instance_count = _pieces.size()
	for i in _pieces.size():
		batch.set_instance_transform(i, _pieces[i])
		batch.set_instance_color(i, _colors[i])
		batch.set_instance_custom_data(i, _cuts[i])
	return batch


# UV.x chooses which end of a chamfer this vertex lies on. UV.y moves the
# outer ring back from the face. The shader keeps these offsets in model units
# so the rolled lip is the same thickness on a pin, a bill and a door.
func _make_die() -> ArrayMesh:
	var outline := [Vector2(2, 1), Vector2(1, 2), Vector2(-1, 2), Vector2(-2, 1),
		Vector2(-2, -1), Vector2(-1, -2), Vector2(1, -2), Vector2(2, -1)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % 8]
		var wall := Vector3(a.x + b.x, a.y + b.y, 0).normalized()
		_quad(tool, a, b, 1, -1, wall)
		for side in [-1, 1]:
			var cap := Vector3(0, 0, side)
			_quad(tool, a, b, side * 2, side, (cap + wall).normalized())
			if i > 0 and i < 7:
				tool.set_uv2(Vector2(0.5, 0.5))
				for point in [outline[0], a, b]:
					_point(tool, point, side * 2, cap)
	var result := tool.commit()
	var material := ShaderMaterial.new()
	material.shader = facet_shader()
	result.surface_set_material(0, material)
	return result


static func facet_shader() -> Shader:
	if not _shader:
		_shader = Shader.new()
		_shader.code = FACETS
	return _shader


# UV2 maps the fitted facets of each crystal to their own unit square.
func _quad(tool: SurfaceTool, a: Vector2, b: Vector2, start: int, end: int, normal: Vector3) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		tool.set_uv2(Vector2(0 if i in [0, 3] else 1, 0 if i < 2 else 1))
		_point(tool, a if i in [0, 3] else b, start if i < 2 else end, normal)


func _point(tool: SurfaceTool, point: Vector2, layer: int, normal: Vector3) -> void:
	tool.set_color(Color.WHITE)
	tool.set_normal(normal)
	tool.set_uv(Vector2(2 - absf(point.x), 2 - absi(layer)))
	tool.add_vertex(Vector3(point.x * 0.25, point.y * 0.25, layer * 0.25))


const FACETS := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D paint_map : source_color, filter_linear_mipmap;
uniform bool has_paint = false;

varying vec3 facet;
varying vec3 coord;
varying float finish;

void vertex() {
	vec3 span = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	finish = 0.0;
	if (!has_paint) {
		vec2 profile = 32.0 * INSTANCE_CUSTOM.xy;
		vec2 cut = vec2(UV.x, 1.0 - UV.x) * profile.x + (1.0 - UV.y) * profile.y;
		VERTEX = sign(VERTEX) * (vec3(0.5) - vec3(cut, UV.y * profile.y) / span);
		finish = INSTANCE_CUSTOM.z * 8.0;
		if (finish > 3.5) {
			VERTEX.xy = sign(VERTEX.xy) * mix(vec2(0.5, 0.102), vec2(0.02, 0.5), UV.x) * mix(0.08, 1.0, UV.y);
			VERTEX.z *= mix(1.0, 0.10, UV.y);
		}
	}
	facet = normalize(mat3(MODEL_MATRIX) * (NORMAL / span));
	coord = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float fleck(vec3 cell) {
	vec3 p = fract(floor(cell) * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 n = normalize(facet);
	float key = max(0.0, dot(n, vec3(0.52, 0.67, 0.52)));
	float rim = max(0.0, dot(n, vec3(-0.88, 0.39, -0.29)));
	float grain = fleck(coord * 1.6) - 0.5;
	float worn = fleck(coord * 0.52) - 0.5;
	float sheen = pow(max(dot(n, normalize(vec3(0.38, 0.51, 0.82))), 0.0), 14.0);
	vec3 tint = COLOR.rgb;
	if (has_paint) {
		tint = texture(paint_map, UV).rgb * mix(vec3(1.0), tint, 0.33);
		tint = mix(vec3(dot(tint, vec3(0.33, 0.5, 0.17))), tint, 1.22) * vec3(1.22, 1.19, 1.17);
	}
	vec3 shade = vec3(0.49, 0.4, 0.46) + vec3(0.76, 0.76, 0.62) * key + vec3(0.18, 0.17, 0.17) * n.z;
	shade += vec3(0.065 * grain + 0.075 * worn);
	vec3 edge = vec3(0.11, 0.33, 0.44) * rim * rim;
	vec3 highlight = vec3(1.0, 0.83, 0.57) * sheen;
	vec3 pigment = tint * shade + edge + highlight * 0.067;
	if (finish > 3.5) {
		vec2 border = min(UV2, 1.0 - UV2);
		float edge_light = 1.0 - smoothstep(0.0, 0.071, min(border.x, border.y));
		float slash = min(abs(UV2.x - UV2.y), abs(UV2.x + UV2.y - 1.04) * 1.6);
		float plane = step(UV2.x, UV2.y) - 0.81 * step(1.04, UV2.x + UV2.y);
		pigment = tint * (0.28 + key * 0.38 + n.y * 0.18 + 0.47 * plane);
		pigment += vec3(0.11, 0.01, 0.132) + vec3(0.4, 0.11, 0.04) * max(n.x, 0.0);
		pigment += vec3(0.88, 0.65, 0.3) * edge_light + vec3(0.7, 0.41, 0.16) * (1.0 - smoothstep(0.0, 0.07, slash));
	} else if (finish > 2.5) {
		float bands = fleck(coord * vec3(1.3, 0.17, 1.2)) - 0.5;
		pigment += tint * (0.34 * bands + 0.14 * grain);
	} else if (finish > 1.5) {
		pigment = tint * (0.85 + 0.15 * n.z) + vec3(0.07);
	} else if (finish > 0.5) {
		pigment = tint * (shade + 0.09 * grain + 0.10 * worn) + edge + highlight * 0.45;
		pigment += vec3(0.28, 0.23, 0.13) * max(0.0, n.y);
	}
	ALBEDO = pigment;
}
"""
