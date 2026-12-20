extends Node
## GameManager.gd
## Autoload singleton pengelola konstanta ruang Grid 3D, konfigurasi 3 Level & Rintangan 3D,
## pemetaan input, skor kumulatif, navigasi scene, serta kontrol window global.

signal score_changed(new_score: int, high_score: int)
signal game_state_changed(new_state: String)
signal camera_mode_changed(mode_name: String)
signal mute_toggled(is_muted: bool)
signal fullscreen_toggled(is_fullscreen: bool)
signal rare_mouse_caught(level: int)
signal graphics_quality_changed(quality: String)

const MAIN_MENU_SCENE_PATH: String = "res://scenes/main_menu/MainMenu3D.tscn"
const PLAY_ARENA_SCENE_PATH: String = "res://scenes/gameplay/PlayArena3D.tscn"
const CASINO_LOUNGE_SCENE_PATH: String = "res://scenes/casino/CasinoLounge3D.tscn"
const GACHA_MACHINE_SCENE_PATH: String = "res://scenes/gacha/GachaMachine3D.tscn"
const SKIN_LOCKER_SCENE_PATH: String = "res://scenes/inventory_trade/SkinLocker3D.tscn"
const OFFLINE_TRADE_SCENE_PATH: String = "res://scenes/inventory_trade/OfflineTradeUI.tscn"

# Dimensi Arena Grid 3D (Sumbu X = Kolom 0..29, Sumbu Z = Baris 0..19)
const GRID_COLS: int = 30
const GRID_ROWS: int = 20
const CELL_SIZE: float = 1.0

# Posisi awal ular yang dijamin bebas rintangan di Level 1, 2, maupun 3
const SAFE_SPAWN_SEGMENTS: Array[Vector2i] = [
	Vector2i(10, 2),
	Vector2i(9, 2),
	Vector2i(8, 2)
]

# Vektor Arah Diskrit pada Bidang Grid (X, Z)
const DIR_UP := Vector2i(0, -1)
const DIR_DOWN := Vector2i(0, 1)
const DIR_LEFT := Vector2i(-1, 0)
const DIR_RIGHT := Vector2i(1, 0)

# Hadiah Event Tikus Langka
const RARE_MOUSE_BONUS_POINTS: int = 50
const RARE_MOUSE_BONUS_EXP: int = 2

var current_level: int = 1
var menu_preselect_level: int = 1
var current_score: int = 0
var is_new_high_score_in_run: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_input_actions()
	_apply_initial_settings()
	get_tree().node_added.connect(_on_scene_node_added_apply_graphics)


func _ensure_input_actions() -> void:
	var bindings := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"switch_camera": [KEY_C],
		"toggle_pause": [KEY_P, KEY_ESCAPE],
		"toggle_fullscreen": [KEY_F, KEY_F11],
		"toggle_mute": [KEY_M],
		"confirm_action": [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	}

	for action_name in bindings.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var existing_keys: Array[int] = []
		for ev in InputMap.action_get_events(action_name):
			if ev is InputEventKey:
				var kev := ev as InputEventKey
				if kev.keycode != 0:
					existing_keys.append(kev.keycode)
				if kev.physical_keycode != 0:
					existing_keys.append(kev.physical_keycode)
		for key_code in bindings[action_name]:
			if not existing_keys.has(key_code):
				var new_ev := InputEventKey.new()
				new_ev.keycode = int(key_code) as Key
				InputMap.action_add_event(action_name, new_ev)


