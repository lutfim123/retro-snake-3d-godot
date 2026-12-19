extends Node3D
## PlayArena3D.gd
## Scene utama permainan Snake 3D: membangun Diorama Papan Grid 3D (MultiMeshInstance3D),
## Rintangan 3D untuk 3 Level (CLASSIC, TUNNELS, LABYRINTH) dengan animasi naik 3D,
## Speed Scaling, Target EXP Progress, Special Event Tikus Langka 3D (8s countdown), serta koordinasi HUD & Audio.

const MOUSE_DURATION_SEC: float = 8.0
const MOUSE_BLINK_THRESHOLD_SEC: float = 3.0
const MOUSE_SPAWN_MIN_SEC: float = 12.0
const MOUSE_SPAWN_MAX_SEC: float = 20.0
const MOUSE_MIN_MANHATTAN_DIST: int = 4

@onready var arena_camera: ArenaCamera3D = $ArenaCamera3D
@onready var snake_3d: Snake3D = $Snake3D
@onready var hud: PlayHUD = $HUD

var board_container: Node3D
var obstacles_container: Node3D
var food_apple_node: Node3D

var food_grid_pos: Vector2i = Vector2i(-1, -1)
var obstacle_cells: Array[Vector2i] = []

# Konfigurasi & Progresi Level Aktif
var level_cfg: Dictionary = {}
var current_exp: int = 0
var target_exp: int = 8
var apple_point_value: int = 10
var min_tick_delay: float = 0.090
var speed_step: float = 0.003

# Pelacak Ekonomi Sesi (Run)
var run_coins_earned: int = 0
var run_apples_eaten: int = 0

# State Special Event: Tikus Langka 3D
var rare_mouse_node: Node3D = null
var rare_mouse_body_pivot: Node3D = null
var rare_mouse_label_3d: Label3D = null
var rare_mouse_pos: Vector2i = Vector2i(-1, -1)
var rare_mouse_time_left: float = 0.0
var next_mouse_spawn_timer: float = 14.0

var _food_anim_time: float = 0.0
var _mouse_anim_time: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_setup_lighting_and_environment()
	_build_diorama_board_3d()
	_build_outer_walls_3d()
	_setup_food_apple_3d()
	_connect_signals()
	start_new_run(GameManager.current_level)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("switch_camera"):
		AudioManager.play_click()
		arena_camera.cycle_preset()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_pause"):
		if snake_3d.is_level_complete():
			_on_view_level_menu_after_clear()
		elif snake_3d.is_dead():
			AudioManager.play_click()
			EconomyManager.clear_wager()
			GameManager.go_to_main_menu(GameManager.current_level)
		else:
			toggle_pause_game()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("confirm_action"):
		if snake_3d.is_level_complete():
			_on_advance_next_level_requested()
			get_viewport().set_input_as_handled()
		elif snake_3d.is_dead():
			AudioManager.play_click()
			start_new_run(GameManager.current_level)
			get_viewport().set_input_as_handled()
		elif snake_3d.is_paused():
			toggle_pause_game()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_animate_food_apple(delta)
	_process_rare_mouse_event(delta)


## Memulai sesi permainan baru (skor & statistik sesi di-reset ke 0).
func start_new_run(level_num: int) -> void:
	GameManager.current_level = clampi(level_num, 1, SaveManager.get_unlocked_level())
	GameManager.reset_run_score()
	run_coins_earned = 0
	run_apples_eaten = 0
	hud.update_wager_banner(EconomyManager.active_wager)
	_load_stage(GameManager.current_level)


