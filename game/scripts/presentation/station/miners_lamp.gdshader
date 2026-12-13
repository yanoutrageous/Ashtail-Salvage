shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(1.0, 0.49, 0.12);
uniform float intensity = 0.38;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = dot(p, p);
	float glow = (1.0 - smoothstep(0.0,1.0,r)) / (1.0 + 11.0*r);
	ALBEDO = tint;
	ALPHA = intensity * glow;
}

