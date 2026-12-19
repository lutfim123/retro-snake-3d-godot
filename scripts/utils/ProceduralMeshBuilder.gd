class_name ProceduralMeshBuilder
extends RefCounted
## ProceduralMeshBuilder.gd
## Utilitas pembangun geometri Mesh 3D modular untuk Ular 3D, Makanan Apel 3D, dan Efek Partikel 3D.
## Dirancang siap diperluas untuk 16+ Skin Gacha pada Bagian 4.


static func build_snake_head(skin_id: String = "nokia_classic_voxel") -> Node3D:
	var root := Node3D.new()
	root.name = "SnakeHeadVisual"

	var palette := _get_skin_palette(skin_id)

	# Material utama kepala
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = palette["primary"]
	head_mat.roughness = 0.45
	head_mat.metallic = 0.15

	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = palette["secondary"]
	accent_mat.roughness = 0.4
	accent_mat.metallic = 0.2

	# Bodi utama kepala (menghadap lokal -Z)
	var cranium := MeshInstance3D.new()
	var cranium_box := BoxMesh.new()
	cranium_box.size = Vector3(0.86, 0.72, 0.76)
	cranium.mesh = cranium_box
	cranium.material_override = head_mat
	cranium.position = Vector3(0.0, 0.0, 0.06)
	cranium.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(cranium)

	# Moncong depan sedikit meruncing ke arah -Z
	var snout := MeshInstance3D.new()
	var snout_box := BoxMesh.new()
	snout_box.size = Vector3(0.72, 0.54, 0.34)
	snout.mesh = snout_box
	snout.material_override = head_mat
	snout.position = Vector3(0.0, -0.06, -0.36)
	snout.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(snout)

	# Pelat mahkota/alis punggung kepala 3D
	var crest := MeshInstance3D.new()
	var crest_box := BoxMesh.new()
	crest_box.size = Vector3(0.68, 0.12, 0.56)
	crest.mesh = crest_box
	crest.material_override = accent_mat
	crest.position = Vector3(0.0, 0.38, 0.05)
	root.add_child(crest)

	# Mata 3D Kiri & Kanan
	var sclera_mat := StandardMaterial3D.new()
	sclera_mat.albedo_color = Color("#eef7e8")
	sclera_mat.roughness = 0.2
	sclera_mat.emission_enabled = true
	sclera_mat.emission = Color("#eef7e8")
	sclera_mat.emission_energy_multiplier = 0.25

	var pupil_mat := StandardMaterial3D.new()
	pupil_mat.albedo_color = Color("#0c1209")
	pupil_mat.roughness = 0.1

	for side in [-1.0, 1.0]:
		var eye_ball := MeshInstance3D.new()
		var eye_sphere := SphereMesh.new()
		eye_sphere.radius = 0.13
		eye_sphere.height = 0.26
		eye_sphere.radial_segments = 16
		eye_sphere.rings = 8
		eye_ball.mesh = eye_sphere
		eye_ball.material_override = sclera_mat
		eye_ball.position = Vector3(side * 0.30, 0.22, -0.22)
		root.add_child(eye_ball)

		var pupil := MeshInstance3D.new()
		var pupil_sphere := SphereMesh.new()
		pupil_sphere.radius = 0.065
		pupil_sphere.height = 0.13
		pupil_sphere.radial_segments = 12
		pupil_sphere.rings = 6
		pupil.mesh = pupil_sphere
		pupil.material_override = pupil_mat
		pupil.position = Vector3(side * 0.32, 0.23, -0.31)
		root.add_child(pupil)

	# Lidah merah bercabang 3D (dapat dianimasikan keluar-masuk)
	var tongue_pivot := Node3D.new()
	tongue_pivot.name = "TonguePivot"
	tongue_pivot.position = Vector3(0.0, -0.14, -0.52)
	root.add_child(tongue_pivot)

	var tongue_mat := StandardMaterial3D.new()
	tongue_mat.albedo_color = Color("#d93829")
	tongue_mat.roughness = 0.35
	tongue_mat.emission_enabled = true
	tongue_mat.emission = Color("#a82015")
	tongue_mat.emission_energy_multiplier = 0.35

	var tongue_stem := MeshInstance3D.new()
	var stem_box := BoxMesh.new()
	stem_box.size = Vector3(0.10, 0.04, 0.24)
	tongue_stem.mesh = stem_box
	tongue_stem.material_override = tongue_mat
	tongue_stem.position = Vector3(0.0, 0.0, -0.10)
	tongue_pivot.add_child(tongue_stem)

	for fork_side in [-1.0, 1.0]:
		var fork := MeshInstance3D.new()
		var fork_box := BoxMesh.new()
		fork_box.size = Vector3(0.05, 0.035, 0.14)
		fork.mesh = fork_box
		fork.material_override = tongue_mat
		fork.position = Vector3(fork_side * 0.06, 0.0, -0.24)
		fork.rotation.y = fork_side * -0.32
		tongue_pivot.add_child(fork)

	return root


