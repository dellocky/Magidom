shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.2, 0.85, 1.0, 1.0);
uniform bool crystal = false;
varying vec3 point;

void vertex() {
	point = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	// Project a lattice in metres so wide walls retain the same rune size.
	vec2 uv = vec2(point.x + point.z * 0.63, point.y + point.z * 0.56);
	float time = TIME * 1.7;
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.3);
	vec2 cell = uv * mat2(vec2(0.87, 0.5), vec2(-0.87, 0.5));
	vec2 seam = abs(fract(cell) - 0.5);
	float dist = min(seam.x, seam.y);
	float line = 1.0 - smoothstep(0.006, 0.014 + min(fwidth(dist), 0.05), dist);
	float scan = pow(0.5 + 0.5 * sin(uv.y * 3.6 - time + 0.32 * sin(uv.x * 2.0)), 9.0);
	float pulse = 0.5 + 0.5 * sin(time + uv.x * 1.5);
	float mask = 0.08 + 0.4 * rim + line * (0.2 + pulse * 0.21) + scan * 0.14;
	if (crystal) {
		mask += 0.085 + 0.12 * sin(uv.y * 10.0 + uv.x * 5.0 + time);
	}
	ALBEDO = tint.rgb + vec3(0.32 * rim + 0.13 * scan);
	ALPHA = clamp(mask, 0.0, 0.88);
}
