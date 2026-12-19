extends Node
## SkinRegistry.gd
## Autoload database statis 16 Skin Ular 3D (5 Tier Rarity), bobot Pure RNG Gacha,
## nilai Salvage, serta cache ShaderMaterial 3D prosedural.

enum Rarity {
	COMMON = 0,
	RARE = 1,
	EPIC = 2,
	LEGENDARY = 3,
	MYTHIC = 4
}

enum BodyShape {
	VOXEL_BEVEL = 0,
	CYLINDER_ORGANIC = 1,
	SPHERE_ROUND = 2,
	MECHA_PLATE = 3,
	CRYSTAL_PRISM = 4,
	FLOATING_ORB = 5
}

enum HeadAccessory {
	NONE = 0,
	CYBER_VISOR = 1,
	DEVIL_HORNS = 2,
	ICE_CROWN = 3,
	ROYAL_CROWN = 4,
	DRAGON_ANTLERS = 5,
	RETRO_ANTENNA = 6,
	VOID_HALO = 7,
	SERAPH_WINGS_HALO = 8
}

enum ShaderStyle {
	PBR_STANDARD = 0,
	MAGMA_PULSE = 1,
	HOLOGRAM_SCANLINE = 2,
	ASTRAL_VOID = 3,
	PRISMATIC_RAINBOW = 4
}

enum TrailType {
	NONE = 0,
	CYBER_PIXELS = 1,
	MAGMA_EMBERS = 2,
	FROST_SNOW = 3,
	GOLD_SPARKS = 4,
	JADE_MIST = 5,
	MATRIX_CODE = 6,
	VOID_NEBULA = 7,
	PRISMATIC_LIGHT = 8
}

const RARITY_INFO: Dictionary = {
	Rarity.COMMON: {
		"name": "COMMON",
		"weight": 550, # 55.0%
		"rate_text": "55.0%",
		"color": Color("#9eb382"),
		"salvage_coins": 20
	},
	Rarity.RARE: {
		"name": "RARE",
		"weight": 270, # 27.0%
		"rate_text": "27.0%",
		"color": Color("#3bc9db"),
		"salvage_coins": 45
	},
	Rarity.EPIC: {
		"name": "EPIC",
		"weight": 130, # 13.0%
		"rate_text": "13.0%",
		"color": Color("#cc5de8"),
		"salvage_coins": 110
	},
	Rarity.LEGENDARY: {
		"name": "LEGENDARY",
		"weight": 45, # 4.5%
		"rate_text": "4.5%",
		"color": Color("#ffd43b"),
		"salvage_coins": 300
	},
	Rarity.MYTHIC: {
		"name": "MYTHIC",
		"weight": 5, # 0.5%
		"rate_text": "0.5%",
		"color": Color("#ff3366"),
		"salvage_coins": 800
	}
}

var _ordered_ids: Array[String] = []
var _skins: Dictionary = {}
var _shader_cache: Dictionary = {}


func _ready() -> void:
	_register_all_16_skins()
	_precompile_shaders()


