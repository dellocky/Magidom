shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

// Use the painted hue as a mask. Neutral cloth, metal and dark outlines
// remain unchanged while bright ice, embers and runes carry moving light.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color;
uniform float phase;
uniform float power : hint_range(0, 1) = 0.0;
uniform int band : hint_enum("Ice", "Flame", "Arcane") = 0;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 ink = texture(paint, UV).rgb;
	float chroma = min(ink.b, ink.g * 1.6) - ink.r;
	if (band == 1) {
		chroma = min(ink.r, ink.g * 2.6) - ink.b;
	} else if (band == 2) {
		chroma = min(ink.r, ink.b) - ink.g;
	}
	float mask = smoothstep(0.075, 0.44, chroma);
	float t = TIME * (band == 1 ? 4.9 : 2.3) + phase;
	float wave = dot(local, vec3(1.3, 4.8, 2.1)) - t + 0.65 * sin(local.x * 9.0 + t);
	float current = pow(0.5 + 0.5 * sin(wave), 4.0);
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = tint.rgb * (0.12 + current * 0.65 + edge * edge * 0.55);
	ALPHA = mask * (0.67 + 0.55 * power);
}
