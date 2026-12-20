extends Node3D
## GachaMachine3D.gd
## Scene Mesin Kapsul Gacha 3D (100% Murni RNG Lokal Tanpa Server):
## - Mesin Gashapon 3D setinggi 5.2m dengan Kubah Kaca Transparan berisi 24 bola kapsul 3D & engkol putar 3D
## - Urutan sinematik 1x Pull (100 Koin) & 10x Multi-Pull (900 Koin) dengan Suspense Fake-Out Upgrade & tombol Skip
## - Panggung Reveal Model Ular 3D Live (Single Showcase & Rak Panggung 10 Pedestal 3D)
## - Panel Transparansi Drop Rate resmi (55% / 27% / 13% / 4.5% / 0.5%).

enum Stage {
	IDLE_MACHINE = 0,
	MIXING_DOME = 1,
	CAPSULE_SUSPENSE = 2,
	REVEAL_SHOWCASE = 3
}

const MACHINE_POS := Vector3(0.0, 0.0, -1.8)
const PEDESTAL_POS := Vector3(0.0, 0.0, 2.0)

@onready var gacha_camera: Camera3D = $GachaCamera3D
@onready var ui_layer: CanvasLayer = $GachaUILayer

var stage: int = Stage.IDLE_MACHINE

# Kamera & Shake
var _cam_target_pos := Vector3(0.0, 2.95, 7.2)
var _cam_target_look := Vector3(0.0, 2.15, -0.8)
var _cam_current_look := Vector3(0.0, 2.15, -0.8)
var _shake_mag: float = 0.0
var _shake_elapsed: float = 0.0
var _shake_dur: float = 0.3

# Node 3D Mesin & Panggung Reveal
var _machine_root: Node3D
var _crank_pivot: Node3D
var _dome_balls: Array[Node3D] = []
var _dome_ball_homes: Array[Vector3] = []

var _reveal_stage_root: Node3D
var _active_capsule_node: Node3D = null
var _reveal_omni_light: OmniLight3D
var _showcase_holder_3d: Node3D

# Data Tarikan Aktif
var _current_results: Array[Dictionary] = []
var _featured_result: Dictionary = {}
var _active_tween: Tween = null
var _capsule_vibration: float = 0.0

# Referensi UI
var _coins_label: Label
var _collection_badge_label: Label
var _skip_btn: Button
var _fs_btn: Button
var _mute_btn: Button

var _bottom_idle_panel: PanelContainer
var _status_label: Label
var _pull_1_btn: Button
var _pull_10_btn: Button

var _reveal_card_panel: PanelContainer
var _reveal_rarity_label: Label
var _reveal_title_label: Label
var _reveal_tag_label: Label
var _reveal_multi_summary_label: Label
var _equip_now_btn: Button
var _pull_again_1_btn: Button
var _pull_again_10_btn: Button
var _back_to_machine_btn: Button

var _rates_modal: Control
var _rates_body_label: Label

var _clock: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_setup_gacha_environment_3d()
	_build_room_and_pedestal_3d()
	_build_gashapon_machine_3d()
	_build_gacha_ui()
	_connect_signals()
	_enter_idle_machine_view(true)


func _unhandled_input(event: InputEvent) -> void:
	if _rates_modal != null and _rates_modal.visible:
		if event.is_action_pressed("toggle_pause") or event.is_action_pressed("confirm_action"):
			AudioManager.play_click()
			_rates_modal.visible = false
			get_viewport().set_input_as_handled()
		return

	if stage == Stage.MIXING_DOME or stage == Stage.CAPSULE_SUSPENSE:
		if event.is_action_pressed("confirm_action") or event.is_action_pressed("toggle_pause"):
			_skip_to_final_reveal()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_pause"):
		if stage == Stage.REVEAL_SHOWCASE:
			AudioManager.play_click()
			_enter_idle_machine_view(false)
		else:
			AudioManager.play_click()
			GameManager.go_to_main_menu()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_clock += delta

	# Interpolasi posisi & arah pandang Camera3D
	var blend: float = 1.0 - exp(-6.0 * delta)
	gacha_camera.global_position = gacha_camera.global_position.lerp(_cam_target_pos, blend)
	_cam_current_look = _cam_current_look.lerp(_cam_target_look, blend)
	gacha_camera.look_at(_cam_current_look, Vector3.UP)

	# Animasi bola-bola kapsul di dalam kubah kaca transparan 3D
	for i in range(_dome_balls.size()):
		var ball: Node3D = _dome_balls[i]
		var home: Vector3 = _dome_ball_homes[i]
		if stage == Stage.MIXING_DOME:
			var speed: float = 16.0 + float(i % 5) * 3.0
			ball.position = home + Vector3(
				sin(_clock * speed + float(i)) * 0.42,
				absf(cos(_clock * (speed * 1.2) + float(i) * 0.7)) * 0.65,
				cos(_clock * speed + float(i) * 1.3) * 0.42
			)
			ball.rotation.x += 9.0 * delta
			ball.rotation.z += 7.0 * delta
		else:
			ball.position = home + Vector3(0.0, sin(_clock * 2.2 + float(i)) * 0.03, 0.0)

	# Getaran suspense kapsul sebelum pecah
	if _active_capsule_node != null and is_instance_valid(_active_capsule_node) and _capsule_vibration > 0.001:
		_active_capsule_node.position = PEDESTAL_POS + Vector3(
			_rng.randf_range(-_capsule_vibration, _capsule_vibration),
			1.15 + _rng.randf_range(-_capsule_vibration, _capsule_vibration),
			_rng.randf_range(-_capsule_vibration, _capsule_vibration)
		)

	# Putar model ular hasil gacha di panggung 3D
	if stage == Stage.REVEAL_SHOWCASE and _showcase_holder_3d != null:
		for child in _showcase_holder_3d.get_children():
			if child is Node3D:
				(child as Node3D).rotation.y += deg_to_rad(42.0) * delta

	_process_camera_shake(delta)


