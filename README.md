# Retro Snake 3D: Wager & Scales

Game **Snake 3D** bergaya klasik Nokia yang dikembangkan menggunakan **Godot Engine 4** (**100% Murni 3D — `Node3D`, GDScript 2.0**) untuk tugas mata kuliah **Game Development**. Proyek ini mengadaptasi mekanik klasik Snake ke dalam ruang diorama 3D dengan tambahan sistem ekonomi *Snake Coins* (murni dari gameplay), fitur taruhan (*Pre-Run Wager* & *3D Arcade Casino Lounge*), **Mesin Kapsul Gacha 3D** (*pure local RNG*), serta protokol **tukar skin offline tanpa koneksi internet dan tanpa server aktif** berbasis kriptografi `HMAC-SHA256`.

---

## Status Progres Saat Ini

- [x] **Dokumen Perencanaan (PRD Lengkap 5 Bagian)** — Selesai
- [x] **Bagian 1: Core 3D Snake & Diorama Arena** — Selesai & dapat dimainkan di Godot 4
- [x] **Bagian 2: 3 Level Progresif (*Classic, Tunnels, Labyrinth*), Rintangan 3D, *Event Tikus Langka 3D*, Main Menu Diorama 3D & Audio Prosedural** — Selesai & dapat dimainkan di Godot 4
- [x] **Bagian 3: Ekonomi *Snake Coins*, *Pre-Run Wager* & *3D Arcade Casino Lounge*** — Selesai & dapat dimainkan di Godot 4
- [x] **Bagian 4: Mesin Kapsul Gacha 3D (*Pure RNG*), Katalog 16 Skin 3D & Podium *Skin Locker 3D*** — Selesai & dapat dimainkan di Godot 4
- [ ] **Bagian 5:** Protokol Tukar Skin Offline (`HMAC-SHA256`), Enkripsi Save Anti-Cheat & Polish Akhir

---

## Daftar Dokumen PRD

Proyek dipecah menjadi 1 dokumen induk dan 5 bagian modular agar pengerjaan tetap terstruktur:

| Dokumen | Fokus Utama |
| :--- | :--- |
| [PRD_00_Master_Overview.md](PRD_00_Master_Overview.md) | Visi proyek, transformasi 2D ke 3D, kontrak arsitektur folder/Autoload, dan skema save terenkripsi. |
| [PRD_Bagian_1_Core_3D_Snake_dan_Arena.md](PRD_Bagian_1_Core_3D_Snake_dan_Arena.md) | Setup Godot 4, arena diorama 3D (`MultiMeshInstance3D`), 3 mode `Camera3D`, dan mekanik ular 3D berbasis `Array[Vector2i]`. |
| [PRD_Bagian_2_Progresi_Level_Event_dan_UI_3D.md](PRD_Bagian_2_Progresi_Level_Event_dan_UI_3D.md) | Sistem 3 level terkunci (*Strict Level Locking*), rintangan 3D, *EXP Bar*, *Event Tikus Langka 3D*, Main Menu 3D, dan audio prosedural. |
| [PRD_Bagian_3_Ekonomi_dan_Sistem_Judi_Arcade.md](PRD_Bagian_3_Ekonomi_dan_Sistem_Judi_Arcade.md) | Ekonomi *Snake Coins* murni dari gameplay, taruhan tantangan (*Pre-Run Wager*), serta *3D Slot Machine* & *Double-or-Nothing Coin Flip 3D*. |
| [PRD_Bagian_4_Mesin_Gacha_3D_dan_Sistem_Skin.md](PRD_Bagian_4_Mesin_Gacha_3D_dan_Sistem_Skin.md) | Mesin Kapsul Gacha 3D (*Pure RNG*), katalog 16 skin ular 3D lengkap dengan shader & `GPUParticles3D`, dan *Skin Locker 3D*. |
| [PRD_Bagian_5_Offline_Trade_Kriptografi_dan_Polish.md](PRD_Bagian_5_Offline_Trade_Kriptografi_dan_Polish.md) | Protokol tukar/barter skin offline tanpa server (`HMAC-SHA256`), file `.snktrade`, mode demo 2 profil, & polish export. |

---

## Cara Menjalankan Proyek (Godot Engine 4)

1. Pastikan sudah terpasang **Godot Engine 4.x** (dikembangkan/diuji pada Godot 4).
2. Clone repository ini:
   ```bash
   git clone https://github.com/lutfim123/retro-snake-3d-godot.git
   cd retro-snake-3d-godot
   ```
3. Buka **Godot Project Manager** -> klik **Import** -> arahkan ke file `project.godot`.
4. Tekan **`F5`** (atau tombol **Play**) untuk menjalankan scene utama saat ini (`MainMenu3D.tscn`).

