extends Node3D
## OfflineTradeUI.gd
## Ruang Altar Portal Pertukaran Skin 3D (100% Offline Tanpa Internet & Tanpa Server):
## - Panggung 3D dengan Pedestal Kiri (Skin Milikmu), Pedestal Kanan (Hologram Sian / Skin Masuk), & Jembatan Energi 3D
## - Mendukung Kirim 1 Arah (GFT), Barter Escrow 1-lawan-1 (OFR -> ACK / REJ), Ekspor/Impor .snktrade, & Kartu Tiket QR 16x16
## - Dilengkapi tombol cepat Switcher Profil Demo (Profil A <-> Profil B) untuk presentasi live di kelas.

enum TradeTab {
	DIRECT_GIFT = 0,
	BARTER_ESCROW = 1,
	REDEEM_CLAIM = 2,
	HISTORY_LOG = 3
}

const LEFT_PEDESTAL_POS := Vector3(-3.05, 1.55, 0.0)
const RIGHT_PEDESTAL_POS := Vector3(3.05, 1.55, 0.0)

@onready var portal_camera: Camera3D = $PortalCamera3D
@onready var ui_layer: CanvasLayer = $TradeCanvasLayer

var current_tab: int = TradeTab.DIRECT_GIFT

# Node Panggung Portal 3D
var _left_ring_outer: MeshInstance3D
var _right_ring_outer: MeshInstance3D
var _left_snake_holder: Node3D
var _right_snake_holder: Node3D
var _bridge_beam_mat: StandardMaterial3D
var _portal_flash_light: OmniLight3D
var _cyan_holo_shader_mat: ShaderMaterial

# Pilihan Dropdown IDs
var _tradable_ids: Array[String] = []
var _all_catalog_ids: Array[String] = []

# State Preview Tawaran Barter Masuk (OFR)
var _pending_offer_code: String = ""
var _pending_offer_friend_skin: String = ""
var _pending_offer_wanted_skin: String = ""

# State Tiket Aktif untuk Ekspor .snktrade
var _active_ticket_code: String = ""
var _active_ticket_title: String = ""

# Referensi UI Utama
var _profile_id_label: Label
var _switch_profile_btn: Button
var _tab_buttons: Array[Button] = []
var _status_banner_panel: PanelContainer
var _status_banner_label: Label

# Konten 4 Tab
var _tab_gift_box: Control
var _gift_skin_option: OptionButton
var _gift_target_input: LineEdit

var _tab_barter_box: Control
var _barter_create_subbox: Control
var _barter_my_skin_option: OptionButton
var _barter_req_skin_option: OptionButton
var _barter_target_input: LineEdit
var _barter_escrow_subbox: Control
var _escrow_info_label: Label
var _escrow_reply_input: LineEdit

var _tab_claim_box: Control
var _claim_my_id_label: Label
var _claim_code_input: LineEdit
var _offer_decision_box: PanelContainer
var _offer_decision_label: Label

var _tab_history_box: Control
var _history_list_vbox: VBoxContainer

# Modal Kartu Tiket QR & FileDialog
var _ticket_modal: Control
var _ticket_title_label: Label
var _ticket_code_box: LineEdit
var _ticket_qr_rect: TextureRect
var _save_file_dialog: FileDialog
var _open_file_dialog: FileDialog

var _clock: float = 0.0


func _ready() -> void:
	_build_cyan_hologram_shader()
	_setup_portal_environment_3d()
	_build_teleport_altar_3d()
	_build_trade_ui()
	_connect_signals()
	_switch_tab(TradeTab.DIRECT_GIFT, false)


func _unhandled_input(event: InputEvent) -> void:
	if _ticket_modal != null and _ticket_modal.visible:
		if event.is_action_pressed("toggle_pause"):
			AudioManager.play_click()
			_ticket_modal.visible = false
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_pause"):
		AudioManager.play_click()
		GameManager.go_to_main_menu()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_clock += delta

	if _left_ring_outer != null:
		_left_ring_outer.rotation.y += deg_to_rad(32.0) * delta
	if _right_ring_outer != null:
		_right_ring_outer.rotation.y -= deg_to_rad(32.0) * delta

	if _left_snake_holder != null:
		_left_snake_holder.rotation.y += deg_to_rad(26.0) * delta
	if _right_snake_holder != null:
		_right_snake_holder.rotation.y -= deg_to_rad(26.0) * delta

	if _bridge_beam_mat != null:
		_bridge_beam_mat.emission_energy_multiplier = 0.75 + 0.35 * sin(_clock * 4.5)


func _switch_tab(tab_idx: int, play_sfx: bool = true) -> void:
	if play_sfx:
		AudioManager.play_click()
	current_tab = tab_idx
	_pending_offer_code = ""
	if _offer_decision_box != null:
		_offer_decision_box.visible = false
	_refresh_all_trade_ui()


func _set_feedback(msg: String, is_error: bool = false) -> void:
	_status_banner_label.text = msg
	if is_error:
		_status_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.28, 0.08, 0.08, 0.94), Color("#ff6b6b"), 2))
		_status_banner_label.add_theme_color_override("font_color", Color("#ffd8d8"))
	else:
		_status_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.20, 0.14, 0.94), Color("#63e6be"), 2))
		_status_banner_label.add_theme_color_override("font_color", Color("#d3f9d8"))


# ==========================================
# AKSI TRANSAKSI & ANIMASI PORTAL TELEPORTASI 3D
# ==========================================