func _enter_idle_machine_view(instant: bool) -> void:
	stage = Stage.IDLE_MACHINE
	_clear_reveal_stage_3d()
	_machine_root.visible = true

	_cam_target_pos = Vector3(0.0, 2.95, 7.25)
	_cam_target_look = Vector3(0.0, 2.20, -1.2)
	if instant:
		gacha_camera.global_position = _cam_target_pos
		_cam_current_look = _cam_target_look
		gacha_camera.look_at(_cam_current_look, Vector3.UP)

	_refresh_ui()


func _start_pull_sequence(pull_count: int) -> void:
	if stage == Stage.MIXING_DOME or stage == Stage.CAPSULE_SUSPENSE:
		return

	if not InventoryManager.can_afford_pull(pull_count):
		AudioManager.play_locked_buzz()
		var needed: int = InventoryManager.get_pull_cost(pull_count)
		_status_label.text = "❌ KOIN KURANG! Butuh %d 🪙 (Saldo: %d 🪙). Cari modal di Snake 3D atau Kasino 3D!" % [
			needed, EconomyManager.get_coins()
		]
		_status_label.add_theme_color_override("font_color", Color("#ff8577"))
		return

	_current_results = InventoryManager.perform_pure_gacha_pull(pull_count)
	if _current_results.is_empty():
		return

	# Cari tarikan dengan rarity tertinggi untuk dijadikan bintang animasi kapsul
	_featured_result = _current_results[0]
	for item: Dictionary in _current_results:
		if int(item.get("rarity", 0)) > int(_featured_result.get("rarity", 0)):
			_featured_result = item

	_clear_reveal_stage_3d()
	_machine_root.visible = true
	stage = Stage.MIXING_DOME
	_refresh_ui()

	# FASE 1: Putar Engkol 3D & Aduk Kubah Kapsul (0.80s)
	AudioManager.play_gacha_crank()
	_cam_target_pos = Vector3(0.0, 2.75, 5.25)
	_cam_target_look = Vector3(0.0, 2.35, -1.8)

	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()

	_crank_pivot.rotation.z = 0.0
	_active_tween = create_tween()
	_active_tween.tween_property(_crank_pivot, "rotation:z", -TAU, 0.78).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN_OUT)
	_active_tween.tween_callback(_begin_capsule_suspense_phase)


