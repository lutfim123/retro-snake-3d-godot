class_name ProceduralMeshBuilder
extends RefCounted
## ProceduralMeshBuilder.gd
## Utilitas pembangun geometri Mesh 3D modular untuk 16 Skin Ular 3D (6 variasi bentuk badan,
## 8 aksesoris kepala 3D, shader kustom, dan 8 partikel jejak 3D), Apel 3D, Tikus Langka 3D,
## Rintangan Level 3D, serta Kapsul Gacha 3D.


static func build_snake_head(skin_id: String = "nokia_classic_voxel", as_silhouette: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "SnakeHeadVisual"

	var cfg: Dictionary = SkinRegistry.get_skin_data(skin_id)
	var shape: int = int(cfg.get("shape", SkinRegistry.BodyShape.VOXEL_BEVEL))
	var acc: int = int(cfg.get("accessory", SkinRegistry.HeadAccessory.NONE))

	var head_mat: Material = _make_silhouette_material() if as_silhouette else SkinRegistry.build_skin_material(skin_id, false, false)
	var accent_mat: Material = _make_silhouette_material() if as_silhouette else SkinRegistry.build_skin_material(skin_id, true, false)
	var hi_mat: Material = _make_silhouette_material() if as_silhouette else SkinRegistry.build_skin_material(skin_id, false, true)

	# 1. Bentuk Kepala Dasar Sesuai Geometri Skin
	if shape == SkinRegistry.BodyShape.CRYSTAL_PRISM:
		var diamond := MeshInstance3D.new()
		var pr := PrismMesh.new()
		pr.size = Vector3(0.88, 0.72, 0.96)
		diamond.mesh = pr
		diamond.rotation.x = -PI * 0.5
		diamond.material_override = head_mat
		root.add_child(diamond)
	elif shape == SkinRegistry.BodyShape.FLOATING_ORB:
		var orb := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.44
		sp.height = 0.84
		orb.mesh = sp
		orb.material_override = head_mat
		root.add_child(orb)

		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.48
		torus.outer_radius = 0.55
		ring.mesh = torus
		ring.rotation.z = deg_to_rad(22.0)
		ring.material_override = hi_mat
		root.add_child(ring)
	elif shape == SkinRegistry.BodyShape.CYLINDER_ORGANIC or shape == SkinRegistry.BodyShape.SPHERE_ROUND:
		var skull := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.44
		sp.height = 0.74
		skull.mesh = sp
		skull.scale = Vector3(1.0, 0.92, 1.18)
		skull.material_override = head_mat
		root.add_child(skull)
	else:
		var cranium := MeshInstance3D.new()
		var cranium_box := BoxMesh.new()
		cranium_box.size = Vector3(0.86, 0.72, 0.76)
		cranium.mesh = cranium_box
		cranium.material_override = head_mat
		cranium.position = Vector3(0.0, 0.0, 0.06)
		root.add_child(cranium)

		var snout := MeshInstance3D.new()
		var snout_box := BoxMesh.new()
		snout_box.size = Vector3(0.72, 0.54, 0.34)
		snout.mesh = snout_box
		snout.material_override = head_mat
		snout.position = Vector3(0.0, -0.06, -0.36)
		root.add_child(snout)

		var crest := MeshInstance3D.new()
		var crest_box := BoxMesh.new()
		crest_box.size = Vector3(0.68, 0.12, 0.56)
		crest.mesh = crest_box
		crest.material_override = hi_mat if shape == SkinRegistry.BodyShape.MECHA_PLATE else accent_mat
		crest.position = Vector3(0.0, 0.38, 0.05)
		root.add_child(crest)

	# 2. Mata 3D & Lidah Bercabang 3D
	if not as_silhouette:
		var sclera_mat := StandardMaterial3D.new()
		sclera_mat.albedo_color = Color("#eef7e8")
		sclera_mat.roughness = 0.2
		sclera_mat.emission_enabled = true
		sclera_mat.emission = Color("#eef7e8")
		sclera_mat.emission_energy_multiplier = 0.3

		var pupil_mat := StandardMaterial3D.new()
		pupil_mat.albedo_color = Color("#0c1209")
		pupil_mat.roughness = 0.1

		var eye_sides: Array[float] = [-1.0, 1.0]
		for side: float in eye_sides:
			var eye_ball := MeshInstance3D.new()
			var eye_sphere := SphereMesh.new()
			eye_sphere.radius = 0.125
			eye_sphere.height = 0.25
			eye_ball.mesh = eye_sphere
			eye_ball.material_override = sclera_mat
			eye_ball.position = Vector3(side * 0.30, 0.21, -0.24)
			root.add_child(eye_ball)

			var pupil := MeshInstance3D.new()
			var pupil_sphere := SphereMesh.new()
			pupil_sphere.radius = 0.062
			pupil_sphere.height = 0.124
			pupil.mesh = pupil_sphere
			pupil.material_override = pupil_mat
			pupil.position = Vector3(side * 0.32, 0.22, -0.33)
			root.add_child(pupil)

		var tongue_pivot := Node3D.new()
		tongue_pivot.name = "TonguePivot"
		tongue_pivot.position = Vector3(0.0, -0.14, -0.50)
		root.add_child(tongue_pivot)

		var tongue_mat := StandardMaterial3D.new()
		tongue_mat.albedo_color = Color("#ff4757")
		tongue_mat.emission_enabled = true
		tongue_mat.emission = Color("#c92a2a")
		tongue_mat.emission_energy_multiplier = 0.45

		var tongue_stem := MeshInstance3D.new()
		var stem_box := BoxMesh.new()
		stem_box.size = Vector3(0.10, 0.04, 0.24)
		tongue_stem.mesh = stem_box
		tongue_stem.material_override = tongue_mat
		tongue_stem.position = Vector3(0.0, 0.0, -0.10)
		tongue_pivot.add_child(tongue_stem)

		for fork_side: float in eye_sides:
			var fork := MeshInstance3D.new()
			var fork_box := BoxMesh.new()
			fork_box.size = Vector3(0.05, 0.035, 0.14)
			fork.mesh = fork_box
			fork.material_override = tongue_mat
			fork.position = Vector3(fork_side * 0.06, 0.0, -0.24)
			fork.rotation.y = fork_side * -0.32
			tongue_pivot.add_child(fork)

	# 3. Aksesoris Kepala 3D Unik (Epic, Legendary, Mythic)
	if acc != SkinRegistry.HeadAccessory.NONE:
		_attach_head_accessory_3d(root, acc, hi_mat, as_silhouette)

	return root


static func _attach_head_accessory_3d(root: Node3D, acc: int, hi_mat: Material, as_silhouette: bool) -> void:
	var sil_mat: Material = _make_silhouette_material()
	var sides: Array[float] = [-1.0, 1.0]

	match acc:
		SkinRegistry.HeadAccessory.CYBER_VISOR:
			var visor_mat := StandardMaterial3D.new()
			visor_mat.albedo_color = Color("#f72585")
			visor_mat.metallic = 0.7
			visor_mat.roughness = 0.1
			visor_mat.emission_enabled = true
			visor_mat.emission = Color("#ff007f")
			visor_mat.emission_energy_multiplier = 2.1
			var use_mat: Material = sil_mat if as_silhouette else visor_mat

			var visor := MeshInstance3D.new()
			var vbox := BoxMesh.new()
			vbox.size = Vector3(0.94, 0.22, 0.26)
			visor.mesh = vbox
			visor.material_override = use_mat
			visor.position = Vector3(0.0, 0.22, -0.28)
			root.add_child(visor)

		SkinRegistry.HeadAccessory.DEVIL_HORNS:
			var horn_mat := StandardMaterial3D.new()
			horn_mat.albedo_color = Color("#1c0d0a")
			horn_mat.roughness = 0.3
			horn_mat.emission_enabled = true
			horn_mat.emission = Color("#ff4500")
			horn_mat.emission_energy_multiplier = 0.65
			var use_mat: Material = sil_mat if as_silhouette else horn_mat

			for s: float in sides:
				var horn := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.015
				cyl.bottom_radius = 0.12
				cyl.height = 0.56
				horn.mesh = cyl
				horn.material_override = use_mat
				horn.position = Vector3(s * 0.32, 0.56, 0.06)
				horn.rotation = Vector3(deg_to_rad(-24.0), 0.0, s * deg_to_rad(-22.0))
				root.add_child(horn)

		SkinRegistry.HeadAccessory.ICE_CROWN:
			var ice_mat := StandardMaterial3D.new()
			ice_mat.albedo_color = Color("#d0ebff")
			ice_mat.roughness = 0.05
			ice_mat.metallic = 0.5
			ice_mat.emission_enabled = true
			ice_mat.emission = Color("#74c0fc")
			ice_mat.emission_energy_multiplier = 1.4
			var use_mat: Material = sil_mat if as_silhouette else ice_mat

			var spike_xs: Array[float] = [-0.22, 0.0, 0.22]
			for i in range(spike_xs.size()):
				var spk := MeshInstance3D.new()
				var pr := PrismMesh.new()
				var h: float = 0.46 if i == 1 else 0.32
				pr.size = Vector3(0.16, h, 0.16)
				spk.mesh = pr
				spk.material_override = use_mat
				spk.position = Vector3(spike_xs[i], 0.44 + h * 0.35, -0.05)
				root.add_child(spk)

		SkinRegistry.HeadAccessory.ROYAL_CROWN:
			var gold_mat := StandardMaterial3D.new()
			gold_mat.albedo_color = Color("#ffd43b")
			gold_mat.metallic = 1.0
			gold_mat.roughness = 0.12
			gold_mat.emission_enabled = true
			gold_mat.emission = Color("#e69900")
			gold_mat.emission_energy_multiplier = 0.65

			var gem_mat := StandardMaterial3D.new()
			gem_mat.albedo_color = Color("#ff2a55")
			gem_mat.emission_enabled = true
			gem_mat.emission = Color("#ff2a55")
			gem_mat.emission_energy_multiplier = 1.8

			var use_gold: Material = sil_mat if as_silhouette else gold_mat
			var use_gem: Material = sil_mat if as_silhouette else gem_mat

			var ring := MeshInstance3D.new()
			var rcyl := CylinderMesh.new()
			rcyl.top_radius = 0.34
			rcyl.bottom_radius = 0.30
			rcyl.height = 0.20
			rcyl.radial_segments = 16
			ring.mesh = rcyl
			ring.material_override = use_gold
			ring.position = Vector3(0.0, 0.48, 0.02)
			root.add_child(ring)

			for a_idx in range(4):
				var ang: float = float(a_idx) * (TAU * 0.25)
				var tip := MeshInstance3D.new()
				var tpr := PrismMesh.new()
				tpr.size = Vector3(0.15, 0.22, 0.12)
				tip.mesh = tpr
				tip.material_override = use_gold
				tip.position = Vector3(sin(ang) * 0.24, 0.66, 0.02 + cos(ang) * 0.24)
				root.add_child(tip)

			var ruby := MeshInstance3D.new()
			var rsp := SphereMesh.new()
			rsp.radius = 0.09
			rsp.height = 0.18
			ruby.mesh = rsp
			ruby.material_override = use_gem
			ruby.position = Vector3(0.0, 0.50, -0.30)
			root.add_child(ruby)

		SkinRegistry.HeadAccessory.DRAGON_ANTLERS:
			var antler_mat := StandardMaterial3D.new()
			antler_mat.albedo_color = Color("#ffd43b")
			antler_mat.metallic = 0.92
			antler_mat.roughness = 0.16
			antler_mat.emission_enabled = true
			antler_mat.emission = Color("#e6a100")
			antler_mat.emission_energy_multiplier = 0.6
			var use_mat: Material = sil_mat if as_silhouette else antler_mat

			for s: float in sides:
				# Tanduk utama naga langit
				var main_horn := MeshInstance3D.new()
				var mc := CylinderMesh.new()
				mc.top_radius = 0.025
				mc.bottom_radius = 0.075
				mc.height = 0.62
				main_horn.mesh = mc
				main_horn.material_override = use_mat
				main_horn.position = Vector3(s * 0.26, 0.56, 0.14)
				main_horn.rotation = Vector3(deg_to_rad(-38.0), 0.0, s * deg_to_rad(-18.0))
				root.add_child(main_horn)

				# Cabang tanduk rusa naga
				var branch := MeshInstance3D.new()
				var bc := CylinderMesh.new()
				bc.top_radius = 0.02
				bc.bottom_radius = 0.045
				bc.height = 0.28
				branch.mesh = bc
				branch.material_override = use_mat
				branch.position = Vector3(s * 0.34, 0.64, 0.02)
				branch.rotation = Vector3(deg_to_rad(15.0), 0.0, s * deg_to_rad(-32.0))
				root.add_child(branch)

				# Kumis Naga 3D di moncong
				var whisker := MeshInstance3D.new()
				var wc := CylinderMesh.new()
				wc.top_radius = 0.015
				wc.bottom_radius = 0.03
				wc.height = 0.52
				whisker.mesh = wc
				whisker.material_override = use_mat
				whisker.position = Vector3(s * 0.44, 0.02, -0.34)
				whisker.rotation = Vector3(0.0, s * deg_to_rad(20.0), deg_to_rad(78.0))
				root.add_child(whisker)

		SkinRegistry.HeadAccessory.RETRO_ANTENNA:
			var ant_mat: Material = sil_mat if as_silhouette else hi_mat
			var mast := MeshInstance3D.new()
			var mc := CylinderMesh.new()
			mc.top_radius = 0.035
			mc.bottom_radius = 0.055
			mc.height = 0.48
			mast.mesh = mc
			mast.material_override = ant_mat
			mast.position = Vector3(0.30, 0.56, 0.18)
			root.add_child(mast)

			var tip_ball := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.085
			sp.height = 0.17
			tip_ball.mesh = sp
			tip_ball.material_override = ant_mat
			tip_ball.position = Vector3(0.30, 0.82, 0.18)
			root.add_child(tip_ball)

		SkinRegistry.HeadAccessory.VOID_HALO:
			var halo_mat := StandardMaterial3D.new()
			halo_mat.albedo_color = Color("#e599f7")
			halo_mat.emission_enabled = true
			halo_mat.emission = Color("#be4bdb")
			halo_mat.emission_energy_multiplier = 2.4
			var use_mat: Material = sil_mat if as_silhouette else halo_mat

			var halo := MeshInstance3D.new()
			var tr := TorusMesh.new()
			tr.inner_radius = 0.34
			tr.outer_radius = 0.42
			halo.mesh = tr
			halo.material_override = use_mat
			halo.position = Vector3(0.0, 0.66, 0.0)
			halo.rotation.x = deg_to_rad(14.0)
			root.add_child(halo)

		SkinRegistry.HeadAccessory.SERAPH_WINGS_HALO:
			var gold_halo_mat := StandardMaterial3D.new()
			gold_halo_mat.albedo_color = Color("#ffe066")
			gold_halo_mat.metallic = 0.9
			gold_halo_mat.roughness = 0.1
			gold_halo_mat.emission_enabled = true
			gold_halo_mat.emission = Color("#ffd43b")
			gold_halo_mat.emission_energy_multiplier = 2.2

			var wing_mat := StandardMaterial3D.new()
			wing_mat.albedo_color = Color("#ffffff")
			wing_mat.emission_enabled = true
			wing_mat.emission = Color("#e7f5ff")
			wing_mat.emission_energy_multiplier = 1.6

			var use_halo: Material = sil_mat if as_silhouette else gold_halo_mat
			var use_wing: Material = sil_mat if as_silhouette else wing_mat

			var halo := MeshInstance3D.new()
			var tr := TorusMesh.new()
			tr.inner_radius = 0.32
			tr.outer_radius = 0.40
			halo.mesh = tr
			halo.material_override = use_halo
			halo.position = Vector3(0.0, 0.68, 0.0)
			root.add_child(halo)

			for s: float in sides:
				for f_idx in range(3):
					var feather := MeshInstance3D.new()
					var fb := BoxMesh.new()
					var flen: float = 0.56 - float(f_idx) * 0.11
					fb.size = Vector3(flen, 0.10, 0.06)
					feather.mesh = fb
					feather.material_override = use_wing
					feather.position = Vector3(s * (0.48 + flen * 0.35), 0.34 - float(f_idx) * 0.11, 0.10 + float(f_idx) * 0.06)
					feather.rotation = Vector3(0.0, s * deg_to_rad(-22.0), s * deg_to_rad(25.0 - float(f_idx) * 10.0))
					root.add_child(feather)


static func build_snake_segment(skin_id: String = "nokia_classic_voxel", seg_index: int = 1, as_silhouette: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "SnakeSegmentVisual"

	var cfg: Dictionary = SkinRegistry.get_skin_data(skin_id)
	var shape: int = int(cfg.get("shape", SkinRegistry.BodyShape.VOXEL_BEVEL))
	var use_alt: bool = (seg_index % 2 == 0)

	var body_mat: Material = _make_silhouette_material() if as_silhouette else SkinRegistry.build_skin_material(skin_id, use_alt, false)
	var hi_mat: Material = _make_silhouette_material() if as_silhouette else SkinRegistry.build_skin_material(skin_id, false, true)

	match shape:
		SkinRegistry.BodyShape.CYLINDER_ORGANIC:
			var cyl_node := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.37
			cyl.bottom_radius = 0.39
			cyl.height = 0.82
			cyl.radial_segments = 18
			cyl_node.mesh = cyl
			cyl_node.rotation.x = PI * 0.5
			cyl_node.material_override = body_mat
			root.add_child(cyl_node)

			# Sabuk ruas / jambul naga 3D
			var band := MeshInstance3D.new()
			if skin_id == "jade_celestial_dragon":
				var fin := PrismMesh.new()
				fin.size = Vector3(0.14, 0.26, 0.52)
				band.mesh = fin
				band.position = Vector3(0.0, 0.44, 0.0)
			else:
				var ring_cyl := CylinderMesh.new()
				ring_cyl.top_radius = 0.405
				ring_cyl.bottom_radius = 0.405
				ring_cyl.height = 0.12
				band.mesh = ring_cyl
				band.rotation.x = PI * 0.5
			band.material_override = hi_mat
			root.add_child(band)

		SkinRegistry.BodyShape.SPHERE_ROUND:
			var sp_node := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.41
			sp.height = 0.72
			sp_node.mesh = sp
			sp_node.material_override = body_mat
			root.add_child(sp_node)

		SkinRegistry.BodyShape.MECHA_PLATE:
			var armor := MeshInstance3D.new()
			var abox := BoxMesh.new()
			abox.size = Vector3(0.82, 0.62, 0.76)
			armor.mesh = abox
			armor.material_override = body_mat
			root.add_child(armor)

			var core_strip := MeshInstance3D.new()
			var cbox := BoxMesh.new()
			cbox.size = Vector3(0.32, 0.14, 0.84)
			core_strip.mesh = cbox
			core_strip.material_override = hi_mat
			core_strip.position = Vector3(0.0, 0.32, 0.0)
			root.add_child(core_strip)

		SkinRegistry.BodyShape.CRYSTAL_PRISM:
			var top_pr := MeshInstance3D.new()
			var p1 := PrismMesh.new()
			p1.size = Vector3(0.78, 0.42, 0.78)
			top_pr.mesh = p1
			top_pr.material_override = body_mat
			top_pr.position = Vector3(0.0, 0.20, 0.0)
			root.add_child(top_pr)

			var bot_pr := MeshInstance3D.new()
			var p2 := PrismMesh.new()
			p2.size = Vector3(0.78, 0.32, 0.78)
			bot_pr.mesh = p2
			bot_pr.rotation.z = PI
			bot_pr.material_override = body_mat
			bot_pr.position = Vector3(0.0, -0.16, 0.0)
			root.add_child(bot_pr)

		SkinRegistry.BodyShape.FLOATING_ORB:
			var orb := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.37
			sp.height = 0.74
			orb.mesh = sp
			orb.material_override = body_mat
			root.add_child(orb)

			if seg_index % 2 == 1:
				var orbit := MeshInstance3D.new()
				var tr := TorusMesh.new()
				tr.inner_radius = 0.42
				tr.outer_radius = 0.47
				orbit.mesh = tr
				orbit.rotation = Vector3(deg_to_rad(30.0), 0.0, deg_to_rad(-25.0))
				orbit.material_override = hi_mat
				root.add_child(orbit)

		_:
			var core := MeshInstance3D.new()
			var core_box := BoxMesh.new()
			core_box.size = Vector3(0.80, 0.66, 0.80)
			core.mesh = core_box
			core.material_override = body_mat
			root.add_child(core)

			var dorsal := MeshInstance3D.new()
			var dorsal_box := BoxMesh.new()
			dorsal_box.size = Vector3(0.56, 0.10, 0.56)
			dorsal.mesh = dorsal_box
			dorsal.material_override = hi_mat
			dorsal.position = Vector3(0.0, 0.36, 0.0)
			root.add_child(dorsal)

	return root


## Membangun GPUParticles3D jejak partikel 3D berkelanjutan untuk skin Epic, Legendary & Mythic.
static func build_skin_trail_particles_3d(skin_id: String) -> GPUParticles3D:
	var cfg: Dictionary = SkinRegistry.get_skin_data(skin_id)
	var trail: int = int(cfg.get("trail", SkinRegistry.TrailType.NONE))
	if trail == SkinRegistry.TrailType.NONE:
		return null

	var particles := GPUParticles3D.new()
	particles.name = "SkinTrailParticles3D"
	particles.local_coords = false
	particles.amount = 28
	particles.lifetime = 0.65
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.28
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 50.0
	proc.initial_velocity_min = 0.5
	proc.initial_velocity_max = 1.6
	proc.gravity = Vector3(0.0, 1.2, 0.0)
	proc.scale_min = 0.55
	proc.scale_max = 1.15

	var col := Color("#ffffff")
	var use_sphere := false

	match trail:
		SkinRegistry.TrailType.CYBER_PIXELS:
			col = Color("#00f5d4")
			proc.gravity = Vector3(0.0, 0.4, 0.0)
		SkinRegistry.TrailType.MAGMA_EMBERS:
			col = Color("#ff5400")
			proc.gravity = Vector3(0.0, 2.8, 0.0)
		SkinRegistry.TrailType.FROST_SNOW:
			col = Color("#a5d8ff")
			proc.gravity = Vector3(0.0, -1.2, 0.0)
		SkinRegistry.TrailType.GOLD_SPARKS:
			col = Color("#ffd43b")
			proc.gravity = Vector3(0.0, 1.6, 0.0)
		SkinRegistry.TrailType.JADE_MIST:
			col = Color("#38d9a9")
			use_sphere = true
			proc.gravity = Vector3(0.0, 1.0, 0.0)
		SkinRegistry.TrailType.MATRIX_CODE:
			col = Color("#00ff66")
			proc.gravity = Vector3(0.0, 2.2, 0.0)
		SkinRegistry.TrailType.VOID_NEBULA:
			col = Color("#be4bdb")
			use_sphere = true
			particles.amount = 36
			proc.gravity = Vector3(0.0, 0.8, 0.0)
		SkinRegistry.TrailType.PRISMATIC_LIGHT:
			col = Color("#ff85a1")
			particles.amount = 38
			proc.gravity = Vector3(0.0, 1.8, 0.0)

	particles.process_material = proc

	var p_mat := StandardMaterial3D.new()
	p_mat.albedo_color = col
	p_mat.emission_enabled = true
	p_mat.emission = col
	p_mat.emission_energy_multiplier = 1.9

	if use_sphere:
		var sp := SphereMesh.new()
		sp.radius = 0.09
		sp.height = 0.18
		sp.material = p_mat
		particles.draw_pass_1 = sp
	else:
		var bx := BoxMesh.new()
		bx.size = Vector3(0.13, 0.13, 0.13)
		bx.material = p_mat
		particles.draw_pass_1 = bx

	particles.emitting = true
	return particles


## Membangun patung Ular 3D melengkung Kurva-S untuk Podium SkinLocker3D & Reveal GachaMachine3D.
static func build_showcase_snake_3d(skin_id: String, seg_count: int = 7, as_silhouette: bool = false) -> Node3D:
	var holder := Node3D.new()
	holder.name = "ShowcaseSnake3D"

	var cfg: Dictionary = SkinRegistry.get_skin_data(skin_id)
	var is_floating: bool = int(cfg.get("shape", 0)) == SkinRegistry.BodyShape.FLOATING_ORB
	var base_y: float = 0.56 if is_floating else 0.36

	var curve_points: Array[Vector3] = []
	for i in range(seg_count):
		var t: float = float(i) / float(maxi(1, seg_count - 1))
		var z_pos: float = -1.65 + float(i) * 0.62
		var x_pos: float = sin(t * PI * 1.65) * 0.92
		var y_pos: float = base_y + (sin(float(i) * 0.9) * 0.08 if is_floating else 0.0)
		curve_points.append(Vector3(x_pos, y_pos, z_pos))

	for i in range(seg_count):
		var node_seg: Node3D
		if i == 0:
			node_seg = build_snake_head(skin_id, as_silhouette)
		else:
			node_seg = build_snake_segment(skin_id, i, as_silhouette)
			if i == seg_count - 1:
				node_seg.scale = Vector3(0.65, 0.65, 0.65)
			elif i == seg_count - 2:
				node_seg.scale = Vector3(0.82, 0.82, 0.82)

		node_seg.position = curve_points[i]
		if i == 0 and seg_count > 1:
			var fwd := curve_points[0] - curve_points[1]
			node_seg.rotation.y = atan2(-fwd.x, -fwd.z)
		elif i > 0:
			var ahead := curve_points[i - 1] - curve_points[i]
			node_seg.rotation.y = atan2(-ahead.x, -ahead.z)

		holder.add_child(node_seg)

	if not as_silhouette:
		var trail := build_skin_trail_particles_3d(skin_id)
		if trail != null:
			trail.position = curve_points[int(floor(float(seg_count) * 0.5))]
			holder.add_child(trail)

	return holder


## Membangun Bola Kapsul Gashapon 3D (TopShell + CenterBand + BottomShell yang bisa terbelah dua).
static func build_gacha_capsule_3d(top_color: Color, radius: float = 0.55) -> Node3D:
	var root := Node3D.new()
	root.name = "GachaCapsule3D"

	var top_mat := StandardMaterial3D.new()
	top_mat.albedo_color = top_color
	top_mat.metallic = 0.55
	top_mat.roughness = 0.14
	top_mat.emission_enabled = true
	top_mat.emission = top_color
	top_mat.emission_energy_multiplier = 0.45

	var bot_mat := StandardMaterial3D.new()
	bot_mat.albedo_color = Color("#f1f5f0")
	bot_mat.roughness = 0.22
	bot_mat.metallic = 0.15

	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color("#ffd43b")
	band_mat.metallic = 0.9
	band_mat.roughness = 0.18

	var top_shell := Node3D.new()
	top_shell.name = "TopShell"
	root.add_child(top_shell)

	var top_mesh := MeshInstance3D.new()
	var tsp := SphereMesh.new()
	tsp.radius = radius
	tsp.height = radius
	tsp.is_hemisphere = true
	top_mesh.mesh = tsp
	top_mesh.material_override = top_mat
	top_shell.add_child(top_mesh)

	var band := MeshInstance3D.new()
	var tr := TorusMesh.new()
	tr.inner_radius = radius * 0.93
	tr.outer_radius = radius * 1.04
	band.mesh = tr
	band.material_override = band_mat
	top_shell.add_child(band)

	var bot_shell := Node3D.new()
	bot_shell.name = "BottomShell"
	root.add_child(bot_shell)

	var bot_mesh := MeshInstance3D.new()
	var bsp := SphereMesh.new()
	bsp.radius = radius
	bsp.height = radius
	bsp.is_hemisphere = true
	bot_mesh.mesh = bsp
	bot_mesh.rotation.z = PI
	bot_mesh.material_override = bot_mat
	bot_shell.add_child(bot_mesh)

	return root


static func _make_silhouette_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#0b0f0a")
	m.roughness = 0.65
	m.metallic = 0.25
	return m


# ==========================================
# OBJEK ARENA & PARTIKEL DARI BAGIAN 1 - 3
# ==========================================

static func build_apple_3d() -> Node3D:
	var root := Node3D.new()
	root.name = "FoodApple3D"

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
	root.add_child(body)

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

	var block_height: float = 1.38 if is_monolith else 1.10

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
	root.add_child(body)

	var cap_col: Color = Color("#ffd56b") if is_monolith else Color("#9eb382")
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

	var torso := MeshInstance3D.new()
	var torso_sphere := SphereMesh.new()
	torso_sphere.radius = 0.30
	torso_sphere.height = 0.50
	torso.mesh = torso_sphere
	torso.scale = Vector3(0.95, 0.90, 1.25)
	torso.material_override = gold_mat
	body_pivot.add_child(torso)

	var head := MeshInstance3D.new()
	var head_sphere := SphereMesh.new()
	head_sphere.radius = 0.20
	head_sphere.height = 0.36
	head.mesh = head_sphere
	head.scale = Vector3(0.9, 0.85, 1.15)
	head.position = Vector3(0.0, 0.06, -0.32)
	head.material_override = gold_mat
	body_pivot.add_child(head)

	var nose := MeshInstance3D.new()
	var nose_sphere := SphereMesh.new()
	nose_sphere.radius = 0.06
	nose_sphere.height = 0.12
	nose.mesh = nose_sphere
	nose.position = Vector3(0.0, 0.06, -0.53)
	nose.material_override = pink_mat
	body_pivot.add_child(nose)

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

	var omni := OmniLight3D.new()
	omni.name = "MouseGlowLight3D"
	omni.light_color = Color("#ffd966")
	omni.light_energy = 1.4
	omni.omni_range = 3.6
	omni.position = Vector3(0.0, 0.45, 0.0)
	root.add_child(omni)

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
	var proc_mat := ParticleProcessMaterial.new()
	proc_mat.direction = Vector3(0.0, 1.0, 0.0)
	proc_mat.spread = 85.0
	proc_mat.initial_velocity_min = 1.4
	proc_mat.initial_velocity_max = 3.4
	proc_mat.gravity = Vector3(0.0, 2.2, 0.0)
	particles.process_material = proc_mat
	var puff_sphere := SphereMesh.new()
	puff_sphere.radius = 0.16
	puff_sphere.height = 0.32
	var puff_mat := StandardMaterial3D.new()
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mat.albedo_color = Color(0.88, 0.92, 0.85, 0.78)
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
	var proc_mat := ParticleProcessMaterial.new()
	proc_mat.direction = Vector3(0.0, 1.0, 0.0)
	proc_mat.spread = 55.0
	proc_mat.initial_velocity_min = 4.5
	proc_mat.initial_velocity_max = 8.5
	proc_mat.gravity = Vector3(0.0, -16.5, 0.0)
	particles.process_material = proc_mat
	var coin_cyl := CylinderMesh.new()
	coin_cyl.top_radius = 0.16
	coin_cyl.bottom_radius = 0.16
	coin_cyl.height = 0.045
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
	var proc_mat := ParticleProcessMaterial.new()
	proc_mat.direction = Vector3(0.0, 1.0, 0.0)
	proc_mat.spread = 45.0
	proc_mat.initial_velocity_min = 2.2
	proc_mat.initial_velocity_max = 5.4
	proc_mat.gravity = Vector3(0.0, 4.5, 0.0)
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
	var proc_mat := ParticleProcessMaterial.new()
	proc_mat.direction = Vector3(0.0, 1.0, 0.0)
	proc_mat.spread = 75.0
	proc_mat.initial_velocity_min = 3.2
	proc_mat.initial_velocity_max = 6.8
	proc_mat.gravity = Vector3(0.0, -14.0, 0.0)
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