static func build_snake_segment(skin_id: String = "nokia_classic_voxel", seg_index: int = 1) -> Node3D:
	var root := Node3D.new()
	root.name = "SnakeSegmentVisual"

	var palette := _get_skin_palette(skin_id)
	var use_alt := (seg_index % 2 == 0)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = palette["secondary"] if use_alt else palette["primary"]
	body_mat.roughness = 0.5
	body_mat.metallic = 0.12

	var ridge_mat := StandardMaterial3D.new()
	ridge_mat.albedo_color = palette["highlight"]
	ridge_mat.roughness = 0.4

	# Kubus inti segmen
	var core := MeshInstance3D.new()
	var core_box := BoxMesh.new()
	core_box.size = Vector3(0.80, 0.66, 0.80)
	core.mesh = core_box
	core.material_override = body_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(core)

	# Bevel sisik punggung atas agar kedalaman 3D tampak jelas
	var dorsal := MeshInstance3D.new()
	var dorsal_box := BoxMesh.new()
	dorsal_box.size = Vector3(0.56, 0.10, 0.56)
	dorsal.mesh = dorsal_box
	dorsal.material_override = ridge_mat
	dorsal.position = Vector3(0.0, 0.36, 0.0)
	dorsal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(dorsal)

	return root


static func build_apple_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "FoodApple3D"

	# Material buah apel merah mengkilap dengan sedikit glow retro-arcade
	var apple_mat := StandardMaterial3D.new()
	apple_mat.albedo_color = Color("#d93226")
	apple_mat.roughness = 0.22
	apple_mat.metallic = 0.1
	apple_mat.emission_enabled = true
	apple_mat.emission = Color("#b82218")
	apple_mat.emission_energy_multiplier = 0.45

	var body := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.38
	sphere.height = 0.70
	sphere.radial_segments = 24
	sphere.rings = 12
	body.mesh = sphere
	body.material_override = apple_mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(body)

	# Tangkai kayu silinder 3D
	var stem_mat := StandardMaterial3D.new()
	stem_mat.albedo_color = Color("#4f3319")
	stem_mat.roughness = 0.8

	var stem := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.035
	cyl.bottom_radius = 0.045
	cyl.height = 0.22
	cyl.radial_segments = 10
	stem.mesh = cyl
	stem.material_override = stem_mat
	stem.position = Vector3(0.0, 0.38, 0.0)
	stem.rotation.z = 0.15
	root.add_child(stem)

	# Daun hijau 3D di pucuk apel
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color("#a8d672")
	leaf_mat.roughness = 0.4
	leaf_mat.emission_enabled = true
	leaf_mat.emission = Color("#638c38")
	leaf_mat.emission_energy_multiplier = 0.25

	var leaf := MeshInstance3D.new()
	var leaf_box := BoxMesh.new()
	leaf_box.size = Vector3(0.24, 0.06, 0.13)
	leaf.mesh = leaf_box
	leaf.material_override = leaf_mat
	leaf.position = Vector3(0.13, 0.42, 0.0)
	leaf.rotation = Vector3(0.2, 0.3, 0.35)
	root.add_child(leaf)

	return root


