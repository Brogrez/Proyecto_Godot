shader_type spatial;

uniform vec4 arena_clara : source_color = vec4(0.68, 0.54, 0.39, 1.0);
uniform vec4 arena_oscura : source_color = vec4(0.43, 0.32, 0.24, 1.0);
uniform vec4 sendero_compacto : source_color = vec4(0.46, 0.36, 0.27, 1.0);
uniform vec4 arenisca : source_color = vec4(0.62, 0.47, 0.34, 1.0);
uniform float ancho_sendero : hint_range(1.0, 5.0, 0.1) = 2.9;
uniform bool dibujar_sendero = true;

varying vec3 posicion_local;

float semilla(vec2 p) {
	vec2 v = fract(p * vec2(0.1031, 0.11369));
	v += dot(v, v.yx + 19.19);
	return fract((v.x + v.y) * v.x);
}

float ruido(vec2 p) {
	vec2 celda = floor(p);
	vec2 peso = fract(p);
	peso = peso * peso * (3.0 - 2.0 * peso);
	return mix(
		mix(semilla(celda), semilla(celda + vec2(1.0, 0.0)), peso.x),
		mix(semilla(celda + vec2(0.0, 1.0)), semilla(celda + vec2(1.0, 1.0)), peso.x),
		peso.y
	);
}

// Distancia a la junta de las losas y tono de la celda más cercana.
vec2 losas(vec2 p) {
	vec2 celda = floor(p);
	vec2 local = fract(p);
	float primero = 9.0;
	float segundo = 9.0;
	float tono = 0.5;
	for (int z = -1; z <= 1; z++) {
		for (int x = -1; x <= 1; x++) {
			vec2 vecino = vec2(float(x), float(z));
			vec2 indice = celda + vecino;
			vec2 centro = vecino + 0.18 + 0.64 * vec2(semilla(indice), semilla(indice + 17.3));
			vec2 delta = local - centro;
			float distancia = dot(delta, delta);
			segundo = min(segundo, max(primero, distancia));
			if (distancia < primero) {
				primero = distancia;
				tono = semilla(indice + 38.4);
			}
		}
	}
	return vec2(segundo - primero, tono);
}

void vertex() {
	posicion_local = VERTEX;
}

void fragment() {
	vec2 p = posicion_local.xz;
	float mancha = ruido(p * 0.20 + vec2(5.1, 9.7));
	float veta = ruido(p * 0.82 + vec2(7.2, 3.4));
	float grano = ruido(p * 13.0);
	float cerca = 1.0 - smoothstep(4.5, 20.0, length(VERTEX));
	float oleaje = dot(p, vec2(3.4, 6.3)) + 3.6 * mancha + 1.25 * veta;
	float ondulacion = 0.5 + 0.5 * sin(oleaje);
	float dunas = smoothstep(0.16, 0.86, mancha * 0.78 + veta * 0.22);
	vec3 arena = mix(arena_oscura.rgb, arena_clara.rgb, 0.32 + 0.64 * dunas);
	arena *= 1.0 + cerca * (0.07 * (ondulacion - 0.5) + 0.075 * (grano - 0.5));
	float relieve_arena = 0.013 * ondulacion + 0.005 * grano;
	float relieve = cerca * relieve_arena;

	ALBEDO = arena;
	ROUGHNESS = 0.98;
	if (dibujar_sendero) {
		// La curva coincide con el corredor bajo del terreno de llegada.
		float centro = 1.1 + 2.0 * sin((8.0 - p.y) * 0.19);
		float distancia_sendero = abs(p.x - centro) + (veta - 0.5) * 0.58;
		float ancho = ancho_sendero * 0.5 + (mancha - 0.5) * 0.60;
		float sendero = 1.0 - smoothstep(ancho - 0.12, ancho + 0.46, distancia_sendero);
		sendero *= 1.0 - smoothstep(12.7, 16.1, abs(p.y));
		vec3 suelo_firme = sendero_compacto.rgb * (0.88 + 0.23 * veta + 0.08 * cerca * grano);

		vec2 desvio = vec2(ruido(p * 3.1), ruido(p * 3.1 + 12.6)) - 0.5;
		vec2 placa = losas(p * vec2(1.03, 1.39) + desvio * 0.21);
		float costra = smoothstep(0.36, 0.62,
			ruido(p * vec2(0.45, 0.66) + vec2(12.4, 8.7)) * 0.68 + veta * 0.32);
		float suavizado = clamp(fwidth(placa.x) * 0.55, 0.0, 0.10);
		float orilla = smoothstep(0.032, 0.120 + suavizado, placa.x);
		float polvo = smoothstep(0.42, 0.75, veta * 0.74 + mancha * 0.26);
		float piedra = sendero * costra * orilla * (1.0 - 0.72 * polvo);
		float estrato = sin(8.8 * p.y + 2.9 * p.x + veta * 2.0);
		vec3 roca = arenisca.rgb * (0.85 + 0.24 * placa.y + 0.047 * estrato + cerca * grano * 0.065);
		ALBEDO = mix(mix(arena, suelo_firme, sendero), roca, piedra);
		ROUGHNESS = mix(0.98, 0.88, piedra);
		relieve = cerca * mix(relieve_arena, 0.026 * piedra, sendero);
	}

	vec3 x = dFdx(VERTEX);
	vec3 y = dFdy(VERTEX);
	vec3 normal = normalize(NORMAL);
	vec3 eje_x = cross(y, normal);
	vec3 eje_y = cross(normal, x);
	float area = dot(x, eje_x);
	vec3 gradiente = dFdx(relieve) * eje_x + dFdy(relieve) * eje_y;
	NORMAL = normalize(max(abs(area), 0.000001) * normal - sign(area) * gradiente);
}
