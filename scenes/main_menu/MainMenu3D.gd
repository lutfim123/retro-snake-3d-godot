extends Node3D
## MainMenu3D.gd
## Menu Utama Retro Snake 3D dengan latar belakang Diorama Arena 3D Live:
## - Kamera 3D mengorbit pusat arena 10 derajat/detik & Ular AI 3D mengejar apel
## - Pemilih Level dengan Strict Level Locking, efek shake & SFX locked buzz
## - Saldo Snake Coins Live, Modal Pemilihan Kontrak Pre-Run Wager (Reguler / Perunggu / Perak / Daredevil Slider)
## - Navigasi aktif ke Ruang 3D Arcade Casino Lounge (Bagian 3) serta hub Bagian 4-5.

const ORBIT_SPEED_DEG: float = 10.0
const ORBIT_RADIUS: float = 24.5
const ORBIT_HEIGHT: float = 18.8

@onready var orbit_camera: Camera3D = $OrbitCamera3D
@onready var demo_snake: Snake3D = $DemoSnake3D
@onready var ui_layer: CanvasLayer = $MenuUILayer

var selected_level: int = 1

var _board_container: Node3D
var _obstacles_container: Node3D
var _demo_apple: Node3D
var _demo_food_pos: Vector2i = Vector2i(18, 10)
var _demo_obstacles: Array[Vector2i] = []

var _orbit_angle: float = 0.35
var _anim_clock: float = 0.0
var _rng := RandomNumberGenerator.new()

# Referensi UI Utama
var _pid_badge_label: Label
var _coins_badge_label: Label
var _high_score_header_label: Label
var _fs_btn: Button
var _mute_btn: Button
var _settings_modal: Control
var _settings_pid_label: Label
var _settings_profile_btn: Button
var _settings_bgm_btn: Button
var _gfx_buttons: Dictionary = {}
var _selector_card: Control
var _selector_card_panel: PanelContainer
var _level_title_label: Label
var _level_lock_badge: Label
var _level_detail_label: Label
var _warning_banner: PanelContainer
var _warning_label: Label
var _start_btn: Button
var _toast_panel: PanelContainer
var _toast_label: Label

# Referensi Modal Pre-Run Wager
var _wager_modal: Control
var _selected_contract_id: String = "none"
var _daredevil_bet_amount: int = 300
var _contract_buttons: Dictionary = {}
var _daredevil_slider_row: HBoxContainer
var _daredevil_slider: HSlider
var _daredevil_info_label: Label
var _wager_summary_label: Label
var _wager_error_label: Label
var _wager_launch_btn: Button

var _warning_tween: Tween = null
var _shake_tween: Tween = null
var _toast_tween: Tween = null


func _ready() -> void:
	_rng.randomize()
	var unlocked := SaveManager.get_unlocked_level()
	selected_level = clampi(GameManager.menu_preselect_level, 1, unlocked)

	_setup_environment_3d()
	_build_diorama_board_3d()
	_build_outer_walls_3d()
	_setup_demo_apple_3d()
	_build_menu_ui()
	_connect_signals()

	_apply_preview_level_to_diorama(selected_level)
	_refresh_level_selector_ui()
	_refresh_coins_display()


