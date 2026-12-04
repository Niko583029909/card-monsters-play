shader_type canvas_item;
render_mode blend_add;   // ışık gibi davranır: alttaki rengin üstüne eklenir

// Yeni kart ışığı. Kartın arkasında durur, CardDistortion ile AYNI eğim formülünü kullanır
// ki hover'daki 3B bükülmeyle birlikte eğilsin.
uniform vec2 tilt;
uniform float scale_factor = 0.2;             // CardDistortion'daki değerle aynı olmalı
uniform vec2 quad_size = vec2(340.0, 420.0);  // bu mesh'in boyutu (kart + pay)
uniform vec2 card_size = vec2(200.0, 280.0);
uniform float corner_radius = 28.0;   // ışık kaynağının köşesi (kartın köşesinin içinde kalsın diye geniş)

uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.85, 1.0);  // kenardaki sıcak beyaz
uniform vec4 glow_color : source_color = vec4(1.0, 0.78, 0.25, 1.0);  // dışa doğru altın
uniform float intensity = 1.0;

uniform float light_inset = 8.0;     // ışık kaynağı kart kenarının bu kadar içinden başlar (px)
uniform float bloom_size = 26.0;     // hale genişliği (px)
uniform float ray_length = 60.0;     // huzme uzunluğu (px)
uniform float ray_count = 14.0;
uniform float ray_speed = 0.35;
uniform float sweep_speed = 1.6;     // kenarda gezen ışığın hızı
uniform float sparkle_amount = 0.9;
uniform float edge_fade = 45.0;      // mesh kenarına bu kadar kala ışık sönmeye başlar (px)

// 1.1 baskı hatası: hatalı hit paketinde ışık bozuk sinyal gibi (Arda: ikinci magenta ışık yerine glitch).
// 0 = normal ışık. >0: yatay şerit kopmaları, RGB kanal ayrışması, kesik (adımlı) titreme.
uniform float glitch : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	vec2 uv_centered = UV - 0.5;
	float depth = 1.0 - (uv_centered.x * tilt.y * scale_factor) + (uv_centered.y * tilt.x * scale_factor);
	VERTEX.xy *= depth;
}

float sd_round_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Etrafta yanıp sönen dört kollu yıldızcıklar
float sparkles(vec2 p, float d) {
	float cell = 26.0;
	vec2 id = floor(p / cell);
	vec2 local = fract(p / cell) - 0.5;
	float rnd = hash(id);
	if (rnd < 0.72) return 0.0;               // hücrelerin çoğu boş
	vec2 offset = vec2(hash(id + 3.1), hash(id + 7.7)) - 0.5;
	vec2 q = (local - offset * 0.6) * cell;
	float star = exp(-abs(q.x) * 0.9) * exp(-abs(q.y) * 0.12) + exp(-abs(q.y) * 0.9) * exp(-abs(q.x) * 0.12);
	float twinkle = pow(max(sin(TIME * (2.0 + rnd * 3.0) + rnd * 40.0), 0.0), 6.0);
	float band = smoothstep(2.0, 10.0, d) * (1.0 - smoothstep(35.0, 65.0, d));  // kartın hemen etrafında
	return star * twinkle * band;
}

// Işığın bir noktadaki rengi (rgb) ve alfası (a); glitch aynı ışığı kaydırılmış noktalarda kanal kanal okur
vec4 glow_at(vec2 p) {
	float d = sd_round_box(p, card_size * 0.5, corner_radius);   // kart kenarına uzaklık (dışarı +)
	float angle = atan(p.y, p.x);

	// Işık kartın içinden sızar: kaynak kart kenarının biraz içinde başlar ve kartın altında
	// kaldığı için görünen tek sınır kartın kendi kenarıdır (çizgi yok, köşe yarıçapı önemsiz)
	float src = max(d + light_inset, 0.0);

	// Kartın arkasında gezen parlak bölge: geçtiği yerde hale ve huzmeleri güçlendirir
	float sweep = pow(max(cos(angle - TIME * sweep_speed), 0.0), 8.0);

	// 1) Kenardan dışa: önce sıcak beyaz, sonra altın, yumuşak hale
	float hot = exp(-src / (bloom_size * 0.35));
	float bloom = exp(-src / bloom_size);

	// 2) Merkezden yayılan, ters yönde dönen iki huzme katmanı
	float r1 = pow(0.5 + 0.5 * sin(angle * ray_count + TIME * ray_speed * 6.2831), 6.0);
	float r2 = pow(0.5 + 0.5 * sin(angle * (ray_count * 0.6) - TIME * ray_speed * 4.0 + 1.7), 10.0);
	float rays = (r1 * 0.6 + r2 * 0.5) * exp(-src / ray_length);

	float spark = sparkles(p, d) * sparkle_amount;

	// Mesh sınırında ışık her zaman sıfıra insin (güçlendiği anlarda kare çerçeve görünmesin)
	vec2 to_edge = quad_size * 0.5 - abs(p);
	float edge_mask = smoothstep(0.0, edge_fade, min(to_edge.x, to_edge.y));

	float breathe = (0.85 + 0.15 * sin(TIME * 3.0)) * edge_mask;
	float boost = 1.0 + sweep * 0.9;
	float light_near = hot * 0.7 * boost;
	float light_far = (bloom * 0.55 + rays * 0.5) * boost;

	vec3 col = core_color.rgb * light_near + glow_color.rgb * light_far + core_color.rgb * spark;
	float a = clamp(light_near + light_far + spark, 0.0, 1.0) * breathe;
	return vec4(col * breathe, a);
}

void fragment() {
	vec2 p = (UV - 0.5) * quad_size;
	if (glitch <= 0.0) {
		vec4 g = glow_at(p);
		COLOR = vec4(g.rgb * intensity, g.a * intensity);
	} else {
		// Kesik zaman: saniyede 12 adım, her adımda yeni bozulma
		float step_t = floor(TIME * 12.0);
		// Yatay şerit kopması: şeritlerin bir kısmı o adımda yana kayar
		float band = floor(UV.y * 22.0);
		float tear = step(0.72, hash(vec2(band, step_t))) * (hash(vec2(band + 5.3, step_t)) - 0.5) * 90.0;
		// Ara sıra bütün ışık bir adım boyunca daha sert kayar
		float jolt = step(0.85, hash(vec2(step_t, 1.7))) * (hash(vec2(step_t, 9.1)) - 0.5) * 40.0;
		vec2 q = p + vec2((tear + jolt) * glitch, 0.0);
		// RGB ayrışması: kırmızı sağa, mavi sola; kenarda cyan ve kırmızı saçak
		float split = (6.0 + 10.0 * hash(vec2(step_t, 3.3))) * glitch;
		vec4 gr = glow_at(q + vec2(split, 0.0));
		vec4 gg = glow_at(q);
		vec4 gb = glow_at(q - vec2(split, 0.0));
		vec3 col = vec3(gr.r, gg.g, gb.b);
		float a = max(max(gr.a, gg.a), gb.a);
		// Titreme: çoğu adım normal, bazısında söner, bazısında patlar
		float f = hash(vec2(step_t, 7.7));
		float flicker = f < 0.07 ? 0.35 : (f > 0.9 ? 1.5 : 1.0);
		COLOR = vec4(col * intensity * flicker, a * intensity * min(flicker, 1.0));
	}
}