## Memuat konfigurasi stage tertentu (dipakai baik saat mulai baru maupun lanjut naik level dengan skor berlanjut).
func _load_stage(level_num: int) -> void:
	_clear_rare_mouse(false)
	level_cfg = GameManager.get_level_config(level_num)
	current_exp = 0
	target_exp = int(level_cfg.get("target_exp", 8))
	apple_point_value = int(level_cfg.get("apple_points", 10))
	min_tick_delay = float(level_cfg.get("min_tick_delay", 0.090))
	speed_step = float(level_cfg.get("speed_step", 0.003))
	var base_delay := float(level_cfg.get("base_tick_delay", 0.150))

	_rebuild_level_obstacles_3d(level_num)
	snake_3d.reset_snake(obstacle_cells, base_delay)
	snake_3d.set_mouse_position(Vector2i(-1, -1))
	arena_camera.set_follow_target(snake_3d.get_head_visual_node())

	next_mouse_spawn_timer = _rng.randf_range(MOUSE_SPAWN_MIN_SEC, MOUSE_SPAWN_MAX_SEC)
	spawn_food_at_free_cell()

	hud.configure_level_header(level_num, str(level_cfg.get("name", "CLASSIC")), current_exp, target_exp)
	hud.set_mouse_timer_indicator(false, 0.0)
	hud.set_waiting_for_input(true)
	hud.hide_game_over()
	hud.hide_level_complete()
	hud.set_paused_overlay(false)


func toggle_pause_game() -> void:
	if snake_3d.is_dead() or snake_3d.is_level_complete():
		return
	AudioManager.play_click()
	var next_paused: bool = not snake_3d.is_paused()
	snake_3d.set_paused_state(next_paused)
	hud.set_paused_overlay(next_paused)


