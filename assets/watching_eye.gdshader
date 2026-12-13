shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float reveal : hint_range(0.0, 1.0) = 0.0;
uniform float openness : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float lid = 0.70 * max(0.0, 1.0 - p.x * p.x / 0.81) * max(openness, 0.025);
	float extent = 1.0 - smoothstep(0.89, 0.94, abs(p.x));
	float outline = (1.0 - smoothstep(0.085, 0.105, abs(abs(p.y) - lid))) * extent;
	float inside = (1.0 - smoothstep(lid - 0.018, lid, abs(p.y))) * extent;
	vec2 iris_pos = vec2(p.x, p.y * 0.52);
	float radius = length(iris_pos);
	float iris = (1.0 - smoothstep(0.24, 0.265, radius)) * inside;
	float pupil = 1.0 - smoothstep(0.09, 0.11, radius);
	float glint = (1.0 - smoothstep(0.018, 0.032, length(iris_pos - vec2(-0.065, -0.075)))) * iris;
	vec3 eye_color = vec3(0.13, 0.004, 0.008);
	eye_color = mix(eye_color, vec3(0.48, 0.006, 0.01), iris);
	eye_color = mix(eye_color, vec3(0.006, 0.001, 0.001), pupil * iris);
	eye_color += vec3(0.55, 0.32, 0.28) * glint;
	ALBEDO = eye_color;
	EMISSION = eye_color * 0.04;
	ALPHA = max(outline, iris) * reveal;
}
