class_name Snake3D
extends Node3D
## Snake3D.gd
## Mengelola state machine ular, logika Array[Vector2i] berbasis tick diskrit,
## antrean input (Direction Queue), interpolasi visual 3D (lerp & slerp), serta hook visual skin 3D.

signal started_moving
signal apple_eaten(cell: Vector2i)
signal crashed(reason: String, crash_cell: Vector2i)

enum SnakeState {
	WAITING_FOR_INPUT,
	MOVING,
	DEAD,
	PAUSED
}

const DEFAULT_TICK_DELAY: float = 0.15
const MAX_DIR_QUEUE: int = 2
const HEAD_Y_HEIGHT: float = 0.36
const BODY_Y_HEIGHT: float = 0.33

var state: int = SnakeState.WAITING_FOR_INPUT
var tick_delay: float = DEFAULT_TICK_DELAY
var tick_accumulator: float = 0.0

var segments: Array[Vector2i] = []
var prev_segments: Array[Vector2i] = []
var current_dir: Vector2i = GameManager.DIR_RIGHT
var dir_queue: Array[Vector2i] = []

var active_skin_id: String = "nokia_classic_voxel"

var _state_before_pause: int = SnakeState.WAITING_FOR_INPUT
var _food_pos: Vector2i = Vector2i(-1, -1)
var _obstacle_lookup: Dictionary = {}

var _visual_container: Node3D
var _head_visual: Node3D
var _tongue_pivot: Node3D = null
var _body_visuals: Array[Node3D] = []

var _current_head_yaw: float = -PI * 0.5
var _target_head_yaw: float = -PI * 0.5
var _anim_clock: float = 0.0


func _ready() -> void:
	_visual_container = Node3D.new()
	_visual_container.name = "SegmentsVisualContainer3D"
	add_child(_visual_container)


func reset_snake(obstacles: Array[Vector2i] = []) -> void:
	_obstacle_lookup.clear()
	for obs_cell: Vector2i in obstacles:
		_obstacle_lookup[obs_cell] = true

	# Panjang awal 3 segmen di posisi aman menghadap Timur (+X)
	segments = [
		Vector2i(10, 5),
		Vector2i(9, 5),
		Vector2i(8, 5)
	]
	prev_segments = segments.duplicate()
	current_dir = GameManager.DIR_RIGHT
	dir_queue.clear()

	tick_delay = DEFAULT_TICK_DELAY
	tick_accumulator = 0.0
	_current_head_yaw = GameManager.dir_to_yaw(current_dir)
	_target_head_yaw = _current_head_yaw

	state = SnakeState.WAITING_FOR_INPUT
	_state_before_pause = state
	GameManager.game_state_changed.emit("WAITING_FOR_INPUT")

	apply_skin_visuals(SaveManager.get_equipped_skin_id())
	_sync_visual_transforms(1.0, 0.0)


func apply_skin_visuals(skin_id: String) -> void:
	active_skin_id = skin_id
	for child in _visual_container.get_children():
		_visual_container.remove_child(child)
		child.queue_free()
	_body_visuals.clear()
	_head_visual = null
	_tongue_pivot = null

	if segments.is_empty():
		return

	_head_visual = ProceduralMeshBuilder.build_snake_head(active_skin_id)
	_visual_container.add_child(_head_visual)
	_tongue_pivot = _head_visual.get_node_or_null("TonguePivot") as Node3D

	for i in range(1, segments.size()):
		var body_seg := ProceduralMeshBuilder.build_snake_segment(active_skin_id, i)
		_visual_container.add_child(body_seg)
		_body_visuals.append(body_seg)


func set_food_position(cell: Vector2i) -> void:
	_food_pos = cell


func set_paused_state(paused: bool) -> void:
	if state == SnakeState.DEAD:
		return
	if paused and state != SnakeState.PAUSED:
		_state_before_pause = state
		state = SnakeState.PAUSED
		GameManager.game_state_changed.emit("PAUSED")
	elif not paused and state == SnakeState.PAUSED:
		state = _state_before_pause
		GameManager.game_state_changed.emit("MOVING" if state == SnakeState.MOVING else "WAITING_FOR_INPUT")


func is_dead() -> bool:
	return state == SnakeState.DEAD


func is_paused() -> bool:
	return state == SnakeState.PAUSED


func get_head_visual_node() -> Node3D:
	return _head_visual


func _unhandled_input(event: InputEvent) -> void:
	if state == SnakeState.DEAD or state == SnakeState.PAUSED:
		return

	if event.is_action_pressed("move_up"):
		_enqueue_direction(GameManager.DIR_UP)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_down"):
		_enqueue_direction(GameManager.DIR_DOWN)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_left"):
		_enqueue_direction(GameManager.DIR_LEFT)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_right"):
		_enqueue_direction(GameManager.DIR_RIGHT)
		get_viewport().set_input_as_handled()


func _enqueue_direction(wanted_dir: Vector2i) -> void:
	if state == SnakeState.WAITING_FOR_INPUT:
		# Abaikan arah berlawanan 180 derajat (DIR_LEFT) yang akan menabrak leher di (9, 5)
		if wanted_dir + current_dir == Vector2i.ZERO:
			return
		if wanted_dir != current_dir:
			dir_queue.append(wanted_dir)
		state = SnakeState.MOVING
		tick_accumulator = 0.0
		started_moving.emit()
		GameManager.game_state_changed.emit("MOVING")
		_execute_tick()
		return

	if state != SnakeState.MOVING:
		return

	if dir_queue.size() >= MAX_DIR_QUEUE:
		return

	var ref_dir: Vector2i = dir_queue.back() if not dir_queue.is_empty() else current_dir
	if wanted_dir == ref_dir or (wanted_dir + ref_dir == Vector2i.ZERO):
		return

	dir_queue.append(wanted_dir)