func _unhandled_input(event: InputEvent) -> void:
	if _settings_modal != null and _settings_modal.visible:
		if event.is_action_pressed("toggle_pause"):
			AudioManager.play_click()
			_settings_modal.visible = false
			get_viewport().set_input_as_handled()
		return

	if _wager_modal != null and _wager_modal.visible:
		if event.is_action_pressed("toggle_pause"):
			AudioManager.play_click()
			_wager_modal.visible = false
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("confirm_action"):
			_confirm_wager_and_launch()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("move_left"):
		_change_selected_level(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_right"):
		_change_selected_level(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("confirm_action"):
		_attempt_open_wager_or_start()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			if kev.keycode == KEY_1 or kev.keycode == KEY_KP_1:
				_select_specific_level(1)
				get_viewport().set_input_as_handled()
			elif kev.keycode == KEY_2 or kev.keycode == KEY_KP_2:
				_select_specific_level(2)
				get_viewport().set_input_as_handled()
			elif kev.keycode == KEY_3 or kev.keycode == KEY_KP_3:
				_select_specific_level(3)
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_anim_clock += delta

	_orbit_angle += deg_to_rad(ORBIT_SPEED_DEG) * delta
	var cam_x := sin(_orbit_angle) * ORBIT_RADIUS
	var cam_z := cos(_orbit_angle) * ORBIT_RADIUS
	orbit_camera.global_position = Vector3(cam_x, ORBIT_HEIGHT, cam_z)
	orbit_camera.look_at(Vector3(0.0, -0.8, 0.0), Vector3.UP)

	if _demo_apple != null and is_instance_valid(_demo_apple):
		_demo_apple.rotation.y += deg_to_rad(90.0) * delta
		var base_pos := GameManager.grid_to_world(_demo_food_pos, 0.44)
		_demo_apple.position = Vector3(base_pos.x, base_pos.y + sin(_anim_clock * 4.0) * 0.12, base_pos.z)

	if _start_btn != null:
		var unlocked := selected_level <= SaveManager.get_unlocked_level()
		if unlocked:
			var a := 0.86 + 0.14 * sin(_anim_clock * 5.2)
			_start_btn.modulate = Color(1.0, 1.0, 1.0, a)
		else:
			_start_btn.modulate = Color(0.85, 0.75, 0.75, 0.92)


func _change_selected_level(step: int) -> void:
	AudioManager.play_click()
	var next_lv := selected_level + step
	if next_lv < 1:
		next_lv = 3
	elif next_lv > 3:
		next_lv = 1
	selected_level = next_lv
	_refresh_level_selector_ui()
	_apply_preview_level_to_diorama(selected_level)


func _select_specific_level(lv: int) -> void:
	selected_level = clampi(lv, 1, 3)
	_refresh_level_selector_ui()
	_apply_preview_level_to_diorama(selected_level)
	if selected_level > SaveManager.get_unlocked_level():
		_trigger_locked_feedback()
	else:
		AudioManager.play_click()


func _attempt_open_wager_or_start() -> void:
	var unlocked := SaveManager.get_unlocked_level()
	if selected_level > unlocked:
		_trigger_locked_feedback()
		return

	AudioManager.play_click()
	_open_pre_run_wager_modal()


func _open_pre_run_wager_modal() -> void:
	_selected_contract_id = "none"
	var coins := EconomyManager.get_coins()
	var max_bet := maxi(300, coins)
	_daredevil_slider.min_value = 300.0
	_daredevil_slider.max_value = float(max_bet)
	_daredevil_slider.step = 10.0
	_daredevil_bet_amount = 300
	_daredevil_slider.value = 300.0
	_wager_error_label.visible = false
	_refresh_wager_modal_ui()
	_wager_modal.visible = true


func _select_wager_contract(cid: String) -> void:
	AudioManager.play_click()
	_selected_contract_id = cid
	_wager_error_label.visible = false
	_refresh_wager_modal_ui()


func _refresh_wager_modal_ui() -> void:
	var coins := EconomyManager.get_coins()
	var daredevil_target := 20 if selected_level == 1 else 15

	# Perbarui tampilan tombol paket kontrak
	for cid_var in _contract_buttons.keys():
		var cid: String = str(cid_var)
		var btn: Button = _contract_buttons[cid] as Button
		var is_sel: bool = (cid == _selected_contract_id)
		var border_col: Color = Color("#ffd54f") if is_sel else Color("#5e754b")
		var bg_col: Color = Color(0.22, 0.31, 0.14, 0.98) if is_sel else Color(0.11, 0.16, 0.09, 0.92)
		btn.add_theme_stylebox_override("normal", _make_panel_style(bg_col, border_col, 2 if is_sel else 1))

	_daredevil_slider_row.visible = (_selected_contract_id == "daredevil")
	_daredevil_slider.editable = (coins >= 300)

	var spec := EconomyManager.build_contract_preview(_selected_contract_id, selected_level, _daredevil_bet_amount)
	var bet := int(spec.get("bet_amount", 0))
	var tgt := int(spec.get("target_apples", 0))
	var pay := int(spec.get("payout", 0))

	_daredevil_info_label.text = "Nominal Daredevil: %d 🪙  (Target %d Apel -> Menang %d 🪙)" % [
		_daredevil_bet_amount, daredevil_target, int(round(float(_daredevil_bet_amount) * 3.5))
	]

	if _selected_contract_id == "none":
		_wager_summary_label.text = "🛡️ MODE REGULER (0 🪙): Bermain tanpa risiko kehilangan koin. Tekan [SPASI] untuk langsung mulai!"
		_wager_summary_label.add_theme_color_override("font_color", Color("#a9e378"))
		_wager_launch_btn.text = "[ 🚀 MULAI MAIN TANPA TARUHAN (SPASI) ]"
	else:
		_wager_summary_label.text = "🔥 TARUHAN %d 🪙 (Saldo: %d 🪙)  •  SYARAT: Makan %d Apel dalam 1 nyawa  •  HADIAH: %d 🪙!" % [
			bet, coins, tgt, pay
		]
		var affordable := (coins >= bet)
		_wager_summary_label.add_theme_color_override("font_color", Color("#ffe066") if affordable else Color("#ff8577"))
		_wager_launch_btn.text = "[ 🔥 KUNCI TARUHAN %d 🪙 & MULAI MAIN (SPASI) ]" % bet


func _confirm_wager_and_launch() -> void:
	var spec := EconomyManager.build_contract_preview(_selected_contract_id, selected_level, _daredevil_bet_amount)
	var bet := int(spec.get("bet_amount", 0))
	if not EconomyManager.can_afford(bet):
		AudioManager.play_locked_buzz()
		_wager_error_label.text = "❌ SALDO KOIN KURANG! Kamu butuh %d 🪙 (Saldo saat ini: %d 🪙). Pilih paket lebih kecil atau Mode Reguler!" % [
			bet, EconomyManager.get_coins()
		]
		_wager_error_label.visible = true
		return

	if not EconomyManager.activate_pre_run_wager(_selected_contract_id, selected_level, _daredevil_bet_amount):
		AudioManager.play_locked_buzz()
		return

	if bet > 0:
		AudioManager.play_coin_pickup()
	else:
		AudioManager.play_click()

	_wager_modal.visible = false
	GameManager.start_game_at_level(selected_level)


func _trigger_locked_feedback() -> void:
	AudioManager.play_locked_buzz()
	var prev_required := maxi(1, selected_level - 1)
	_warning_label.text = "🔒 LEVEL %d TERKUNCI! SELESAIKAN LEVEL %d DULU!" % [selected_level, prev_required]
	_warning_banner.visible = true
	_warning_banner.modulate.a = 1.0

	if _warning_tween != null and _warning_tween.is_valid():
		_warning_tween.kill()
	_warning_tween = create_tween()
	_warning_tween.tween_interval(2.2)
	_warning_tween.tween_property(_warning_banner, "modulate:a", 0.0, 0.35)
	_warning_tween.tween_callback(func() -> void: _warning_banner.visible = false)

	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	_selector_card_panel.position.x = 0.0
	_shake_tween = create_tween()
	var offsets: Array[float] = [-12.0, 11.0, -8.0, 6.0, -3.0, 0.0]
	for off_x: float in offsets:
		_shake_tween.tween_property(_selector_card_panel, "position:x", off_x, 0.04)


func _show_upcoming_feature_toast(feature_title: String, target_part: int) -> void:
	AudioManager.play_click()
	_toast_label.text = "🚧 Fitur [%s] akan diaktifkan pada Bagian %d!" % [feature_title, target_part]
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0

	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.3)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(func() -> void: _toast_panel.visible = false)


func _refresh_coins_display() -> void:
	if _coins_badge_label != null:
		_coins_badge_label.text = "🪙 KOIN: %d" % EconomyManager.get_coins()


func _refresh_level_selector_ui() -> void:
	var cfg := GameManager.get_level_config(selected_level)
	var unlocked := SaveManager.get_unlocked_level()
	var is_open := (selected_level <= unlocked)

	var lv_name := str(cfg.get("name", "CLASSIC"))
	var speed_lbl := str(cfg.get("speed_label", "NORMAL"))
	var pts := int(cfg.get("apple_points", 10))
	var coin_per_apple := EconomyManager.get_apple_coin_reward(selected_level)
	var tgt := int(cfg.get("target_exp", 8))
	var target_txt := ("%d APEL" % tgt) if tgt > 0 else "ENDLESS ∞"

	_level_title_label.text = "LEVEL %d : %s" % [selected_level, lv_name]
	if is_open:
		_level_lock_badge.text = "🔓 TERBUKA — REWARD APEL: +%d PTS & +%d 🪙" % [pts, coin_per_apple]
		_level_lock_badge.add_theme_color_override("font_color", Color("#a9e378"))
		_selector_card_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.14, 0.07, 0.90), Color("#9eb382"), 2))
		_start_btn.text = "[ ▶ MULAI BERMAIN — LEVEL %d (SPASI / ENTER) ]" % selected_level
	else:
		_level_lock_badge.text = "🔒 TERKUNCI (LULUSKAN LEVEL %d DULU)" % (selected_level - 1)
		_level_lock_badge.add_theme_color_override("font_color", Color("#ff8577"))
		_selector_card_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.15, 0.09, 0.08, 0.90), Color("#c95649"), 2))
		_start_btn.text = "[ 🔒 LEVEL %d MASIH TERKUNCI ]" % selected_level

	_level_detail_label.text = "%s  •  KECEPATAN: %s  •  TARGET LULUS: %s" % [
		str(cfg.get("subtitle", "")),
		speed_lbl,
		target_txt
	]


