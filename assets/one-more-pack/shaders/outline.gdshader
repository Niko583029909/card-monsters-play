shader_type canvas_item;

// --- AYARLAR ---
uniform vec4 line_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float line_thickness : hint_range(0.0, 20.0) = 2.0;
uniform vec2 tex_size = vec2(0.0);   // sprite'in texture piksel boyutu (scriptten atanir)

void vertex() {
	if (tex_size.x > 0.0 && tex_size.y > 0.0) {
		// Quad'i her yonden line_thickness kadar buyut (VERTEX = yerel piksel)
		VERTEX += (UV * 2.0 - 1.0) * line_thickness;
		// UV'yi yeniden esle: texture ayni boyutta ortada, kenarlarda seffaf pay
		UV = (UV * (tex_size + 2.0 * line_thickness) - line_thickness) / tex_size;
	}
}

// Sinir disini seffaf sayan guvenli ornekleme
float smp(sampler2D tex, vec2 uv) {
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) return 0.0;
	return texture(tex, uv).a;
}

void fragment() {
	vec2 size = TEXTURE_PIXEL_SIZE * line_thickness;

	// Taban renk: sprite sinirinin disi seffaf
	vec4 sprite_color = texture(TEXTURE, UV);
	if (UV.x < 0.0 || UV.x > 1.0 || UV.y < 0.0 || UV.y > 1.0)
		sprite_color = vec4(0.0);

	float outline = 0.0;
	outline += smp(TEXTURE, UV + vec2(-size.x, 0.0));
	outline += smp(TEXTURE, UV + vec2( size.x, 0.0));
	outline += smp(TEXTURE, UV + vec2(0.0, -size.y));
	outline += smp(TEXTURE, UV + vec2(0.0,  size.y));
	outline += smp(TEXTURE, UV + vec2(-size.x, -size.y));
	outline += smp(TEXTURE, UV + vec2( size.x, -size.y));
	outline += smp(TEXTURE, UV + vec2(-size.x,  size.y));
	outline += smp(TEXTURE, UV + vec2( size.x,  size.y));
	outline = min(outline, 1.0);

	COLOR = mix(sprite_color, line_color, clamp(outline - sprite_color.a, 0.0, 1.0));
}