# MASTER PRD: RETRO SNAKE 3D — WAGER & GACHA EDITION
**Dokumen Kebutuhan Produk (Product Requirements Document) — Tugas Mata Kuliah Game Development**

---

## 1. Identitas & Ringkasan Proyek

| Atribut | Spesifikasi |
| :--- | :--- |
| **Judul Game** | **Retro Snake 3D: Wager & Scales** *(Working Title)* |
| **Genre** | 3D Classic Arcade / High-Risk Wager / Gacha Collector |
| **Game Engine** | **Godot Engine 4.x** (Murni 3D — `Node3D`, Forward+ / Compatibility Renderer, GDScript 2.0) |
| **Platform Target** | Desktop PC (Windows `.exe`) — *Mendukung kontrol Keyboard & Mouse (opsional Mobile Touch)* |
| **Referensi Dasar** | Adaptasi & evolusi penuh ke ruang **3D** dari proyek storyboard 2D *Retro Snake* (`Tugas storyboard`) |
| **Mode Jaringan** | **100% Offline (Tanpa Internet & Tanpa Server Aktif)** |
| **Target Audiens** | Pemain kasual, penggemar game arcade retro, penyuka koleksi skin (*gacha collector*), dan komunitas mahasiswa/teman kampus yang gemar adu skor serta barter item secara lokal. |

### Visi Produk
Mengangkat game legendaris **Ular Nokia (Retro Snake)** dari bidang datar 2D menjadi pengalaman **Diorama Arcade 3D** yang modern, imersif, dan penuh ketegangan. Selain mempertahankan mekanik klasik yang solid dari proyek referensi (3 level bertahap dengan *strict level locking*, *EXP progress bar*, dan *event Tikus Langka*), game ini mengintegrasikan **siklus ekonomi tertutup (*Closed-Loop Play-to-Gacha*)**:
1. **Main untuk Modal:** Pemain mengumpulkan **Snake Coins** murni dari keahlian bermain Snake 3D (tanpa mikrotransaksi uang asli).
2. **Fitur Taruhan / "Judi" In-Game (*Arcade Risk & Wager*):** Pemain dapat melipatgandakan (atau kehilangan!) koin mereka melalui **Taruhan Tantangan Sebelum Main (*Pre-Run Wager*)** maupun **3D Arcade Casino Lounge** (Mesin Slot 3D & Koin *Double-or-Nothing* 3D).
3. **Murni Gacha 3D:** Koin digunakan untuk memutar **Mesin Kapsul Gacha 3D** dengan probabilitas RNG murni (tanpa server) demi memburu 15+ skin ular 3D dari tingkat *Common* hingga *Mythic* lengkap dengan model geometri unik, shader bercahaya, dan efek jejak partikel 3D (`GPUParticles3D`).
4. **Tukar Skin ke Teman Tanpa Internet & Tanpa Server:** Skin yang dimiliki dapat dikirim atau dibarter dengan teman menggunakan protokol **Kode Pertukaran Kriptografi Offline (HMAC-SHA256 Signed Trade Code / File `.snktrade` / Visual QR)** yang anti-duplikasi dan tidak bisa diklaim ulang.

---

## 2. Transformasi dari Referensi Storyboard (2D Phaser -> 3D Godot 4)

Seluruh fitur inti pada referensi storyboard dipertahankan dan ditingkatkan ke ruang 3D penuh (**bukan 2D sprite di atas layar**):

| Elemen pada Storyboard Referensi (2D) | Implementasi Baru di Godot Engine (Murni 3D) |
| :--- | :--- |
| Canvas HTML5 640x480 palet hijau Nokia | Arena Papan Diorama 3D (`MultiMeshInstance3D`) di bidang `XZ` dengan pencahayaan `DirectionalLight3D`, bayangan nyata, dan efek Glow `WorldEnvironment`. |
| Ular kotak piksel 16x16 (`Array` 2D) | Segmen Ular 3D (`MeshInstance3D`: kepala beranimasi, mata/mahkota/tanduk 3D, badan, ekor meruncing) yang bergerak di atas petak 3D dengan interpolasi `lerp` mulus namun logika tetap `Array[Vector2i]`. |
| Kamera statis 2D | `Camera3D` perspektif *angled top-down* (sudut kemiringan ~58°–62°) dengan fitur *dynamic camera shake 3D* saat menabrak atau jackpot, serta kamera sinematik di ruang Gacha & Showcase. |
| 3 Level Terkunci (*Classic, Tunnels, Labyrinth*) | 3 Arena 3D bertema dengan balok rintangan 3D menjulang (`BoxMesh` bertekstur bevel/monolit), *strict locking*, dan *Target EXP Progress Bar*. |
| Event *Tikus Langka* (8 detik +50 poin & +2 EXP) | Model **Tikus Emas/Cyber 3D** yang berlari/berputar di petak arena dengan *3D floating countdown*, kepulan asap `GPUParticles3D`, bonus skor, EXP, **dan jackpot Snake Coins**. |
| Hanya mengejar High Score | Siklus lengkap: **Main Snake 3D -> Dapat Koin -> Taruhan Wager / Arcade Casino 3D -> Putar Mesin Kapsul Gacha 3D -> Koleksi & Tukar Skin 3D Offline ke Teman**. |

