// A dial's printed face on the plant kit's gauges (a disc with no texture coordinates): ticks and a needle, drawn round the disc's own middle.
shader_type spatial;
varying vec3 lp; varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
void fragment() {
	vec3 a = vec3(0.86, 0.86, 0.83); float e = fract(dot(lp, vec3(3.1, 5.7, 1.3)));
	ALBEDO = a * (0.96 + 0.04 * e); ROUGHNESS = 0.18; SPECULAR = 0.6;
}
