extends Node
## SaveManager.gd
## Autoload singleton penyimpan data persisten terenkripsi (open_encrypted_with_pass + SHA-256 integrity seal)
## sesuai kontrak PRD_00_Master_Overview.md, dilengkapi fitur Multi-Profil Lokal (Profil A & Profil B)
## untuk demo presentasi barter offline di 1 komputer maupun via argumen CLI --profile=B.

signal data_saved
signal profile_switched(new_slot: String)

const SAVE_PATH_A: String = "user://snake3d_save.dat"
const BACKUP_PATH_A: String = "user://snake3d_save.bak"
const SAVE_PATH_B: String = "user://snake3d_save_B.dat"
const BACKUP_PATH_B: String = "user://snake3d_save_B.bak"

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
	return SAVE_PATH_B if active_profile_slot == "B" else SAVE_PATH_A


func _get_active_backup_path() -> String:
	return BACKUP_PATH_B if active_profile_slot == "B" else BACKUP_PATH_A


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
	var disp_name: String = "Player_B" if active_profile_slot == "B" else "Player_A"
	return {
		"version": 1,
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
			"graphics_quality": "high"
		}
	}


func _generate_player_id() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var crypto := Crypto.new()
	var rand_bytes: PackedByteArray = crypto.generate_random_bytes(8)
	var part_a: String = ""
	var part_b: String = ""
	var char_count: int = SAFE_ID_CHARS.length()
	for i in range(4):
		var idx_a: int = (int(rand_bytes[i]) + rng.randi_range(0, 255)) % char_count
		var idx_b: int = (int(rand_bytes[i + 4]) + rng.randi_range(0, 255)) % char_count
		part_a += SAFE_ID_CHARS[idx_a]
		part_b += SAFE_ID_CHARS[idx_b]
	return "SNK-%s-%s" % [part_a, part_b]


func load_game() -> void:
	var save_p: String = _get_active_save_path()
	var bak_p: String = _get_active_backup_path()
	var defaults: Dictionary = _create_default_data()

	if not FileAccess.file_exists(save_p):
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

	data = _merge_defaults(defaults, loaded_dict)
	if str(data["player_profile"].get("player_id", "")).is_empty():
		data["player_profile"]["player_id"] = _generate_player_id()


func save_game() -> void:
	if data.is_empty():
		data = _create_default_data()

	var save_p: String = _get_active_save_path()
	var bak_p: String = _get_active_backup_path()

	var payload_copy: Dictionary = data.duplicate(true)
	payload_copy.erase("integrity_hash")
	var raw_json: String = JSON.stringify(payload_copy)
	var seal: String = (raw_json + SAVE_SECRET_KEY).sha256_text()
	payload_copy["integrity_hash"] = seal

	var final_json: String = JSON.stringify(payload_copy)
	var file := FileAccess.open_encrypted_with_pass(save_p, FileAccess.WRITE, SAVE_SECRET_KEY)
	if file != null:
		file.store_string(final_json)
		file.close()

	var backup := FileAccess.open_encrypted_with_pass(bak_p, FileAccess.WRITE, SAVE_SECRET_KEY)
	if backup != null:
		backup.store_string(final_json)
		backup.close()

	data_saved.emit()


func _read_encrypted_file(path: String) -> Dictionary:
	var file := FileAccess.open_encrypted_with_pass(path, FileAccess.READ, SAVE_SECRET_KEY)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	if text.is_empty():
		return {}

	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}

	var dict_data: Dictionary = parsed
	var stored_hash: String = str(dict_data.get("integrity_hash", ""))
	if not stored_hash.is_empty():
		var check_copy: Dictionary = dict_data.duplicate(true)
		check_copy.erase("integrity_hash")
		var expected_hash: String = (JSON.stringify(check_copy) + SAVE_SECRET_KEY).sha256_text()
		if stored_hash != expected_hash:
			return {}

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
