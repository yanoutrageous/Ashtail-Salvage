shader_type canvas_item;
render_mode unshaded;

// Screen registration stays on the model camera. Sample in its texels.
// The thin dark contour separates a silhouette from the torch-lit floor.
uniform float light_gain = 1.10;
uniform float flash : hint_range(0, 1) = 0.0;
uniform vec4 flash_tint : source_color = vec4(1.0, 0.91, 0.68, 1.0);
// Local hit registered in sprite texels, independent of UI scaling.
uniform vec2 strike_at = vec2(0.0);
uniform vec2 strike_dir = vec2(0.0);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 center = texture(TEXTURE, UV);
	vec2 dx = vec2(TEXTURE_PIXEL_SIZE.x * 1.26, 0.0);
	vec2 dy = vec2(0.0, TEXTURE_PIXEL_SIZE.y);
	float n = texture(TEXTURE, UV - dy).a;
	float w = texture(TEXTURE, UV - dx).a;
	float s = texture(TEXTURE, UV + dy).a;
	float e = texture(TEXTURE, UV + dx).a;
	float cover = max(max(n, s), max(w, e));
	float rim = max(0.0, center.a - min(n, w));
	vec3 base = center.rgb * light_gain;
	base += vec3(0.39, 0.30, 0.16) * rim;
	vec3 line = vec3(0.067,0.055,0.090);
	if (flash > 0.001) {
		// Warm the struck facets rather than blanking the whole character.
		// A short travelling highlight follows the blow towards the rear.
		vec2 rel = ((UV - 0.5) / TEXTURE_PIXEL_SIZE - strike_at);
		float local = 1.0 - smoothstep(2.0, 51.0, length(rel));
		float plane = dot(rel,strike_dir);
		float direction = step(0.1,dot(strike_dir,strike_dir));
		float facet = direction * (1.0-smoothstep(2.0,10.0,abs(plane-(1.0-flash)*43.0)));
		float edge = max(0.0,center.a - min(min(n,w),min(e,s)));
		float strength = flash * (0.14 + 0.39*local + 0.18*facet + 0.25*edge);
		vec3 lit = flash_tint.rgb * (0.77+0.31*base) + 0.13*base;
		base = mix(base,lit,clamp(strength,0.0,0.96));
		line = mix(line,flash_tint.rgb,flash*(0.08+0.76*local));
	}
	COLOR = vec4(mix(line, base, smoothstep(0.18, 0.78, center.a)), max(center.a, cover * 0.92)) * tint;
}

