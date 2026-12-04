shader_type canvas_item;

// Portal / uzay yırtığı. 1.1 (Arda, 2026-10-01): kenar düzenli doku yerine sık "ahtapot kolları", delik kenarından EKRANIN
// ORTASINA doğru (uzayın üstüne) uzanır: dipte kalın, uca doğru
// incelen, boyunca dalga akan ve ucu kıvrılan kollar; sıcak pembe dip -> mor -> koyu menekşe uç. Delik kenarı da
// düşük frekanslı yavaş dalgayla oynar (asym ile düzensizleşir). noise_tex artık kullanılmıyor (sahne uyumu için duruyor).

uniform sampler2D noise_tex;
uniform float reveal_progress : hint_range(0.0, 1.2) = 0.0;
uniform vec4 edge_color : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float glow_intensity = 3.0;

uniform vec4 star_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float star_density = 30.0;
uniform float star_brightness = 1.2;
uniform float twinkle_speed = 2.0;
uniform float star_aspect = 1.777;
uniform float noise_amount = 0.4;   // eski doku kenarı (kullanılmıyor)

// --- Ahtapot kolları ---
uniform int arm_count = 40;                 // kol sayısı (sık; en fazla 80)
uniform float arm_length = 0.19;             // en uzun kol (delik kenarından içeri)
uniform float final_arm_scale = 0.85;        // portal tam açılınca (son hal) kollar bu orana kısalır
uniform float arm_width = 0.034;             // dipteki yarı kalınlık
uniform float arm_wave = 0.40;               // gövde boyunca dalga genliği (kol boyuna oranla)
uniform float arm_curl = 0.80;               // uçtaki kıvrılma (kol boyuna oranla)
uniform float arm_speed = 1.0;               // kıvranma hızı
uniform float rim_width = 0.006;             // kolların bağlandığı parlak kenar
uniform float asym = 0.0;                    // 0 düzgün oval, 1 loblu düzensiz delik (Arda: asimetri yok)
uniform vec4 core_color : source_color = vec4(1.15, 0.55, 1.25, 1.0);   // dip (sıcak, beyaza yakın pembe)
uniform vec4 tip_color : source_color = vec4(0.32, 0.04, 0.55, 1.0); // uç (koyu menekşe)

float star_hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}
float h1(float n) { return fract(sin(n * 127.1 + 3.7) * 43758.5453); }

float star_layer(vec2 uv, float density, float thresh) {
    vec2 gv = uv * density;
    vec2 id = floor(gv);
    vec2 f  = fract(gv);
    float rnd = star_hash(id);
    if (rnd < thresh) return 0.0;
    vec2 pos = vec2(star_hash(id + 11.0), star_hash(id + 23.0));
    vec2 diff = f - pos;
    diff.x *= star_aspect;
    float d = length(diff);
    float size = mix(0.03, 0.11, star_hash(id + 37.0));
    float core = smoothstep(size, 0.0, d);
    float tw = 0.35 + 0.65 * sin(TIME * (twinkle_speed * (0.5 + star_hash(id + 51.0))) + rnd * 6.2831);
    tw = max(tw, 0.0);
    return core * tw * (0.4 + 0.6 * rnd);
}

// Delik kenarının açıya göre yavaş dalgası (asym büyüdükçe loblar belirginleşir)
float rim_wobble(float ang) {
    float w = 0.006 * sin(ang * 7.0 + TIME * 0.6) + 0.004 * sin(ang * 11.0 - TIME * 0.9);
    w += asym * (0.035 * sin(ang * 2.0 + 1.3) + 0.022 * sin(ang * 3.0 + 4.1 + TIME * 0.15) + 0.012 * sin(ang * 5.0 + 0.7));
    return w;
}

