shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Quad centered along local -Z. Rotate only its width toward the camera so
// the cutting edge has the same endpoints from every viewing angle.
uniform vec4 tint : source_color = vec4(0.06, 0.78, 1.0, 1.0);
uniform float power : hint_range(0, 1) = 0.0;
uniform float phase = 0.0;
uniform bool tapered = true;

void vertex() {
	vec3 axis = MODELVIEW_MATRIX[2].xyz;
	vec2 side = vec2(axis.y, -axis.x);
	side = length(side) > 0.0001 ? normalize(side) : vec2(1.0, 0.0);
	vec3 center = MODELVIEW_MATRIX[3].xyz - axis * VERTEX.x;
	center.xy += side * VERTEX.y * length(MODELVIEW_MATRIX[1].xyz);
	POSITION = PROJECTION_MATRIX * vec4(center, 1.0);
}

void fragment() {
	float u = UV.x;
	float y = UV.y * 2.0 - 1.0;
	float t = TIME * 5.5 + phase;
	float wave = u * 20.0 - t * 2.2;
	float pulse = pow(0.5 + 0.5 * cos(u * 9.0 - t), 6.0);
	float shape = tapered ? (1.0 - smoothstep(0.16, 1.04, u)) * (0.60 + 0.4 * smoothstep(0.0, 0.18, u)) : 0.65;
	float width = 0.018 + shape * (0.132 + 0.03 * power);
	float d = abs(y);
	float aa = min(0.09, max(0.008, fwidth(y)));
	float core = 1.0 - smoothstep(width * 0.25, width * 0.48 + aa, d);
	float glow = exp(-d * 5.0 / (0.28 + shape)) * (1.0 - d);
	float rim = 1.0 - smoothstep(0.0, aa + 0.042, abs(d - width));
	// Counter-wound streams travel from the emitter toward the tip.
	float spiral = sin(wave) * (0.47 + 0.068 * sin(wave * 2.3 + t)) * shape;
	float arcs = 1.0 - smoothstep(0.0, aa + 0.035, abs(d - abs(spiral)));
	float fade = smoothstep(0.0, 0.04, u) * (1.0 - smoothstep(0.95, 1.0, u));
	vec3 field = tint.rgb * (glow * 1.18 + rim * 0.54 + arcs * (0.65 + pulse));
	ALBEDO = (field + vec3(0.86, 0.98, 1.0) * core) * (1.0 + pulse * 0.42 + power * 0.48);
	ALPHA = fade;
}