func _begin_capsule_suspense_phase() -> void:
	stage = Stage.CAPSULE_SUSPENSE
	_refresh_ui()

	var final_rarity: int = int(_featured_result.get("rarity", SkinRegistry.Rarity.COMMON))
	var is_fakeout_upgrade: bool = (final_rarity >= SkinRegistry.Rarity.LEGENDARY)
	var initial_tier: int = SkinRegistry.Rarity.EPIC if is_fakeout_upgrade else final_rarity
	var initial_col: Color = SkinRegistry.get_rarity_color(initial_tier)
	var final_col: Color = SkinRegistry.get_rarity_color(final_rarity)

	# Fokus kamera ke pedestal depan
	_cam_target_pos = Vector3(0.0, 2.25, 5.55)
	_cam_target_look = PEDESTAL_POS + Vector3(0.0, 1.15, 0.0)

	_active_capsule_node = ProceduralMeshBuilder.build_gacha_capsule_3d(final_col, 0.58)
	_active_capsule_node.position = MACHINE_POS + Vector3(0.0, 0.75, 1.35)
	_active_capsule_node.scale = Vector3(0.35, 0.35, 0.35)
	_reveal_stage_root.add_child(_active_capsule_node)

	_reveal_omni_light.visible = true
	_reveal_omni_light.light_color = initial_col
	_reveal_omni_light.light_energy = 1.8

	_capsule_vibration = 0.0
	_active_tween = create_tween()
	# Meluncur keluar dari corong mesin ke pedestal depan
	_active_tween.set_parallel(true)
	_active_tween.tween_property(_active_capsule_node, "position", PEDESTAL_POS + Vector3(0.0, 1.15, 0.0), 0.36).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(_active_capsule_node, "scale", Vector3.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_active_tween.chain().tween_callback(func() -> void:
		AudioManager.play_reel_stop()
		_capsule_vibration = 0.055
	)
	_active_tween.tween_interval(0.42)

	if is_fakeout_upgrade:
		# Suspense Fake-Out Upgrade: retak dari Ungu menjadi EMAS / MERAH MYTHIC!
		_active_tween.tween_callback(func() -> void:
			_capsule_vibration = 0.13
			_reveal_omni_light.light_color = final_col
			_reveal_omni_light.light_energy = 4.2
			_trigger_shake(0.30, 0.32)
			AudioManager.play_coin_pickup()
			ProceduralMeshBuilder.spawn_burst_particles_3d(self, PEDESTAL_POS + Vector3(0.0, 1.15, 0.0), final_col, 24)
		)
		_active_tween.tween_interval(0.38)

	# Cangkang kapsul terbelah dua ke atas & bawah!
	_active_tween.tween_callback(func() -> void:
		_capsule_vibration = 0.0
		if _active_capsule_node != null and is_instance_valid(_active_capsule_node):
			_active_capsule_node.position = PEDESTAL_POS + Vector3(0.0, 1.15, 0.0)
			var top_sh := _active_capsule_node.get_node_or_null("TopShell") as Node3D
			var bot_sh := _active_capsule_node.get_node_or_null("BottomShell") as Node3D
			if top_sh != null and bot_sh != null:
				var split_tw := create_tween()
				split_tw.set_parallel(true)
				split_tw.tween_property(top_sh, "position:y", 1.35, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				split_tw.tween_property(bot_sh, "position:y", -0.95, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)
	_active_tween.tween_interval(0.22)
	_active_tween.tween_callback(_show_final_reveal_showcase)


func _skip_to_final_reveal() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_capsule_vibration = 0.0
	_crank_pivot.rotation.z = 0.0
	AudioManager.play_click()
	_show_final_reveal_showcase()


func _show_final_reveal_showcase() -> void:
	stage = Stage.REVEAL_SHOWCASE
	_clear_reveal_stage_3d()

	var top_rarity: int = int(_featured_result.get("rarity", SkinRegistry.Rarity.COMMON))
	var tier_col: Color = SkinRegistry.get_rarity_color(top_rarity)
	AudioManager.play_capsule_reveal(top_rarity)

	_reveal_omni_light.visible = true
	_reveal_omni_light.light_color = tier_col
	_reveal_omni_light.light_energy = 2.6

	if top_rarity >= SkinRegistry.Rarity.LEGENDARY:
		_trigger_shake(0.36, 0.38)
		ProceduralMeshBuilder.spawn_coin_shower_3d(self, PEDESTAL_POS + Vector3(0.0, 1.4, 0.0), 34)
	else:
		ProceduralMeshBuilder.spawn_burst_particles_3d(self, PEDESTAL_POS + Vector3(0.0, 1.3, 0.0), tier_col, 24)

	if _current_results.size() == 1:
		# Showcase Model Ular 3D Utuh (6 Segmen Kurva-S)
		_machine_root.visible = true
		_cam_target_pos = Vector3(0.0, 2.35, 5.65)
		_cam_target_look = PEDESTAL_POS + Vector3(0.0, 0.95, 0.0)

		var sid: String = str(_featured_result.get("skin_id", "nokia_classic_voxel"))
		var snake_statue := ProceduralMeshBuilder.build_showcase_snake_3d(sid, 6, false)
		snake_statue.position = PEDESTAL_POS + Vector3(0.0, 0.68, 0.0)
		snake_statue.scale = Vector3(0.2, 0.2, 0.2)
		_showcase_holder_3d.add_child(snake_statue)

		var pop_tw := create_tween()
		pop_tw.tween_property(snake_statue, "scale", Vector3(0.88, 0.88, 0.88), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		# Showcase Rak Panggung 10 Pedestal Kapsul Terbuka 3D (2 Baris x 5 Kolom)
		_machine_root.visible = false
		_cam_target_pos = Vector3(0.0, 3.85, 8.25)
		_cam_target_look = Vector3(0.0, 1.35, 0.5)

		for idx in range(_current_results.size()):
			var item: Dictionary = _current_results[idx]
			var sid: String = str(item.get("skin_id", "nokia_classic_voxel"))
			var r_tier: int = int(item.get("rarity", 0))
			var r_col: Color = SkinRegistry.get_rarity_color(r_tier)

			var row_idx: int = int(floor(float(idx) / 5.0))
			var col_idx: int = idx % 5
			var pos_x: float = (float(col_idx) - 2.0) * 1.75
			var pos_y: float = 2.15 if row_idx == 0 else 0.72
			var pos_z: float = -0.35 if row_idx == 0 else 1.25

			var mini_slot := Node3D.new()
			mini_slot.position = Vector3(pos_x, pos_y, pos_z)

			# Cincin cahaya tier di bawah kepala ular 3D
			var ring_mesh := MeshInstance3D.new()
			var torus_m := TorusMesh.new()
			torus_m.inner_radius = 0.52
			torus_m.outer_radius = 0.62
			ring_mesh.mesh = torus_m
			var r_mat := StandardMaterial3D.new()
			r_mat.albedo_color = r_col
			r_mat.emission_enabled = true
			r_mat.emission = r_col
			r_mat.emission_energy_multiplier = 1.6
			ring_mesh.material_override = r_mat
			mini_slot.add_child(ring_mesh)

			var head_3d := ProceduralMeshBuilder.build_snake_head(sid, false)
			head_3d.position = Vector3(0.0, 0.36, 0.0)
			mini_slot.add_child(head_3d)

			_showcase_holder_3d.add_child(mini_slot)

	_populate_reveal_card_ui()
	_refresh_ui()


func _clear_reveal_stage_3d() -> void:
	_capsule_vibration = 0.0
	if _active_capsule_node != null and is_instance_valid(_active_capsule_node):
		_active_capsule_node.queue_free()
	_active_capsule_node = null

	if _showcase_holder_3d != null:
		for child in _showcase_holder_3d.get_children():
			_showcase_holder_3d.remove_child(child)
			child.queue_free()

	if _reveal_omni_light != null:
		_reveal_omni_light.visible = false


func _trigger_shake(intensity: float, duration: float) -> void:
	_shake_mag = maxf(_shake_mag, intensity)
	_shake_dur = maxf(duration, 0.05)
	_shake_elapsed = 0.0


func _process_camera_shake(delta: float) -> void:
	if _shake_mag <= 0.001:
		gacha_camera.h_offset = 0.0
		gacha_camera.v_offset = 0.0
		return
	_shake_elapsed += delta
	if _shake_elapsed >= _shake_dur:
		_shake_mag = 0.0
		gacha_camera.h_offset = 0.0
		gacha_camera.v_offset = 0.0
		return
	var decay: float = 1.0 - (_shake_elapsed / _shake_dur)
	var m: float = _shake_mag * decay * decay
	gacha_camera.h_offset = _rng.randf_range(-m, m)
	gacha_camera.v_offset = _rng.randf_range(-m, m)


# ==========================================
# KONSTRUKSI GEOMETRI 3D MESIN KAPSUL GACHA
# ==========================================

func _setup_gacha_environment_3d() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#080c12")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#6c829e")
	env.ambient_light_energy = 0.44
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.78
	env.glow_bloom = 0.18
	env.glow_hdr_threshold = 0.80
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sun.light_color = Color("#fff9ec")
	sun.light_energy = 1.10
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-30.0, 150.0, 0.0)
	rim.light_color = Color("#74c0fc")
	rim.light_energy = 0.35
	add_child(rim)


func _build_room_and_pedestal_3d() -> void:
	var room := Node3D.new()
	room.name = "GachaShrineRoom3D"
	add_child(room)

	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#101622")
	floor_mat.roughness = 0.65
	floor_mat.metallic = 0.2

	var fl := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(24.0, 0.4, 18.0)
	fl.mesh = fbox
	fl.material_override = floor_mat
	fl.position = Vector3(0.0, -0.2, 0.0)
	room.add_child(fl)

	# Pedestal Depan Tempat Kapsul Jatuh & Showcase Ular 3D
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = Color("#1b2436")
	ped_mat.metallic = 0.6
	ped_mat.roughness = 0.28

	var ped := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 1.45
	pcyl.bottom_radius = 1.65
	pcyl.height = 0.56
	pcyl.radial_segments = 28
	ped.mesh = pcyl
	ped.material_override = ped_mat
	ped.position = PEDESTAL_POS + Vector3(0.0, 0.28, 0.0)
	room.add_child(ped)

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#ffd43b")
	gold_mat.metallic = 0.92
	gold_mat.roughness = 0.16
	gold_mat.emission_enabled = true
	gold_mat.emission = Color("#e69900")
	gold_mat.emission_energy_multiplier = 0.5

	var ped_ring := MeshInstance3D.new()
	var torus_m := TorusMesh.new()
	torus_m.inner_radius = 1.40
	torus_m.outer_radius = 1.50
	ped_ring.mesh = torus_m
	ped_ring.material_override = gold_mat
	ped_ring.position = PEDESTAL_POS + Vector3(0.0, 0.57, 0.0)
	room.add_child(ped_ring)

	_reveal_stage_root = Node3D.new()
	_reveal_stage_root.name = "RevealStage3D"
	add_child(_reveal_stage_root)

	_showcase_holder_3d = Node3D.new()
	_showcase_holder_3d.name = "ShowcaseHolder3D"
	add_child(_showcase_holder_3d)

	_reveal_omni_light = OmniLight3D.new()
	_reveal_omni_light.position = PEDESTAL_POS + Vector3(0.0, 2.1, 0.6)
	_reveal_omni_light.omni_range = 7.5
	_reveal_omni_light.light_energy = 2.4
	_reveal_omni_light.visible = false
	add_child(_reveal_omni_light)


func _build_gashapon_machine_3d() -> void:
	_machine_root = Node3D.new()
	_machine_root.name = "GashaponCapsuleMachine3D"
	_machine_root.position = MACHINE_POS
	add_child(_machine_root)

	var body_red_mat := StandardMaterial3D.new()
	body_red_mat.albedo_color = Color("#c92a2a")
	body_red_mat.metallic = 0.45
	body_red_mat.roughness = 0.24

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#ffd43b")
	gold_mat.metallic = 0.92
	gold_mat.roughness = 0.15

	var dark_chute_mat := StandardMaterial3D.new()
	dark_chute_mat.albedo_color = Color("#0b0e14")
	dark_chute_mat.roughness = 0.9

	# Bodi Silinder Bawah Mesin (Tinggi 2.1m)
	var base_cyl := MeshInstance3D.new()
	var bc := CylinderMesh.new()
	bc.top_radius = 1.48
	bc.bottom_radius = 1.62
	bc.height = 2.10
	bc.radial_segments = 32
	base_cyl.mesh = bc
	base_cyl.material_override = body_red_mat
	base_cyl.position = Vector3(0.0, 1.05, 0.0)
	_machine_root.add_child(base_cyl)

	# Sabuk Pinggang Emas Antara Bodi & Kubah Kaca
	var waist := MeshInstance3D.new()
	var wc := CylinderMesh.new()
	wc.top_radius = 1.62
	wc.bottom_radius = 1.56
	wc.height = 0.24
	wc.radial_segments = 32
	waist.mesh = wc
	waist.material_override = gold_mat
	waist.position = Vector3(0.0, 2.15, 0.0)
	_machine_root.add_child(waist)

	# Pintu Corong Keluar Kapsul di Bawah Depan
	var chute := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(0.86, 0.66, 0.45)
	chute.mesh = cbox
	chute.material_override = dark_chute_mat
	chute.position = Vector3(0.0, 0.56, 1.42)
	_machine_root.add_child(chute)

	# Roda Engkol Pemutar 3D di Dada Mesin
	_crank_pivot = Node3D.new()
	_crank_pivot.name = "CrankWheelPivot3D"
	_crank_pivot.position = Vector3(0.0, 1.42, 1.54)
	_machine_root.add_child(_crank_pivot)

	var dial := MeshInstance3D.new()
	var dc := CylinderMesh.new()
	dc.top_radius = 0.42
	dc.bottom_radius = 0.42
	dc.height = 0.14
	dial.mesh = dc
	dial.rotation.x = PI * 0.5
	dial.material_override = gold_mat
	_crank_pivot.add_child(dial)

	var handle_bar := MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(0.74, 0.14, 0.16)
	handle_bar.mesh = hbox
	handle_bar.material_override = gold_mat
	handle_bar.position = Vector3(0.0, 0.0, 0.10)
	_crank_pivot.add_child(handle_bar)

	# 24 Bola Kapsul Warna-Warni di Dalam Kubah Kaca
	_dome_balls.clear()
	_dome_ball_homes.clear()
	var tier_colors: Array[Color] = [
		SkinRegistry.get_rarity_color(SkinRegistry.Rarity.COMMON),
		SkinRegistry.get_rarity_color(SkinRegistry.Rarity.RARE),
		SkinRegistry.get_rarity_color(SkinRegistry.Rarity.EPIC),
		SkinRegistry.get_rarity_color(SkinRegistry.Rarity.LEGENDARY),
		SkinRegistry.get_rarity_color(SkinRegistry.Rarity.MYTHIC)
	]

	for i in range(24):
		var layer: int = int(floor(float(i) / 8.0))
		var idx_in_layer: int = i % 8
		var ang: float = (float(idx_in_layer) / 8.0) * TAU + float(layer) * 0.4
		var rad: float = 0.88 - float(layer) * 0.20
		var h_y: float = 2.62 + float(layer) * 0.42
		var home_pos := Vector3(cos(ang) * rad, h_y, sin(ang) * rad)

		var col: Color = tier_colors[i % tier_colors.size()]
		var mini_cap := ProceduralMeshBuilder.build_gacha_capsule_3d(col, 0.28)
		mini_cap.position = home_pos
		mini_cap.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)
		_machine_root.add_child(mini_cap)
		_dome_balls.append(mini_cap)
		_dome_ball_homes.append(home_pos)

	# Kubah Kaca Transparan 3D (Radius 1.60m)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.82, 0.94, 1.0, 0.22)
	glass_mat.metallic = 0.35
	glass_mat.roughness = 0.05

	var dome := MeshInstance3D.new()
	var dsp := SphereMesh.new()
	dsp.radius = 1.60
	dsp.height = 3.10
	dsp.radial_segments = 32
	dsp.rings = 16
	dome.mesh = dsp
	dome.material_override = glass_mat
	dome.position = Vector3(0.0, 3.45, 0.0)
	_machine_root.add_child(dome)

	# Topi Mahkota Puncak Mesin Gacha (Tinggi Total ~5.2m)
	var top_cap := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.45
	tc.bottom_radius = 1.05
	tc.height = 0.36
	top_cap.mesh = tc
	top_cap.material_override = gold_mat
	top_cap.position = Vector3(0.0, 5.02, 0.0)
	_machine_root.add_child(top_cap)


# ==========================================
# ANTARMUKA UI GACHA & PANEL TRANSPARANSI DROP RATE
# ==========================================

func _build_gacha_ui() -> void:
	var root := Control.new()
	root.name = "GachaUIRoot"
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
	top_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.14, 0.92), Color("#cc5de8"), 2))
	root.add_child(top_panel)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 10)
	top_panel.add_child(top_hbox)

	var back_btn := _make_button("[ ◀ MENU UTAMA (ESC) ]", 13)
	back_btn.pressed.connect(func() -> void:
		if stage == Stage.MIXING_DOME or stage == Stage.CAPSULE_SUSPENSE:
			return
		AudioManager.play_click()
		GameManager.go_to_main_menu()
	)
	top_hbox.add_child(back_btn)

	_coins_label = _make_label("🪙 SALDO: 100 KOIN", 18, Color("#ffd43b"))
	top_hbox.add_child(_coins_label)

	_collection_badge_label = _make_label("KOLEKSI: 1 / 16 SKIN", 15, Color("#74c0fc"))
	top_hbox.add_child(_collection_badge_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(spacer)

	_skip_btn = _make_button("[ ⏩ SKIP ANIMASI (SPASI) ]", 14)
	_skip_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.32, 0.18, 0.05, 0.96), Color("#ffd43b"), 2))
	_skip_btn.visible = false
	_skip_btn.pressed.connect(_skip_to_final_reveal)
	top_hbox.add_child(_skip_btn)

	var locker_btn := _make_button("[ 🐍 BUKA KOLEKSI SKIN 3D ]", 13)
	locker_btn.pressed.connect(func() -> void:
		if stage == Stage.MIXING_DOME or stage == Stage.CAPSULE_SUSPENSE:
			return
		AudioManager.play_click()
		GameManager.go_to_skin_locker()
	)
	top_hbox.add_child(locker_btn)

	var rate_btn := _make_button("[ 📊 LIHAT DROP RATE ]", 13)
	rate_btn.pressed.connect(func() -> void:
		if stage == Stage.MIXING_DOME or stage == Stage.CAPSULE_SUSPENSE:
			return
		AudioManager.play_click()
		_refresh_drop_rate_modal_text()
		_rates_modal.visible = true
	)
	top_hbox.add_child(rate_btn)

	_fs_btn = _make_button("[F] FULL", 12)
	_fs_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameManager.toggle_fullscreen()
	)
	top_hbox.add_child(_fs_btn)

	_mute_btn = _make_button("[M] SFX: ON", 12)
	_mute_btn.pressed.connect(func() -> void: GameManager.toggle_mute())
	top_hbox.add_child(_mute_btn)

	# --- PANEL BAWAH (MODE IDLE MESIN GACHA) ---
	_bottom_idle_panel = PanelContainer.new()
	_bottom_idle_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bottom_idle_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bottom_idle_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bottom_idle_panel.offset_left = -410.0
	_bottom_idle_panel.offset_right = 410.0
	_bottom_idle_panel.offset_top = -142.0
	_bottom_idle_panel.offset_bottom = -14.0
	_bottom_idle_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.14, 0.92), Color("#cc5de8"), 2))
	root.add_child(_bottom_idle_panel)

	var idle_vb := VBoxContainer.new()
	idle_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	idle_vb.add_theme_constant_override("separation", 10)
	_bottom_idle_panel.add_child(idle_vb)

	_status_label = _make_label("🔮 MESIN KAPSUL GACHA 3D — 100% MURNI RNG LOKAL (16 SKIN ULAR 3D LANGKA)", 14, Color("#e5dbff"))
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	idle_vb.add_child(_status_label)

	var pull_row := HBoxContainer.new()
	pull_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pull_row.add_theme_constant_override("separation", 18)
	idle_vb.add_child(pull_row)

	_pull_1_btn = _make_button("🔮 PUTAR 1x KAPSUL — 100 🪙", 16)
	_pull_1_btn.custom_minimum_size = Vector2(320.0, 50.0)
	_pull_1_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.14, 0.22, 0.34, 0.96), Color("#74c0fc"), 2))
	_pull_1_btn.pressed.connect(func() -> void: _start_pull_sequence(1))
	pull_row.add_child(_pull_1_btn)

	_pull_10_btn = _make_button("✨ PUTAR 10x MULTI-GACHA — 900 🪙 (HEMAT 10%!)", 16)
	_pull_10_btn.custom_minimum_size = Vector2(410.0, 50.0)
	_pull_10_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.26, 0.14, 0.34, 0.98), Color("#ffd43b"), 2))
	_pull_10_btn.add_theme_color_override("font_color", Color("#ffe066"))
	_pull_10_btn.pressed.connect(func() -> void: _start_pull_sequence(10))
	pull_row.add_child(_pull_10_btn)

	# --- PANEL BAWAH (HASIL REVEAL 1x ATAU 10x) ---
	_reveal_card_panel = PanelContainer.new()
	_reveal_card_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_reveal_card_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_reveal_card_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_reveal_card_panel.offset_left = -470.0
	_reveal_card_panel.offset_right = 470.0
	_reveal_card_panel.offset_top = -225.0
	_reveal_card_panel.offset_bottom = -12.0
	_reveal_card_panel.visible = false
	root.add_child(_reveal_card_panel)

	var rev_vb := VBoxContainer.new()
	rev_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	rev_vb.add_theme_constant_override("separation", 6)
	_reveal_card_panel.add_child(rev_vb)

	_reveal_rarity_label = _make_label("★ LEGENDARY ★", 16, Color("#ffd43b"))
	_reveal_rarity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rev_vb.add_child(_reveal_rarity_label)

	_reveal_title_label = _make_label("Golden Pharaoh King", 24, Color("#ffffff"))
	_reveal_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rev_vb.add_child(_reveal_title_label)

	_reveal_tag_label = _make_label("★ SKIN BARU! ★", 14, Color("#a9e378"))
	_reveal_tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rev_vb.add_child(_reveal_tag_label)

	_reveal_multi_summary_label = _make_label("", 12, Color("#dee2e6"))
	_reveal_multi_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reveal_multi_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reveal_multi_summary_label.visible = false
	rev_vb.add_child(_reveal_multi_summary_label)

	var rev_btns := HBoxContainer.new()
	rev_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	rev_btns.add_theme_constant_override("separation", 10)
	rev_vb.add_child(rev_btns)

	_equip_now_btn = _make_button("[ 🐍 PAKAI SKIN INI ]", 14)
	_equip_now_btn.pressed.connect(func() -> void:
		var sid: String = str(_featured_result.get("skin_id", ""))
		if InventoryManager.equip_skin(sid):
			AudioManager.play_coin_pickup()
			_populate_reveal_card_ui()
	)
	rev_btns.add_child(_equip_now_btn)

	_pull_again_1_btn = _make_button("[ 1x LAGI (100 🪙) ]", 14)
	_pull_again_1_btn.pressed.connect(func() -> void: _start_pull_sequence(1))
	rev_btns.add_child(_pull_again_1_btn)

	_pull_again_10_btn = _make_button("[ 10x LAGI (900 🪙) ]", 14)
	_pull_again_10_btn.pressed.connect(func() -> void: _start_pull_sequence(10))
	rev_btns.add_child(_pull_again_10_btn)

	_back_to_machine_btn = _make_button("[ TUTUP HASIL (ESC) ]", 14)
	_back_to_machine_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_enter_idle_machine_view(false)
	)
	rev_btns.add_child(_back_to_machine_btn)

	# --- MODAL DROP RATE ---
	_build_drop_rate_modal(root)