---

## 3. Arsitektur Global Proyek Godot 4 (Kontrak Antar-Bagian)

Agar kelima bagian PRD dapat dikerjakan secara bertahap dalam sesi terpisah tanpa konflik kode, seluruh bagian **WAJIB** mematuhi struktur folder, nama Autoload Singleton, dan skema penyimpanan berikut:

### 3.1 Struktur Direktori Standar (`res://`)
```text
res://
├── project.godot
├── autoload/
│   ├── GameManager.gd          # State global, konfigurasi level, skor & transisi scene
│   ├── SaveManager.gd          # Penyimpanan lokal terenkripsi & integritas hash
│   ├── AudioManager.gd         # Generator SFX/BGM chiptune & arcade prosedural
│   ├── EconomyManager.gd       # Saldo Snake Coins, kalkulasi reward & logika taruhan
│   ├── SkinRegistry.gd         # Database statis 15+ Skin 3D, rarity weight & builder mesh/shader
│   ├── InventoryManager.gd     # Kepemilikan skin (owned qty), equip aktif & gacha RNG
│   └── OfflineTradeManager.gd  # Kriptografi HMAC-SHA256, escrow barter & kode tukar offline
├── scenes/
│   ├── main_menu/
│   │   └── MainMenu3D.tscn     # Menu utama dengan latar diorama ular 3D live
│   ├── gameplay/
│   │   ├── PlayArena3D.tscn    # Scene utama permainan Snake 3D
│   │   ├── Snake3D.tscn        # Kontainer node ular 3D modular
│   │   └── HUD.tscn            # Overlay skor, EXP bar, koin, timer tikus, modal level/wager
│   ├── casino/
│   │   └── CasinoLounge3D.tscn # Ruang mini-game taruhan 3D (Slot 3D & Coin Flip 3D)
│   ├── gacha/
│   │   └── GachaMachine3D.tscn # Mesin kapsul Gacha 3D & animasi reveal rarity
│   └── inventory_trade/
│       ├── SkinLocker3D.tscn   # Podium putar 3D preview skin & manajemen koleksi
│       └── OfflineTradeUI.tscn # Antarmuka kirim/barter kode tukar, QR matriks & file .snktrade
└── scripts/
    └── utils/
        ├── ProceduralMeshBuilder.gd # Helper pembuat geometri 3D & material skin
        └── Base32Codec.gd           # Encoder/decoder kode tukar ramah ketik (tanpa karakter ambigu)
```

### 3.2 Skema Data Save Terenkripsi (`user://snake3d_save.dat`)
Disimpan menggunakan `FileAccess.open_encrypted_with_pass()` dengan checksum SHA-256 internal:
```json
{
  "version": 1,
  "player_profile": {
    "player_id": "SNK-8F4K-29XM",
    "display_name": "Player_1",
    "created_unix": 1766050000
  },
  "progression": {
    "unlocked_level": 1,
    "high_score": 0,
    "level_high_scores": { "1": 0, "2": 0, "3": 0 },
    "total_games_played": 0,
    "total_apples_eaten": 0,
    "total_mice_caught": 0
  },
  "economy": {
    "coins": 100,
    "lifetime_coins_earned": 100,
    "lifetime_coins_wagered": 0,
    "lifetime_coins_won": 0
  },
  "inventory": {
    "equipped_skin_id": "nokia_classic_voxel",
    "owned_skins": {
      "nokia_classic_voxel": 1
    },
    "total_gacha_pulls": 0
  },
  "trade_security": {
    "active_escrow": {},
    "redeemed_nonces": [],
    "trade_history": []
  },
  "settings": {
    "sfx_muted": false,
    "bgm_muted": false,
    "fullscreen": false,
    "graphics_quality": "high"
  }
}
```

---

## 4. Strategi Pemecahan 5 Bagian (Anti-Limit 5 Jam)

Proyek ini sengaja dipecah menjadi **5 dokumen PRD modular yang berurutan**. Setiap bagian dirancang agar dapat diselesaikan, diuji, dan diverifikasi secara mandiri dalam **1 sesi kerja singkat** sehingga tidak menguras kuota/waktu eksekusi (menghindari *limit 5 jam*).

