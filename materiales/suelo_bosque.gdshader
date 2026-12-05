shader_type spatial;

uniform sampler2D tierra : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D musgo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float tamano_muestra : hint_range(0.5, 8.0, 0.1) = 2.4;
uniform float umbral_musgo : hint_range(0.15, 0.85, 0.01) = 0.51;
uniform float ancho_sendero : hint_range(1.0, 5.0, 0.1) = 2.7;
uniform bool corrompido = false;
varying vec2 posicion_suelo;

float hash(vec2 p) {
	vec2 mixed = fract(p * vec2(0.1031, 0.11369));
	mixed += dot(mixed, mixed.yx + 19.19);
	return fract((mixed.x + mixed.y) * mixed.x);
}

float noise_2d(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = fract(p);
	t = t * t * (3.0 - 2.0 * t);
	return mix(
		mix(hash(cell), hash(cell + vec2(1.0, 0.0)), t.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), t.x),
		t.y
	);
}

// Alternar el espejo evita un salto de color al unir bordes opuestos.
vec2 mirror_uv(vec2 uv) {
	return 1.0 - abs(fract(uv * 0.5) * 2.0 - 1.0);
}

float distancia_grieta(vec2 p) {
	vec2 cell = floor(p);
	vec2 coord = fract(p);
	float first = 9.0;
	float second = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 offset = vec2(float(x), float(y));
			vec2 seed = cell + offset;
			vec2 point = coord - offset - vec2(hash(seed), hash(seed + 21.7));
			float distance = dot(point, point);
			second = min(second, max(distance, first));
			first = min(first, distance);
		}
	}
	return second - first;
}

void vertex() {
	posicion_suelo = VERTEX.xz;
}

void fragment() {
	vec2 p = posicion_suelo;
	vec2 uv = p / tamano_muestra;
	vec2 diagonal = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * (uv * 0.83);
	diagonal += vec2(0.37, 0.63);
	vec2 uv_tierra = mirror_uv(uv);
	vec2 uv_musgo = mirror_uv(diagonal);
	vec3 color_tierra = textureGrad(tierra, uv_tierra, dFdx(uv), dFdy(uv)).rgb;
	vec3 color_musgo = textureGrad(musgo, uv_musgo, dFdx(diagonal), dFdy(diagonal)).rgb;

	vec2 desvio = vec2(noise_2d(p * 0.43), noise_2d(p * 0.43 + vec2(8.0, 2.0))) - vec2(0.5);
	float mancha = noise_2d((p + desvio * 1.1) * 0.31 + vec2(5.9, 8.3)) * 0.64;
	mancha += noise_2d(p * 1.04 - vec2(1.1, 5.7)) * 0.25;
	mancha += noise_2d(p * 3.4 + vec2(3.2, 2.1)) * 0.11;
	float mezcla = smoothstep(umbral_musgo - 0.045, umbral_musgo + 0.055, mancha);
	float variacion = mix(0.77, 1.13, noise_2d(p * 0.18 + vec2(6.1, 4.8)));

	vec3 suelo = mix(color_tierra, color_musgo, mezcla) * variacion;

	// El centro del sendero recorre el terreno de sur a norte en metros locales.
	float centro = sin(p.y * 0.25) * 2.2 + p.y * 0.14;
	float borde = (noise_2d(p * 1.5 + vec2(4.2, 1.4)) - 0.5) * 0.34;
	float distancia = abs(p.x - centro) + borde;
	float semiancho = ancho_sendero * 0.5;
	float sendero = 1.0 - smoothstep(semiancho - 0.22, semiancho + 0.25, distancia);
	vec2 uv_sendero = uv * 1.42 + vec2(0.16, 0.31);
	vec3 tierra_sendero = textureGrad(tierra, mirror_uv(uv_sendero), dFdx(uv_sendero), dFdy(uv_sendero)).rgb;
	float tono = dot(tierra_sendero, vec3(0.299, 0.587, 0.114));
	vec3 tierra_apisonada = mix(tierra_sendero, tono * vec3(1.11, 1.00, 0.84), 0.38);
	tierra_apisonada *= mix(1.13, 1.33, noise_2d(p * 0.30 + vec2(2.4, 6.2)));

	ALBEDO = mix(suelo, tierra_apisonada, sendero);
	ROUGHNESS = mix(mix(0.96, 0.88, mezcla), 0.94, sendero);
	if (corrompido) {
		float luminance = dot(ALBEDO, vec3(0.299, 0.587, 0.114));
		float bruma = noise_2d(p * 0.26 + vec2(0.97, 8.2));
		vec3 ceniza = vec3(0.16, 0.167, 0.189) + luminance * vec3(0.37, 0.35, 0.35);
		ceniza *= mix(0.83, 1.17, bruma);
		ceniza = mix(ceniza, vec3(0.29, 0.273, 0.278) + luminance * 0.20, sendero * 0.61);
		vec2 desgarro = vec2(noise_2d(p * 1.28), noise_2d(p * 1.28 + vec2(3.7, 1.8))) - 0.5;
		vec2 fibra = vec2(noise_2d(p * 5.1), noise_2d(p * 5.1 + vec2(8.4, 6.7))) - 0.5;
		float red = distancia_grieta(p * 0.89 + desvio * 0.43 + desgarro * 0.52 + fibra * 0.14);
		float zonas = smoothstep(0.40, 0.62, noise_2d(p * 0.30 + vec2(4.7, 1.7))) * mix(0.43, 1.0, noise_2d(p * 2.4));
		float fracturas = (1.0 - smoothstep(0.008, 0.054, red)) * zonas;
		float fondo = (1.0 - smoothstep(0.003, 0.015, red)) * zonas;
		ALBEDO = ceniza * (1.0 - fracturas * 0.66);
		EMISSION = vec3(0.12, 0.19, 0.32) * fondo * smoothstep(0.63, 0.81, bruma) * 0.40;
		ROUGHNESS = 0.97;
	}
}
