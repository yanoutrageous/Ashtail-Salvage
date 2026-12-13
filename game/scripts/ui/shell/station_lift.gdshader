shader_type canvas_item;
render_mode unshaded;

// Both plates are in viewport space. The controls and their focus targets stay
// at rest, so interrupting the lift cannot leave a page partially off screen.
uniform sampler2D destination : hint_screen_texture, repeat_disable, filter_nearest;
uniform bool rising = false;
uniform float progress : hint_range(0., 1.) = 0.0;

uniform sampler2D sill : source_color, repeat_disable, filter_linear;

void fragment() {
	// Read the courtyard at the top, the mine at the bottom. The threshold is
	// built from the same voxel blocks as the courtyard and the shaft.
	float e = smoothstep(0.,1.,progress);
	float slide = floor((rising ? 1.-e : e)*812.)/720.;
	float y = SCREEN_UV.y + slide;
	float seam_y = (y-1.0)*720.0;
	vec3 col;
	if (seam_y < 0.0 || seam_y >= 92.0) {
		bool above = seam_y < 0.0;
		vec2 coords = vec2(SCREEN_UV.x, above ? y : y-812./720.);
		col = above == rising ? texture(destination, coords).rgb : texture(TEXTURE, coords).rgb;
		float dist = above ? -seam_y : seam_y-92.;
		col *= 0.57 + 0.43 * smoothstep(0.,54.,dist);
	} else {
		vec2 uv = vec2(SCREEN_UV.x, seam_y/92.0);
		col = texture(sill, uv).rgb * 0.86;
		vec2 delta = vec2((fract(uv.x * 3.5 - 0.25) - 0.5) * 365.71, (uv.y-0.5)*92.0);
		float glow = (1.0 - smoothstep(28.0, 46.0, abs(delta.y))) / (1.0 + dot(delta,delta)*0.0016);
		col += vec3(0.62,0.29,0.063)*glow;
	}
	COLOR=vec4(col,1.);
}
