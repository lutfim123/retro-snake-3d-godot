extends Node
## SaveManager.gd
## Autoload singleton penyimpan data persisten terenkripsi (AES-256 open_encrypted_with_pass + raw SHA-256 seal).
## Setiap perangkat/HP secara otomatis menghasilkan 1 Player ID kriptografis unik (SNK-XXXX-XXXX dari >1 Triliun kombinasi).
## Argumen CLI opsional --profile=B tetap didukung khusus jika ingin menguji 2 jendela sekaligus di 1 PC.

signal data_saved
signal profile_switched(new_slot: String)

const SAVE_PATH_MAIN: String = "user://snake3d_save.dat"
const BACKUP_PATH_MAIN: String = "user://snake3d_save.bak"
const SAVE_PATH_ALT: String = "user://snake3d_save_B.dat"
const BACKUP_PATH_ALT: String = "user://snake3d_save_B.bak"

const SAVE_HEADER_PREFIX: String = "SNK3D_SEAL_V2:"
const SAVE_SECRET_KEY: String = "RetroSnake3D_Godot4_OfflineKey_v1!"
const SAFE_ID_CHARS: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

var active_profile_slot: String = "A"
var data: Dictionary = {}


func _ready() -> void:
	_detect_cli_profile_override()
	load_game()


func _detect_cli_profile_override() -> void:
	var all_args: PackedStringArray = OS.get_cmdline_args()
	all_args.append_array(OS.get_cmdline_user_args())
	for arg: String in all_args:
		var upper: String = arg.to_upper()
		if upper == "--PROFILE=B" or upper == "--PROFILE=2":
			active_profile_slot = "B"
			return


func _get_active_save_path() -> String:
	return SAVE_PATH_ALT if active_profile_slot == "B" else SAVE_PATH_MAIN


func _get_active_backup_path() -> String:
	return BACKUP_PATH_ALT if active_profile_slot == "B" else BACKUP_PATH_MAIN


func switch_profile_slot(slot: String) -> void:
	var target: String = "B" if slot.to_upper() == "B" else "A"
	if target == active_profile_slot:
		return
	save_game()
	active_profile_slot = target
	load_game()
	profile_switched.emit(active_profile_slot)


func toggle_demo_profile_slot() -> String:
	var next_slot: String = "B" if active_profile_slot == "A" else "A"
	switch_profile_slot(next_slot)
	return active_profile_slot


func get_player_id() -> String:
	return str(data.get("player_profile", {}).get("player_id", "SNK-0000-0000"))


func _create_default_data() -> Dictionary:
	var disp_name: String = "Player"
	return {
		"version": 2,
		"player_profile": {
			"player_id": _generate_player_id(),
			"display_name": disp_name,
			"created_unix": int(Time.get_unix_time_from_system())
		},
		"progression": {
			"unlocked_level": 1,
			"high_score": 0,
			"level_high_scores": {
				"1": 0,
				"2": 0,
				"3": 0
			},
			"total_games_played": 0,
			"total_apples_eaten": 0,
			"total_mice_caught": 0
		},
		"economy": {
			"coins": 100,
			"lifetime_coins_earned": 100,
			"lifetime_coins_wagered": 0,
			"lifetime_coins_won": 0
		},
		"inventory": {
			"equipped_skin_id": "nokia_classic_voxel",
			"owned_skins": {
				"nokia_classic_voxel": 1
			},
			"total_gacha_pulls": 0
		},
		"trade_security": {
			"active_escrow": {},
			"redeemed_nonces": [],
			"trade_history": []
		},
		"settings": {
			"sfx_muted": false,
			"bgm_muted": false,
			"fullscreen": false,
			"graphics_quality": "medium" if OS.get_name() == "Android" else "high"
		}
	}


func _generate_player_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var rand_bytes := PackedByteArray()
	var crypto := Crypto.new()
	if crypto != null:
		rand_bytes = crypto.generate_random_bytes(8)
	while rand_bytes.size() < 8:
		rand_bytes.append(rng.randi_range(0, 255))
	var ticks: int = Time.get_ticks_usec()
	var part_a: String = ""
	var part_b: String = ""
	var char_count: int = SAFE_ID_CHARS.length()
	for i in range(4):
		var idx_a: int = absi(int(rand_bytes[i]) + rng.randi_range(0, 1024) + int(ticks & 0xFF)) % char_count
		var idx_b: int = absi(int(rand_bytes[i + 4]) + rng.randi_range(0, 1024) + int((ticks >> 8) & 0xFF)) % char_count
		part_a += SAFE_ID_CHARS[idx_a]
		part_b += SAFE_ID_CHARS[idx_b]
	return "SNK-%s-%s" % [part_a, part_b]


func load_game() -> void:
	var save_p: String = _get_active_save_path()
	var bak_p: String = _get_active_backup_path()
	var defaults: Dictionary = _create_default_data()

	if not FileAccess.file_exists(save_p) and not FileAccess.file_exists(bak_p):
		data = defaults
		save_game()
		return

	var loaded_dict: Dictionary = _read_encrypted_file(save_p)
	if loaded_dict.is_empty() and FileAccess.file_exists(bak_p):
		loaded_dict = _read_encrypted_file(bak_p)

	if loaded_dict.is_empty():
		data = defaults
		save_game()
		return

	data = _sanitize_numeric_types(_merge_defaults(defaults, loaded_dict))
	if str(data["player_profile"].get("player_id", "")).is_empty():
		data["player_profile"]["player_id"] = _generate_player_id()


