shader_type spatial;
// Gnu, knocked out: from the top down he is turned into text. What is above the line is gone from the model.
render_mode cull_disabled;
uniform sampler2D skin : source_color, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform float cut = 100.0;    // height in the world
varying float high;

void vertex() {
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (high > cut) discard;
	ALBEDO = texture(skin, UV).rgb * tint.rgb;
	EMISSION = vec3(0.3, 1.0, 0.4) * smoothstep(cut - 0.07, cut, high) * 1.6;
	ROUGHNESS = 0.85;
}
