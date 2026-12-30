shader_type spatial;

// Only the handgrip should remain opaque on the original single-piece shaft.
uniform float socket = 0.8;
uniform vec4 enamel : source_color = vec4(0.08, 0.16, 0.34, 1.0);
varying float along;

void vertex() {
	along = -VERTEX.z;
}

void fragment() {
	if (along > socket) {
		discard;
	}
	ALBEDO = enamel.rgb;
	METALLIC = 0.4;
	ROUGHNESS = 0.36;
}
