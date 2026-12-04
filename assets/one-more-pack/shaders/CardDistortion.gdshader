shader_type canvas_item;

// --- EFEKT AYARLARI ---
uniform vec2 tilt; 
uniform float scale_factor : hint_range(0.0, 1.0) = 0.2;

// Sprite Sheet Ayarları
uniform vec2 frame_coords = vec2(0.0, 0.0);
uniform vec2 total_frames = vec2(9.0, 2.0);

// --- ALBÜM (UI) KONTROLÜ ---
uniform bool is_ui = false; 

// --- HOLO AYARLARI --- 0 Dalga, 1 Dama, 2 Yıldız, 3 Negatif, 4 Altın
// Cila (2026-09-30): foil ışığın açısıyla değişir, zamanla değil. Desenin tek girdisi eğim: incelemede fare (tilt),
// masada kartın konumu/dönüşü/hızı (light_tilt, Card.gd), albümde kart başına fazlı nefes. Desen kart texel'ine oturur.
uniform float polychrome_intensity : hint_range(0.0, 2.0) = 0.0; 
uniform int holo_type : hint_range(0, 4) = 4; 
// Masada sahte eğim: yalnız ışığı etkiler, kartın geometrisini eğmez (Card.gd yazar)
uniform vec2 light_tilt = vec2(0.0);
uniform float tilt_response = 1.8;   // Arda 09-30: holo fareye/eğime daha çok tepki versin (desenin eğim çarpanı)
// Paket: her setin kart düzeni ayrı, çizim penceresi ART_WIN'den
uniform int pack_id : hint_range(1, 6) = 1;

// --- 1.1 BASKI HATASI --- 0 yok, 1 Miscut, 2 Crimp, 3 Misregistration, 4 Mirror, 5 Double Print
// Holo'nun tersine statik ve geometrik: bir şey kaymış, ezilmiş, eksik ya da ters. Holo'dan önce uygulanır.
uniform int misprint_type : hint_range(0, 5) = 0;
// 1.1.2 (Arda, Y5): oyuncuya özel varyasyon, GameDatabase.misprint_variation(); her bileşen 0-1. 0.5'ler ortalama hal.
uniform vec4 misprint_vary = vec4(0.5);

// Doku Ayarları
uniform sampler2D paper_texture : filter_linear_mipmap, repeat_enable; 
uniform float texture_intensity : hint_range(0.0, 1.0) = 0.8; 
uniform vec2 texture_tiling = vec2(3.0, 3.0); 

// Kart karesi ve paket başına çizim penceresi (x0, y0, x1, y1), texel. Sheet'lerden ölçüldü (2026-09-30).
const vec2 CARD_PX = vec2(200.0, 280.0);
const vec4 ART_WIN[6] = vec4[](
	vec4(18.0, 38.0, 181.0, 164.0),   // 1 Katchèmon
	vec4(8.0, 40.0, 191.0, 158.0),    // 2 (alttaki taş/rozetler dışarıda)
	vec4(18.0, 44.0, 181.0, 236.0),   // 3 Amaze (başlık çentiği dışarıda)
	vec4(12.0, 44.0, 187.0, 222.0),   // 4 (üst rozetler dışarıda)
	vec4(8.0, 8.0, 191.0, 168.0),     // 5 Legends (fotoğraf, logo ve imza dışarıda)
	vec4(22.0, 52.0, 177.0, 195.0)    // 6 Duel-Oh!
);
const vec3 LUMA = vec3(0.299, 0.587, 0.114);
const vec3 AMBER = vec3(1.0, 0.66, 0.40);   // renkli negatif filmin turuncu tabanı

