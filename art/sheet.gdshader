shader_type spatial;
render_mode unshaded, blend_mix;
// Drawn over a floor of Larry's paper world: white paper with an ink outline. The colour below shines through.

uniform vec3 size = vec3(1.0);
varying vec3 at;
varying float stretch;

void vertex() {
	at = VERTEX;
	stretch = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	vec2 p = vec2(at.x * stretch, at.y);
	vec2 far = vec2(size.x * stretch, size.y) * 0.5 - abs(p);
	float wobble = sin(p.x * 5.0 + p.y * 3.0) * 0.012 + sin(p.x * 13.0) * 0.006;
	float edge = min(far.x, far.y) + wobble;
	float ink = 1.0 - smoothstep(0.055, 0.07, edge);
	ALBEDO = mix(vec3(0.93), vec3(0.012), ink);
	ALPHA = mix(0.68, 1.0, ink);
}
