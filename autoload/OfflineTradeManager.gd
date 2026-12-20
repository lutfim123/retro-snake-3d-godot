extends Node
## OfflineTradeManager.gd
## Autoload mesin pertukaran skin 100% Offline Tanpa Internet & Tanpa Server Aktif:
## - Paket biner ringkas 18-Byte (29 karakter Base32) ditandatangani dengan HMAC-SHA256 (Crypto.hmac_digest)
## - Terikat pada Player ID tujuan (anti-sharing massal) dan Nonce 32-bit unik (anti-replay / anti-duplikasi)
## - Mendukung Direct Gift 1 Arah (GFT) serta Mutual Escrow Barter 1-lawan-1 (OFR -> ACK / REJ) & file .snktrade.

signal trade_state_changed

enum PacketType {
	DIRECT_GIFT = 1,
	BARTER_OFFER = 2,
	BARTER_ACCEPT = 3,
	BARTER_REJECT = 4
}

const PREFIX_BY_TYPE: Dictionary = {
	PacketType.DIRECT_GIFT: "GFT",
	PacketType.BARTER_OFFER: "OFR",
	PacketType.BARTER_ACCEPT: "ACK",
	PacketType.BARTER_REJECT: "REJ"
}

const TYPE_BY_PREFIX: Dictionary = {
	"GFT": PacketType.DIRECT_GIFT,
	"OFR": PacketType.BARTER_OFFER,
	"ACK": PacketType.BARTER_ACCEPT,
	"REJ": PacketType.BARTER_REJECT
}

const HMAC_SECRET_KEY: String = "RetroSnake3D_OfflineHMAC_SHA256_MasterKey_2026!"
const STREAM_MASK_SALT: String = "Snake3D_NonceStreamMask_v1"
const ID_HASH_SALT: String = "Snake3D_PlayerIDBind_v1"

var _crypto := Crypto.new()


func _ready() -> void:
	SaveManager.profile_switched.connect(_on_profile_switched)


func _on_profile_switched(_slot: String) -> void:
	InventoryManager._ensure_starter_skin_exists()
	InventoryManager.inventory_updated.emit()
	EconomyManager.coins_changed.emit(EconomyManager.get_coins(), 0)
	trade_state_changed.emit()


# ==========================================
# VALIDASI IDENTITAS & KELAYAKAN SKIN
# ==========================================

func normalize_player_id(raw_input: String) -> String:
	var clean: String = raw_input.strip_edges().to_upper().replace(" ", "").replace("-", "")
	if clean.begins_with("SNK"):
		clean = clean.substr(3)
	if clean.length() != 8:
		return ""
	for i in range(clean.length()):
		var ch: String = clean.substr(i, 1)
		if Base32Codec.ALPHABET.find(ch) < 0:
			return ""
	return "SNK-%s-%s" % [clean.substr(0, 4), clean.substr(4, 4)]


func compute_player_id_hash24(normalized_id: String) -> PackedByteArray:
	var full: PackedByteArray = (normalized_id + ID_HASH_SALT).sha256_buffer()
	return full.slice(0, 3)


func get_total_owned_skin_units() -> int:
	var total: int = 0
	for sid: String in SkinRegistry.get_all_skin_ids():
		total += InventoryManager.get_owned_count(sid)
	return total


func can_trade_out_skin(skin_id: String) -> Dictionary:
	if not SkinRegistry.has_skin(skin_id):
		return {"ok": false, "reason": "Skin tidak dikenali."}
	var qty: int = InventoryManager.get_owned_count(skin_id)
	if qty < 1:
		return {"ok": false, "reason": "Kamu belum memiliki stok skin ini."}
	if skin_id == "nokia_classic_voxel" and qty < 2:
		return {"ok": false, "reason": "Skin starter Nokia Classic Voxel minimal harus tersisa 1 unit di akunmu (butuh stok >= 2)."}
	if get_total_owned_skin_units() <= 1:
		return {"ok": false, "reason": "Kamu harus menyisakan minimal 1 skin ular di akunmu untuk bermain."}
	return {"ok": true, "reason": ""}


func get_tradable_skin_ids() -> Array[String]:
	var list: Array[String] = []
	for sid: String in SkinRegistry.get_all_skin_ids():
		var chk: Dictionary = can_trade_out_skin(sid)
		if bool(chk.get("ok", false)):
			list.append(sid)
	return list


