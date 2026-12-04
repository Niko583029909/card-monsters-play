shader_type canvas_item;
// 1.1 (Arda, 2026-10-01): inspect ekranının arka planı. Düz karartma yerine kenarlara doğru koyulaşır,
// göz ortadaki karta toplanır; menüler okunur kalır. Değerler sahnedeki materyalde (InspectScreen › ColorRect).
uniform float inner_a = 0.80;   // ortadaki karartma (eski düz değer 0.78)
uniform float outer_a = 0.96;   // köşelerdeki karartma
uniform float r0 = 0.2;         // koyulaşmanın başladığı uzaklık (0 merkez, 1 köşe)
uniform float r1 = 0.8;         // outer_a'ya ulaştığı uzaklık

void fragment() {
	vec2 p = (UV - 0.5) * vec2(16.0 / 9.0, 1.0);
	float d = length(p) / length(vec2(8.0 / 9.0, 0.5));
	COLOR = vec4(0.0, 0.0, 0.0, mix(inner_a, outer_a, smoothstep(r0, r1, d)));
}