// Sinüssüz hash: web/mobil düşük hassasiyette kararlı (girdi hep küçük tam sayı)
float h12(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// 7 basamaklı spektrum: mor → mavi → camgöbeği → yeşil → sarı → turuncu → kırmızı (piksel art paleti gibi)
vec3 spectral(float t) {
	t = floor(clamp(t, 0.0, 0.999) * 7.0) / 6.0;
	float h = 0.78 * (1.0 - t);
	return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
}

// İlk sürümün gökkuşağı paleti (Yıldız ve Dalga'nın rengi)
vec3 palette(float t) {
	return vec3(0.5) + vec3(0.5) * cos(6.28318 * (vec3(1.0) * t + vec3(0.263, 0.416, 0.557)));
}

// Yumuşak değer gürültüsü (Dalga'nın düzensiz formu)
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h12(i), h12(i + vec2(1.0, 0.0)), f.x), mix(h12(i + vec2(0.0, 1.0)), h12(i + vec2(1.0, 1.0)), f.x), f.y);
}

// HSV dönüşümleri
vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

// İnce film girişimi (sabun filmi): en ince yerde siyah, sonra gümüş, sarı, magenta, mavi
vec3 film(float d) {
	return 0.5 - 0.5 * cos(6.2832 * 2.0 * d / vec3(0.65, 0.53, 0.45));
}

// 2x2 Bayer ile 4 basamak: parlaklık yumuşak değil kademeli, piksel art gibi.
// px = (0,0) verilirse dither kapalı (masada küçük kartta Bayer titrer)
float quant(float v, vec2 px) {
	float a = mod(px.x, 2.0);
	float b = mod(px.y, 2.0);
	float th = (a * 2.0 + b * 3.0 - a * b * 4.0) / 4.0;
	return clamp(floor(v * 4.0 + th) / 4.0, 0.0, 1.0);
}

// Albüm nefesi: kart başına ayrı faz (sayfadaki holo'lar aynı anda parlayıp sönmesin); vertex ve fragment aynısını kullanır
vec2 album_tilt(float t) {
	float k = h12(frame_coords * 7.0 + float(holo_type) * 13.0) * 6.2832;
	return 0.15 * vec2(sin(t * 0.7 + k), cos(t * 0.53 + k));
}

void vertex() {
	// Albümdeysek (is_ui), AtlasTexture UV'yi zaten kestiği için bölme yapmıyoruz
	if (!is_ui) {
		UV = (UV / total_frames) + (frame_coords / total_frames);
	}
	
	vec2 local_uv = (UV * total_frames) - frame_coords;
	vec2 uv_centered = local_uv - 0.5;
	
	vec2 active_tilt = tilt;
	if (is_ui) {
		// Albümde kartlar sabit durmasın diye otomatik "nefes alma" animasyonu
		active_tilt = album_tilt(TIME);
	}
	
	float depth = 1.0 - (uv_centered.x * active_tilt.y * scale_factor) + (uv_centered.y * active_tilt.x * scale_factor);
	VERTEX.xy *= depth;
}

// Kartın yerel koordinatından (0-1) sheet koordinatına; taşan kısım sheet'teki komşu karta düşer
vec2 sheet_uv(vec2 local) {
	return fract((local + frame_coords) / total_frames);
}