func _apply_initial_settings() -> void:
	var settings: Dictionary = SaveManager.data.get("settings", {})
	var muted := bool(settings.get("sfx_muted", false))
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)

	var want_fs := bool(settings.get("fullscreen", false))
	if want_fs and OS.get_name() != "Android":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

	var default_q: String = "medium" if OS.get_name() == "Android" else "high"
	var gfx_q: String = str(settings.get("graphics_quality", default_q))
	set_graphics_quality(gfx_q, false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_mute"):
		toggle_mute()
		get_viewport().set_input_as_handled()


## Mengambil definisi konfigurasi Level 1 (CLASSIC), Level 2 (TUNNELS), atau Level 3 (LABYRINTH).
func get_level_config(level_num: int) -> Dictionary:
	var lv := clampi(level_num, 1, 3)
	match lv:
		1:
			return {
				"level": 1,
				"name": "CLASSIC",
				"subtitle": "Arena Terbuka Tanpa Rintangan",
				"speed_label": "NORMAL (150ms)",
				"base_tick_delay": 0.150,
				"min_tick_delay": 0.090,
				"speed_step": 0.003,
				"apple_points": 10,
				"target_exp": 8
			}
		2:
			return {
				"level": 2,
				"name": "TUNNELS",
				"subtitle": "4 Dinding Pembagi Lorong Sempit 3D",
				"speed_label": "CEPAT (115ms)",
				"base_tick_delay": 0.115,
				"min_tick_delay": 0.070,
				"speed_step": 0.003,
				"apple_points": 20,
				"target_exp": 10
			}
		3:
			return {
				"level": 3,
				"name": "LABYRINTH",
				"subtitle": "4 Siku Labirin 3D + Monolit Pusat",
				"speed_label": "EXPERT (85ms)",
				"base_tick_delay": 0.085,
				"min_tick_delay": 0.055,
				"speed_step": 0.0025,
				"apple_points": 30,
				"target_exp": 0 # 0 = Endless Master Mode
			}
	return {}


## Menghasilkan daftar koordinat petak rintangan 3D berdasarkan nomor level.
func get_level_obstacles(level_num: int) -> Array[Vector2i]:
	var obs: Array[Vector2i] = []
	var lv := clampi(level_num, 1, 3)

	if lv == 2:
		# Level 2 TUNNELS: Baris Z = 6 dan Z = 13, masing-masing X = 5..11 dan X = 18..24
		for z_row in [6, 13]:
			for x_left in range(5, 12):
				obs.append(Vector2i(x_left, z_row))
			for x_right in range(18, 25):
				obs.append(Vector2i(x_right, z_row))

	elif lv == 3:
		# Level 3 LABYRINTH: 4 Siku L-Shape simetris + Monolit Pusat 2x2 (14..15, 9..10)
		# Kiri-Atas
		for x in range(5, 11):
			obs.append(Vector2i(x, 4))
		for z in range(5, 9):
			obs.append(Vector2i(5, z))

		# Kanan-Atas
		for x in range(19, 25):
			obs.append(Vector2i(x, 4))
		for z in range(5, 9):
			obs.append(Vector2i(24, z))

		# Kiri-Bawah
		for x in range(5, 11):
			obs.append(Vector2i(x, 15))
		for z in range(11, 15):
			obs.append(Vector2i(5, z))

		# Kanan-Bawah
		for x in range(19, 25):
			obs.append(Vector2i(x, 15))
		for z in range(11, 15):
			obs.append(Vector2i(24, z))

		# Monolit Pusat 2x2
		for cx in [14, 15]:
			for cz in [9, 10]:
				obs.append(Vector2i(cx, cz))

	return obs


func is_center_monolith_cell(level_num: int, cell: Vector2i) -> bool:
	return level_num == 3 and (cell.x == 14 or cell.x == 15) and (cell.y == 9 or cell.y == 10)


func start_game_at_level(level_num: int) -> void:
	current_level = clampi(level_num, 1, SaveManager.get_unlocked_level())
	reset_run_score()
	get_tree().change_scene_to_file(PLAY_ARENA_SCENE_PATH)


func go_to_main_menu(select_level: int = -1) -> void:
	if select_level >= 1:
		menu_preselect_level = clampi(select_level, 1, SaveManager.get_unlocked_level())
	else:
		menu_preselect_level = clampi(current_level, 1, SaveManager.get_unlocked_level())
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)


func go_to_casino_lounge() -> void:
	get_tree().change_scene_to_file(CASINO_LOUNGE_SCENE_PATH)


func go_to_gacha_machine() -> void:
	get_tree().change_scene_to_file(GACHA_MACHINE_SCENE_PATH)


func go_to_skin_locker() -> void:
	get_tree().change_scene_to_file(SKIN_LOCKER_SCENE_PATH)


func go_to_offline_trade() -> void:
	get_tree().change_scene_to_file(OFFLINE_TRADE_SCENE_PATH)


func get_graphics_quality() -> String:
	return str(SaveManager.data.get("settings", {}).get("graphics_quality", "high")).to_lower()


