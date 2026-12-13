shader_type canvas_item;
render_mode unshaded;

uniform vec2 origin = vec2(0.5);
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// Keep the edge aligned to a six-pixel grid at the design resolution.
	vec2 cell = floor(UV * vec2(214.0, 120.0)) / vec2(214.0, 120.0);
	float d = length((cell - origin) * vec2(1.78, 1.0));
	float r = mix(0.04, 1.62, progress);
	float rim = 1.0 - smoothstep(0.0, 0.07, abs(d - r));
	COLOR = vec4(vec3(0.025, 0.035, 0.048) + rim * vec3(0.19, 0.12, 0.04),
		smoothstep(r - 0.19, r + 0.09, d) * (1.0 - smoothstep(0.38, 1.0, progress)));
}