# ==========================================
# DIORAMA BACKGROUND 3D & AI SNAKE
# ==========================================

func _apply_preview_level_to_diorama(level_num: int) -> void:
	for child in _obstacles_container.get_children():
		_obstacles_container.remove_child(child)
		child.queue_free()

	_demo_obstacles = GameManager.get_level_obstacles(level_num)
	var idx: int = 0
	for cell: Vector2i in _demo_obstacles:
		var is_mono := GameManager.is_center_monolith_cell(level_num, cell)
		var block := ProceduralMeshBuilder.build_obstacle_block_3d(is_mono)
		block.position = GameManager.grid_to_world(cell, -1.1)
		_obstacles_container.add_child(block)
		var tw := create_tween()
		tw.tween_property(block, "position:y", 0.0, 0.40).set_delay(minf(float(idx) * 0.007, 0.18)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		idx += 1

	demo_snake.is_ai_demo = true
	demo_snake.reset_snake(_demo_obstacles, 0.115)
	_spawn_demo_food()


func _spawn_demo_food() -> void:
	var occupied: Dictionary = {}
	for s: Vector2i in demo_snake.segments:
		occupied[s] = true
	for o: Vector2i in _demo_obstacles:
		occupied[o] = true

	var free_cells: Array[Vector2i] = []
	for x in range(GameManager.GRID_COLS):
		for z in range(GameManager.GRID_ROWS):
			var c := Vector2i(x, z)
			if not occupied.has(c):
				free_cells.append(c)

	if free_cells.is_empty():
		return
	_demo_food_pos = free_cells[_rng.randi_range(0, free_cells.size() - 1)]
	demo_snake.set_food_position(_demo_food_pos)
	_demo_apple.position = GameManager.grid_to_world(_demo_food_pos, 0.44)


func _connect_signals() -> void:
	demo_snake.apple_eaten.connect(func(eaten_cell: Vector2i) -> void:
		var wpos := GameManager.grid_to_world(eaten_cell, 0.5)
		ProceduralMeshBuilder.spawn_burst_particles_3d(self, wpos, Color("#e84638"), 14)
		_spawn_demo_food()
	)
	demo_snake.crashed.connect(func(_reason: String, crash_cell: Vector2i) -> void:
		var wpos := GameManager.grid_to_world(crash_cell, 0.5)
		ProceduralMeshBuilder.spawn_burst_particles_3d(self, wpos, Color("#9eb382"), 16)
		demo_snake.reset_snake(_demo_obstacles, 0.115)
		_spawn_demo_food()
	)

	GameManager.fullscreen_toggled.connect(_on_fullscreen_toggled)
	GameManager.mute_toggled.connect(_on_mute_toggled)
	GameManager.graphics_quality_changed.connect(func(_q: String) -> void: _refresh_settings_modal_ui())
	EconomyManager.coins_changed.connect(func(_bal: int, _d: int) -> void: _refresh_coins_display())
	SaveManager.profile_switched.connect(func(_slot: String) -> void: _on_profile_switched_refresh())


func _setup_environment_3d() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0c1109")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#879571")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_bloom = 0.15
	env.glow_hdr_threshold = 0.85
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -32.0, 0.0)
	sun.light_color = Color("#f6fae8")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.72
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-35.0, 148.0, 0.0)
	rim.light_color = Color("#9eb382")
	rim.light_energy = 0.26
	add_child(rim)