func has_active_escrow() -> bool:
	var esc: Dictionary = SaveManager.data.get("trade_security", {}).get("active_escrow", {})
	return not esc.is_empty() and not str(esc.get("nonce_hex", "")).is_empty()


func get_active_escrow() -> Dictionary:
	return SaveManager.data.get("trade_security", {}).get("active_escrow", {}) as Dictionary


func get_trade_history() -> Array:
	return SaveManager.data.get("trade_security", {}).get("trade_history", []) as Array


# ==========================================
# MODE 1: DIRECT GIFT / TRANSFER 1 ARAH (GFT)
# ==========================================

func create_direct_gift_code(skin_id: String, target_player_id_raw: String) -> Dictionary:
	var norm_target: String = normalize_player_id(target_player_id_raw)
	if norm_target.is_empty():
		return {"ok": false, "error": "Format Player ID tujuan tidak valid! Contoh format benar: SNK-8F4K-29XM"}

	var my_id: String = SaveManager.get_player_id()
	if norm_target == my_id:
		return {"ok": false, "error": "Tidak bisa mengirim paket skin ke Player ID milikmu sendiri!"}

	var elig: Dictionary = can_trade_out_skin(skin_id)
	if not bool(elig.get("ok", false)):
		return {"ok": false, "error": str(elig.get("reason", "Skin tidak memenuhi syarat tukar."))}

	# Atomic Deduct: langsung kurangi stok skin dari inventory pengirim sebelum kode dikeluarkan!
	if not InventoryManager.remove_skin_stock(skin_id, 1, false):
		return {"ok": false, "error": "Gagal mengunci stok skin dari inventory."}

	var nonce4: PackedByteArray = _generate_nonzero_nonce4()
	var my_hash: PackedByteArray = compute_player_id_hash24(my_id)
	var target_hash: PackedByteArray = compute_player_id_hash24(norm_target)
	var skin_idx: int = SkinRegistry.get_skin_index(skin_id)

	var code: String = _pack_and_sign_18bytes(
		PacketType.DIRECT_GIFT,
		skin_idx,
		255,
		my_hash,
		target_hash,
		nonce4
	)

	var skin_name: String = str(SkinRegistry.get_skin_data(skin_id).get("name", skin_id))
	_append_history_entry("KIRIM LANGSUNG (GFT)", "Mengirim [%s] ke %s" % [skin_name, norm_target], code)
	SaveManager.save_game()
	trade_state_changed.emit()

	return {
		"ok": true,
		"code": code,
		"skin_id": skin_id,
		"target_id": norm_target
	}


# ==========================================
# MODE 2: BARTER 1-LAWAN-1 ESCROW (OFR -> ACK / REJ)
# ==========================================

func create_barter_offer_code(my_skin_id: String, requested_skin_id: String, target_player_id_raw: String) -> Dictionary:
	if has_active_escrow():
		return {"ok": false, "error": "Masih ada 1 transaksi Barter Escrow yang aktif! Selesaikan dengan kode ACK/REJ teman dulu."}

	var norm_target: String = normalize_player_id(target_player_id_raw)
	if norm_target.is_empty():
		return {"ok": false, "error": "Format Player ID teman tidak valid! Contoh: SNK-8F4K-29XM"}

	var my_id: String = SaveManager.get_player_id()
	if norm_target == my_id:
		return {"ok": false, "error": "Tidak bisa mengajukan barter ke Player ID sendiri!"}

	if not SkinRegistry.has_skin(requested_skin_id):
		return {"ok": false, "error": "Skin yang diminta tidak valid."}

	var elig: Dictionary = can_trade_out_skin(my_skin_id)
	if not bool(elig.get("ok", false)):
		return {"ok": false, "error": str(elig.get("reason", "Skin tidak dapat dipertukarkan."))}

	# Kunci skin di brankas Escrow lokal
	if not InventoryManager.remove_skin_stock(my_skin_id, 1, false):
		return {"ok": false, "error": "Gagal memindahkan skin ke brankas Escrow."}

	var nonce4: PackedByteArray = _generate_nonzero_nonce4()
	var nonce_hex: String = nonce4.hex_encode().to_upper()
	var my_hash: PackedByteArray = compute_player_id_hash24(my_id)
	var target_hash: PackedByteArray = compute_player_id_hash24(norm_target)

	var code: String = _pack_and_sign_18bytes(
		PacketType.BARTER_OFFER,
		SkinRegistry.get_skin_index(my_skin_id),
		SkinRegistry.get_skin_index(requested_skin_id),
		my_hash,
		target_hash,
		nonce4
	)

	SaveManager.data["trade_security"]["active_escrow"] = {
		"nonce_hex": nonce_hex,
		"offered_skin_id": my_skin_id,
		"requested_skin_id": requested_skin_id,
		"target_player_id": norm_target,
		"offer_code": code,
		"created_unix": int(Time.get_unix_time_from_system())
	}

	var my_name: String = str(SkinRegistry.get_skin_data(my_skin_id).get("name", my_skin_id))
	var req_name: String = str(SkinRegistry.get_skin_data(requested_skin_id).get("name", requested_skin_id))
	_append_history_entry("TAWARAN BARTER (OFR)", "Tawar [%s] minta [%s] ke %s" % [my_name, req_name, norm_target], code)
	SaveManager.save_game()
	trade_state_changed.emit()

	return {
		"ok": true,
		"code": code,
		"offered_skin_id": my_skin_id,
		"requested_skin_id": requested_skin_id,
		"target_id": norm_target
	}


