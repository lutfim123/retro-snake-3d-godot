extends Node3D
## PlayArena3D.gd
## Scene utama permainan Snake 3D: membangun Diorama Papan Grid 3D (MultiMeshInstance3D),
## Dinding Pembatas Luar 3D, Pencahayaan PBR + Glow, Makanan Apel 3D, dan mengoordinasikan Snake3D & HUD.

const POINTS_PER_APPLE: int = 10

@onready var arena_camera: ArenaCamera3D = $ArenaCamera3D
@onready var snake_3d: Snake3D = $Snake3D
@onready var hud: PlayHUD = $HUD

var board_container: Node3D
var obstacles_container: Node3D
var food_apple_node: Node3D
var food_grid_pos: Vector2i = Vector2i(-1, -1)
var obstacle_cells: Array[Vector2i] = []

var _food_anim_time: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_setup_lighting_and_environment()
	_build_diorama_board_3d()
	_build_outer_walls_3d()
	_setup_food_apple_3d()
	_connect_signals()
	start_new_game()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("switch_camera"):
		arena_camera.cycle_preset()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_pause"):
		toggle_pause_game()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("confirm_action"):
		if snake_3d.is_dead():
			start_new_game()
			get_viewport().set_input_as_handled()
		elif snake_3d.is_paused():
			toggle_pause_game()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if food_apple_node != null and is_instance_valid(food_apple_node) and food_apple_node.visible:
		_food_anim_time += delta
		food_apple_node.rotation.y += deg_to_rad(90.0) * delta
		var base_world := GameManager.grid_to_world(food_grid_pos, 0.44)
		food_apple_node.position = Vector3(
			base_world.x,
			base_world.y + sin(_food_anim_time * 4.0) * 0.12,
			base_world.z
		)


func start_new_game() -> void:
	GameManager.reset_run_score()
	snake_3d.reset_snake(obstacle_cells)
	arena_camera.set_follow_target(snake_3d.get_head_visual_node())
	spawn_food_at_free_cell()
	hud.set_waiting_for_input(true)
	hud.hide_game_over()
	hud.set_paused_overlay(false)


func toggle_pause_game() -> void:
	if snake_3d.is_dead():
		return
	var next_paused: bool = not snake_3d.is_paused()
	snake_3d.set_paused_state(next_paused)
	hud.set_paused_overlay(next_paused)


func spawn_food_at_free_cell() -> void:
	var occupied: Dictionary = {}
	for seg: Vector2i in snake_3d.segments:
		occupied[seg] = true
	for obs: Vector2i in obstacle_cells:
		occupied[obs] = true

	var free_cells: Array[Vector2i] = []
	for x in range(GameManager.GRID_COLS):
		for z in range(GameManager.GRID_ROWS):
			var candidate := Vector2i(x, z)
			if not occupied.has(candidate):
				free_cells.append(candidate)

	if free_cells.is_empty():
		food_apple_node.visible = false
		return

	food_grid_pos = free_cells[_rng.randi_range(0, free_cells.size() - 1)]
	snake_3d.set_food_position(food_grid_pos)
	food_apple_node.visible = true
	food_apple_node.position = GameManager.grid_to_world(food_grid_pos, 0.44)
	# Efek pop-in kenyal 3D saat apel baru muncul
	food_apple_node.scale = Vector3(0.2, 0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(food_apple_node, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _connect_signals() -> void:
	snake_3d.started_moving.connect(_on_snake_started_moving)
	snake_3d.apple_eaten.connect(_on_snake_apple_eaten)
	snake_3d.crashed.connect(_on_snake_crashed)
	hud.restart_requested.connect(start_new_game)
	hud.pause_toggle_requested.connect(toggle_pause_game)
	hud.camera_switch_requested.connect(func() -> void: arena_camera.cycle_preset())
	GameManager.camera_mode_changed.emit(arena_camera.get_current_preset_name())


func _on_snake_started_moving() -> void:
	hud.set_waiting_for_input(false)


func _on_snake_apple_eaten(eaten_cell: Vector2i) -> void:
	var burst_pos := GameManager.grid_to_world(eaten_cell, 0.5)
	ProceduralMeshBuilder.spawn_burst_particles_3d(self, burst_pos, Color("#e84638"), 18)
	SaveManager.record_apple_eaten()
	GameManager.add_score(POINTS_PER_APPLE)
	arena_camera.set_follow_target(snake_3d.get_head_visual_node())
	spawn_food_at_free_cell()


func _on_snake_crashed(reason: String, crash_cell: Vector2i) -> void:
	var crash_world := GameManager.grid_to_world(crash_cell, 0.55)
	ProceduralMeshBuilder.spawn_burst_particles_3d(self, crash_world, Color("#9eb382"), 26)
	arena_camera.trigger_shake(0.48, 0.36)
	SaveManager.record_game_finished()
	hud.set_waiting_for_input(false)
	hud.show_game_over(
		reason,
		GameManager.current_score,
		SaveManager.get_high_score(),
		GameManager.is_new_high_score_in_run
	)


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

	# Cahaya matahari utama dengan bayangan 3D miring yang tegas
	var main_light := DirectionalLight3D.new()
	main_light.name = "MainSunLight3D"
	main_light.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	main_light.light_color = Color("#f6fae8")
	main_light.light_energy = 1.18
	main_light.shadow_enabled = true
	main_light.shadow_opacity = 0.72
	main_light.directional_shadow_max_distance = 65.0
	add_child(main_light)

	# Fill light lembut dari sisi berlawanan agar bidang samping kubus 3D bergradasi jelas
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

	# 1. Pelat dasar konsol luar (Baseboard Casing LCD Nokia 3D)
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

	# Undercarriage plinth agar siluet diorama tampak kokoh di ruang 3D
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

	# 2. Ubin lantai papan catur 3D (600 ubin hanya dalam 1 draw call via MultiMeshInstance3D)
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

	# Kontainer rintangan level (siap diisi pada Bagian 2)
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

	# Utara (-Z) & Selatan (+Z)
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

	# Barat (-X) & Timur (+X)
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

	# Empat Pilar Sudut 3D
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
