shader_type spatial;
render_mode unshaded, fog_disabled;

uniform vec3 lamps[3];
uniform vec3 seams[3];
uniform vec3 markers[4];

varying vec3 stone_point;
varying vec3 face;
varying vec3 corner;
varying vec4 pigment;

void vertex() {
	stone_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Each box normal lies on a single local axis, including the slanted braces.
	face = normalize(mat3(MODEL_MATRIX) * NORMAL);
	corner = VERTEX;
	pigment = INSTANCE_CUSTOM;
}

float fleck(vec3 p) {
	vec3 seed = fract(p * vec3(0.1031, 0.11369, 0.13787));
	seed += dot(seed, seed.zxy + 19.19);
	return fract((seed.x + seed.y) * seed.z);
}

float pool(vec3 offset) {
	float d2 = dot(offset, offset);
	float incidence = max(dot(face, offset) * inversesqrt(0.01 + d2), 0.0);
	float edge = max(1.0 - 0.086 * d2, 0.0);
	return (0.25 + 0.75 * incidence) * edge * edge / (0.69 + d2);
}

// A thin veil around the lens, clipped by any nearer rock.
float scatter(vec3 source, vec3 ray, float distance_to_face) {
	float along = dot(source, ray);
	vec3 radial = source - along * ray;
	float r2 = dot(radial, radial);
	return smoothstep(-0.64, 0.0, distance_to_face - along) * max(0.0, 1.0 - 0.16 * r2) / (1.0 + 5.0 * r2);
}

void fragment() {
	vec3 p = stone_point;
	float height = -p.y;
	vec3 chip = floor(p * 14.0);
	float grain = fleck(chip);
	float vein = fleck(floor(p * vec3(2.1, 3.7, 2.1)));
	float bed = fleck(floor(p * vec3(0.46, 1.28, 0.46)));
	vec3 side = abs(corner);
	float margin = max(min(side.x, side.y), min(max(side.x, side.y), side.z));
	float ridge = smoothstep(0.447, 0.5, margin) * (0.62 + grain * 0.38);
	float sky = max(face.y, 0.0);
	float graze = max(0.0, dot(face, vec3(-0.56, 0.79, 0.23)));
	float energy = 0.31 + 0.26 * sky + 0.24 * graze;
	float wear = 0.64 + 0.34 * bed + 0.21 * vein + 0.13 * grain;
	vec3 base = pigment.rgb;
	float kind = pigment.a;
	if (kind < 0.12) {
		// Cold, block-sized inclusions and broken horizontal cleavage in the basalt.
		float stratum = fleck(floor(p * vec3(0.78, 7.5, 0.78)));
		float moss = smoothstep(0.62, 0.83, 0.28 * bed + 0.47 * vein + 0.25 * grain) * sky;
		base = mix(base, vec3(0.225, 0.345, 0.285), moss * 0.64);
		wear *= 0.81 + 0.25 * stratum + 0.32 * ridge;
		float fracture = 1.0 - smoothstep(0.01, 0.087, abs(0.5 - fract(p.y * 0.92 + 0.045 * p.x + 0.025 * vein)));
		wear *= 1.0 - fracture * (1.0 - sky) * 0.24;
		energy *= 0.62 + 0.38 * smoothstep(-0.5, 0.5, corner.y);
	} else if (kind < 0.38) {
		wear = 0.76 + 0.22 * fleck(floor(corner * vec3(5.0, 21.0, 17.0))) + 0.12 * grain;
		energy += 0.11 * ridge;
	} else if (kind < 0.62) {
		base = mix(base, vec3(0.36, 0.245, 0.157), 0.41 * smoothstep(0.78, 1.0, vein));
		energy += 0.24 * ridge + 0.055 * vein;
	} else if (kind < 0.88) {
		float facet = smoothstep(0.12, 0.49, max(side.x, side.z)) * sky;
		energy = 0.34 + 0.21 * graze + 0.18 * sky + 0.13 * ridge + 0.16 * facet;
		energy *= 0.89 + 0.18 * smoothstep(-0.42, 0.45, corner.y);
		wear = 0.90 + 0.085 * vein + 0.07 * grain;
	} else {
		float wick = 1.0 - smoothstep(0.13, 0.50, abs(corner.y));
		base += vec3(0.01, 0.13, 0.064) * wick;
		energy = 0.62 + 0.24 * wick + 0.065 * grain;
		wear = 1.0;
	}
	vec3 tone = base * wear * energy;

	// Illuminate the actual stone and timber once, before the exposure is cached.
	float amber = 0.0;
	float ore = 0.0;
	float crystal_air = 0.0;
	float lantern_air = 0.0;
	float distance_to_face = length(p);
	vec3 ray = p / distance_to_face;
	for (int i = 0; i < 3; i++) {
		amber += pool(lamps[i] - p);
		ore += pool(seams[i] - p);
		crystal_air += scatter(seams[i], ray, distance_to_face);
	}
	for (int i = 0; i < 4; i++) {
		amber += 0.78 * pool(markers[i] - p);
		lantern_air += scatter(markers[i], ray, distance_to_face);
	}
	tone += (vec3(0.52, 0.229, 0.075) * amber + vec3(0.026, 0.128, 0.123) * ore) * (0.80 + 0.20 * vein);

	// Cool light filters down fissures. The footings disappear inside the mist.
	float depth = smoothstep(14.0, 75.0, height);
	float shaft = smoothstep(0.0, 1.0, 1.0 - abs(ray.x + ray.z * 0.30 + 0.13) * 2.35);
	vec3 haze = mix(vec3(0.049, 0.105, 0.155), vec3(0.085, 0.192, 0.23), shaft);
	haze = mix(haze, vec3(0.034, 0.083, 0.126), smoothstep(56.0, 97.0, height));
	tone = mix(tone, haze, depth * (kind > 0.88 ? 0.74 : 1.0));
	tone += vec3(0.019, 0.103, 0.12) * crystal_air + vec3(0.32, 0.149, 0.045) * lantern_air;

	// Diffuse light through two splits in the old roof. Near ledges cut it off.
	float cut = min(abs(ray.x - 0.33 * ray.z + 0.175), abs(ray.x + 0.18 * ray.z - 0.35));
	float spill = (1.0 - smoothstep(0.0, 0.14, cut)) * smoothstep(19.0, 43.0, height);
	float streak = 0.55 + 0.35 * pow(0.5 + 0.5 * cos(157.0 * cut), 4.0);
	tone += vec3(0.049, 0.078, 0.084) * spill * streak;
	vec2 edge = abs(SCREEN_UV - 0.5) * 2.0;
	float under_hud = smoothstep(0.51, 0.91, edge.x) * smoothstep(0.44, 0.93, edge.y);
	tone *= 1.0 - 0.36 * under_hud;
	ALBEDO = tone;
}