func _populate_reveal_card_ui() -> void:
	var sid: String = str(_featured_result.get("skin_id", "nokia_classic_voxel"))
	var cfg: Dictionary = SkinRegistry.get_skin_data(sid)
	var r_tier: int = int(_featured_result.get("rarity", 0))
	var r_col: Color = SkinRegistry.get_rarity_color(r_tier)
	var r_name: String = SkinRegistry.get_rarity_name(r_tier)
	var is_new: bool = bool(_featured_result.get("is_new", false))
	var stk: int = InventoryManager.get_owned_count(sid)

	_reveal_card_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.14, 0.95), r_col, 3))
	_reveal_rarity_label.text = ("★ TERTINGGI DI 10x PULL: [%s] ★" % r_name) if _current_results.size() > 1 else ("★ %s ★" % r_name)
	_reveal_rarity_label.add_theme_color_override("font_color", r_col)
	_reveal_title_label.text = str(cfg.get("name", sid))

	if is_new:
		_reveal_tag_label.text = "★ SKIN BARU TERBUKA! ★  •  %s" % str(cfg.get("lore", ""))
		_reveal_tag_label.add_theme_color_override("font_color", Color("#a9e378"))
	else:
		_reveal_tag_label.text = "📦 DUPLIKAT (Stok Milikmu: x%d) — Bisa Ditukar ke Teman atau Dilebur di Locker!" % stk
		_reveal_tag_label.add_theme_color_override("font_color", Color("#ffd43b"))

	var already_eq: bool = (InventoryManager.get_equipped_skin_id() == sid)
	_equip_now_btn.text = "[ ✓ SEDANG DIPAKAI ]" if already_eq else "[ 🐍 PAKAI %s ]" % str(cfg.get("name", "SKIN")).to_upper()
	_equip_now_btn.disabled = already_eq

	if _current_results.size() > 1:
		var parts: Array[String] = []
		for i in range(_current_results.size()):
			var it: Dictionary = _current_results[i]
			var s_id: String = str(it.get("skin_id", ""))
			var s_cfg: Dictionary = SkinRegistry.get_skin_data(s_id)
			var rt: int = int(it.get("rarity", 0))
			var tag_new: String = " [BARU!]" if bool(it.get("is_new", false)) else ""
			parts.append("%d. [%s] %s%s" % [i + 1, SkinRegistry.get_rarity_name(rt), str(s_cfg.get("name", s_id)), tag_new])
		_reveal_multi_summary_label.text = "   •   ".join(parts)
		_reveal_multi_summary_label.visible = true
	else:
		_reveal_multi_summary_label.visible = false


