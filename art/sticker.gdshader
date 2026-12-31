shader_type spatial;
render_mode unshaded, cull_disabled, alpha_to_coverage;
// Geeko: a glossy sticker. art: see tools/geeko.py, red is what is printed, blue the distance to that.
// worn: how much of the print has been scraped off. First scratches, then patches, and in the end holes in the sticker too.

uniform sampler2D art : filter_linear_mipmap_anisotropic;
uniform bool picked = false;    // selected by Suzanne
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float worn : hint_range(0.0, 1.0) = 0.0;
uniform vec4 green : source_color = vec4(0.451, 0.729, 0.145, 1.0);

// Peeled: everything beyond peel_from, in the direction of peel_way, is rolled up towards the camera.
uniform float peel_radius = 0.0;
uniform vec3 peel_from;
uniform vec3 peel_way = vec3(0.0, 1.0, 0.0);

varying vec3 world;
varying float turned;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float edge(float v, float at) {   // sharp at any size
	return clamp((v - at) / max(fwidth(v), 0.0001) + 0.5, 0.0, 1.0);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	turned = 0.0;
	float far = dot(world - peel_from, peel_way);
	if (peel_radius > 0.0 && far > 0.0) {
		turned = far / peel_radius;
		float r = peel_radius * max(1.0 - turned * 0.045, 0.35);   // every turn lies inside the one before
		vec3 at = world + peel_way * (sin(turned) * r - far) + vec3(0.0, 0.0, peel_radius - cos(turned) * r);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	}
}

void fragment() {
	vec2 p = UV * vec2(textureSize(art, 0)) / 100.0;
	vec3 c = texture(art, UV).rgb;
	// Long scratches in one direction, and patches with ragged edges. The low values go first.
	vec2 along = vec2(p.x * 0.8 + p.y * 0.6, p.y * 0.8 - p.x * 0.6);
	float scratch = noise(vec2(along.x * 0.7, along.y * 9.0) + 3.0);
	float patches = noise(p * 1.1 + 7.0) * 0.55 + noise(p * 3.1) * 0.25 + noise(p * 11.0) * 0.2;
	float left = mix(patches, scratch, 0.42);
	float gone = worn > 0.0 ? 0.2 + worn * 0.36 : 0.0;
	float print = edge(c.r, 0.5) * edge(left, gone);
	float lip = edge(c.r, 0.5) * edge(left, gone) * (1.0 - edge(left, gone + 0.022)) * step(0.001, worn);

	// Glossy: bands of light that stay where they are while he walks through them
	float s = world.x * 0.55 + world.y * 0.8 - TIME * 0.35;
	float band = fract(s * 0.3);
	float gloss = smoothstep(0.0, 0.015, band) * (1.0 - smoothstep(0.07, 0.085, band)) + smoothstep(0.1, 0.11, band) * (1.0 - smoothstep(0.12, 0.13, band));

	vec3 paper = vec3(0.92) * mix(1.0, 0.86 + 0.14 * noise(p * vec2(30.0, 6.0)), step(0.5, c.r));   // rough where the print was
	vec3 color = mix(paper, green.rgb + gloss * 0.2, print);
	color = mix(color, green.rgb * 0.45, lip);
	if (turned > 0.0) {   // the back is white, and round
		color = (cos(turned) < 0.0 ? vec3(0.93) : color) * (0.72 + 0.28 * abs(cos(turned)));
	}
	if (picked && c.b < 0.5) {
		color = vec3(1.0, 0.21, 0.003);
	}
	ALBEDO = mix(color, flash.rgb, flash.a);
	float torn = edge(noise(p * 1.7 + 21.0) * 0.7 + noise(p * 6.0) * 0.3, max(worn - 0.45, 0.0) * 0.62);
	ALPHA = edge(c.b, 0.42) * (worn > 0.45 ? torn : 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(art, 0));
}