## Memproses kode masuk: GFT langsung diklaim, ACK/REJ langsung menyelesaikan Escrow, OFR mengembalikan preview barter.
func process_incoming_code(raw_code: String) -> Dictionary:
	var parsed: Dictionary = inspect_and_verify_code(raw_code)
	if not bool(parsed.get("ok", false)):
		return parsed

	var pkt_type: int = int(parsed.get("packet_type", 0))
	var nonce_hex: String = str(parsed.get("nonce_hex", ""))

	if _is_nonce_redeemed(nonce_hex):
		return {"ok": false, "error": "Kode paket ini SUDAH PERNAH DIKLAIM / DIPROSES sebelumnya (Anti-Duplikasi)!"}

	match pkt_type:
		PacketType.DIRECT_GIFT:
			var rec_skin: String = str(parsed.get("offered_skin_id", ""))
			_mark_nonce_redeemed(nonce_hex)
			InventoryManager.add_skin_stock(rec_skin, 1, false)
			var s_name: String = str(SkinRegistry.get_skin_data(rec_skin).get("name", rec_skin))
			_append_history_entry("TERIMA KIRIMAN (GFT)", "Menerima [%s] dari teman" % s_name, str(parsed.get("formatted_code", "")))
			SaveManager.save_game()
			trade_state_changed.emit()
			return {
				"ok": true,
				"action": "GIFT_CLAIMED",
				"received_skin_id": rec_skin,
				"message": "🎉 BERHASIL KLAIM! Skin [%s] (+1) telah masuk ke koleksimu!" % s_name
			}

		PacketType.BARTER_OFFER:
			return {
				"ok": true,
				"action": "OFFER_PREVIEW",
				"offered_skin_id": str(parsed.get("offered_skin_id", "")),
				"requested_skin_id": str(parsed.get("requested_skin_id", "")),
				"nonce_hex": nonce_hex,
				"formatted_code": str(parsed.get("formatted_code", ""))
			}

		PacketType.BARTER_ACCEPT:
			if not has_active_escrow():
				return {"ok": false, "error": "Tidak ada Barter Escrow aktif di akunmu untuk mencocokkan kode ACK ini."}
			var esc: Dictionary = get_active_escrow()
			if str(esc.get("nonce_hex", "")) != nonce_hex:
				return {"ok": false, "error": "Kode balasan ACK ini bukan berasal dari sesi tawaran Escrow aktifmu!"}
			var expected_skin: String = str(esc.get("requested_skin_id", ""))
			var incoming_skin: String = str(parsed.get("offered_skin_id", ""))
			if incoming_skin != expected_skin:
				return {"ok": false, "error": "Skin dalam kode ACK tidak cocok dengan skin yang kamu minta di Escrow!"}

			_mark_nonce_redeemed(nonce_hex)
			SaveManager.data["trade_security"]["active_escrow"] = {}
			InventoryManager.add_skin_stock(incoming_skin, 1, false)
			var in_name: String = str(SkinRegistry.get_skin_data(incoming_skin).get("name", incoming_skin))
			_append_history_entry("BARTER SELESAI (ACK)", "Escrow tuntas! Menerima [%s]" % in_name, str(parsed.get("formatted_code", "")))
			SaveManager.save_game()
			trade_state_changed.emit()
			return {
				"ok": true,
				"action": "ESCROW_COMPLETED",
				"received_skin_id": incoming_skin,
				"message": "🤝 BARTER TUNTAS! Escrow dibuka & kamu resmi menerima [%s] (+1)!" % in_name
			}

		PacketType.BARTER_REJECT:
			if not has_active_escrow():
				return {"ok": false, "error": "Tidak ada Barter Escrow aktif untuk dibatalkan."}
			var esc_r: Dictionary = get_active_escrow()
			if str(esc_r.get("nonce_hex", "")) != nonce_hex:
				return {"ok": false, "error": "Kode pembatalan REJ ini tidak cocok dengan sesi Escrow aktifmu!"}

			var refund_skin: String = str(esc_r.get("offered_skin_id", ""))
			_mark_nonce_redeemed(nonce_hex)
			SaveManager.data["trade_security"]["active_escrow"] = {}
			InventoryManager.add_skin_stock(refund_skin, 1, false)
			var ref_name: String = str(SkinRegistry.get_skin_data(refund_skin).get("name", refund_skin))
			_append_history_entry("BARTER DITOLAK (REJ)", "Escrow dibatalkan, [%s] kembali" % ref_name, str(parsed.get("formatted_code", "")))
			SaveManager.save_game()
			trade_state_changed.emit()
			return {
				"ok": true,
				"action": "ESCROW_REFUNDED",
				"received_skin_id": refund_skin,
				"message": "↩️ TAWARAN DITOLAK TEMAN: Skin [%s] (+1) telah dikembalikan utuh dari Escrow ke koleksimu!" % ref_name
			}

	return {"ok": false, "error": "Tipe paket tidak dikenali."}