func _build_drop_rate_modal(root: Control) -> void:
	_rates_modal = ColorRect.new()
	_rates_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rates_modal.color = Color(0.02, 0.04, 0.07, 0.84)
	_rates_modal.visible = false
	root.add_child(_rates_modal)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.custom_minimum_size = Vector2(760.0, 500.0)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.14, 0.98), Color("#cc5de8"), 3))
	_rates_modal.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var title := _make_label("📊 TABEL PELUANG RESMI MESIN GACHA 3D (100% PURE RNG TANPA PITY)", 19, Color("#ffd43b"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	_rates_body_label = _make_label("", 13, Color("#e9ecef"))
	_rates_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_rates_body_label)

	var close_btn := _make_button("[ TUTUP TABEL DROP RATE (SPASI / ESC) ]", 14)
	close_btn.custom_minimum_size = Vector2(320.0, 40.0)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_rates_modal.visible = false
	)
	vb.add_child(close_btn)


func _refresh_drop_rate_modal_text() -> void:
	var lines: Array[String] = [
		"Setiap putaran dihitung secara independen 100% lokal (tanpa server & tanpa manipulasi pity). Peluang di dalam tier terbagi rata:\n"
	]
	var tiers: Array[int] = [
		SkinRegistry.Rarity.MYTHIC,
		SkinRegistry.Rarity.LEGENDARY,
		SkinRegistry.Rarity.EPIC,
		SkinRegistry.Rarity.RARE,
		SkinRegistry.Rarity.COMMON
	]
	for t: int in tiers:
		var t_name: String = SkinRegistry.get_rarity_name(t)
		var t_rate: String = SkinRegistry.get_rarity_rate_text(t)
		var t_salvage: int = SkinRegistry.get_salvage_value(t)
		var sids: Array[String] = SkinRegistry.get_skins_by_rarity(t)
		var names_arr: Array[String] = []
		for sid: String in sids:
			var cfg: Dictionary = SkinRegistry.get_skin_data(sid)
			var mark: String = "✓" if InventoryManager.is_skin_owned(sid) else "○"
			names_arr.append("%s %s" % [mark, str(cfg.get("name", sid))])
		lines.append("• [%s — Total %s | Lebur Duplikat: +%d 🪙]\n   %s\n" % [
			t_name, t_rate, t_salvage, "  |  ".join(names_arr)
		])
	_rates_body_label.text = "\n".join(lines)


