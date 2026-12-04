shader_type canvas_item;

// --- AYARLAR ---
uniform float progress : hint_range(0.0, 1.0) = 0.0; // Yırtılma ilerlemesi
uniform float bend_height : hint_range(0.0, 500.0) = 200.0; // Uç kısım ne kadar kalkacak?

// "L" Şekli Keskinliği
// 1.0 = Düz rampa ( / )
// 2.0 = Yumuşak kavis ( ) )
// 5.0 = Sert L şekli ( |_ )
uniform float sharpness : hint_range(1.0, 10.0) = 3.0;

// Mesh Yönü Düzeltme
// Senin Mesh'in scale.y değeri -2 olduğu için bunu "true" yap.
uniform bool mesh_is_flipped = true; 

void vertex() {
	// --- ANKASTRE BÜKÜLME MANTIĞI ---
	
	// 1. Eğriyi Hesapla (L Şekli)
	// UV.x solda 0, sağda 1'dir.
	// 0'ın üssü 0'dır (Sol sabit kalır).
	// 1'in üssü 1'dir (Sağ en tepeye çıkar).
	// Aradaki değerler "sharpness" arttıkça 0'a yakın kalır, sonda aniden yükselir.
	// Bu da o "L" veya "Hook" şeklini verir.
	float curve = pow(UV.x, sharpness);
	
	// 2. Yükseklik Hesabı
	// Progress arttıkça uç kısım yukarı kalkar.
	float displacement = curve * bend_height * progress;
	
	// 3. Yön Düzeltme
	// Mesh ters olduğu için "Yukarı" aslında "Pozitif Y" yönüdür.
	// Eğer mesh düz olsaydı (scale.y pozitif), displacement'i negatif yapardık.
	float dir = mesh_is_flipped ? 1.0 : -1.0;
	
	// Hareketi Uygula
	VERTEX.y += displacement * dir;
	
	// 4. X Ekseninde Daralma (Gerçekçilik için)
	// Bir şeyi yukarı bükerseniz, ucu hafifçe sola (içeri) gelir.
	// Bunu yapmazsak kağıt uzuyormuş gibi görünür.
	VERTEX.x -= curve * (bend_height * 0.2) * progress;
}

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	
	// İstersen bükülen kısma hafif bir gölge/parlaklık ekleyebilirsin
	// Sol taraf (sabit) koyu, kalkan taraf açık olabilir
	// col.rgb *= 0.9 + (UV.x * 0.2);
	
	COLOR = col;
}