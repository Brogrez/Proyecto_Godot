shader_type spatial;
render_mode cull_disabled;

uniform vec4 tinte : source_color = vec4(1.0);

vec3 linear_a_srgb(vec3 color) {
	return mix(1.055 * pow(color, vec3(1.0 / 2.4)) - 0.055,
		12.92 * color, lessThanEqual(color, vec3(0.0031308)));
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract((p.x + p.y) * p.x);
}

float ruido(vec2 p) {
	vec2 celda = floor(p);
	vec2 mezcla = fract(p);
	mezcla *= mezcla * (3.0 - 2.0 * mezcla);
	return mix(mix(hash(celda), hash(celda + vec2(1.0, 0.0)), mezcla.x),
		mix(hash(celda + vec2(0.0, 1.0)), hash(celda + vec2(1.0, 1.0)), mezcla.x), mezcla.y);
}

void fragment() {
	// En la madera la veta sigue el eje de cada tubo. En las hojas UV.y va de base a punta.
	vec3 pigmento = COLOR.rgb * tinte.rgb;
	float madera = smoothstep(0.003, 0.022, pigmento.r - pigmento.g);
	float veta = ruido(vec2(UV.x * 45.0, UV.y * 1.8) + vec2(ruido(UV * 7.0) * 2.5, 0.0));
	float fisura = smoothstep(0.54, 0.74, veta);
	float fibra = ruido(vec2(UV.x * 104.0, UV.y * 22.0));
	float relieve_madera = 0.88 + fibra * 0.16 - fisura * 0.24;
	float nervio = 1.0 - smoothstep(0.018, 0.055, abs(UV.x - 0.5));
	float fibra_hoja = mix(0.89, 1.10, ruido(UV * vec2(20.0, 26.0)));
	float relieve_hoja = fibra_hoja + nervio * 0.075 * sin(clamp(UV.y, 0.0, 1.0) * 3.14159);
	pigmento *= mix(relieve_hoja, relieve_madera, madera);

	// glTF almacena el pigmento de los vértices en espacio lineal.
	ALBEDO = OUTPUT_IS_SRGB ? linear_a_srgb(pigmento) : pigmento;
	ROUGHNESS = 0.89;
}