| Urutan | File PRD | Fokus Implementasi | Output yang Bisa Langsung Dimainkan |
| :---: | :--- | :--- | :--- |
| **Bagian 1** | [PRD_Bagian_1_Core_3D_Snake_dan_Arena.md](file:///d:/Programmer/Game%20Development/game%203d%20ular/PRD_Bagian_1_Core_3D_Snake_dan_Arena.md) | Setup proyek Godot 4, lantai grid 3D, kamera 3D, pergerakan ular 3D berbasis `Array[Vector2i]`, makan apel 3D, deteksi tabrakan dasar. | Prototype Snake 3D murni yang sudah bisa digerakkan, makan apel, memanjang, dan mati menabrak dinding/ekor. |
| **Bagian 2** | [PRD_Bagian_2_Progresi_Level_Event_dan_UI_3D.md](file:///d:/Programmer/Game%20Development/game%203d%20ular/PRD_Bagian_2_Progresi_Level_Event_dan_UI_3D.md) | 3 Level & rintangan 3D (*Classic, Tunnels, Labyrinth*), *Strict Level Locking*, *EXP Bar*, *Event Tikus Langka 3D*, Main Menu Diorama 3D, Game Over, & Audio Prosedural. | Game Snake 3D utuh setara fitur lengkap *Tugas Storyboard* dalam balutan visual & audio 3D penuh. |
| **Bagian 3** | [PRD_Bagian_3_Ekonomi_dan_Sistem_Judi_Arcade.md](file:///d:/Programmer/Game%20Development/game%203d%20ular/PRD_Bagian_3_Ekonomi_dan_Sistem_Judi_Arcade.md) | Ekonomi *Snake Coins* dari gameplay, **Pre-Run Wager** (taruhan target sebelum main), serta **3D Casino Lounge** (Mesin Slot 3D & Koin *Double-or-Nothing* 3D). | Pemain dapat mencari modal koin dari main Snake lalu mempertaruhkannya di Wager atau ruang Kasino Arcade 3D. |
| **Bagian 4** | [PRD_Bagian_4_Mesin_Gacha_3D_dan_Sistem_Skin.md](file:///d:/Programmer/Game%20Development/game%203d%20ular/PRD_Bagian_4_Mesin_Gacha_3D_dan_Sistem_Skin.md) | **Mesin Kapsul Gacha 3D** (animasi 1x & 10x pull, pure RNG 5 tier rarity), katalog **15+ Skin Ular 3D** (mesh, shader, partikel jejak), & Podium **Skin Locker 3D**. | Pemain bisa gacha menggunakan koin, mengoleksi skin langka, mempreview di podium 3D, dan memakainya bermain di arena. |
| **Bagian 5** | [PRD_Bagian_5_Offline_Trade_Kriptografi_dan_Polish.md](file:///d:/Programmer/Game%20Development/game%203d%20ular/PRD_Bagian_5_Offline_Trade_Kriptografi_dan_Polish.md) | **Sistem Tukar Skin Offline Tanpa Server** (Kode Kriptografi HMAC-SHA256, Kirim 1 Arah & Barter Escrow 2 Arah, QR Matriks Visual, File `.snktrade`), enkripsi save anti-cheat, & pengaturan grafis/export. | Game final 100% lengkap siap dipresentasikan & didemokan barter skin antar-teman tanpa koneksi internet! |

---

## 5. Panduan Cara Menjalankan Tiap Bagian di Sesi Berikutnya

Untuk mencegah terkena batas penggunaan 5 jam, **jalankan hanya 1 bagian per sesi percakapan** dengan menyalin prompt berikut secara berurutan:

* **Sesi 1:** `"Baca PRD_00_Master_Overview.md dan kerjakan seluruh spesifikasi pada PRD_Bagian_1_Core_3D_Snake_dan_Arena.md saja. Jangan mengerjakan bagian 2-5 dulu."`
* **Sesi 2:** `"Baca PRD_00_Master_Overview.md dan lanjutkan implementasi sesuai PRD_Bagian_2_Progresi_Level_Event_dan_UI_3D.md di atas kode Bagian 1 yang sudah ada."`
* **Sesi 3:** `"Baca PRD_00_Master_Overview.md dan lanjutkan implementasi sesuai PRD_Bagian_3_Ekonomi_dan_Sistem_Judi_Arcade.md."`
* **Sesi 4:** `"Baca PRD_00_Master_Overview.md dan lanjutkan implementasi sesuai PRD_Bagian_4_Mesin_Gacha_3D_dan_Sistem_Skin.md."`
* **Sesi 5:** `"Baca PRD_00_Master_Overview.md dan selesaikan tahap akhir sesuai PRD_Bagian_5_Offline_Trade_Kriptografi_dan_Polish.md."`

---

## 6. Catatan Etika Akademik (Konteks Fitur Taruhan & Gacha)

Untuk keperluan penilaian mata kuliah **Game Development**:
* **Simulasi Ekonomi Tertutup (*Simulated Arcade Gambling*):** Seluruh mekanik taruhan (*Wager*, *3D Slot*, *Coin Flip*) dan *Gacha* hanya menggunakan mata uang virtual (**Snake Coins**) yang **100% diperoleh dari keterampilan bermain game Snake 3D**, tanpa integrasi pembayaran uang nyata (*zero real-money gambling / no microtransactions*) dan tanpa konversi keluar (*no cash-out*).
* **Transparansi Probabilitas:** Layar Gacha dan Arcade Lounge wajib menampilkan tabel persentase peluang (*Drop Rate & Payout Odds*) secara terbuka kepada pemain sebagai bentuk edukasi matematika probabilitas dalam desain sistem game (*Game Economy & Systems Design*).
