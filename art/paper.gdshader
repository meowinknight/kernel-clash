shader_type spatial;
render_mode unshaded, cull_disabled, alpha_to_coverage;
// A flat fighter's picture, see tools/larry.py: red is ink, green is covered, blue the distance to the edge.

uniform sampler2D art : filter_linear_mipmap_anisotropic;
uniform bool back = false;      // the white paper that shows around the drawing
uniform bool picked = false;    // selected by Suzanne: an orange line around that
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float crumple = 0.0;

float fold(vec2 p) {            // creases, as a height between 0 and 1
	float a = abs(fract(p.x * 1.7 + p.y * 0.9) * 2.0 - 1.0);
	float b = abs(fract(p.y * 2.3 - p.x * 1.1 + 0.3) * 2.0 - 1.0);
	return (a + b) * 0.5;
}

varying float crease;

void vertex() {
	crease = fold(VERTEX.zy);
	VERTEX.x += (crease - 0.5) * 0.35 * crumple;
	VERTEX.zy += vec2(crease - 0.5, fold(VERTEX.yz) - 0.5) * 0.2 * crumple;
}

void fragment() {
	vec3 c = texture(art, UV).rgb;
	vec3 color = mix(vec3(0.012), vec3(0.93), c.r);
	float cover = c.g;
	if (back) {
		float edge = picked ? 0.3 : 0.62;
		cover = clamp((c.b - edge) / max(fwidth(c.b), 0.0001) + 0.5, 0.0, 1.0);
		color = picked && c.b < 0.62 ? vec3(1.0, 0.21, 0.003) : vec3(0.93);
	}
	color *= 1.0 - crumple * 0.55 * (1.0 - crease);
	ALBEDO = mix(color, flash.rgb, flash.a);
	ALPHA = cover;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(art, 0));
}
