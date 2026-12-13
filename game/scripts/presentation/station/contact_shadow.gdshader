shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float under = 1.0 - smoothstep(0.12, 1.0, dot(p, p));
	p.x = abs(p.x) - 0.29;
	p.y *= 0.82;
	float boot = 1.0 - smoothstep(0.0, 0.26, dot(p, p));
	ALBEDO = vec3(0.023,0.029,0.045);
	ALPHA = under * 0.35 + boot * 0.41;
}

