shader_type canvas_item;
// Kumbaranın dolumu (Arda, 2026-09-30): görselin merkezinden saat yönünde dönen sayaç. Taranan kısım normal rengine
// döner, taranmayan kısım soluk (gri, yarı saydam). progress 1 iken görsel tamamen normal.

uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform float faded_alpha : hint_range(0.0, 1.0) = 0.45;
uniform float faded_gray : hint_range(0.0, 1.0) = 0.85;   // soluk kısmın griliği
uniform vec2 center = vec2(0.5, 0.5);                      // dönme merkezi (UV)
uniform vec4 edge_color : source_color = vec4(1.0, 0.95, 0.7, 1.0);
uniform float edge_width : hint_range(0.0, 0.3) = 0.06;    // sayaç ucundaki parlak çizgi (radyan oranı)

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 d = UV - center;
	// saat 12'den başlayıp saat yönünde 0..1
	float a = atan(d.x, -d.y) / 6.2831853;
	a = fract(a + 1.0);
	float lit = step(a, progress);
	float gray = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 faded = mix(c.rgb, vec3(gray), faded_gray);
	vec3 col = mix(faded, c.rgb, lit);
	float alpha = c.a * mix(faded_alpha, 1.0, lit);
	// dönen ucun parlak kenarı (dolum sürerken)
	float edge = (progress > 0.0 && progress < 1.0) ? (1.0 - smoothstep(0.0, edge_width, abs(a - progress))) * step(a, progress + edge_width) : 0.0;
	col = mix(col, edge_color.rgb, edge * 0.6 * c.a);
	COLOR = vec4(col, alpha);
}
