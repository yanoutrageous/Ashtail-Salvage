shader_type canvas_item;

void fragment() {
	vec4 paper = texture(TEXTURE, UV);
	float value = dot(paper.rgb, vec3(0.30, 0.59, 0.11));
	vec3 ink_stock = mix(vec3(value), paper.rgb, 0.72) * vec3(0.94, 0.93, 0.96);
	COLOR = vec4(ink_stock, paper.a);
}
