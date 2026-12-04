shader_type canvas_item;
// Misstruck Coin'e tıklayınca ekranda anlık baskı hatası: renk kanalları kayar (misregistration),
// birkaç yatay şerit yana atlar. strength 0 iken hiçbir şey yapmaz; TrophyCases birkaç kare 1 → 0 sürer.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;              // her karede değişir: şeritler başka yerlere atlar
uniform float split_px = 3.0;          // renk kayması (ekran pikseli)
uniform float band_px = 7.0;           // şerit kayması (ekran pikseli)
uniform float band_rows = 36.0;        // ekran kaç şeride bölünür
uniform float band_chance = 0.12;      // bir şeridin kayma olasılığı

float hash(float n) { return fract(sin(n * 91.3458 + seed * 47.853) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	float row = floor(uv.y * band_rows);
	float h = hash(row);
	float shift = step(1.0 - band_chance, h) * (hash(row + 17.0) * 2.0 - 1.0) * band_px;
	uv.x += shift * SCREEN_PIXEL_SIZE.x * strength;
	float s = split_px * SCREEN_PIXEL_SIZE.x * strength;
	vec4 c = texture(screen_tex, uv);
	c.r = texture(screen_tex, uv + vec2(s, 0.0)).r;
	c.b = texture(screen_tex, uv - vec2(s, 0.0)).b;
	COLOR = vec4(c.rgb, 1.0);
}
