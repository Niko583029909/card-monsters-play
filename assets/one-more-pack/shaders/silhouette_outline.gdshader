// Siyah silüet sikkelerin ince kırmızı konturu (Arda 09-30): dokunun alfasını genişletir (8 yön), şeklin kendisini
// çıkarır; yalnız kenar halkası kalır (sikke solarken ortası kırmızı görünmesin). Rect doku çevresinde pay bırakmak için büyük;
// UV pay kadar içeri çekilir.
shader_type canvas_item;

uniform vec4 outline_color : source_color = vec4(1.0, 0.15, 0.12, 1.0);
uniform float width_texels = 2.5;
uniform float rect_scale = 1.1; // düğümün ölçeğiyle aynı olmalı

void fragment() {
	vec2 uv = (UV - 0.5) * rect_scale + 0.5;
	vec2 ps = TEXTURE_PIXEL_SIZE * width_texels;
	float m = 0.0;
	for (int i = 0; i < 8; i++) {
		float ang = float(i) * 0.7853982;
		vec2 p = uv + vec2(cos(ang), sin(ang)) * ps;
		if (p.x >= 0.0 && p.x <= 1.0 && p.y >= 0.0 && p.y <= 1.0) m = max(m, texture(TEXTURE, p).a);
	}
	float inside = 0.0;
	if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) inside = texture(TEXTURE, uv).a;
	COLOR = vec4(outline_color.rgb, outline_color.a * step(0.5, m) * (1.0 - step(0.5, inside)));
}
