extends Node3D
## MainMenu3D.gd
## Menu Utama Retro Snake 3D dengan latar belakang Diorama Arena 3D Live:
## - Kamera 3D mengorbit pusat arena 10 derajat/detik
## - Ular AI 3D mengejar apel secara otomatis di antara rintangan 3D
## - Pemilih Level dengan Strict Level Locking, efek shake & SFX locked buzz
## - Hub navigasi fitur siap sambung untuk Bagian 3, 4, dan 5.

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

# Referensi UI
var _fs_btn: Button
var _mute_btn: Button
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


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("move_left"):
		_change_selected_level(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_right"):
		_change_selected_level(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("confirm_action"):
		_attempt_start_selected_level()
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

	# Orbit Camera3D perlahan 10 derajat/detik mengelilingi diorama 3D
	_orbit_angle += deg_to_rad(ORBIT_SPEED_DEG) * delta
	var cam_x := sin(_orbit_angle) * ORBIT_RADIUS
	var cam_z := cos(_orbit_angle) * ORBIT_RADIUS
	orbit_camera.global_position = Vector3(cam_x, ORBIT_HEIGHT, cam_z)
	orbit_camera.look_at(Vector3(0.0, -0.8, 0.0), Vector3.UP)

	# Animasi putar apel demo 3D
	if _demo_apple != null and is_instance_valid(_demo_apple):
		_demo_apple.rotation.y += deg_to_rad(90.0) * delta
		var base_pos := GameManager.grid_to_world(_demo_food_pos, 0.44)
		_demo_apple.position = Vector3(base_pos.x, base_pos.y + sin(_anim_clock * 4.0) * 0.12, base_pos.z)

	# Efek denyut halus pada tombol Start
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


func _attempt_start_selected_level() -> void:
	var unlocked := SaveManager.get_unlocked_level()
	if selected_level > unlocked:
		_trigger_locked_feedback()
		return

	AudioManager.play_click()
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

	# Goyangkan kotak pemilih level secara horizontal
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


func _refresh_level_selector_ui() -> void:
	var cfg := GameManager.get_level_config(selected_level)
	var unlocked := SaveManager.get_unlocked_level()
	var is_open := (selected_level <= unlocked)

	var lv_name := str(cfg.get("name", "CLASSIC"))
	var speed_lbl := str(cfg.get("speed_label", "NORMAL"))
	var pts := int(cfg.get("apple_points", 10))
	var tgt := int(cfg.get("target_exp", 8))
	var target_txt := ("%d APEL" % tgt) if tgt > 0 else "ENDLESS ∞"

	_level_title_label.text = "LEVEL %d : %s" % [selected_level, lv_name]
	if is_open:
		_level_lock_badge.text = "🔓 TERBUKA — SIAP DIMAINKAN"
		_level_lock_badge.add_theme_color_override("font_color", Color("#a9e378"))
		_selector_card_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.14, 0.07, 0.90), Color("#9eb382"), 2))
		_start_btn.text = "[ ▶ MULAI BERMAIN — LEVEL %d (SPASI / ENTER) ]" % selected_level
	else:
		_level_lock_badge.text = "🔒 TERKUNCI (LULUSKAN LEVEL %d DULU)" % (selected_level - 1)
		_level_lock_badge.add_theme_color_override("font_color", Color("#ff8577"))
		_selector_card_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.15, 0.09, 0.08, 0.90), Color("#c95649"), 2))
		_start_btn.text = "[ 🔒 LEVEL %d MASIH TERKUNCI ]" % selected_level

	_level_detail_label.text = "%s  •  KECEPATAN: %s  •  APEL: +%d PTS  •  TARGET: %s" % [
		str(cfg.get("subtitle", "")),
		speed_lbl,
		pts,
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
# PEMBANGUNAN UI MAIN MENU DI ATAS DIORAMA 3D
# ==========================================

func _build_menu_ui() -> void:
	var root := Control.new()
	root.name = "MainMenuRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(root)

	# Vignette tipis agar teks menu kontras sementara diorama 3D tetap terlihat jernih
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.04, 0.07, 0.03, 0.36)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

	# --- TOP BAR (PLAYER ID + FULLSCREEN & SFX) ---
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 20.0
	top_bar.offset_top = 14.0
	top_bar.offset_right = -20.0
	top_bar.offset_bottom = 52.0
	top_bar.add_theme_constant_override("separation", 10)
	root.add_child(top_bar)

	var pid := str(SaveManager.data.get("player_profile", {}).get("player_id", "SNK-0000-0000"))
	var pid_badge := PanelContainer.new()
	pid_badge.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.12, 0.06, 0.86), Color("#5d7349"), 1))
	pid_badge.add_child(_make_label("ID: %s" % pid, 13, Color("#9eb382")))
	top_bar.add_child(pid_badge)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(top_spacer)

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

	# Header Title Card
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

	var hs_lbl := _make_label("★ HIGH SCORE : %04d ★" % SaveManager.get_high_score(), 18, Color("#ffd56b"))
	hs_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header_vbox.add_child(hs_lbl)

	# Level Selector Container (dibungkus Control agar shake horizontal mulus di dalam VBoxContainer)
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

	# Warning Banner (muncul saat mencoba main level terkunci)
	_warning_banner = PanelContainer.new()
	_warning_banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_warning_banner.add_theme_stylebox_override("panel", _make_panel_style(Color(0.32, 0.08, 0.07, 0.96), Color("#ff7b72"), 2))
	_warning_banner.visible = false
	center_vbox.add_child(_warning_banner)

	_warning_label = _make_label("🔒 LEVEL TERKUNCI!", 14, Color("#ffdcd9"))
	_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning_banner.add_child(_warning_label)

	# Tombol Utama Mulai Bermain
	_start_btn = _make_button("[ ▶ MULAI BERMAIN (SPASI / ENTER) ]", 18)
	_start_btn.custom_minimum_size = Vector2(520.0, 52.0)
	_start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_start_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.18, 0.29, 0.13, 0.96), Color("#b7d98e"), 2))
	_start_btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.26, 0.40, 0.19, 0.99), Color("#e2f7c3"), 2))
	_start_btn.pressed.connect(_attempt_start_selected_level)
	center_vbox.add_child(_start_btn)

	# --- BARIS HUB FITUR BAGIAN 3 - 5 ---
	var hub_hbox := HBoxContainer.new()
	hub_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hub_hbox.add_theme_constant_override("separation", 10)
	center_vbox.add_child(hub_hbox)

	var btn_casino := _make_button("🎰 TARUHAN & KASINO", 13)
	btn_casino.pressed.connect(func() -> void: _show_upcoming_feature_toast("Taruhan & Kasino 3D", 3))
	hub_hbox.add_child(btn_casino)

	var btn_gacha := _make_button("🔮 MESIN GACHA 3D", 13)
	btn_gacha.pressed.connect(func() -> void: _show_upcoming_feature_toast("Mesin Kapsul Gacha 3D", 4))
	hub_hbox.add_child(btn_gacha)

	var btn_locker := _make_button("🐍 KOLEKSI SKIN 3D", 13)
	btn_locker.pressed.connect(func() -> void: _show_upcoming_feature_toast("Podium Koleksi Skin 3D", 4))
	hub_hbox.add_child(btn_locker)

	var btn_trade := _make_button("🔄 TUKAR SKIN OFFLINE", 13)
	btn_trade.pressed.connect(func() -> void: _show_upcoming_feature_toast("Tukar Skin Offline Kriptografi", 5))
	hub_hbox.add_child(btn_trade)

	# Toast Info Fitur Mendatang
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
	footer_panel.offset_left = -410.0
	footer_panel.offset_right = 410.0
	footer_panel.offset_top = -54.0
	footer_panel.offset_bottom = -12.0
	footer_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.10, 0.05, 0.86), Color("#4f633e"), 1))
	root.add_child(footer_panel)

	var controls_lbl := _make_label(
		"GERAK: WASD / PANAH / SWIPE   |   PILIH LEVEL: [◀][▶] ATAU [1-2-3]   |   [C] KAMERA 3D   |   [P] PAUSE   |   [F] FULLSCREEN   |   [M] SFX",
		12,
		Color("#9eb382")
	)
	controls_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_panel.add_child(controls_lbl)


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