func set_graphics_quality(preset: String, save_now: bool = true) -> void:
	var q: String = preset.to_lower()
	if q != "low" and q != "medium" and q != "high":
		q = "high"

	SaveManager.data["settings"]["graphics_quality"] = q
	if save_now:
		SaveManager.save_game()

	var vp := get_viewport()
	if vp != null:
		if OS.get_name() == "Android":
			vp.msaa_3d = Viewport.MSAA_2X if q == "high" else Viewport.MSAA_DISABLED
		else:
			match q:
				"low":
					vp.msaa_3d = Viewport.MSAA_DISABLED
				"medium":
					vp.msaa_3d = Viewport.MSAA_2X
				_:
					vp.msaa_3d = Viewport.MSAA_4X

	_apply_quality_to_tree_recursive(get_tree().root, q)
	graphics_quality_changed.emit(q)


func _on_scene_node_added_apply_graphics(n: Node) -> void:
	if n is WorldEnvironment or n is DirectionalLight3D or n is SpotLight3D:
		_apply_quality_to_single_node(n, get_graphics_quality())


func _apply_quality_to_tree_recursive(n: Node, q: String) -> void:
	if n == null:
		return
	_apply_quality_to_single_node(n, q)
	for c in n.get_children():
		_apply_quality_to_tree_recursive(c, q)


func _apply_quality_to_single_node(n: Node, q: String) -> void:
	if n is WorldEnvironment:
		var we := n as WorldEnvironment
		if we.environment != null:
			we.environment.glow_enabled = (q != "low")
			if q == "medium":
				we.environment.glow_intensity = 0.45
			elif q == "high":
				we.environment.glow_intensity = 0.70
	elif n is DirectionalLight3D:
		var dl := n as DirectionalLight3D
		if dl.name != "RimFillLight3D" and dl.light_energy > 0.6:
			dl.shadow_enabled = (q != "low")
	elif n is SpotLight3D:
		var sl := n as SpotLight3D
		sl.shadow_enabled = (q == "high")


## Mengonversi petak Grid (X, Z) menjadi posisi dunia 3D dengan pusat arena tepat di (0, y_pos, 0).
func grid_to_world(cell: Vector2i, y_pos: float = 0.5) -> Vector3:
	var world_x := (float(cell.x) - (float(GRID_COLS) * 0.5) + 0.5) * CELL_SIZE
	var world_z := (float(cell.y) - (float(GRID_ROWS) * 0.5) + 0.5) * CELL_SIZE
	return Vector3(world_x, y_pos, world_z)


func is_inside_grid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < GRID_COLS and cell.y >= 0 and cell.y < GRID_ROWS


## Menghitung rotasi Yaw (sumbu Y) untuk node 3D yang menghadap lokal -Z (Vector3.FORWARD).
func dir_to_yaw(dir: Vector2i) -> float:
	if dir == DIR_UP:
		return 0.0
	elif dir == DIR_DOWN:
		return PI
	elif dir == DIR_LEFT:
		return PI * 0.5
	elif dir == DIR_RIGHT:
		return -PI * 0.5
	return 0.0


func reset_run_score() -> void:
	current_score = 0
	is_new_high_score_in_run = false
	score_changed.emit(current_score, SaveManager.get_high_score())


func add_score(points: int) -> void:
	current_score += points
	if SaveManager.update_high_score(current_score, current_level):
		is_new_high_score_in_run = true
	score_changed.emit(current_score, SaveManager.get_high_score())


func notify_game_state(new_state: String) -> void:
	game_state_changed.emit(new_state)


func notify_camera_mode(mode_name: String) -> void:
	camera_mode_changed.emit(mode_name)


func notify_rare_mouse_caught(level: int) -> void:
	rare_mouse_caught.emit(level)


func is_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func toggle_fullscreen() -> void:
	var next_fs := not is_fullscreen()
	if next_fs:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	SaveManager.data["settings"]["fullscreen"] = next_fs
	SaveManager.save_game()
	fullscreen_toggled.emit(next_fs)


func is_muted() -> bool:
	return bool(SaveManager.data["settings"].get("sfx_muted", false))


func toggle_mute() -> void:
	var next_mute := not is_muted()
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, next_mute)
	SaveManager.data["settings"]["sfx_muted"] = next_mute
	SaveManager.save_game()
	mute_toggled.emit(next_mute)
	if not next_mute:
		AudioManager.play_click()
