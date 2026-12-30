shader_type spatial;
render_mode cull_disabled;

float line_distance(vec2 p, vec2 a, vec2 b) {
	vec2 axis = b - a;
	return length(p - a - axis * clamp(dot(p - a, axis) / dot(axis, axis), 0.0, 1.0));
}

// An inked eye inside a forked sacrificial brand, on the exposed sternum.
float brand(vec2 p) {
	p.x = abs(p.x);
	float ring = abs(length(p) - 0.68);
	float horn = line_distance(p, vec2(0.28, 0.56), vec2(0.66, 1.0));
	float point = line_distance(p, vec2(0.0, -1.31), vec2(0.47, -0.46));
	float eye = abs(length(p * vec2(1.0, 1.78)) - 0.41);
	float slit = length(p * vec2(1.0, 0.46)) - 0.045;
	float ink = min(min(ring, horn), min(point, min(eye, slit)));
	return 1.0 - smoothstep(0.043, 0.08 + fwidth(ink), ink);
}

void fragment() {
	float x = UV.x;
	float y = UV.y;
	float z = UV2.x;
	float w = abs(x);
	vec3 skin = vec3(0.295, 0.164, 0.077);
	vec3 leather = vec3(0.057, 0.018, 0.012);
	vec3 brass = vec3(0.51, 0.24, 0.055);
	vec3 robe = mix(vec3(0.094, 0.002, 0.008), vec3(0.42, 0.011, 0.022), smoothstep(0.02, 0.78, y));
	robe *= 0.92 + 0.08 * sin(112.0 * x + 11.0 * sin(9.0 * y) + z * 43.0);
	vec3 dye = robe;
	float torn = 0.003 * sin(y * 316.0) + 0.002 * sin(y * 701.0);
	bool face = (y > 0.883 && w < 0.065 && z > -0.049) || (y > 0.837 && w < 0.035 && z > -0.039)
		|| (y > 0.858 && w < 0.05 && z > 0.032);
	bool arms = w > 0.172 + torn || (w > 0.14 + torn && y > 0.725 && y < 0.798 && z > -0.028);
	if (face || arms || (y < 0.085 && z > 0.01)) {
		dye = skin;
		if (face && z > 0.05) {
			vec2 eye = vec2(w - 0.019, y - 0.935);
			float lid = length(eye * vec2(0.49, 1.0));
			dye *= 0.64 + 0.36 * smoothstep(0.004, 0.012, lid);
			if (lid < 0.004) dye = vec3(0.45, 0.32, 0.19);
			if (lid < 0.004 && abs(eye.x) < 0.0037) dye = vec3(0.018, 0.009, 0.005);
			if (abs(eye.y - 0.011 - 0.15 * eye.x) + abs(eye.x) * 0.13 < 0.0025) dye = leather;
			if (length(vec2(w * 0.17, y - 0.897)) < 0.0036) dye *= vec3(0.7, 0.45, 0.5);
		}
	} else if (z > 0.04 && y > 0.646 + 0.008 * sin(181.0*x) && y < 0.777 + 0.006 * sin(202.0*x)) {
		float gap = abs(x - 0.008 - (y - 0.722) * 0.27) - 0.051 + 4.6 * pow(abs(y - 0.73), 2.0) + torn;
		if (gap < 0.0) {
			dye = mix(skin, vec3(0.033, 0.006, 0.006), brand((UV - vec2(0.01, 0.726)) / 0.042));
		} else if (gap < 0.004) {
			dye = vec3(0.185, 0.009, 0.007);
		}
	}
	if (w < 0.11 && abs(y - 0.593) < 0.024) {
		dye = leather;
		if (w < 0.019 && z > 0.08) dye = brass;
	}
	if (abs(w - 0.297) < 0.017) dye = leather;
	if (z > 0.042 && length(vec2(x * 1.38, y - 0.809)) < 0.019) dye = brass;
	ALBEDO = dye;
	ROUGHNESS = 0.86;
	SPECULAR = 0.19;
}
