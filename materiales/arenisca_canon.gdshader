shader_type spatial;

uniform vec4 claro : source_color = vec4(0.64, 0.48, 0.36, 1.0);
uniform vec4 oscuro : source_color = vec4(0.39, 0.26, 0.22, 1.0);

varying vec3 posicion;
varying vec3 normal_global;

float semilla(vec2 p) {
	vec2 v = fract(p * vec2(0.1031, 0.11369));
	v += dot(v, v.yx + 19.19);
	return fract((v.x + v.y) * v.x);
}

float ruido(vec2 p) {
	vec2 c = floor(p);
	vec2 t = fract(p);
	t = t * t * (3.0 - 2.0 * t);
	return mix(
		mix(semilla(c), semilla(c + vec2(1.0, 0.0)), t.x),
		mix(semilla(c + vec2(0.0, 1.0)), semilla(c + vec2(1.0)), t.x), t.y);
}

void vertex() {
	posicion = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_global = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(normal_global);
	float desgaste = ruido(posicion.xz * 0.37);
	float desfase = 0.63 * ruido(posicion.xz * 0.068) + 0.15 * desgaste;
	float altura = posicion.y + desfase + posicion.x * 0.016;
	float sedimento = ruido(vec2(altura * 0.68, 7.8));
	float laminas = ruido(vec2(altura * 2.7, 3.2));
	float estratos = smoothstep(0.13, 0.87, 0.75 * sedimento + 0.25 * laminas);
	float erosivo = ruido((posicion.xz + altura * vec2(0.09, 0.043)) * 0.84);
	float grieta = smoothstep(0.65, 0.88, erosivo) * (1.0 - smoothstep(0.15, 0.66, n.y));
	float aspereza = ruido(posicion.xz * 2.63 + altura * vec2(0.31, 0.42));
	float veta = 0.23 + 0.58 * estratos + 0.19 * desgaste - 0.24 * grieta;
	vec3 superficie = mix(oscuro.rgb, claro.rgb, clamp(veta, 0.0, 1.0));
	ALBEDO = superficie * (0.85 + 0.12 * desgaste + 0.12 * aspereza + 0.09 * max(n.y, 0.0));
	ROUGHNESS = 0.97;

	float relieve = 0.15 * erosivo - 0.045 * grieta + 0.06 * laminas + 0.04 * aspereza;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 normal = normalize(NORMAL);
	vec3 tangente = cross(dy, normal);
	vec3 bitangente = cross(normal, dx);
	float area = dot(dx, tangente);
	vec3 gradiente = dFdx(relieve) * tangente + dFdy(relieve) * bitangente;
	NORMAL = normalize(max(abs(area), 0.000001) * normal - sign(area) * gradiente);
}
