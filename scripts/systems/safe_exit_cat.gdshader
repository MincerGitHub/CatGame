shader_type spatial;
render_mode unshaded, blend_mix, shadows_disabled;

uniform vec4 tint : source_color;
uniform float brightness = 1.0;

void fragment() {
	float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 2.0);
	float light = 0.78 + 0.22 * dot(NORMAL, normalize(vec3(-0.4, 0.8, 0.5)));
	vec3 glow = mix(tint.rgb, tint.gbr, 0.28 + 0.22 * sin(TIME * 0.65 + VERTEX.y * 3.0));
	ALBEDO = (glow * light + rim * 0.5) * brightness;
	ALPHA = tint.a + rim * 0.18;
}
