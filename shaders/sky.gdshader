shader_type sky;

uniform vec3 sky_top : source_color = vec3(0.16, 0.36, 0.66);
uniform vec3 horizon : source_color = vec3(0.93, 0.72, 0.55);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

uniform bool use_pano = false;
uniform sampler2D pano : source_color, filter_linear_mipmap, repeat_enable;
uniform float rotation_u = 0.0;
uniform vec3 tint : source_color = vec3(1.0);

void sky() {
	if (use_pano) {
		vec3 photo = texture(pano, vec2(fract(SKY_COORDS.x + rotation_u), SKY_COORDS.y)).rgb * tint;
		COLOR = mix(horizon, photo, smoothstep(-0.02, 0.07, EYEDIR.y));
	} else {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(horizon, sky_top, pow(h, 0.45));
	float glow = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	col += LIGHT0_COLOR * (pow(glow, 8.0) * 0.25 + pow(glow, 900.0) * 3.0);
	if (EYEDIR.y > 0.02) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.15) * 2.2;
		float n = vnoise(uv) * 0.55 + vnoise(uv * 2.3) * 0.3 + vnoise(uv * 5.1) * 0.15;
		float c = smoothstep(0.52, 0.78, n) * smoothstep(0.02, 0.2, EYEDIR.y);
		col = mix(col, mix(horizon, vec3(1.0), 0.55) + LIGHT0_COLOR * pow(glow, 4.0) * 0.4, c * 0.8);
	}
	COLOR = col;
	}
}
