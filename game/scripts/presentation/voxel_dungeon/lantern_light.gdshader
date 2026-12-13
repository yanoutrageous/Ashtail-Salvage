shader_type canvas_item;

// This pass is below actors, loot, danger previews and all input UI.
// Measure in the same orthographic floor coordinates as the cached room.
uniform vec4 frame;
uniform vec3 light_tint : source_color;
uniform float tick = 0.0;
uniform float offset = 0.0;
uniform float atmosphere = 0.0;
uniform float beam = 0.0;

float speck(vec2 grid) {
	vec3 t = fract(grid.xyx * vec3(.1031, .1030, .0973));
	t += dot(t, t.yzx + 33.33);
	return fract((t.x + t.y) * t.z);
}

void fragment() {
	vec4 base = COLOR;
	vec2 p = (UV * frame.zw + frame.xy - 0.5) * vec2(19.30,14.77);
	vec2 pos = floor(p * 24.0) / 24.0;
	vec2 lamplight = abs(vec2(pos.x,pos.y + 0.68)) - vec2(2.22,5.104);
	vec2 sides = abs(vec2(pos.x,pos.y + 0.78)) - vec2(7.02,1.9);
	vec2 delta = dot(lamplight,lamplight) < dot(sides,sides) ? lamplight : sides;
	float d2 = dot(delta,delta);
	float glow = 0.90 * exp(-d2 * 17.0) + 0.28 * exp(-d2 * 1.35) + 0.12 * exp(-d2 * 0.33);
	float phase = offset + tick * 2.13 + 1.31 * floor(pos.x / 4.0) + 1.9 * floor(pos.y / 4.0);
	glow *= 0.96 + 0.036 * sin(phase) + 0.021 * cos(phase * 1.76);
	// A soft pool on the floor below the lamp housing.
	delta.y -= 0.92 * sign(p.y + 0.77);
	float pool = 0.11 * exp(-dot(delta,delta) * 0.95);
	vec3 light = glow * light_tint + pool * light_tint * light_tint;
	light += 0.12 * vec3(1,0.93,0.76) * exp(-d2 * 31.0);

	// Broken light from one of the two upper shafts. Quantising the beam
	// edge to the stonework keeps the same grain as the voxel models.
	vec2 shaft = vec2(pos.x * (offset>3.1 ? 1.0 : -1.0),pos.y);
	float arc = shaft.x + 0.39 * shaft.y - 1.25;
	float strip = smoothstep(0.93,1.0,0.5 + 0.5 * cos(arc * 3.8 + 0.11 * sin(tick * 0.33)));
	float rays = exp(-arc*arc*0.14) * (0.067 + 0.037 * strip);
	float fade = (1.0 - smoothstep(-6.7,4.7,p.y)) * smoothstep(-8.1,-6.4,p.y);
	light += vec3(0.64,0.84,1.0) * rays * fade * beam;
	if (atmosphere > 0.0) {
		vec2 cell = pos * vec2(0.78,0.66);
		float rng = speck(floor(cell) + offset);
		vec2 local = fract(cell) - vec2(0.50 + sin(tick * 0.89 + 61.0*rng)*0.32,fract(rng*40.0 - tick*0.16));
		float life = 0.5 + 0.5*cos((rng*0.35+0.78)*tick*1.4 + 48.0*rng);
		float dust = (1.0 - step(0.035,max(abs(local.x),abs(local.y)))) * life * step(0.62,rng);
		light += dust * atmosphere * (vec3(.8,.72,.42) + light_tint*glow) * (0.25 + rays * 2.9 + pool * 3.0);
	}
	COLOR.rgb = base.rgb + (1.0 - base.rgb) * light;
	COLOR.a = base.a;
}

