extends Node
## GameManager.gd
## Autoload singleton pengelola konstanta ruang Grid 3D, pemetaan input, skor & kontrol window global.

signal score_changed(new_score: int, high_score: int)
signal game_state_changed(new_state: String)
signal camera_mode_changed(mode_name: String)
signal mute_toggled(is_muted: bool)
signal fullscreen_toggled(is_fullscreen: bool)
signal rare_mouse_caught(level: int)

# Dimensi Arena Grid 3D (Sumbu X = Kolom, Sumbu Z = Baris)
const GRID_COLS: int = 30
const GRID_ROWS: int = 20
const CELL_SIZE: float = 1.0

# Vektor Arah Diskrit pada Bidang Grid (X, Z)
const DIR_UP := Vector2i(0, -1)
const DIR_DOWN := Vector2i(0, 1)
const DIR_LEFT := Vector2i(-1, 0)
const DIR_RIGHT := Vector2i(1, 0)

var current_level: int = 1
var current_score: int = 0
var is_new_high_score_in_run: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_input_actions()
	_apply_initial_settings()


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
				new_ev.keycode = key_code as Key
				InputMap.action_add_event(action_name, new_ev)


func _apply_initial_settings() -> void:
	var settings: Dictionary = SaveManager.data.get("settings", {})
	var muted := bool(settings.get("sfx_muted", false))
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)

	var want_fs := bool(settings.get("fullscreen", false))
	if want_fs:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_mute"):
		toggle_mute()
		get_viewport().set_input_as_handled()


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
