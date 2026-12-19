# Retro Snake 3D: Wager & Scales
**Tugas Mata Kuliah Game Development — Godot Engine 4.x (100% Murni 3D)**

Evolusi penuh ke ruang **Diorama 3D** dari game klasik **Ular Nokia (*Retro Snake*)**, menggabungkan mekanik 3 level bertahap dengan siklus ekonomi tertutup (*Play-to-Gacha*), simulasi taruhan berisiko tinggi (*Pre-Run Wager* & *3D Arcade Casino Lounge*), *Mesin Kapsul Gacha 3D* (100% Murni RNG tanpa server), koleksi **16 Skin Ular 3D** ber-shader & partikel jejak, serta **Pertukaran / Barter Skin ke Teman 100% Offline Tanpa Internet & Tanpa Server** menggunakan tanda tangan kriptografi **`HMAC-SHA256`**.

---

## Fitur Utama

1. **Arena Diorama Snake 3D & 3 Level Terkunci (*Strict Level Locking*)**
   * **Level 1 (`CLASSIC`)**: Arena terbuka 3D (Target 8 EXP untuk membuka Level 2).
   * **Level 2 (`TUNNELS`)**: 4 dinding pembagi lorong sempit 3D beranimasi (Target 10 EXP untuk membuka Level 3).
   * **Level 3 (`LABYRINTH`)**: 4 siku labirin L-shape 3D + pilar monolit bercahaya pusat (*Endless Master Mode*).
   * **3 Mode Kamera Perspektif 3D (`Tombol C`)**: *Angled Diorama 3D*, *Tactical Overhead 3D*, dan *Dynamic Chase Action 3D*.
   * **Special Event: Tikus Langka Emas 3D**: Muncul berkala dengan hitung mundur 8 detik, berkedip cepat pada 3 detik terakhir, memberikan `+50 Skor`, `+2 EXP`, dan jackpot *Snake Coins*.

2. **Ekonomi Modal Gameplay & Fitur Taruhan ("Judi" Simulasi Arcade 3D)**
   * **100% Modal dari Bermain**: *Snake Coins (`🪙`)* dikumpulkan dari makan apel, *streak* kelipatan 5 apel, menangkap *Tikus Langka 3D*, menamatkan level, dan mencetak rekor baru.
   * **Pre-Run High-Stakes Wager**: Pasang kontrak taruhan nyawa (*Perunggu, Perak, atau Daredevil 3.5x All-In*) sebelum bermain Snake 3D.
   * **3D Arcade Casino Lounge**:
     * **Meja 1 — `3D Viper Slot Machine`**: 3 roda silinder 3D berputar fisik dengan 5 simbol relief 3D & tuas tarik 3D (Jackpot Mahkota 25x).
     * **Meja 2 — `3D Double-or-Nothing Coin Flip`**: Koin medali 2 sisi 3D melambung parabola dengan *greedy streak* hingga `32x` lipat + kejadian langka `3%` Koin Berdiri Tegak (`10x` instan).

3. **Mesin Kapsul Gacha 3D (100% Murni RNG) & Podium Koleksi 16 Skin 3D**
   * Undian lokal murni tanpa server & tanpa *pity*: **Common (`55%`)**, **Rare (`27%`)**, **Epic (`13%`)**, **Legendary (`4.5%`)**, dan **Mythic (`0.5%`)**.
   * **16 Model Ular 3D Unik**: Variasi bentuk segmen, 8 aksesoris kepala 3D (*Mahkota Raja, Tanduk Naga Giok, Cyber Visor, Sayap Seraph, Void Halo, Antena Nokia 3310*), 4 *Spatial Shader* (*Magma, Hologram Scanline, Astral Void, Prismatic Rainbow*), dan 8 jejak `GPUParticles3D`.
   * **3D Turntable Skin Locker**: Putar podium 360° dengan mouse drag, zoom dengan scroll wheel, pakai skin, atau lebur duplikat (`stok >= 2`).

4. **Tukar / Barter Skin ke Teman 100% Offline Tanpa Internet & Tanpa Server**
   * Menggunakan paket biner `18-Byte` (`29 karakter` Base32 tanpa karakter ambigu `I, O, 1, 0`) yang ditandatangani dengan **`HMAC-SHA256`** terikat `Player ID` tujuan dan `TradeNonce` 32-bit unik (anti-manipulasi & anti-klaim ulang).
   * Mendukung **Kirim Langsung 1 Arah (`GFT-...`)** maupun **Barter 1-Lawan-1 Aman via Escrow (`OFR-...` -> `ACK-...` / `REJ-...`)**, lengkap dengan **Kartu Tiket Matriks QR 16x16** dan ekspor/impor file **`.snktrade`**.

---

## Panduan Demo Barter Offline Saat Presentasi Kuliah (Mode Airplane / Tanpa Wi-Fi)

Anda dapat mendemokan pertukaran skin tanpa internet di depan dosen dengan **dua cara**:

* **Cara A — 1 Jendela (Tombol Switcher Profil Demo):**
  1. Matikan Wi-Fi laptop (*Airplane Mode*).
  2. Buka menu **`🔄 TUKAR SKIN OFFLINE 3D`**. Klik **`[ 👥 DEMO KULIAH: GANTI KE PROFIL B ]`**, lalu klik **`[ 📋 SALIN ID SAYA ]`** untuk menyalin `Player ID` Profil B.
  3. Klik kembali **`GANTI KE PROFIL A`**, pilih skin yang ingin dikirim/dibarter, tempelkan `Player ID` Profil B, dan buat kode paket (`GFT-...` atau `OFR-...`). Salin kode atau simpan file `.snktrade`.
  4. Beralih ke **Profil B**, buka tab **3. Klaim Kode / File `.snktrade`**, tempelkan kode tersebut, dan saksikan verifikasi `HMAC-SHA256` serta animasi **Portal Teleportasi 3D** memindahkan skin ke Profil B!
* **Cara B — 2 Jendela `.exe` Berdampingan di 1 Layar:**
  Jalankan jendela pertama secara normal (Profil A), dan jalankan jendela kedua dengan argumen baris perintah:
  ```powershell
  .\RetroSnake3D.exe --profile=B
  ```

---

## Cara Export Menjadi `.exe` Windows di Godot 4

1. Buka proyek di **Godot Engine 4.x**.
2. Buka menu **Project -> Export...** -> klik **Add... -> Windows Desktop**.
3. Pastikan *Export Template* versi Godot Anda sudah terpasang (*Editor -> Manage Export Templates*).
4. Klik **Export Project...**, matikan centang *Export With Debug* jika ingin rilis bersih, lalu simpan sebagai `RetroSnake3D.exe`.
