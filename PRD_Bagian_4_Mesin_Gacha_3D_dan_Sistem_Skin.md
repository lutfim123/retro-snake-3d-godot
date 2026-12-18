# PRD BAGIAN 4 (DARI 5): MESIN KAPSUL GACHA 3D (MURNI RNG), KATALOG 16 SKIN ULAR 3D & PODIUM LOCKER 3D
**Proyek:** Retro Snake 3D: Wager & Scales  
**Engine:** Godot Engine 4.x (Murni 3D — `Node3D`, GDScript 2.0)  
**Prasyarat:** Melanjutkan implementasi di atas [PRD_Bagian_3_Ekonomi_dan_Sistem_Judi_Arcade.md](file:///d:/Programmer/Game%20Development/game%203d%20ular/PRD_Bagian_3_Ekonomi_dan_Sistem_Judi_Arcade.md)

---

## 1. Tujuan & Batasan Scope Bagian 4

Bagian 4 bertujuan menghadirkan **tujuan utama pengumpulan koin pemain**, yaitu memutar **Mesin Kapsul Gacha 3D** dengan sistem **100% Murni Gacha (Pure Local RNG tanpa server dan tanpa manipulasi pity)** untuk mendapatkan **item/skin ular 3D langka**, mempreviewnya di atas podium putar 3D, dan memakainya langsung di dalam Arena Snake 3D.

### Yang Dikerjakan di Bagian 4:
1. **`SkinRegistry.gd` (Autoload) & `ProceduralMeshBuilder.gd`:** Database lengkap **16 Skin Ular 3D** terbagi dalam 5 tingkat kelangkaan (*Common, Rare, Epic, Legendary, Mythic*) lengkap dengan variasi bentuk geometri segmen 3D, aksesoris kepala 3D (mahkota, tanduk, visor, cincin halo), material PBR / `ShaderMaterial` kustom, dan jejak `GPUParticles3D`.
2. **`InventoryManager.gd` (Autoload):** Pengelola koleksi skin berbasis kuantitas (`owned_skins[skin_id] = count` untuk mendukung barter ke teman di Bagian 5), skin aktif (`equipped_skin_id`), algoritma *Pure Weighted RNG Gacha*, dan fitur opsional *Salvage* duplikat.
3. **`GachaMachine3D.tscn`:** Mesin Gashapon Kapsul 3D interaktif dengan kubah kaca transparan berisi puluhan bola kapsul 3D, animasi putar engkol, animasi kapsul terbelah dengan efek cahaya & ledakan partikel 3D sesuai tier kelangkaan (*1x Pull* & *10x Multi-Pull*).
4. **`SkinLocker3D.tscn`:** Ruang koleksi & *3D Turntable Showcase* (podium putar 360° dengan mouse drag) untuk memeriksa detail 3D setiap skin, mengganti skin aktif, atau melebur stok duplikat.
5. **Integrasi Penuh ke `Snake3D.tscn`:** Ular pemain di `PlayArena3D.tscn` dan ular demo di `MainMenu3D.tscn` otomatis merender model 3D, shader, aksesoris kepala, dan jejak partikel dari skin yang sedang di-*equip*!

---

## 2. Sistem Murni Gacha (100% Pure Offline RNG)

Sesuai spesifikasi utama proyek, sistem undian Gacha berjalan **100% lokal tanpa koneksi server dan murni berbasis peluang matematika (*Pure Independent RNG — No Pity Timer*)**, sehingga mendapatkan skin *Legendary* atau *Mythic* benar-benar menjadi kebanggaan keberuntungan murni yang meningkatkan nilai tukar/barter antar-teman!

### 2.1 Biaya Putaran & Tabel Probabilitas Murni
* **1x Kapsul Gacha:** **`100 🪙 Snake Coins`**
* **10x Multi-Gacha:** **`900 🪙 Snake Coins`** *(Diskon hemat 100 Koin)*

| Tier Kelangkaan | Peluang Murni (`Weight`) | Warna Cahaya & Kapsul 3D | Fitur Visual Khusus Skin 3D | Nilai Salvage Duplikat |
| :--- | :---: | :--- | :--- | :---: |
| ⚪ **COMMON** | **`55.0%`** (`550 / 1000`) | Hijau Retro / Putih | Variasi geometri dasar & pola belang dual-tone PBR | `+20 🪙` |
| 🔵 **RARE** | **`27.0%`** (`270 / 1000`) | Biru Sian Bercahaya | Geometri silinder/prisma, tekstur metalik & aksen menyala | `+45 🪙` |
| 🟣 **EPIC** | **`13.0%`** (`130 / 1000`) | Ungu Elektrik | Aksesoris kepala 3D + Emissive Glow + Jejak Partikel 3D ringan | `+110 🪙` |
| 🟡 **LEGENDARY** | **`4.5%`** (`45 / 1000`) | Emas Berkilau | Aksesoris kepala mewah + Custom `ShaderMaterial` + Trail 3D penuh | `+300 🪙` |
| 🔴 **MYTHIC** | **`0.5%`** (`5 / 1000`) | Merah Kirmizi / Pelangi | Geometri mengambang + Prismatic/Void Shader + Aura & Trail Epik | `+800 🪙` |

* **Algoritma Penarikan (`InventoryManager.roll_pure_gacha()`):**
  1. Tarik bilangan bulat acak `roll = rng.randi_range(1, 1000)`.
  2. Tentukan tier berdasarkan rentang kumulatif (`1..550` Common, `551..820` Rare, `821..950` Epic, `951..995` Legendary, `996..1000` Mythic).
  3. Pilih secara seragam (`pick_random()`) satu skin dari daftar skin di dalam tier tersebut.
  4. Tambahkan `+1` pada `owned_skins[skin_id]` dan langsung panggil `SaveManager.save_game()`.

---

## 3. Katalog Lengkap 16 Skin Ular 3D (`SkinRegistry.gd`)

Setiap skin dibangun secara prosedural-modular melalui `ProceduralMeshBuilder.gd` agar seluruhnya berwujud **model 3D yang berbeda secara nyata** (bukan sekadar ganti warna datar!):

### ⚪ Tier COMMON (4 Skin — Total Peluang 55.0%)
1. **`nokia_classic_voxel`** *(Starter Default — Dimiliki 1x sejak awal, juga ada di pool)*: Kubus bevel hijau tua LCD Nokia `#1a2414` dengan mata piksel 3D kontras.
2. **`desert_sand_viper`**: Segmen silinder pipih warna pasir gurun `#d4a359` & belang cokelat tanah `#6e4720`.
3. **`arctic_snow_worm`**: Segmen bulat halus putih salju `#eef7ff` & biru muda `#99c5e8` (`roughness = 0.3`).
4. **`jungle_bamboo_snake`**: Segmen ruas bambu silinder hijau zamrud `#2e8b57` dengan cincin kuning muda.

### 🔵 Tier RARE (4 Skin — Total Peluang 27.0%)
5. **`titanium_mecha_mk1`**: Pelat baja bersegi (`BoxMesh` bertingkat) abu-abu perak metalik (`metallic = 0.9`, `roughness = 0.2`) dengan lampu indikator biru.
6. **`ruby_crystal_serpent`**: Geometri prisma kristal (`PrismMesh` / oktahedron) merah rubi mengkilap sedikit transparan & memantulkan cahaya.
7. **`toxic_neon_hazard`**: Segmen hitam karbon doff dengan strip garis hijau radioaktif `#39ff14` (`emission_energy = 1.8`).
8. **`royal_amethyst_cobra`**: Segmen ungu tua metalik dengan aksen emas tipis di tiap sambungan punggung.

### 🟣 Tier EPIC (3 Skin — Total Peluang 13.0%)
9. **`cyberpunk_visor_viper`**:
   * *Geometri & Kepala:* Bodi hitam-sian neon dilengkapi **Kacamata Cyber Visor 3D (`BoxMesh` melengkung emissive magenta)** di kepala.
   * *Trail 3D:* Meninggalkan partikel kubus piksel digital sian-magenta (`GPUParticles3D`).
10. **`inferno_magma_wyrm`**:
    * *Geometri & Kepala:* Segmen batu vulkanik retak dengan **Sepasang Tanduk Iblis Melengkung 3D** & `ShaderMaterial` denyut lahar oranye-merah menyala.
    * *Trail 3D:* Percikan bara api & asap tipis yang naik ke atas.
11. **`frostbite_glacier_drake`**:
    * *Geometri & Kepala:* Kristal es biru tajam dengan **Mahkota Puncak Es 3D** di kepala & material es reflektif bercahaya dingin.
    * *Trail 3D:* Butiran kepingan salju biru-putih berkilauan.

### 🟡 Tier LEGENDARY (3 Skin — Total Peluang 4.5%)
12. **`golden_pharaoh_king`**:
    * *Geometri & Kepala:* Seluruh tubuh berlapis **Emas Murni 24K PBR** (`metallic = 1.0`, `roughness = 0.12`) dengan belang lapis lazuli biru kerajaan serta **Mahkota Raja Mesir / Royal Crown 3D** berpermata merah di atas kepala!
    * *Trail 3D:* Jejak kilauan bintang & debu emas mewah di sepanjang lintasan arena.
13. **`jade_celestial_dragon`**:
    * *Geometri & Kepala:* Silinder sisik naga giok hijau bercahaya dengan **Tanduk Rusa Naga Emas, Kumis Naga 3D & Jambul Punggung 3D** di sepanjang badan!
    * *Trail 3D:* Kabut awan energi hijau zamrud & partikel cahaya emas.
14. **`matrix_hologram_3310`**:
    * *Geometri & Kepala:* Penghormatan tertinggi untuk Nokia klasik — `ShaderMaterial` **3D Hologram Scanline Hijau Transparan** berbingkai garis tepi terang dengan antena mini HP jadul 3D di kepala!
    * *Trail 3D:* Hujan angka/kubus kode matriks hijau menyala.

### 🔴 Tier MYTHIC / SECRET (2 Skin — Total Peluang 0.5%)
15. **`astral_void_ouroboros`**:
    * *Geometri & Kepala:* Segmen bola energi (`SphereMesh`) hitam kosmik yang mengambang tanpa menyentuh tanah, dikelilingi cincin orbit mini + **Cincin Halo Bercahaya (`TorusMesh`)** berputar di atas kepala & shader bintang galaksi bergerak!
    * *Trail 3D:* Pusaran partikel nebula ungu-hitam & kilatan petir ruang angkasa.
16. **`prismatic_omega_seraph`**:
    * *Geometri & Kepala:* Kristal berlian putih-emas dengan **Sayap Energi Kecil 3D di sisi kepala + Halo Emas**, menggunakan **`ShaderMaterial` Prismatic RGB Iridescent** yang membiaskan spektrum warna pelangi halus seiring sudut kamera 3D!
    * *Trail 3D:* Jejak cahaya prisma pelangi & bulu cahaya bercahaya (`WorldEnvironment` Glow memancar kuat).

---

## 4. Desain Scene Mesin Gacha 3D (`GachaMachine3D.tscn`)

1. **Panggung & Mesin 3D:**
   * Mesin kapsul 3D setinggi `5.5m` berdiri di atas podium melingkar: bodi bawah metalik merah-emas, engkol putar 3D di dada mesin, corong pintu keluar kapsul, serta **Kubah Kaca Transparan 3D** di bagian atas yang berisi `24` bola kapsul 3D warna-warni.
2. **Urutan Animasi Sinematik Gacha 3D:**
   * Pemain menekan `[ 1x PULL (100 🪙) ]` atau `[ 10x PULL (900 🪙) ]` (tersedia tombol `[ SKIP ANIMASI ]` di pojok kanan atas).
   * **Fase 1 (Aduk Kapsul - 0.8s):** Engkol 3D berputar `360°`, seluruh bola di dalam kubah kaca melompat dan berputar acak disertai SFX mesin berderak.
   * **Fase 2 (Kapsul Jatuh & Suspense Upgrade - 1.0s):** Satu bola kapsul 3D meluncur keluar ke pedestal depan kamera dan bergetar kencang. Lampu `OmniLight3D` kapsul menyala sesuai warna tier; khusus jika hasilnya *Legendary* atau *Mythic*, tampilkan efek *fake-out upgrade* (cahaya ungu tiba-tiba retak dan meledak menjadi sorot **Emas / Merah Prismatic** + *3D Camera Shake*!).
   * **Fase 3 (Reveal Model Ular 3D - Live Showcase):** Cangkang atas dan bawah kapsul 3D terpental terbuka, meledakkan konfeti `GPUParticles3D`, dan memunculkan **Model Ular 3D Lengkap (5 segmen melingkar)** berputar di udara!
   * Untuk **10x Multi-Pull**, setelah animasi kapsul dengan rarity tertinggi ditampilkan, layar memperlihatkan **Rak Panggung 10 Kapsul Terbuka 3D** sekaligus sehingga pemain bisa memotret/memamerkan hasil *gacha pull*-nya!
3. **Panel Transparansi Drop Rate:** Tombol `[ 📊 LIHAT DROP RATE ]` menampilkan tabel persentase resmi `55% / 27% / 13% / 4.5% / 0.5%` beserta seluruh daftar 16 skin.

---

## 5. Ruang Podium Koleksi Skin 3D (`SkinLocker3D.tscn`)

* **3D Turntable Podium:** Di tengah ruangan terdapat podium silinder 3D berlampu sorot atas tempat model ular 3D dari skin yang disorot ditampilkan sepanjang 7 segmen membentuk kurva huruf-S yang gagah (lengkap dengan animasi partikel jejaknya yang menyala live!).
* **Interaksi Kamera 3D:** Pemain dapat menggeser mouse (*click & drag horizontal*) untuk memutar podium `360°` dan menggunakan *scroll wheel* untuk *zoom in/out* melihat detail mahkota, sisik, atau shader dari dekat!
* **Panel Informasi & Manajemen Stok:**
  * Menampilkan Nama Skin, Badge Rarity, Deskripsi Lore Singkat, dan **Jumlah Dimiliki (`Stok: x3`)**.
  * Tombol **`[ ✓ SEDANG DIPAKAI ]`** / **`[ PAKAI SKIN INI ]`** (untuk skin dengan `stok >= 1`).
  * Tombol **`[ ♻️ LEBUR 1 DUPLIKAT (+X 🪙) ]`**: Hanya aktif jika `stok >= 2` (tidak pernah bisa melebur kopi terakhir agar koleksi tidak hilang karena salah klik; untuk melepas kopi terakhir hanya bisa melalui fitur *Tukar ke Teman* di Bagian 5).

---

## 6. Kriteria Penerimaan (Acceptance Criteria) Bagian 4

- [ ] Seluruh 16 Skin Ular 3D terdaftar lengkap di `SkinRegistry.gd` dengan perbedaan bentuk geometri 3D, material/shader, aksesoris kepala 3D, dan partikel jejak 3D yang terlihat jelas.
- [ ] `GachaMachine3D.tscn` memotong saldo koin secara akurat (`100 🪙` untuk 1x, `900 🪙` untuk 10x), menampilkan animasi mesin kapsul 3D & reveal model ular 3D sesuai warna tier, serta mendukung tombol *Skip*.
- [ ] Probabilitas Gacha berjalan 100% murni lokal tanpa server sesuai bobot `55% / 27% / 13% / 4.5% / 0.5%`, dan setiap skin yang didapat menambah jumlah stok (`owned_skins[id] += 1`) di `SaveManager`.
- [ ] `SkinLocker3D.tscn` memungkinkan pemain memutar podium 3D 360°, melihat status koleksi (`Terbuka / ???`), melebur duplikat (`stok >= 2`), dan menekan *Equip*.
- [ ] Ketika skin di-*equip*, wujud ular pemain saat bermain di `PlayArena3D.tscn` (Level 1, 2, dan 3) langsung berubah sesuai model 3D, aksesoris kepala, shader, dan jejak partikel skin tersebut tanpa menurunkan performa FPS.
