class_name ArenaCamera3D
extends Camera3D
## ArenaCamera3D.gd
## Mengelola 3 preset sudut pandang Camera3D perspektif dengan interpolasi mulus dan efek 3D Camera Shake.

enum CameraPreset {
	ANGLED_DIORAMA = 0,
	TACTICAL_OVERHEAD = 1,
	DYNAMIC_CHASE = 2
}

const PRESET_NAMES := {
	CameraPreset.ANGLED_DIORAMA: "ANGLED 3D",
	CameraPreset.TACTICAL_OVERHEAD: "OVERHEAD 3D",
	CameraPreset.DYNAMIC_CHASE: "CHASE 3D"
}

var current_preset: int = CameraPreset.ANGLED_DIORAMA
var follow_target: Node3D = null

var _desired_position: Vector3 = Vector3(0.0, 22.8, 14.5)
var _desired_look_target: Vector3 = Vector3(0.0, 0.0, 0.35)
var _desired_fov: float = 46.0
var _current_look_target: Vector3 = Vector3(0.0, 0.0, 0.35)

var _shake_intensity: float = 0.0
var _shake_duration: float = 0.0
var _shake_elapsed: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	current = true
	near = 0.1
	far = 150.0
	_update_static_preset_targets()
	global_position = _desired_position
	_current_look_target = _desired_look_target
	fov = _desired_fov
	look_at(_current_look_target, Vector3.UP)
	GameManager.camera_mode_changed.emit(get_current_preset_name())


func cycle_preset() -> void:
	current_preset = (current_preset + 1) % 3
	_update_static_preset_targets()
	GameManager.camera_mode_changed.emit(get_current_preset_name())


func get_current_preset_name() -> String:
	return str(PRESET_NAMES.get(current_preset, "ANGLED 3D"))


func set_follow_target(target_node: Node3D) -> void:
	follow_target = target_node


func trigger_shake(intensity: float = 0.42, duration: float = 0.32) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_duration = maxf(duration, 0.05)
	_shake_elapsed = 0.0


func _update_static_preset_targets() -> void:
	match current_preset:
		CameraPreset.ANGLED_DIORAMA:
			_desired_position = Vector3(0.0, 22.8, 14.5)
			_desired_look_target = Vector3(0.0, 0.0, 0.35)
			_desired_fov = 46.0
		CameraPreset.TACTICAL_OVERHEAD:
			_desired_position = Vector3(0.0, 27.5, 3.8)
			_desired_look_target = Vector3(0.0, 0.0, -0.35)
			_desired_fov = 44.0
		CameraPreset.DYNAMIC_CHASE:
			_desired_fov = 48.0


func _process(delta: float) -> void:
	if current_preset == CameraPreset.DYNAMIC_CHASE and follow_target != null and is_instance_valid(follow_target):
		var target_pos := follow_target.global_position
		_desired_position = target_pos + Vector3(0.0, 11.2, 8.2)
		_desired_look_target = target_pos + Vector3(0.0, 0.0, -0.45)

	var blend := 1.0 - exp(-6.8 * delta)
	global_position = global_position.lerp(_desired_position, blend)
	_current_look_target = _current_look_target.lerp(_desired_look_target, blend)
	fov = lerpf(fov, _desired_fov, blend)

	if global_position.distance_squared_to(_current_look_target) > 0.01:
		look_at(_current_look_target, Vector3.UP)

	_process_shake(delta)


func _process_shake(delta: float) -> void:
	if _shake_intensity <= 0.001:
		h_offset = 0.0
		v_offset = 0.0
		return

	_shake_elapsed += delta
	if _shake_elapsed >= _shake_duration:
		_shake_intensity = 0.0
		h_offset = 0.0
		v_offset = 0.0
		return

	var decay := 1.0 - (_shake_elapsed / _shake_duration)
	var current_mag := _shake_intensity * decay * decay
	h_offset = _rng.randf_range(-current_mag, current_mag)
	v_offset = _rng.randf_range(-current_mag, current_mag)