## Mengeksekusi keputusan Penerima atas kode tawaran Barter (OFR): Setuju (keluarkan ACK) atau Tolak (keluarkan REJ).
func respond_to_barter_offer(offer_code: String, accept_deal: bool) -> Dictionary:
	var parsed: Dictionary = inspect_and_verify_code(offer_code)
	if not bool(parsed.get("ok", false)):
		return parsed
	if int(parsed.get("packet_type", 0)) != PacketType.BARTER_OFFER:
		return {"ok": false, "error": "Kode tersebut bukan kode Tawaran Barter (OFR)."}

	var nonce_hex: String = str(parsed.get("nonce_hex", ""))
	if _is_nonce_redeemed(nonce_hex):
		return {"ok": false, "error": "Tawaran Barter ini sudah pernah diproses sebelumnya!"}

	var friend_offered_skin: String = str(parsed.get("offered_skin_id", ""))
	var friend_requested_skin: String = str(parsed.get("requested_skin_id", ""))
	var sender_hash: PackedByteArray = parsed.get("sender_hash_bytes", PackedByteArray()) as PackedByteArray
	var my_hash: PackedByteArray = compute_player_id_hash24(SaveManager.get_player_id())
	var nonce4: PackedByteArray = parsed.get("nonce_bytes", PackedByteArray()) as PackedByteArray

	if accept_deal:
		var elig: Dictionary = can_trade_out_skin(friend_requested_skin)
		if not bool(elig.get("ok", false)):
			return {
				"ok": false,
				"error": "Tidak bisa menyetujui barter: %s" % str(elig.get("reason", "Stok skin yang diminta tidak cukup."))
			}

		if not InventoryManager.remove_skin_stock(friend_requested_skin, 1, false):
			return {"ok": false, "error": "Gagal menyerahkan stok skin untuk barter."}

		_mark_nonce_redeemed(nonce_hex)
		InventoryManager.add_skin_stock(friend_offered_skin, 1, false)

		var ack_code: String = _pack_and_sign_18bytes(
			PacketType.BARTER_ACCEPT,
			SkinRegistry.get_skin_index(friend_requested_skin),
			SkinRegistry.get_skin_index(friend_offered_skin),
			my_hash,
			sender_hash,
			nonce4
		)

		var in_name: String = str(SkinRegistry.get_skin_data(friend_offered_skin).get("name", friend_offered_skin))
		var out_name: String = str(SkinRegistry.get_skin_data(friend_requested_skin).get("name", friend_requested_skin))
		_append_history_entry("SETUJU BARTER (ACK)", "Terima [%s], kirim balik [%s]" % [in_name, out_name], ack_code)
		SaveManager.save_game()
		trade_state_changed.emit()

		return {
			"ok": true,
			"accepted": true,
			"reply_code": ack_code,
			"received_skin_id": friend_offered_skin,
			"message": "🤝 BARTER BERHASIL! Kamu langsung mendapat [%s]! Berikan Kode Balasan ACK ini ke temanmu." % in_name
		}
	else:
		_mark_nonce_redeemed(nonce_hex)
		var rej_code: String = _pack_and_sign_18bytes(
			PacketType.BARTER_REJECT,
			SkinRegistry.get_skin_index(friend_offered_skin),
			255,
			my_hash,
			sender_hash,
			nonce4
		)
		_append_history_entry("TOLAK BARTER (REJ)", "Menolak tawaran barter teman", rej_code)
		SaveManager.save_game()
		trade_state_changed.emit()

		return {
			"ok": true,
			"accepted": false,
			"reply_code": rej_code,
			"received_skin_id": "",
			"message": "↩️ Tawaran ditolak. Berikan Kode Pembatalan REJ ini agar temanmu bisa membuka kembali kunci Escrow-nya."
		}


