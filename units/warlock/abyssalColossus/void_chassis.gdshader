shader_type spatial;

uniform vec4 tint : source_color;
uniform float phase;
uniform float power = 0.0;
uniform bool gate_reach = false;
uniform bool crossing = false;
uniform float portal_z;
uniform vec3 aperture_center;
uniform vec2 aperture = vec2(1.0);
varying float plane_distance;
varying vec2 aperture_xy;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	plane_distance = world.z - portal_z;
	aperture_xy = (world.xy - aperture_center.xy) / aperture;
}

// The skinned mesh packs alloy, muscle and lit insets into three UV.x
// bands. UV.y follows bind height so pulses stay on the skin as it flexes.
void fragment() {
	// The back chains curl forward beyond the mouth's edges. Keep those
	// surfaces (band + 2) in the void until the playable unit takes over.
	if (crossing && (plane_distance < 0.0 || UV.x > 1.5 || (!gate_reach && length(aperture_xy) > 1.0))) {
		discard;
	}
	// While the hands pry the portal open, the shoulder pylons are still
	// on the other side. End the projection behind the elbow guards.
	if (gate_reach && UV.y > 0.54) {
		discard;
	}
	float pulse = sin(TIME * 3.8 + phase - UV.y * 13.0) * 0.5 + 0.5;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = COLOR.rgb;
	float band = mod(UV.x, 2.0);
	if (band > 0.7) {
		EMISSION = COLOR.rgb * (1.6 + 1.2 * pulse + 2.8 * power);
	} else if (band > 0.2) {
		ROUGHNESS = 0.34;
		ALBEDO *= 0.88 + 0.12 * sin(UV.y * 530.0);
		EMISSION = COLOR.rgb * (0.18 + pulse * 0.38 + power) + tint.rgb * rim * 0.32;
	} else {
		METALLIC = 0.36;
		ROUGHNESS = 0.42;
		EMISSION = tint.rgb * rim * (0.14 + 0.15 * power);
	}
	if (crossing) {
		EMISSION += vec3(0.81, 0.14, 1.0) * (1.0 - smoothstep(0.0, 0.16, plane_distance));
	}
}
