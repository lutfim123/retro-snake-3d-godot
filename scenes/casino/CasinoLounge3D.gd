extends Node3D
## CasinoLounge3D.gd
## Ruang 3D Arcade Casino Lounge (100% Node3D):
## - Meja Kiri: Mesin Slot Silinder 3D (3 roda silinder 3D berputar fisik, 5 simbol relief 3D, tuas tarik 3D)
## - Meja Kanan: Meja Koin Melambung 3D (Double-or-Nothing Greedy Streak hingga 32x + 3% Edge Miracle 10x)
## - Panel Info Transparansi Peluang & Payout sesuai etika desain sistem game akademik.

enum Station {
	SLOT_MACHINE = 0,
	COIN_FLIP = 1
}

enum SlotSymbol {
	APPLE = 0,
	MOUSE = 1,
	CRYSTAL = 2,
	CROWN = 3,
	SKULL = 4
}

const BET_OPTIONS: Array[int] = [25, 50, 100, 250, 500]
const SLOT_POS := Vector3(-5.2, 0.0, 0.0)
const COIN_POS := Vector3(5.2, 0.0, 0.0)

# Bobot per roda silinder (Total = 20): Apel 6 (30%), Tikus 5 (25%), Kristal 4 (20%), Mahkota 2 (10%), Tengkorak 3 (15%)
const REEL_WEIGHT_POOL: Array[int] = [
	SlotSymbol.APPLE, SlotSymbol.APPLE, SlotSymbol.APPLE, SlotSymbol.APPLE, SlotSymbol.APPLE, SlotSymbol.APPLE,
	SlotSymbol.MOUSE, SlotSymbol.MOUSE, SlotSymbol.MOUSE, SlotSymbol.MOUSE, SlotSymbol.MOUSE,
	SlotSymbol.CRYSTAL, SlotSymbol.CRYSTAL, SlotSymbol.CRYSTAL, SlotSymbol.CRYSTAL,
	SlotSymbol.CROWN, SlotSymbol.CROWN,
	SlotSymbol.SKULL, SlotSymbol.SKULL, SlotSymbol.SKULL
]

const SYMBOL_NAMES := {
	SlotSymbol.APPLE: "APEL HIJAU",
	SlotSymbol.MOUSE: "TIKUS PERAK",
	SlotSymbol.CRYSTAL: "KRISTAL BIRU",
	SlotSymbol.CROWN: "MAHKOTA EMAS",
	SlotSymbol.SKULL: "TENGKORAK"
}

@onready var lounge_camera: Camera3D = $LoungeCamera3D
@onready var ui_layer: CanvasLayer = $CasinoUILayer

var current_station: int = Station.SLOT_MACHINE

# Kamera & Shake
var _cam_target_pos := Vector3(-5.2, 2.65, 6.3)
var _cam_target_look := Vector3(-5.2, 1.80, 0.0)
var _cam_current_look := Vector3(-5.2, 1.80, 0.0)
var _shake_mag: float = 0.0
var _shake_time: float = 0.0
var _shake_dur: float = 0.3

# Node 3D Mesin Slot
var _slot_root: Node3D
var _slot_reels: Array[Node3D] = []
var _reel_angles: Array[float] = [0.0, 0.0, 0.0]
var _slot_lever_pivot: Node3D
var _slot_spotlight: SpotLight3D
var _slot_suspense_active: bool = false
var _is_slot_spinning: bool = false
var _slot_bet_idx: int = 1 # Default 50 Koin

# Node 3D Meja Coin Flip
var _coin_table_root: Node3D
var _flip_coin_pivot: Node3D
var _pot_chips_root: Node3D
var _coin_spotlight: SpotLight3D
var _is_coin_flipping: bool = false
var _coin_bet_idx: int = 1 # Default 50 Koin
var _coin_current_pot: int = 0
var _coin_streak: int = 0

# Referensi UI
var _balance_label: Label
var _tab_slot_btn: Button
var _tab_coin_btn: Button
var _fs_btn: Button
var _mute_btn: Button

var _slot_controls_panel: Control
var _slot_status_label: Label
var _slot_bet_buttons: Array[Button] = []
var _slot_spin_btn: Button

var _coin_controls_panel: Control
var _coin_status_label: Label
var _coin_pot_badge_label: Label
var _coin_bet_row: HBoxContainer
var _coin_bet_buttons: Array[Button] = []
var _coin_guess_gold_btn: Button
var _coin_guess_silver_btn: Button
var _coin_cashout_btn: Button

var _odds_modal: Control

var _clock: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_setup_casino_environment_3d()
	_build_casino_room_3d()
	_build_slot_machine_3d()
	_build_coin_flip_table_3d()
	_build_casino_ui()
	_connect_signals()

	_switch_station(Station.SLOT_MACHINE, true)
	_refresh_all_ui()