# ==========================================
# EKSPOR & IMPOR FILE .SNKTRADE OFFLINE
# ==========================================

func save_code_to_snktrade_file(abs_path: String, code_str: String, label_info: String) -> bool:
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		return false
	var payload: Dictionary = {
		"format": "RETRO_SNAKE_3D_OFFLINE_TRADE_V1",
		"info": label_info,
		"code": code_str.strip_edges(),
		"exported_unix": int(Time.get_unix_time_from_system())
	}
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	return true


func read_code_from_snktrade_file(abs_path: String) -> String:
	if not FileAccess.file_exists(abs_path):
		return ""
	var f := FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return ""
	var txt: String = f.get_as_text().strip_edges()
	f.close()
	if txt.is_empty():
		return ""

	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		var d: Dictionary = parsed
		return str(d.get("code", "")).strip_edges()
	return txt


# ==========================================
# INTI KRIPTOGRAFI 18-BYTE + HMAC-SHA256
# ==========================================

func inspect_and_verify_code(user_code: String) -> Dictionary:
	var split: Dictionary = Base32Codec.split_prefix_and_payload(user_code)
	if not bool(split.get("valid", false)):
		return {"ok": false, "error": "Format kode terlalu pendek atau kosong."}

	var prefix: String = str(split.get("prefix", ""))
	var b32_body: String = str(split.get("payload", ""))
	if not TYPE_BY_PREFIX.has(prefix):
		return {"ok": false, "error": "Awalan kode tidak dikenal (%s). Gunakan kode GFT-, OFR-, ACK-, atau REJ-." % prefix}

	var packet_18: PackedByteArray = Base32Codec.decode_to_bytes(b32_body, 18)
	if packet_18.size() != 18:
		return {"ok": false, "error": "Panjang atau karakter kode tidak valid! Pastikan tidak ada huruf I, O, 1, atau 0."}

	var header_13: PackedByteArray = packet_18.slice(0, 13)
	var given_hmac5: PackedByteArray = packet_18.slice(13, 18)
	var calc_hmac_full: PackedByteArray = _crypto.hmac_digest(
		HashingContext.HASH_SHA256,
		HMAC_SECRET_KEY.to_utf8_buffer(),
		header_13
	)

	var diff_accum: int = 0
	for i in range(5):
		diff_accum = diff_accum | (int(given_hmac5[i]) ^ int(calc_hmac_full[i]))
	if diff_accum != 0:
		return {"ok": false, "error": "❌ VERIFIKASI HMAC-SHA256 GAGAL! Kode telah dimodifikasi atau ada karakter yang salah ketik."}

	var nonce4: PackedByteArray = packet_18.slice(9, 13)
	var mask_stream: PackedByteArray = (nonce4.hex_encode().to_upper() + STREAM_MASK_SALT).sha256_buffer()

	var plain9 := PackedByteArray()
	plain9.resize(9)
	for i in range(9):
		plain9[i] = (int(packet_18[i]) ^ int(mask_stream[i])) & 0xFF

	var pkt_type: int = int(plain9[0])
	if int(TYPE_BY_PREFIX[prefix]) != pkt_type:
		return {"ok": false, "error": "Tipe paket internal tidak cocok dengan awalan kode!"}

	var offered_idx: int = int(plain9[1])
	var req_idx: int = int(plain9[2])
	if offered_idx < 0 or offered_idx >= SkinRegistry.get_skin_count():
		return {"ok": false, "error": "Indeks skin di dalam paket di luar jangkauan katalog."}
	if pkt_type == PacketType.BARTER_OFFER and (req_idx < 0 or req_idx >= SkinRegistry.get_skin_count()):
		return {"ok": false, "error": "Indeks skin permintaan barter tidak valid."}

	var sender_h: PackedByteArray = plain9.slice(3, 6)
	var receiver_h: PackedByteArray = plain9.slice(6, 9)
	var my_h: PackedByteArray = compute_player_id_hash24(SaveManager.get_player_id())

	if _bytes3_equal(sender_h, my_h):
		return {"ok": false, "error": "Kode ini dibuat oleh profilmu sendiri (%s)! Tukarkan ke Player ID temanmu." % SaveManager.get_player_id()}

	if not _bytes3_equal(receiver_h, my_h):
		return {
			"ok": false,
			"error": "🔒 KODE TERIKAT KE PEMAIN LAIN! Paket ini tidak ditujukan untuk Player ID aktifmu (%s)." % SaveManager.get_player_id()
		}

	return {
		"ok": true,
		"packet_type": pkt_type,
		"prefix": prefix,
		"offered_skin_id": SkinRegistry.get_skin_id_by_index(offered_idx),
		"requested_skin_id": SkinRegistry.get_skin_id_by_index(req_idx) if req_idx < SkinRegistry.get_skin_count() else "",
		"sender_hash_bytes": sender_h,
		"receiver_hash_bytes": receiver_h,
		"nonce_bytes": nonce4,
		"nonce_hex": nonce4.hex_encode().to_upper(),
		"formatted_code": Base32Codec.format_with_prefix(prefix, b32_body)
	}


