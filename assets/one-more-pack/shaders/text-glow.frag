precision mediump float;
varying vec2 v_uv;
uniform sampler2D u_texture;
uniform vec2 u_texel;


// --- AYARLAR ---
uniform vec4 glow_color; // Parlama Rengi
uniform float glow_power; // Parlama Gücü
uniform float glow_shift; // Yayılma Mesafesi
#define samples 4 // Kalite (Artarsa kasar ama pürüzsüz olur)

void main() {
	vec4 current_color = texture2D(u_texture, v_uv); // Yazının kendi rengi
	vec2 pixel_size = u_texel;
	
	float alpha = 0.0;
	
	// --- BASİT BULANIKLAŞTIRMA (GLOW HESABI) ---
	// Etraftaki pikselleri kontrol edip bir "hale" oluşturuyoruz
	for (int x = -samples; x <= samples; x++) {
		for (int y = -samples; y <= samples; y++) {
			// Orijinal pixelden uzaklaştıkça örnek al
			vec2 offset = vec2(float(x), float(y)) * glow_shift * pixel_size;
			
			// Sadece alfa (görünürlük) değerini topla
			alpha += texture2D(u_texture, v_uv + offset).a;
		}
	}
	
	// Ortalamasını al (Toplam örnek sayısına böl)
	float total_samples = float((samples * 2 + 1) * (samples * 2 + 1));
	alpha /= total_samples;
	
	// Parlama rengini hazırla
	vec4 final_glow = glow_color;
	final_glow.a = alpha * glow_power;
	
	// --- BİRLEŞTİRME (EN ÖNEMLİ KISIM) ---
	// Mantık: Yazının kendi rengini al + (Parlama Rengi * (Yazının olmadığı yerler))
	// Böylece parlama yazının ARKASINDA kalır, üstünü kapatmaz.
	
	gl_FragColor = mix(final_glow, current_color, current_color.a);
}