shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform bool abanico = false;
uniform float semiangulo = 0.70;
uniform float carga = 0.0;
uniform bool impacto = false;
varying vec3 punto_mundo;

void vertex() {
	punto_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 normal_superficie = normalize(cross(dFdx(punto_mundo), dFdy(punto_mundo)));
	vec2 punto = UV * 2.0 - 1.0;
	float radio = length(punto);
	float angulo = abs(atan(punto.x, punto.y));
	float borde = 1.0 - radio;
	if (abanico) {
		borde = min(borde, (semiangulo - angulo) * radio);
	}
	if (borde < 0.0 || abs(normal_superficie.y) < 0.65) {
		discard;
	}
	float contorno = 1.0 - smoothstep(0.012, 0.044, borde);
	float vena = pow(0.5 + 0.5 * sin(37.0 * punto.x + 27.0 * punto.y + 3.0 * sin(16.0 * punto.y)), 6.0);
	float pulso = smoothstep(carga - 0.04, carga, radio) * (1.0 - smoothstep(carga, carga + 0.045, radio));
	vec3 color = mix(vec3(0.36, 0.18, 0.27), vec3(0.92, 0.51, 0.39), max(contorno, pulso));
	if (impacto) {
		color = vec3(0.98, 0.59, 0.47);
	}
	ALBEDO = color;
	ALPHA = (0.14 + 0.13 * carga + vena * 0.16 + contorno * 0.50 + pulso * 0.22) * (impacto ? 0.71 : 1.0);
}