func _unhandled_input(event: InputEvent) -> void:
	if _odds_modal != null and _odds_modal.visible:
		if event.is_action_pressed("toggle_pause") or event.is_action_pressed("confirm_action"):
			AudioManager.play_click()
			_odds_modal.visible = false
			get_viewport().set_input_as_handled()
		return

	if _is_slot_spinning or _is_coin_flipping:
		return

	if event.is_action_pressed("toggle_pause"):
		_safe_exit_to_main_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("switch_camera") or event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
		var next_st := Station.COIN_FLIP if current_station == Station.SLOT_MACHINE else Station.SLOT_MACHINE
		_switch_station(next_st, false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("confirm_action"):
		if current_station == Station.SLOT_MACHINE:
			_on_spin_slot_pressed()
			get_viewport().set_input_as_handled()
		elif current_station == Station.COIN_FLIP and _coin_current_pot > 0:
			_on_cashout_pot_pressed()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_clock += delta

	# Interpolasi kamera antar meja 3D
	var blend := 1.0 - exp(-6.2 * delta)
	lounge_camera.global_position = lounge_camera.global_position.lerp(_cam_target_pos, blend)
	_cam_current_look = _cam_current_look.lerp(_cam_target_look, blend)
	lounge_camera.look_at(_cam_current_look, Vector3.UP)

	# Efek suspense lampu kedip cepat saat 2 reel pertama kembar
	if _slot_spotlight != null:
		if _slot_suspense_active:
			_slot_spotlight.light_energy = 1.6 + 2.4 * absf(sin(_clock * 22.0))
			_slot_spotlight.light_color = Color("#ffe066")
		else:
			_slot_spotlight.light_energy = 2.2
			_slot_spotlight.light_color = Color("#fff3d1")

	_process_camera_shake(delta)


func _switch_station(station: int, instant: bool) -> void:
	if _is_slot_spinning or _is_coin_flipping:
		return
	if not instant:
		AudioManager.play_click()

	current_station = station
	if current_station == Station.SLOT_MACHINE:
		_cam_target_pos = Vector3(SLOT_POS.x, 2.62, 6.35)
		_cam_target_look = Vector3(SLOT_POS.x, 1.72, 0.0)
	else:
		_cam_target_pos = Vector3(COIN_POS.x, 4.30, 5.55)
		_cam_target_look = Vector3(COIN_POS.x, 0.95, 0.25)

	if instant:
		lounge_camera.global_position = _cam_target_pos
		_cam_current_look = _cam_target_look
		lounge_camera.look_at(_cam_current_look, Vector3.UP)

	_refresh_all_ui()


func _safe_exit_to_main_menu() -> void:
	if _is_slot_spinning or _is_coin_flipping:
		return
	# Jika pemain masih punya pot sah yang belum dicairkan di meja koin, amankan otomatis ke dompet!
	if _coin_current_pot > 0:
		EconomyManager.add_coins(_coin_current_pot, true, true)
		_coin_current_pot = 0
		_coin_streak = 0
	AudioManager.play_click()
	GameManager.go_to_main_menu()


func _trigger_shake(intensity: float, duration: float) -> void:
	_shake_mag = maxf(_shake_mag, intensity)
	_shake_dur = maxf(duration, 0.05)
	_shake_time = 0.0


func _process_camera_shake(delta: float) -> void:
	if _shake_mag <= 0.001:
		lounge_camera.h_offset = 0.0
		lounge_camera.v_offset = 0.0
		return
	_shake_time += delta
	if _shake_time >= _shake_dur:
		_shake_mag = 0.0
		lounge_camera.h_offset = 0.0
		lounge_camera.v_offset = 0.0
		return
	var decay := 1.0 - (_shake_time / _shake_dur)
	var m := _shake_mag * decay * decay
	lounge_camera.h_offset = _rng.randf_range(-m, m)
	lounge_camera.v_offset = _rng.randf_range(-m, m)


# ==========================================
# LOGIKA MEJA 1: MESIN SLOT SILINDER 3D
# ==========================================

func _on_spin_slot_pressed() -> void:
	if _is_slot_spinning:
		return
	var bet := BET_OPTIONS[_slot_bet_idx]
	if not EconomyManager.spend_coins(bet, true, true):
		AudioManager.play_locked_buzz()
		_slot_status_label.text = "❌ KOIN TIDAK CUKUP! Mainkan Snake 3D dulu untuk mencari modal Snake Coins!"
		_slot_status_label.add_theme_color_override("font_color", Color("#ff8577"))
		return

	_is_slot_spinning = true
	_slot_suspense_active = false
	_refresh_all_ui()

	_slot_status_label.text = "🎰 RODA SILINDER BERPUTAR... SEMOGA BERUNTUNG!"
	_slot_status_label.add_theme_color_override("font_color", Color("#ffe066"))

	# Animasi ayun Tuas Tarik 3D
	AudioManager.play_click()
	var lever_tw := create_tween()
	lever_tw.tween_property(_slot_lever_pivot, "rotation:x", deg_to_rad(62.0), 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	lever_tw.tween_property(_slot_lever_pivot, "rotation:x", 0.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Tarik hasil murni RNG untuk 3 silinder
	var results: Array[int] = [
		REEL_WEIGHT_POOL[_rng.randi_range(0, REEL_WEIGHT_POOL.size() - 1)],
		REEL_WEIGHT_POOL[_rng.randi_range(0, REEL_WEIGHT_POOL.size() - 1)],
		REEL_WEIGHT_POOL[_rng.randi_range(0, REEL_WEIGHT_POOL.size() - 1)]
	]

	var stop_times: Array[float] = [0.90, 1.45, 2.15]
	var extra_turns: Array[int] = [4, 6, 9]

	for i in range(3):
		var desired_mod := float(results[i]) * (TAU / 5.0)
		var base_future := _reel_angles[i] + float(extra_turns[i]) * TAU
		var rem := fposmod(base_future, TAU)
		var diff := fposmod(desired_mod - rem, TAU)
		var final_angle := base_future + diff
		_reel_angles[i] = final_angle

		var reel_node := _slot_reels[i]
		var rtw := create_tween()
		rtw.tween_property(reel_node, "rotation:x", final_angle, stop_times[i]).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		rtw.tween_callback(func() -> void:
			AudioManager.play_reel_stop()
			if i == 1 and results[0] == results[1] and results[0] != SlotSymbol.SKULL:
				_slot_suspense_active = true
				_slot_status_label.text = "🔥 DUA %s KEMBAR! MENUNGGU RODA KETIGA..." % str(SYMBOL_NAMES[results[0]])
			elif i == 2:
				_slot_suspense_active = false
				_evaluate_slot_outcome(bet, results)
		)


func _evaluate_slot_outcome(bet: int, res: Array[int]) -> void:
	var s0 := res[0]
	var s1 := res[1]
	var s2 := res[2]

	var skull_count := 0
	for sym: int in res:
		if sym == SlotSymbol.SKULL:
			skull_count += 1

	var payout: int = 0
	var headline := ""
	var is_jackpot := false

	if s0 == s1 and s1 == s2:
		match s0:
			SlotSymbol.CROWN:
				payout = bet * 25
				headline = "👑 MEGA JACKPOT 3x MAHKOTA EMAS!! (+%d 🪙 — 25x!)" % payout
				is_jackpot = true
			SlotSymbol.CRYSTAL:
				payout = bet * 10
				headline = "💎 SUPER WIN 3x KRISTAL BIRU! (+%d 🪙 — 10x!)" % payout
				is_jackpot = true
			SlotSymbol.MOUSE:
				payout = bet * 5
				headline = "🐭 BIG WIN 3x TIKUS PERAK! (+%d 🪙 — 5x!)" % payout
			SlotSymbol.APPLE:
				payout = bet * 3
				headline = "🍎 MENANG 3x APEL HIJAU! (+%d 🪙 — 3x!)" % payout
			SlotSymbol.SKULL:
				payout = 0
				headline = "💀 ZONK 3x TENGKORAK RACUN! (-%d 🪙 HANGUS)" % bet
	elif skull_count >= 2:
		payout = 0
		headline = "💀 DIGAGALKAN 2 TENGKORAK! (-%d 🪙 HANGUS)" % bet
	else:
		# Cek pasangan 2 simbol kembar bukan tengkorak
		var pair_sym := -1
		if s0 == s1 and s0 != SlotSymbol.SKULL:
			pair_sym = s0
		elif s1 == s2 and s1 != SlotSymbol.SKULL:
			pair_sym = s1
		elif s0 == s2 and s0 != SlotSymbol.SKULL:
			pair_sym = s0

		if pair_sym >= 0:
			payout = int(round(float(bet) * 1.2))
			headline = "✨ 2x %s KEMBAR! (+%d 🪙 — 1.2x)" % [str(SYMBOL_NAMES[pair_sym]), payout]
		else:
			payout = 0
			headline = "❌ BELUM KOMBINASI (%s | %s | %s) — Coba lagi!" % [
				str(SYMBOL_NAMES[s0]), str(SYMBOL_NAMES[s1]), str(SYMBOL_NAMES[s2])
			]

	if payout > 0:
		EconomyManager.add_coins(payout, true, true)
		var shower_pos := SLOT_POS + Vector3(0.0, 2.3, 1.2)
		if is_jackpot:
			AudioManager.play_jackpot_bell()
			_trigger_shake(0.36, 0.42)
			ProceduralMeshBuilder.spawn_coin_shower_3d(self, shower_pos, 42)
		else:
			AudioManager.play_coin_pickup()
			ProceduralMeshBuilder.spawn_coin_shower_3d(self, shower_pos, 18)
		_slot_status_label.text = headline
		_slot_status_label.add_theme_color_override("font_color", Color("#a9e378") if not is_jackpot else Color("#ffe066"))
	else:
		AudioManager.play_bet_lost()
		_slot_status_label.text = headline
		_slot_status_label.add_theme_color_override("font_color", Color("#ff8577"))

	_is_slot_spinning = false
	_refresh_all_ui()


# ==========================================
# LOGIKA MEJA 2: KOIN MELAMBUNG 3D (DOUBLE OR NOTHING)
# ==========================================

func _on_coin_guess_pressed(guessed_gold: bool) -> void:
	if _is_coin_flipping:
		return

	var pot_at_risk := _coin_current_pot
	if pot_at_risk <= 0:
		var initial_bet := BET_OPTIONS[_coin_bet_idx]
		if not EconomyManager.spend_coins(initial_bet, true, true):
			AudioManager.play_locked_buzz()
			_coin_status_label.text = "❌ KOIN TIDAK CUKUP! Mainkan Snake 3D untuk mengumpulkan modal!"
			_coin_status_label.add_theme_color_override("font_color", Color("#ff8577"))
			return
		pot_at_risk = initial_bet
		_coin_streak = 0

	_is_coin_flipping = true
	_refresh_all_ui()
	AudioManager.play_coin_flip()

	_coin_status_label.text = "🪙 KOIN MELAMBUNG DI UDARA... (TARUHAN DI MEJA: %d 🪙)" % pot_at_risk
	_coin_status_label.add_theme_color_override("font_color", Color("#ffe066"))

	# Probabilitas Murni: 3.0% Edge Miracle (10x), 48.5% Sisi Emas, 48.5% Sisi Perak
	var roll := _rng.randf() * 100.0
	var outcome := "GOLD"
	if roll < 3.0:
		outcome = "EDGE"
	elif roll < 51.5:
		outcome = "GOLD"
	else:
		outcome = "SILVER"

	var start_rot_x := fposmod(_flip_coin_pivot.rotation.x, TAU)
	_flip_coin_pivot.rotation = Vector3(start_rot_x, 0.0, 0.0)

	var end_rot_x := float(5) * TAU
	var end_rot_z := 0.0
	var end_y := 1.12
	if outcome == "SILVER":
		end_rot_x += PI
	elif outcome == "EDGE":
		end_rot_z = PI * 0.5
		end_y = 2.02

	var flip_dur := 1.15
	var ftw := create_tween()
	ftw.tween_method(func(t: float) -> void:
		# Parabola gravitasi vertikal mulus + putaran 3D cepat
		var arc := 4.0 * t * (1.0 - t)
		var cur_base_y := lerpf(1.12, end_y, t)
		_flip_coin_pivot.position.y = cur_base_y + (arc * 2.85)
		_flip_coin_pivot.rotation.x = lerpf(start_rot_x, end_rot_x, ease(t, 0.65))
		_flip_coin_pivot.rotation.z = lerpf(0.0, end_rot_z, t)
	, 0.0, 1.0, flip_dur)

	ftw.tween_callback(func() -> void:
		AudioManager.play_reel_stop()
		_resolve_coin_flip_outcome(guessed_gold, outcome, pot_at_risk)
	)


func _resolve_coin_flip_outcome(guessed_gold: bool, outcome: String, pot_at_risk: int) -> void:
	var table_center := COIN_POS + Vector3(0.0, 1.5, 0.0)

	if outcome == "EDGE":
		var miracle_win := pot_at_risk * 10
		EconomyManager.add_coins(miracle_win, true, true)
		_coin_current_pot = 0
		_coin_streak = 0
		_rebuild_pot_chips_3d()
		AudioManager.play_jackpot_bell()
		_trigger_shake(0.38, 0.40)
		ProceduralMeshBuilder.spawn_coin_shower_3d(self, table_center, 45)
		_coin_status_label.text = "⚡ KEAJAIBAN 3%!! KOIN BERDIRI TEGAK DI PINGGIRAN! +%d 🪙 (10x) LANGSUNG CAIR!" % miracle_win
		_coin_status_label.add_theme_color_override("font_color", Color("#ffe066"))
		_is_coin_flipping = false
		_refresh_all_ui()
		return

	var landed_gold := (outcome == "GOLD")
	var player_won := (guessed_gold == landed_gold)
	var side_txt := "SISI EMAS (COBRA)" if landed_gold else "SISI PERAK (SKULL)"

	if player_won:
		_coin_streak += 1
		_coin_current_pot = pot_at_risk * 2
		_rebuild_pot_chips_3d()

		if _coin_streak >= 5:
			# Mencapai batas maksimum 5x streak beruntun (32x lipat!) -> langsung cair!
			var max_payout := _coin_current_pot
			EconomyManager.add_coins(max_payout, true, true)
			_coin_current_pot = 0
			_coin_streak = 0
			_rebuild_pot_chips_3d()
			AudioManager.play_jackpot_bell()
			_trigger_shake(0.35, 0.35)
			ProceduralMeshBuilder.spawn_coin_shower_3d(self, table_center, 40)
			_coin_status_label.text = "👑 STREAK MAKSIMUM 5x (32x LIPAT)!! +%d 🪙 LANGSUNG CAIR KE DOMPET!" % max_payout
			_coin_status_label.add_theme_color_override("font_color", Color("#ffe066"))
		else:
			AudioManager.play_coin_pickup()
			ProceduralMeshBuilder.spawn_coin_shower_3d(self, table_center, 14)
			var mult := int(pow(2.0, float(_coin_streak)))
			_coin_status_label.text = "✅ MENDARAT %s! POT NAIK JADI %d 🪙 (%dx)! Ambil sekarang atau Gandakan Lagi?" % [
				side_txt, _coin_current_pot, mult
			]
			_coin_status_label.add_theme_color_override("font_color", Color("#a9e378"))
	else:
		# Kalah -> Tumpukan chip 3D terbakar api menjadi 0!
		AudioManager.play_bet_lost()
		_trigger_shake(0.22, 0.25)
		var burn_pos := COIN_POS + Vector3(-1.55, 1.15, 0.95) if _coin_current_pot > 0 else table_center
		ProceduralMeshBuilder.spawn_fire_burn_3d(self, burn_pos, 30)
		_coin_current_pot = 0
		_coin_streak = 0
		_rebuild_pot_chips_3d()
		_coin_status_label.text = "🔥 SALAH TEBAK! Mendarat %s — Seluruh pot di meja HANGUS TERBAKAR (0 🪙)!" % side_txt
		_coin_status_label.add_theme_color_override("font_color", Color("#ff7b72"))

	_is_coin_flipping = false
	_refresh_all_ui()


func _on_cashout_pot_pressed() -> void:
	if _is_coin_flipping or _coin_current_pot <= 0:
		return
	var claimed := _coin_current_pot
	_coin_current_pot = 0
	_coin_streak = 0
	_rebuild_pot_chips_3d()

	EconomyManager.add_coins(claimed, true, true)
	AudioManager.play_coin_pickup()
	ProceduralMeshBuilder.spawn_coin_shower_3d(self, COIN_POS + Vector3(0.0, 1.4, 0.0), 26)
	_coin_status_label.text = "💰 AMAN! +%d 🪙 berhasil dicairkan masuk ke dompetmu!" % claimed
	_coin_status_label.add_theme_color_override("font_color", Color("#ffe066"))
	_refresh_all_ui()


func _rebuild_pot_chips_3d() -> void:
	for child in _pot_chips_root.get_children():
		_pot_chips_root.remove_child(child)
		child.queue_free()

	if _coin_current_pot <= 0:
		return

	var chip_count: int = clampi(int(floor(float(_coin_current_pot) / 25.0)), 2, 24)
	var chip_mat := StandardMaterial3D.new()
	chip_mat.albedo_color = Color("#ffd54f")
	chip_mat.metallic = 0.90
	chip_mat.roughness = 0.18
	chip_mat.emission_enabled = true
	chip_mat.emission = Color("#d99b16")
	chip_mat.emission_energy_multiplier = 0.45

	for i in range(chip_count):
		var stack_col: int = int(floor(float(i) / 12.0))
		var stack_row: int = i % 12
		var chip := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.24
		cyl.bottom_radius = 0.24
		cyl.height = 0.065
		cyl.radial_segments = 16
		chip.mesh = cyl
		chip.material_override = chip_mat
		chip.position = Vector3(float(stack_col) * 0.55, 0.04 + float(stack_row) * 0.07, 0.0)
		_pot_chips_root.add_child(chip)


# ==========================================
# KONSTRUKSI GEOMETRI 3D RUANG KASINO, SLOT & KOIN
# ==========================================

func _setup_casino_environment_3d() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#090d08")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#748763")
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.72
	env.glow_bloom = 0.16
	env.glow_hdr_threshold = 0.82
	world_env.environment = env
	add_child(world_env)

	var dir_light := DirectionalLight3D.new()
	dir_light.rotation_degrees = Vector3(-48.0, -25.0, 0.0)
	dir_light.light_color = Color("#fff8e7")
	dir_light.light_energy = 0.85
	dir_light.shadow_enabled = true
	dir_light.directional_shadow_max_distance = 45.0
	add_child(dir_light)


func _build_casino_room_3d() -> void:
	var room := Node3D.new()
	room.name = "CasinoRoomArchitecture3D"
	add_child(room)

	# Lantai Karpet Kasino 3D
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#121c10")
	floor_mat.roughness = 0.78

	var floor_mesh := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(28.0, 0.4, 16.0)
	floor_mesh.mesh = fbox
	floor_mesh.material_override = floor_mat
	floor_mesh.position = Vector3(0.0, -0.2, 0.0)
	room.add_child(floor_mesh)

	# Dinding Belakang dengan Strip Neon Emas 3D
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color("#0e150c")
	wall_mat.roughness = 0.82

	var back_wall := MeshInstance3D.new()
	var wbox := BoxMesh.new()
	wbox.size = Vector3(28.0, 8.0, 0.5)
	back_wall.mesh = wbox
	back_wall.material_override = wall_mat
	back_wall.position = Vector3(0.0, 3.8, -3.2)
	room.add_child(back_wall)

	var neon_mat := StandardMaterial3D.new()
	neon_mat.albedo_color = Color("#ffd54f")
	neon_mat.emission_enabled = true
	neon_mat.emission = Color("#ffb300")
	neon_mat.emission_energy_multiplier = 1.4

	var neon_bar := MeshInstance3D.new()
	var nbox := BoxMesh.new()
	nbox.size = Vector3(24.0, 0.10, 0.12)
	neon_bar.mesh = nbox
	neon_bar.material_override = neon_mat
	neon_bar.position = Vector3(0.0, 4.85, -2.9)
	room.add_child(neon_bar)


func _build_slot_machine_3d() -> void:
	_slot_root = Node3D.new()
	_slot_root.name = "ViperSlotMachine3D"
	_slot_root.position = SLOT_POS
	add_child(_slot_root)

	var cabinet_mat := StandardMaterial3D.new()
	cabinet_mat.albedo_color = Color("#182917")
	cabinet_mat.roughness = 0.45
	cabinet_mat.metallic = 0.25

	var gold_trim_mat := StandardMaterial3D.new()
	gold_trim_mat.albedo_color = Color("#ffd24c")
	gold_trim_mat.metallic = 0.90
	gold_trim_mat.roughness = 0.18

	var dark_inner_mat := StandardMaterial3D.new()
	dark_inner_mat.albedo_color = Color("#0a0f08")
	dark_inner_mat.roughness = 0.9

	# Pedestal bawah kabinet slot
	var base := MeshInstance3D.new()
	var base_box := BoxMesh.new()
	base_box.size = Vector3(3.8, 1.30, 2.0)
	base.mesh = base_box
	base.material_override = cabinet_mat
	base.position = Vector3(0.0, 0.65, 0.0)
	_slot_root.add_child(base)

	# Dinding punggung kabinet di belakang roda silinder
	var back_plate := MeshInstance3D.new()
	var bp_box := BoxMesh.new()
	bp_box.size = Vector3(3.8, 2.2, 0.5)
	back_plate.mesh = bp_box
	back_plate.material_override = dark_inner_mat
	back_plate.position = Vector3(0.0, 2.35, -0.75)
	_slot_root.add_child(back_plate)

	# Pilar samping kiri & kanan berbingkai emas
	var pillar_sides: Array[float] = [-1.72, 1.72]
	for side_x: float in pillar_sides:
		var pillar := MeshInstance3D.new()
		var p_box := BoxMesh.new()
		p_box.size = Vector3(0.36, 2.15, 1.7)
		pillar.mesh = p_box
		pillar.material_override = cabinet_mat
		pillar.position = Vector3(side_x, 2.35, 0.0)
		_slot_root.add_child(pillar)

		var trim := MeshInstance3D.new()
		var t_box := BoxMesh.new()
		t_box.size = Vector3(0.14, 2.15, 0.14)
		trim.mesh = t_box
		trim.material_override = gold_trim_mat
		trim.position = Vector3(side_x * 0.92, 2.35, 0.88)
		_slot_root.add_child(trim)

	# Papan Marquee Atas 3D
	var top_hood := MeshInstance3D.new()
	var th_box := BoxMesh.new()
	th_box.size = Vector3(3.9, 0.72, 1.9)
	top_hood.mesh = th_box
	top_hood.material_override = gold_trim_mat
	top_hood.position = Vector3(0.0, 3.75, 0.0)
	_slot_root.add_child(top_hood)

	var marquee_lbl := Label3D.new()
	marquee_lbl.text = "★ VIPER SLOT 25X ★"
	marquee_lbl.font_size = 48
	marquee_lbl.outline_size = 12
	marquee_lbl.modulate = Color("#162010")
	marquee_lbl.outline_modulate = Color("#fff3b0")
	marquee_lbl.position = Vector3(0.0, 3.75, 0.97)
	_slot_root.add_child(marquee_lbl)

	# Penunjuk Payline Merah Menyala di Kiri & Kanan Jendela Reel
	var payline_mat := StandardMaterial3D.new()
	payline_mat.albedo_color = Color("#ff4757")
	payline_mat.emission_enabled = true
	payline_mat.emission = Color("#ff4757")
	payline_mat.emission_energy_multiplier = 1.4

	var pointer_xs: Array[float] = [-1.52, 1.52]
	for px: float in pointer_xs:
		var pointer := MeshInstance3D.new()
		var ptr_box := BoxMesh.new()
		ptr_box.size = Vector3(0.24, 0.10, 0.18)
		pointer.mesh = ptr_box
		pointer.material_override = payline_mat
		pointer.position = Vector3(px, 2.28, 0.96)
		_slot_root.add_child(pointer)

	# 3 Roda Silinder Slot 3D (Berputar pada sumbu X)
	_slot_reels.clear()
	_reel_angles = [0.0, 0.0, 0.0]
	var reel_x_offsets: Array[float] = [-0.98, 0.0, 0.98]
	for r_idx in range(3):
		var reel_pivot := _create_single_slot_reel_3d()
		reel_pivot.position = Vector3(reel_x_offsets[r_idx], 2.28, 0.05)
		_slot_root.add_child(reel_pivot)
		_slot_reels.append(reel_pivot)

	# Tuas Tarik 3D di Sisi Kanan Kabinet
	_slot_lever_pivot = Node3D.new()
	_slot_lever_pivot.name = "SlotLeverPivot3D"
	_slot_lever_pivot.position = Vector3(2.02, 1.95, 0.1)
	_slot_root.add_child(_slot_lever_pivot)

	var chrome_mat := StandardMaterial3D.new()
	chrome_mat.albedo_color = Color("#d8e2dc")
	chrome_mat.metallic = 0.95
	chrome_mat.roughness = 0.12

	var arm := MeshInstance3D.new()
	var arm_cyl := CylinderMesh.new()
	arm_cyl.top_radius = 0.06
	arm_cyl.bottom_radius = 0.07
	arm_cyl.height = 1.25
	arm.mesh = arm_cyl
	arm.material_override = chrome_mat
	arm.position = Vector3(0.08, 0.60, 0.0)
	_slot_lever_pivot.add_child(arm)

	var knob_mat := StandardMaterial3D.new()
	knob_mat.albedo_color = Color("#e63946")
	knob_mat.roughness = 0.15
	knob_mat.emission_enabled = true
	knob_mat.emission = Color("#b81d2a")
	knob_mat.emission_energy_multiplier = 0.45

	var knob := MeshInstance3D.new()
	var knob_sp := SphereMesh.new()
	knob_sp.radius = 0.20
	knob_sp.height = 0.40
	knob.mesh = knob_sp
	knob.material_override = knob_mat
	knob.position = Vector3(0.08, 1.26, 0.0)
	_slot_lever_pivot.add_child(knob)

	# Lampu Sorot Khusus Mesin Slot
	_slot_spotlight = SpotLight3D.new()
	_slot_spotlight.spot_range = 11.0
	_slot_spotlight.spot_angle = 38.0
	_slot_spotlight.light_energy = 2.2
	_slot_spotlight.shadow_enabled = true
	_slot_root.add_child(_slot_spotlight)
	_slot_spotlight.look_at_from_position(SLOT_POS + Vector3(0.0, 5.2, 3.6), SLOT_POS + Vector3(0.0, 2.2, 0.2), Vector3.UP)


func _create_single_slot_reel_3d() -> Node3D:
	var pivot := Node3D.new()

	var drum_mat := StandardMaterial3D.new()
	drum_mat.albedo_color = Color("#e9f0dc")
	drum_mat.roughness = 0.42
	drum_mat.metallic = 0.08

	var drum := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.84
	cyl.bottom_radius = 0.84
	cyl.height = 0.82
	cyl.radial_segments = 24
	drum.mesh = cyl
	drum.rotation.z = PI * 0.5
	drum.material_override = drum_mat
	pivot.add_child(drum)

	# Tempelkan 5 Simbol Relief 3D mengelilingi silinder setiap 72 derajat (TAU / 5)
	var radius := 0.86
	for sym_idx in range(5):
		var theta := float(sym_idx) * (TAU / 5.0)
		var holder := Node3D.new()
		holder.position = Vector3(0.0, sin(theta) * radius, cos(theta) * radius)
		holder.rotation.x = -theta
		pivot.add_child(holder)

		_populate_reel_symbol_3d(holder, sym_idx)

	return pivot


func _populate_reel_symbol_3d(holder: Node3D, sym_idx: int) -> void:
	# Pelat bingkai ikon
	var plate_mat := StandardMaterial3D.new()
	plate_mat.albedo_color = Color("#1d2b18")
	plate_mat.roughness = 0.55

	var plate := MeshInstance3D.new()
	var pbox := BoxMesh.new()
	pbox.size = Vector3(0.72, 0.72, 0.05)
	plate.mesh = pbox
	plate.material_override = plate_mat
	holder.add_child(plate)

	var caption := ""
	var cap_col := Color.WHITE

	match sym_idx:
		SlotSymbol.APPLE:
			caption = "APPLE"
			cap_col = Color("#8ce99a")
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#51cf66")
			mat.roughness = 0.25
			mat.emission_enabled = true
			mat.emission = Color("#2f9e44")
			mat.emission_energy_multiplier = 0.6
			var apple := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.20
			sp.height = 0.38
			apple.mesh = sp
			apple.material_override = mat
			apple.position = Vector3(0.0, 0.06, 0.12)
			holder.add_child(apple)

		SlotSymbol.MOUSE:
			caption = "MOUSE"
			cap_col = Color("#dee2e6")
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#ced4da")
			mat.metallic = 0.85
			mat.roughness = 0.2
			var head := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.17
			sp.height = 0.32
			head.mesh = sp
			head.material_override = mat
			head.position = Vector3(0.0, 0.04, 0.12)
			holder.add_child(head)
			var ear_sides: Array[float] = [-1.0, 1.0]
			for s: float in ear_sides:
				var ear := MeshInstance3D.new()
				var ec := CylinderMesh.new()
				ec.top_radius = 0.09
				ec.bottom_radius = 0.09
				ec.height = 0.04
				ear.mesh = ec
				ear.material_override = mat
				ear.rotation.x = PI * 0.5
				ear.position = Vector3(s * 0.14, 0.19, 0.10)
				holder.add_child(ear)

		SlotSymbol.CRYSTAL:
			caption = "GEM 10X"
			cap_col = Color("#66d9e8")
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#22b8cf")
			mat.metallic = 0.6
			mat.roughness = 0.12
			mat.emission_enabled = true
			mat.emission = Color("#15aabf")
			mat.emission_energy_multiplier = 0.9
			var gem := MeshInstance3D.new()
			var pr := PrismMesh.new()
			pr.size = Vector3(0.36, 0.36, 0.18)
			gem.mesh = pr
			gem.material_override = mat
			gem.position = Vector3(0.0, 0.07, 0.12)
			holder.add_child(gem)

		SlotSymbol.CROWN:
			caption = "25X"
			cap_col = Color("#ffe066")
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#ffd43b")
			mat.metallic = 0.95
			mat.roughness = 0.15
			mat.emission_enabled = true
			mat.emission = Color("#f08c00")
			mat.emission_energy_multiplier = 0.85
			var band := MeshInstance3D.new()
			var bb := BoxMesh.new()
			bb.size = Vector3(0.42, 0.12, 0.14)
			band.mesh = bb
			band.material_override = mat
			band.position = Vector3(0.0, -0.02, 0.12)
			holder.add_child(band)
			var crown_xs: Array[float] = [-0.14, 0.0, 0.14]
			for cx: float in crown_xs:
				var spike := MeshInstance3D.new()
				var sp_pr := PrismMesh.new()
				sp_pr.size = Vector3(0.13, 0.20, 0.12)
				spike.mesh = sp_pr
				spike.material_override = mat
				spike.position = Vector3(cx, 0.14, 0.12)
				holder.add_child(spike)

		SlotSymbol.SKULL:
			caption = "SKULL"
			cap_col = Color("#e599f7")
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#9c36b5")
			mat.roughness = 0.35
			mat.emission_enabled = true
			mat.emission = Color("#862e9c")
			mat.emission_energy_multiplier = 0.5
			var cranium := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.18
			sp.height = 0.34
			cranium.mesh = sp
			cranium.material_override = mat
			cranium.position = Vector3(0.0, 0.09, 0.12)
			holder.add_child(cranium)
			var jaw := MeshInstance3D.new()
			var jb := BoxMesh.new()
			jb.size = Vector3(0.20, 0.10, 0.14)
			jaw.mesh = jb
			jaw.material_override = mat
			jaw.position = Vector3(0.0, -0.06, 0.12)
			holder.add_child(jaw)

	var lbl := Label3D.new()
	lbl.text = caption
	lbl.font_size = 24
	lbl.outline_size = 8
	lbl.modulate = cap_col
	lbl.outline_modulate = Color("#080c06")
	lbl.position = Vector3(0.0, -0.24, 0.06)
	holder.add_child(lbl)


func _build_coin_flip_table_3d() -> void:
	_coin_table_root = Node3D.new()
	_coin_table_root.name = "CoinFlipTable3D"
	_coin_table_root.position = COIN_POS
	add_child(_coin_table_root)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color("#3d2514")
	wood_mat.roughness = 0.55

	var felt_mat := StandardMaterial3D.new()
	felt_mat.albedo_color = Color("#1b4d2e")
	felt_mat.roughness = 0.88

	# Kaki Pedestal Meja
	var leg := MeshInstance3D.new()
	var leg_cyl := CylinderMesh.new()
	leg_cyl.top_radius = 0.75
	leg_cyl.bottom_radius = 1.05
	leg_cyl.height = 0.92
	leg.mesh = leg_cyl
	leg.material_override = wood_mat
	leg.position = Vector3(0.0, 0.46, 0.0)
	_coin_table_root.add_child(leg)

	# Rim Bingkai Oktagonal Kayu
	var rim := MeshInstance3D.new()
	var rim_cyl := CylinderMesh.new()
	rim_cyl.top_radius = 2.75
	rim_cyl.bottom_radius = 2.65
	rim_cyl.height = 0.16
	rim_cyl.radial_segments = 8
	rim.mesh = rim_cyl
	rim.material_override = wood_mat
	rim.position = Vector3(0.0, 0.95, 0.0)
	_coin_table_root.add_child(rim)

	# Permukaan Beludru Hijau Oktagonal (Y permukaan atas = 1.04)
	var felt := MeshInstance3D.new()
	var felt_cyl := CylinderMesh.new()
	felt_cyl.top_radius = 2.52
	felt_cyl.bottom_radius = 2.52
	felt_cyl.height = 0.06
	felt_cyl.radial_segments = 8
	felt.mesh = felt_cyl
	felt.material_override = felt_mat
	felt.position = Vector3(0.0, 1.01, 0.0)
	_coin_table_root.add_child(felt)

	# Koin Medali 3D Tebal (Sisi Atas +Y = EMAS COBRA, Sisi Bawah -Y = PERAK SKULL)
	_flip_coin_pivot = Node3D.new()
	_flip_coin_pivot.name = "OuroborosMedalCoin3D"
	_flip_coin_pivot.position = Vector3(0.0, 1.12, 0.0)
	_coin_table_root.add_child(_flip_coin_pivot)

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#ffd43b")
	gold_mat.metallic = 0.94
	gold_mat.roughness = 0.15
	gold_mat.emission_enabled = true
	gold_mat.emission = Color("#e69900")
	gold_mat.emission_energy_multiplier = 0.35

	var silver_mat := StandardMaterial3D.new()
	silver_mat.albedo_color = Color("#adb5bd")
	silver_mat.metallic = 0.88
	silver_mat.roughness = 0.22

	var edge_rim := MeshInstance3D.new()
	var edge_cyl := CylinderMesh.new()
	edge_cyl.top_radius = 0.96
	edge_cyl.bottom_radius = 0.96
	edge_cyl.height = 0.14
	edge_cyl.radial_segments = 32
	edge_rim.mesh = edge_cyl
	edge_rim.material_override = gold_mat
	_flip_coin_pivot.add_child(edge_rim)

	# Lempeng & Relief Sisi Atas (+Y = EMAS)
	var gold_face := MeshInstance3D.new()
	var gf_cyl := CylinderMesh.new()
	gf_cyl.top_radius = 0.86
	gf_cyl.bottom_radius = 0.86
	gf_cyl.height = 0.02
	gold_face.mesh = gf_cyl
	gold_face.material_override = gold_mat
	gold_face.position = Vector3(0.0, 0.075, 0.0)
	_flip_coin_pivot.add_child(gold_face)

	var cobra_emblem := MeshInstance3D.new()
	var ce_box := PrismMesh.new()
	ce_box.size = Vector3(0.68, 0.06, 0.68)
	cobra_emblem.mesh = ce_box
	cobra_emblem.material_override = gold_mat
	cobra_emblem.position = Vector3(0.0, 0.10, 0.0)
	_flip_coin_pivot.add_child(cobra_emblem)

	# Lempeng & Relief Sisi Bawah (-Y = PERAK)
	var silver_face := MeshInstance3D.new()
	var sf_cyl := CylinderMesh.new()
	sf_cyl.top_radius = 0.86
	sf_cyl.bottom_radius = 0.86
	sf_cyl.height = 0.02
	silver_face.mesh = sf_cyl
	silver_face.material_override = silver_mat
	silver_face.position = Vector3(0.0, -0.075, 0.0)
	_flip_coin_pivot.add_child(silver_face)

	var cross_angles: Array[float] = [45.0, -45.0]
	for rot_y_deg: float in cross_angles:
		var cross_bar := MeshInstance3D.new()
		var cb_box := BoxMesh.new()
		cb_box.size = Vector3(0.88, 0.05, 0.16)
		cross_bar.mesh = cb_box
		cross_bar.material_override = silver_mat
		cross_bar.position = Vector3(0.0, -0.10, 0.0)
		cross_bar.rotation_degrees.y = rot_y_deg
		_flip_coin_pivot.add_child(cross_bar)

	# Kontainer Tumpukan Chip Pot di Atas Meja
	_pot_chips_root = Node3D.new()
	_pot_chips_root.name = "PotChipsStack3D"
	_pot_chips_root.position = Vector3(-1.55, 1.04, 0.95)
	_coin_table_root.add_child(_pot_chips_root)

	# Lampu Sorot Atas Meja Koin
	_coin_spotlight = SpotLight3D.new()
	_coin_spotlight.spot_range = 11.0
	_coin_spotlight.spot_angle = 36.0
	_coin_spotlight.light_energy = 2.4
	_coin_spotlight.light_color = Color("#fff4d6")
	_coin_spotlight.shadow_enabled = true
	_coin_table_root.add_child(_coin_spotlight)
	_coin_spotlight.look_at_from_position(COIN_POS + Vector3(0.0, 6.0, 1.8), COIN_POS + Vector3(0.0, 1.0, 0.0), Vector3.UP)


# ==========================================
# PEMBANGUNAN ANTARMUKA UI KASINO & MODAL ODDS
# ==========================================

func _build_casino_ui() -> void:
	var root := Control.new()
	root.name = "CasinoUIRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(root)

	# --- TOP BAR ---
	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 14.0
	top_panel.offset_top = 10.0
	top_panel.offset_right = -14.0
	top_panel.offset_bottom = 62.0
	top_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.11, 0.06, 0.92), Color("#ffd54f"), 2))
	root.add_child(top_panel)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 10)
	top_panel.add_child(top_hbox)

	var back_btn := _make_button("[ ◀ MENU UTAMA (ESC) ]", 13)
	back_btn.pressed.connect(_safe_exit_to_main_menu)
	top_hbox.add_child(back_btn)

	_balance_label = _make_label("🪙 SALDO: 100 KOIN", 18, Color("#ffd54f"))
	top_hbox.add_child(_balance_label)

	var sp_left := Control.new()
	sp_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(sp_left)

	_tab_slot_btn = _make_button("🎰 MEJA 1: VIPER SLOT 3D", 13)
	_tab_slot_btn.pressed.connect(func() -> void: _switch_station(Station.SLOT_MACHINE, false))
	top_hbox.add_child(_tab_slot_btn)

	_tab_coin_btn = _make_button("🪙 MEJA 2: KOIN DOUBLE-OR-NOTHING 3D", 13)
	_tab_coin_btn.pressed.connect(func() -> void: _switch_station(Station.COIN_FLIP, false))
	top_hbox.add_child(_tab_coin_btn)

	var sp_right := Control.new()
	sp_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(sp_right)

	var odds_btn := _make_button("[ 📊 PELUANG & PAYOUT ]", 13)
	odds_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_odds_modal.visible = true
	)
	top_hbox.add_child(odds_btn)

	_fs_btn = _make_button("[F] FULL", 12)
	_fs_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameManager.toggle_fullscreen()
	)
	top_hbox.add_child(_fs_btn)

	_mute_btn = _make_button("[M] SFX: ON", 12)
	_mute_btn.pressed.connect(func() -> void: GameManager.toggle_mute())
	top_hbox.add_child(_mute_btn)

	# --- PANEL BAWAH MEJA 1: SLOT 3D ---
	_slot_controls_panel = PanelContainer.new()
	_slot_controls_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_slot_controls_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_slot_controls_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_slot_controls_panel.offset_left = -390.0
	_slot_controls_panel.offset_right = 390.0
	_slot_controls_panel.offset_top = -152.0
	_slot_controls_panel.offset_bottom = -14.0
	_slot_controls_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.11, 0.06, 0.92), Color("#9eb382"), 2))
	root.add_child(_slot_controls_panel)

	var slot_vbox := VBoxContainer.new()
	slot_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_vbox.add_theme_constant_override("separation", 8)
	_slot_controls_panel.add_child(slot_vbox)

	_slot_status_label = _make_label("Pilih nominal taruhan lalu tekan [TARIK TUAS SLOT] atau [SPASI]!", 14, Color("#d8ebb8"))
	_slot_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot_vbox.add_child(_slot_status_label)

	var s_bet_row := HBoxContainer.new()
	s_bet_row.alignment = BoxContainer.ALIGNMENT_CENTER
	s_bet_row.add_theme_constant_override("separation", 8)
	slot_vbox.add_child(s_bet_row)

	s_bet_row.add_child(_make_label("TARUHAN:", 14, Color("#9eb382")))
	_slot_bet_buttons.clear()
	for i in range(BET_OPTIONS.size()):
		var b_val := BET_OPTIONS[i]
		var bb := _make_button("%d 🪙" % b_val, 13)
		var captured_i := i
		bb.pressed.connect(func() -> void:
			if _is_slot_spinning:
				return
			AudioManager.play_click()
			_slot_bet_idx = captured_i
			_refresh_all_ui()
		)
		s_bet_row.add_child(bb)
		_slot_bet_buttons.append(bb)

	_slot_spin_btn = _make_button("[ 🎰 TARIK TUAS SLOT — PUTAR SEKARANG (SPASI) ]", 16)
	_slot_spin_btn.custom_minimum_size = Vector2(460.0, 42.0)
	_slot_spin_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_slot_spin_btn.pressed.connect(_on_spin_slot_pressed)
	slot_vbox.add_child(_slot_spin_btn)

	# --- PANEL BAWAH MEJA 2: COIN FLIP 3D ---
	_coin_controls_panel = PanelContainer.new()
	_coin_controls_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_coin_controls_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_coin_controls_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_coin_controls_panel.offset_left = -420.0
	_coin_controls_panel.offset_right = 420.0
	_coin_controls_panel.offset_top = -172.0
	_coin_controls_panel.offset_bottom = -14.0
	_coin_controls_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.11, 0.06, 0.92), Color("#ffd54f"), 2))
	root.add_child(_coin_controls_panel)

	var coin_vbox := VBoxContainer.new()
	coin_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	coin_vbox.add_theme_constant_override("separation", 8)
	_coin_controls_panel.add_child(coin_vbox)

	_coin_status_label = _make_label("Pasang taruhan awal & tebak SISI EMAS atau SISI PERAK! (3% Peluang Koin Berdiri = 10x!)", 14, Color("#d8ebb8"))
	_coin_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coin_vbox.add_child(_coin_status_label)

	_coin_pot_badge_label = _make_label("POT DI MEJA SAAT INI: 0 🪙", 15, Color("#ffd54f"))
	_coin_pot_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coin_vbox.add_child(_coin_pot_badge_label)

	_coin_bet_row = HBoxContainer.new()
	_coin_bet_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_coin_bet_row.add_theme_constant_override("separation", 8)
	coin_vbox.add_child(_coin_bet_row)

	_coin_bet_row.add_child(_make_label("TARUHAN AWAL:", 14, Color("#9eb382")))
	_coin_bet_buttons.clear()
	for i in range(BET_OPTIONS.size()):
		var b_val := BET_OPTIONS[i]
		var cb := _make_button("%d 🪙" % b_val, 13)
		var captured_i := i
		cb.pressed.connect(func() -> void:
			if _is_coin_flipping or _coin_current_pot > 0:
				return
			AudioManager.play_click()
			_coin_bet_idx = captured_i
			_refresh_all_ui()
		)
		_coin_bet_row.add_child(cb)
		_coin_bet_buttons.append(cb)

	var action_row := HBoxContainer.new()
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.add_theme_constant_override("separation", 12)
	coin_vbox.add_child(action_row)

	_coin_guess_gold_btn = _make_button("👑 TEBAK SISI EMAS (2x)", 15)
	_coin_guess_gold_btn.custom_minimum_size = Vector2(235.0, 42.0)
	_coin_guess_gold_btn.pressed.connect(func() -> void: _on_coin_guess_pressed(true))
	action_row.add_child(_coin_guess_gold_btn)

	_coin_guess_silver_btn = _make_button("💀 TEBAK SISI PERAK (2x)", 15)
	_coin_guess_silver_btn.custom_minimum_size = Vector2(235.0, 42.0)
	_coin_guess_silver_btn.pressed.connect(func() -> void: _on_coin_guess_pressed(false))
	action_row.add_child(_coin_guess_silver_btn)

	_coin_cashout_btn = _make_button("💰 CAIRKAN POT KE DOMPET (SPASI)", 15)
	_coin_cashout_btn.custom_minimum_size = Vector2(270.0, 42.0)
	_coin_cashout_btn.pressed.connect(_on_cashout_pot_pressed)
	action_row.add_child(_coin_cashout_btn)

	# --- MODAL TRANSPARANSI PELUANG & PAYOUT ---
	_build_odds_transparency_modal(root)