func _connect_signals() -> void:
	EconomyManager.coins_changed.connect(_on_economy_coins_changed)
	InventoryManager.inventory_updated.connect(_refresh_ui)
	GameManager.fullscreen_toggled.connect(_on_fullscreen_changed)
	GameManager.mute_toggled.connect(_on_mute_changed)


func _on_economy_coins_changed(_b: int, _d: int) -> void:
	_refresh_ui()


func _on_fullscreen_changed(_fs: bool) -> void:
	_refresh_ui()


func _on_mute_changed(_m: bool) -> void:
	_refresh_ui()


func _refresh_ui() -> void:
	if _coins_label != null:
		_coins_label.text = "🪙 SALDO: %d KOIN" % EconomyManager.get_coins()
	if _collection_badge_label != null:
		_collection_badge_label.text = "KOLEKSI: %d / %d SKIN  (TOTAL PULL: %d)" % [
			InventoryManager.get_unique_unlocked_count(),
			SkinRegistry.get_skin_count(),
			InventoryManager.get_total_gacha_pulls()
		]
	if _fs_btn != null:
		_fs_btn.text = "[F] WIN" if GameManager.is_fullscreen() else "[F] FULL"
	if _mute_btn != null:
		_mute_btn.text = "[M] SFX: OFF" if GameManager.is_muted() else "[M] SFX: ON"

	var in_anim: bool = (stage == Stage.MIXING_DOME or stage == Stage.CAPSULE_SUSPENSE)
	_skip_btn.visible = in_anim
	_bottom_idle_panel.visible = (stage == Stage.IDLE_MACHINE)
	_reveal_card_panel.visible = (stage == Stage.REVEAL_SHOWCASE)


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
	btn.add_theme_color_override("font_color", Color("#edf2ff"))
	btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.12, 0.16, 0.24, 0.92), Color("#5c7cfa"), 1))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.20, 0.27, 0.40, 0.97), Color("#a5d8ff"), 1))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.09, 0.12, 0.18, 1.0), Color("#ffd43b"), 1))
	return btn