func save_game() -> void:
	if data.is_empty():
		data = _create_default_data()

	var save_p: String = _get_active_save_path()
	var bak_p: String = _get_active_backup_path()

	var payload_copy: Dictionary = data.duplicate(true)
	payload_copy.erase("integrity_hash")

	# Verifikasi SHA-256 langsung atas string JSON mentah (anti bug konversi float JSON.parse_string!)
	var raw_json: String = JSON.stringify(payload_copy)
	var seal: String = (raw_json + SAVE_SECRET_KEY).sha256_text()
	var final_blob: String = SAVE_HEADER_PREFIX + seal + "\n" + raw_json

	var file := FileAccess.open_encrypted_with_pass(save_p, FileAccess.WRITE, SAVE_SECRET_KEY)
	if file != null:
		file.store_string(final_blob)
		file.close()

	var backup := FileAccess.open_encrypted_with_pass(bak_p, FileAccess.WRITE, SAVE_SECRET_KEY)
	if backup != null:
		backup.store_string(final_blob)
		backup.close()

	data_saved.emit()


func _read_encrypted_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open_encrypted_with_pass(path, FileAccess.READ, SAVE_SECRET_KEY)
	if file == null:
		return {}
	var content: String = file.get_as_text()
	file.close()
	if content.is_empty():
		return {}

	var raw_json: String = content
	if content.begins_with(SAVE_HEADER_PREFIX):
		var newline_pos: int = content.find("\n")
		if newline_pos < 0:
			return {}
		var header_line: String = content.substr(0, newline_pos)
		var stored_seal: String = header_line.substr(SAVE_HEADER_PREFIX.length()).strip_edges()
		raw_json = content.substr(newline_pos + 1)
		var expected_seal: String = (raw_json + SAVE_SECRET_KEY).sha256_text()
		if stored_seal != expected_seal:
			return {}

	var parsed: Variant = JSON.parse_string(raw_json)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}

	var dict_data: Dictionary = parsed
	dict_data.erase("integrity_hash")
	return dict_data


func _merge_defaults(defaults: Dictionary, loaded: Dictionary) -> Dictionary:
	var result: Dictionary = defaults.duplicate(true)
	for key_var in loaded.keys():
		if result.has(key_var) and typeof(result[key_var]) == TYPE_DICTIONARY and typeof(loaded[key_var]) == TYPE_DICTIONARY:
			result[key_var] = _merge_defaults(result[key_var] as Dictionary, loaded[key_var] as Dictionary)
		else:
			result[key_var] = loaded[key_var]
	return result


## Mengembalikan nilai numerik bulat yang diubah menjadi float oleh JSON.parse_string kembali ke int murni.
func _sanitize_numeric_types(d: Dictionary) -> Dictionary:
	if d.has("economy") and typeof(d["economy"]) == TYPE_DICTIONARY:
		var eco: Dictionary = d["economy"]
		for k in ["coins", "lifetime_coins_earned", "lifetime_coins_wagered", "lifetime_coins_won"]:
			if eco.has(k):
				eco[k] = int(eco[k])
	if d.has("progression") and typeof(d["progression"]) == TYPE_DICTIONARY:
		var prog: Dictionary = d["progression"]
		for k in ["unlocked_level", "high_score", "total_games_played", "total_apples_eaten", "total_mice_caught"]:
			if prog.has(k):
				prog[k] = int(prog[k])
	if d.has("inventory") and typeof(d["inventory"]) == TYPE_DICTIONARY:
		var inv: Dictionary = d["inventory"]
		inv["total_gacha_pulls"] = int(inv.get("total_gacha_pulls", 0))
		if inv.has("owned_skins") and typeof(inv["owned_skins"]) == TYPE_DICTIONARY:
			var owned: Dictionary = inv["owned_skins"]
			var clean_owned: Dictionary = {}
			for sk_var in owned.keys():
				var sk: String = str(sk_var)
				var cnt: int = int(owned[sk_var])
				if cnt > 0:
					clean_owned[sk] = cnt
			inv["owned_skins"] = clean_owned
	return d


func get_high_score() -> int:
	return int(data["progression"].get("high_score", 0))


func update_high_score(new_score: int, level_idx: int = 1) -> bool:
	var is_new_record: bool = false
	var current_global: int = get_high_score()
	if new_score > current_global:
		data["progression"]["high_score"] = new_score
		is_new_record = true

	var level_key: String = str(level_idx)
	var level_scores: Dictionary = data["progression"]["level_high_scores"]
	var current_level_best: int = int(level_scores.get(level_key, 0))
	if new_score > current_level_best:
		level_scores[level_key] = new_score

	if is_new_record or new_score > current_level_best:
		save_game()
	return is_new_record


func record_apple_eaten() -> void:
	data["progression"]["total_apples_eaten"] = int(data["progression"].get("total_apples_eaten", 0)) + 1


func record_game_finished() -> void:
	data["progression"]["total_games_played"] = int(data["progression"].get("total_games_played", 0)) + 1
	save_game()


func get_equipped_skin_id() -> String:
	return str(data["inventory"].get("equipped_skin_id", "nokia_classic_voxel"))


func get_unlocked_level() -> int:
	return clampi(int(data["progression"].get("unlocked_level", 1)), 1, 3)


func unlock_level(level_num: int) -> bool:
	var clamped: int = clampi(level_num, 1, 3)
	var current_unlocked: int = get_unlocked_level()
	if clamped > current_unlocked:
		data["progression"]["unlocked_level"] = clamped
		save_game()
		return true
	return false


func record_mouse_caught() -> void:
	data["progression"]["total_mice_caught"] = int(data["progression"].get("total_mice_caught", 0)) + 1
	save_game()
