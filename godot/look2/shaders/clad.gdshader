shader_type spatial;
// 0.14 material library: aluminium jacketing on insulated vessels and lines.
// Circumferential seams every 1 m along the local long axis (y), a band strap on each seam, a lap line along the length, and a stucco-embossed finish.
#include "res://look2/shaders/noise.gdshaderinc"
uniform vec3 albedo : source_color = vec3(0.66, 0.68, 0.7);
uniform float metallic = 0.7;
uniform float rough = 0.42;
uniform float pitch = 1.0;   // seam spacing in metres (model scale is 1 unit = 1 m)
uniform vec3 band_col : source_color = vec3(0.6, 0.34, 0.12);   // line identification band (paint over the jacket), e.g. the recycle loop
uniform float band_on = 0.0;   // 1 = a painted band every 2.5 m
uniform float band_w = 0.07;   // half width of the band, in units of the 2.5 m pitch
varying vec3 lp;
varying vec3 wp;
void vertex() {
	lp = VERTEX;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float y = lp.y / pitch;
	float fy = fract(y);
	float d = min(fy, 1.0 - fy) * pitch;
	float seam = 1.0 - smoothstep(0.004, 0.014, d);              // the overlap line
	float strap = 1.0 - smoothstep(0.022, 0.034, abs(d - 0.07));    // the band strap just beside it
	float emb = vnoise(lp * vec3(90.0, 90.0, 90.0));             // stucco embossing
	float ang = atan(lp.x, lp.z);
	float lap = 1.0 - smoothstep(0.0, 0.02, abs(ang - 2.2));      // the long lap seam
	vec3 a = albedo * (0.9 + 0.2 * emb);
	float f = fbm3(wp * 2.5);
	a *= 0.9 + 0.2 * f;
	a = mix(a, a * 0.55, max(seam, lap) * 0.8);
	a = mix(a, vec3(0.5, 0.51, 0.53), strap);
	float by = fract(lp.y / 2.5 + 0.5);
	float band = band_on * (1.0 - smoothstep(band_w - 0.005, band_w + 0.005, abs(by - 0.5)));   // a painted band, a little worn
	a = mix(a, band_col * (0.85 + 0.25 * f) * (0.9 + 0.1 * emb), band * (0.8 + 0.2 * step(0.35, f)));
	// dirt toward the floor
	float g = (1.0 - smoothstep(0.0, 0.7, wp.y)) * (0.5 + 0.5 * f);
	a = mix(a, a * vec3(0.4, 0.37, 0.34), clamp(g, 0.0, 0.8));
	ALBEDO = min(a, vec3(0.8));
	METALLIC = mix(metallic, 0.9, strap);
	ROUGHNESS = clamp(mix(mix(rough + (emb - 0.5) * 0.14, 0.32, strap), 0.7, band) + g * 0.3, 0.1, 1.0);
	METALLIC = mix(METALLIC, 0.05, band);
	// thin sheet is never flat: dents and an oil-canned panel between the straps bend every reflection; rivets sit along the lap
	vec3 q = lp * vec3(3.1, 2.3, 3.1) + floor(y) * 3.7; float e = 0.05;
	vec3 dn = vec3(vnoise(q + vec3(e, 0, 0)) - vnoise(q - vec3(e, 0, 0)), vnoise(q + vec3(0, e, 0)) - vnoise(q - vec3(0, e, 0)), vnoise(q + vec3(0, 0, e)) - vnoise(q - vec3(0, 0, e))) / (2.0 * e);
	vec3 dl = dn * 0.045 + vec3(0.0, sign(fy - 0.5) * seam * 0.5, 0.0);
	float rv = 1.0 - smoothstep(0.010, 0.016, length(vec2((ang - 2.13) * length(lp.xz), (fract(lp.y / 0.12) - 0.5) * 0.12))); ALBEDO = mix(ALBEDO, vec3(0.42), rv);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(dl, 0.0)).xyz);
}
