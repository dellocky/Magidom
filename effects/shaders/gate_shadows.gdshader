shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform bool portal = false;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float angle = atan(p.y, p.x);
	float coil = sin(angle * 8.0 + radius * 14.0 + TIME * 2.1);
	float wave = sin(angle * 15.0 - radius * 11.0 + TIME * 2.6 + 2.4 * coil);
	float tendrils = smoothstep(-0.4, 0.93, wave) * (0.6 + 0.4 * coil);
	float rim = smoothstep(0.89, 0.97, radius) * (1.0 - smoothstep(0.97, 1.0, radius));
	vec3 dark = vec3(0.022, 0.003, 0.058);
	ALBEDO = dark + vec3(0.17, 0.018, 0.28) * tendrils + vec3(0.5, 0.09, 0.87) * rim;
	ALPHA = (1.0 - smoothstep(0.975, 1.0, radius)) * (portal ? 1.0 : 0.32 + 0.48 * tendrils + 0.18 * rim);
	if (portal) {
		ALBEDO *= 0.14 + 1.7 * pow(radius, 4.0);
	}
}
