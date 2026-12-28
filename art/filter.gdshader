shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
// Wilber's filters: what is behind this rectangle, blurred, smeared or inverted, with a selection around it.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform int kind = 0;           // 0 blur, 1 smudge, 2 invert, 3 only the selection, 4 nothing left
uniform float strength = 1.0;
uniform float side = 1.0;       // where the smear goes

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 here = texture(screen, SCREEN_UV).rgb;
	vec3 c = here;
	if (kind == 0) {
		vec3 sum = vec3(0.0);
		float all = 0.0;
		for (int y = -4; y <= 4; y++) {
			for (int x = -4; x <= 4; x++) {
				float w = exp(-float(x * x + y * y) / 9.0);
				sum += texture(screen, SCREEN_UV + vec2(float(x), float(y)) * px * 4.5 * strength).rgb * w;
				all += w;
			}
		}
		c = sum / all;
	} else if (kind == 1) {
		vec3 sum = vec3(0.0);
		float wave = 0.6 + 0.4 * sin(UV.y * 21.0);
		for (int i = 0; i < 14; i++) {
			sum += texture(screen, SCREEN_UV + vec2(float(i) * side * 8.0 * wave * strength, float(i) * 0.8 * sin(UV.y * 9.0)) * px).rgb;
		}
		c = sum / 14.0;
	} else if (kind == 2) {
		c = mix(here, 1.0 - here, strength);
	} else if (kind == 4) {
		vec2 at = floor(UV * vec2(17.0, 22.0));
		c = vec3(mod(at.x + at.y, 2.0) < 0.5 ? 0.4 : 0.6);
	}
	vec2 edge = min(UV, 1.0 - UV) * vec2(1.5, 2.1);
	float a = kind == 3 ? 0.0 : 1.0;
	if (min(edge.x, edge.y) < 0.022) {      // marching ants
		c = vec3(step(0.5, fract((UV.x * 1.5 + UV.y * 2.1) * 6.0 - TIME * 2.5)));
		a = 1.0;
	}
	ALBEDO = c;
	ALPHA = a * clamp(strength * 4.0, 0.0, 1.0);
}