// Kollar: en güçlü kolun örtüsü (m), kol boyundaki yeri (t, 0 dip -> 1 uç) ve gövdedeki yanal konumu (s, -1..1)
vec3 arms(float ang, float rho, float rim) {
    float d = rim - rho;   // kenardan içeri
    vec3 best = vec3(0.0, 0.0, 0.0);
    if (d < 0.0) return best;
    for (int i = 0; i < 80; i++) {   // en fazla 80 kol (arm_count tavanı)
        if (i >= arm_count) break;
        float fi = float(i);
        float base = (fi + 0.55 * h1(fi + 1.0)) / float(arm_count) * TAU;
        float L = arm_length * mix(1.0, final_arm_scale, smoothstep(0.5, 0.66, rim)) * mix(0.3, 1.0, h1(fi + 7.0)) * (0.82 + 0.18 * sin(TIME * (0.5 + 0.4 * h1(fi + 9.0)) + fi * 1.7));
        if (d > L) continue;
        float t = d / L;
        float ph = h1(fi + 13.0) * TAU;
        float dir = h1(fi + 21.0) > 0.5 ? 1.0 : -1.0;
        float spd = arm_speed * (0.7 + 0.6 * h1(fi + 29.0));
        // gövde boyunca uca akan dalga (uca doğru büyür) + uçta tek yöne kıvrılma (ahtapot kolu ucu)
        float off = L * (arm_wave * t * sin(t * 7.0 - TIME * 2.2 * spd + ph)
                       + dir * arm_curl * t * t * t * (0.75 + 0.25 * sin(TIME * spd + ph)));
        float c = base + off / max(rho, 0.05);
        float da = mod(ang - c + PI, TAU) - PI;
        float arc = da * rho;
        float w = arm_width * (L / arm_length) * pow(1.0 - t, 1.25) + 0.0012;   // kalın dip, ince uç
        float m = 1.0 - smoothstep(w * 0.65, w, abs(arc));
        if (m > best.x) best = vec3(m, t, clamp(arc / w, -1.0, 1.0));
    }
    return best;
}

void fragment() {
    vec4 tex_color = texture(TEXTURE, UV);
    vec2 centered_uv = UV - vec2(0.5);
    float dist = length(centered_uv);
    float ang = atan(centered_uv.y, centered_uv.x);
    float mask = dist + 0.09 - rim_wobble(ang);   // +0.09: son halde (reveal 0.65-0.7) kenar ekran köşelerinde, kollar köşelerden içeri uzanır

    float rim_k = 0.25 + 0.75 * smoothstep(-0.2, 1.0, sin(ang * 5.0 + TIME * 0.4) * sin(ang * 3.0 - TIME * 0.3 + 1.7));
    float rim = (1.0 - smoothstep(0.0, rim_width * (0.4 + rim_k), abs(mask - reveal_progress))) * rim_k;

    if (mask > reveal_progress) {
        // Delik dışı: şeffaf (arkadaki dünya), yalnız kenarın dış yarısı
        COLOR = vec4(edge_color.rgb * glow_intensity, rim);
    } else {
        // Delik içi: uzay + yıldızlar, üstünde kenardan içeri uzanan kollar
        COLOR = tex_color;
        float s = 0.0;
        s += star_layer(UV, star_density,        0.88);
        s += star_layer(UV, star_density * 2.3,  0.93) * 0.7;
        s += star_layer(UV, star_density * 4.5,  0.96) * 0.45;
        COLOR.rgb += star_color.rgb * s * star_brightness;
        vec3 a = arms(ang, mask, reveal_progress);
        if (a.x > 0.001) {
            float t = a.y;
            vec3 col = mix(core_color.rgb, edge_color.rgb * glow_intensity, smoothstep(0.0, 0.18, t));
            col = mix(col, tip_color.rgb, smoothstep(0.45, 1.0, t));
            // hacim: gövdenin bir yanı aydınlık, öbür yanı gölgede
            col *= 0.75 + 0.45 * (0.5 + 0.5 * a.z) * (1.0 - abs(a.z) * 0.5);
            // kol boyunca uca akan ışık nabzı
            col += core_color.rgb * 0.35 * pow(0.5 + 0.5 * sin(t * 14.0 - TIME * 4.0), 10.0) * (1.0 - t);
            float alpha = a.x * (1.0 - 0.7 * smoothstep(0.7, 1.0, t));
            COLOR.rgb = mix(COLOR.rgb, col, alpha);
        }
        COLOR.rgb = mix(COLOR.rgb, edge_color.rgb * glow_intensity, rim);
    }
}
