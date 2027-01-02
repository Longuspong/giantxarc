shader_type spatial;
render_mode unshaded;
// Gemalter Look: drei weiche Lichtstufen, gebrochene Kanten mit hellem Strich, Rand- und Bodenschatten, etwas Gebrauchsspur.
// CUSTOM0 = Vektor von der nächsten Kante der Fläche hierher. So braucht eine Fase keine eigenen Dreiecke.
// Die Kompatibilitäts-Ausgabe rechnet in sRGB: Farben bleiben, wie sie sind.
// COLOR.a < 1 = wiegt sich im Wind (Gras).

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;

const vec3 SUN = vec3(-0.107, 0.788, 0.606);

varying vec3 normal_w;
varying vec3 edge;
varying vec3 normal_o;
varying vec3 at_o;
varying float height;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = 1.0 - COLOR.a;
	if (sway > 0.01) {
		float gust = sin(TIME * 1.7 + w.x * 0.35 + w.z * 0.22) + 0.5 * sin(TIME * 3.1 + w.x);
		VERTEX.xz += vec2(0.8, 0.5) * gust * sway * 0.12;
	}
	height = w.y;
	normal_w = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	edge = (MODEL_MATRIX * vec4(CUSTOM0.xyz, 0.0)).xyz;
	normal_o = NORMAL;
	at_o = VERTEX;
}

void fragment() {
	vec3 a = abs(normal_o);
	vec2 uv = a.y > 0.6 ? at_o.xz : (a.x > a.z ? at_o.zy : at_o.xy);
	float g = texture(grain, uv * 0.31 + 0.13).r;

	float d = length(edge);
	vec3 n = normalize(normal_w);
	n = normalize(n - edge / max(d, 0.0001) * (1.0 - smoothstep(0.015, 0.075, d)) * 0.85);

	float l = dot(n, SUN) + (g - 0.5) * 0.16;
	float lit = 0.42 * smoothstep(-0.18, 0.02, l) + 0.34 * smoothstep(0.34, 0.46, l) + 0.24 * smoothstep(0.66, 0.76, l);
	vec3 c = COLOR.rgb * mix(vec3(0.60, 0.62, 0.74), vec3(1.08, 1.05, 0.99), lit);

	// Flecken und Staub: unten dunkler, in der Fläche leicht wolkig.
	c *= 0.95 + 0.08 * smoothstep(0.3, 0.7, g);
	c *= mix(0.84, 1.0, smoothstep(-0.1, 1.5, height));

	// Heller Strich auf der Kante, wo Licht hinkommt; stellenweise abgerieben.
	float line = (1.0 - smoothstep(0.012, 0.034, d)) * smoothstep(0.1, 0.6, l) * smoothstep(0.34, 0.5, g);
	c = mix(c, min(c * 1.25 + 0.10, vec3(1.0)), line * 0.8);

	// Lichtsaum an Rundungen.
	float rim = 1.0 - clamp(dot(n, INV_VIEW_MATRIX[2].xyz), 0.0, 1.0);
	c += COLOR.rgb * smoothstep(0.66, 0.84, rim) * smoothstep(-0.1, 0.3, l) * 0.18;
	ALBEDO = c;
}
