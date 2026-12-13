shader_type canvas_item;
render_mode unshaded;

uniform vec2 centre = vec2(0.5, 0.48);
uniform float radius = 0.75;

void fragment(){
	vec3 rgb = COLOR.rgb;
	vec2 d = (UV - centre) * vec2(1.05, 0.86);
	float vignette = smoothstep(0.21, radius, length(d));
	float low = 1.0 - smoothstep(0.035,0.39,max(max(rgb.r,rgb.g),rgb.b));
	vec3 shadow = vec3(0.008,0.011,0.022) * low;
	// Preserve the UI layer and the lightest tones of the station lanterns.
	COLOR.rgb = rgb * (1.0 - vec3(0.42, 0.34, 0.25) * vignette) + shadow;
}

