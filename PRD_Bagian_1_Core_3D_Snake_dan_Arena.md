# PRD BAGIAN 1 (DARI 5): FONDASI GODOT 4, ARENA GRID 3D & MEKANIK INTI ULAR 3D
**Proyek:** Retro Snake 3D: Wager & Scales  
**Engine:** Godot Engine 4.x (Murni 3D — `Node3D`, GDScript 2.0)  
**Prasyarat:** Mengacu pada kontrak struktur direktori & skema data di [PRD_00_Master_Overview.md](file:///d:/Programmer/Game%20Development/game%203d%20ular/PRD_00_Master_Overview.md)

---

## 1. Tujuan & Batasan Scope Bagian 1

Bagian 1 bertujuan membangun **fondasi teknis proyek Godot 4** dan **core gameplay loop Snake 3D murni** yang langsung dapat dimainkan tanpa error.

### Yang Dikerjakan di Bagian 1:
1. Konfigurasi `project.godot` (resolusi, renderer 3D, MSAA, Input Map lengkap, registrasi Autoload dasar).
2. Kerangka dasar `SaveManager.gd` & `GameManager.gd` (sesuai kontrak skema JSON Master PRD).
3. Pembuatan **Arena Papan Diorama 3D** (`PlayArena3D.tscn`) menggunakan geometri 3D nyata (`MultiMeshInstance3D`, dinding 3D, pencahayaan & bayangan `DirectionalLight3D`, `WorldEnvironment` Glow).
4. Sistem **Kamera 3D Perspektif** dengan fitur ganti sudut pandang 3D (*Classic Angled 3D*, *High Top-Down 3D*, *Close Action Follow 3D*) dan efek *3D Camera Shake*.
5. Mekanik **Ular 3D (`Snake3D.tscn`)**: Struktur data `Array[Vector2i]`, *tick rate* diskrit, interpolasi visual `Vector3.lerp` 60 FPS, antrean input (*Direction Queue*), state awal *Waiting for Input*, pertumbuhan segmen 3D, serta deteksi tabrakan dinding & tubuh sendiri.
6. Mekanik **Makanan Apel 3D** beranimasi mengambang & partikel ledakan 3D (`GPUParticles3D`) saat dimakan.

### Batasan Scope (JANGAN Dikerjakan Dulu di Bagian 1):
* Sistem 3 level rintangan, *level locking*, *Tikus Langka*, Main Menu lengkap, dan Audio Generator akan dikerjakan di **Bagian 2**.
* Sistem Ekonomi Koin & Taruhan/Kasino dikerjakan di **Bagian 3**.
* Sistem Mesin Gacha 3D & Katalog Skin dikerjakan di **Bagian 4**.
* Sistem Tukar Skin Offline Kriptografi dikerjakan di **Bagian 5**.
* **ATURAN MUTLAK:** Dilarang keras membuat gameplay menggunakan `Node2D`, `Sprite2D`, atau `TileMapLayer` 2D. Seluruh objek permainan (papan, dinding, ular, makanan, partikel) **WAJIB berada di ruang 3D (`Node3D`)**.

---

## 2. Konfigurasi Proyek Godot 4 (`project.godot`)

### 2.1 Pengaturan Display & Rendering 3D
* **Viewport Width / Height:** `1280 x 720` (Rasio 16:9, mendukung mode *Windowed* & *Fullscreen*).
* **Stretch Mode:** `canvas_items`, **Stretch Aspect:** `expand` (memastikan HUD tetap tajam saat di-maximize/fullscreen sementara viewport 3D merender resolusi native).
* **3D Anti-Aliasing:** `rendering/anti_aliasing/quality/msaa_3d = 2` (4x MSAA).
* **Main Scene Sementara (Bagian 1):** `res://scenes/gameplay/PlayArena3D.tscn` *(nanti di Bagian 2 diubah ke `MainMenu3D.tscn`)*.

### 2.2 Pemetaan Kontrol (`InputMap`)
Daftarkan seluruh *Input Action* berikut sejak Bagian 1 agar konsisten hingga Bagian 5:

| Input Action | Tombol Keyboard Utama | Tombol Alternatif | Fungsi |
| :--- | :--- | :--- | :--- |
| `move_up` | `W` | `Up Arrow` | Belok ke Utara (`-Z`) |
| `move_down` | `S` | `Down Arrow` | Belok ke Selatan (`+Z`) |
| `move_left` | `A` | `Left Arrow` | Belok ke Barat (`-X`) |
| `move_right` | `D` | `Right Arrow` | Belok ke Timur (`+X`) |
| `switch_camera` | `C` | — | Mengganti sudut pandang `Camera3D` (3 preset 3D) |
| `toggle_pause` | `P` | `Escape` | Jeda / Lanjutkan permainan |
| `toggle_fullscreen` | `F` | `F11` | Beralih mode Fullscreen / Windowed |
| `toggle_mute` | `M` | — | Mute / Unmute suara |
| `confirm_action` | `Space` | `Enter` | Mulai ulang / Konfirmasi dialog |

---

## 3. Sistem Koordinat Matematika Grid 3D

Berbeda dengan canvas 2D yang menggunakan sumbu `(X, Y)` piksel, ruang 3D Godot menggunakan bidang horizontal **`(X, Z)`** sebagai lantai permainan dan sumbu **`Y`** sebagai ketinggian vertikal.

### 3.1 Dimensi Arena Grid 3D
* **`GRID_COLS` (Sumbu X):** `30` petak playable (indeks `0` s/d `29`).
* **`GRID_ROWS` (Sumbu Z):** `20` petak playable (indeks `0` s/d `19`).
* **`CELL_SIZE`:** `1.0` meter (1 unit Godot 3D per petak).
* **Rumus Konversi `grid_to_world(cell: Vector2i, y_pos: float = 0.5) -> Vector3`:**
  Agar pusat arena tepat berada di titik `(0, 0, 0)` dunia 3D:
  * `world_x = (cell.x - (GRID_COLS / 2.0) + 0.5) * CELL_SIZE`
  * `world_z = (cell.y - (GRID_ROWS / 2.0) + 0.5) * CELL_SIZE`
  * Mengembalikan `Vector3(world_x, y_pos, world_z)`.

### 3.2 Vektor Arah Diskrit (`Vector2i`)
* `DIR_UP = Vector2i(0, -1)` (Menghadap `-Z`, rotasi Yaw `0` rad)
* `DIR_DOWN = Vector2i(0, 1)` (Menghadap `+Z`, rotasi Yaw `PI` rad)
* `DIR_LEFT = Vector2i(-1, 0)` (Menghadap `-X`, rotasi Yaw `PI / 2` rad)
* `DIR_RIGHT = Vector2i(1, 0)` (Menghadap `+X`, rotasi Yaw `-PI / 2` rad)

---

## 4. Desain Visual Diorama Arena 3D & Kamera

Meskipun mengadopsi jiwa retro Nokia dari *Tugas Storyboard*, tampilan 3D harus memanfaatkan kedalaman ruang, pencahayaan, dan material PBR Godot 4:

### 4.1 Struktur Visual Arena (`PlayArena3D.tscn`)
1. **Baseboard / Meja Konsol 3D:** Sebuah pelat dasar `MeshInstance3D` (`BoxMesh` ukuran `33.0 x 0.6 x 23.0` di `Y = -0.35`) berwarna hijau gelap khas casing/bingkai LCD Nokia (`#1a2414`, `roughness = 0.7`).
2. **Ubin Lantai Papan Catur 3D (`MultiMeshInstance3D`):**
   * Sebanyak `30 x 20 = 600` ubin kubus pipih (`BoxMesh` ukuran `0.94 x 0.15 x 0.94` sehingga menyisakan parit/celah grid 3D sedalam `0.06m` antar petak!).
   * Warna selang-seling hijau retro LCD Nokia (`#879571` untuk `(x + z) % 2 == 0` dan `#7b8965` untuk `(x + z) % 2 == 1`) menggunakan *per-instance color* pada `MultiMesh` (hanya 1 *draw call*, performa 60+ FPS sangat ringan).
3. **Dinding Pembatas Luar 3D (`OuterWalls3D`):**
   * Empat balok dinding 3D (`BoxMesh`, tinggi `1.1m`, tebal `1.0m`) mengelilingi petak `-1` dan `GRID_COLS / GRID_ROWS`.
   * Material: Hijau gelap `#1e2b17` dengan strip *rim/top trim* tipis berwarna terang `#9eb382` sedikit *emissive* agar batas arena sangat jelas terlihat di ruang 3D.
4. **Pencahayaan & Lingkungan (`WorldEnvironment` + `DirectionalLight3D`):**
   * `WorldEnvironment`: Background warna gelap `#0e140b`, Ambient Light lembut, **Glow/Bloom aktif** (`glow_enabled = true`, `glow_intensity = 0.6`), dan *Tonemap Filmic/ACES*.
   * `DirectionalLight3D`: Sudut rotasi `(-52°, -35°, 0°)`, `shadow_enabled = true`, menghasilkan bayangan 3D miring yang tegas untuk setiap segmen ular dan makanan.

### 4.2 Tiga Preset Kamera 3D (`ArenaCamera3D.gd`)
Untuk menegaskan kualitas ruang 3D, pemain dapat menekan tombol **`C`** kapan saja untuk berpindah mulus (`Tween`) di antara 3 mode kamera 3D:
1. **Mode 1 — Classic Angled Diorama (Default):** Posisi `(0, 21.5, 13.5)` menatap `(0, 0, 0.5)`, `FOV = 45°`. Seluruh papan terlihat utuh dengan perspektif tiga dimensi yang kaya.
2. **Mode 2 — Tactical Overhead 3D:** Posisi `(0, 26.0, 4.0)` menatap `(0, 0, 0)`, `FOV = 42°`. Tampilan hampir tegak lurus untuk manuver presisi tinggi di kecepatan tinggi.
3. **Mode 3 — Dynamic Chase Action 3D:** Kamera melayang mengikuti posisi kepala ular dengan *smooth damping* (`lerp` posisi ke `head_world_pos + Vector3(0, 11.0, 8.5)`), memberikan sensasi aksi 3D jarak dekat yang dramatis!
* **Efek 3D Camera Shake:** Fungsi `trigger_shake(intensity: float, duration: float)` yang mengacak `h_offset` dan `v_offset` pada `Camera3D` saat ular menabrak dinding/ekor (atau saat makan Tikus Langka di Bagian 2).

---

## 5. Spesifikasi Mekanik Ular 3D (`Snake3D.gd`)

### 5.1 Struktur Data & State Machine Ular
* **States:** `WAITING_FOR_INPUT`, `MOVING`, `DEAD`, `PAUSED`.
* **Inisialisasi Awal (`reset_snake()`):**
  * Panjang awal: **3 segmen** di posisi aman `[(10, 5), (9, 5), (8, 5)]`.
  * Arah awal: `DIR_RIGHT`, `dir_queue.clear()`.
  * State awal: `WAITING_FOR_INPUT` (mengadopsi fitur referensi *Tugas Storyboard*: ular **diam di tempat** pada awal permainan dengan efek napas *scale pulse* halus, dan baru mulai melaju pada *tick* pertama ketika pemain menekan `W/A/S/D` atau `Arrow Keys`).

### 5.2 Logika Input Queue Anti-Bug Bunuh Diri
* Saat pemain menekan tombol arah, input tidak langsung memutar `current_dir`, melainkan masuk ke `dir_queue` (kapasitas maksimal `2` perintah).
* Validasi arah baru dibandingkan terhadap arah terakhir di `dir_queue` (atau `current_dir` jika antrean kosong):
  * Tolak input jika sejajar (`new_dir == ref_dir`) atau berlawanan 180 derajat (`new_dir + ref_dir == Vector2i.ZERO`).
  * Khusus saat state `WAITING_FOR_INPUT`: menekan `DIR_LEFT` (mundur ke badan sendiri di `(9, 5)`) diabaikan, sedangkan menekan `RIGHT`, `UP`, atau `DOWN` langsung mengubah state menjadi `MOVING`!

### 5.3 Pergerakan Berbasis Tick + Interpolasi Visual 3D Mulus
* **Tick Logic (`tick_delay = 0.15` detik di Bagian 1):**
  Setiap `tick_accumulator >= tick_delay`:
  1. Simpan salinan `prev_segments = segments.duplicate()`.
  2. Ambil arah berikutnya dari `dir_queue.pop_front()` jika ada.
  3. Hitung `next_head: Vector2i = segments[0] + current_dir`.
  4. **Cek Tabrakan Dinding:** Jika `next_head.x < 0` atau `next_head.x >= GRID_COLS` atau `next_head.y < 0` atau `next_head.y >= GRID_ROWS` -> Panggil `_on_crash("WALL")`.
  5. **Cek Tabrakan Diri Sendiri:** Jika `next_head` berada di dalam `segments` (kecuali ekor paling ujung `segments.back()` **jika** pada tick ini ular tidak sedang memakan apel, karena ekor tersebut akan bergeser maju!) -> Panggil `_on_crash("SELF")`.
  6. Masukkan `segments.push_front(next_head)`.
  7. **Cek Makan Apel:** Jika `next_head == food_grid_pos`:
     * Jangan hapus ekor (`segments.pop_back()` dilewati -> ular bertambah panjang 1 segmen 3D!).
     * Tambah skor (`+10`), munculkan partikel makan 3D, dan spawn apel baru di petak kosong.
  8. Jika tidak makan apel: `segments.pop_back()`.
* **Visual Interpolation 3D (`_process(delta)`):**
  * Hitung faktor `alpha = clampf(tick_accumulator / tick_delay, 0.0, 1.0)`.
  * Setiap node mesh segmen ke-`i` diinterpolasi posisinya: `mesh_pos = grid_to_world(prev_segments[i]).lerp(grid_to_world(segments[i]), alpha)`.
  * Kepala ular (`i == 0`) berotasi mulus menggunakan `slerp` menghadap `current_dir`.

### 5.4 Konstruksi Mesh Default Ular 3D & Apel 3D
* **Kepala Ular 3D:** `BoxMesh` / `PrismMesh` terkomposisi ukuran `0.86 x 0.72 x 0.92` berwarna hijau tua kontras (`#1a2414`), dilengkapi 2 mata bola 3D putih-hitam (`SphereMesh`) di sisi atas-depan dan lidah merah kecil 3D yang bergerak keluar-masuk secara periodik. *(Arsitektur visual ular wajib dipisahkan ke method `apply_skin_visuals(skin_id)` agar di Bagian 4 siap diganti-ganti dengan 15+ skin gacha 3D!).*
* **Badan & Ekor Ular 3D:** `BoxMesh` bevel ukuran `0.80` yang mengecil bertahap pada 2 segmen ekor paling belakang hingga ukuran `0.52` agar siluet ular 3D tampak organik dan dinamis.
* **Makanan Apel 3D (`FoodApple3D`):**
  * `SphereMesh` merah retro / hijau terang *emissive* (`radius = 0.38`) + tangkai `CylinderMesh` cokelat + daun `BoxMesh` miring.
  * Animasi idle: berputar `90°/detik` pada sumbu Y dan melayang vertikal `Y = 0.5 + sin(time * 4.0) * 0.12`.
  * Logika spawn: Memilih secara acak dari daftar petak kosong yang tidak ditempati `segments` ular (dan nantinya tidak ditempati rintangan level).
  * Efek Makan & Tabrakan: `GPUParticles3D` sekali tembak (`one_shot = true`, `explosiveness = 0.95`) menyemburkan kubus-kubus mini 3D berfisika ringan saat apel dimakan atau saat kepala ular hancur menabrak.

---

## 6. Autoload Dasar & HUD Minimal Bagian 1

1. **`SaveManager.gd` & `GameManager.gd` (Kerangka Awal Sesuai Master PRD):**
   * Menyiapkan dictionary `save_data` lengkap dengan nilai default dari `PRD_00_Master_Overview.md` (termasuk generate `player_id` format `SNK-XXXX-XXXX` jika belum ada, menyimpan `high_score`, dll.) sehingga Bagian 2–5 tinggal memakai method `SaveManager.save_game()` dan `SaveManager.data`.
2. **HUD Minimal Bagian 1 (`CanvasLayer` di atas `PlayArena3D`):**
   * Menampilkan `SCORE: 0000`, `HIGH: 0000`, indikator kamera `[C] CAM: ANGLED 3D`, prompt tengah layar `"TEKAN W/A/S/D ATAU PANAH UNTUK MULAI"` saat state `WAITING_FOR_INPUT`, dan overlay cepat `"GAME OVER - [REASON] - TEKAN SPASI UNTUK ULANG"` saat menabrak.

---

## 7. Kriteria Penerimaan (Acceptance Criteria) Bagian 1

Sebelum Bagian 1 dinyatakan selesai, pastikan seluruh poin berikut terpenuhi:
- [ ] Proyek Godot 4 berjalan bersih tanpa *warning/error* parser GDScript (diverifikasi dengan menjalankan Godot CLI `--headless --quit` jika tersedia, atau audit sintaks menyeluruh).
- [ ] Seluruh arena, dinding, ular, apel, dan partikel dirender 100% menggunakan node **3D (`Node3D`)** dengan pencahayaan dan bayangan nyata.
- [ ] Ular diam di posisi awal (3 segmen) saat scene dimulai dan baru melaju ketika tombol arah ditekan.
- [ ] Pergerakan ular terasa mulus di 3D berkat interpolasi `lerp`, input cepat 2 tombol beruntun tidak menyebabkan bug putar balik menabrak leher sendiri.
- [ ] Tombol `C` berhasil mengganti 3 sudut pandang `Camera3D` secara mulus, tombol `F` mengubah fullscreen, tombol `P` menjeda permainan.
- [ ] Makan apel menambah panjang ular +1 segmen 3D, menambah skor, memunculkan partikel 3D, dan memindahkan apel ke petak kosong.
- [ ] Menabrak dinding atau ekor sendiri memicu *3D Camera Shake*, menampilkan alasan tabrakan (`WALL` / `SELF`), menyimpan High Score, dan dapat di-restart seketika dengan `Space` / `Enter`.