static func build_obstacle_block_3d(is_monolith: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "MonolithBlock3D" if is_monolith else "ObstacleBlock3D"

	var block_height := 1.38 if is_monolith else 1.10

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color("#24331b") if is_monolith else Color("#1c2915")
	wall_mat.roughness = 0.52
	wall_mat.metallic = 0.22

	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.94, block_height, 0.94)
	body.mesh = box
	body.material_override = wall_mat
	body.position = Vector3(0.0, block_height * 0.5, 0.0)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(body)

	var cap_col := Color("#ffd56b") if is_monolith else Color("#9eb382")
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = cap_col
	cap_mat.roughness = 0.3
	cap_mat.emission_enabled = true
	cap_mat.emission = cap_col
	cap_mat.emission_energy_multiplier = 0.85 if is_monolith else 0.45

	var cap := MeshInstance3D.new()
	var cap_box := BoxMesh.new()
	cap_box.size = Vector3(0.64, 0.09, 0.64)
	cap.mesh = cap_box
	cap.material_override = cap_mat
	cap.position = Vector3(0.0, block_height + 0.045, 0.0)
	root.add_child(cap)

	return root


static func build_rare_mouse_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "RareMouse3D"

	var body_pivot := Node3D.new()
	body_pivot.name = "MouseBodyPivot"
	root.add_child(body_pivot)

	# Material Emas Metalik PBR Berkilau
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#ffd24c")
	gold_mat.metallic = 0.88
	gold_mat.roughness = 0.18
	gold_mat.emission_enabled = true
	gold_mat.emission = Color("#d99b16")
	gold_mat.emission_energy_multiplier = 0.55

	var ear_mat := StandardMaterial3D.new()
	ear_mat.albedo_color = Color("#ffbe3b")
	ear_mat.metallic = 0.75
	ear_mat.roughness = 0.25

	var pink_mat := StandardMaterial3D.new()
	pink_mat.albedo_color = Color("#ff6b8b")
	pink_mat.roughness = 0.3
	pink_mat.emission_enabled = true
	pink_mat.emission = Color("#ff4772")
	pink_mat.emission_energy_multiplier = 0.5

	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color("#120d06")
	eye_mat.roughness = 0.1

	# Badan Elips 3D
	var torso := MeshInstance3D.new()
	var torso_sphere := SphereMesh.new()
	torso_sphere.radius = 0.30
	torso_sphere.height = 0.50
	torso_sphere.radial_segments = 20
	torso_sphere.rings = 10
	torso.mesh = torso_sphere
	torso.scale = Vector3(0.95, 0.90, 1.25)
	torso.material_override = gold_mat
	torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body_pivot.add_child(torso)

	# Kepala Mengerucut ke -Z
	var head := MeshInstance3D.new()
	var head_sphere := SphereMesh.new()
	head_sphere.radius = 0.20
	head_sphere.height = 0.36
	head.mesh = head_sphere
	head.scale = Vector3(0.9, 0.85, 1.15)
	head.position = Vector3(0.0, 0.06, -0.32)
	head.material_override = gold_mat
	body_pivot.add_child(head)

	# Hidung Merah Muda
	var nose := MeshInstance3D.new()
	var nose_sphere := SphereMesh.new()
	nose_sphere.radius = 0.06
	nose_sphere.height = 0.12
	nose.mesh = nose_sphere
	nose.position = Vector3(0.0, 0.06, -0.53)
	nose.material_override = pink_mat
	body_pivot.add_child(nose)

	# Sepasang Telinga Bundar & Mata 3D
	var sides: Array[float] = [-1.0, 1.0]
	for side_val: float in sides:
		var ear := MeshInstance3D.new()
		var ear_cyl := CylinderMesh.new()
		ear_cyl.top_radius = 0.14
		ear_cyl.bottom_radius = 0.14
		ear_cyl.height = 0.05
		ear.mesh = ear_cyl
		ear.material_override = ear_mat
		ear.position = Vector3(side_val * 0.18, 0.26, -0.22)
		ear.rotation = Vector3(deg_to_rad(72.0), side_val * -0.25, 0.0)
		body_pivot.add_child(ear)

		var eye := MeshInstance3D.new()
		var eye_sp := SphereMesh.new()
		eye_sp.radius = 0.045
		eye_sp.height = 0.09
		eye.mesh = eye_sp
		eye.material_override = eye_mat
		eye.position = Vector3(side_val * 0.12, 0.13, -0.43)
		body_pivot.add_child(eye)

	# Ekor Melengkung di Belakang (+Z)
	var tail := MeshInstance3D.new()
	var tail_cyl := CylinderMesh.new()
	tail_cyl.top_radius = 0.02
	tail_cyl.bottom_radius = 0.04
	tail_cyl.height = 0.42
	tail.mesh = tail_cyl
	tail.material_override = pink_mat
	tail.position = Vector3(0.0, 0.12, 0.46)
	tail.rotation.x = deg_to_rad(-58.0)
	body_pivot.add_child(tail)

	# Lampu OmniLight3D Emas Hangat
	var omni := OmniLight3D.new()
	omni.name = "MouseGlowLight3D"
	omni.light_color = Color("#ffd966")
	omni.light_energy = 1.4
	omni.omni_range = 3.6
	omni.position = Vector3(0.0, 0.45, 0.0)
	root.add_child(omni)

	# Label3D Countdown Melayang di Atas Tikus
	var lbl := Label3D.new()
	lbl.name = "CountdownLabel3D"
	lbl.text = "8.0s"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 44
	lbl.outline_size = 12
	lbl.modulate = Color("#ffe478")
	lbl.outline_modulate = Color("#141a0e")
	lbl.position = Vector3(0.0, 0.92, 0.0)
	root.add_child(lbl)

	return root


