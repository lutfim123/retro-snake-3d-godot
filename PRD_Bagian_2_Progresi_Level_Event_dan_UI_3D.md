# PRD BAGIAN 2 (DARI 5): SISTEM 3 LEVEL 3D, EVENT TIKUS LANGKA, MAIN MENU DIORAMA 3D & AUDIO PROSEDURAL
**Proyek:** Retro Snake 3D: Wager & Scales  
**Engine:** Godot Engine 4.x (Murni 3D — `Node3D`, GDScript 2.0)  
**Prasyarat:** Melanjutkan implementasi di atas [PRD_Bagian_1_Core_3D_Snake_dan_Arena.md](file:///d:/Programmer/Game%20Development/game%203d%20ular/PRD_Bagian_1_Core_3D_Snake_dan_Arena.md)

---

## 1. Tujuan & Batasan Scope Bagian 2

Bagian 2 bertujuan melengkapi seluruh fitur gameplay klasik & progresi dari proyek referensi (*Tugas Storyboard*) ke dalam wujud **3D utuh**, lengkap dengan Main Menu berlatar Diorama 3D Live, sistem 3 Level dengan *Strict Level Locking*, rintangan 3D beranimasi, *Target EXP Progress Bar*, *Special Event Tikus Langka 3D*, dan *Procedural Audio Synthesizer*.

### Yang Dikerjakan di Bagian 2:
1. **`AudioManager.gd` (Autoload):** Generator efek suara & BGM chiptune/arcade prosedural murni berbasis GDScript PCM/Waveform (tanpa butuh file `.wav` eksternal).
2. **Desain 3 Level & Rintangan 3D (`CLASSIC`, `TUNNELS`, `LABYRINTH`)** beserta peningkatan kecepatan (*speed scaling*) dan deteksi tabrakan rintangan (`OBSTACLE`).
3. **Sistem Strict Level Locking, Target EXP Progress Bar & Jeda Selebrasi Naik Level** (termasuk reset panjang ular ke 3 segmen & diam menunggu input pemain).
4. **Special Event: Tikus Langka 3D (*Rare Golden Mouse*)** lengkap dengan model mesh 3D, lampu `OmniLight3D`, `Label3D` hitung mundur 8 detik, kedip 3 detik terakhir, asap *poof* `GPUParticles3D`, dan hadiah `+50 Poin` & `+2 EXP`.
5. **`MainMenu3D.tscn`:** Menu utama dengan latar belakang diorama 3D live (kamera mengorbit arena tempat ular demo 3D bergerak otomatis), selector level terkunci/terbuka, serta hub tombol menu untuk fitur Bagian 3–5.
6. **Upgrade HUD, Pause Menu, Virtual D-Pad/Swipe Opsional, & Layar Game Over Lengkap.**

---

## 2. Spesifikasi 3 Level Progresif & Rintangan 3D

Mengadaptasi tabel kesulitan referensi ke dimensi grid 3D (`30 kolom X` x `20 baris Z`):

| Level | Nama Level | Status Awal | Base -> Min Tick Delay | Desain Rintangan 3D (`BoxMesh` Tinggi `1.1m`) | Nilai Apel | Target Lulus (EXP) |
| :---: | :--- | :---: | :---: | :--- | :---: | :---: |
| **1** | **CLASSIC** | 🔓 Terbuka | `0.150s` -> `0.090s` | **Arena Terbuka:** Tanpa rintangan dalam. | `10 pts` | **8 EXP** |
| **2** | **TUNNELS** | 🔒 Terkunci | `0.115s` -> `0.070s` | **4 Dinding Pembagi Lorong 3D:** Baris `Z = 6` dan `Z = 13`, masing-masing membentang di `X = 5..11` dan `X = 18..24` (membagi arena menjadi 3 koridor dengan celah tengah & tepi). | `20 pts` | **10 EXP** |
| **3** | **LABYRINTH** | 🔒 Terkunci | `0.085s` -> `0.055s` | **4 Balok Siku (L-Shape) 3D + Monolit Pusat:** Siku-siku di 4 sudut dalam (`X=5..10, Z=4` & `X=5, Z=5..8`; simetris di kanan, kiri-bawah, kanan-bawah) ditambah pilar monolit bercahaya `2x2` di tengah `(X=14..15, Z=9..10)`. | `30 pts` | **Endless Master** (`∞`) |

### Detail Mekanik Level & Rintangan 3D:
* **Speed Scaling:** Setiap kali ular memakan apel, `current_tick_delay = max(min_tick_delay, current_tick_delay - 0.003)` sehingga permainan semakin menantang secara halus.
* **Animasi Kemunculan Rintangan 3D:** Saat memuat atau berpindah level, balok-balok rintangan 3D muncul secara dramatis dengan animasi `Tween` naik dari bawah papan (`Y = -0.8` menuju `Y = 0.55` selama `0.45` detik dengan `TRANS_BACK`).
* **Posisi Awal Aman:** Koordinat spawn awal ular `[(10, 2), (9, 2), (8, 2)]` dijamin bebas dari seluruh rintangan pada Level 1, 2, maupun 3.
* **Validasi Spawn Objek:** Apel maupun Tikus Langka dilarang muncul di atas koordinat `obstacles` maupun `snake.segments`.

---

## 3. Sistem Progresi: Strict Locking, EXP Bar & Transisi Level

1. **Strict Level Locking:**
   * Nilai `unlocked_level` dibaca dari `SaveManager.data.progression.unlocked_level` (default `1`).
   * Pemain wajib menamatkan Level 1 untuk membuka Level 2, dan menamatkan Level 2 untuk membuka Level 3.
   * Jika di Main Menu pemain memilih Level yang masih terkunci (`selected_level > unlocked_level`) dan menekan Start:
     * Tampilkan banner peringatan merah berkedip: `"🔒 LEVEL TERKUNCI! SELESAIKAN LEVEL %d DULU!"`.
     * Goyangkan kotak pemilih level secara horizontal (`Tween` shake) dan mainkan SFX `AudioManager.play_locked_buzz()`.
2. **Target EXP Progress Bar di HUD:**
   * Bar visual bergaya retro-arcade di bawah baris skor utama:
     * Level 1 & 2: Menampilkan `EXP: [■■■■□□□□] 4 / 8 (50%)` dengan pengisian warna hijau neon/emas menggunakan `ProgressBar` kustom.
     * Level 3: Menampilkan `EXP: [★ ENDLESS MASTER MODE ★]` (bar penuh berdenyut emas).
3. **Jeda Kemenangan Level & Reset Ular:**
   * Begitu `current_exp >= target_exp` pada Level 1 atau Level 2:
     * Hentikan laju ular seketika (`state = LEVEL_COMPLETE`), semburkan partikel perayaan 3D di tengah arena, mainkan `AudioManager.play_level_up_jingle()`.
     * Simpan `unlocked_level = max(unlocked_level, current_level + 1)` melalui `SaveManager.save_game()`.
     * Tampilkan Modal Overlay **LEVEL COMPLETE!** dengan 2 pilihan tombol:
       1. **`[ LANJUT KE LEVEL BERIKUTNYA (SPACE) ]`**: Memuat konfigurasi level berikutnya tanpa mereset skor kumulatif (`score` tetap berlanjut!), membangun rintangan 3D baru, **me-reset ukuran ular kembali ke 3 segmen di posisi awal aman**, dan mengaktifkan state **`WAITING_FOR_INPUT`** (ular diam sampai pemain menekan arah gerak).
       2. **`[ LIHAT MENU LEVEL (ESC) ]`**: Kembali ke `MainMenu3D.tscn` dengan kursor otomatis menyorot level yang baru saja terbuka.

---

## 4. Special Event: Tikus Langka 3D (*Rare Golden Mouse*)

Fitur ikonik dari storyboard ditingkatkan menjadi objek 3D dinamis yang mencuri perhatian di arena:

* **Jadwal Spawn:** Timer acak memicu kemunculan tikus setiap `12.0` hingga `20.0` detik (hanya jika sedang tidak ada tikus aktif dan ular dalam state `MOVING`). Dipilih petak kosong yang berjarak Manhattan minimal `4` petak dari kepala ular.
* **Visual 3D Tikus (`RareMouse3D`):**
  * Dibangun dari komposisi mesh 3D: badan elips emas metalik (`StandardMaterial3D` `metallic = 0.85`, `roughness = 0.2`, `emission_enabled = true`), kepala mengerucut, 2 telinga bundar 3D, ekor melengkung, serta `OmniLight3D` kuning hangat (`omni_range = 3.5`).
  * Animasi: Berputar lincah dan melompat-lompat kecil di atas petaknya, dengan `Label3D` (`billboard = ENABLED`) melayang di atasnya menampilkan sisa waktu (`"8.0s"`).
* **Durasi & Efek Kabur (8.0 Detik):**
  * Hitung mundur berjalan selama `8.0` detik (juga ditampilkan di HUD atas: `"🐭 TIKUS LANGKA: 5.2s!"`).
  * Saat sisa waktu `<= 3.0` detik, mesh tikus berkedip cepat (frekuensi `10 Hz`).
  * Jika waktu habis (`0.0s`): Tikus lenyap dengan kepulan asap putih-abu `GPUParticles3D` (*poof*) dan SFX lolos.
* **Hadiah Saat Tertangkap Ular:**
  * Skor bertambah **`+50 Poin`** (memunculkan teks 3D melayang `"+50 PTS!"`).
  * EXP Level bertambah **`+2 EXP`** sekaligus (dapat langsung memicu kelulusan level!).
  * Memicu `AudioManager.play_mouse_fanfare()`, *micro camera shake*, dan memancarkan sinyal `GameManager.rare_mouse_caught.emit(current_level)` *(yang akan langsung dihubungkan dengan hadiah Jackpot Koin di Bagian 3)*.

---

## 5. Main Menu Diorama 3D, HUD & Layar Game Over

### 5.1 `MainMenu3D.tscn` (Menu Utama Berlatar Dunia 3D Live)
* **Background 3D Live:** Merender arena 3D mini/penuh di latar belakang dengan `Camera3D` yang berputar mengorbit pusat arena secara perlahan (`10°/detik`), menampilkan seekor ular 3D ber-AI sederhana yang otomatis berbelok mengejar apel 3D tanpa menabrak dinding.
* **UI Layout di Atas Diorama (`CanvasLayer`):**
  * Header bergaya arcade: **`RETRO SNAKE 3D`** + subjudul *`3D ARCADE • WAGER • GACHA`*, serta badge `HIGH SCORE: 0000`.
  * **Kotak Pemilih Level:** Tombol `◀` dan `▶` (bisa juga lewat tombol `A/D`, `Left/Right`, atau angka `1/2/3`) menampilkan nama level, kecepatan, target apel, dan ikon 🔓 / 🔒.
  * Tombol Utama Berdenyut: **`[ MULAI BERMAIN (SPACE / ENTER) ]`**.
  * **Baris Navigasi Hub Fitur (Disiapkan Sejak Bagian 2):**
    * `[ 🎰 TARUHAN & KASINO ]` *(Aktif penuh di Bagian 3)*
    * `[ 🔮 MESIN GACHA 3D ]` *(Aktif penuh di Bagian 4)*
    * `[ 🐍 KOLEKSI SKIN 3D ]` *(Aktif penuh di Bagian 4)*
    * `[ 🔄 TUKAR SKIN OFFLINE ]` *(Aktif penuh di Bagian 5)*
    *(Pada akhir Bagian 2, klik tombol Bagian 3–5 memunculkan toast rapi `"Fitur akan diaktifkan pada modul berikutnya"` sehingga tidak ada broken link, lalu diganti navigasi scene asli di Bagian 3, 4, dan 5).*
  * Bar kontrol atas kanan: `[FS]` Fullscreen (`F`), `[SFX: ON/OFF]` (`M`), dan panel ringkas panduan tombol di bagian bawah.

### 5.2 Upgrade HUD Gameplay & Layar Game Over
* **HUD Gameplay (`HUD.tscn`):**
  * Baris 1: `SCORE: 0000` | `HIGH: 0000` | `LV1 [CLASSIC]` | Tombol interaktif `[CAM: C]`, `[PAUSE: P]`, `[FS: F]`, `[SFX: M]`.
  * Baris 2: `EXP Progress Bar` + Indikator kemunculan `🐭 TIKUS LANGKA` di sisi kanan.
  * **Dukungan Kontrol Sentuh / Virtual D-Pad Opsional:** Deteksi *swipe* layar sentuh dan tombol toggle kecil `[DPAD]` di pojok kanan bawah untuk memunculkan/menyembunyikan tombol arah virtual transparan `▲ ▼ ◀ ▶`.
* **Panel Overlay Game Over:**
  * Menampilkan header **`GAME OVER`** di atas arena 3D yang di-blur/diredupkan sedikit, menampilkan **Alasan Spesifik** (`"MENABRAK DINDING ARENA!"` / `"MENABRAK RINTANGAN LEVEL!"` / `"MENGGIGIT EKOR SENDIRI!"`), Level Tercapai, Skor Akhir, High Score, serta badge animasi **`★ REKOR SKOR TERTINGGI BARU! ★`** bila mencetak rekor baru.
  * Tombol **`[ MAIN LAGI (SPACE) ]`** dan **`[ MENU UTAMA (ESC) ]`**.

---

## 6. Spesifikasi Audio Prosedural (`AudioManager.gd`)

Buat synthesizer PCM ringan di `AudioManager.gd` yang membangun `AudioStreamWAV` (format 16-bit mono, sample rate `22050 Hz`) secara dinamis di memori saat `_ready()` sehingga instan saat diputar:
1. `play_click()`: Gelombang *square* `880 Hz` durasi `40ms` (navigasi UI).
2. `play_eat_apple()`: Dua nada *square* naik cepat (`523 Hz -> 784 Hz`, total `90ms`).
3. `play_mouse_fanfare()`: Arpeggio chiptune 4 nada gembira (`C5 - E5 - G5 - C6`, total `280ms`).
4. `play_locked_buzz()`: Gelombang *sawtooth/square* rendah kasar (`130 Hz -> 110 Hz`, `180ms`) saat mencoba masuk level terkunci.
5. `play_level_up_jingle()`: Melodi kemenangan 6 nada naik (`450ms`).
6. `play_crash_gameover()`: Sweep frekuensi turun (`320 Hz -> 65 Hz` dicampur sedikit *white noise*, `380ms`).
7. Toggle Mute (`M`): Mematikan/menyalakan bus `Master` dan menyimpan status `sfx_muted` ke `SaveManager`.

---

## 7. Kriteria Penerimaan (Acceptance Criteria) Bagian 2

- [ ] Game dibuka langsung menampilkan `MainMenu3D.tscn` dengan latar belakang diorama ular 3D ber-AI dan kamera mengorbit mulus.
- [ ] Level 2 dan Level 3 terkunci pada awal permainan; memilih level terkunci memunculkan peringatan visual + suara *buzz* penolakan.
- [ ] Makan 8 apel di Level 1 mengisi penuh EXP Bar, memunculkan modal selebrasi *Level Complete*, membuka kunci Level 2 secara permanen di `SaveManager`, serta mereset panjang ular menjadi 3 segmen (diam menunggu input) saat lanjut ke Level 2.
- [ ] Rintangan 3D pada Level 2 (*Tunnels*) dan Level 3 (*Labyrinth*) terbangun akurat dengan animasi naik 3D dan memicu Game Over beralasan `OBSTACLE` bila ditabrak.
- [ ] Event *Tikus Langka 3D* muncul berkala dengan countdown 8 detik, berkedip di 3 detik terakhir, hilang dengan asap 3D bila terlambat, dan memberi `+50 Poin` + `+2 EXP` bila berhasil dimakan.
- [ ] Seluruh efek suara prosedural berbunyi jernih tanpa satu pun error file eksternal hilang, dan tombol `M` berfungsi melakukan mute/unmute.
