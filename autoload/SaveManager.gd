extends Node
## SaveManager.gd
## Autoload singleton penyimpan data persisten terenkripsi sesuai kontrak PRD_00_Master_Overview.md.

signal data_saved

const SAVE_PATH: String = "user://snake3d_save.dat"
const BACKUP_SAVE_PATH: String = "user://snake3d_save.bak"
const SAVE_SECRET_KEY: String = "RetroSnake3D_Godot4_OfflineKey_v1!"
const SAFE_ID_CHARS: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

var data: Dictionary = {}


func _ready() -> void:
	load_game()


func _create_default_data() -> Dictionary:
	return {
		"version": 1,
		"player_profile": {
			"player_id": _generate_player_id(),
			"display_name": "Player_1",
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
	var part_a := ""
	var part_b := ""
	var char_count := SAFE_ID_CHARS.length()
	for i in range(4):
		part_a += SAFE_ID_CHARS[rng.randi_range(0, char_count - 1)]
		part_b += SAFE_ID_CHARS[rng.randi_range(0, char_count - 1)]
	return "SNK-%s-%s" % [part_a, part_b]


func load_game() -> void:
	var defaults := _create_default_data()
	if not FileAccess.file_exists(SAVE_PATH):
		data = defaults
		save_game()
		return

	var loaded_dict := _read_encrypted_file(SAVE_PATH)
	if loaded_dict.is_empty() and FileAccess.file_exists(BACKUP_SAVE_PATH):
		loaded_dict = _read_encrypted_file(BACKUP_SAVE_PATH)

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

	var payload_copy := data.duplicate(true)
	payload_copy.erase("integrity_hash")
	var raw_json := JSON.stringify(payload_copy)
	var seal := (raw_json + SAVE_SECRET_KEY).sha256_text()
	payload_copy["integrity_hash"] = seal

	var final_json := JSON.stringify(payload_copy)
	var file := FileAccess.open_encrypted_with_pass(SAVE_PATH, FileAccess.WRITE, SAVE_SECRET_KEY)
	if file != null:
		file.store_string(final_json)
		file.close()

	var backup := FileAccess.open_encrypted_with_pass(BACKUP_SAVE_PATH, FileAccess.WRITE, SAVE_SECRET_KEY)
	if backup != null:
		backup.store_string(final_json)
		backup.close()

	data_saved.emit()


func _read_encrypted_file(path: String) -> Dictionary:
	var file := FileAccess.open_encrypted_with_pass(path, FileAccess.READ, SAVE_SECRET_KEY)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	if text.is_empty():
		return {}

	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}

	var dict_data: Dictionary = parsed
	var stored_hash := str(dict_data.get("integrity_hash", ""))
	if not stored_hash.is_empty():
		var check_copy := dict_data.duplicate(true)
		check_copy.erase("integrity_hash")
		var expected_hash := (JSON.stringify(check_copy) + SAVE_SECRET_KEY).sha256_text()
		if stored_hash != expected_hash:
			return {}

	dict_data.erase("integrity_hash")
	return dict_data


func _merge_defaults(defaults: Dictionary, loaded: Dictionary) -> Dictionary:
	var result := defaults.duplicate(true)
	for key in loaded.keys():
		if result.has(key) and typeof(result[key]) == TYPE_DICTIONARY and typeof(loaded[key]) == TYPE_DICTIONARY:
			result[key] = _merge_defaults(result[key], loaded[key])
		else:
			result[key] = loaded[key]
	return result


func get_high_score() -> int:
	return int(data["progression"].get("high_score", 0))


func update_high_score(new_score: int, level_idx: int = 1) -> bool:
	var is_new_record := false
	var current_global := get_high_score()
	if new_score > current_global:
		data["progression"]["high_score"] = new_score
		is_new_record = true

	var level_key := str(level_idx)
	var level_scores: Dictionary = data["progression"]["level_high_scores"]
	var current_level_best := int(level_scores.get(level_key, 0))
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
	var clamped := clampi(level_num, 1, 3)
	var current_unlocked := get_unlocked_level()
	if clamped > current_unlocked:
		data["progression"]["unlocked_level"] = clamped
		save_game()
		return true
	return false


func record_mouse_caught() -> void:
	data["progression"]["total_mice_caught"] = int(data["progression"].get("total_mice_caught", 0)) + 1
	save_game()
