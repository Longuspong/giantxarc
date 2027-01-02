shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
// Hieb, auch vor dem Giant zu sehen: Die Sichel zieht von UV.x = 0 nach 1 durch und verblasst hinter der Klinge. UV.y = 1 ist die Außenkante.

uniform vec4 tone = vec4(1.0);
uniform float front = 0.0;

void fragment() {
	float age = front - UV.x;
	float live = step(0.0, age) * (1.0 - smoothstep(0.35, 1.05, age));
	float lead = 1.0 - smoothstep(0.0, 0.3, age);
	float rim = smoothstep(0.80, 0.84, UV.y);
	// Drei Lagen wie gemalt: heller Rand, satte Farbe, ausfransender Schweif nach innen.
	float body = smoothstep(0.30, 0.36, UV.y - age * 0.35);
	ALBEDO = mix(tone.rgb, vec3(1.0), clamp(lead * 0.5 + rim * 0.85, 0.0, 1.0));
	ALPHA = live * tone.a * clamp(0.22 * UV.y + 0.60 * body + rim * 0.4, 0.0, 1.0);
}
