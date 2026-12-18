# PRD BAGIAN 3 (DARI 5): EKONOMI MODAL GAMEPLAY, PRE-RUN WAGER & 3D ARCADE CASINO LOUNGE
**Proyek:** Retro Snake 3D: Wager & Scales  
**Engine:** Godot Engine 4.x (Murni 3D — `Node3D`, GDScript 2.0)  
**Prasyarat:** Melanjutkan implementasi di atas [PRD_Bagian_2_Progresi_Level_Event_dan_UI_3D.md](file:///d:/Programmer/Game%20Development/game%203d%20ular/PRD_Bagian_2_Progresi_Level_Event_dan_UI_3D.md)

---

## 1. Tujuan & Batasan Scope Bagian 3

Bagian 3 bertujuan mengimplementasikan **siklus perolehan modal Gacha murni dari memainkan game Snake 3D** beserta **2 lapis fitur taruhan ("Judi" Simulasi In-Game 3D)** agar pemain dapat mempertaruhkan koin hasil jerih payah bermain demi melipatgandakan modal sebelum memutar Gacha di Bagian 4.

### Yang Dikerjakan di Bagian 3:
1. **`EconomyManager.gd` (Autoload):** Pengelola saldo **Snake Coins (`🪙`)**, kalkulasi reward koin dari gameplay Snake 3D, riwayat statistik menang/kalah taruhan, dan sinkronisasi otomatis ke `SaveManager`.
2. **Integrasi Perolehan Koin di Arena Snake 3D:** Koin dari makan apel (dengan multiplier level & bonus streak panjang ular), jackpot koin dari menangkap *Tikus Langka 3D*, bonus tamat level, serta rincian perolehan koin di layar Game Over.
3. **Fitur Taruhan #1 — *Pre-Run High-Stakes Wager* (Taruhan Kontrak Nyawa Sebelum Main):** Panel pemilihan taruhan koin sebelum masuk arena Snake 3D dengan target jumlah apel yang harus dimakan dalam 1 nyawa (`Double / Triple Payout` vs `Hangus`).
4. **Fitur Taruhan #2 — `CasinoLounge3D.tscn` (Ruang Kasino Arcade 3D):**
   * **Meja 1: Mesin Slot Silinder 3D (`3D Viper Slot Machine`)** dengan 3 roda silinder 3D berputar fisik, tuas tarik 3D, lampu neon 3D, dan hujan partikel koin emas 3D saat Jackpot.
   * **Meja 2: Lempar Koin Melambung 3D (`3D Double-or-Nothing Coin Flip`)** dengan keping koin 3D yang melambung memantul di atas meja 3D dan mekanik *greedy streak* (`2x -> 4x -> 8x -> 16x -> 32x` atau terbakar jadi `0`).
5. Menghubungkan tombol **`[ 🎰 TARUHAN & KASINO ]`** di `MainMenu3D.tscn` dan menambahkan tampilan saldo `🪙 KOIN` di seluruh menu & HUD.

---

## 2. Desain Ekonomi Tertutup: Modal Murni dari Bermain Game

> **Prinsip Utama:** Tidak ada pembelian koin dengan uang asli atau tombol *cheat* tambah koin gratis. **100% modal awal gacha berasal dari bermain game Snake 3D.** Jika saldo koin pemain habis (`0 🪙`) karena kalah taruhan, pemain cukup bermain Snake 3D dalam *Mode Aman (0 Taruhan)* untuk mengumpulkan modal kembali (*anti soft-lock*).

### 2.1 Tabel Perolehan Snake Coins (`EconomyManager.gd`)

| Sumber Aksi di Arena Snake 3D | Level 1 (Classic) | Level 2 (Tunnels) | Level 3 (Labyrinth) | Efek Visual 3D |
| :--- | :---: | :---: | :---: | :--- |
| **Makan 1 Apel Biasa** | `+5 🪙` | `+10 🪙` | `+18 🪙` | Popup kecil `+X 🪙` di HUD |
| **Streak Tiap Kelipatan 5 Apel (1 Run)** | `+15 🪙` | `+25 🪙` | `+40 🪙` | Teks 3D melayang `"STREAK BONUS!"` |
| **Tangkap Tikus Langka 3D** | `+40 🪙` | `+65 🪙` | `+100 🪙` | Semburan keping koin emas `GPUParticles3D` |
| **Menyelesaikan Target EXP Level** | `+50 🪙` | `+100 🪙` | — | Ditambahkan saat modal *Level Complete* |
| **Mencetak Rekor High Score Baru** | `+75 🪙` | `+75 🪙` | `+75 🪙` | Ditampilkan pada rekap kartu Game Over |

* *Catatan Saldo Awal Pemain Baru:* `100 🪙` (cukup untuk mencoba taruhan awal atau 1x putaran gacha perkenalan, sebagaimana tertulis pada skema `SaveManager` Master PRD).

---

## 3. Fitur Taruhan #1: Pre-Run Wager (Taruhan Tantangan Bermain Snake)

Sebelum memulai sesi `PlayArena3D.tscn` dari Main Menu, tampilkan modal ringkas **PILIH MODE TARUHAN (PRE-RUN WAGER)** (dapat dilewati cepat dengan `Space` untuk default *Tanpa Taruhan*):

### 3.1 Pilihan Paket Kontrak Taruhan
1. **🛡️ Mode Reguler (Taruhan `0 🪙`):** Tanpa risiko. Semua koin dari apel & tikus langsung masuk dompet.
2. **🥉 Kontrak Perunggu (Taruhan `50 🪙`):**
   * **Syarat Menang:** Makan minimal **8 Apel** sebelum mati dalam sesi ini.
   * **Hadiah Kontrak:** **`120 🪙`** (Modal kembali + profit `+70 🪙`, ditambah seluruh koin apel selama bermain!).
3. **🥈 Kontrak Perak (Taruhan `150 🪙`):**
   * **Syarat Menang:** Makan minimal **14 Apel** sebelum mati.
   * **Hadiah Kontrak:** **`420 🪙`** (`2.8x` lipat!).
4. **🥇 Kontrak Daredevil / Custom All-In (Taruhan `300 🪙` s/d `100% Saldo` via Slider):**
   * **Syarat Menang:** Makan minimal **20 Apel** (atau **15 Apel** jika bermain langsung di Level 2 / Level 3).
   * **Hadiah Kontrak:** **`3.5x Lipat`** dari nominal yang dipertaruhkan!

### 3.2 Aturan Eksekusi Kontrak Wager
* Begitu kontrak dipilih, saldo `coins` langsung dipotong sebesar nilai taruhan (`EconomyManager.spend_coins(bet_amount)` + *auto-save* untuk mencegah eksploitasi *Alt+F4* saat hampir mati!).
* Di HUD atas muncul indikator menyala: `"🔥 TARUHAN: 150 🪙 | TARGET APEL: 6 / 14 -> PAYOUT: 420 🪙"`.
* **Saat Target Tercapai di Tengah Permainan:** Kontrak langsung berstatus **MENANG & AMAN!** Hadiah payout langsung masuk ke saldo koin disertai semburan koin emas 3D di atas kepala ular & bunyi lonceng kasino `AudioManager.play_jackpot_bell()`. Meski setelah itu ular mati di apel ke-15, hadiah kontrak tetap aman di kantong!
* **Saat Game Over Sebelum Target Tercapai:** Layar Game Over menampilkan stempel merah **`❌ TARUHAN GAGAL (-150 🪙 HANGUS!)`** beserta progres yang kurang (`"Kurang 2 apel lagi!"`).

---

## 4. Fitur Taruhan #2: Ruang 3D Arcade Casino Lounge (`CasinoLounge3D.tscn`)

Scene **100% 3D** tempat pemain berada di depan meja permainan kasino arcade berlampu neon hangat. Pemain dapat berpindah kamera (`Camera3D` *smooth tween* ke kiri dan ke kanan) di antara **2 Mesin Taruhan 3D**:

### 4.1 Meja Kiri: Mesin Slot Silinder 3D (`3D Viper Slot Machine`)
* **Konstruksi Geometri 3D:**
  * Kabinet mesin arcade 3D (`BoxMesh` berbingkai emas & hijau retro), layar jendela depan terbuka yang memperlihatkan **3 Silinder Segi-10 / Roda 3D (`CylinderMesh` horizontal pada sumbu X)**.
  * Di sekeliling tiap roda silinder tertempel 5 jenis ikon 3D timbul berwarna kontras (dibangun dari mesh 3D/warna material berbeda + `Label3D`/simbol geometris jelas): **Apel Hijau**, **Tikus Perak**, **Kristal Biru**, **Mahkota Ular Emas**, dan **Tengkorak Ungu**.
  * Sebuah **Tuas Tarik 3D** bertangkai bola merah di sisi kanan kabinet yang beranimasi mengayun turun `-65°` lalu membal kembali saat tombol `[ PUTAR SLOT (SPACE) ]` ditekan!
* **Pilihan Nominal Bet:** `25 🪙` | `50 🪙` | `100 🪙` | `250 🪙` | `500 🪙`.
* **Animasi & Ketegangan Putaran 3D:**
  * Hasil RNG ditentukan secara murni terlebih dahulu, lalu ketiga silinder 3D berputar cepat (`1800°/detik`) dan berhenti berurutan dengan efek pegas (*bounce ease*):
    * `Reel 1` berhenti di `t = 0.9s` (+ SFX *clunk*)
    * `Reel 2` berhenti di `t = 1.4s` (+ SFX *clunk*; jika `Reel 1 == Reel 2`, lampu sorot `SpotLight3D` mesin berkedip cepat meningkatkan ketegangan!)
    * `Reel 3` berhenti di `t = 2.1s`!
* **Tabel Pembayaran & Peluang Murni (Ditampilkan Transparan di Panel Info `[?]`):**
  * 👑 **3x Mahkota Ular Emas (MEGA JACKPOT):** **`25x Bet`** (Hujan partikel koin 3D + lampu disko + camera shake!)
  * 💎 **3x Kristal Biru:** **`10x Bet`**
  * 🐭 **3x Tikus Perak:** **`5x Bet`**
  * 🍎 **3x Apel Hijau:** **`3x Bet`**
  * ✨ **2x Simbol Kembar Apa Saja (Kecuali Tengkorak):** **`1.2x Bet`** *(Hiburan balik modal tipis)*
  * 💀 **Kombinasi Lain / Mengandung 2+ Tengkorak:** **`0x` (Kalah / Taruhan Hangus)**

### 4.2 Meja Kanan: Koin Melambung 3D (`3D Double-or-Nothing Coin Flip`)
* **Konstruksi Geometri 3D:**
  * Meja oktagonal hijau beludru 3D dengan sorotan `SpotLight3D` dramatis dari atas.
  * Sekeping **Koin Medali 3D tebal** (`CylinderMesh` `radius = 1.1`, `height = 0.16`):
    * Sisi Atas (**EMAS / COBRA**): Material emas metalik berkilau dengan relief mahkota/ular 3D.
    * Sisi Bawah (**PERAK / SKULL**): Material perak gelap dengan relief silang/tengkorak 3D.
* **Alur Permainan *Greedy Streak*:**
  1. Pemain memasang taruhan awal (`20 🪙` s/d `500 🪙`), memilih tebakan **`[ SISI EMAS ]`** atau **`[ SISI PERAK ]`**.
  2. Koin 3D melambung tinggi ke atas (`Y = 0.2 -> 4.5 -> 0.2` dengan kurva parabola gravitasi) sambil berputar cepat pada sumbu X hingga mendarat tepat menghadap sisi hasil RNG!
  3. **Probabilitas Murni:**
     * `48.5%` Sisi Emas
     * `48.5%` Sisi Perak
     * `3.0%` **KEJADIAN LANGKA — KOIN BERDIRI TEGAK DI PINGGIRAN (*EDGE MIRACLE* `90°`)**: Langsung menang instan **`10x Pot`**!
  4. **Godaan Lipat Ganda (*Double or Nothing*):**
     * Jika tebakan benar, pot kemenangan berubah menjadi **`2x`** taruhan awal (belum masuk dompet, tersimpan sebagai tumpukan chip 3D di atas meja!).
     * Pemain memilih:
       * **`[ 💰 AMBIL KEMENANGAN (CAIRKAN KE DOMPET) ]`** -> Aman masuk saldo & *auto-save*!
       * **`[ 🔥 LIPAT GANDAKAN LAGI! (TARUHAN 2x -> 4x -> 8x -> 16x -> 32x) ]`** -> Melempar koin lagi menggunakan seluruh pot di meja (maksimal 5x streak beruntun = `32x` lipat!). Jika meleset satu kali saja, tumpukan chip 3D tersambar partikel api `GPUParticles3D` dan hangus menjadi `0 🪙`!

---

## 5. Penambahan SFX Kasino di `AudioManager.gd`

Tambahkan 4 fungsi synthesizer suara baru di `AudioManager.gd`:
1. `play_coin_pickup()`: Denting metalik tinggi ganda (`1200 Hz -> 1600 Hz`, `70ms`).
2. `play_reel_stop()`: Bunyi mekanis *clunk* pendek (`180 Hz`, `45ms`).
3. `play_jackpot_bell()`: Rentetan lonceng arpeggio cepat meriah (`650ms`).
4. `play_bet_lost()`: Nada turun *wah-wah* minor (`350ms`).

---

## 6. Kriteria Penerimaan (Acceptance Criteria) Bagian 3

- [ ] Saldo `🪙 Snake Coins` tampil secara konsisten dan real-time di Main Menu, HUD Arena Snake, layar Game Over, dan ruang Kasino 3D, serta tersimpan persisten di `SaveManager`.
- [ ] Bermain Snake 3D memberikan koin sesuai level, bonus streak 5 apel, dan jackpot koin saat memakan *Tikus Langka 3D*.
- [ ] Kontrak *Pre-Run Wager* berfungsi akurat: memotong koin di muka, memantau progres apel di HUD, mencairkan hadiah berkali lipat saat target tercapai, atau menghanguskan taruhan bila mati sebelum target.
- [ ] `CasinoLounge3D.tscn` merender Mesin Slot Silinder 3D dan Meja Koin Melambung 3D menggunakan objek 3D nyata (bukan gambar 2D datar), dengan transisi kamera 3D mulus antar kedua meja.
- [ ] Mekanik *Double-or-Nothing* memungkinkan pemain mencairkan pot kemenangan kapan saja atau menggandakannya hingga `32x` lipat (dan hangus jika kalah), serta tabel peluang dapat dilihat secara transparan.