static func spawn_smoke_poof_3d(parent: Node, world_pos: Vector3) -> void:
	if parent == null or not is_instance_valid(parent):
		return

	var particles := GPUParticles3D.new()
	particles.position = world_pos
	particles.amount = 16
	particles.lifetime = 0.65
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var proc_mat := ParticleProcessMaterial.new()
	proc_mat.direction = Vector3(0.0, 1.0, 0.0)
	proc_mat.spread = 85.0
	proc_mat.initial_velocity_min = 1.4
	proc_mat.initial_velocity_max = 3.4
	proc_mat.gravity = Vector3(0.0, 2.2, 0.0)
	proc_mat.scale_min = 0.8
	proc_mat.scale_max = 1.6
	proc_mat.damping_min = 2.5
	proc_mat.damping_max = 4.0
	particles.process_material = proc_mat

	var puff_sphere := SphereMesh.new()
	puff_sphere.radius = 0.16
	puff_sphere.height = 0.32
	puff_sphere.radial_segments = 12
	puff_sphere.rings = 6

	var puff_mat := StandardMaterial3D.new()
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat.albedo_color = Color(0.88, 0.92, 0.85, 0.78)
	puff_mat.roughness = 0.9
	puff_sphere.material = puff_mat
	particles.draw_pass_1 = puff_sphere

	parent.add_child(particles)
	particles.emitting = true

	var cleanup := parent.get_tree().create_timer(0.95)
	cleanup.timeout.connect(func() -> void:
		if is_instance_valid(particles):
			particles.queue_free()
	)


static func spawn_floating_text_3d(parent: Node, world_pos: Vector3, txt: String, col: Color) -> void:
	if parent == null or not is_instance_valid(parent):
		return

	var lbl := Label3D.new()
	lbl.text = txt
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 46
	lbl.outline_size = 12
	lbl.modulate = col
	lbl.outline_modulate = Color("#0d1309")
	lbl.position = world_pos + Vector3(0.0, 0.55, 0.0)
	parent.add_child(lbl)

	var tw := parent.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y + 1.35, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.85).set_delay(0.2)
	tw.tween_property(lbl, "outline_modulate:a", 0.0, 0.85).set_delay(0.2)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(lbl):
			lbl.queue_free()
	)


