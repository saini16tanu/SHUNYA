// Vismriti, the forgetting: a flat strip lying along a level edge. Healthy paper on the inner
// side slowly turns grey toward the edge, and past the edge the grey paper is eaten away in a
// ragged, drifting border with dark ash at the tear. Cheap: one unshaded quad, one noise texture.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float inside = 1.6;   // metres of the strip lying over the floor
uniform float outside = 1.2;  // metres reaching out past the floor's edge
uniform vec4 grey : source_color = vec4(0.62, 0.61, 0.64, 1.0);
uniform vec4 ash : source_color = vec4(0.3, 0.27, 0.33, 1.0);
uniform float drift = 0.025;
uniform float heal : hint_range(0.0, 1.0) = 0.0;  // 1 = Vismriti pulled back (all 8 Yaadein found)

varying float across;  // 0 = healthy inner side, 1 = outer edge
varying vec3 world;

void vertex() {
	across = (VERTEX.z + inside) / (inside + outside);  // local +Z points out of the level
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float big = texture(noise_tex, world.xz * 0.12 + vec2(TIME * drift, TIME * drift * 0.7)).r;
	float small = texture(noise_tex, world.xz * 0.6 - vec2(TIME * drift * 2.0, 0.0)).r;
	float eaten = across - heal * 0.4 + (big - 0.5) * 0.7 + (small - 0.5) * 0.18;
	float tear = 0.88 + 0.04 * sin(TIME * 0.35);  // the torn border breathes slowly
	if (eaten > tear) {
		discard;
	}
	float burn = smoothstep(tear - 0.1, tear - 0.015, eaten);
	ALBEDO = mix(grey.rgb, ash.rgb, burn);
	ALPHA = clamp(smoothstep(0.1, 0.55, eaten) * 0.8 + burn, 0.0, 1.0);
}
