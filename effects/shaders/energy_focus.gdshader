shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// A small camera-facing light field, centered on a weapon socket. Particles
// are evaluated in the quad so each socket needs only one draw call.
uniform vec4 tint : source_color = vec4(0.15, 0.8, 1.0, 1.0);
uniform float phase = 0.0;
uniform float power : hint_range(0, 1) = 0.0;
uniform int style : hint_enum("Arc","Seal","Pollen","Embers","Wisp") = 0;
uniform float gain = 1.0;
uniform bool flush = false;

void vertex() {
	float size = length(MODELVIEW_MATRIX[0].xyz);
	vec3 center = MODELVIEW_MATRIX[3].xyz;
	// Lift the glow slightly off the surface without drawing through scenery.
	center.z += size * 0.075;
	center.xy += VERTEX.xy * size * (1.0 + power * 0.18);
	POSITION = PROJECTION_MATRIX * (flush ? MODELVIEW_MATRIX * vec4(VERTEX, 1.0) : vec4(center, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float t = TIME + phase;
	float r = length(p);
	float aa = clamp(fwidth(r), 0.008, 0.095);
	float beat = sin(t * 4.2) * 0.09 + power * 0.5;
	float flare = exp(-6.0 * r) * (1.15 + beat);
	float hot = exp(-22.0 * r);
	float detail = 0.0;
	if (style <= 1) {
		float a = atan(p.y, p.x + 0.00001);
		float ring = 0.46 + 0.028 * sin(3.0 * t);
		float arc = smoothstep(-0.35, -0.16, cos(a * 3.0 - t * 2.6));
		detail = arc * (1.0 - smoothstep(0.008, 0.018 + aa, abs(r - ring))) * 0.76;
		detail += pow(max(0.0, 1.0 - abs(p.y)), 36.0) * exp(-3.5 * abs(p.x));
		if (style == 1) {
			float spokes = smoothstep(0.85, 0.96, cos(a * 12.0 + t * 1.5));
			detail += spokes * (1.0 - smoothstep(0.02, 0.07 + aa, abs(r - ring * 1.28)));
		}
	}
	for (int i = 0; i < 7; i++) {
		float k = float(i);
		float life = fract(t * (0.48 + k * 0.036) + k * 0.618);
		float a = k * 2.4 + t * (style == 4 ? -1.8 : 1.15);
		vec2 q = vec2(sin(a), cos(a)) * (0.16 + 0.68 * life);
		if (style == 3) {
			q = vec2(0.35 * sin(4.2 * k + life * 2.5), 0.24 - life * 1.1);
		}
		vec2 offset = p - q;
		if (style == 3) { offset.y *= 0.54; }
		float particle = 1.0 - smoothstep(0.006, 0.043 + aa, length(offset));
		detail += particle * sin(3.14159 * life) * (0.95 + power);
	}
	float edge = 1.0 - smoothstep(0.78, 1.0, r);
	ALBEDO = tint.rgb * (flare + detail) + vec3(1.0) * (hot + detail * 0.13);
	ALPHA = edge * gain * (0.81 + beat);
}