static func spawn_coin_shower_3d(parent: Node, world_pos: Vector3, amount: int = 24) -> void:
	if parent == null or not is_instance_valid(parent):
		return

	var particles := GPUParticles3D.new()
	particles.position = world_pos
	particles.amount = amount
	particles.lifetime = 0.85
	particles.one_shot = true
	particles.explosiveness = 0.90
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var proc_mat := ParticleProcessMaterial.new()
	proc_mat.direction = Vector3(0.0, 1.0, 0.0)
	proc_mat.spread = 55.0
	proc_mat.initial_velocity_min = 4.5
	proc_mat.initial_velocity_max = 8.5
	proc_mat.gravity = Vector3(0.0, -16.5, 0.0)
	proc_mat.angular_velocity_min = -360.0
	proc_mat.angular_velocity_max = 360.0
	proc_mat.scale_min = 0.85
	proc_mat.scale_max = 1.25
	particles.process_material = proc_mat

	var coin_cyl := CylinderMesh.new()
	coin_cyl.top_radius = 0.16
	coin_cyl.bottom_radius = 0.16
	coin_cyl.height = 0.045
	coin_cyl.radial_segments = 14

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#ffd54f")
	gold_mat.metallic = 0.92
	gold_mat.roughness = 0.16
	gold_mat.emission_enabled = true
	gold_mat.emission = Color("#e6a100")
	gold_mat.emission_energy_multiplier = 0.75
	coin_cyl.material = gold_mat
	particles.draw_pass_1 = coin_cyl

	parent.add_child(particles)
	particles.emitting = true

	var cleanup := parent.get_tree().create_timer(1.15)
	cleanup.timeout.connect(func() -> void:
		if is_instance_valid(particles):
			particles.queue_free()
	)


static func spawn_fire_burn_3d(parent: Node, world_pos: Vector3, amount: int = 28) -> void:
	if parent == null or not is_instance_valid(parent):
		return

	var particles := GPUParticles3D.new()
	particles.position = world_pos
	particles.amount = amount
	particles.lifetime = 0.70
	particles.one_shot = true
	particles.explosiveness = 0.88
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var proc_mat := ParticleProcessMaterial.new()
	proc_mat.direction = Vector3(0.0, 1.0, 0.0)
	proc_mat.spread = 45.0
	proc_mat.initial_velocity_min = 2.2
	proc_mat.initial_velocity_max = 5.4
	proc_mat.gravity = Vector3(0.0, 4.5, 0.0)
	proc_mat.scale_min = 0.7
	proc_mat.scale_max = 1.5
	particles.process_material = proc_mat

	var flame_box := BoxMesh.new()
	flame_box.size = Vector3(0.18, 0.18, 0.18)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color("#ff5722")
	flame_mat.emission_enabled = true
	flame_mat.emission = Color("#ff7043")
	flame_mat.emission_energy_multiplier = 1.6
	flame_box.material = flame_mat
	particles.draw_pass_1 = flame_box

	parent.add_child(particles)
	particles.emitting = true

	var cleanup := parent.get_tree().create_timer(0.95)
	cleanup.timeout.connect(func() -> void:
		if is_instance_valid(particles):
			particles.queue_free()
	)


static func spawn_burst_particles_3d(parent: Node, world_pos: Vector3, color: Color, amount: int = 18) -> void:
	if parent == null or not is_instance_valid(parent):
		return

	var particles := GPUParticles3D.new()
	particles.position = world_pos
	particles.amount = amount
	particles.lifetime = 0.55
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var proc_mat := ParticleProcessMaterial.new()
	proc_mat.direction = Vector3(0.0, 1.0, 0.0)
	proc_mat.spread = 75.0
	proc_mat.initial_velocity_min = 3.2
	proc_mat.initial_velocity_max = 6.8
	proc_mat.gravity = Vector3(0.0, -14.0, 0.0)
	proc_mat.scale_min = 0.55
	proc_mat.scale_max = 1.15
	proc_mat.damping_min = 1.5
	proc_mat.damping_max = 3.0
	particles.process_material = proc_mat

	var cube_mesh := BoxMesh.new()
	cube_mesh.size = Vector3(0.15, 0.15, 0.15)
	var cube_mat := StandardMaterial3D.new()
	cube_mat.albedo_color = color
	cube_mat.roughness = 0.3
	cube_mat.emission_enabled = true
	cube_mat.emission = color
	cube_mat.emission_energy_multiplier = 0.85
	cube_mesh.material = cube_mat
	particles.draw_pass_1 = cube_mesh

	parent.add_child(particles)
	particles.emitting = true

	var cleanup_timer := parent.get_tree().create_timer(0.85)
	cleanup_timer.timeout.connect(func() -> void:
		if is_instance_valid(particles):
			particles.queue_free()
	)


static func _get_skin_palette(_skin_id: String) -> Dictionary:
	# Default Bagian 1: Estetika Voxel 3D Nokia Classic (#1a2414 / #28381f / #9eb382)
	return {
		"primary": Color("#1a2414"),
		"secondary": Color("#28381f"),
		"highlight": Color("#465e37")
	}
