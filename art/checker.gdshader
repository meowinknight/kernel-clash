shader_type spatial;
render_mode unshaded;
// What GIMP shows where a picture is see-through.

void fragment() {
	vec2 at = floor(FRAGCOORD.xy / 11.0);
	ALBEDO = vec3(mod(at.x + at.y, 2.0) < 0.5 ? 0.13 : 0.32);
}