func _register_all_16_skins() -> void:
	_ordered_ids.clear()
	_skins.clear()

	var catalog: Array[Dictionary] = [
		# ================= COMMON (4 Skin — 55.0%) =================
		{
			"id": "nokia_classic_voxel",
			"name": "Nokia Classic Voxel",
			"rarity": Rarity.COMMON,
			"shape": BodyShape.VOXEL_BEVEL,
			"accessory": HeadAccessory.NONE,
			"shader": ShaderStyle.PBR_STANDARD,
			"trail": TrailType.NONE,
			"primary": Color("#1a2414"),
			"secondary": Color("#28381f"),
			"highlight": Color("#4e693d"),
			"metallic": 0.12,
			"roughness": 0.50,
			"emission_energy": 0.0,
			"lore": "Wujud piksel blok LCD hijau tua legendaris Nokia dalam balutan geometri voxel 3D klasik."
		},
		{
			"id": "desert_sand_viper",
			"name": "Desert Sand Viper",
			"rarity": Rarity.COMMON,
			"shape": BodyShape.CYLINDER_ORGANIC,
			"accessory": HeadAccessory.NONE,
			"shader": ShaderStyle.PBR_STANDARD,
			"trail": TrailType.NONE,
			"primary": Color("#d4a359"),
			"secondary": Color("#6e4720"),
			"highlight": Color("#efd09e"),
			"metallic": 0.08,
			"roughness": 0.62,
			"emission_energy": 0.0,
			"lore": "Ular beludak padang pasir bersisik silinder dengan pola belang kamuflase bukit pasir."
		},
		{
			"id": "arctic_snow_worm",
			"name": "Arctic Snow Worm",
			"rarity": Rarity.COMMON,
			"shape": BodyShape.SPHERE_ROUND,
			"accessory": HeadAccessory.NONE,
			"shader": ShaderStyle.PBR_STANDARD,
			"trail": TrailType.NONE,
			"primary": Color("#eef7ff"),
			"secondary": Color("#8ecae6"),
			"highlight": Color("#ffffff"),
			"metallic": 0.15,
			"roughness": 0.28,
			"emission_energy": 0.12,
			"lore": "Ular salju kutub utara dengan ruas bulat sehalus porselen es musim dingin."
		},
		{
			"id": "jungle_bamboo_snake",
			"name": "Jungle Bamboo Snake",
			"rarity": Rarity.COMMON,
			"shape": BodyShape.CYLINDER_ORGANIC,
			"accessory": HeadAccessory.NONE,
			"shader": ShaderStyle.PBR_STANDARD,
			"trail": TrailType.NONE,
			"primary": Color("#2e8b57"),
			"secondary": Color("#1f613d"),
			"highlight": Color("#d8f3a0"),
			"metallic": 0.10,
			"roughness": 0.44,
			"emission_energy": 0.0,
			"lore": "Penjaga hutan hujan tropis dengan ruas silinder menyerupai batang bambu zamrud."
		},

		# ================= RARE (4 Skin — 27.0%) =================
		{
			"id": "titanium_mecha_mk1",
			"name": "Titanium Mecha MK-I",
			"rarity": Rarity.RARE,
			"shape": BodyShape.MECHA_PLATE,
			"accessory": HeadAccessory.NONE,
			"shader": ShaderStyle.PBR_STANDARD,
			"trail": TrailType.NONE,
			"primary": Color("#adb5bd"),
			"secondary": Color("#495057"),
			"highlight": Color("#4dabf7"),
			"metallic": 0.90,
			"roughness": 0.20,
			"emission_energy": 0.85,
			"lore": "Unit ular taktis berlapis armor baja titanium dengan inti indikator reaktor biru."
		},
		{
			"id": "ruby_crystal_serpent",
			"name": "Ruby Crystal Serpent",
			"rarity": Rarity.RARE,
			"shape": BodyShape.CRYSTAL_PRISM,
			"accessory": HeadAccessory.NONE,
			"shader": ShaderStyle.PBR_STANDARD,
			"trail": TrailType.NONE,
			"primary": Color("#e03131"),
			"secondary": Color("#961b1b"),
			"highlight": Color("#ff8787"),
			"metallic": 0.55,
			"roughness": 0.14,
			"emission_energy": 0.55,
			"lore": "Terbentuk dari rangkaian batu permata rubi oktahedron tajam yang memantulkan cahaya."
		},
		{
			"id": "toxic_neon_hazard",
			"name": "Toxic Neon Hazard",
			"rarity": Rarity.RARE,
			"shape": BodyShape.MECHA_PLATE,
			"accessory": HeadAccessory.NONE,
			"shader": ShaderStyle.PBR_STANDARD,
			"trail": TrailType.NONE,
			"primary": Color("#161917"),
			"secondary": Color("#212622"),
			"highlight": Color("#39ff14"),
			"metallic": 0.35,
			"roughness": 0.38,
			"emission_energy": 1.80,
			"lore": "Serpent eksperimen bio-lab berbalut karbon hitam dengan garis neon hijau radioaktif."
		},
		{
			"id": "royal_amethyst_cobra",
			"name": "Royal Amethyst Cobra",
			"rarity": Rarity.RARE,
			"shape": BodyShape.CYLINDER_ORGANIC,
			"accessory": HeadAccessory.NONE,
			"shader": ShaderStyle.PBR_STANDARD,
			"trail": TrailType.NONE,
			"primary": Color("#6741d9"),
			"secondary": Color("#3b208c"),
			"highlight": Color("#fcc419"),
			"metallic": 0.72,
			"roughness": 0.24,
			"emission_energy": 0.45,
			"lore": "Kobra bangsawan berwarna batu kecubung ungu metalik berhias cincin punggung emas."
		},

		# ================= EPIC (3 Skin — 13.0%) =================
		{
			"id": "cyberpunk_visor_viper",
			"name": "Cyberpunk Visor Viper",
			"rarity": Rarity.EPIC,
			"shape": BodyShape.MECHA_PLATE,
			"accessory": HeadAccessory.CYBER_VISOR,
			"shader": ShaderStyle.PBR_STANDARD,
			"trail": TrailType.CYBER_PIXELS,
			"primary": Color("#101426"),
			"secondary": Color("#0b7285"),
			"highlight": Color("#f72585"),
			"metallic": 0.78,
			"roughness": 0.20,
			"emission_energy": 1.65,
			"lore": "Pemburu siber masa depan lengkap dengan Kacamata Cyber Visor neon & jejak piksel digital."
		},
		{
			"id": "inferno_magma_wyrm",
			"name": "Inferno Magma Wyrm",
			"rarity": Rarity.EPIC,
			"shape": BodyShape.VOXEL_BEVEL,
			"accessory": HeadAccessory.DEVIL_HORNS,
			"shader": ShaderStyle.MAGMA_PULSE,
			"trail": TrailType.MAGMA_EMBERS,
			"primary": Color("#2b1410"),
			"secondary": Color("#ff4500"),
			"highlight": Color("#ffae00"),
			"metallic": 0.20,
			"roughness": 0.55,
			"emission_energy": 1.90,
			"lore": "Naga bawah tanah bertanduk iblis dengan shader lahar vulkanik berdenyut & jejak bara api."
		},
		{
			"id": "frostbite_glacier_drake",
			"name": "Frostbite Glacier Drake",
			"rarity": Rarity.EPIC,
			"shape": BodyShape.CRYSTAL_PRISM,
			"accessory": HeadAccessory.ICE_CROWN,
			"shader": ShaderStyle.PBR_STANDARD,
			"trail": TrailType.FROST_SNOW,
			"primary": Color("#74c0fc"),
			"secondary": Color("#339af0"),
			"highlight": Color("#e7f5ff"),
			"metallic": 0.60,
			"roughness": 0.08,
			"emission_energy": 1.10,
			"lore": "Naga gletser abadi bermahkota kristal es tajam yang menebarkan badai butiran salju."
		},

		# ================= LEGENDARY (3 Skin — 4.5%) =================
		{
			"id": "golden_pharaoh_king",
			"name": "Golden Pharaoh King",
			"rarity": Rarity.LEGENDARY,
			"shape": BodyShape.VOXEL_BEVEL,
			"accessory": HeadAccessory.ROYAL_CROWN,
			"shader": ShaderStyle.PBR_STANDARD,
			"trail": TrailType.GOLD_SPARKS,
			"primary": Color("#ffd43b"),
			"secondary": Color("#1c5d99"),
			"highlight": Color("#fff3bf"),
			"metallic": 0.98,
			"roughness": 0.12,
			"emission_energy": 0.85,
			"lore": "Raja Ular Firaun berlapis Emas Murni 24K & Lapis Lazuli, mengenakan Mahkota Kerajaan 3D."
		},
		{
			"id": "jade_celestial_dragon",
			"name": "Jade Celestial Dragon",
			"rarity": Rarity.LEGENDARY,
			"shape": BodyShape.CYLINDER_ORGANIC,
			"accessory": HeadAccessory.DRAGON_ANTLERS,
			"shader": ShaderStyle.PBR_STANDARD,
			"trail": TrailType.JADE_MIST,
			"primary": Color("#20c997"),
			"secondary": Color("#099268"),
			"highlight": Color("#ffd43b"),
			"metallic": 0.65,
			"roughness": 0.18,
			"emission_energy": 0.95,
			"lore": "Naga Langit Giok bertanduk rusa emas, berkumis naga 3D, dan meninggalkan kabut energi zamrud."
		},
		{
			"id": "matrix_hologram_3310",
			"name": "Matrix Hologram 3310",
			"rarity": Rarity.LEGENDARY,
			"shape": BodyShape.VOXEL_BEVEL,
			"accessory": HeadAccessory.RETRO_ANTENNA,
			"shader": ShaderStyle.HOLOGRAM_SCANLINE,
			"trail": TrailType.MATRIX_CODE,
			"primary": Color("#00ff66"),
			"secondary": Color("#008f39"),
			"highlight": Color("#b2f2bb"),
			"metallic": 0.30,
			"roughness": 0.15,
			"emission_energy": 2.0,
			"lore": "Proyeksi hologram scanline 3D transparan berantena Nokia klasik dengan jejak kode matriks."
		},

		# ================= MYTHIC / SECRET (2 Skin — 0.5%) =================
		{
			"id": "astral_void_ouroboros",
			"name": "Astral Void Ouroboros",
			"rarity": Rarity.MYTHIC,
			"shape": BodyShape.FLOATING_ORB,
			"accessory": HeadAccessory.VOID_HALO,
			"shader": ShaderStyle.ASTRAL_VOID,
			"trail": TrailType.VOID_NEBULA,
			"primary": Color("#19082b"),
			"secondary": Color("#5f3dc4"),
			"highlight": Color("#e599f7"),
			"metallic": 0.85,
			"roughness": 0.12,
			"emission_energy": 2.2,
			"lore": "Entitas kosmik pemakan bintang berupa bola energi mengambang ber-cincin Halo Void & nebula."
		},
		{
			"id": "prismatic_omega_seraph",
			"name": "Prismatic Omega Seraph",
			"rarity": Rarity.MYTHIC,
			"shape": BodyShape.CRYSTAL_PRISM,
			"accessory": HeadAccessory.SERAPH_WINGS_HALO,
			"shader": ShaderStyle.PRISMATIC_RAINBOW,
			"trail": TrailType.PRISMATIC_LIGHT,
			"primary": Color("#ffffff"),
			"secondary": Color("#ffd43b"),
			"highlight": Color("#ff758f"),
			"metallic": 0.90,
			"roughness": 0.08,
			"emission_energy": 2.0,
			"lore": "Wujud tertinggi bersayap cahaya 3D & Halo Emas dengan shader bias spektrum pelangi iridescent."
		}
	]

	for i in range(catalog.size()):
		var entry: Dictionary = catalog[i]
		var sid: String = str(entry["id"])
		entry["index"] = i
		_ordered_ids.append(sid)
		_skins[sid] = entry