func _pack_and_sign_18bytes(
	pkt_type: int,
	offered_idx: int,
	requested_idx: int,
	sender_hash3: PackedByteArray,
	receiver_hash3: PackedByteArray,
	nonce4: PackedByteArray
) -> String:
	var plain9 := PackedByteArray()
	plain9.resize(9)
	plain9[0] = pkt_type & 0xFF
	plain9[1] = offered_idx & 0xFF
	plain9[2] = requested_idx & 0xFF
	for i in range(3):
		plain9[3 + i] = int(sender_hash3[i]) & 0xFF
		plain9[6 + i] = int(receiver_hash3[i]) & 0xFF

	var mask_stream: PackedByteArray = (nonce4.hex_encode().to_upper() + STREAM_MASK_SALT).sha256_buffer()
	var header_13 := PackedByteArray()
	header_13.resize(13)
	for i in range(9):
		header_13[i] = (int(plain9[i]) ^ int(mask_stream[i])) & 0xFF
	for j in range(4):
		header_13[9 + j] = int(nonce4[j]) & 0xFF

	var hmac_full: PackedByteArray = _crypto.hmac_digest(
		HashingContext.HASH_SHA256,
		HMAC_SECRET_KEY.to_utf8_buffer(),
		header_13
	)

	var packet_18 := PackedByteArray()
	packet_18.append_array(header_13)
	packet_18.append_array(hmac_full.slice(0, 5))

	var b32: String = Base32Codec.encode_bytes(packet_18)
	var pfx: String = str(PREFIX_BY_TYPE.get(pkt_type, "TRD"))
	return Base32Codec.format_with_prefix(pfx, b32)


func _generate_nonzero_nonce4() -> PackedByteArray:
	var b: PackedByteArray = _crypto.generate_random_bytes(4)
	if int(b[0]) == 0 and int(b[1]) == 0 and int(b[2]) == 0 and int(b[3]) == 0:
		b[0] = 0x5A
	return b


func _bytes3_equal(a: PackedByteArray, b: PackedByteArray) -> bool:
	if a.size() < 3 or b.size() < 3:
		return false
	return int(a[0]) == int(b[0]) and int(a[1]) == int(b[1]) and int(a[2]) == int(b[2])


func _is_nonce_redeemed(nonce_hex: String) -> bool:
	var arr: Array = SaveManager.data["trade_security"].get("redeemed_nonces", [])
	return arr.has(nonce_hex)


func _mark_nonce_redeemed(nonce_hex: String) -> void:
	var arr: Array = SaveManager.data["trade_security"]["redeemed_nonces"]
	if not arr.has(nonce_hex):
		arr.append(nonce_hex)


func _append_history_entry(category: String, summary: String, code_str: String) -> void:
	var hist: Array = SaveManager.data["trade_security"]["trade_history"]
	hist.push_front({
		"category": category,
		"summary": summary,
		"code": code_str,
		"time_str": Time.get_datetime_string_from_system(false, true)
	})
	while hist.size() > 25:
		hist.pop_back()
