shader_type canvas_item;
render_mode blend_add;   // çatlaklar ışık gibi paketin üstüne eklenir

// Voronoi hücre kenarları = çatlaklar. Kırılma parçaları AYNI tohumlardan üretilir (GodPackRitual.gd),
// paket tam çatlaklarından kırılır. Pikselli: doku ızgarasına oturur, yumuşak geçiş yok, bantlı hale.
const int N = 12;
uniform vec2 seeds[N];                 // UV uzayında tohum noktaları
uniform vec2 tex_size = vec2(240.0, 320.0);
uniform float crack_progress : hint_range(0.0, 1.0) = 0.0;   // çatlakların merkezden yayılması
uniform float heat : hint_range(0.0, 1.0) = 0.0;             // kızışma: çatlak genişler, parlar
uniform float spread_radius = 240.0;   // yayılım yarıçapı (texel)
uniform float min_width = 0.6;         // çatlak yarı genişliği (texel)
uniform float max_width = 2.4;
uniform float pulse_speed = 5.0;
uniform vec4 core_color : source_color = vec4(1.0, 0.72, 0.6, 1.0);   // ince parlak çekirdek
uniform vec4 crack_color : source_color = vec4(1.0, 0.1, 0.06, 1.0);  // kırmızı gövde
// Organik çatlak: örnek konumu küçük çok oktavlı value noise ile bükülür. GodPackRitual.gd AYNI
// fonksiyonla kırılma parçalarını büker (aynı hash/sabitler); bu üç değer script'ten itilir.
uniform float warp_amp = 5.0;          // büküm genliği (texel)
uniform float warp_freq = 0.06;        // büküm sıklığı (1/texel)
uniform vec2 warp_seed = vec2(0.0);    // ritüel başına tamsayı kayması
// Yan dallar: hücre kenarlarından çıkan ince kısa çatlaklar (yalnız görsel)
uniform float branch_freq = 0.05;
uniform float branch_reach = 16.0;     // ana çatlağa en çok bu kadar uzaktan dal çıkar (texel)
uniform float branch_amount = 0.6;     // 0..1, dal yoğunluğu
uniform vec4 halo_color : source_color = vec4(0.8, 0.0, 0.04, 1.0);   // yumuşak kırmızı hale

float hash(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

// Tamsayı hash: GPU ve GDScript'te birebir aynı sonucu verir (sin yok)
float lat(ivec2 i) {
	uint n = uint(i.x) * 374761393u + uint(i.y) * 668265263u;
	n = (n ^ (n >> 13u)) * 1274126177u;
	n = n ^ (n >> 16u);
	return float(n & 16777215u) / 16777216.0;
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	ivec2 ii = ivec2(i);
	float a = lat(ii);
	float b = lat(ii + ivec2(1, 0));
	float c = lat(ii + ivec2(0, 1));
	float d = lat(ii + ivec2(1, 1));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec2 warp_off(vec2 p) {
	vec2 o = vec2(0.0);
	float a = warp_amp;
	float f = warp_freq;
	for (int k = 0; k < 3; k++) {
		vec2 q = p * f + warp_seed + vec2(float(k) * 17.0, float(k) * 31.0);
		o += a * 2.0 * vec2(vnoise(q) - 0.5, vnoise(q + vec2(53.0, 97.0)) - 0.5);
		a *= 0.5;
		f *= 2.0;
	}
	return o;
}

void fragment() {
	vec2 px = floor(UV * tex_size) + 0.5;   // texel merkezi
	vec2 wp = px + warp_off(px);            // bükülmüş örnek konumu
	float d1 = 1e5;
	float d2 = 1e5;
	int i1 = 0;
	for (int i = 0; i < N; i++) {
		float d = distance(wp, seeds[i] * tex_size);
		if (d < d1) { d2 = d1; d1 = d; i1 = i; }
		else if (d < d2) { d2 = d; }
	}
	float edge = (d2 - d1) * 0.5;   // en yakın kenara yaklaşık uzaklık (texel)

	// Merkezden yayılma; her hücre biraz farklı hızda açılır, uçlar incelir
	float reach = crack_progress * spread_radius - hash(float(i1)) * 55.0 - length(px - tex_size * 0.5);
	float tip = clamp(reach / 26.0, 0.0, 1.0);
	float pulse = 0.5 + 0.5 * sin(TIME * pulse_speed + hash(float(i1)) * 6.28);

	float w = mix(min_width, max_width, heat) * tip * (0.85 + 0.3 * pulse * heat);
	float core = step(edge, w * 0.4) * step(0.001, tip);
	float body = step(edge, w) * step(0.001, tip);

	// Yan dallar: ikinci gürültünün sırt çizgisi, seyrek maskeyle kısa parçalara bölünür, ana çatlağın yakınında
	float bn = vnoise(wp * branch_freq + warp_seed + vec2(211.0, 7.0)) * 0.65 + vnoise(wp * branch_freq * 2.0 + warp_seed + vec2(5.0, 113.0)) * 0.35;
	float ridge = abs(bn - 0.5);
	float bmask = step(1.0 - branch_amount * 0.55, vnoise(wp * 0.045 + warp_seed + vec2(400.0, 9.0)));
	float bw = w * 0.45 * branch_freq * 1.6;
	float branch = step(ridge, bw) * bmask * step(edge, branch_reach * tip) * step(0.001, tip);
	body = max(body, branch);
	core = max(core, step(ridge, bw * 0.4) * bmask * step(edge, branch_reach * tip) * step(0.001, tip));
	float halo1 = step(edge, w * 2.2 + 1.5) * step(0.001, tip);
	float halo2 = step(edge, w * 4.5 + 3.0) * step(0.001, tip);

	vec3 col = halo_color.rgb * (halo2 * 0.22 + halo1 * 0.3);
	col = mix(col, crack_color.rgb, body);
	col = mix(col, core_color.rgb, core);
	float glow = (0.55 + 0.45 * heat) * (0.8 + 0.2 * pulse);
	COLOR = vec4(col * glow, texture(TEXTURE, UV).a * max(max(body, halo2), 0.0));
}