func _build_odds_transparency_modal(root: Control) -> void:
	_odds_modal = ColorRect.new()
	_odds_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_odds_modal.color = Color(0.03, 0.05, 0.02, 0.78)
	_odds_modal.visible = false
	root.add_child(_odds_modal)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.custom_minimum_size = Vector2(680.0, 450.0)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.12, 0.06, 0.98), Color("#ffd54f"), 3))
	_odds_modal.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var title := _make_label("📊 TABEL TRANSPARANSI PELUANG & PEMBAYARAN (RNG MURNI)", 20, Color("#ffe066"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var info_txt := (
		"Seluruh permainan di Arcade Casino Lounge menggunakan RNG lokal murni & hanya memakai Snake Coins hasil bermain:\n\n" +
		"【 1. VIPER SLOT 3D — Bobot Per Roda Silinder 】\n" +
		"• Apel Hijau: 30%  |  Tikus Perak: 25%  |  Kristal Biru: 20%  |  Mahkota Emas: 10%  |  Tengkorak: 15%\n" +
		"• 3x Mahkota Emas (MEGA JACKPOT) = 25x Taruhan\n" +
		"• 3x Kristal Biru = 10x Taruhan   |   3x Tikus Perak = 5x Taruhan   |   3x Apel Hijau = 3x Taruhan\n" +
		"• 2x Simbol Kembar (Selain Tengkorak, dan <2 Tengkorak) = 1.2x Taruhan\n" +
		"• Kombinasi dengan 2+ Tengkorak atau tanpa pasangan = 0x (Hangus)\n\n" +
		"【 2. KOIN MELAMBUNG 3D — Double or Nothing 】\n" +
		"• Sisi Emas (Cobra): 48.5%   |   Sisi Perak (Skull): 48.5%\n" +
		"• KEAJAIBAN PINGGIRAN (Koin Berdiri Tegak 90°): 3.0% -> Menang Instan 10x Pot!\n" +
		"• Tebakan benar melipatgandakan Pot (2x -> 4x -> 8x -> 16x -> Maks 32x). Salah 1x membakar Pot jadi 0."
	)
	var body_lbl := _make_label(info_txt, 13, Color("#d8ebb8"))
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(body_lbl)

	var close_btn := _make_button("[ TUTUP INFO (SPASI / ESC) ]", 15)
	close_btn.custom_minimum_size = Vector2(280.0, 40.0)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_odds_modal.visible = false
	)
	vb.add_child(close_btn)


func _connect_signals() -> void:
	EconomyManager.coins_changed.connect(_on_economy_coins_changed)
	GameManager.fullscreen_toggled.connect(_on_fullscreen_changed)
	GameManager.mute_toggled.connect(_on_mute_changed)


func _on_economy_coins_changed(_bal: int, _d: int) -> void:
	_refresh_all_ui()


func _on_fullscreen_changed(_fs: bool) -> void:
	_refresh_all_ui()


func _on_mute_changed(_m: bool) -> void:
	_refresh_all_ui()


func _refresh_all_ui() -> void:
	var coins := EconomyManager.get_coins()
	if _balance_label != null:
		_balance_label.text = "🪙 SALDO: %d KOIN" % coins
	if _fs_btn != null:
		_fs_btn.text = "[F] WIN" if GameManager.is_fullscreen() else "[F] FULL"
	if _mute_btn != null:
		_mute_btn.text = "[M] SFX: OFF" if GameManager.is_muted() else "[M] SFX: ON"

	var on_slot := (current_station == Station.SLOT_MACHINE)
	_slot_controls_panel.visible = on_slot
	_coin_controls_panel.visible = not on_slot

	_highlight_button(_tab_slot_btn, on_slot, Color("#ffd54f"))
	_highlight_button(_tab_coin_btn, not on_slot, Color("#ffd54f"))

	# Highlight pilihan bet Slot
	for i in range(_slot_bet_buttons.size()):
		_highlight_button(_slot_bet_buttons[i], i == _slot_bet_idx, Color("#a9e378"))
		_slot_bet_buttons[i].disabled = _is_slot_spinning

	var slot_bet := BET_OPTIONS[_slot_bet_idx]
	_slot_spin_btn.disabled = _is_slot_spinning
	_slot_spin_btn.text = "[ 🎰 BERPUTAR... ]" if _is_slot_spinning else "[ 🎰 TARIK TUAS SLOT — TARUHAN %d 🪙 (SPASI) ]" % slot_bet

	# Update UI Meja Coin Flip
	var has_pot := (_coin_current_pot > 0)
	_coin_bet_row.visible = not has_pot
	for i in range(_coin_bet_buttons.size()):
		_highlight_button(_coin_bet_buttons[i], i == _coin_bet_idx, Color("#a9e378"))
		_coin_bet_buttons[i].disabled = _is_coin_flipping

	if has_pot:
		var next_mult := int(pow(2.0, float(_coin_streak + 1)))
		_coin_pot_badge_label.text = "🔥 STREAK %dx AKTIF — POT DI MEJA: %d 🪙 (GANDAKAN JADI %d 🪙 ATAU CAIRKAN!)" % [
			_coin_streak, _coin_current_pot, _coin_current_pot * 2
		]
		_coin_guess_gold_btn.text = "👑 GANDAKAN (%dx): EMAS" % next_mult
		_coin_guess_silver_btn.text = "💀 GANDAKAN (%dx): PERAK" % next_mult
		_coin_cashout_btn.visible = true
		_coin_cashout_btn.text = "💰 CAIRKAN +%d 🪙 (SPASI)" % _coin_current_pot
		_highlight_button(_coin_cashout_btn, true, Color("#ffd54f"))
	else:
		var c_bet := BET_OPTIONS[_coin_bet_idx]
		_coin_pot_badge_label.text = "TARUHAN SIAP DILEMPAR: %d 🪙  ->  MENANG JADI %d 🪙" % [c_bet, c_bet * 2]
		_coin_guess_gold_btn.text = "👑 TEBAK SISI EMAS (%d 🪙)" % c_bet
		_coin_guess_silver_btn.text = "💀 TEBAK SISI PERAK (%d 🪙)" % c_bet
		_coin_cashout_btn.visible = false

	_coin_guess_gold_btn.disabled = _is_coin_flipping
	_coin_guess_silver_btn.disabled = _is_coin_flipping
	_coin_cashout_btn.disabled = _is_coin_flipping


func _highlight_button(btn: Button, active: bool, active_border: Color) -> void:
	if btn == null:
		return
	if active:
		btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.24, 0.34, 0.16, 0.98), active_border, 2))
	else:
		btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.13, 0.19, 0.10, 0.90), Color("#5c7349"), 1))


func _make_panel_style(bg_col: Color, border_col: Color, border_w: int) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(border_w)
	st.set_corner_radius_all(6)
	st.content_margin_left = 12.0
	st.content_margin_right = 12.0
	st.content_margin_top = 7.0
	st.content_margin_bottom = 7.0
	return st


func _make_label(txt: String, sz: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	return lbl


func _make_button(txt: String, font_sz: int) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", Color("#e2f2c7"))
	btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.13, 0.19, 0.10, 0.90), Color("#5c7349"), 1))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.23, 0.34, 0.18, 0.97), Color("#c2db9e"), 1))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.10, 0.15, 0.08, 1.0), Color("#ffd54f"), 1))
	return btn