---

## Kontrol Permainan

| Tombol | Aksi |
| :--- | :--- |
| `W` / `A` / `S` / `D` atau `Arrow Keys` | Menggerakkan & membelokkan ular 3D |
| `C` | Ganti sudut pandang `Camera3D` (*Angled 3D*, *Overhead 3D*, *Chase 3D*) |
| `P` atau `Esc` | Jeda / Lanjutkan permainan (*Pause*) |
| `F` atau `F11` | Beralih mode *Fullscreen* / *Windowed* |
| `M` | *Mute* / *Unmute* audio |
| `Space` atau `Enter` | Mulai ulang saat *Game Over* / konfirmasi |

---

## Struktur Folder Proyek

```text
.
├── project.godot                     # Konfigurasi Godot 4, InputMap & Autoload
├── icon.svg                          # Ikon aplikasi proyek
├── autoload/
│   ├── AudioManager.gd               # Synthesizer SFX/chiptune prosedural (AudioStreamWAV)
│   ├── EconomyManager.gd             # Ekonomi Snake Coins, reward & logika kontrak taruhan
│   ├── GameManager.gd                # Konstanta Grid 3D, konfigurasi level, skor & kontrol window
│   ├── InventoryManager.gd           # Kepemilikan skin, equip aktif, salvage & pure gacha RNG
│   ├── SaveManager.gd                # Penyimpanan lokal terenkripsi & integrity hash
│   └── SkinRegistry.gd               # Database 16 skin 3D, bobot rarity & palet visual
├── scenes/
│   ├── main_menu/
│   │   └── MainMenu3D.tscn / .gd     # Main menu diorama 3D live & pemilih level
│   ├── casino/
│   │   └── CasinoLounge3D.tscn / .gd # Ruang kasino arcade 3D (Slot 3D & Coin Flip 3D)
│   ├── gacha/
│   │   └── GachaMachine3D.tscn / .gd # Mesin kapsul Gacha 3D & animasi reveal rarity
│   ├── inventory_trade/
│   │   └── SkinLocker3D.tscn / .gd   # Podium putar 3D preview 16 skin & manajemen koleksi
│   └── gameplay/
│       ├── ArenaCamera3D.gd          # 3 preset Camera3D + efek 3D Camera Shake
│       ├── PlayArena3D.tscn / .gd    # Diorama arena 3D, lighting, dinding & apel 3D
│       ├── Snake3D.tscn / .gd        # State machine ular, Direction Queue & interpolasi 3D
│       └── HUD.tscn / .gd            # Overlay skor, prompt start, pause & Game Over
└── scripts/
    └── utils/
        └── ProceduralMeshBuilder.gd  # Pembangun mesh 3D ular, apel & partikel 3D
```

---

## Riwayat Versi (Git Tags)

Setiap milestone proyek ditandai dengan *Git Tag* sehingga siapa pun dapat mengunduh atau berpindah ke versi tertentu kapan saja:

| Tag | Deskripsi |
| :--- | :--- |
| `v0.1-bagian1` | Core 3D Snake & Diorama Arena |
| `v0.2-bagian2` | 3 Level Progresif, Event Tikus Langka 3D, Main Menu 3D & Audio Prosedural |
| `v0.3-bagian3` | Ekonomi *Snake Coins*, *Pre-Run Wager* & *3D Arcade Casino Lounge* |
| `v0.4-bagian4` | Mesin Kapsul Gacha 3D (*Pure RNG*), Katalog 16 Skin 3D & Podium *Skin Locker 3D* |

Untuk berpindah ke versi tertentu melalui terminal:
```bash
git fetch --tags
git checkout v0.2-bagian2   # Contoh kembali ke versi Bagian 2
git checkout main           # Kembali ke versi terbaru
```

---

## Panduan Kolaborasi Kelompok (Melanjutkan Bagian 5)

Untuk teman sekelompok yang ingin melanjutkan pengembangan fitur berikutnya secara bertahap:
1. Selalu tarik pembaruan terbaru terlebih dahulu (`git pull origin main`).
2. Baca dokumen [PRD_00_Master_Overview.md](PRD_00_Master_Overview.md) untuk memahami kontrak nama Autoload dan struktur save data.
3. Lanjutkan tahap akhir **Bagian 5** (Protokol Tukar Skin Offline `HMAC-SHA256`, Enkripsi Save Anti-Cheat & Polish Akhir) sesuai `PRD_Bagian_5_Offline_Trade_Kriptografi_dan_Polish.md`.
4. Pastikan tidak pernah menambahkan folder `.godot/` ke dalam commit (sudah otomatis dikecualikan oleh `.gitignore`).