func _build_diorama_board_3d() -> void:
	_board_container = Node3D.new()
	_board_container.name = "MenuDioramaBoard3D"
	add_child(_board_container)

	var board_w := float(GameManager.GRID_COLS) * GameManager.CELL_SIZE
	var board_d := float(GameManager.GRID_ROWS) * GameManager.CELL_SIZE

	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color("#1a2414")
	base_mat.roughness = 0.75

	var baseboard := MeshInstance3D.new()
	var base_box := BoxMesh.new()
	base_box.size = Vector3(board_w + 3.0, 0.60, board_d + 3.0)
	baseboard.mesh = base_box
	baseboard.material_override = base_mat
	baseboard.position = Vector3(0.0, -0.38, 0.0)
	_board_container.add_child(baseboard)

	var tile_mat := StandardMaterial3D.new()
	tile_mat.vertex_color_use_as_albedo = true
	tile_mat.roughness = 0.68

	var tile_box := BoxMesh.new()
	tile_box.size = Vector3(0.94, 0.16, 0.94)
	tile_box.material = tile_mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = tile_box
	mm.instance_count = GameManager.GRID_COLS * GameManager.GRID_ROWS

	var col_a := Color("#879571")
	var col_b := Color("#7b8965")
	var idx := 0
	for x in range(GameManager.GRID_COLS):
		for z in range(GameManager.GRID_ROWS):
			var p := GameManager.grid_to_world(Vector2i(x, z), -0.08)
			mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, p))
			mm.set_instance_color(idx, col_a if ((x + z) % 2 == 0) else col_b)
			idx += 1

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	_board_container.add_child(mmi)

	_obstacles_container = Node3D.new()
	_obstacles_container.name = "PreviewObstacles3D"
	_board_container.add_child(_obstacles_container)


func _build_outer_walls_3d() -> void:
	var walls_root := Node3D.new()
	_board_container.add_child(walls_root)

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color("#1e2b17")
	wall_mat.roughness = 0.55

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color("#9eb382")
	trim_mat.emission_enabled = true
	trim_mat.emission = Color("#9eb382")
	trim_mat.emission_energy_multiplier = 0.45

	var half_w := float(GameManager.GRID_COLS) * 0.5
	var half_d := float(GameManager.GRID_ROWS) * 0.5

	var ns_list: Array[Vector3] = [Vector3(0.0, 0.55, -(half_d + 0.5)), Vector3(0.0, 0.55, (half_d + 0.5))]
	for pos: Vector3 in ns_list:
		var w := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(float(GameManager.GRID_COLS), 1.1, 1.0)
		w.mesh = b
		w.material_override = wall_mat
		w.position = pos
		walls_root.add_child(w)

		var t := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(float(GameManager.GRID_COLS), 0.08, 0.32)
		t.mesh = tb
		t.material_override = trim_mat
		t.position = Vector3(pos.x, 1.14, pos.z)
		walls_root.add_child(t)

	var ew_list: Array[Vector3] = [Vector3(-(half_w + 0.5), 0.55, 0.0), Vector3((half_w + 0.5), 0.55, 0.0)]
	for pos: Vector3 in ew_list:
		var w := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(1.0, 1.1, float(GameManager.GRID_ROWS))
		w.mesh = b
		w.material_override = wall_mat
		w.position = pos
		walls_root.add_child(w)

		var t := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.32, 0.08, float(GameManager.GRID_ROWS))
		t.mesh = tb
		t.material_override = trim_mat
		t.position = Vector3(pos.x, 1.14, pos.z)
		walls_root.add_child(t)


func _setup_demo_apple_3d() -> void:
	_demo_apple = ProceduralMeshBuilder.build_apple_3d()
	add_child(_demo_apple)


# ==========================================
# PEMBANGUNAN UI MAIN MENU & MODAL WAGER
# ==========================================

