shader_type spatial;
render_mode cull_disabled;

uniform vec4 agua : source_color = vec4(0.25, 0.42, 0.40, 1.0);
uniform vec4 reflejo : source_color = vec4(0.57, 0.67, 0.60, 1.0);
uniform bool canal = true;

void fragment() {
	vec2 p = UV;
	float corriente;
	float reflejos;
	float orilla = 0.0;

	if (canal) {
		float viaje = p.y - TIME * 0.44;
		float linea = sin(p.x * 16.0 + sin(viaje * 9.0) * 1.2);
		corriente = 0.5 + 0.5 * sin(viaje * 19.0 + linea * 1.5);
		reflejos = pow(corriente, 9.0) * (0.44 + 0.56 * sin(p.x * 6.3) * sin(p.x * 6.3));
		orilla = smoothstep(0.33, 0.49, abs(p.x - 0.5));
	} else {
		vec2 onda = p * 39.0;
		corriente = 0.5 + 0.5 * sin(onda.x + onda.y * 0.46 - TIME * 0.82);
		reflejos = pow(corriente * (0.67 + 0.33 * sin(onda.y * 1.18 + TIME * 0.55)), 7.0);
	}

	ALBEDO = mix(agua.rgb * (0.80 + 0.24 * corriente),
		reflejo.rgb, 0.13 * orilla + reflejos * 0.37);
	METALLIC = 0.10;
	ROUGHNESS = 0.39 + 0.13 * orilla - 0.06 * reflejos;
	SPECULAR = 0.40;
}
