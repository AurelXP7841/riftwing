shader_type spatial;
render_mode cull_back;

uniform bool textured = false;
uniform sampler2D rock_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_nor : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_nor : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying vec3 wnrm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 triplanar(sampler2D tex, vec3 p, vec3 w, float scale) {
	return texture(tex, p.zy * scale).rgb * w.x + texture(tex, p.xz * scale).rgb * w.y + texture(tex, p.xy * scale).rgb * w.z;
}

// Normales triplanaires en repère monde.
vec3 detail_normal(vec3 p, vec3 n, vec3 w, float flat_amount) {
	vec2 x = texture(rock_nor, p.zy * 0.085).rg * 2.0 - 1.0;
	vec2 y = mix(texture(rock_nor, p.xz * 0.085).rg, texture(grass_nor, p.xz * 0.16).rg, flat_amount) * 2.0 - 1.0;
	vec2 z = texture(rock_nor, p.xy * 0.085).rg * 2.0 - 1.0;
	vec3 bump = vec3(0.0, x.y, x.x) * w.x + vec3(y.x, 0.0, -y.y) * w.y + vec3(z.x, z.y, 0.0) * w.z;
	return normalize(n + bump * 1.2);
}

void fragment() {
	// La caméra miroir est sous l'eau : on masque ce qui est immergé.
	if (CAMERA_POSITION_WORLD.y < 0.0 && wpos.y < 0.0) {
		discard;
	}
	// Projection triplanaire : pas d'étirement sur les falaises.
	vec3 w = abs(wnrm);
	w /= w.x + w.y + w.z;
	float n = vnoise(wpos.zy * 0.22) * w.x + vnoise(wpos.xz * 0.22) * w.y + vnoise(wpos.xy * 0.22) * w.z;
	float fine = vnoise(wpos.zy * 1.3) * w.x + vnoise(wpos.xz * 1.3) * w.y + vnoise(wpos.xy * 1.3) * w.z;
	float strata = 0.5 + 0.5 * sin(wpos.y * 0.7 + n * 5.0);
	vec3 col = mix(vec3(0.20, 0.17, 0.16), vec3(0.42, 0.34, 0.27), strata * 0.6 + n * 0.4);
	col *= 0.8 + fine * 0.4;
	float flat_amount = smoothstep(0.62, 0.82, wnrm.y);
	col = mix(col, vec3(0.10, 0.23, 0.08) * (0.7 + fine * 0.6), flat_amount * (1.0 - smoothstep(26.0, 40.0, wpos.y + n * 8.0)));
	float snow = smoothstep(44.0, 52.0, wpos.y + n * 10.0) * smoothstep(0.45, 0.7, wnrm.y);
	col = mix(col, vec3(0.90, 0.93, 0.98), snow);
	col = mix(col, vec3(0.62, 0.52, 0.34), (1.0 - smoothstep(0.8, 2.6, wpos.y)) * flat_amount);
	if (textured) {
		vec3 rock = triplanar(rock_diff, wpos, w, 0.085) * (0.8 + 0.4 * strata);
		vec3 grass = triplanar(grass_diff, wpos, w, 0.16);
		col = mix(rock, grass, flat_amount * (1.0 - smoothstep(26.0, 40.0, wpos.y + n * 8.0)));
		col = mix(col, triplanar(snow_diff, wpos, w, 0.07), snow);
		col = mix(col, triplanar(sand_diff, wpos, w, 0.2), (1.0 - smoothstep(0.8, 2.6, wpos.y)) * flat_amount);
		NORMAL = normalize((VIEW_MATRIX * vec4(detail_normal(wpos, normalize(wnrm), w, flat_amount), 0.0)).xyz);
	}
	float wet = 1.0 - smoothstep(0.2, 1.6, wpos.y);
	ALBEDO = col * (1.0 - wet * 0.55);
	ROUGHNESS = mix(mix(0.95, 0.6, snow), 0.2, wet);
}