func spawn_food_at_free_cell() -> void:
	var free_cells := _collect_free_cells(false)
	if free_cells.is_empty():
		food_apple_node.visible = false
		return

	food_grid_pos = free_cells[_rng.randi_range(0, free_cells.size() - 1)]
	snake_3d.set_food_position(food_grid_pos)
	food_apple_node.visible = true
	food_apple_node.position = GameManager.grid_to_world(food_grid_pos, 0.44)
	food_apple_node.scale = Vector3(0.2, 0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(food_apple_node, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _collect_free_cells(exclude_food: bool, min_dist_from_head: int = 0) -> Array[Vector2i]:
	var occupied: Dictionary = {}
	for seg: Vector2i in snake_3d.segments:
		occupied[seg] = true
	for obs: Vector2i in obstacle_cells:
		occupied[obs] = true
	if exclude_food and food_grid_pos.x >= 0:
		occupied[food_grid_pos] = true
	if rare_mouse_pos.x >= 0:
		occupied[rare_mouse_pos] = true

	var head_cell: Vector2i = snake_3d.segments[0] if not snake_3d.segments.is_empty() else Vector2i.ZERO
	var free_cells: Array[Vector2i] = []
	for x in range(GameManager.GRID_COLS):
		for z in range(GameManager.GRID_ROWS):
			var candidate := Vector2i(x, z)
			if occupied.has(candidate):
				continue
			if min_dist_from_head > 0:
				var manhattan := absi(candidate.x - head_cell.x) + absi(candidate.y - head_cell.y)
				if manhattan < min_dist_from_head:
					continue
			free_cells.append(candidate)
	return free_cells


func _rebuild_level_obstacles_3d(level_num: int) -> void:
	for child in obstacles_container.get_children():
		obstacles_container.remove_child(child)
		child.queue_free()

	obstacle_cells = GameManager.get_level_obstacles(level_num)
	var idx: int = 0
	for cell: Vector2i in obstacle_cells:
		var is_mono := GameManager.is_center_monolith_cell(level_num, cell)
		var block := ProceduralMeshBuilder.build_obstacle_block_3d(is_mono)
		var world_xz := GameManager.grid_to_world(cell, -1.15)
		block.position = world_xz
		obstacles_container.add_child(block)

		var tw := create_tween()
		var delay := minf(float(idx) * 0.008, 0.22)
		tw.tween_property(block, "position:y", 0.0, 0.45).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		idx += 1


func _connect_signals() -> void:
	snake_3d.started_moving.connect(_on_snake_started_moving)
	snake_3d.apple_eaten.connect(_on_snake_apple_eaten)
	snake_3d.mouse_eaten.connect(_on_snake_mouse_eaten)
	snake_3d.crashed.connect(_on_snake_crashed)

	hud.restart_requested.connect(func() -> void:
		AudioManager.play_click()
		start_new_run(GameManager.current_level)
	)
	hud.pause_toggle_requested.connect(toggle_pause_game)
	hud.camera_switch_requested.connect(func() -> void:
		AudioManager.play_click()
		arena_camera.cycle_preset()
	)
	hud.main_menu_requested.connect(func() -> void:
		AudioManager.play_click()
		EconomyManager.clear_wager()
		GameManager.go_to_main_menu(GameManager.current_level)
	)
	hud.next_level_requested.connect(_on_advance_next_level_requested)
	hud.level_menu_requested.connect(_on_view_level_menu_after_clear)
	hud.direction_injected.connect(func(dir_vec: Vector2i) -> void:
		snake_3d.inject_direction(dir_vec)
	)

	GameManager.notify_camera_mode(arena_camera.get_current_preset_name())


func _on_snake_started_moving() -> void:
	hud.set_waiting_for_input(false)


func _on_snake_apple_eaten(eaten_cell: Vector2i) -> void:
	AudioManager.play_eat_apple()
	run_apples_eaten += 1

	var lv := GameManager.current_level
	var apple_coins := EconomyManager.get_apple_coin_reward(lv)
	var streak_coins := 0
	if run_apples_eaten % 5 == 0:
		streak_coins = EconomyManager.get_streak_coin_reward(lv)

	var total_gain := apple_coins + streak_coins
	var should_save_checkpoint := (streak_coins > 0)
	EconomyManager.add_coins(total_gain, false, should_save_checkpoint)
	run_coins_earned += total_gain
	hud.flash_coin_gain(total_gain)

	var burst_pos := GameManager.grid_to_world(eaten_cell, 0.5)
	ProceduralMeshBuilder.spawn_burst_particles_3d(self, burst_pos, Color("#e84638"), 18)
	ProceduralMeshBuilder.spawn_floating_text_3d(
		self,
		burst_pos,
		"+%d PTS  +%d 🪙" % [apple_point_value, apple_coins],
		Color("#d4e6b5")
	)

	if streak_coins > 0:
		AudioManager.play_coin_pickup()
		ProceduralMeshBuilder.spawn_floating_text_3d(
			self,
			burst_pos + Vector3(0.0, 0.52, 0.0),
			"STREAK 5x! +%d 🪙" % streak_coins,
			Color("#ffd54f")
		)

	# Evaluasi Progres Kontrak Taruhan Pre-Run Wager
	var wager_payout := EconomyManager.record_wager_apple_progress()
	if wager_payout > 0:
		run_coins_earned += wager_payout
		AudioManager.play_jackpot_bell()
		arena_camera.trigger_shake(0.32, 0.28)
		ProceduralMeshBuilder.spawn_coin_shower_3d(self, burst_pos + Vector3(0.0, 0.35, 0.0), 30)
		ProceduralMeshBuilder.spawn_floating_text_3d(
			self,
			burst_pos + Vector3(0.0, 0.95, 0.0),
			"KONTRAK MENANG! +%d 🪙" % wager_payout,
			Color("#ffe066")
		)

	SaveManager.record_apple_eaten()
	GameManager.add_score(apple_point_value)

	# Speed Scaling halus seiring makan apel
	snake_3d.tick_delay = maxf(min_tick_delay, snake_3d.tick_delay - speed_step)
	arena_camera.set_follow_target(snake_3d.get_head_visual_node())

	_gain_level_exp(1)
	if not snake_3d.is_level_complete():
		spawn_food_at_free_cell()


func _on_snake_mouse_eaten(eaten_cell: Vector2i) -> void:
	AudioManager.play_mouse_fanfare()
	var mouse_coins := EconomyManager.get_rare_mouse_coin_reward(GameManager.current_level)
	EconomyManager.add_coins(mouse_coins, false, true)
	run_coins_earned += mouse_coins
	hud.flash_coin_gain(mouse_coins)

	var burst_pos := GameManager.grid_to_world(eaten_cell, 0.55)
	ProceduralMeshBuilder.spawn_coin_shower_3d(self, burst_pos, 26)
	ProceduralMeshBuilder.spawn_floating_text_3d(
		self,
		burst_pos,
		"+%d PTS! +%d EXP! +%d 🪙!" % [GameManager.RARE_MOUSE_BONUS_POINTS, GameManager.RARE_MOUSE_BONUS_EXP, mouse_coins],
		Color("#ffe066")
	)
	arena_camera.trigger_shake(0.24, 0.22)

	_clear_rare_mouse(false)
	SaveManager.record_mouse_caught()
	GameManager.add_score(GameManager.RARE_MOUSE_BONUS_POINTS)
	GameManager.notify_rare_mouse_caught(GameManager.current_level)

	_gain_level_exp(GameManager.RARE_MOUSE_BONUS_EXP)


func _gain_level_exp(amount: int) -> void:
	current_exp += amount
	hud.update_exp_progress(current_exp, target_exp)

	if target_exp > 0 and current_exp >= target_exp:
		_trigger_level_complete()


func _trigger_level_complete() -> void:
	snake_3d.set_level_complete_state()
	_clear_rare_mouse(false)
	AudioManager.play_level_up_jingle()

	# Partikel selebrasi 3D di tengah arena
	ProceduralMeshBuilder.spawn_burst_particles_3d(self, Vector3(-4.0, 1.2, 0.0), Color("#ffd54f"), 26)
	ProceduralMeshBuilder.spawn_burst_particles_3d(self, Vector3(0.0, 1.5, -1.0), Color("#9eb382"), 30)
	ProceduralMeshBuilder.spawn_burst_particles_3d(self, Vector3(4.0, 1.2, 0.0), Color("#63e6be"), 26)

	var clear_coins := EconomyManager.get_level_clear_coin_reward(GameManager.current_level)
	if clear_coins > 0:
		EconomyManager.add_coins(clear_coins, false, true)
		run_coins_earned += clear_coins
		hud.flash_coin_gain(clear_coins)

	var next_lv := mini(GameManager.current_level + 1, 3)
	SaveManager.unlock_level(next_lv)
	var next_cfg := GameManager.get_level_config(next_lv)
	hud.show_level_complete(
		GameManager.current_level,
		str(level_cfg.get("name", "CLASSIC")),
		next_lv,
		str(next_cfg.get("name", "TUNNELS")),
		GameManager.current_score,
		clear_coins
	)


func _on_advance_next_level_requested() -> void:
	AudioManager.play_click()
	var next_lv := clampi(GameManager.current_level + 1, 1, 3)
	GameManager.current_level = next_lv
	# Skor kumulatif berlanjut, ukuran ular di-reset ke 3 segmen & diam menunggu input
	_load_stage(next_lv)


func _on_view_level_menu_after_clear() -> void:
	AudioManager.play_click()
	EconomyManager.clear_wager()
	var newly_unlocked := clampi(GameManager.current_level + 1, 1, 3)
	GameManager.go_to_main_menu(newly_unlocked)


func _on_snake_crashed(reason: String, crash_cell: Vector2i) -> void:
	_clear_rare_mouse(false)
	AudioManager.play_crash_gameover()

	if GameManager.is_new_high_score_in_run and GameManager.current_score > 0:
		EconomyManager.add_coins(EconomyManager.NEW_HIGH_SCORE_BONUS_COINS, false, false)
		run_coins_earned += EconomyManager.NEW_HIGH_SCORE_BONUS_COINS

	var wager_report := EconomyManager.finalize_wager_on_game_over()
	if str(wager_report.get("status", "")) == "LOST":
		AudioManager.play_bet_lost()

	var crash_world := GameManager.grid_to_world(crash_cell, 0.55)
	ProceduralMeshBuilder.spawn_burst_particles_3d(self, crash_world, Color("#9eb382"), 26)
	arena_camera.trigger_shake(0.48, 0.36)
	SaveManager.record_game_finished()
	hud.set_waiting_for_input(false)
	hud.show_game_over(
		reason,
		GameManager.current_level,
		str(level_cfg.get("name", "CLASSIC")),
		GameManager.current_score,
		SaveManager.get_high_score(),
		GameManager.is_new_high_score_in_run,
		run_coins_earned,
		wager_report
	)


# ==========================================
# SPECIAL EVENT: TIKUS LANGKA 3D
# ==========================================

func _process_rare_mouse_event(delta: float) -> void:
	if not snake_3d.is_moving():
		return

	if rare_mouse_node == null:
		next_mouse_spawn_timer -= delta
		if next_mouse_spawn_timer <= 0.0:
			_spawn_rare_mouse_3d()
		return

	rare_mouse_time_left -= delta
	if rare_mouse_time_left <= 0.0:
		_clear_rare_mouse(true)
		return

	_mouse_anim_time += delta
	var base_pos := GameManager.grid_to_world(rare_mouse_pos, 0.34)
	rare_mouse_node.position = Vector3(
		base_pos.x,
		base_pos.y + absf(sin(_mouse_anim_time * 7.5)) * 0.18,
		base_pos.z
	)
	if rare_mouse_body_pivot != null:
		rare_mouse_body_pivot.rotation.y += deg_to_rad(190.0) * delta
		if rare_mouse_time_left <= MOUSE_BLINK_THRESHOLD_SEC:
			# Berkedip cepat 10 Hz pada 3 detik terakhir sebelum kabur
			var blink_on := (int(floor(rare_mouse_time_left * 20.0)) % 2) == 0
			rare_mouse_body_pivot.visible = blink_on
		else:
			rare_mouse_body_pivot.visible = true

	if rare_mouse_label_3d != null:
		rare_mouse_label_3d.text = "%.1fs" % maxf(0.0, rare_mouse_time_left)
		rare_mouse_label_3d.modulate = Color("#ff6b6b") if rare_mouse_time_left <= MOUSE_BLINK_THRESHOLD_SEC else Color("#ffe478")

	hud.set_mouse_timer_indicator(true, rare_mouse_time_left)


func _spawn_rare_mouse_3d() -> void:
	var candidates := _collect_free_cells(true, MOUSE_MIN_MANHATTAN_DIST)
	if candidates.is_empty():
		next_mouse_spawn_timer = 4.0
		return

	rare_mouse_pos = candidates[_rng.randi_range(0, candidates.size() - 1)]
	rare_mouse_time_left = MOUSE_DURATION_SEC
	_mouse_anim_time = 0.0

	rare_mouse_node = ProceduralMeshBuilder.build_rare_mouse_3d()
	rare_mouse_node.position = GameManager.grid_to_world(rare_mouse_pos, 0.34)
	add_child(rare_mouse_node)

	rare_mouse_body_pivot = rare_mouse_node.get_node_or_null("MouseBodyPivot") as Node3D
	rare_mouse_label_3d = rare_mouse_node.get_node_or_null("CountdownLabel3D") as Label3D

	rare_mouse_node.scale = Vector3(0.1, 0.1, 0.1)
	var tw := create_tween()
	tw.tween_property(rare_mouse_node, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	snake_3d.set_mouse_position(rare_mouse_pos)
	AudioManager.play_mouse_spawn()
	hud.set_mouse_timer_indicator(true, rare_mouse_time_left)


func _clear_rare_mouse(escaped_with_smoke: bool) -> void:
	if escaped_with_smoke and rare_mouse_pos.x >= 0:
		var escape_pos := GameManager.grid_to_world(rare_mouse_pos, 0.45)
		ProceduralMeshBuilder.spawn_smoke_poof_3d(self, escape_pos)
		ProceduralMeshBuilder.spawn_floating_text_3d(self, escape_pos, "KABUR!", Color("#c2cfc0"))
		AudioManager.play_mouse_escape()

	if rare_mouse_node != null and is_instance_valid(rare_mouse_node):
		rare_mouse_node.queue_free()

	rare_mouse_node = null
	rare_mouse_body_pivot = null
	rare_mouse_label_3d = null
	rare_mouse_pos = Vector2i(-1, -1)
	rare_mouse_time_left = 0.0
	snake_3d.set_mouse_position(Vector2i(-1, -1))
	next_mouse_spawn_timer = _rng.randf_range(MOUSE_SPAWN_MIN_SEC, MOUSE_SPAWN_MAX_SEC)
	if hud != null:
		hud.set_mouse_timer_indicator(false, 0.0)


func _animate_food_apple(delta: float) -> void:
	if food_apple_node != null and is_instance_valid(food_apple_node) and food_apple_node.visible:
		_food_anim_time += delta
		food_apple_node.rotation.y += deg_to_rad(90.0) * delta
		var base_world := GameManager.grid_to_world(food_grid_pos, 0.44)
		food_apple_node.position = Vector3(
			base_world.x,
			base_world.y + sin(_food_anim_time * 4.0) * 0.12,
			base_world.z
		)


# ==========================================
# PEMBANGUNAN DIORAMA PAPAN & PENCAHAYAAN 3D
# ==========================================

func _setup_lighting_and_environment() -> void:
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0e140b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#879571")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 0.85
	world_env.environment = env
	add_child(world_env)

	var main_light := DirectionalLight3D.new()
	main_light.name = "MainSunLight3D"
	main_light.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	main_light.light_color = Color("#f6fae8")
	main_light.light_energy = 1.18
	main_light.shadow_enabled = true
	main_light.shadow_opacity = 0.72
	main_light.directional_shadow_max_distance = 65.0
	add_child(main_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.name = "RimFillLight3D"
	fill_light.rotation_degrees = Vector3(-38.0, 145.0, 0.0)
	fill_light.light_color = Color("#9eb382")
	fill_light.light_energy = 0.28
	fill_light.shadow_enabled = false
	add_child(fill_light)


func _build_diorama_board_3d() -> void:
	board_container = Node3D.new()
	board_container.name = "DioramaBoard3D"
	add_child(board_container)

	var board_width := float(GameManager.GRID_COLS) * GameManager.CELL_SIZE
	var board_depth := float(GameManager.GRID_ROWS) * GameManager.CELL_SIZE

	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color("#1a2414")
	base_mat.roughness = 0.72
	base_mat.metallic = 0.08

	var baseboard := MeshInstance3D.new()
	baseboard.name = "ConsoleBaseboard3D"
	var base_box := BoxMesh.new()
	base_box.size = Vector3(board_width + 3.0, 0.60, board_depth + 3.0)
	baseboard.mesh = base_box
	baseboard.material_override = base_mat
	baseboard.position = Vector3(0.0, -0.38, 0.0)
	board_container.add_child(baseboard)

	var lower_mat := StandardMaterial3D.new()
	lower_mat.albedo_color = Color("#10170c")
	lower_mat.roughness = 0.85

	var plinth := MeshInstance3D.new()
	var plinth_box := BoxMesh.new()
	plinth_box.size = Vector3(board_width + 3.8, 0.36, board_depth + 3.8)
	plinth.mesh = plinth_box
	plinth.material_override = lower_mat
	plinth.position = Vector3(0.0, -0.75, 0.0)
	board_container.add_child(plinth)

	var tile_mat := StandardMaterial3D.new()
	tile_mat.vertex_color_use_as_albedo = true
	tile_mat.roughness = 0.65
	tile_mat.metallic = 0.04

	var tile_box := BoxMesh.new()
	tile_box.size = Vector3(0.94, 0.16, 0.94)
	tile_box.material = tile_mat

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = tile_box
	multimesh.instance_count = GameManager.GRID_COLS * GameManager.GRID_ROWS

	var color_even := Color("#879571")
	var color_odd := Color("#7b8965")

	var idx: int = 0
	for x in range(GameManager.GRID_COLS):
		for z in range(GameManager.GRID_ROWS):
			var pos := GameManager.grid_to_world(Vector2i(x, z), -0.08)
			multimesh.set_instance_transform(idx, Transform3D(Basis.IDENTITY, pos))
			var tile_col := color_even if ((x + z) % 2 == 0) else color_odd
			multimesh.set_instance_color(idx, tile_col)
			idx += 1

	var tiles_instance := MultiMeshInstance3D.new()
	tiles_instance.name = "GridTilesMultiMesh3D"
	tiles_instance.multimesh = multimesh
	board_container.add_child(tiles_instance)

	obstacles_container = Node3D.new()
	obstacles_container.name = "ObstaclesContainer3D"
	board_container.add_child(obstacles_container)


func _build_outer_walls_3d() -> void:
	var walls_root := Node3D.new()
	walls_root.name = "OuterWalls3D"
	board_container.add_child(walls_root)

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color("#1e2b17")
	wall_mat.roughness = 0.55
	wall_mat.metallic = 0.15

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color("#9eb382")
	trim_mat.roughness = 0.35
	trim_mat.emission_enabled = true
	trim_mat.emission = Color("#9eb382")
	trim_mat.emission_energy_multiplier = 0.45

	var half_w := float(GameManager.GRID_COLS) * GameManager.CELL_SIZE * 0.5
	var half_d := float(GameManager.GRID_ROWS) * GameManager.CELL_SIZE * 0.5
	var wall_h := 1.10
	var wall_y := wall_h * 0.5

	var ns_configs: Array[Vector3] = [
		Vector3(0.0, wall_y, -(half_d + 0.5)),
		Vector3(0.0, wall_y, (half_d + 0.5))
	]
	for pos: Vector3 in ns_configs:
		var wall := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(float(GameManager.GRID_COLS), wall_h, 1.0)
		wall.mesh = box
		wall.material_override = wall_mat
		wall.position = pos
		walls_root.add_child(wall)

		var trim := MeshInstance3D.new()
		var trim_box := BoxMesh.new()
		trim_box.size = Vector3(float(GameManager.GRID_COLS), 0.08, 0.32)
		trim.mesh = trim_box
		trim.material_override = trim_mat
		trim.position = Vector3(pos.x, wall_h + 0.04, pos.z)
		walls_root.add_child(trim)

	var ew_configs: Array[Vector3] = [
		Vector3(-(half_w + 0.5), wall_y, 0.0),
		Vector3((half_w + 0.5), wall_y, 0.0)
	]
	for pos: Vector3 in ew_configs:
		var wall := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.0, wall_h, float(GameManager.GRID_ROWS))
		wall.mesh = box
		wall.material_override = wall_mat
		wall.position = pos
		walls_root.add_child(wall)

		var trim := MeshInstance3D.new()
		var trim_box := BoxMesh.new()
		trim_box.size = Vector3(0.32, 0.08, float(GameManager.GRID_ROWS))
		trim.mesh = trim_box
		trim.material_override = trim_mat
		trim.position = Vector3(pos.x, wall_h + 0.04, pos.z)
		walls_root.add_child(trim)

	var corner_coords: Array[Vector3] = [
		Vector3(-(half_w + 0.5), 0.625, -(half_d + 0.5)),
		Vector3((half_w + 0.5), 0.625, -(half_d + 0.5)),
		Vector3(-(half_w + 0.5), 0.625, (half_d + 0.5)),
		Vector3((half_w + 0.5), 0.625, (half_d + 0.5))
	]
	for c_pos: Vector3 in corner_coords:
		var pillar := MeshInstance3D.new()
		var p_box := BoxMesh.new()
		p_box.size = Vector3(1.08, 1.25, 1.08)
		pillar.mesh = p_box
		pillar.material_override = wall_mat
		pillar.position = c_pos
		walls_root.add_child(pillar)

		var cap := MeshInstance3D.new()
		var cap_box := BoxMesh.new()
		cap_box.size = Vector3(0.52, 0.10, 0.52)
		cap.mesh = cap_box
		cap.material_override = trim_mat
		cap.position = Vector3(c_pos.x, 1.28, c_pos.z)
		walls_root.add_child(cap)


func _setup_food_apple_3d() -> void:
	food_apple_node = ProceduralMeshBuilder.build_apple_3d()
	add_child(food_apple_node)
