# PRD BAGIAN 5 (DARI 5): SISTEM TUKAR SKIN OFFLINE TANPA SERVER (KRIPTOGRAFI), ANTI-CHEAT SAVE & FINAL POLISH
**Proyek:** Retro Snake 3D: Wager & Scales  
**Engine:** Godot Engine 4.x (Murni 3D — `Node3D`, GDScript 2.0)  
**Prasyarat:** Menyelesaikan tahap akhir di atas [PRD_Bagian_4_Mesin_Gacha_3D_dan_Sistem_Skin.md](file:///d:/Programmer/Game%20Development/game%203d%20ular/PRD_Bagian_4_Mesin_Gacha_3D_dan_Sistem_Skin.md)

---

## 1. Tujuan & Batasan Scope Bagian 5

Bagian 5 merupakan penutup proyek yang mengimplementasikan fitur paling inovatif secara arsitektur sistem: **Pertukaran / Barter Skin 3D ke Teman 100% Tanpa Koneksi Internet dan Tanpa Server Aktif**, pengamanan file save terenkripsi anti-manipulasi, fitur *Dual-Window Offline Demo* untuk kemudahan presentasi tugas kuliah di depan dosen, serta pengaturan grafis 3D & kesiapan *export* `.exe`.

### Yang Dikerjakan di Bagian 5:
1. **`Base32Codec.gd` & `OfflineTradeManager.gd` (Autoload):** Mesin kriptografi pertukaran item berbasis payload biner ringkas (`18–20 byte`) yang ditandatangani dengan **`HMAC-SHA256`** bawaan Godot 4 (`Crypto.hmac_digest`), dikodekan menjadi kode pendek ramah ketik (`XXXX-XXXX-...`) serta mendukung ekspor/impor file `.snktrade` dan tampilan matriks visual bergaya QR.
2. **Dua Mode Tukar Offline Anti-Duplikasi:**
   * **Mode 1 — Kirim Skin Langsung (*Direct Gift / Transfer*):** Mengirim 1 unit skin ke `Player ID` teman spesifik.
   * **Mode 2 — Barter 1-Lawan-1 Aman (*Mutual Escrow Swap*):** Protokol jabat-tangan 3 langkah (*Offer -> Accept/Reject -> Claim*) menggunakan kunci *Escrow* lokal sehingga kedua pemain pasti mendapatkan skin yang disepakati tanpa celah penggandaan item.
3. **`OfflineTrade3D.tscn` (Ruang Portal Pertukaran 3D):** Panggung altar/portal teleportasi 3D dengan 2 podium kristal (menampilkan model 3D skin yang dikirim & hologram 3D skin yang diminta/diterima) disertai efek *energy beam* & partikel 3D saat transaksi berhasil.
4. **Upgrade Keamanan `SaveManager.gd` & Dukungan Multi-Profil Demo (`--profile=B` / Switcher):** Enkripsi penuh `FileAccess.open_encrypted_with_pass()` + *SHA-256 Integrity Hash*, ditambah kemampuan membuka 2 jendela `.exe` dengan profil berbeda di 1 laptop untuk mendemokan barter offline secara *live* saat presentasi mata kuliah!
5. **Menu Pengaturan Kualitas Grafis 3D (`Low / Medium / High`) & Final Audit.**

---

## 2. Arsitektur Kriptografi Tukar Skin 100% Offline Tanpa Server

### 2.1 Mengapa Tidak Membutuhkan Internet maupun Server?
Pada game online biasa, server bertugas mencegah pemain menyalin kode hadiah yang sama ke 10 teman atau mengklaim kode berkali-kali. Dalam **Retro Snake 3D**, peran server digantikan oleh **Kriptografi Simetris Terikat Identitas & Nonce (*Identity-Bound HMAC-SHA256 Token*)** yang berjalan 100% di klien lokal:

1. **Identitas Unik Instansi (`Player ID`):**
   * Dibuat otomatis saat pertama kali game dijalankan menggunakan entropi waktu mikrodetik + `Crypto.generate_random_bytes(4)`, menghasilkan format pendek **`SNK-XXXX-XXXX`** (contoh: `SNK-7K9P-3M2W`).
2. **Format Alfabet Ramah Ketik (`Base32Codec.gd`):**
   * Menggunakan tepat 32 karakter jelas: `ABCDEFGHJKLMNPQRSTUVWXYZ23456789` *(menghilangkan huruf `I`, `O`, angka `1`, `0` agar teman tidak pernah salah baca saat mengetik kode dari layar laptop/HP sebelahnya!)*.
3. **Struktur Paket Biner Ringkas (`18 Byte` = Hanya `29 Karakter` Base32!):**
   Agar kode sangat pendek untuk diketik manual tanpa internet, data transaksi dikemas dalam `PackedByteArray` berukuran `18 byte` (di-XOR dengan *stream mask* berbasis nonce lalu diberi tag HMAC):
   * `Byte 0`: `PacketType` (`0x01` = Direct Gift, `0x02` = Barter Offer, `0x03` = Barter Accept Receipt, `0x04` = Barter Cancel/Reject).
   * `Byte 1`: `SkinOfferedIndex` (`0..15` mengacu indeks di `SkinRegistry`).
   * `Byte 2`: `SkinRequestedIndex` (`0..15`, bernilai `0xFF` untuk Direct Gift).
   * `Byte 3..5` (3 byte): `SenderIDHash` (24-bit SHA-256 prefix dari `Player ID` pengirim).
   * `Byte 6..8` (3 byte): `ReceiverIDHash` (24-bit SHA-256 prefix dari `Player ID` penerima tujuan).
   * `Byte 9..12` (4 byte): `TradeNonce32` (32-bit ID unik sesi transaksi acak).
   * `Byte 13..17` (5 byte / 40-bit): `HMAC_SHA256_Signature` atas `Byte 0..12` menggunakan kunci rahasia internal aplikasi.
   * Ditampilkan ke pengguna dengan awalan tipe & pemisah strip tiap 5 karakter, contoh:
     **`GFT-K8M3P-9W2XA-7R4NQ-5TZ8J-L6V2C4`** *(mudah dibaca, bisa di-Copy/Paste, atau disimpan menjadi file kecil `.snktrade`)*.

---

## 3. Alur Lengkap 2 Mode Pertukaran & Mekanisme Anti-Duplikasi

### 3.1 Aturan Kelayakan Skin untuk Ditukar
* Pemain dapat menukarkan skin apa pun yang memiliki `stok >= 1`.
* **Proteksi Anti-Kosong:** Pemain tidak boleh menukarkan kopi terakhir (`stok == 1`) dari skin starter `nokia_classic_voxel` (atau jika total seluruh unit skin di akun pemain tinggal `1`), sehingga pemain selalu memiliki minimal 1 ular untuk dimainkan. Jika skin yang ditukar kebetulan sedang dipakai (`equipped`) dan stoknya menjadi `0`, otomatis pindahkan `equipped_skin_id` ke `nokia_classic_voxel`.

### 3.2 Mode 1: Kirim Skin Langsung (*Direct Gift / 1-Way Transfer*)
1. **Teman B (Penerima)** menyebutkan `Player ID`-nya (misal `SNK-7K9P-3M2W`) kepada Teman A.
2. **Teman A (Pengirim)** memilih skin, memasukkan `Player ID` Teman B, dan menekan **`[ 🔒 KUNCI & BUAT KODE KIRIM ]`**.
   * **Atomic Deduct:** Stok skin Teman A **langsung berkurang `-1`** dan `SaveManager.save_game()` langsung dipanggil saat itu juga! Kode paket `GFT-...` ditampilkan di layar (dan dicatat di `trade_history` Teman A sehingga jika lupa menyalin, kodenya masih bisa dilihat kembali di tab Riwayat!).
3. **Teman B (Penerima)** membuka tab **Klaim Kode**, memasukkan kode `GFT-...` (atau mengimpor file `.snktrade`):
   * Validasi 1: Cek tanda tangan `HMAC-SHA256` -> Tolak jika salah ketik/palsu.
   * Validasi 2: Cek `ReceiverIDHash == hash24(MyPlayerID)` -> Tolak jika kode ditujukan untuk pemain lain (mencegah 1 kode dibagikan ke satu kelas!).
   * Validasi 3: Cek `SenderIDHash != hash24(MyPlayerID)` -> Tolak klaim ke diri sendiri.
   * Validasi 4: Cek `TradeNonce32` belum ada di `redeemed_nonces` -> Tolak jika kode pernah dipakai sebelumnya (*Anti-Replay Attack*).
   * **Sukses:** Catat `TradeNonce32` ke `redeemed_nonces`, tambahkan `+1` unit skin ke koleksi Teman B, simpan game, dan mainkan **Animasi Portal Teleportasi 3D**!

### 3.3 Mode 2: Barter 1-Lawan-1 (*Mutual Escrow Swap* — 3 Langkah)
1. **Langkah 1 — Teman A Buat Tawaran (`OFR-...`):**
   * Teman A memilih `Skin Milikku` (misal *Golden Pharaoh*), memilih `Skin Diminta` dari katalog 16 skin (misal *Jade Dragon*), dan memasukkan `Player ID` Teman B.
   * `Skin Milikku` dipindahkan dari stok aktif ke `active_escrow` (dikunci dengan `TradeNonce32`). Keluar kode tawaran **`OFR-...`**.
2. **Langkah 2 — Teman B Tinjau & Putuskan (`ACK-...` atau `REJ-...`):**
   * Teman B memasukkan kode `OFR-...`. Panggung Portal 3D Teman B langsung menampilkan hologram 3D kedua skin berhadapan: *"Teman menawarkan [Golden Pharaoh] untuk ditukar dengan [Jade Dragon] milikmu."*
   * **Jika Teman B Setuju** (dan punya stok *Jade Dragon* `>= 1`):
     * Stok *Jade Dragon* Teman B berkurang `-1`, stok *Golden Pharaoh* Teman B bertambah `+1` (Teman B langsung menerima skin barunya!), `TradeNonce32` masuk `redeemed_nonces`, dan layar Teman B mengeluarkan **Kode Bukti Balasan (`ACK-...`)**.
   * **Jika Teman B Menolak:**
     * Tanpa mengubah koleksi Teman B,`TradeNonce32` dicatat sebagai *rejected* di Teman B agar `OFR-...` tidak bisa disetujui diam-diam belakangan, lalu layar Teman B mengeluarkan **Kode Pembatalan (`REJ-...`)**.
3. **Langkah 3 — Teman A Selesaikan Escrow:**
   * Teman A memasukkan kode `ACK-...` -> Escrow terbuka dan Teman A langsung menerima *Jade Dragon* (`+1`) dengan animasi Portal 3D!
   * *(Atau jika menerima `REJ-...`, escrow dibatalkan dan *Golden Pharaoh* kembali utuh `+1` ke koleksi Teman A!).*

---

## 4. Visual Ruang Portal Pertukaran 3D (`OfflineTrade3D.tscn`) & UX Tambahan

1. **Panggung Altar Teleportasi 3D:**
   * Dua pedestal cincin teknologi/rune 3D (`TorusMesh` bercahaya berputar berlawanan arah) di sisi Kiri dan Kanan panggung, dihubungkan oleh pipa/jembatan energi 3D di tengah.
   * **Pedestal Kiri:** Menampilkan model Ular 3D nyata dari skin yang dipilih pemain untuk dikirim/ditawarkan.
   * **Pedestal Kanan:** Menampilkan model Ular 3D ber-shader **Hologram Biru Sian** dari skin yang diminta (saat membuat barter) atau skin yang baru masuk!
   * **Animasi Transaksi Sukses 3D:** Saat pengiriman atau klaim berhasil, cahaya partikel `GPUParticles3D` menembak melintasi jembatan energi 3D disertai kilatan cahaya portal & fanfare audio!
2. **Tiga Metode Input/Output Offline Sekaligus:**
   * **Ketik Manual / Copy-Paste Clipboard:** Kotak input otomatis memformat huruf kapital & tanda strip `-` saat diketik.
   * **Ekspor & Impor File `.snktrade`:** Tombol `[ 💾 SIMPAN FILE .SNKTRADE ]` dan `[ 📂 BUKA FILE .SNKTRADE ]` menggunakan `FileDialog` native untuk pertukaran instan lewat Flashdisk, Bluetooth, atau Nearby Share tanpa mengetik.
   * **Visual Matrix Badge (QR-Style Identifier):** Merender pola matriks piksel hitam-putih `16x16` (`ImageTexture`) unik dari `18 byte` paket pada kartu tiket digital agar tampilan kartu barter terlihat profesional dan futuristik.

---

## 5. Keamanan Save Terenkripsi, Mode Demo Presentasi Kuliah & Polish Akhir

### 5.1 Enkripsi Save Anti-Cheat (`SaveManager.gd`)
* Gunakan `FileAccess.open_encrypted_with_pass(save_path, FileAccess.WRITE, SECRET_SAVE_KEY)` sehingga file `user://snake3d_save.dat` berwujud biner terenkripsi penuh (tidak bisa dibuka atau diubah saldo koin/skin-nya lewat teks editor).
* Tambahkan field `"integrity_hash"` di dalam payload yang menghitung `SHA-256` atas seluruh isi JSON + *salt*; jika terdeteksi korupsi, pulihkan secara aman dari file cadangan otomatis `snake3d_save.bak`.

### 5.2 Fitur Khusus Presentasi Tugas Kuliah: *Dual-Profile Demo Mode*
Saat mendemokan fitur **Tukar Skin Tanpa Internet** di depan dosen penguji pada 1 komputer/laptop:
* Dukung argumen baris perintah `--profile=2` (atau tombol **`[ 👥 GANTI PROFIL LOKAL: PROFIL A / PROFIL B ]`** di pojok menu Pengaturan!).
* Setiap profil memiliki file save terenkripsi terpisah (`snake3d_save_A.dat` dan `snake3d_save_B.dat`) dengan `Player ID` yang berbeda!
* Mahasiswa dapat menjalankan **2 jendela aplikasi game berdampingan di layar proyektor kelas** (dalam keadaan Wi-Fi laptop **MATI / Airplane Mode**!), melakukan Gacha di Jendela A, lalu mendemokan pengiriman/barter Skin *Legendary* 3D secara langsung ke Jendela B!

### 5.3 Pengaturan Kualitas Grafis 3D & Polish Akhir
Tambahkan modal **`[ ⚙️ PENGATURAN ]`** di `MainMenu3D.tscn`:
* **Kualitas Grafis 3D:**
  * `LOW` (Tanpa bayangan `DirectionalLight3D`, Glow mati, MSAA Off — lancar di laptop IGP lama).
  * `MEDIUM` (Bayangan aktif resolusi standar, Glow aktif, MSAA 2x).
  * `HIGH` (Bayangan tajam, Glow + Ambient Occlusion/Rim penuh, MSAA 4x, partikel maksimum).
* **Audio & Layar:** Slider/Toggle Volume SFX, Toggle Fullscreen, dan Info Profil (`Player ID` + tombol salin ID).

---

## 6. Kriteria Penerimaan Akhir (Final Project Acceptance Criteria)

- [ ] Seluruh 5 modul terhubung mulus dari `MainMenu3D.tscn`: **Bermain Snake 3D (3 Level + Tikus Langka)** <-> **Pre-Run Wager & Ruang Kasino 3D** <-> **Mesin Kapsul Gacha 3D** <-> **Podium Koleksi 16 Skin 3D** <-> **Portal Tukar Skin Offline 3D**.
- [ ] Kode pertukaran `GFT-...`, `OFR-...`, `ACK-...`, dan `REJ-...` terverifikasi secara kriptografis (`HMAC-SHA256`): mengubah 1 karakter saja langsung ditolak, kode untuk `Player ID` B tidak bisa diklaim oleh `Player ID` C, dan kode yang sudah diklaim tidak pernah bisa diklaim ulang (*zero duplication exploit*).
- [ ] Mode Demo 2 Profil (`Profil A` & `Profil B`) berfungsi 100% dalam kondisi **Airplane Mode / Tanpa Internet**, membuktikan pertukaran skin berjalan murni tanpa server aktif.
- [ ] File save terenkripsi penuh menggunakan `open_encrypted_with_pass` dan seluruh status (level terbuka, high score, koin, stok 16 skin, skin aktif, riwayat barter) tersimpan awet saat game ditutup dan dibuka kembali.
- [ ] Seluruh scene permainan dan menu utama menampilkan objek, pencahayaan, kamera, dan animasi **Murni 3D (`Node3D`)** sesuai spesifikasi wajib proyek, berjalan stabil pada 60 FPS, dan siap di-*export* menjadi executable Windows (`.exe`) di Godot Engine 4.
