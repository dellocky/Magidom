shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.12, 0.82, 1.0, 1.0);
uniform float phase = 0.0;
uniform float power : hint_range(0, 1) = 0.0;
uniform bool radial = false;
varying float along;

void vertex() {
	along = radial ? atan(VERTEX.z, VERTEX.x + 0.00001) : dot(VERTEX, vec3(1.0, 1.3, -0.8));
}

void fragment() {
	float t = TIME * 5.0 + phase;
	float sweep = pow(0.5 + 0.5 * sin(along * 7.0 - t), 5.0);
	float current = sin(along * 32.0 - t * 1.7);
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	ALBEDO = tint.rgb * (0.72 + sweep * 1.2 + current * 0.12) + vec3(0.4) * rim;
	ALPHA = 0.52 + 0.26 * sweep + power * 0.2;
}
