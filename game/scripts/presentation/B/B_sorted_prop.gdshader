shader_type canvas_item;
render_mode unshaded;

// The crop supplies coverage. Its colour comes from the lit room at the same pixel,
// so torchlight and cast shadows stay continuous across the actor sorting boundary.
uniform sampler2D room_color : source_color, filter_linear, repeat_disable;
uniform vec2 uv_origin;
uniform vec2 uv_extent;

void fragment() {
	float coverage = texture(TEXTURE, UV).a;
	vec3 lit_color = texture(room_color, uv_origin + UV * uv_extent).rgb;
	COLOR = vec4(lit_color, coverage);
}
