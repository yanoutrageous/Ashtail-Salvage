shader_type canvas_item;
render_mode unshaded;
uniform bool control_hardware = false;

void fragment() {
	vec3 paint = COLOR.rgb;
	float lacquer = smoothstep(0.014, 0.075, min(paint.g - paint.r, paint.g - paint.b * 0.94));
	float value = dot(paint, vec3(0.2126, 0.7152, 0.0722));
	if (control_hardware) {
		float enamel = smoothstep(0.03, 0.1, min(paint.g - paint.r, paint.b - paint.r));
		vec3 metal = mix(vec3(0.14, 0.12, 0.09), vec3(0.88, 0.75, 0.51), smoothstep(0.07, 0.86, value));
		COLOR.rgb = mix(paint, metal, enamel);
	} else {
		COLOR.rgb = mix(paint, mix(vec3(value), paint, 0.34) * 0.89, lacquer);
	}
}
