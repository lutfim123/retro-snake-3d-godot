class_name Base32Codec
extends RefCounted
## Base32Codec.gd
## Encoder/decoder biner ke teks Base32 ramah ketik (32 karakter jelas tanpa I, O, 1, 0)
## serta generator tekstur Visual Matrix Badge 16x16 bergaya QR Code untuk tiket tukar skin offline.

const ALPHABET: String = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"


static func encode_bytes(raw: PackedByteArray) -> String:
	if raw.is_empty():
		return ""
	var bit_buffer: int = 0
	var bit_count: int = 0
	var out: String = ""

	for i in range(raw.size()):
		bit_buffer = (bit_buffer << 8) | (int(raw[i]) & 0xFF)
		bit_count += 8
		while bit_count >= 5:
			bit_count -= 5
			var idx: int = (bit_buffer >> bit_count) & 0x1F
			out += ALPHABET[idx]

	if bit_count > 0:
		var rem_idx: int = (bit_buffer << (5 - bit_count)) & 0x1F
		out += ALPHABET[rem_idx]

	return out


static func decode_to_bytes(clean_b32: String, expected_byte_len: int = 18) -> PackedByteArray:
	var expected_chars: int = int(ceil(float(expected_byte_len * 8) / 5.0))
	if clean_b32.length() != expected_chars:
		return PackedByteArray()

	var bit_buffer: int = 0
	var bit_count: int = 0
	var out := PackedByteArray()

	for i in range(clean_b32.length()):
		var ch: String = clean_b32.substr(i, 1)
		var val: int = ALPHABET.find(ch)
		if val < 0:
			return PackedByteArray()
		bit_buffer = (bit_buffer << 5) | val
		bit_count += 5
		if bit_count >= 8 and out.size() < expected_byte_len:
			bit_count -= 8
			var byte_val: int = (bit_buffer >> bit_count) & 0xFF
			out.append(byte_val)

	if out.size() != expected_byte_len:
		return PackedByteArray()
	return out


static func format_with_prefix(prefix: String, raw_b32: String) -> String:
	var groups: Array[String] = [prefix.to_upper()]
	var idx: int = 0
	while idx < raw_b32.length():
		var chunk_len: int = mini(5, raw_b32.length() - idx)
		groups.append(raw_b32.substr(idx, chunk_len))
		idx += chunk_len
	return "-".join(groups)


## Memisahkan prefix (GFT/OFR/ACK/REJ) dan membersihkan strip/spasi dari input kode pemain.
static func split_prefix_and_payload(user_code: String) -> Dictionary:
	var trimmed: String = user_code.strip_edges().to_upper().replace(" ", "")
	if trimmed.length() < 10:
		return {"valid": false, "prefix": "", "payload": ""}

	var prefix: String = ""
	var body: String = ""
	if trimmed.length() >= 4 and trimmed.substr(3, 1) == "-":
		prefix = trimmed.substr(0, 3)
		body = trimmed.substr(4).replace("-", "")
	else:
		var flat: String = trimmed.replace("-", "")
		if flat.length() < 4:
			return {"valid": false, "prefix": "", "payload": ""}
		prefix = flat.substr(0, 3)
		body = flat.substr(3)

	return {
		"valid": true,
		"prefix": prefix,
		"payload": body
	}


## Menghasilkan ImageTexture 16x16 (di-upscale tajam 160x160) bergaya QR Matrix unik dari kode transaksi.
static func build_qr_matrix_texture(code_text: String, fg_color: Color = Color("#d8f5a2"), bg_color: Color = Color("#0b1118")) -> ImageTexture:
	var grid_sz: int = 16
	var scale_px: int = 10
	var img_sz: int = grid_sz * scale_px
	var img: Image = Image.create(img_sz, img_sz, false, Image.FORMAT_RGBA8)
	img.fill(bg_color)

	var digest: PackedByteArray = code_text.sha256_buffer()

	for gx in range(grid_sz):
		for gy in range(grid_sz):
			var filled: bool = false
			# 3 Finder Pattern ala QR di sudut Kiri-Atas, Kanan-Atas, dan Kiri-Bawah (5x5)
			if _is_in_finder_box(gx, gy, 0, 0):
				filled = _finder_pixel_on(gx, gy, 0, 0)
			elif _is_in_finder_box(gx, gy, 11, 0):
				filled = _finder_pixel_on(gx, gy, 11, 0)
			elif _is_in_finder_box(gx, gy, 0, 11):
				filled = _finder_pixel_on(gx, gy, 0, 11)
			else:
				var bit_index: int = (gy * grid_sz + gx) % (digest.size() * 8)
				var byte_pos: int = int(floor(float(bit_index) / 8.0))
				var bit_off: int = bit_index % 8
				filled = ((int(digest[byte_pos]) >> bit_off) & 1) == 1

			if filled:
				img.fill_rect(Rect2i(gx * scale_px, gy * scale_px, scale_px, scale_px), fg_color)

	return ImageTexture.create_from_image(img)


static func _is_in_finder_box(x: int, y: int, ox: int, oy: int) -> bool:
	return x >= ox and x < (ox + 5) and y >= oy and y < (oy + 5)


static func _finder_pixel_on(x: int, y: int, ox: int, oy: int) -> bool:
	var lx: int = x - ox
	var ly: int = y - oy
	if lx == 0 or lx == 4 or ly == 0 or ly == 4:
		return true
	if lx == 2 and ly == 2:
		return true
	return false
