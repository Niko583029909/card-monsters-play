shader_type canvas_item;

uniform sampler2D noise_tex;
uniform float reveal_progress : hint_range(0.0, 1.2) = 0.0;

// --- KARTLARDAN OLUŞMA EFEKTİ ---
uniform vec2 card_grid = vec2(30.0, 20.0); 

// --- HOLOGRAM (FOIL) EFEKTİ ---
uniform float holo_intensity : hint_range(0.0, 1.0) = 0.35; 
uniform float holo_speed = 2.0; 

// --- ÇİFT RENKLİ GEÇİŞ AYARLARI ---
uniform vec4 trans_color_1 : source_color = vec4(1.0, 0.9, 0.2, 1.0); 
uniform vec4 trans_color_2 : source_color = vec4(0.8, 0.1, 0.0, 1.0); 

// --- KATMANLI OUTLINE AYARLARI ---
uniform vec4 aura_color : source_color = vec4(1.0, 0.8, 0.2, 1.0); 
uniform int outline_layers : hint_range(1, 10) = 3; // Kaç adet dış çizgi katmanı olacağı
uniform float outline_step_size : hint_range(1.0, 10.0) = 3.0; // Her bir katmanın kalınlığı/mesafesi
uniform float aura_pulse_speed = 3.0; 
uniform float glow_intensity = 3.0; 

void fragment() {
    vec4 tex_color = texture(TEXTURE, UV);
    
    vec2 grid_uv = floor(UV * card_grid) / card_grid;
    float noise_val = texture(noise_tex, grid_uv).r;

    // --- KATMAN KATMAN AZALAN ŞEFFAFLIK HESABI ---
    vec2 px_size = TEXTURE_PIXEL_SIZE;
    float max_outline_alpha = 0.0;
    
    // Shader'larda güvenli çalışması için sabit 5 dönüşlü döngü kullanıp fazlasını atlıyoruz.
    // Dıştan içe doğru tararız ki, en içteki katmanın yüksek alfa değeri dıştakini ezsin (üstte kalsın).
    for (int i = 10; i > 0; i--) {
        if (i > outline_layers) continue;
        
        float r = float(i) * outline_step_size;
        float layer_alpha = 0.0;
        
        // Bulunduğumuz katmanın (r) 8 yönünü tarıyoruz
        layer_alpha += texture(TEXTURE, UV + vec2(r, 0.0) * px_size).a;
        layer_alpha += texture(TEXTURE, UV + vec2(-r, 0.0) * px_size).a;
        layer_alpha += texture(TEXTURE, UV + vec2(0.0, r) * px_size).a;
        layer_alpha += texture(TEXTURE, UV + vec2(0.0, -r) * px_size).a;
        layer_alpha += texture(TEXTURE, UV + vec2(r, r) * px_size).a;
        layer_alpha += texture(TEXTURE, UV + vec2(-r, -r) * px_size).a;
        layer_alpha += texture(TEXTURE, UV + vec2(r, -r) * px_size).a;
        layer_alpha += texture(TEXTURE, UV + vec2(-r, r) * px_size).a;
        
        if (layer_alpha > 0.0) {
            // Eğer piksel bu katmana dahilse, katman sırasına göre şeffaflık hesapla
            // Örnek (3 katman için): 1. Katman = 1.0 | 2. Katman = 0.66 | 3. Katman = 0.33
            float step_alpha = 1.0 - (float(i) - 1.0) / float(outline_layers);
            max_outline_alpha = max(max_outline_alpha, step_alpha);
        }
    }
    
    // Orijinal gövdenin içini çıkartıyoruz ki sadece dış çizgiler kalsın
    float is_outline = clamp(max_outline_alpha - tex_color.a, 0.0, 1.0);

    // --- RENK VE GÖRÜNTÜ YÖNETİMİ ---
    if (noise_val > reveal_progress) {
        COLOR = vec4(0.0);
    } else if (noise_val > reveal_progress - 0.05) {
        COLOR = vec4(trans_color_1.rgb * glow_intensity, tex_color.a);
    } else if (noise_val > reveal_progress - 0.15) {
        COLOR = vec4(trans_color_2.rgb * (glow_intensity * 0.7), tex_color.a);
    } else {
        if (tex_color.a > 0.1) {
            // Holografik efekt
            vec3 holo_color = 0.5 + 0.5 * cos(TIME * holo_speed + UV.x * 15.0 - UV.y * 15.0 + vec3(0.0, 2.0, 4.0));
            vec3 final_rgb = tex_color.rgb + (holo_color * holo_intensity);
            COLOR = vec4(final_rgb, tex_color.a);
            
        } else if (is_outline > 0.0) {
            // Katmanlı outline çizimi (Nefes alma efektiyle birleşir)
            float pulse = (sin(TIME * aura_pulse_speed) * 0.2 + 0.8);
            
            // is_outline değişkeni 1.0, 0.66 veya 0.33 gibi basamaklı değerleri tuttuğu için doğrudan alfa olarak kullanıyoruz
            COLOR = vec4(aura_color.rgb * glow_intensity * pulse, is_outline); 
            
        } else {
            COLOR = vec4(0.0);
        }
    }
}