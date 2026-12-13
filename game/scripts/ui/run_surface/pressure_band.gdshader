shader_type canvas_item;
render_mode unshaded;

uniform float ratio : hint_range(0., 1.) = 0.0;

void fragment() {
	vec3 ink = COLOR.rgb;
	vec2 px = max(fwidth(UV), vec2(0.0001));
	float edge = step(UV.x, ratio);
	float metal = step(1.0 - px.y * 1.4, UV.y) + step(UV.y, px.y * 1.2);
	float notch = step(abs(fract(UV.x * 5.0 + 0.5) - 0.5), px.x * 4.8);
	float hatch = notch * step(UV.y, px.y * 3.7);
	vec3 body = mix(vec3(0.035, 0.052, 0.067), ink * 0.35 + vec3(0.038), edge);
	body += metal * (0.078 + ink * 0.08);
	body += hatch * (0.12 + ink * 0.36);
	COLOR = vec4(body, 1.0);
}

