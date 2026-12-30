shader_type spatial;
render_mode cull_disabled;
uniform bool pit;
uniform bool tether;

void vertex() {
	if (tether) {
		float u = VERTEX.y + 0.5;
		VERTEX.xz += vec2(0.15 * sin(8.0 * u - TIME * 4.0), 0.17 * cos(5.0 * u + TIME * 3.0)) * sin(3.14159 * u);
	}
}

void fragment() {
	float wave = 0.5 + 0.5 * sin(UV.x * 25.0 - TIME * 6.0);
	float ridge = smoothstep(0.25, 0.9, UV.y);
	vec3 dark = pit ? vec3(0.105, 0.009, 0.19) : vec3(0.32, 0.012, 0.043);
	vec3 bright = pit ? vec3(0.68, 0.07, 0.86) : vec3(0.94, 0.115, 0.19);
	float detail = pit ? smoothstep(0.33, 0.46, abs(fract(UV.x * 8.0) - 0.5)) : 0.0;
	ALBEDO = mix(dark, bright, 0.21 * wave + 0.43 * ridge + 0.22 * detail);
	ROUGHNESS = 0.25;
	EMISSION = bright * (0.08 + 0.2 * wave * ridge);
}