void fragment() {
	vec4 tex_color = texture(TEXTURE, UV);
	
	vec2 card_uv = (UV * total_frames) - frame_coords;
	vec2 noise_uv = UV * total_frames; 
	
	// --- 0. BASKI HATASI (1.1) ---
	// 1.1.2 (Y5): her türün yönü/miktarı misprint_vary'den; sınırlar 1.1'deki beğenilen halin etrafında
	vec4 mv = misprint_vary;
	if (misprint_type == 1) {
		// Miscut: bıçak kaymış, kenarda tabakadaki komşu kart görünür. Siluet (alfa) kartın kendisinin.
		// Varyasyon: kayma yönü (dört çapraz) ve miktarı. 1.1 hali (0.16, 0.07).
		vec2 dir = vec2(mv.x < 0.5 ? -1.0 : 1.0, mv.y < 0.5 ? -1.0 : 1.0);
		vec2 s = card_uv + dir * vec2(mix(0.08, 0.20, mv.z), mix(0.03, 0.09, mv.w));
		vec4 c = texture(TEXTURE, sheet_uv(s));
		c.rgb = mix(vec3(0.93, 0.91, 0.86), c.rgb, c.a);
		vec2 f = fract(s);
		float cut = max(step(f.x, 0.012), step(f.y, 0.012));
		tex_color.rgb = mix(c.rgb, vec3(0.97, 0.96, 0.92), cut);
	} else if (misprint_type == 2) {
		// Crimp: paket dikişinin ısı presi kenara tırtıklı bir bant basmış
		// Varyasyon: üst ya da alt kenar, bant genişliği, diş sıklığı ve derinliği. 1.1 hali üstte, 0.10 / 110 / 0.006.
		bool top = mv.x < 0.5;
		float yy = top ? card_uv.y : 1.0 - card_uv.y;
		float bw = mix(0.08, 0.14, mv.y);
		float band = 1.0 - smoothstep(bw, bw + 0.04, yy);
		float teeth = sin(card_uv.x * mix(80.0, 140.0, mv.z));
		vec2 w = card_uv + vec2(0.0, teeth * mix(0.004, 0.008, mv.w) * band * (top ? 1.0 : -1.0));
		vec4 c = texture(TEXTURE, sheet_uv(clamp(w, 0.001, 0.999)));
		c.rgb = clamp(c.rgb + teeth * 0.22 * band, 0.0, 1.0);
		c.rgb *= 1.0 - smoothstep(0.02, 0.0, abs(yy - (bw + 0.02))) * 0.35;
		tex_color.rgb = c.rgb;
	} else if (misprint_type == 3) {
		// Misregistration: renk plakaları birbirine göre kaymış, kenarlarda renkli hayaletler
		// Varyasyon: kırmızı ve mavi plakanın kayma yönü (birbirinden en az 90° ayrı) ve miktarı. 1.1 hali sağa / yukarı.
		float a1 = mv.x * TAU;
		float a2 = a1 + PI * (0.5 + mv.z);
		vec2 r_off = vec2(cos(a1), sin(a1)) * mix(0.02, 0.04, mv.y);
		vec2 b_off = vec2(cos(a2), sin(a2)) * mix(0.018, 0.035, mv.w);
		float r = texture(TEXTURE, sheet_uv(clamp(card_uv + r_off, 0.001, 0.999))).r;
		float b = texture(TEXTURE, sheet_uv(clamp(card_uv + b_off, 0.001, 0.999))).b;
		tex_color.rgb = vec3(r, tex_color.g, b);
	} else if (misprint_type == 4) {
		// Mirror: ön yüz aynalanmış basılmış. Aynalama dönme değildir; kart masada hangi açıyla durursa dursun
		// yazı tersten okunur (180° döndürme masada dönmüş kart gibi görünüyordu, Arda).
		tex_color = texture(TEXTURE, sheet_uv(clamp(vec2(1.0 - card_uv.x, card_uv.y), 0.001, 0.999)));
		// Varyasyon: merdanede mürekkebi azalmış bir şerit (yeri, eni, gücü; dikey ya da yatay)
		float sc = mv.w < 0.5 ? card_uv.x : card_uv.y;
		float streak = 1.0 - smoothstep(0.0, mix(0.04, 0.10, mv.y), abs(sc - mix(0.15, 0.85, mv.x)));
		tex_color.rgb = mix(tex_color.rgb, vec3(0.95, 0.94, 0.90), streak * mix(0.12, 0.28, mv.z));
	} else if (misprint_type == 5) {
		// Double Print: tabaka ikinci kez tek renk mürekkeple, belirgin kayık geçmiş.
		// Kartın kendi renkleriyle ikinci geçiş bulanık kart gibi okunuyordu (Arda).
		// Varyasyon: kayma yönü ve miktarı, mürekkep rengi (magenta, cyan, mor-mavi, siyah). 1.1 hali magenta (0.10, 0.065).
		float ang = mv.x * TAU;
		vec2 g_uv = card_uv - vec2(cos(ang), sin(ang)) * mix(0.08, 0.13, mv.y);
		vec4 g = texture(TEXTURE, sheet_uv(clamp(g_uv, 0.001, 0.999)));
		float inside = step(0.0, g_uv.x) * step(g_uv.x, 1.0) * step(0.0, g_uv.y) * step(g_uv.y, 1.0) * g.a;
		float ink = 1.0 - dot(g.rgb, vec3(0.299, 0.587, 0.114));
		int ink_i = int(floor(mv.w * 3.999));
		vec3 ink_col = vec3(0.92, 0.12, 0.55);
		if (ink_i == 1) ink_col = vec3(0.05, 0.62, 0.92);
		else if (ink_i == 2) ink_col = vec3(0.30, 0.22, 0.88);   // sarı sarı kartta kayboluyordu, mor-mavi
		else if (ink_i == 3) ink_col = vec3(0.14, 0.13, 0.17);
		vec3 layer = mix(vec3(1.0), ink_col, clamp(ink * 1.4, 0.0, 1.0));
		tex_color.rgb *= mix(vec3(1.0), layer, 0.9 * inside);
	}

	vec2 active_tilt = tilt;
	if (is_ui) {
		active_tilt = album_tilt(TIME);
	}

	// --- 1. KAĞIT DOKUSU ---
	vec4 grain = texture(paper_texture, noise_uv * texture_tiling);
	tex_color.rgb = mix(tex_color.rgb, tex_color.rgb * grain.r, texture_intensity);
	
	// --- 2. HOLO ---
	if (polychrome_intensity > 0.0) {
		vec2 T = clamp(active_tilt + light_tilt, vec2(-1.0), vec2(1.0)) * tilt_response;
		vec4 aw = ART_WIN[clamp(pack_id, 1, 6) - 1];
		vec2 WIN_MIN = aw.xy;
		vec2 WIN_MAX = aw.zw;
		vec2 px = floor(clamp(card_uv, vec2(0.0), vec2(0.9999)) * CARD_PX);   // kart texel'i: desen buna oturur
		// Masada kart 0.5 ölçekte: 1 texel yarım piksel. Orada dither kapanır, 1 texel'lik ayrıntılar 2 texel olur.
		vec2 fw = fwidth(card_uv * CARD_PX);
		float fine = step(1.3, max(fw.x, fw.y));
		vec2 pxs = mix(px, floor(px / 2.0) * 2.0, fine);
		vec2 qd = px * (1.0 - fine);
		vec2 suv = (px + 0.5) / CARD_PX;
		vec2 p = (suv - 0.5) * vec2(1.0, CARD_PX.y / CARD_PX.x);             // kare oranlı, merkezli
		float win = step(WIN_MIN.x, px.x) * step(px.x, WIN_MAX.x) * step(WIN_MIN.y, px.y) * step(px.y, WIN_MAX.y);
		if (pack_id == 1) win *= step(27.0, length(px - vec2(164.0, 37.0)));   // HP rozeti pencereye taşıyor
		float lum0 = dot(tex_color.rgb, LUMA);
		float ink = smoothstep(0.18, 0.45, lum0);    // koyu mürekkep foili örter, kontur boyanmaz
		float k = clamp(polychrome_intensity, 0.0, 1.0);
		vec3 col = tex_color.rgb;
		float t = TIME;
		// Resmin dokusu: ham parlaklık ve 1 texel kenar. Dalga ve Yıldız foil'i buna göre şekillenir (Altın gibi resimden doğar)
		vec2 to = TEXTURE_PIXEL_SIZE;
		float artl = dot(texture(TEXTURE, UV).rgb, LUMA);
		float artr = dot(texture(TEXTURE, UV + vec2(to.x, 0.0)).rgb, LUMA);
		float artd = dot(texture(TEXTURE, UV + vec2(0.0, to.y)).rgb, LUMA);
		vec2 agrad = vec2(artl - artr, artl - artd) * step(px.x, CARD_PX.x - 2.0) * step(px.y, CARD_PX.y - 2.0) * step(float(misprint_type), 0.5);
		float aedge = clamp(length(agrad) * 3.0, 0.0, 1.0);
		
		if (holo_type == 0) {
			// DALGA: ilk halin gökkuşağı, ama hafif çapraz ve düzensiz (kıvrımlı, gürültüyle bükülen) bir dalga.
			// Dalga resmin parlaklığıyla bükülür ve resmin kenarlarında parıldar: foil resmin dokusunu taşır.
			vec2 q = card_uv * vec2(1.0, 1.4);
			float along = dot(q, vec2(-0.5, 0.866));             // ~30° çapraz eksen
			float across = dot(q, vec2(0.866, 0.5));
			float warp = sin(along * 4.3 + t * 0.6) * 0.45 + sin(along * 9.1 - t * 0.9 + across * 2.5) * 0.2
				+ (vnoise(q * 5.0 + vec2(t * 0.15, -t * 0.1)) - 0.5) * 1.3;
			float ph = across * 8.0 + warp * 2.2 + artl * 1.8 + (T.x - T.y) * 2.0 - t * 1.1;
			float raw = 0.5 + 0.5 * sin(ph);
			float m = smoothstep(0.3, 0.85, raw) * (0.55 + 0.45 * artl);
			float holo_pos = (card_uv.x + card_uv.y) * 1.5 + (T.x - T.y) * 1.2 - t * 0.5 + artl * 0.35;
			vec3 rainbow = palette(holo_pos);
			float glint = aedge * (0.5 + 0.5 * sin(ph * 0.5 + 1.3));   // kenarlarda gökkuşağı parıltısı
			float cover = mix(0.5, 1.0, ink);
			vec3 holo = 1.0 - (1.0 - col) * (1.0 - rainbow * (m * 0.95 + glint * 0.7) * cover);
			col = mix(col, holo, k);
			
		} else if (holo_type == 1) {
			// DAMA (Balatro Holographic havası): bütün kartta net piksel dama; pembe ve camgöbeği kareler,
			// üstünden çapraz yanardöner parlama geçer. Eski dama deseninin kimliği, daha canlı renkle.
			vec2 cid = floor(pxs / 7.0);   // Arda 09-30: kareler biraz küçüldü (10 → 7 texel)
			float par = mod(cid.x + cid.y, 2.0);
			vec2 u = suv * vec2(1.0, 1.4);
			float diag = u.x * 1.1 + u.y * 0.8;
			float sweep = 0.5 + 0.5 * sin(diag * 5.0 - t * 1.6 + dot(T, vec2(3.0, 2.2)));
			// her kare kendi pastel tonunda (Balatro Holographic'in kristal parçaları gibi), zamanla ve eğimle döner
			float hc = h12(cid + 11.0);
			vec3 tint = hsv2rgb(vec3(fract(hc * 0.35 + diag * 0.5 - t * 0.08 + dot(T, vec2(0.35, 0.25))), 0.5, 1.0));
			float m = mix(0.35, 1.0, sweep) * mix(0.3, 1.0, par);
			vec3 base = mix(col, col * vec3(1.02, 0.94, 1.08) + vec3(0.04, 0.0, 0.06), 0.5);   // pembe-lavanta holografik film
			vec3 holo = 1.0 - (1.0 - base) * (1.0 - tint * m * 0.85 * mix(0.5, 1.0, ink));
			col = mix(col, holo, k);
			
		} else if (holo_type == 2) {
			// YILDIZ: ilk halin keskin, artı kollu, göz kırpan yıldızları ve rengi; yıldız sayısı ~2 kat, boyları büyük,
			// parlamaları düzensiz (gürültüyle gezen bölgeler).
			// Resmin açık yerlerinde daha parlak; resmin kenarlarında ince gökkuşağı simi (foil resmin dokusunu taşır).
			float holo_pos = (card_uv.x + card_uv.y) * 1.5 + (T.x - T.y) * 1.5 - t * 0.5;
			vec3 rainbow = palette(holo_pos);
			vec2 pu = card_uv * 21.0;
			vec2 gid = floor(pu);
			vec2 gl = fract(pu);
			float acc = 0.0;
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 no = vec2(float(x), float(y));
					vec2 nid = gid + no;
					float rv = h12(nid);
					if (rv > 0.5) {
						vec2 rp = vec2(h12(nid + 1.2), h12(nid + 3.4));
						vec2 diff = no + vec2(0.5) + (rp - 0.5) * 0.8 - gl;
						float dist = length(diff);
						float star_core = smoothstep(0.34, 0.0, dist);
						float cross_x = smoothstep(0.065, 0.0, abs(diff.y)) * smoothstep(0.72, 0.0, abs(diff.x));
						float cross_y = smoothstep(0.065, 0.0, abs(diff.x)) * smoothstep(0.72, 0.0, abs(diff.y));
						// düzensiz parlama (Dalga gibi): kendi hızı + kart üstünde gezen gürültü bölgeleri
						float twinkle = sin(t * (3.5 + rv * 5.0) + rv * 20.0 + T.x * 5.0) * 0.5 + 0.5;
						twinkle *= smoothstep(0.3, 0.75, vnoise(nid * 0.35 + vec2(t * 0.5, -t * 0.35) + T * 2.0));
						acc += (star_core + cross_x + cross_y) * twinkle * 2.5;
					}
				}
			}
			float mask = clamp(acc, 0.0, 1.0) * (0.55 + 0.45 * artl);
			float sim = aedge * step(0.8, h12(pxs + floor(t * 4.0))) * 0.5;   // kenarlarda titreşen sim
			vec3 holo = 1.0 - (1.0 - col) * (1.0 - rainbow * clamp(mask + sim, 0.0, 1.0));
			col = mix(col, holo, k);
			
		} else if (holo_type == 3) {
			// NEGATİF (oyunun kendi tipi): kart renkli negatif film gibi ters ve amber tabanlı. Eğince kartın her yerinde
			// gezebilen kıvrık bir leke açılır, içinde kart pozitife döner; lekenin kenarı ince film (sabun filmi)
			// renklerinde.
			vec3 inv = 1.0 - col;
			vec3 neg = mix(inv, inv * AMBER, 0.65);
			vec2 w = vec2(sin(suv.y * 17.0 + sin(suv.x * 9.0)), sin(suv.x * 13.0 + sin(suv.y * 7.0))) * 0.025;
			vec2 c = clamp(vec2(0.5, 0.45) + T * vec2(0.4, 0.35), vec2(0.12), vec2(0.88));
			float r = length((suv + w - c) * vec2(1.0, 1.4));
			float R = 0.26 * clamp(length(T) / 0.6, 0.0, 1.0);
			float reveal = 1.0 - step(R, r);
			float e = (1.0 - smoothstep(0.0, 0.045, abs(r - R))) * step(0.01, R);
			float fd = 0.05 + 0.55 * clamp((r - R) / 0.045 * 0.5 + 0.5, 0.0, 1.0);
			vec3 res = mix(neg, col, reveal);
			res = mix(res, film(fd), quant(e, qd) * 0.75);
			col = mix(col, res, k);
			
		} else if (holo_type == 4) {
			// ALTIN: kabartmalı altın metal. Tek geniş parlak bölge eğimle kayar, yüzeyde texel ölçeğinde sim.
			// Kabartma tam 1 texel komşudan, ışık yönü eğimle döner; parlama koyu mürekkebe binmez.
			vec2 o = TEXTURE_PIXEL_SIZE;
			float l0 = dot(texture(TEXTURE, UV).rgb, LUMA);
			float lr = dot(texture(TEXTURE, UV + vec2(o.x, 0.0)).rgb, LUMA);
			float ld = dot(texture(TEXTURE, UV + vec2(0.0, o.y)).rgb, LUMA);
			vec2 L = normalize(vec2(0.5, 0.5) + T);
			float emboss = dot(vec2(l0 - lr, l0 - ld), L) * 1.4;
			emboss *= step(px.x, CARD_PX.x - 2.0) * step(px.y, CARD_PX.y - 2.0);   // kenarda sheet'teki komşu karta taşmasın
			emboss *= step(float(misprint_type), 0.5);   // kabartma ham dokudan okur: baskı hatalı kartta hayalet çıkarmasın

			vec3 dark_bronze = vec3(0.32, 0.18, 0.05);
			vec3 pure_gold = vec3(1.0, 0.75, 0.15);
			vec3 bright_gold = vec3(1.0, 0.95, 0.6);
			vec3 base_metal = mix(dark_bronze, pure_gold, smoothstep(0.05, 0.9, lum0));

			float s = dot(p, vec2(0.7, -0.7)) * 1.4 + dot(T, vec2(1.4, 1.0));
			float lobe = quant(exp(-s * s * 10.0), qd);
			base_metal *= mix(0.72, 1.0, lobe);   // ışığı almayan metal koyu: parlak bölge seçilsin
			float g = step(0.965, fract(h12(pxs) + dot(T, vec2(1.3, 0.7))));
			float gi = mix(0.35, 1.0, ink);   // koyu fotoğrafta (paket 5) da parlama ve sim görünsün

			float edge_glow = clamp(emboss * 3.0, 0.0, 1.0) * 0.45;   // 1 texel kabartma her piksel kenarını yakalar: kısık
			float edge_shadow = clamp(-emboss * 2.0, 0.0, 1.0);
			vec3 final_metal = base_metal - vec3(edge_shadow * 0.5);
			final_metal += (bright_gold * lobe * 0.6 + bright_gold * edge_glow) * gi;
			final_metal += vec3(1.0, 0.97, 0.85) * g * (0.35 + 0.65 * lobe) * gi;

			// DERİNLİK (Arda: "kabartmalı gibi olsun"): resmin parlaklığı yükseklik; 2 texel merkezi farktan yüzey
			// normali, eğimle dönen ışıkla gölge (çukur/kenar alt yanı) ve parlama (kabarık üst yanı). Kart dövme metal gibi.
			vec2 o2 = o * 2.0;
			float hl = dot(texture(TEXTURE, UV - vec2(o2.x, 0.0)).rgb, LUMA);
			float hr = dot(texture(TEXTURE, UV + vec2(o2.x, 0.0)).rgb, LUMA);
			float hu = dot(texture(TEXTURE, UV - vec2(0.0, o2.y)).rgb, LUMA);
			float hd = dot(texture(TEXTURE, UV + vec2(0.0, o2.y)).rgb, LUMA);
			float relief = step(3.0, px.x) * step(px.x, CARD_PX.x - 4.0) * step(3.0, px.y) * step(px.y, CARD_PX.y - 4.0) * step(float(misprint_type), 0.5);
			vec3 N = normalize(vec3((hl - hr) * 1.5 * relief, (hu - hd) * 1.5 * relief, 1.0));   // Arda: kabartma biraz az
			vec3 Ld = normalize(vec3(-0.45 - T.x * 0.6, -0.55 - T.y * 0.6, 0.75));
			float diffuse = dot(N, Ld) / Ld.z;                     // düz yüzey = 1
			float spec = pow(max(dot(reflect(-Ld, N), vec3(0.0, 0.0, 1.0)), 0.0), 24.0);
			final_metal *= clamp(mix(1.0, diffuse, 0.6), 0.6, 1.35);
			final_metal += bright_gold * spec * 0.25 * relief * gi;

			vec3 tinted_gold = mix(tex_color.rgb * pure_gold * 1.5, final_metal, 0.85) * 1.12;   // Arda: biraz daha parlak
			col = mix(col, tinted_gold, k);
		}
		tex_color.rgb = col;
	}
	
	COLOR = tex_color;
}
