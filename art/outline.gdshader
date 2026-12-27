shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The model again, a little fatter and behind all of itself, so only its outer edge shows.

uniform vec4 color : source_color = vec4(1.0);
uniform float wide = 0.05;      // metres
uniform float behind = 1.0;

void vertex() {
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 out_ = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	at.xy += out_.xy / max(length(out_), 0.0001) * wide;
	vec4 clip = PROJECTION_MATRIX * at;
	vec4 far = PROJECTION_MATRIX * vec4(at.xy, at.z - behind, 1.0);
	POSITION = vec4(clip.xy, far.z / far.w * clip.w, clip.w);   // same place on the screen, only deeper
}

void fragment() {
	ALBEDO = color.rgb;
}
