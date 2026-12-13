shader_type spatial;

// Preserve the original hewn stone textures. Stains and edge shadows follow
// the room in world space, so the four floor meshes meet without seams.
uniform sampler2D paving : source_color, filter_nearest;
uniform sampler2D packed_orm : filter_nearest;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float fleck(vec2 p) {
	vec3 t = fract(p.xyx * vec3(.1031, .1030, .0973));
	t += dot(t, t.yzx + 33.33);
	return fract((t.x + t.y) * t.z);
}

float stone(vec2 p) {
	vec2 base = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(fleck(base), fleck(base + vec2(1,0)), f.x),
		mix(fleck(base + vec2(0,1)), fleck(base + vec2(1,1)), f.x), f.y);
}

void fragment() {
	vec3 rock = texture(paving, UV).rgb;
	vec2 p = floor(ground * 15.0) / 15.0;
	float grain = fleck(p);
	float cloudy = stone(p * 0.83) * 0.61 + stone(p * 3.1) * 0.30 + grain * 0.09;
	vec2 wall = (vec2(7.24, 5.31) - abs(p - vec2(0,0.15)));
	// Door clearances have no contact shadow.
	wall += 1.45 * (1.0 - smoothstep(vec2(1.25), vec2(2.65), abs(p.yx)));
	float edge = min(wall.x, wall.y);
	float exposure = smoothstep(-0.32, 1.0, edge + cloudy * 0.51 - 0.27);
	float tide = 1.0 - smoothstep(0.35, 3.9, edge + 0.35 * cloudy);
	float wet = smoothstep(0.58, 0.78, cloudy * 0.70 + tide * 0.34);
	float moss = smoothstep(0.71, 0.87, (1.0 - cloudy) * 0.53 + tide * 0.48);
	vec3 tint = mix(vec3(0.86, 0.88, 0.94), vec3(0.52, 0.79, 0.91), wet);
	tint = mix(tint, vec3(0.67, 0.8, 0.55), moss);
	ALBEDO = rock * tint * mix(0.63,1.0,exposure) * (0.93 + cloudy * 0.2);
	float patina = texture(packed_orm, UV).g;
	ROUGHNESS = mix(clamp(patina, 0.68, 0.98), 0.50 + 0.18 * grain, wet);
	SPECULAR = 0.33 + 0.22 * wet;
	EMISSION = 0.017 * wet * vec3(0.15, 0.64, 0.95);
}

