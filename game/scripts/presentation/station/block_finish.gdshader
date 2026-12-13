shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 chip_position;
varying vec3 block_normal;
varying vec4 tint;

float block_hash(vec3 v) {
	v = fract(v * vec3(0.1031,0.1030,0.0973));
	v += dot(v, v.yxz + 33.33);
	return fract((v.x + v.y) * v.z);
}

void vertex() {
	chip_position = VERTEX;
	block_normal = NORMAL;
	tint = COLOR;
}

void fragment() {
	float kind = floor(tint.a * 8.0 + 0.5);
	vec3 p = chip_position;
	float pore = block_hash(floor(p * 38.0));
	float fleck = block_hash(floor(p * 16.0));
	float cluster = block_hash(floor(p * vec3(6.0, 8.0, 6.0)));
	vec2 edge = min(UV, vec2(1.0) - UV) * UV2;
	float dist = min(edge.x, edge.y);
	float aa = max(fwidth(dist), 0.0001);
	float lip = 1.0 - smoothstep(0.004, 0.011 + aa, dist);
	float seam = 1.0 - smoothstep(0.0001, 0.004 + 0.38 * aa, dist);
	vec3 color = tint.rgb * (0.915 + 0.055 * pore + 0.062 * fleck + 0.06 * cluster);
	float rough = 0.83;
	float spec = 0.18;
	float metal = 0.0;
	float bevel = 0.058;
	EMISSION = vec3(0.0);

	if (kind < 0.5) {
		float grit = block_hash(floor(p * 9.0 + vec3(cluster, 0.0, 0.0)));
		color *= (0.874 + 0.13 * grit + 0.092 * fleck + 0.08 * cluster);
		color *= 1.0 - 0.19 * step(0.966, pore);
		rough = 0.73 + 0.21 * cluster;
		if (block_normal.y > 0.9) {
			color *= mix(vec3(0.88, 0.96, 1.06), vec3(1.08, 1.01, 0.94), grit);
		}
	} else if (kind < 1.5) {
		// Long stepped veins follow the dominant face dimension.
		vec2 meters = UV * UV2;
		float vein = block_hash(floor(vec3(UV2.x > UV2.y ? meters : meters.yx, 1.0) * vec3(4.0, 44.0, 1.0)));
		color *= 0.82 + 0.32 * vein + 0.05 * pore;
		color.b *= 0.91 + 0.08 * fleck;
		rough = 0.76;
		bevel = 0.088;
	} else if (kind < 3.5) {
		metal = kind < 2.5 ? 0.28 : 0.32;
		spec = 0.52;
		rough = 0.35 + 0.17 * fleck + 0.11 * cluster;
		bevel = 0.136 + 0.10 * cluster;
		color = mix(color, color * vec3(1.15, 0.73, 0.44), step(0.86, fleck) * step(0.74, cluster));
	} else if (kind < 4.5) {
		rough = 1.0;
		bevel = 0.012;
		seam = 0.0;
		color *= 0.922 + 0.165 * fleck;
		EMISSION = color * 0.052;
	} else if (kind < 5.5) {
		spec = 0.44;
		rough = 0.36;
		bevel = 0.093;
	} else {
		EMISSION = tint.rgb * (kind < 6.5 ? 1.26 : 0.94);
		color = vec3(0.0);
		metal = 0.0;
		spec = 0.0;
		bevel = 0.0;
	}
	color += bevel * max(0.0, lip - 0.85 * seam) * (0.68 + 0.42 * pore) * max(0.25, block_normal.y + 0.65);
	color *= 1.0 - 0.135 * seam;
	ALBEDO = color;
	METALLIC = metal;
	SPECULAR = spec;
	ROUGHNESS = rough;
}

