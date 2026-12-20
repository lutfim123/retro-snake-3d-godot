# 🐍 Retro Snake 3D: Wager & Scales

[![Godot Engine](https://img.shields.io/badge/Godot%20Engine-4.8.stable-478CBF?style=for-the-badge&logo=godot-engine&logoColor=white)](https://godotengine.org/)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20Windows-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://github.com/lutfim123/retro-snake-3d-godot/releases/tag/v1.0.2)
[![Offline](https://img.shields.io/badge/Offline%20Trade-HMAC--SHA256-FF6B6B?style=for-the-badge)](#5-pertukaran-skin-100-offline-hmac-sha256)
[![License](https://img.shields.io/badge/License-All%20Rights%20Reserved-red?style=for-the-badge)](./LICENSE)

**Retro Snake 3D: Wager & Scales** adalah game arcade klasik ala Nokia yang dibangun ulang dalam **100% Pure 3D (`Node3D`)** menggunakan **Godot Engine 4.8**, lengkap dengan sistem taruhan koin (*Pre-Run Wager* & *3D Arcade Casino Lounge*), **Mesin Gacha Kapsul 3D Pure RNG**, serta **Pertukaran Skin 100% Offline** berbasis kriptografi **HMAC-SHA256** tanpa memerlukan koneksi internet maupun server aktif.

> 📥 **Download APK Android Terbaru (`v1.0.2`):**  
> [**Unduh RetroSnake3D.apk di GitHub Releases**](https://github.com/lutfim123/retro-snake-3d-godot/releases/tag/v1.0.2)

---

## ✨ Fitur Utama

### 1. 🎮 Core 3D Nokia Snake & 3 Level Progresif
- **100% Pure 3D (`Node3D`):** Seluruh papan grid `30x20`, rintangan, apel, tikus langka, hingga segmen ular dibangun secara prosedural menggunakan `MultiMeshInstance3D`, `ProceduralMeshBuilder`, dan material PBR/Shader kustom.
- **3 Level Terkunci Progresif:**
  - **Level 1 (`CLASSIC`):** Arena terbuka klasik (`150ms` tick).
  - **Level 2 (`TUNNELS`):** 4 dinding lorong sempit 3D (`115ms` tick).
  - **Level 3 (`LABYRINTH`):** 4 siku labirin 3D + Monolit Pusat + Mode *Endless* (`85ms` tick).
- **Special Event Tikus Langka 3D:** Muncul berkala selama 8 detik dengan hadiah skor & koin ekstra.
- **3 Mode Kamera 3D (`[C]`):** *Top-Down Classic*, *Isometric Arcade*, dan *Dynamic Follow Cam*.

### 2. 🎰 Ekonomi Koin & Sistem Taruhan (Wager + 3D Casino Lounge)
- **Play-to-Earn Coins:** Koin (`🪙`) diperoleh murni dari bermain (makan apel, tangkap tikus langka, naik level, dan rekor skor baru).
- **Pre-Run Wager:** Pasang kontrak taruhan nyawa sebelum bermain (Reguler, Perunggu, Perak, hingga *Daredevil All-In*).
- **3D Arcade Casino Lounge:**
  - **Viper Slot 3D:** Mesin slot 3 roda berputar 3D dengan efek *jackpot*.
  - **Coin Double-or-Nothing 3D:** Lempar koin 3D dengan *streak* ganda dan peluang langka koin berdiri (`10x`).

### 3. 🔮 Mesin Kapsul Gacha 3D (100% Pure RNG)
- **16 Skin Ular 3D Eksklusif** dalam 5 tingkat kelangkaan (*Common, Rare, Epic, Legendary, Mythic*) lengkap dengan aksesoris kepala 3D, *custom spatial shader*, dan jejak partikel (`GPUParticles3D`).
- **Tanpa Manipulasi Pity:** Peluang dihitung lokal secara independen dan transparan melalui panel **Drop Rate**.
- **Skin Locker 3D:** Podium putar 360° interaktif (*mouse drag* / *touch swipe* + zoom) dan fitur **Lebur Duplikat (*Salvage*)** menjadi koin.

### 4. 🔐 Pertukaran Skin 100% Offline (HMAC-SHA256)
- **Tanpa Internet & Tanpa Server:** Setiap perangkat otomatis memiliki **Player ID unik** (`SNK-XXXX-XXXX`).
- **Kirim 1 Arah (`GFT`) & Barter Escrow 1-lawan-1 (`OFR` -> `ACK`/`REJ`):** Paket dikodekan menjadi 29 karakter Base32 + tanda tangan **HMAC-SHA256**, terikat pada Player ID tujuan dan *Nonce* anti-duplikasi.
- Mendukung **Salin/Tempel Kode**, **Kartu Tiket QR**, serta ekspor/impor file **`.snktrade`**.

---

## 🎮 Kontrol

| Platform | Gerak Ular | Aksi / Navigasi |
| :--- | :--- | :--- |
| **PC (Windows)** | `W A S D` / `Panah` | `Spasi`/`Enter` Konfirmasi, `C` Kamera, `P`/`Esc` Pause, `F` Fullscreen, `M` Mute |
| **Android (HP)** | *Swipe* Layar / `[DPAD]` Virtual | Ketuk tombol UI, *Touch Drag* untuk memutar podium 3D di Skin Locker |

---

## 📁 Struktur Proyek

```text
├── autoload/               # Singleton: SaveManager, GameManager, AudioManager, EconomyManager, SkinRegistry, InventoryManager, OfflineTradeManager
├── scenes/
│   ├── main_menu/          # MainMenu3D (Diorama 3D Live + Pre-Run Wager)
│   ├── gameplay/           # PlayArena3D, Snake3D, ArenaCamera3D, HUD
│   ├── casino/             # CasinoLounge3D (Viper Slot 3D & Coin Flip 3D)
│   ├── gacha/              # GachaMachine3D (Mesin Kapsul Gacha 3D)
│   └── inventory_trade/    # SkinLocker3D & OfflineTradeUI
├── scripts/utils/          # ProceduralMeshBuilder & Base32Codec
├── project.godot           # Konfigurasi Godot 4.8 (OpenGL ES 3.0 Compatibility untuk Mobile)
└── LICENSE                 # Lisensi Hak Cipta (All Rights Reserved)
```

---

## 📜 Lisensi & Hak Cipta

Proyek ini dilindungi oleh lisensi **[All Rights Reserved](./LICENSE)** (`Copyright © 2026 Lutfi`).  
**Dilarang keras** menyalin, memodifikasi, mendistribusikan ulang, atau mengklaim kode sumber maupun aset proyek ini sebagai karya sendiri tanpa izin tertulis dari pembuatnya.
