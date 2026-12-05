shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float apertura : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 punto = UV * 2.0 - 1.0;
	float radio = length(punto);
	float angulo = atan(punto.y, punto.x);
	float vaiven = 0.5 + 0.5 * sin(TIME * 2.7);
	float borde = 1.0 - smoothstep(0.012, 0.039, abs(radio - 0.83));
	float grabado = 1.0 - smoothstep(0.009, 0.027, abs(radio - 0.68));
	float marcas = smoothstep(0.80, 0.91, cos(angulo * 14.0))
		* smoothstep(0.67, 0.73, radio) * (1.0 - smoothstep(0.78, 0.82, radio));
	float brasa = (1.0 - smoothstep(0.0, 0.81, radio)) * (0.22 + 0.13 * vaiven);
	float grieta = (1.0 - smoothstep(0.016, 0.038, abs(punto.y + 0.32 * punto.x + sin(punto.x * 8.5) * 0.09)))
		* (1.0 - smoothstep(0.48, 0.66, radio));

	float linea = max(borde, max(grabado * 0.52, marcas));
	ALBEDO = mix(vec3(0.41, 0.24, 0.44), vec3(1.0, 0.67, 0.39), max(linea, grieta * 0.8));
	ALPHA = clamp(linea * (0.72 + 0.19 * vaiven) + brasa + 0.53 * grieta, 0.0, 1.0) * apertura;
}