func _build_menu_ui() -> void:
	var root := Control.new()
	root.name = "MainMenuRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(root)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.04, 0.07, 0.03, 0.36)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

	# --- TOP BAR (PLAYER ID + SALDO KOIN + FULLSCREEN & SFX) ---
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 20.0
	top_bar.offset_top = 14.0
	top_bar.offset_right = -20.0
	top_bar.offset_bottom = 52.0
	top_bar.add_theme_constant_override("separation", 10)
	root.add_child(top_bar)

	var pid: String = SaveManager.get_player_id()
	var pid_badge := PanelContainer.new()
	pid_badge.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.12, 0.06, 0.88), Color("#5d7349"), 1))
	_pid_badge_label = _make_label("PROFIL %s | ID: %s" % [SaveManager.active_profile_slot, pid], 13, Color("#9eb382"))
	pid_badge.add_child(_pid_badge_label)
	top_bar.add_child(pid_badge)

	var coin_badge := PanelContainer.new()
	coin_badge.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.12, 0.04, 0.92), Color("#ffd54f"), 2))
	_coins_badge_label = _make_label("🪙 KOIN: %d" % EconomyManager.get_coins(), 15, Color("#ffd54f"))
	coin_badge.add_child(_coins_badge_label)
	top_bar.add_child(coin_badge)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(top_spacer)

	var settings_btn := _make_button("[ ⚙️ PENGATURAN ]", 13)
	settings_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_refresh_settings_modal_ui()
		_settings_modal.visible = true
	)
	top_bar.add_child(settings_btn)

	_fs_btn = _make_button("[F] FULLSCREEN" if not GameManager.is_fullscreen() else "[F] WINDOWED", 13)
	_fs_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameManager.toggle_fullscreen()
	)
	top_bar.add_child(_fs_btn)

	_mute_btn = _make_button("[M] SFX: OFF" if GameManager.is_muted() else "[M] SFX: ON", 13)
	_mute_btn.pressed.connect(func() -> void: GameManager.toggle_mute())
	top_bar.add_child(_mute_btn)

	# --- CENTER COLUMN ---
	var center_vbox := VBoxContainer.new()
	center_vbox.set_anchors_preset(Control.PRESET_CENTER)
	center_vbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	center_vbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	center_vbox.custom_minimum_size = Vector2(760.0, 520.0)
	center_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vbox.add_theme_constant_override("separation", 14)
	root.add_child(center_vbox)

	var header_panel := PanelContainer.new()
	header_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	header_panel.custom_minimum_size = Vector2(650.0, 0.0)
	header_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.11, 0.05, 0.88), Color("#9eb382"), 3))
	center_vbox.add_child(header_panel)

	var header_vbox := VBoxContainer.new()
	header_vbox.add_theme_constant_override("separation", 4)
	header_panel.add_child(header_vbox)

	var title_lbl := _make_label("RETRO SNAKE 3D", 40, Color("#d8ebb8"))
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_vbox.add_child(title_lbl)

	var sub_lbl := _make_label("3D ARCADE  •  HIGH-STAKES WAGER  •  PURE GACHA", 14, Color("#9eb382"))
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_vbox.add_child(sub_lbl)

	_high_score_header_label = _make_label("★ HIGH SCORE : %04d ★" % SaveManager.get_high_score(), 18, Color("#ffd56b"))
	_high_score_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_vbox.add_child(_high_score_header_label)

	_selector_card = Control.new()
	_selector_card.custom_minimum_size = Vector2(650.0, 118.0)
	_selector_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center_vbox.add_child(_selector_card)

	_selector_card_panel = PanelContainer.new()
	_selector_card_panel.size = Vector2(650.0, 118.0)
	_selector_card_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.14, 0.07, 0.90), Color("#9eb382"), 2))
	_selector_card.add_child(_selector_card_panel)

	var sel_hbox := HBoxContainer.new()
	sel_hbox.add_theme_constant_override("separation", 14)
	_selector_card_panel.add_child(sel_hbox)

	var prev_btn := _make_button("◀", 24)
	prev_btn.custom_minimum_size = Vector2(58.0, 84.0)
	prev_btn.pressed.connect(func() -> void: _change_selected_level(-1))
	sel_hbox.add_child(prev_btn)

	var sel_info_vbox := VBoxContainer.new()
	sel_info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel_info_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	sel_info_vbox.add_theme_constant_override("separation", 4)
	sel_hbox.add_child(sel_info_vbox)

	_level_title_label = _make_label("LEVEL 1 : CLASSIC", 24, Color("#e3f2c9"))
	_level_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sel_info_vbox.add_child(_level_title_label)

	_level_lock_badge = _make_label("🔓 TERBUKA — SIAP DIMAINKAN", 14, Color("#a9e378"))
	_level_lock_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sel_info_vbox.add_child(_level_lock_badge)

	_level_detail_label = _make_label("", 12, Color("#b6c99b"))
	_level_detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sel_info_vbox.add_child(_level_detail_label)

	var next_btn := _make_button("▶", 24)
	next_btn.custom_minimum_size = Vector2(58.0, 84.0)
	next_btn.pressed.connect(func() -> void: _change_selected_level(1))
	sel_hbox.add_child(next_btn)

	_warning_banner = PanelContainer.new()
	_warning_banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_warning_banner.add_theme_stylebox_override("panel", _make_panel_style(Color(0.32, 0.08, 0.07, 0.96), Color("#ff7b72"), 2))
	_warning_banner.visible = false
	center_vbox.add_child(_warning_banner)

	_warning_label = _make_label("🔒 LEVEL TERKUNCI!", 14, Color("#ffdcd9"))
	_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning_banner.add_child(_warning_label)

	_start_btn = _make_button("[ ▶ MULAI BERMAIN (SPASI / ENTER) ]", 18)
	_start_btn.custom_minimum_size = Vector2(520.0, 52.0)
	_start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_start_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.18, 0.29, 0.13, 0.96), Color("#b7d98e"), 2))
	_start_btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.26, 0.40, 0.19, 0.99), Color("#e2f7c3"), 2))
	_start_btn.pressed.connect(_attempt_open_wager_or_start)
	center_vbox.add_child(_start_btn)

	# --- BARIS HUB FITUR ---
	var hub_hbox := HBoxContainer.new()
	hub_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hub_hbox.add_theme_constant_override("separation", 10)
	center_vbox.add_child(hub_hbox)

	var btn_casino := _make_button("🎰 TARUHAN & KASINO 3D", 13)
	btn_casino.add_theme_stylebox_override("normal", _make_panel_style(Color(0.22, 0.17, 0.06, 0.95), Color("#ffd54f"), 2))
	btn_casino.add_theme_color_override("font_color", Color("#ffe066"))
	btn_casino.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameManager.go_to_casino_lounge()
	)
	hub_hbox.add_child(btn_casino)

	var btn_gacha := _make_button("🔮 MESIN GACHA 3D", 13)
	btn_gacha.add_theme_stylebox_override("normal", _make_panel_style(Color(0.20, 0.11, 0.28, 0.95), Color("#cc5de8"), 2))
	btn_gacha.add_theme_color_override("font_color", Color("#f3d9fa"))
	btn_gacha.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameManager.go_to_gacha_machine()
	)
	hub_hbox.add_child(btn_gacha)

	var btn_locker := _make_button("🐍 KOLEKSI SKIN 3D", 13)
	btn_locker.add_theme_stylebox_override("normal", _make_panel_style(Color(0.10, 0.18, 0.28, 0.95), Color("#74c0fc"), 2))
	btn_locker.add_theme_color_override("font_color", Color("#d0ebff"))
	btn_locker.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameManager.go_to_skin_locker()
	)
	hub_hbox.add_child(btn_locker)

	var btn_trade := _make_button("🔄 TUKAR SKIN OFFLINE 3D", 13)
	btn_trade.add_theme_stylebox_override("normal", _make_panel_style(Color(0.08, 0.20, 0.24, 0.95), Color("#63e6be"), 2))
	btn_trade.add_theme_color_override("font_color", Color("#c3fae8"))
	btn_trade.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameManager.go_to_offline_trade()
	)
	hub_hbox.add_child(btn_trade)

	_toast_panel = PanelContainer.new()
	_toast_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_toast_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.17, 0.22, 0.95), Color("#7cc7ff"), 2))
	_toast_panel.visible = false
	center_vbox.add_child(_toast_panel)

	_toast_label = _make_label("", 13, Color("#d9f0ff"))
	_toast_panel.add_child(_toast_label)

	# --- FOOTER PANDUAN KONTROL ---
	var footer_panel := PanelContainer.new()
	footer_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	footer_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	footer_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	footer_panel.offset_left = -420.0
	footer_panel.offset_right = 420.0
	footer_panel.offset_top = -54.0
	footer_panel.offset_bottom = -12.0
	footer_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.10, 0.05, 0.86), Color("#4f633e"), 1))
	root.add_child(footer_panel)

	var controls_lbl := _make_label(
		"GERAK: WASD / PANAH / SWIPE  |  PILIH LEVEL: [◀][▶] / [1-3]  |  [C] KAMERA 3D  |  [P] PAUSE  |  [F] FULLSCREEN  |  [M] SFX",
		12,
		Color("#9eb382")
	)
	controls_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_panel.add_child(controls_lbl)

	# --- MODAL PEMILIHAN PRE-RUN WAGER & PENGATURAN ---
	_build_pre_run_wager_modal(root)
	_build_settings_modal(root)


