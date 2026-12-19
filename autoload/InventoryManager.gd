extends Node
## InventoryManager.gd
## Autoload pengelola kepemilikan stok 16 Skin Ular 3D (owned_skins[id] = count),
## skin aktif (equipped_skin_id), algoritma 100% Murni Gacha (Pure Weighted RNG tanpa server & tanpa pity),
## serta peleburan duplikat (Salvage).

signal inventory_updated
signal skin_equipped(skin_id: String)
signal gacha_pulled(results: Array)

const SINGLE_PULL_COST: int = 100
const MULTI_10_PULL_COST: int = 900

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_ensure_starter_skin_exists()


func _ensure_starter_skin_exists() -> void:
	var inv: Dictionary = SaveManager.data["inventory"]
	var owned: Dictionary = inv.get("owned_skins", {})
	if int(owned.get("nokia_classic_voxel", 0)) < 1:
		owned["nokia_classic_voxel"] = 1
		inv["owned_skins"] = owned
	var eq: String = str(inv.get("equipped_skin_id", "nokia_classic_voxel"))
	if not SkinRegistry.has_skin(eq) or int(owned.get(eq, 0)) < 1:
		inv["equipped_skin_id"] = "nokia_classic_voxel"


func get_owned_count(skin_id: String) -> int:
	var owned: Dictionary = SaveManager.data["inventory"].get("owned_skins", {})
	return maxi(0, int(owned.get(skin_id, 0)))


func is_skin_owned(skin_id: String) -> bool:
	return get_owned_count(skin_id) >= 1


func get_unique_unlocked_count() -> int:
	var count: int = 0
	for sid: String in SkinRegistry.get_all_skin_ids():
		if is_skin_owned(sid):
			count += 1
	return count


func get_total_gacha_pulls() -> int:
	return int(SaveManager.data["inventory"].get("total_gacha_pulls", 0))


func get_equipped_skin_id() -> String:
	return str(SaveManager.data["inventory"].get("equipped_skin_id", "nokia_classic_voxel"))


func equip_skin(skin_id: String) -> bool:
	if not SkinRegistry.has_skin(skin_id) or not is_skin_owned(skin_id):
		return false
	SaveManager.data["inventory"]["equipped_skin_id"] = skin_id
	SaveManager.save_game()
	skin_equipped.emit(skin_id)
	inventory_updated.emit()
	return true


func add_skin_stock(skin_id: String, amount: int = 1, save_now: bool = true) -> void:
	if amount <= 0 or not SkinRegistry.has_skin(skin_id):
		return
	var owned: Dictionary = SaveManager.data["inventory"]["owned_skins"]
	owned[skin_id] = maxi(0, int(owned.get(skin_id, 0))) + amount
	if save_now:
		SaveManager.save_game()
	inventory_updated.emit()


func remove_skin_stock(skin_id: String, amount: int = 1, save_now: bool = true) -> bool:
	if amount <= 0:
		return false
	var current_qty: int = get_owned_count(skin_id)
	if current_qty < amount:
		return false
	# Proteksi starter default: nokia_classic_voxel minimal tersisa 1
	if skin_id == "nokia_classic_voxel" and (current_qty - amount) < 1:
		return false

	var owned: Dictionary = SaveManager.data["inventory"]["owned_skins"]
	var next_qty: int = current_qty - amount
	if next_qty <= 0:
		owned.erase(skin_id)
		if get_equipped_skin_id() == skin_id:
			SaveManager.data["inventory"]["equipped_skin_id"] = "nokia_classic_voxel"
			skin_equipped.emit("nokia_classic_voxel")
	else:
		owned[skin_id] = next_qty

	if save_now:
		SaveManager.save_game()
	inventory_updated.emit()
	return true


## Melebur 1 stok duplikat (hanya bila stok >= 2) menjadi Snake Coins sesuai tier kelangkaan.
func salvage_duplicate(skin_id: String) -> int:
	if get_owned_count(skin_id) < 2:
		return 0
	var cfg: Dictionary = SkinRegistry.get_skin_data(skin_id)
	var rarity: int = int(cfg.get("rarity", SkinRegistry.Rarity.COMMON))
	var coin_value: int = SkinRegistry.get_salvage_value(rarity)

	var owned: Dictionary = SaveManager.data["inventory"]["owned_skins"]
	owned[skin_id] = get_owned_count(skin_id) - 1
	EconomyManager.add_coins(coin_value, false, true)
	inventory_updated.emit()
	return coin_value


# ==========================================
# ALGORITMA 100% MURNI GACHA (PURE LOCAL RNG)
# ==========================================

func get_pull_cost(pull_count: int) -> int:
	return MULTI_10_PULL_COST if pull_count == 10 else (SINGLE_PULL_COST * pull_count)


func can_afford_pull(pull_count: int) -> bool:
	return EconomyManager.can_afford(get_pull_cost(pull_count))


## Menjalankan 1x atau 10x Gacha Pull murni tanpa pity & tanpa server.
## Mengembalikan Array[Dictionary] hasil tarikan (kosong jika saldo koin tidak cukup).
func perform_pure_gacha_pull(pull_count: int) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if pull_count != 1 and pull_count != 10:
		return results

	var cost: int = get_pull_cost(pull_count)
	if not EconomyManager.spend_coins(cost, false, false):
		return results

	var inv: Dictionary = SaveManager.data["inventory"]
	var owned: Dictionary = inv["owned_skins"]

	for _i in range(pull_count):
		var tier: int = _roll_pure_rarity_tier()
		var pool: Array[String] = SkinRegistry.get_skins_by_rarity(tier)
		var picked_id: String = pool[_rng.randi_range(0, pool.size() - 1)]

		var prev_qty: int = maxi(0, int(owned.get(picked_id, 0)))
		var is_first_time: bool = (prev_qty == 0)
		var updated_qty: int = prev_qty + 1
		owned[picked_id] = updated_qty
		inv["total_gacha_pulls"] = int(inv.get("total_gacha_pulls", 0)) + 1

		results.append({
			"skin_id": picked_id,
			"rarity": tier,
			"is_new": is_first_time,
			"new_stock": updated_qty
		})

	SaveManager.save_game()
	inventory_updated.emit()
	gacha_pulled.emit(results)
	return results


## Undian murni 1..1000 sesuai bobot: Common 550 (55%), Rare 270 (27%), Epic 130 (13%), Legendary 45 (4.5%), Mythic 5 (0.5%).
func _roll_pure_rarity_tier() -> int:
	var roll: int = _rng.randi_range(1, 1000)
	if roll <= 550:
		return SkinRegistry.Rarity.COMMON
	elif roll <= 820:
		return SkinRegistry.Rarity.RARE
	elif roll <= 950:
		return SkinRegistry.Rarity.EPIC
	elif roll <= 995:
		return SkinRegistry.Rarity.LEGENDARY
	return SkinRegistry.Rarity.MYTHIC
