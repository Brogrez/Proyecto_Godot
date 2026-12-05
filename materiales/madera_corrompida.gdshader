shader_type spatial;
render_mode cull_disabled;

varying vec3 punto;

void vertex() {
	punto = VERTEX;
}

void fragment() {
	float ondula = sin(punto.y * 4.1 + punto.x * 5.4 + punto.z * 3.3);
	float veta = sin((UV.x + ondula * 0.024) * 171.0);
	float fibra = sin(UV.x * 324.0 - punto.y * 9.0 + ondula * 1.8);
	float hendidura = smoothstep(0.85, 0.98, veta) * smoothstep(-0.32, 0.86, ondula);
	float pigmento = clamp(COLOR.r * 2.1 + 0.12, 0.0, 1.0);
	vec3 carbon = vec3(0.105, 0.097, 0.104);
	vec3 ceniza = vec3(0.48, 0.43, 0.40);
	vec3 color = mix(carbon, ceniza, pigmento) * (0.86 + fibra * 0.10 - hendidura * 0.37);
	float pudricion = smoothstep(0.78, 1.0, sin(punto.y * 5.8 + punto.z * 4.7 - punto.x * 2.9));
	ALBEDO = color;
	ROUGHNESS = 0.98;
	EMISSION = vec3(0.094, 0.155, 0.25) * (hendidura * pudricion) * 0.17;
}