func _on_create_gift_pressed() -> void:
	if _tradable_ids.is_empty():
		AudioManager.play_locked_buzz()
		_set_feedback("Kamu belum punya skin berlebih untuk dikirim! Dapatkan skin baru/duplikat di Mesin Gacha 3D.", true)
		return

	var sel_idx: int = clampi(_gift_skin_option.selected, 0, _tradable_ids.size() - 1)
	var skin_id: String = _tradable_ids[sel_idx]
	var target_raw: String = _gift_target_input.text

	var res: Dictionary = OfflineTradeManager.create_direct_gift_code(skin_id, target_raw)
	if not bool(res.get("ok", false)):
		AudioManager.play_locked_buzz()
		_set_feedback(str(res.get("error", "Gagal membuat kode kirim.")), true)
		return

	var code: String = str(res.get("code", ""))
	var s_name: String = str(SkinRegistry.get_skin_data(skin_id).get("name", skin_id))
	_play_portal_teleport_fx_3d(true, skin_id, true)
	_set_feedback("🔒 Stok [%s] telah dikunci & dikemas menjadi paket untuk %s!" % [s_name, str(res.get("target_id", ""))], false)
	_refresh_all_trade_ui()
	_open_qr_ticket_modal("TIKET KIRIM SKIN 1 ARAH (GFT) — %s" % s_name, code)


func _on_create_barter_offer_pressed() -> void:
	if _tradable_ids.is_empty():
		AudioManager.play_locked_buzz()
		_set_feedback("Kamu belum punya skin yang memenuhi syarat untuk ditawarkan di Barter!", true)
		return

	var my_idx: int = clampi(_barter_my_skin_option.selected, 0, _tradable_ids.size() - 1)
	var req_idx: int = clampi(_barter_req_skin_option.selected, 0, _all_catalog_ids.size() - 1)
	var my_skin: String = _tradable_ids[my_idx]
	var req_skin: String = _all_catalog_ids[req_idx]
	var target_raw: String = _barter_target_input.text

	var res: Dictionary = OfflineTradeManager.create_barter_offer_code(my_skin, req_skin, target_raw)
	if not bool(res.get("ok", false)):
		AudioManager.play_locked_buzz()
		_set_feedback(str(res.get("error", "Gagal membuat tawaran barter.")), true)
		return

	var code: String = str(res.get("code", ""))
	var my_name: String = str(SkinRegistry.get_skin_data(my_skin).get("name", my_skin))
	var req_name: String = str(SkinRegistry.get_skin_data(req_skin).get("name", req_skin))
	_play_portal_teleport_fx_3d(true, req_skin, true)
	_set_feedback("🤝 [%s] dikunci di Brankas Escrow! Berikan kode OFR ini ke temanmu." % my_name, false)
	_refresh_all_trade_ui()
	_open_qr_ticket_modal("TAWARAN BARTER (OFR): %s <-> %s" % [my_name, req_name], code)


func _on_process_escrow_reply_pressed() -> void:
	var reply_raw: String = _escrow_reply_input.text.strip_edges()
	_process_any_incoming_code(reply_raw)
	_escrow_reply_input.text = ""


func _on_verify_incoming_code_pressed() -> void:
	var code_raw: String = _claim_code_input.text.strip_edges()
	_process_any_incoming_code(code_raw)


func _process_any_incoming_code(code_raw: String) -> void:
	if code_raw.is_empty():
		AudioManager.play_locked_buzz()
		_set_feedback("Masukkan atau tempelkan kode paket terlebih dahulu!", true)
		return

	var res: Dictionary = OfflineTradeManager.process_incoming_code(code_raw)
	if not bool(res.get("ok", false)):
		AudioManager.play_locked_buzz()
		_set_feedback(str(res.get("error", "Kode tidak valid.")), true)
		return

	var action: String = str(res.get("action", ""))
	if action == "OFFER_PREVIEW":
		AudioManager.play_coin_pickup()
		_pending_offer_code = str(res.get("formatted_code", code_raw))
		_pending_offer_friend_skin = str(res.get("offered_skin_id", ""))
		_pending_offer_wanted_skin = str(res.get("requested_skin_id", ""))

		var f_name: String = str(SkinRegistry.get_skin_data(_pending_offer_friend_skin).get("name", ""))
		var w_name: String = str(SkinRegistry.get_skin_data(_pending_offer_wanted_skin).get("name", ""))
		var my_qty: int = InventoryManager.get_owned_count(_pending_offer_wanted_skin)

		_set_pedestal_models_3d(_pending_offer_wanted_skin, false, _pending_offer_friend_skin, true)
		_offer_decision_label.text = "🤝 TAWARAN BARTER TERVERIFIKASI HMAC-SHA256:\nTeman menawarkan [%s] dan meminta [%s] milikmu (Stokmu: x%d)." % [
			f_name, w_name, my_qty
		]
		_offer_decision_box.visible = true
		_set_feedback("Tinjau kedua model Ular 3D di Portal atas, lalu pilih SETUJU atau TOLAK.", false)
		return

	# Untuk GIFT_CLAIMED, ESCROW_COMPLETED, atau ESCROW_REFUNDED
	var rec_skin: String = str(res.get("received_skin_id", "nokia_classic_voxel"))
	_pending_offer_code = ""
	_offer_decision_box.visible = false
	_claim_code_input.text = ""
	_set_pedestal_models_3d(InventoryManager.get_equipped_skin_id(), false, rec_skin, false)
	_play_portal_teleport_fx_3d(false, rec_skin, false)
	_set_feedback(str(res.get("message", "Transaksi berhasil!")), false)
	_refresh_all_trade_ui()


func _on_respond_offer_decision(accept_deal: bool) -> void:
	if _pending_offer_code.is_empty():
		return
	var res: Dictionary = OfflineTradeManager.respond_to_barter_offer(_pending_offer_code, accept_deal)
	if not bool(res.get("ok", false)):
		AudioManager.play_locked_buzz()
		_set_feedback(str(res.get("error", "Gagal memproses keputusan barter.")), true)
		return

	var reply_code: String = str(res.get("reply_code", ""))
	var rec_skin: String = str(res.get("received_skin_id", ""))
	_pending_offer_code = ""
	_offer_decision_box.visible = false
	_claim_code_input.text = ""

	if accept_deal and not rec_skin.is_empty():
		_set_pedestal_models_3d(InventoryManager.get_equipped_skin_id(), false, rec_skin, false)
		_play_portal_teleport_fx_3d(false, rec_skin, false)
		_open_qr_ticket_modal("BUKTI SETUJU BARTER (ACK) — BERIKAN KE TEMANMU!", reply_code)
	else:
		AudioManager.play_click()
		_open_qr_ticket_modal("KODE PEMBATALAN BARTER (REJ) — BERIKAN KE TEMANMU", reply_code)

	_set_feedback(str(res.get("message", "")), false)
	_refresh_all_trade_ui()


