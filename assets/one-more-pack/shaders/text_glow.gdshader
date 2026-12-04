shader_type canvas_item;

// --- AYARLAR ---
uniform vec4 glow_color : source_color = vec4(1.0, 0.8, 0.0, 1.0); // Parlama Rengi
uniform float glow_power : hint_range(0.0, 10.0) = 2.0; // Parlama Gücü
uniform float glow_shift : hint_range(0.0, 5.0) = 1.0; // Yayılma Mesafesi
uniform int samples : hint_range(1, 10) = 4; // Kalite (Artarsa kasar ama pürüzsüz olur)

void fragment() {
	vec4 current_color = texture(TEXTURE, UV); // Yazının kendi rengi
	vec2 pixel_size = TEXTURE_PIXEL_SIZE;
	
	float alpha = 0.0;
	
	// --- BASİT BULANIKLAŞTIRMA (GLOW HESABI) ---
	// Etraftaki pikselleri kontrol edip bir "hale" oluşturuyoruz
	for (int x = -samples; x <= samples; x++) {
		for (int y = -samples; y <= samples; y++) {
			// Orijinal pixelden uzaklaştıkça örnek al
			vec2 offset = vec2(float(x), float(y)) * glow_shift * pixel_size;
			
			// Sadece alfa (görünürlük) değerini topla
			alpha += texture(TEXTURE, UV + offset).a;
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
	
	COLOR = mix(final_glow, current_color, current_color.a);
}