func _build_pre_run_wager_modal(root: Control) -> void:
	_wager_modal = ColorRect.new()
	_wager_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wager_modal.color = Color(0.03, 0.05, 0.02, 0.78)
	_wager_modal.visible = false
	root.add_child(_wager_modal)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.custom_minimum_size = Vector2(700.0, 440.0)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.11, 0.05, 0.98), Color("#ffd54f"), 3))
	_wager_modal.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var title := _make_label("🔥 PILIH MODE TARUHAN NYAWA (PRE-RUN WAGER)", 22, Color("#ffe066"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var sub := _make_label("Taruhkan Snake Coins sebelum mulai! Capai target apel dalam 1 nyawa untuk mencairkan Payout berkali lipat.", 13, Color("#b6c99b"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	var btn_none := _make_button("🛡️ MODE REGULER (Taruhan 0 🪙) — Tanpa Risiko, Semua Koin Apel Aman", 14)
	btn_none.custom_minimum_size = Vector2(630.0, 40.0)
	btn_none.pressed.connect(func() -> void: _select_wager_contract("none"))
	vb.add_child(btn_none)
	_contract_buttons["none"] = btn_none

	var btn_bronze := _make_button("🥉 KONTRAK PERUNGGU (Taruhan 50 🪙) — Makan 8 Apel -> Menang 120 🪙 (2.4x)", 14)
	btn_bronze.custom_minimum_size = Vector2(630.0, 40.0)
	btn_bronze.pressed.connect(func() -> void: _select_wager_contract("bronze"))
	vb.add_child(btn_bronze)
	_contract_buttons["bronze"] = btn_bronze

	var btn_silver := _make_button("🥈 KONTRAK PERAK (Taruhan 150 🪙) — Makan 14 Apel -> Menang 420 🪙 (2.8x)", 14)
	btn_silver.custom_minimum_size = Vector2(630.0, 40.0)
	btn_silver.pressed.connect(func() -> void: _select_wager_contract("silver"))
	vb.add_child(btn_silver)
	_contract_buttons["silver"] = btn_silver

	var btn_dare := _make_button("🥇 KONTRAK DAREDEVIL / ALL-IN (Min. 300 🪙) — Makan 15-20 Apel -> Menang 3.5x Lipat!", 14)
	btn_dare.custom_minimum_size = Vector2(630.0, 40.0)
	btn_dare.pressed.connect(func() -> void: _select_wager_contract("daredevil"))
	vb.add_child(btn_dare)
	_contract_buttons["daredevil"] = btn_dare

	_daredevil_slider_row = HBoxContainer.new()
	_daredevil_slider_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_daredevil_slider_row.add_theme_constant_override("separation", 10)
	_daredevil_slider_row.visible = false
	vb.add_child(_daredevil_slider_row)

	_daredevil_info_label = _make_label("Nominal Daredevil: 300 🪙", 13, Color("#ffd54f"))
	_daredevil_slider_row.add_child(_daredevil_info_label)

	_daredevil_slider = HSlider.new()
	_daredevil_slider.custom_minimum_size = Vector2(180.0, 24.0)
	_daredevil_slider.min_value = 300.0
	_daredevil_slider.max_value = 1000.0
	_daredevil_slider.step = 10.0
	_daredevil_slider.value_changed.connect(func(val: float) -> void:
		_daredevil_bet_amount = int(round(val))
		_refresh_wager_modal_ui()
	)
	_daredevil_slider_row.add_child(_daredevil_slider)

	var all_in_btn := _make_button("[ ALL-IN 100% ]", 12)
	all_in_btn.pressed.connect(func() -> void:
		var c := EconomyManager.get_coins()
		if c >= 300:
			AudioManager.play_click()
			_daredevil_bet_amount = c
			_daredevil_slider.value = float(c)
			_refresh_wager_modal_ui()
		else:
			AudioManager.play_locked_buzz()
	)
	_daredevil_slider_row.add_child(all_in_btn)

	_wager_summary_label = _make_label("", 14, Color("#a9e378"))
	_wager_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_wager_summary_label)

	_wager_error_label = _make_label("", 13, Color("#ff7b72"))
	_wager_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wager_error_label.visible = false
	vb.add_child(_wager_error_label)

	var bottom_btns := HBoxContainer.new()
	bottom_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_btns.add_theme_constant_override("separation", 14)
	vb.add_child(bottom_btns)

	_wager_launch_btn = _make_button("[ 🚀 MULAI MAIN TANPA TARUHAN (SPASI) ]", 15)
	_wager_launch_btn.custom_minimum_size = Vector2(390.0, 44.0)
	_wager_launch_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.18, 0.30, 0.13, 0.98), Color("#b7d98e"), 2))
	_wager_launch_btn.pressed.connect(_confirm_wager_and_launch)
	bottom_btns.add_child(_wager_launch_btn)

	var cancel_btn := _make_button("[ BATAL (ESC) ]", 14)
	cancel_btn.custom_minimum_size = Vector2(150.0, 44.0)
	cancel_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_wager_modal.visible = false
	)
	bottom_btns.add_child(cancel_btn)


