shader_type canvas_item;
render_mode unshaded;

// Screen registration stays on the model camera. Sample in its texels.
// The thin dark contour separates a silhouette from the torch-lit floor.
uniform float light_gain = 1.10;
uniform float flash : hint_range(0, 1) = 0.0;
uniform vec4 flash_tint : source_color = vec4(1.0, 0.91, 0.68, 1.0);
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
	base = mix(base, flash_tint.rgb, flash);
	vec3 line = mix(vec3(0.067, 0.055, 0.090), flash_tint.rgb, flash * 0.35);
	COLOR = vec4(mix(line, base, smoothstep(0.18, 0.78, center.a)), max(center.a, cover * 0.92)) * tint;
}

