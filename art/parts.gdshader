shader_type spatial;
// eMule, knocked out: piece by piece he turns into the blue parts of a download, and they leave.
render_mode cull_disabled;
uniform sampler2D skin : source_color, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 base;            // where he stands
uniform float gone = 0.0;     // 0 all there, 1 none
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float dice(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 p = (at.xy - base) / 0.2;
	vec2 cell = floor(p);
	vec2 in_cell = fract(p);
	// from the top down, but not in order
	float when = 0.22 + 0.76 * clamp(0.55 * (1.0 - cell.y / 11.0) + 0.45 * dice(cell), 0.0, 1.0);
	if (when < gone) discard;
	float blue = smoothstep(when - 0.24, when - 0.14, gone);
	vec3 own = texture(skin, UV).rgb * tint.rgb;
	float tube = 1.0 - abs(in_cell.y - 0.55) * 1.7;
	vec3 part = mix(vec3(0.0, 0.0, 0.35), vec3(0.15, 0.3, 1.0), clamp(tube, 0.0, 1.0)) + vec3(0.5) * smoothstep(0.75, 1.0, tube);
	vec2 edge = min(in_cell, 1.0 - in_cell);
	part *= min(edge.x, edge.y) < 0.07 ? 0.25 : 1.0;
	float bright = smoothstep(when - 0.05, when, gone);
	ALBEDO = mix(own, part, blue);
	EMISSION = part * blue * 0.5 + vec3(0.6, 0.8, 1.0) * bright;
	ROUGHNESS = mix(0.85, 0.3, blue);
}
