shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The picture of whoever was knocked out on paper: see scripts/paper_end.gd.

uniform sampler2D picture : source_color, filter_linear;
uniform float burnt = 0.0;      // from the bottom up, 1: all of it
uniform float rubbed = 0.0;     // by the eraser, from the top down in rows
uniform float rows = 5.0;
uniform vec4 part = vec4(0.2, 0.2, 0.6, 0.6);   // where on the picture the body is

float noise(vec2 p) {
	return (sin(p.x * 31.0 + sin(p.y * 17.0) * 2.0) + sin(p.y * 23.0 + p.x * 11.0) + sin((p.x - p.y) * 47.0)) / 6.0 + 0.5;
}

void fragment() {
	vec4 c = texture(picture, UV);
	vec2 at = (UV - part.xy) / part.zw;
	float there = step(0.5, c.a);
	vec3 color = c.rgb / max(c.a, 0.01);
	if (burnt > 0.0) {
		float left = (1.0 - at.y) + noise(UV * 1.5) * 0.35 - burnt * 1.4;
		there *= step(0.0, left);
		color = mix(vec3(1.0, 0.75, 0.15), color, smoothstep(0.0, 0.05, left) * 0.999);
		color *= mix(0.12, 1.0, smoothstep(0.04, 0.22, left) + (1.0 - smoothstep(0.02, 0.05, left)));
	}
	if (rubbed > 0.0) {
		float row = floor(at.y * rows + (noise(UV) - 0.5) * 0.25);
		float now = rubbed * rows;
		float x = mod(row, 2.0) < 0.5 ? at.x : 1.0 - at.x;
		there *= step(now - row, x + (noise(UV * 3.0) - 0.5) * 0.12);
	}
	ALBEDO = color;
	ALPHA = there;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
