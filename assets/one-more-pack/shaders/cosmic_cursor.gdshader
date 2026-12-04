shader_type canvas_item;
// 1.1.2 (Arda, Y4): portaldan geçen oyuncunun imleci kozmik olur (CursorManager, GameDatabase.ending_seen).
// İmleç üç renkli piksel el: siyah kontur, beyaz, mavi gölge. Kontur dışındaki alan uzaya açılır (fill_galaxy),
// kontur renk döngüsüyle ışır (outline_glow), elin üstünde yıldız pırıltısı (sparkle). Yıldızlar ekran
// koordinatında: el hareket edince uzay sabit kalır, el üstünde gezer. Değerler cosmic_cursor.tres'te.

uniform float fill_galaxy : hint_range(0.0, 1.0) = 1.0;
uniform float outline_glow : hint_range(0.0, 1.0) = 0.0;
uniform float sparkle : hint_range(0.0, 1.0) = 0.0;
uniform vec4 nebula_a : source_color = vec4(0.78, 0.45, 1.0, 1.0);
uniform vec4 nebula_b : source_color = vec4(0.32, 0.42, 0.95, 1.0);
uniform vec4 star_color : source_color = vec4(1.0, 0.95, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.62, 0.22, 1.0, 1.0);
uniform float pixel_size = 3.0;        // yıldız hücresi, ekran pikseli (imleç 1.5x: 3 px ≈ 2 doku pikseli)
uniform float drift_speed = 4.0;       // uzayın kayma hızı (px/sn)
uniform float star_density : hint_range(0.0, 0.5) = 0.07;
uniform float shade_dark : hint_range(0.0, 1.0) = 0.55;   // mavi gölge alanı ne kadar koyu kalsın

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	bool outline = lum < 0.15;
	vec2 cell = floor((FRAGCOORD.xy + vec2(TIME * drift_speed, TIME * drift_speed * 0.4)) / pixel_size);
	float h = hash(cell);
	float star = step(1.0 - star_density, h);
	float twinkle = 0.55 + 0.45 * sin(TIME * 3.0 + h * 40.0);
	vec3 col = c.rgb;
	if (outline) {
		vec3 cycle = 0.5 + 0.5 * cos(6.28318 * (TIME * 0.12 + vec3(0.0, 0.33, 0.67)));
		col = mix(c.rgb, mix(glow_color.rgb, cycle, 0.45), outline_glow);
	} else {
		float n = noise(cell * 0.09 + vec2(TIME * 0.05, 0.0));
		vec3 space = mix(nebula_b.rgb, nebula_a.rgb, n);
		float lit = smoothstep(0.55, 0.95, lum);   // beyaz 1, mavi gölge 0
		space *= mix(shade_dark, 1.0, lit);
		space = mix(space, star_color.rgb, star * twinkle);
		col = mix(c.rgb, space, fill_galaxy);
		// pırıltı: el kendi rengindeyken seyrek yıldız pikselleri yanıp söner
		float sp = step(1.0 - star_density * 0.35, h) * max(0.0, sin(TIME * 2.2 + h * 60.0));
		col = mix(col, star_color.rgb, sp * sparkle * (1.0 - fill_galaxy));
	}
	COLOR = vec4(col, c.a);
}