func _precompile_shaders() -> void:
	# 1. Magma Pulse Shader
	var magma_sh := Shader.new()
	magma_sh.code = """
shader_type spatial;
void fragment() {
	float wave = sin(VERTEX.x * 11.0 + TIME * 3.5) * cos(VERTEX.z * 11.0 - TIME * 2.8);
	float crack = smoothstep(0.15, 0.75, wave * 0.5 + 0.5);
	vec3 rock = vec3(0.12, 0.05, 0.04);
	vec3 lava = mix(vec3(0.95, 0.22, 0.02), vec3(1.0, 0.78, 0.12), crack);
	ALBEDO = mix(rock, lava, crack * 0.75);
	ROUGHNESS = mix(0.65, 0.2, crack);
	METALLIC = 0.15;
	EMISSION = lava * (crack * 2.2 + 0.25);
}
"""
	_shader_cache[ShaderStyle.MAGMA_PULSE] = magma_sh

	# 2. Hologram Scanline Shader
	var holo_sh := Shader.new()
	holo_sh.code = """
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha;
void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float scan = 0.55 + 0.45 * sin(VERTEX.y * 34.0 + TIME * 9.0);
	vec3 holo_col = vec3(0.08, 1.0, 0.45);
	ALBEDO = holo_col * 0.35;
	ROUGHNESS = 0.1;
	METALLIC = 0.3;
	EMISSION = holo_col * (fresnel * 2.4 + scan * 0.85);
	ALPHA = clamp(0.48 + fresnel * 0.45 + scan * 0.12, 0.45, 0.94);
}
"""
	_shader_cache[ShaderStyle.HOLOGRAM_SCANLINE] = holo_sh

	# 3. Astral Void Cosmic Shader
	var void_sh := Shader.new()
	void_sh.code = """
shader_type spatial;
void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	float stars = smoothstep(0.92, 0.99, sin(VERTEX.x * 29.0 + TIME * 1.7) * cos(VERTEX.y * 31.0 - TIME * 1.3));
	vec3 core = vec3(0.04, 0.01, 0.09);
	vec3 rim = vec3(0.68, 0.25, 1.0);
	ALBEDO = core + rim * fresnel * 0.4;
	METALLIC = 0.8;
	ROUGHNESS = 0.14;
	EMISSION = rim * (fresnel * 2.8) + vec3(0.95, 0.85, 1.0) * (stars * 2.5);
}
"""
	_shader_cache[ShaderStyle.ASTRAL_VOID] = void_sh

	# 4. Prismatic Rainbow Iridescent Shader
	var prism_sh := Shader.new()
	prism_sh.code = """
shader_type spatial;
void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float phase = (1.0 - ndv) * 5.2 + TIME * 2.2 + (VERTEX.x + VERTEX.y) * 1.5;
	vec3 rainbow = 0.55 + 0.45 * cos(vec3(0.0, 2.094, 4.188) + phase);
	ALBEDO = mix(vec3(0.95, 0.96, 1.0), rainbow, 0.65);
	METALLIC = 0.88;
	ROUGHNESS = 0.08;
	EMISSION = rainbow * (0.75 + pow(1.0 - ndv, 2.0) * 1.65);
}
"""
	_shader_cache[ShaderStyle.PRISMATIC_RAINBOW] = prism_sh


