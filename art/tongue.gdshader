shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled;
// Geeko's tongue: always in front, or it would be inside whoever it licks.

uniform vec4 color : source_color = vec4(1.0);
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);

void fragment() {
	ALBEDO = mix(color.rgb, flash.rgb, flash.a);
}
