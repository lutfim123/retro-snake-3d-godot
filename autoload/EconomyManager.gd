extends Node
## EconomyManager.gd
## Autoload pengelola siklus ekonomi tertutup Snake Coins (modal murni dari bermain Snake 3D),
## kalkulasi hadiah gameplay, kontrak taruhan Pre-Run Wager, serta pencatatan statistik kasino.

signal coins_changed(new_balance: int, delta: int)
signal wager_updated(wager_data: Dictionary)
signal wager_won_mid_run(payout: int)

# Tabel Reward Koin Berdasarkan Level (Level 1, 2, 3)
const APPLE_COINS_BY_LEVEL := {1: 5, 2: 10, 3: 18}
const STREAK_5_COINS_BY_LEVEL := {1: 15, 2: 25, 3: 40}
const RARE_MOUSE_COINS_BY_LEVEL := {1: 40, 2: 65, 3: 100}
const LEVEL_CLEAR_COINS_BY_LEVEL := {1: 50, 2: 100, 3: 0}
const NEW_HIGH_SCORE_BONUS_COINS: int = 75

var active_wager: Dictionary = _make_empty_wager()


func _ready() -> void:
	active_wager = _make_empty_wager()


func _make_empty_wager() -> Dictionary:
	return {
		"active": false,
		"contract_id": "none",
		"title": "Mode Reguler",
		"bet_amount": 0,
		"target_apples": 0,
		"current_apples": 0,
		"payout": 0,
		"status": "NONE" # NONE, IN_PROGRESS, WON, LOST
	}


func get_coins() -> int:
	return maxi(0, int(SaveManager.data.get("economy", {}).get("coins", 0)))


func can_afford(amount: int) -> bool:
	return amount >= 0 and get_coins() >= amount


func add_coins(amount: int, is_wager_or_casino_win: bool = false, save_now: bool = true) -> void:
	if amount <= 0:
		return
	var eco: Dictionary = SaveManager.data["economy"]
	var new_bal := maxi(0, int(eco.get("coins", 0)) + amount)
	eco["coins"] = new_bal
	eco["lifetime_coins_earned"] = int(eco.get("lifetime_coins_earned", 0)) + amount
	if is_wager_or_casino_win:
		eco["lifetime_coins_won"] = int(eco.get("lifetime_coins_won", 0)) + amount
	if save_now:
		SaveManager.save_game()
	coins_changed.emit(new_bal, amount)


func spend_coins(amount: int, is_wager_or_casino_bet: bool = false, save_now: bool = true) -> bool:
	if amount < 0 or not can_afford(amount):
		return false
	if amount == 0:
		return true
	var eco: Dictionary = SaveManager.data["economy"]
	var new_bal := maxi(0, int(eco.get("coins", 0)) - amount)
	eco["coins"] = new_bal
	if is_wager_or_casino_bet:
		eco["lifetime_coins_wagered"] = int(eco.get("lifetime_coins_wagered", 0)) + amount
	if save_now:
		SaveManager.save_game()
	coins_changed.emit(new_bal, -amount)
	return true


# ==========================================
# REWARD KOIN DARI GAMEPLAY SNAKE 3D
# ==========================================

func get_apple_coin_reward(level_num: int) -> int:
	return int(APPLE_COINS_BY_LEVEL.get(clampi(level_num, 1, 3), 5))


func get_streak_coin_reward(level_num: int) -> int:
	return int(STREAK_5_COINS_BY_LEVEL.get(clampi(level_num, 1, 3), 15))


func get_rare_mouse_coin_reward(level_num: int) -> int:
	return int(RARE_MOUSE_COINS_BY_LEVEL.get(clampi(level_num, 1, 3), 40))


func get_level_clear_coin_reward(cleared_level_num: int) -> int:
	return int(LEVEL_CLEAR_COINS_BY_LEVEL.get(clampi(cleared_level_num, 1, 3), 0))


# ==========================================
# SISTEM PRE-RUN WAGER (TARUHAN KONTRAK NYAWA)
# ==========================================

func clear_wager() -> void:
	active_wager = _make_empty_wager()
	wager_updated.emit(active_wager)


## Membangun spesifikasi kontrak taruhan berdasarkan paket dan level awal.
func build_contract_preview(contract_id: String, start_level: int, custom_bet: int = 300) -> Dictionary:
	match contract_id:
		"bronze":
			return {
				"contract_id": "bronze",
				"title": "Kontrak Perunggu",
				"bet_amount": 50,
				"target_apples": 8,
				"payout": 120
			}
		"silver":
			return {
				"contract_id": "silver",
				"title": "Kontrak Perak",
				"bet_amount": 150,
				"target_apples": 14,
				"payout": 420
			}
		"daredevil":
			var bet := maxi(300, custom_bet)
			var tgt := 20 if start_level == 1 else 15
			return {
				"contract_id": "daredevil",
				"title": "Kontrak Daredevil (3.5x)",
				"bet_amount": bet,
				"target_apples": tgt,
				"payout": int(round(float(bet) * 3.5))
			}
	return {
		"contract_id": "none",
		"title": "Mode Reguler (Aman)",
		"bet_amount": 0,
		"target_apples": 0,
		"payout": 0
	}


## Memotong taruhan di muka + auto-save sebelum masuk ke PlayArena3D.
func activate_pre_run_wager(contract_id: String, start_level: int, custom_bet: int = 300) -> bool:
	if contract_id == "none" or contract_id.is_empty():
		clear_wager()
		return true

	var spec := build_contract_preview(contract_id, start_level, custom_bet)
	var bet := int(spec.get("bet_amount", 0))
	if not spend_coins(bet, true, true):
		return false

	active_wager = {
		"active": true,
		"contract_id": str(spec.get("contract_id", "")),
		"title": str(spec.get("title", "Kontrak Taruhan")),
		"bet_amount": bet,
		"target_apples": int(spec.get("target_apples", 8)),
		"current_apples": 0,
		"payout": int(spec.get("payout", 0)),
		"status": "IN_PROGRESS"
	}
	wager_updated.emit(active_wager)
	return true


## Dipanggil setiap kali ular memakan 1 apel di dalam PlayArena3D.
## Mengembalikan jumlah payout jika tepat pada apel ini kontrak tercapai (0 jika belum/sudah cair).
func record_wager_apple_progress() -> int:
	if not bool(active_wager.get("active", false)):
		return 0
	if str(active_wager.get("status", "")) != "IN_PROGRESS":
		return 0

	var cur := int(active_wager.get("current_apples", 0)) + 1
	var tgt := int(active_wager.get("target_apples", 1))
	active_wager["current_apples"] = cur

	if cur >= tgt:
		var payout := int(active_wager.get("payout", 0))
		active_wager["status"] = "WON"
		add_coins(payout, true, true)
		wager_updated.emit(active_wager)
		wager_won_mid_run.emit(payout)
		return payout

	wager_updated.emit(active_wager)
	return 0


## Dipanggil saat ular mati (Game Over) untuk menetapkan status akhir kontrak dan mengambil salinan laporannya.
func finalize_wager_on_game_over() -> Dictionary:
	if not bool(active_wager.get("active", false)):
		return _make_empty_wager()

	if str(active_wager.get("status", "")) == "IN_PROGRESS":
		active_wager["status"] = "LOST"
		SaveManager.save_game()

	var report := active_wager.duplicate(true)
	# Matikan kontrak aktif agar jika pemain menekan Retry cepat tidak memotong koin diam-diam
	active_wager = _make_empty_wager()
	wager_updated.emit(active_wager)
	return report
