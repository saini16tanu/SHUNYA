// Swirling purple wormhole for the cracked mirror. One unshaded quad, no textures, no
// transparency (outside the oval is discarded), so it is cheap on the Mobile renderer.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 deep : source_color = vec4(0.1, 0.02, 0.22, 1.0);
uniform vec4 bright : source_color = vec4(0.78, 0.5, 1.0, 1.0);
uniform vec4 ink : source_color = vec4(0.294, 0.247, 0.333, 1.0);
uniform float open_amount : hint_range(0.0, 1.0) = 1.0; // 0 = closed, 1 = the full oval
uniform float spin_speed = 2.5;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;  // -1..1 across the quad, so the circle becomes an oval
	float r = length(p);
	if (r > open_amount) {
		discard;
	}
	float a = atan(p.y, p.x);
	float arms = sin(a * 4.0 + 10.0 / (r + 0.25) - TIME * spin_speed);  // spiral arms
	float rings = sin(r * 18.0 - TIME * 3.0) * 0.5 + 0.5;
	float k = (0.5 + 0.5 * arms) * (1.0 - r) + 0.25 * rings * (1.0 - r);
	vec3 color = mix(deep.rgb, bright.rgb, clamp(k, 0.0, 1.0));
	color = mix(color, vec3(1.0, 0.92, 1.0), smoothstep(0.25, 0.0, r));  // bright eye in the middle
	float rim = smoothstep(open_amount - 0.07, open_amount - 0.03, r);  // ink outline
	ALBEDO = mix(color, ink.rgb, rim);
}
