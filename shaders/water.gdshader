shader_type spatial;

uniform int waves = 14;
uniform bool use_mirror = false;
uniform sampler2D mirror_tex : source_color, filter_linear, repeat_disable;
uniform vec3 sky_color : source_color = vec3(0.9, 0.7, 0.55);
varying vec3 wpos;

// Somme de vagues ; chaque longueur d'onde avance à sa vitesse réelle (sqrt(g*k)).
vec3 wave_sum(vec2 p, float t, int count) {
	float h = 0.0;
	vec2 grad = vec2(0.0);
	float len = 34.0;
	float amp = 0.28;
	float ang = 1.3;
	for (int i = 0; i < count; i++) {
		vec2 d = vec2(cos(ang), sin(ang));
		float k = 6.28318 / len;
		float ph = dot(d, p) * k + t * sqrt(9.81 * k);
		h += amp * sin(ph);
		grad += d * amp * k * cos(ph);
		len *= 0.87;
		amp *= 0.85;
		ang += 2.39996;
	}
	return vec3(h, grad);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += wave_sum(wpos.xz, TIME, min(waves, 8)).x;
}

void fragment() {
	vec3 s = wave_sum(wpos.xz, TIME, waves);
	vec3 n = normalize(vec3(-s.y, 1.0, -s.z));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fresnel = 0.02 + 0.98 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	float shore = smoothstep(26.0, 37.0, abs(wpos.x));
	vec3 base = mix(vec3(0.010, 0.085, 0.14), vec3(0.03, 0.36, 0.36), shore);
	float ripple = sin(wpos.x * 1.7 + TIME * 2.0) * sin(wpos.z * 1.3 - TIME * 1.6);
	float foam = smoothstep(0.55, 0.95, s.x + ripple * 0.12) + smoothstep(34.0, 38.0, abs(wpos.x) + ripple * 2.0 + s.x * 3.0);
	foam = clamp(foam, 0.0, 1.0);
	ALBEDO = mix(base * (1.0 - fresnel), vec3(0.85, 0.92, 0.95), foam);
	vec3 reflected = sky_color * 0.55;
	if (use_mirror) {
		vec2 ruv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + n.xz * 0.045;
		reflected = texture(mirror_tex, clamp(ruv, vec2(0.001), vec2(0.999))).rgb;
		ALBEDO *= 0.75;
	}
	EMISSION = reflected * clamp(fresnel * 1.4 + (use_mirror ? 0.12 : 0.0), 0.0, 1.0) * (1.0 - foam);
	ROUGHNESS = mix(0.08, 0.8, foam);
	SPECULAR = 0.6;
}