func _play_portal_teleport_fx_3d(left_to_right: bool, highlight_skin_id: String, right_as_hologram: bool) -> void:
	var cfg: Dictionary = SkinRegistry.get_skin_data(highlight_skin_id)
	var r_tier: int = int(cfg.get("rarity", 0))
	var col: Color = SkinRegistry.get_rarity_color(r_tier)

	AudioManager.play_capsule_reveal(maxi(2, r_tier))
	var beam_steps: Array[float] = [-2.2, -1.1, 0.0, 1.1, 2.2]
	if not left_to_right:
		beam_steps.reverse()

	for i in range(beam_steps.size()):
		var bx: float = beam_steps[i]
		ProceduralMeshBuilder.spawn_burst_particles_3d(self, Vector3(bx, 2.1, 0.0), col, 14)

	var dest_pos: Vector3 = RIGHT_PEDESTAL_POS if left_to_right else RIGHT_PEDESTAL_POS
	ProceduralMeshBuilder.spawn_coin_shower_3d(self, dest_pos + Vector3(0.0, 0.8, 0.0), 24)

	if right_as_hologram:
		_set_pedestal_models_3d(highlight_skin_id, false, highlight_skin_id, true)

	_portal_flash_light.light_color = col
	_portal_flash_light.light_energy = 5.0
	_portal_flash_light.visible = true
	var tw := create_tween()
	tw.tween_property(_portal_flash_light, "light_energy", 0.0, 0.65)
	tw.tween_callback(func() -> void: _portal_flash_light.visible = false)


func _open_qr_ticket_modal(title_txt: String, code_txt: String) -> void:
	_active_ticket_title = title_txt
	_active_ticket_code = code_txt
	_ticket_title_label.text = "🎫 " + title_txt
	_ticket_code_box.text = code_txt
	_ticket_qr_rect.texture = Base32Codec.build_qr_matrix_texture(code_txt, Color("#74c0fc"), Color("#080d14"))
	_ticket_modal.visible = true


# ==========================================
# KONSTRUKSI PANGGUNG ALTAR TELEPORTASI 3D
# ==========================================

