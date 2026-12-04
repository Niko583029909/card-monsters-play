shader_type canvas_item;

uniform sampler2D noise_tex : repeat_enable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge_color : source_color = vec4(0.6, 0.0, 0.0, 1.0); // Kan Kırmızısı
uniform float edge_thickness : hint_range(0.0, 0.4) = 0.15;

void fragment() {
    vec4 tex_color = texture(TEXTURE, UV);
    float noise_val = texture(noise_tex, UV).r;
    
    // Progress arttıkça görünürlük sağlanır
    float alpha = step(noise_val, progress);
    
    // Kenarlarda yanma/kan pıhtılaşması efekti
    float edge = smoothstep(progress - edge_thickness, progress, noise_val);
    
    vec4 final_color = mix(tex_color, edge_color, edge * (1.0 - progress));
    
    // Paketin tamamen oluştuğu an orijinal renge döner
    COLOR = vec4(final_color.rgb, alpha * tex_color.a);
}