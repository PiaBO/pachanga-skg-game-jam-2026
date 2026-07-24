shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;

uniform vec4 line_color : source_color = vec4(1.0, 1.0, 1.0, 0.8);
uniform float line_width : hint_range(0.01, 0.2) = 0.05;
uniform float grid_size : hint_range(0.1, 2.0) = 0.3;

void fragment() {
	vec2 uv = UV;
	
	// Crear patrón de grid
	vec2 grid = fract(uv / grid_size);
	
	// Calcular distancia a las líneas del grid
	float line_x = step(grid.x, line_width) + step(1.0 - line_width, grid.x);
	float line_y = step(grid.y, line_width) + step(1.0 - line_width, grid.y);
	
	// Combinar líneas horizontales y verticales
	float mask = clamp(line_x + line_y, 0.0, 1.0);
	
	// Aplicar color con transparencia
	ALBEDO = line_color.rgb;
	ALPHA = mask * line_color.a;
}