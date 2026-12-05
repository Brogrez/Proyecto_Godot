shader_type spatial;
render_mode cull_disabled;

uniform vec4 tejido : source_color = vec4(0.46, 0.30, 0.23, 1.0);
uniform vec4 dibujo : source_color = vec4(0.75, 0.63, 0.44, 1.0);

void vertex() {
	float borde = UV.y * UV.y;
	VERTEX.z += sin(TIME * 1.55 + UV.x * 4.0) * borde * 0.034;
	VERTEX.x += sin(TIME * 1.18 + UV.y * 2.5) * borde * 0.011;
}

void fragment() {
	vec2 p = UV;
	float banda = smoothstep(0.75, 0.77, p.y) * (1.0 - smoothstep(0.90, 0.925, p.y));
	float zigzag = abs(fract(p.x * 3.0) - 0.5);
	float rombo = 1.0 - smoothstep(0.019, 0.068, abs(abs(p.y - 0.835) + zigzag * 0.29 - 0.072));
	float marca = max(banda * rombo, 1.0 - smoothstep(0.009, 0.017, abs(p.y - 0.733)));
	float trama = sin(p.x * 280.0) * sin(p.y * 350.0) * 0.048;
	float desgaste = 0.92 + 0.06 * sin(p.x * 26.0 + sin(p.y * 11.0)) + trama;
	ALBEDO = mix(tejido.rgb, dibujo.rgb, marca * 0.85) * desgaste;
	ROUGHNESS = 0.97;
}