func _build_settings_modal(root: Control) -> void:
	_settings_modal = ColorRect.new()
	_settings_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_modal.color = Color(0.03, 0.05, 0.02, 0.80)
	_settings_modal.visible = false
	root.add_child(_settings_modal)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.custom_minimum_size = Vector2(640.0, 420.0)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.11, 0.06, 0.98), Color("#9eb382"), 3))
	_settings_modal.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var title := _make_label("⚙️ PENGATURAN GRAFIS 3D, AUDIO & PROFIL LOKAL", 20, Color("#ffe066"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	# Kualitas Grafis 3D
	var gfx_row := HBoxContainer.new()
	gfx_row.alignment = BoxContainer.ALIGNMENT_CENTER
	gfx_row.add_theme_constant_override("separation", 10)
	vb.add_child(gfx_row)

	gfx_row.add_child(_make_label("KUALITAS GRAFIS 3D:", 14, Color("#d8ebb8")))
	var presets: Array[String] = ["low", "medium", "high"]
	var labels_map: Dictionary = {
		"low": "LOW (Ringan)",
		"medium": "MEDIUM (Standar)",
		"high": "HIGH (Shadow + Glow 4x)"
	}
	_gfx_buttons.clear()
	for q_key: String in presets:
		var qb := _make_button(str(labels_map[q_key]), 13)
		var captured_q: String = q_key
		qb.pressed.connect(func() -> void:
			AudioManager.play_click()
			GameManager.set_graphics_quality(captured_q, true)
			_refresh_settings_modal_ui()
		)
		gfx_row.add_child(qb)
		_gfx_buttons[q_key] = qb

	# Audio BGM & Fullscreen
	var aud_row := HBoxContainer.new()
	aud_row.alignment = BoxContainer.ALIGNMENT_CENTER
	aud_row.add_theme_constant_override("separation", 12)
	vb.add_child(aud_row)

	_settings_bgm_btn = _make_button("🎵 MUSIK BGM: ON", 13)
	_settings_bgm_btn.pressed.connect(func() -> void:
		AudioManager.toggle_bgm()
		AudioManager.play_click()
		_refresh_settings_modal_ui()
	)
	aud_row.add_child(_settings_bgm_btn)

	var sfx_set_btn := _make_button("🔊 TOGGLE SFX (M)", 13)
	sfx_set_btn.pressed.connect(func() -> void:
		GameManager.toggle_mute()
		_refresh_settings_modal_ui()
	)
	aud_row.add_child(sfx_set_btn)

	var fs_set_btn := _make_button("🖥️ TOGGLE FULLSCREEN (F)", 13)
	fs_set_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameManager.toggle_fullscreen()
		_refresh_settings_modal_ui()
	)
	aud_row.add_child(fs_set_btn)

	# Panel Profil & Mode Demo Presentasi Kuliah
	var prof_card := PanelContainer.new()
	prof_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.16, 0.10, 0.92), Color("#ffd43b"), 1))
	vb.add_child(prof_card)

	var prof_vb := VBoxContainer.new()
	prof_vb.add_theme_constant_override("separation", 8)
	prof_card.add_child(prof_vb)

	_settings_pid_label = _make_label("", 14, Color("#ffe066"))
	_settings_pid_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prof_vb.add_child(_settings_pid_label)

	var prof_btns := HBoxContainer.new()
	prof_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	prof_btns.add_theme_constant_override("separation", 10)
	prof_vb.add_child(prof_btns)

	var cp_id_btn := _make_button("[ 📋 SALIN PLAYER ID ]", 13)
	cp_id_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(SaveManager.get_player_id())
		AudioManager.play_coin_pickup()
	)
	prof_btns.add_child(cp_id_btn)

	_settings_profile_btn = _make_button("[ 👥 GANTI PROFIL LOKAL (A <-> B) ]", 13)
	_settings_profile_btn.pressed.connect(func() -> void:
		SaveManager.toggle_demo_profile_slot()
		AudioManager.play_coin_pickup()
		_refresh_settings_modal_ui()
	)
	prof_btns.add_child(_settings_profile_btn)

	var hint_cli := _make_label("Tip Presentasi 2 Jendela Offline: Jalankan .exe kedua dengan argumen --profile=B (Wi-Fi Mati / Airplane Mode).", 11, Color("#9eb382"))
	hint_cli.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prof_vb.add_child(hint_cli)

	var close_btn := _make_button("[ TUTUP PENGATURAN (ESC) ]", 14)
	close_btn.custom_minimum_size = Vector2(260.0, 42.0)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_settings_modal.visible = false
	)
	vb.add_child(close_btn)


