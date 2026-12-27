shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float strength = 1.0;
uniform float rush = 0.0;
uniform float rays = 0.0;
uniform vec2 sun_uv = vec2(0.5, 0.3);
uniform float flash = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	float r2 = dot(d, d);
	vec2 fringe = d * r2 * 0.008 * strength;
	vec3 col = vec3(texture(screen_tex, uv + fringe).r, texture(screen_tex, uv).g, texture(screen_tex, uv - fringe).b);
	if (rush > 0.0) {
		vec3 acc = col;
		for (int i = 1; i <= 5; i++) {
			acc += texture(screen_tex, uv - d * float(i) * 0.012).rgb;
		}
		col = mix(col, acc / 6.0, clamp(r2 * 4.0, 0.0, 1.0) * rush);
	}
	// Rayons du soleil (espace écran) en qualité Extrême.
	if (rays > 0.0) {
		vec2 stp = (sun_uv - uv) / 24.0;
		vec2 at = uv;
		float light = 0.0;
		float weight = 1.0;
		for (int i = 0; i < 24; i++) {
			at += stp;
			vec3 c = texture(screen_tex, at).rgb;
			light += max(dot(c, vec3(0.299, 0.587, 0.114)) - 0.72, 0.0) * weight;
			weight *= 0.93;
		}
		col += vec3(1.0, 0.82, 0.55) * light * 0.2 * rays;
		// Contraste et saturation renforcés.
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(vec3(lum), col, 1.14);
		col = (col - 0.5) * 1.05 + 0.5;
	}
	col += vec3(1.0, 0.75, 0.35) * flash * r2 * 1.6;
	// Ombres bleutées, hautes lumières chaudes, vignettage, grain.
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	col *= mix(vec3(1.0), mix(vec3(0.92, 0.98, 1.10), vec3(1.07, 1.0, 0.92), smoothstep(0.15, 0.75, l)), strength);
	col *= 1.0 - r2 * 0.55 * strength;
	float g = fract(sin(dot(uv * (1.0 + fract(TIME)), vec2(12.9898, 78.233))) * 43758.5453);
	col += (g - 0.5) * 0.025 * strength;
	COLOR = vec4(col, 1.0);
}