func _process(delta: float) -> void:
	_anim_clock += delta
	_animate_tongue_3d()

	if state == SnakeState.PAUSED:
		return

	if state == SnakeState.WAITING_FOR_INPUT:
		_sync_visual_transforms(1.0, delta)
		_apply_idle_breathing_pulse()
		return

	if state == SnakeState.DEAD:
		return

	tick_accumulator += delta
	while tick_accumulator >= tick_delay and state == SnakeState.MOVING:
		tick_accumulator -= tick_delay
		_execute_tick()

	if state == SnakeState.MOVING:
		var alpha := clampf(tick_accumulator / maxf(tick_delay, 0.001), 0.0, 1.0)
		_sync_visual_transforms(alpha, delta)


func _execute_tick() -> void:
	prev_segments = segments.duplicate()

	if not dir_queue.is_empty():
		current_dir = dir_queue.pop_front()
		_target_head_yaw = GameManager.dir_to_yaw(current_dir)

	var next_head: Vector2i = segments[0] + current_dir

	# 1. Cek Tabrakan Dinding Pembatas Luar
	if not GameManager.is_inside_grid(next_head):
		_trigger_crash("WALL", segments[0])
		return

	# 2. Cek Tabrakan Rintangan Level (siap untuk Bagian 2)
	if _obstacle_lookup.has(next_head):
		_trigger_crash("OBSTACLE", next_head)
		return

	# 3. Cek Tabrakan Tubuh Sendiri
	var will_eat_apple: bool = (next_head == _food_pos)
	var check_limit: int = segments.size() if will_eat_apple else (segments.size() - 1)
	for i in range(check_limit):
		if segments[i] == next_head:
			_trigger_crash("SELF", next_head)
			return

	# 4. Majukan kepala
	segments.push_front(next_head)

	# 5. Evaluasi makan apel vs geser ekor
	if will_eat_apple:
		# Ekor tidak dihapus -> ular memanjang +1 segmen 3D
		prev_segments.append(prev_segments.back())
		var new_seg_idx := segments.size() - 1
		var new_seg_node := ProceduralMeshBuilder.build_snake_segment(active_skin_id, new_seg_idx)
		new_seg_node.position = GameManager.grid_to_world(prev_segments.back(), BODY_Y_HEIGHT)
		_visual_container.add_child(new_seg_node)
		_body_visuals.append(new_seg_node)
		apple_eaten.emit(next_head)
	else:
		segments.pop_back()


func _trigger_crash(reason: String, crash_cell: Vector2i) -> void:
	state = SnakeState.DEAD
	# Kembalikan prev_segments agar visual ular berhenti tepat di posisi terakhir yang valid
	prev_segments = segments.duplicate()
	_sync_visual_transforms(1.0, 0.0)
	GameManager.game_state_changed.emit("DEAD")
	crashed.emit(reason, crash_cell)


func _sync_visual_transforms(alpha: float, delta: float) -> void:
	if _head_visual == null or segments.is_empty() or prev_segments.size() != segments.size():
		return

	# Interpolasi posisi & rotasi Kepala 3D
	var head_from := GameManager.grid_to_world(prev_segments[0], HEAD_Y_HEIGHT)
	var head_to := GameManager.grid_to_world(segments[0], HEAD_Y_HEIGHT)
	_head_visual.position = head_from.lerp(head_to, alpha)
	_head_visual.scale = Vector3.ONE

	if delta > 0.0:
		_current_head_yaw = lerp_angle(_current_head_yaw, _target_head_yaw, 1.0 - exp(-22.0 * delta))
	else:
		_current_head_yaw = _target_head_yaw
	_head_visual.rotation.y = _current_head_yaw

	# Interpolasi posisi & pengecilan ekor (tail tapering) Segmen Badan 3D
	var total_count := segments.size()
	for idx in range(1, total_count):
		var body_idx := idx - 1
		if body_idx >= _body_visuals.size():
			break
		var seg_node := _body_visuals[body_idx]
		var seg_from := GameManager.grid_to_world(prev_segments[idx], BODY_Y_HEIGHT)
		var seg_to := GameManager.grid_to_world(segments[idx], BODY_Y_HEIGHT)
		seg_node.position = seg_from.lerp(seg_to, alpha)

		# Mengecil bertahap pada 2 segmen ekor paling belakang (0.80 -> 0.656 -> 0.52m)
		var factor := 1.0
		if idx == total_count - 1:
			factor = 0.65
		elif idx == total_count - 2:
			factor = 0.82
		seg_node.scale = Vector3(factor, factor, factor)

		# Arahkan orientasi badan mengikuti segmen di depannya
		var ahead_pos := _head_visual.position if idx == 1 else _body_visuals[body_idx - 1].position
		var dir_vec := ahead_pos - seg_node.position
		if Vector2(dir_vec.x, dir_vec.z).length_squared() > 0.0004:
			seg_node.rotation.y = atan2(-dir_vec.x, -dir_vec.z)


func _apply_idle_breathing_pulse() -> void:
	if _head_visual == null:
		return
	var pulse := 1.0 + sin(_anim_clock * 4.5) * 0.04
	_head_visual.scale = Vector3(pulse, pulse, pulse)


func _animate_tongue_3d() -> void:
	if _tongue_pivot == null or not is_instance_valid(_tongue_pivot):
		return
	# Siklus menjulur cepat 2x setiap 2.2 detik
	var cycle := fmod(_anim_clock, 2.2)
	if cycle < 0.36:
		var flick := absf(sin(cycle * PI * 5.5))
		_tongue_pivot.visible = true
		_tongue_pivot.scale = Vector3(1.0, 1.0, 0.35 + flick * 0.85)
	else:
		_tongue_pivot.visible = false