func _refresh_settings_modal_ui() -> void:
	if _settings_modal == null:
		return
	var cur_q: String = GameManager.get_graphics_quality()
	for k_var in _gfx_buttons.keys():
		var k: String = str(k_var)
		var b: Button = _gfx_buttons[k] as Button
		var active: bool = (k == cur_q)
		var bc: Color = Color("#ffd43b") if active else Color("#5e754b")
		var bg: Color = Color(0.22, 0.32, 0.15, 0.98) if active else Color(0.12, 0.18, 0.10, 0.90)
		b.add_theme_stylebox_override("normal", _make_panel_style(bg, bc, 2 if active else 1))

	_settings_bgm_btn.text = "🎵 MUSIK BGM: OFF" if AudioManager.is_bgm_muted() else "🎵 MUSIK BGM: ON"
	var slot: String = SaveManager.active_profile_slot
	var other: String = "B" if slot == "A" else "A"
	_settings_pid_label.text = "👤 PROFIL AKTIF: PROFIL %s   •   PLAYER ID: %s" % [slot, SaveManager.get_player_id()]
	_settings_profile_btn.text = "[ 👥 GANTI KE PROFIL %s (MODE DEMO BARTER) ]" % other


func _on_profile_switched_refresh() -> void:
	selected_level = clampi(selected_level, 1, SaveManager.get_unlocked_level())
	if _pid_badge_label != null:
		_pid_badge_label.text = "PROFIL %s | ID: %s" % [SaveManager.active_profile_slot, SaveManager.get_player_id()]
	if _high_score_header_label != null:
		_high_score_header_label.text = "★ HIGH SCORE : %04d ★" % SaveManager.get_high_score()
	_refresh_coins_display()
	_refresh_level_selector_ui()
	_apply_preview_level_to_diorama(selected_level)


func _on_fullscreen_toggled(is_fs: bool) -> void:
	if _fs_btn != null:
		_fs_btn.text = "[F] WINDOWED" if is_fs else "[F] FULLSCREEN"


func _on_mute_toggled(muted: bool) -> void:
	if _mute_btn != null:
		_mute_btn.text = "[M] SFX: OFF" if muted else "[M] SFX: ON"


func _make_panel_style(bg_col: Color, border_col: Color, border_w: int) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(border_w)
	st.set_corner_radius_all(6)
	st.content_margin_left = 14.0
	st.content_margin_right = 14.0
	st.content_margin_top = 8.0
	st.content_margin_bottom = 8.0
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
	btn.add_theme_color_override("font_color", Color("#d8ebb8"))
	btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.14, 0.21, 0.11, 0.92), Color("#6a8255"), 1))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.23, 0.34, 0.18, 0.97), Color("#bdd69c"), 1))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.10, 0.16, 0.08, 1.0), Color("#d8ebb8"), 1))
	return btn
