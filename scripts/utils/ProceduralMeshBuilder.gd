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
