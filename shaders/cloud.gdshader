shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec3 tint : source_color = vec3(1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = vnoise(UV * vec2(7.0, 4.0) + TIME * 0.05) * 0.65 + vnoise(UV * vec2(17.0, 9.0)) * 0.35;
	ALBEDO = tint * (1.05 - UV.y * 0.25);
	ALPHA = clamp((1.0 - length(p)) * 1.6 + n - 0.75, 0.0, 1.0) * 0.75;
}
