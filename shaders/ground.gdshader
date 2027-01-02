shader_type spatial;
render_mode unshaded, cull_disabled;
// Boden: zwei Farben, deren Grenze gemalt wirkt statt aus Dreiecken. UV.x = Anteil der zweiten Farbe (CUSTOM0),
// UV.y = ausgetretener Pfad; UV.x < 0 = einfarbige Auflage (Pfützen, Abbruchkante).

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;

varying vec3 at_w;
varying vec3 second;

void vertex() {
	at_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	second = CUSTOM0.rgb;
}

void fragment() {
	vec2 p = at_w.xz;
	float wide = texture(grain, p * 0.031).r;
	float mid = texture(grain, p * vec2(0.107, 0.121) + 0.37).r;
	float fine = texture(grain, p * 0.43 + 0.71).r;
	vec3 c = COLOR.rgb;
	if (UV.x >= 0.0) {
		float rough = (wide - 0.5) * 0.55 + (mid - 0.5) * 0.45 + (fine - 0.5) * 0.14;
		float w = UV.x + rough;
		float one = smoothstep(0.36, 0.40, w);
		float two = smoothstep(0.66, 0.70, w);
		c = mix(c, second, 0.45 * one + 0.45 * two);
		float path = smoothstep(0.42, 0.50, UV.y + rough * 0.9);
		c = mix(c, COLOR.rgb * 1.08 + 0.02, path * 0.7);
		// Dunkler Saum an den Farbgrenzen und Körnung, wie mit dem Pinsel gesetzt.
		c *= 1.0 - 0.035 * (1.0 - smoothstep(0.0, 0.05, abs(w - 0.35)));
		c *= 1.0 - 0.035 * smoothstep(0.64, 0.72, fine) + 0.025 * (1.0 - smoothstep(0.26, 0.36, fine));
	} else {
		c *= 0.97 + 0.05 * smoothstep(0.4, 0.6, mid);
		c *= mix(0.6, 1.0, smoothstep(-2.6, 0.0, at_w.y));
	}
	// Wolkenschatten ziehen langsam vorbei.
	float cloud = texture(grain, p * 0.0125 + TIME * vec2(0.0035, 0.0021)).r;
	c *= mix(vec3(1.0), vec3(0.93, 0.945, 0.97), smoothstep(0.50, 0.60, cloud));
	ALBEDO = c;
}
