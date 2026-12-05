shader_type spatial;

uniform vec4 base : source_color = vec4(0.68, 0.47, 0.35, 1.0);
uniform vec4 desgaste : source_color = vec4(0.79, 0.62, 0.45, 1.0);
uniform vec4 junta : source_color = vec4(0.39, 0.26, 0.20, 1.0);
uniform float juntas : hint_range(0.0, 1.0) = 0.22;

varying vec3 posicion;
varying vec3 normal_global;

float semilla(vec2 p) {
	vec2 v = fract(p * vec2(0.1031, 0.11369));
	v += dot(v, v.yx + 19.19);
	return fract((v.x + v.y) * v.x);
}

float ruido(vec2 p) {
	vec2 c = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(semilla(c), semilla(c + vec2(1.0, 0.0)), f.x),
		mix(semilla(c + vec2(0.0, 1.0)), semilla(c + vec2(1.0)), f.x), f.y);
}

vec3 adobe(vec2 p) {
	float mancha = ruido(p * 1.35);
	float grano = ruido(p * 15.0 + 5.3);
	vec3 color = mix(base.rgb, desgaste.rgb, smoothstep(0.30, 0.84, mancha) * 0.83);
	vec2 bloque = (p + vec2(grano, mancha) * 0.035) * vec2(1.68, 3.25);
	float fila = floor(bloque.y);
	bloque.x += mod(fila, 2.0) * 0.50 + semilla(vec2(fila, 7.3)) * 0.23;
	vec2 borde = min(fract(bloque), 1.0 - fract(bloque));
	float separacion = 1.0 - smoothstep(0.008, 0.047, min(borde.x, borde.y));
	float pelado = smoothstep(0.43, 0.66, ruido(p * 1.06 + 7.4));
	return mix(color, junta.rgb, separacion * pelado * juntas) * (0.94 + grano * 0.10);
}

void vertex() {
	posicion = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_global = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 peso = pow(abs(normalize(normal_global)), vec3(4.0));
	peso /= peso.x + peso.y + peso.z;
	ALBEDO = adobe(posicion.zy) * peso.x + adobe(posicion.xz) * peso.y + adobe(posicion.xy) * peso.z;
	ROUGHNESS = 0.97;
}