func get_all_skin_ids() -> Array[String]:
	return _ordered_ids.duplicate()


func get_skin_count() -> int:
	return _ordered_ids.size()


func has_skin(skin_id: String) -> bool:
	return _skins.has(skin_id)


func get_skin_data(skin_id: String) -> Dictionary:
	if _skins.has(skin_id):
		return _skins[skin_id] as Dictionary
	return _skins["nokia_classic_voxel"] as Dictionary


func get_skin_index(skin_id: String) -> int:
	if _skins.has(skin_id):
		var d: Dictionary = _skins[skin_id]
		return int(d.get("index", 0))
	return 0


func get_skin_id_by_index(idx: int) -> String:
	if idx >= 0 and idx < _ordered_ids.size():
		return _ordered_ids[idx]
	return "nokia_classic_voxel"


func get_skins_by_rarity(rarity_tier: int) -> Array[String]:
	var list: Array[String] = []
	for sid: String in _ordered_ids:
		var d: Dictionary = _skins[sid]
		if int(d.get("rarity", Rarity.COMMON)) == rarity_tier:
			list.append(sid)
	return list


func get_rarity_name(rarity_tier: int) -> String:
	var info: Dictionary = RARITY_INFO.get(rarity_tier, RARITY_INFO[Rarity.COMMON])
	return str(info.get("name", "COMMON"))