func _build_cyan_hologram_shader() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha;
void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float scan = 0.55 + 0.45 * sin(VERTEX.y * 36.0 - TIME * 8.0);
	vec3 cyan = vec3(0.15, 0.88, 1.0);
	ALBEDO = cyan * 0.28;
	ROUGHNESS = 0.1;
	METALLIC = 0.3;
	EMISSION = cyan * (fres * 2.5 + scan * 0.9);
	ALPHA = clamp(0.42 + fres * 0.48 + scan * 0.10, 0.38, 0.92);
}
"""
	_cyan_holo_shader_mat = ShaderMaterial.new()
	_cyan_holo_shader_mat.shader = sh


func _apply_hologram_material_recursive(n: Node) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_override = _cyan_holo_shader_mat
	for c in n.get_children():
		_apply_hologram_material_recursive(c)


func _setup_portal_environment_3d() -> void:
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#060a10")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#5c7a99")
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = (GameManager.get_graphics_quality() != "low")
	env.glow_intensity = 0.72
	env.glow_bloom = 0.16
	env.glow_hdr_threshold = 0.80
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -25.0, 0.0)
	sun.light_color = Color("#eef7ff")
	sun.light_energy = 1.12
	sun.shadow_enabled = (GameManager.get_graphics_quality() != "low")
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)


func _build_teleport_altar_3d() -> void:
	var stage := Node3D.new()
	stage.name = "TeleportAltarStage3D"
	add_child(stage)

	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color("#131c2b")
	stone_mat.metallic = 0.55
	stone_mat.roughness = 0.30

	var left_glow_mat := StandardMaterial3D.new()
	left_glow_mat.albedo_color = Color("#a9e378")
	left_glow_mat.emission_enabled = true
	left_glow_mat.emission = Color("#82c91e")
	left_glow_mat.emission_energy_multiplier = 1.7

	var right_glow_mat := StandardMaterial3D.new()
	right_glow_mat.albedo_color = Color("#3bc9db")
	right_glow_mat.emission_enabled = true
	right_glow_mat.emission = Color("#22b8cf")
	right_glow_mat.emission_energy_multiplier = 1.8

	# Pedestal Kiri & Kanan di Y = 1.55 (Tampak jelas di paruh atas layar 3D)
	var positions: Array[Vector3] = [LEFT_PEDESTAL_POS, RIGHT_PEDESTAL_POS]
	for idx in range(2):
		var p_pos: Vector3 = positions[idx]
		var is_left: bool = (idx == 0)

		var base := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 1.55
		cyl.bottom_radius = 1.75
		cyl.height = 0.38
		cyl.radial_segments = 28
		base.mesh = cyl
		base.material_override = stone_mat
		base.position = p_pos
		stage.add_child(base)

		var ring := MeshInstance3D.new()
		var tr := TorusMesh.new()
		tr.inner_radius = 1.50
		tr.outer_radius = 1.62
		ring.mesh = tr
		ring.material_override = left_glow_mat if is_left else right_glow_mat
		ring.position = p_pos + Vector3(0.0, 0.21, 0.0)
		stage.add_child(ring)

		var caption := Label3D.new()
		caption.text = "PEDESTAL PENGIRIM" if is_left else "PORTAL PENERIMA / HOLOGRAM"
		caption.font_size = 28
		caption.outline_size = 8
		caption.modulate = Color("#d8f5a2") if is_left else Color("#99e9f2")
		caption.position = p_pos + Vector3(0.0, -0.34, 1.45)
		stage.add_child(caption)

		if is_left:
			_left_ring_outer = ring
		else:
			_right_ring_outer = ring

	# Jembatan Pipa Energi Teleportasi 3D Penghubung Kiri <-> Kanan
	_bridge_beam_mat = StandardMaterial3D.new()
	_bridge_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bridge_beam_mat.albedo_color = Color(0.25, 0.85, 1.0, 0.45)
	_bridge_beam_mat.emission_enabled = true
	_bridge_beam_mat.emission = Color("#3bc9db")
	_bridge_beam_mat.emission_energy_multiplier = 0.9

	var bridge := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.11
	bcyl.bottom_radius = 0.11
	bcyl.height = 3.2
	bridge.mesh = bcyl
	bridge.rotation.z = PI * 0.5
	bridge.material_override = _bridge_beam_mat
	bridge.position = Vector3(0.0, 2.05, -0.15)
	stage.add_child(bridge)

	_left_snake_holder = Node3D.new()
	_left_snake_holder.position = LEFT_PEDESTAL_POS + Vector3(0.0, 0.22, 0.0)
	add_child(_left_snake_holder)

	_right_snake_holder = Node3D.new()
	_right_snake_holder.position = RIGHT_PEDESTAL_POS + Vector3(0.0, 0.22, 0.0)
	add_child(_right_snake_holder)

	_portal_flash_light = OmniLight3D.new()
	_portal_flash_light.position = Vector3(0.0, 2.6, 1.2)
	_portal_flash_light.omni_range = 10.0
	_portal_flash_light.visible = false
	add_child(_portal_flash_light)


func _set_pedestal_models_3d(left_skin_id: String, left_holo: bool, right_skin_id: String, right_holo: bool) -> void:
	for c in _left_snake_holder.get_children():
		_left_snake_holder.remove_child(c)
		c.queue_free()
	for c in _right_snake_holder.get_children():
		_right_snake_holder.remove_child(c)
		c.queue_free()

	if not left_skin_id.is_empty():
		var ls := ProceduralMeshBuilder.build_showcase_snake_3d(left_skin_id, 5, false)
		ls.scale = Vector3(0.72, 0.72, 0.72)
		if left_holo:
			_apply_hologram_material_recursive(ls)
		_left_snake_holder.add_child(ls)

	if not right_skin_id.is_empty():
		var rs := ProceduralMeshBuilder.build_showcase_snake_3d(right_skin_id, 5, false)
		rs.scale = Vector3(0.72, 0.72, 0.72)
		if right_holo:
			_apply_hologram_material_recursive(rs)
		_right_snake_holder.add_child(rs)


# ==========================================
# ANTARMUKA UI PERTUKARAN OFFLINE & KARTU QR
# ==========================================

func _build_trade_ui() -> void:
	var root := Control.new()
	root.name = "OfflineTradeUIRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(root)

	# --- TOP BAR ---
	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 14.0
	top_panel.offset_top = 10.0
	top_panel.offset_right = -14.0
	top_panel.offset_bottom = 60.0
	top_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.09, 0.14, 0.92), Color("#3bc9db"), 2))
	root.add_child(top_panel)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 10)
	top_panel.add_child(top_hbox)

	var back_btn := _make_button("[ ◀ MENU UTAMA (ESC) ]", 13)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameManager.go_to_main_menu()
	)
	top_hbox.add_child(back_btn)

	_profile_id_label = _make_label("PROFIL A  |  ID: SNK-0000-0000", 15, Color("#ffd43b"))
	top_hbox.add_child(_profile_id_label)

	var copy_id_btn := _make_button("[ 📋 SALIN ID SAYA ]", 12)
	copy_id_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(SaveManager.get_player_id())
		AudioManager.play_coin_pickup()
		_set_feedback("Player ID (%s) berhasil disalin ke Clipboard!" % SaveManager.get_player_id(), false)
	)
	top_hbox.add_child(copy_id_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(sp)

	_switch_profile_btn = _make_button("[ 👥 DEMO KULIAH: GANTI KE PROFIL B ]", 12)
	_switch_profile_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.22, 0.15, 0.05, 0.95), Color("#ffd43b"), 1))
	_switch_profile_btn.pressed.connect(func() -> void:
		var new_slot: String = SaveManager.toggle_demo_profile_slot()
		AudioManager.play_coin_pickup()
		_pending_offer_code = ""
		_offer_decision_box.visible = false
		_set_feedback("👥 Beralih ke PROFIL %s (ID: %s) — 100%% Offline!" % [new_slot, SaveManager.get_player_id()], false)
		_refresh_all_trade_ui()
	)
	top_hbox.add_child(_switch_profile_btn)

	# --- PANEL UTAMA BAWAH (PARUH BAWAH LAYAR AGAR ALTAR 3D DI ATAS TERLIHAT JELAS) ---
	var main_panel := PanelContainer.new()
	main_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	main_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	main_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	main_panel.offset_left = -520.0
	main_panel.offset_right = 520.0
	main_panel.offset_top = -355.0
	main_panel.offset_bottom = -12.0
	main_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.08, 0.13, 0.93), Color("#3bc9db"), 2))
	root.add_child(main_panel)

	var main_vb := VBoxContainer.new()
	main_vb.add_theme_constant_override("separation", 8)
	main_panel.add_child(main_vb)

	# Baris 4 Tab Navigasi
	var tab_row := HBoxContainer.new()
	tab_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tab_row.add_theme_constant_override("separation", 8)
	main_vb.add_child(tab_row)

	var tab_titles: Array[String] = [
		"📤 1. KIRIM SKIN (1 ARAH)",
		"🤝 2. BARTER 1-LAWAN-1 (ESCROW)",
		"📥 3. KLAIM KODE / FILE .SNKTRADE",
		"📜 4. RIWAYAT & TIKET QR"
	]
	_tab_buttons.clear()
	for t_i in range(tab_titles.size()):
		var tb := _make_button(tab_titles[t_i], 13)
		var captured_t: int = t_i
		tb.pressed.connect(func() -> void: _switch_tab(captured_t, true))
		tab_row.add_child(tb)
		_tab_buttons.append(tb)

	# Banner Feedback Verifikasi HMAC-SHA256
	_status_banner_panel = PanelContainer.new()
	_status_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.18, 0.14, 0.92), Color("#63e6be"), 1))
	main_vb.add_child(_status_banner_panel)

	_status_banner_label = _make_label("🔐 Protokol Offline HMAC-SHA256 Siap — Tukar skin ke teman tanpa internet & tanpa server!", 13, Color("#d3f9d8"))
	_status_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_banner_panel.add_child(_status_banner_label)

	# Konten 4 Tab
	_build_tab_direct_gift(main_vb)
	_build_tab_barter_escrow(main_vb)
	_build_tab_redeem_claim(main_vb)
	_build_tab_history(main_vb)

	# Modal Kartu Tiket QR & FileDialog .snktrade
	_build_qr_ticket_modal(root)
	_build_file_dialogs(root)


func _build_tab_direct_gift(parent: VBoxContainer) -> void:
	_tab_gift_box = VBoxContainer.new()
	_tab_gift_box.add_theme_constant_override("separation", 10)
	parent.add_child(_tab_gift_box)

	var hint := _make_label("Pilih skin milikmu & masukkan Player ID teman. Begitu kode dibuat, stok skinmu langsung berkurang -1 secara permanen (Anti-Duplikasi).", 12, Color("#adb5bd"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tab_gift_box.add_child(hint)

	var row1 := HBoxContainer.new()
	row1.alignment = BoxContainer.ALIGNMENT_CENTER
	row1.add_theme_constant_override("separation", 10)
	_tab_gift_box.add_child(row1)

	row1.add_child(_make_label("SKIN DIKIRIM:", 14, Color("#a9e378")))
	_gift_skin_option = OptionButton.new()
	_gift_skin_option.custom_minimum_size = Vector2(360.0, 36.0)
	_gift_skin_option.item_selected.connect(func(_idx: int) -> void: _update_portal_preview_for_active_tab())
	row1.add_child(_gift_skin_option)

	row1.add_child(_make_label("KE PLAYER ID TEMAN:", 14, Color("#ffd43b")))
	_gift_target_input = LineEdit.new()
	_gift_target_input.placeholder_text = "SNK-XXXX-XXXX"
	_gift_target_input.custom_minimum_size = Vector2(190.0, 36.0)
	row1.add_child(_gift_target_input)

	var paste_btn := _make_button("[ 📋 TEMPEL ]", 12)
	paste_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_gift_target_input.text = DisplayServer.clipboard_get().strip_edges()
	)
	row1.add_child(paste_btn)

	var send_btn := _make_button("[ 🔒 KUNCI STOK SKIN & BUAT KODE PAKET KIRIM (GFT) ]", 15)
	send_btn.custom_minimum_size = Vector2(520.0, 44.0)
	send_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	send_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.14, 0.28, 0.16, 0.96), Color("#a9e378"), 2))
	send_btn.pressed.connect(_on_create_gift_pressed)
	_tab_gift_box.add_child(send_btn)


func _build_tab_barter_escrow(parent: VBoxContainer) -> void:
	_tab_barter_box = VBoxContainer.new()
	_tab_barter_box.add_theme_constant_override("separation", 8)
	parent.add_child(_tab_barter_box)

	# Sub-box A: Buat Tawaran Barter Baru
	_barter_create_subbox = VBoxContainer.new()
	_barter_create_subbox.add_theme_constant_override("separation", 8)
	_tab_barter_box.add_child(_barter_create_subbox)

	var row_sel := HBoxContainer.new()
	row_sel.alignment = BoxContainer.ALIGNMENT_CENTER
	row_sel.add_theme_constant_override("separation", 10)
	_barter_create_subbox.add_child(row_sel)

	row_sel.add_child(_make_label("TAWARKAN MILIKKU:", 13, Color("#a9e378")))
	_barter_my_skin_option = OptionButton.new()
	_barter_my_skin_option.custom_minimum_size = Vector2(290.0, 34.0)
	_barter_my_skin_option.item_selected.connect(func(_i: int) -> void: _update_portal_preview_for_active_tab())
	row_sel.add_child(_barter_my_skin_option)

	row_sel.add_child(_make_label("<-> MINTA DARI TEMAN:", 13, Color("#74c0fc")))
	_barter_req_skin_option = OptionButton.new()
	_barter_req_skin_option.custom_minimum_size = Vector2(290.0, 34.0)
	_barter_req_skin_option.item_selected.connect(func(_i: int) -> void: _update_portal_preview_for_active_tab())
	row_sel.add_child(_barter_req_skin_option)

	var row_tgt := HBoxContainer.new()
	row_tgt.alignment = BoxContainer.ALIGNMENT_CENTER
	row_tgt.add_theme_constant_override("separation", 10)
	_barter_create_subbox.add_child(row_tgt)

	row_tgt.add_child(_make_label("PLAYER ID TEMAN TUJUAN:", 13, Color("#ffd43b")))
	_barter_target_input = LineEdit.new()
	_barter_target_input.placeholder_text = "SNK-XXXX-XXXX"
	_barter_target_input.custom_minimum_size = Vector2(200.0, 34.0)
	row_tgt.add_child(_barter_target_input)

	var paste_b := _make_button("[ 📋 TEMPEL ID ]", 12)
	paste_b.pressed.connect(func() -> void:
		AudioManager.play_click()
		_barter_target_input.text = DisplayServer.clipboard_get().strip_edges()
	)
	row_tgt.add_child(paste_b)

	var create_ofr_btn := _make_button("[ 🤝 KUNCI DI ESCROW & BUAT KODE TAWARAN (OFR) ]", 14)
	create_ofr_btn.custom_minimum_size = Vector2(440.0, 40.0)
	create_ofr_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.12, 0.24, 0.34, 0.96), Color("#74c0fc"), 2))
	create_ofr_btn.pressed.connect(_on_create_barter_offer_pressed)
	row_tgt.add_child(create_ofr_btn)

	# Sub-box B: Status Escrow Aktif & Penyelesaian ACK / REJ
	_barter_escrow_subbox = VBoxContainer.new()
	_barter_escrow_subbox.add_theme_constant_override("separation", 8)
	_tab_barter_box.add_child(_barter_escrow_subbox)

	_escrow_info_label = _make_label("", 13, Color("#ffe066"))
	_escrow_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_barter_escrow_subbox.add_child(_escrow_info_label)

	var esc_row := HBoxContainer.new()
	esc_row.alignment = BoxContainer.ALIGNMENT_CENTER
	esc_row.add_theme_constant_override("separation", 10)
	_barter_escrow_subbox.add_child(esc_row)

	var show_ofr_qr_btn := _make_button("[ 🎫 LIHAT TIKET QR OFR ]", 13)
	show_ofr_qr_btn.pressed.connect(func() -> void:
		var esc: Dictionary = OfflineTradeManager.get_active_escrow()
		AudioManager.play_click()
		_open_qr_ticket_modal("KODE TAWARAN BARTER AKTIF (OFR)", str(esc.get("offer_code", "")))
	)
	esc_row.add_child(show_ofr_qr_btn)

	_escrow_reply_input = LineEdit.new()
	_escrow_reply_input.placeholder_text = "Masukkan Kode Balasan ACK-... atau REJ-... dari teman"
	_escrow_reply_input.custom_minimum_size = Vector2(410.0, 36.0)
	esc_row.add_child(_escrow_reply_input)

	var paste_ack := _make_button("[ 📋 TEMPEL ]", 12)
	paste_ack.pressed.connect(func() -> void:
		AudioManager.play_click()
		_escrow_reply_input.text = DisplayServer.clipboard_get().strip_edges()
	)
	esc_row.add_child(paste_ack)

	var finish_esc_btn := _make_button("[ ⚡ SELESAIKAN ESCROW ]", 13)
	finish_esc_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.18, 0.30, 0.14, 0.96), Color("#a9e378"), 2))
	finish_esc_btn.pressed.connect(_on_process_escrow_reply_pressed)
	esc_row.add_child(finish_esc_btn)


func _build_tab_redeem_claim(parent: VBoxContainer) -> void:
	_tab_claim_box = VBoxContainer.new()
	_tab_claim_box.add_theme_constant_override("separation", 8)
	parent.add_child(_tab_claim_box)

	_claim_my_id_label = _make_label("", 13, Color("#ffd43b"))
	_claim_my_id_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tab_claim_box.add_child(_claim_my_id_label)

	var in_row := HBoxContainer.new()
	in_row.alignment = BoxContainer.ALIGNMENT_CENTER
	in_row.add_theme_constant_override("separation", 8)
	_tab_claim_box.add_child(in_row)

	_claim_code_input = LineEdit.new()
	_claim_code_input.placeholder_text = "Ketik / Tempel Kode GFT-..., OFR-..., ACK-..., atau REJ-..."
	_claim_code_input.custom_minimum_size = Vector2(470.0, 38.0)
	in_row.add_child(_claim_code_input)

	var paste_c := _make_button("[ 📋 TEMPEL ]", 13)
	paste_c.pressed.connect(func() -> void:
		AudioManager.play_click()
		_claim_code_input.text = DisplayServer.clipboard_get().strip_edges()
	)
	in_row.add_child(paste_c)

	var open_file_btn := _make_button("[ 📂 BUKA FILE .SNKTRADE ]", 13)
	open_file_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_open_file_dialog.popup_centered(Vector2i(680, 440))
	)
	in_row.add_child(open_file_btn)

	var verify_btn := _make_button("[ ⚡ VERIFIKASI HMAC-SHA256 & PROSES KODE ]", 15)
	verify_btn.custom_minimum_size = Vector2(460.0, 42.0)
	verify_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	verify_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.14, 0.26, 0.36, 0.98), Color("#63e6be"), 2))
	verify_btn.pressed.connect(_on_verify_incoming_code_pressed)
	_tab_claim_box.add_child(verify_btn)

	# Kotak Konfirmasi Saat Menerima Tawaran Barter (OFR) dari Teman
	_offer_decision_box = PanelContainer.new()
	_offer_decision_box.add_theme_stylebox_override("panel", _make_panel_style(Color(0.12, 0.17, 0.26, 0.96), Color("#ffd43b"), 2))
	_offer_decision_box.visible = false
	_tab_claim_box.add_child(_offer_decision_box)

	var dec_vb := VBoxContainer.new()
	dec_vb.add_theme_constant_override("separation", 6)
	_offer_decision_box.add_child(dec_vb)

	_offer_decision_label = _make_label("", 13, Color("#fff3bf"))
	_offer_decision_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dec_vb.add_child(_offer_decision_label)

	var dec_btns := HBoxContainer.new()
	dec_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	dec_btns.add_theme_constant_override("separation", 14)
	dec_vb.add_child(dec_btns)

	var acc_btn := _make_button("[ ✅ SETUJU & TUKAR SEKARANG (BUAT KODE ACK) ]", 13)
	acc_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.14, 0.30, 0.16, 0.98), Color("#a9e378"), 2))
	acc_btn.pressed.connect(func() -> void: _on_respond_offer_decision(true))
	dec_btns.add_child(acc_btn)

	var rej_btn := _make_button("[ ❌ TOLAK TAWARAN (BUAT KODE BATAL REJ) ]", 13)
	rej_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.30, 0.10, 0.10, 0.98), Color("#ff8787"), 2))
	rej_btn.pressed.connect(func() -> void: _on_respond_offer_decision(false))
	dec_btns.add_child(rej_btn)


func _build_tab_history(parent: VBoxContainer) -> void:
	_tab_history_box = ScrollContainer.new()
	_tab_history_box.custom_minimum_size = Vector2(980.0, 210.0)
	_tab_history_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(_tab_history_box)

	_history_list_vbox = VBoxContainer.new()
	_history_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_list_vbox.add_theme_constant_override("separation", 6)
	_tab_history_box.add_child(_history_list_vbox)


func _build_qr_ticket_modal(root: Control) -> void:
	_ticket_modal = ColorRect.new()
	_ticket_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ticket_modal.color = Color(0.02, 0.04, 0.07, 0.84)
	_ticket_modal.visible = false
	root.add_child(_ticket_modal)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.custom_minimum_size = Vector2(680.0, 400.0)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.10, 0.16, 0.98), Color("#74c0fc"), 3))
	_ticket_modal.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	_ticket_title_label = _make_label("🎫 KARTU TIKET PERTUKARAN OFFLINE", 18, Color("#ffd43b"))
	_ticket_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_ticket_title_label)

	var mid_hbox := HBoxContainer.new()
	mid_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_hbox.add_theme_constant_override("separation", 20)
	vb.add_child(mid_hbox)

	var qr_frame := PanelContainer.new()
	qr_frame.add_theme_stylebox_override("panel", _make_panel_style(Color("#080d14"), Color("#74c0fc"), 2))
	mid_hbox.add_child(qr_frame)

	_ticket_qr_rect = TextureRect.new()
	_ticket_qr_rect.custom_minimum_size = Vector2(160.0, 160.0)
	_ticket_qr_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ticket_qr_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	qr_frame.add_child(_ticket_qr_rect)

	var right_vb := VBoxContainer.new()
	right_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	right_vb.add_theme_constant_override("separation", 10)
	mid_hbox.add_child(right_vb)

	right_vb.add_child(_make_label("KODE PAKET TERENKRIPSI HMAC-SHA256:", 13, Color("#99e9f2")))

	_ticket_code_box = LineEdit.new()
	_ticket_code_box.editable = false
	_ticket_code_box.custom_minimum_size = Vector2(420.0, 40.0)
	right_vb.add_child(_ticket_code_box)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	right_vb.add_child(act_row)

	var copy_code_btn := _make_button("[ 📋 SALIN KODE ]", 14)
	copy_code_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_active_ticket_code)
		AudioManager.play_coin_pickup()
		_set_feedback("Kode paket berhasil disalin ke Clipboard!", false)
	)
	act_row.add_child(copy_code_btn)

	var export_btn := _make_button("[ 💾 SIMPAN FILE .SNKTRADE ]", 14)
	export_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_save_file_dialog.current_file = "paket_skin_%s.snktrade" % _active_ticket_code.substr(0, 9).to_lower()
		_save_file_dialog.popup_centered(Vector2i(680, 440))
	)
	act_row.add_child(export_btn)

	var close_btn := _make_button("[ TUTUP KARTU TIKET (ESC) ]", 14)
	close_btn.custom_minimum_size = Vector2(260.0, 40.0)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_ticket_modal.visible = false
	)
	vb.add_child(close_btn)


func _build_file_dialogs(root: Control) -> void:
	_save_file_dialog = FileDialog.new()
	_save_file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_save_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_save_file_dialog.add_filter("*.snktrade ; Paket Tukar Skin Retro Snake 3D")
	_save_file_dialog.file_selected.connect(func(path: String) -> void:
		if OfflineTradeManager.save_code_to_snktrade_file(path, _active_ticket_code, _active_ticket_title):
			AudioManager.play_coin_pickup()
			_set_feedback("💾 File paket berhasil disimpan ke: %s" % path, false)
		else:
			AudioManager.play_locked_buzz()
			_set_feedback("Gagal menulis file .snktrade pada lokasi tersebut.", true)
	)
	root.add_child(_save_file_dialog)

	_open_file_dialog = FileDialog.new()
	_open_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_open_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_open_file_dialog.add_filter("*.snktrade ; Paket Tukar Skin Retro Snake 3D")
	_open_file_dialog.file_selected.connect(func(path: String) -> void:
		var loaded_code: String = OfflineTradeManager.read_code_from_snktrade_file(path)
		if loaded_code.is_empty():
			AudioManager.play_locked_buzz()
			_set_feedback("File .snktrade kosong atau rusak!", true)
		else:
			AudioManager.play_click()
			_claim_code_input.text = loaded_code
			_process_any_incoming_code(loaded_code)
	)
	root.add_child(_open_file_dialog)


func _connect_signals() -> void:
	OfflineTradeManager.trade_state_changed.connect(_refresh_all_trade_ui)
	InventoryManager.inventory_updated.connect(_refresh_all_trade_ui)


func _refresh_all_trade_ui() -> void:
	var pid: String = SaveManager.get_player_id()
	var slot: String = SaveManager.active_profile_slot
	var other_slot: String = "B" if slot == "A" else "A"

	_profile_id_label.text = "👤 PROFIL %s   |   PLAYER ID: %s" % [slot, pid]
	_switch_profile_btn.text = "[ 👥 DEMO KULIAH: GANTI KE PROFIL %s ]" % other_slot
	_claim_my_id_label.text = "Berikan Player ID aktifmu ke teman pengirim:   %s   (100%% Offline Tanpa Server)" % pid

	for i in range(_tab_buttons.size()):
		var is_active: bool = (i == current_tab)
		var b_col: Color = Color("#63e6be") if is_active else Color("#3b5bdb")
		var bg_col: Color = Color(0.14, 0.25, 0.36, 0.98) if is_active else Color(0.08, 0.12, 0.20, 0.90)
		_tab_buttons[i].add_theme_stylebox_override("normal", _make_panel_style(bg_col, b_col, 2 if is_active else 1))

	_tab_gift_box.visible = (current_tab == TradeTab.DIRECT_GIFT)
	_tab_barter_box.visible = (current_tab == TradeTab.BARTER_ESCROW)
	_tab_claim_box.visible = (current_tab == TradeTab.REDEEM_CLAIM)
	_tab_history_box.visible = (current_tab == TradeTab.HISTORY_LOG)

	_populate_dropdowns()
	_refresh_escrow_view()
	_rebuild_history_list()
	_update_portal_preview_for_active_tab()


func _populate_dropdowns() -> void:
	_tradable_ids = OfflineTradeManager.get_tradable_skin_ids()
	_all_catalog_ids = SkinRegistry.get_all_skin_ids()

	var prev_gift_sel: int = maxi(0, _gift_skin_option.selected)
	_gift_skin_option.clear()
	_barter_my_skin_option.clear()

	if _tradable_ids.is_empty():
		_gift_skin_option.add_item("(Belum ada stok skin berlebih untuk dikirim)")
		_barter_my_skin_option.add_item("(Belum ada stok skin layak tukar)")
	else:
		for sid: String in _tradable_ids:
			var cfg: Dictionary = SkinRegistry.get_skin_data(sid)
			var r_name: String = SkinRegistry.get_rarity_name(int(cfg.get("rarity", 0)))
			var qty: int = InventoryManager.get_owned_count(sid)
			var label: String = "[%s] %s (Stok: x%d)" % [r_name, str(cfg.get("name", sid)), qty]
			_gift_skin_option.add_item(label)
			_barter_my_skin_option.add_item(label)
		_gift_skin_option.select(clampi(prev_gift_sel, 0, _tradable_ids.size() - 1))
		_barter_my_skin_option.select(clampi(prev_gift_sel, 0, _tradable_ids.size() - 1))

	if _barter_req_skin_option.item_count != _all_catalog_ids.size():
		_barter_req_skin_option.clear()
		for sid: String in _all_catalog_ids:
			var cfg: Dictionary = SkinRegistry.get_skin_data(sid)
			var r_name: String = SkinRegistry.get_rarity_name(int(cfg.get("rarity", 0)))
			_barter_req_skin_option.add_item("[%s] %s" % [r_name, str(cfg.get("name", sid))])
		if _all_catalog_ids.size() > 11:
			_barter_req_skin_option.select(11) # Default contoh ke Legendary Golden Pharaoh


func _refresh_escrow_view() -> void:
	var has_esc: bool = OfflineTradeManager.has_active_escrow()
	_barter_create_subbox.visible = not has_esc
	_barter_escrow_subbox.visible = has_esc

	if has_esc:
		var esc: Dictionary = OfflineTradeManager.get_active_escrow()
		var o_id: String = str(esc.get("offered_skin_id", ""))
		var r_id: String = str(esc.get("requested_skin_id", ""))
		var o_name: String = str(SkinRegistry.get_skin_data(o_id).get("name", o_id))
		var r_name: String = str(SkinRegistry.get_skin_data(r_id).get("name", r_id))
		var tgt: String = str(esc.get("target_player_id", ""))
		_escrow_info_label.text = "🔒 ESCROW AKTIF KE %s: [%s] milikmu sedang dikunci menunggu [%s].\nMasukkan Kode Balasan ACK-... (atau REJ-... jika batal) dari temanmu:" % [
			tgt, o_name, r_name
		]


func _rebuild_history_list() -> void:
	for c in _history_list_vbox.get_children():
		_history_list_vbox.remove_child(c)
		c.queue_free()

	var hist: Array = OfflineTradeManager.get_trade_history()
	if hist.is_empty():
		var empty_lbl := _make_label("Belum ada riwayat pertukaran skin pada Profil ini.", 13, Color("#868e96"))
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_history_list_vbox.add_child(empty_lbl)
		return

	for item_var in hist:
		var entry: Dictionary = item_var as Dictionary
		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.13, 0.21, 0.90), Color("#364fc7"), 1))
		_history_list_vbox.add_child(row_panel)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row_panel.add_child(hb)

		var cat: String = str(entry.get("category", "TRADE"))
		var summ: String = str(entry.get("summary", ""))
		var t_str: String = str(entry.get("time_str", ""))
		var code_s: String = str(entry.get("code", ""))

		var info_lbl := _make_label("[%s] %s  (%s)" % [cat, summ, t_str], 12, Color("#e7f5ff"))
		info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info_lbl)

		var qr_btn := _make_button("[ 🎫 TIKET QR ]", 11)
		qr_btn.pressed.connect(func() -> void:
			AudioManager.play_click()
			_open_qr_ticket_modal(cat + " — " + summ, code_s)
		)
		hb.add_child(qr_btn)

		var cp_btn := _make_button("[ 📋 SALIN ]", 11)
		cp_btn.pressed.connect(func() -> void:
			DisplayServer.clipboard_set(code_s)
			AudioManager.play_coin_pickup()
			_set_feedback("Kode dari riwayat berhasil disalin!", false)
		)
		hb.add_child(cp_btn)


func _update_portal_preview_for_active_tab() -> void:
	if current_tab == TradeTab.DIRECT_GIFT:
		if not _tradable_ids.is_empty():
			var idx: int = clampi(_gift_skin_option.selected, 0, _tradable_ids.size() - 1)
			var sid: String = _tradable_ids[idx]
			_set_pedestal_models_3d(sid, false, sid, true)
		else:
			_set_pedestal_models_3d(InventoryManager.get_equipped_skin_id(), false, "", true)
	elif current_tab == TradeTab.BARTER_ESCROW:
		if OfflineTradeManager.has_active_escrow():
			var esc: Dictionary = OfflineTradeManager.get_active_escrow()
			_set_pedestal_models_3d(str(esc.get("offered_skin_id", "")), false, str(esc.get("requested_skin_id", "")), true)
		else:
			var left_id: String = InventoryManager.get_equipped_skin_id()
			if not _tradable_ids.is_empty():
				left_id = _tradable_ids[clampi(_barter_my_skin_option.selected, 0, _tradable_ids.size() - 1)]
			var right_id: String = _all_catalog_ids[clampi(_barter_req_skin_option.selected, 0, _all_catalog_ids.size() - 1)]
			_set_pedestal_models_3d(left_id, false, right_id, true)
	elif current_tab == TradeTab.REDEEM_CLAIM and _pending_offer_code.is_empty():
		_set_pedestal_models_3d(InventoryManager.get_equipped_skin_id(), false, "", false)


func _make_panel_style(bg_col: Color, border_col: Color, border_w: int) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(border_w)
	st.set_corner_radius_all(6)
	st.content_margin_left = 10.0
	st.content_margin_right = 10.0
	st.content_margin_top = 6.0
	st.content_margin_bottom = 6.0
	return st


func _make_label(txt: String, sz: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	return lbl


func _make_button(txt: String, font_sz: int) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", Color("#e3fafc"))
	btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.09, 0.15, 0.24, 0.92), Color("#3bc9db"), 1))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.16, 0.26, 0.40, 0.97), Color("#99e9f2"), 1))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.07, 0.11, 0.18, 1.0), Color("#ffd43b"), 1))
	return btn