func get_rarity_rate_text(rarity_tier: int) -> String:
	var info: Dictionary = RARITY_INFO.get(rarity_tier, RARITY_INFO[Rarity.COMMON])
	return str(info.get("rate_text", "55.0%"))


func get_rarity_color(rarity_tier: int) -> Color:
	var info: Dictionary = RARITY_INFO.get(rarity_tier, RARITY_INFO[Rarity.COMMON])
	return info.get("color", Color("#9eb382")) as Color


func get_salvage_value(rarity_tier: int) -> int:
	var info: Dictionary = RARITY_INFO.get(rarity_tier, RARITY_INFO[Rarity.COMMON])
	return int(info.get("salvage_coins", 20))


func build_skin_material(skin_id: String, use_secondary: bool = false, is_highlight: bool = false) -> Material:
	var cfg: Dictionary = get_skin_data(skin_id)
	var sh_style: int = int(cfg.get("shader", ShaderStyle.PBR_STANDARD))

	if not is_highlight and sh_style != ShaderStyle.PBR_STANDARD and _shader_cache.has(sh_style):
		var sm := ShaderMaterial.new()
		sm.shader = _shader_cache[sh_style] as Shader
		return sm

	var mat := StandardMaterial3D.new()
	var col_key: String = "highlight" if is_highlight else ("secondary" if use_secondary else "primary")
	var col: Color = cfg.get(col_key, Color("#1a2414")) as Color
	mat.albedo_color = col
	mat.metallic = float(cfg.get("metallic", 0.15))
	mat.roughness = float(cfg.get("roughness", 0.45))

	var em_energy: float = float(cfg.get("emission_energy", 0.0))
	if is_highlight and em_energy > 0.05:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = em_energy
	elif not is_highlight and em_energy >= 0.9:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = em_energy * 0.32

	return mat
