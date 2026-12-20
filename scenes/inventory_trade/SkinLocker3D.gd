extends Node3D
## SkinLocker3D.gd
## Ruang Podium Koleksi 16 Skin Ular 3D (3D Turntable Showcase):
## - Podium silinder 3D yang dapat diputar 360 derajat dengan Mouse Drag & Zoom In/Out dengan Scroll Wheel
## - Menampilkan model Ular 3D 7 segmen Kurva-S beserta aksesoris kepala, shader, dan jejak partikel live
## - Menampilkan siluet 3D misterius ("???") untuk skin yang belum didapatkan dari Gacha
## - Mendukung Equip skin aktif serta Salvage (peleburan stok duplikat >= 2 menjadi Snake Coins).

const PODIUM_CENTER := Vector3(1.15, 0.0, 0.0)
const ZOOM_MIN: float = 4.2
const ZOOM_MAX: float = 8.6

@onready var locker_camera: Camera3D = $LockerCamera3D
@onready var ui_layer: CanvasLayer = $LockerUILayer

var selected_skin_id: String = "nokia_classic_voxel"

var _turntable_pivot: Node3D
var _snake_statue_holder: Node3D
var _podium_ring_mat: StandardMaterial3D
var _podium_omni_light: OmniLight3D

var _is_dragging_turntable: bool = false
var _zoom_distance: float = 6.2
var _current_zoom: float = 6.2

# Referensi UI
var _coins_label: Label
var _unlocked_summary_label: Label
var _fs_btn: Button
var _mute_btn: Button

var _skin_list_buttons: Dictionary = {}
var _detail_panel: PanelContainer
var _rarity_badge_label: Label
var _skin_name_label: Label
var _stock_badge_label: Label
var _lore_label: Label
var _equip_btn: Button
var _salvage_btn: Button
var _feedback_label: Label


func _ready() -> void:
	selected_skin_id = InventoryManager.get_equipped_skin_id()
	_setup_locker_environment_3d()
	_build_turntable_podium_3d()
	_build_locker_ui()
	_connect_signals()
	_select_skin(selected_skin_id, false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_pause"):
		AudioManager.play_click()
		GameManager.go_to_main_menu()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		_is_dragging_turntable = st.pressed
	elif event is InputEventScreenDrag and _is_dragging_turntable:
		var sd := event as InputEventScreenDrag
		if _turntable_pivot != null:
			_turntable_pivot.rotation.y += sd.relative.x * 0.011
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_is_dragging_turntable = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_distance = clampf(_zoom_distance - 0.45, ZOOM_MIN, ZOOM_MAX)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_distance = clampf(_zoom_distance + 0.45, ZOOM_MIN, ZOOM_MAX)
	elif event is InputEventMouseMotion and _is_dragging_turntable:
		var mm := event as InputEventMouseMotion
		if _turntable_pivot != null:
			_turntable_pivot.rotation.y += mm.relative.x * 0.011


func _process(delta: float) -> void:
	if _turntable_pivot != null and not _is_dragging_turntable:
		_turntable_pivot.rotation.y += deg_to_rad(20.0) * delta

	_current_zoom = lerpf(_current_zoom, _zoom_distance, 1.0 - exp(-8.0 * delta))
	var cam_pos := PODIUM_CENTER + Vector3(0.0, 1.45 + (_current_zoom * 0.24), _current_zoom)
	locker_camera.global_position = cam_pos
	locker_camera.look_at(PODIUM_CENTER + Vector3(0.0, 0.78, 0.0), Vector3.UP)


func _select_skin(skin_id: String, play_sfx: bool = true) -> void:
	if play_sfx:
		AudioManager.play_click()
	selected_skin_id = skin_id
	if _feedback_label != null:
		_feedback_label.text = "Tip: Klik & geser layar untuk memutar podium 360° • Scroll mouse untuk Zoom In/Out!"
		_feedback_label.add_theme_color_override("font_color", Color("#9eb382"))
	_rebuild_showcase_snake_3d()
	_refresh_all_ui()


func _rebuild_showcase_snake_3d() -> void:
	for child in _snake_statue_holder.get_children():
		_snake_statue_holder.remove_child(child)
		child.queue_free()

	var cfg: Dictionary = SkinRegistry.get_skin_data(selected_skin_id)
	var r_tier: int = int(cfg.get("rarity", SkinRegistry.Rarity.COMMON))
	var r_col: Color = SkinRegistry.get_rarity_color(r_tier)
	var owned: bool = InventoryManager.is_skin_owned(selected_skin_id)

	_podium_ring_mat.albedo_color = r_col
	_podium_ring_mat.emission = r_col
	_podium_omni_light.light_color = r_col
	_podium_omni_light.light_energy = 2.0 if owned else 0.75

	var statue := ProceduralMeshBuilder.build_showcase_snake_3d(selected_skin_id, 7, not owned)
	statue.position = Vector3(0.0, 0.42, 0.0)
	_snake_statue_holder.add_child(statue)


func _on_equip_pressed() -> void:
	if not InventoryManager.is_skin_owned(selected_skin_id):
		AudioManager.play_click()
		GameManager.go_to_gacha_machine()
		return

	if InventoryManager.equip_skin(selected_skin_id):
		AudioManager.play_coin_pickup()
		var cfg: Dictionary = SkinRegistry.get_skin_data(selected_skin_id)
		_feedback_label.text = "✅ Skin [%s] resmi dipakai! Ular di Arena 3D & Main Menu kini berwujud skin ini." % str(cfg.get("name", ""))
		_feedback_label.add_theme_color_override("font_color", Color("#a9e378"))
		_refresh_all_ui()


func _on_salvage_pressed() -> void:
	var qty: int = InventoryManager.get_owned_count(selected_skin_id)
	if qty < 2:
		AudioManager.play_locked_buzz()
		return

	var gained: int = InventoryManager.salvage_duplicate(selected_skin_id)
	if gained > 0:
		AudioManager.play_coin_pickup()
		ProceduralMeshBuilder.spawn_coin_shower_3d(self, PODIUM_CENTER + Vector3(0.0, 1.2, 0.0), 20)
		_feedback_label.text = "♻️ Berhasil melebur 1 duplikat menjadi +%d 🪙 Snake Coins!" % gained
		_feedback_label.add_theme_color_override("font_color", Color("#ffd43b"))
		_refresh_all_ui()


# ==========================================
# KONSTRUKSI PODIUM PUTAR 3D (TURNTABLE)
# ==========================================

func _setup_locker_environment_3d() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#090d14")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#70859e")
	env.ambient_light_energy = 0.46
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.72
	env.glow_bloom = 0.16
	env.glow_hdr_threshold = 0.80
	world_env.environment = env
	add_child(world_env)

	var main_light := DirectionalLight3D.new()
	main_light.rotation_degrees = Vector3(-46.0, -32.0, 0.0)
	main_light.light_color = Color("#fff9ed")
	main_light.light_energy = 1.18
	main_light.shadow_enabled = true
	main_light.directional_shadow_max_distance = 40.0
	add_child(main_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-28.0, 145.0, 0.0)
	rim_light.light_color = Color("#99e9f2")
	rim_light.light_energy = 0.36
	add_child(rim_light)


func _build_turntable_podium_3d() -> void:
	var room := Node3D.new()
	room.name = "LockerRoom3D"
	add_child(room)

	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#0f1520")
	floor_mat.roughness = 0.68
	floor_mat.metallic = 0.22

	var fl := MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(26.0, 0.4, 20.0)
	fl.mesh = fbox
	fl.material_override = floor_mat
	fl.position = Vector3(0.0, -0.2, 0.0)
	room.add_child(fl)

	_turntable_pivot = Node3D.new()
	_turntable_pivot.name = "TurntablePodiumPivot3D"
	_turntable_pivot.position = PODIUM_CENTER
	add_child(_turntable_pivot)

	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color("#1b2538")
	base_mat.metallic = 0.65
	base_mat.roughness = 0.25

	var disc := MeshInstance3D.new()
	var dc := CylinderMesh.new()
	dc.top_radius = 2.35
	dc.bottom_radius = 2.55
	dc.height = 0.42
	dc.radial_segments = 36
	disc.mesh = dc
	disc.material_override = base_mat
	disc.position = Vector3(0.0, 0.21, 0.0)
	_turntable_pivot.add_child(disc)

	_podium_ring_mat = StandardMaterial3D.new()
	_podium_ring_mat.albedo_color = Color("#9eb382")
	_podium_ring_mat.emission_enabled = true
	_podium_ring_mat.emission = Color("#9eb382")
	_podium_ring_mat.emission_energy_multiplier = 1.65

	var ring := MeshInstance3D.new()
	var torus_m := TorusMesh.new()
	torus_m.inner_radius = 2.28
	torus_m.outer_radius = 2.39
	ring.mesh = torus_m
	ring.material_override = _podium_ring_mat
	ring.position = Vector3(0.0, 0.43, 0.0)
	_turntable_pivot.add_child(ring)

	_snake_statue_holder = Node3D.new()
	_snake_statue_holder.name = "SnakeStatueHolder3D"
	_turntable_pivot.add_child(_snake_statue_holder)

	_podium_omni_light = OmniLight3D.new()
	_podium_omni_light.position = PODIUM_CENTER + Vector3(0.0, 2.8, 1.2)
	_podium_omni_light.omni_range = 8.5
	_podium_omni_light.light_energy = 1.8
	add_child(_podium_omni_light)


# ==========================================
# ANTARMUKA UI KATALOG 16 SKIN & MANAJEMEN STOK
# ==========================================

func _build_locker_ui() -> void:
	var root := Control.new()
	root.name = "LockerUIRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(root)

	# --- TOP BAR ---
	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 14.0
	top_panel.offset_top = 10.0
	top_panel.offset_right = -14.0
	top_panel.offset_bottom = 62.0
	top_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.14, 0.92), Color("#74c0fc"), 2))
	root.add_child(top_panel)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 12)
	top_panel.add_child(top_hbox)

	var back_btn := _make_button("[ ◀ MENU UTAMA (ESC) ]", 13)
	back_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameManager.go_to_main_menu()
	)
	top_hbox.add_child(back_btn)

	_coins_label = _make_label("🪙 SALDO: 100 KOIN", 18, Color("#ffd43b"))
	top_hbox.add_child(_coins_label)

	_unlocked_summary_label = _make_label("KOLEKSI TERBUKA: 1 / 16 SKIN", 15, Color("#a9e378"))
	top_hbox.add_child(_unlocked_summary_label)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hbox.add_child(sp)

	var zoom_in_btn := _make_button("[ 🔍 + ]", 13)
	zoom_in_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_zoom_distance = clampf(_zoom_distance - 0.65, ZOOM_MIN, ZOOM_MAX)
	)
	top_hbox.add_child(zoom_in_btn)

	var zoom_out_btn := _make_button("[ 🔍 - ]", 13)
	zoom_out_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_zoom_distance = clampf(_zoom_distance + 0.65, ZOOM_MIN, ZOOM_MAX)
	)
	top_hbox.add_child(zoom_out_btn)

	var to_gacha_btn := _make_button("[ 🔮 KE MESIN GACHA 3D ]", 13)
	to_gacha_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.22, 0.12, 0.30, 0.95), Color("#cc5de8"), 2))
	to_gacha_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameManager.go_to_gacha_machine()
	)
	top_hbox.add_child(to_gacha_btn)

	_fs_btn = _make_button("[F] FULL", 12)
	_fs_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameManager.toggle_fullscreen()
	)
	top_hbox.add_child(_fs_btn)

	_mute_btn = _make_button("[M] SFX: ON", 12)
	_mute_btn.pressed.connect(func() -> void: GameManager.toggle_mute())
	top_hbox.add_child(_mute_btn)

	# --- PANEL KIRI: DAFTAR SCROLL 16 SKIN ---
	var list_panel := PanelContainer.new()
	list_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	list_panel.offset_left = 14.0
	list_panel.offset_top = 74.0
	list_panel.offset_right = 344.0
	list_panel.offset_bottom = 706.0
	list_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.14, 0.90), Color("#4dabf7"), 2))
	root.add_child(list_panel)

	var list_outer_vb := VBoxContainer.new()
	list_outer_vb.add_theme_constant_override("separation", 8)
	list_panel.add_child(list_outer_vb)

	var list_title := _make_label("🐍 KATALOG 16 SKIN 3D", 16, Color("#74c0fc"))
	list_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list_outer_vb.add_child(list_title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_outer_vb.add_child(scroll)

	var items_vb := VBoxContainer.new()
	items_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items_vb.add_theme_constant_override("separation", 6)
	scroll.add_child(items_vb)

	_skin_list_buttons.clear()
	for sid: String in SkinRegistry.get_all_skin_ids():
		var item_btn := _make_button(sid, 13)
		item_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item_btn.custom_minimum_size = Vector2(290.0, 36.0)
		var captured_id: String = sid
		item_btn.pressed.connect(func() -> void: _select_skin(captured_id, true))
		items_vb.add_child(item_btn)
		_skin_list_buttons[sid] = item_btn

	# --- PANEL BAWAH KANAN: DETAIL SKIN & TOMBOL EQUIP / SALVAGE ---
	_detail_panel = PanelContainer.new()
	_detail_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_detail_panel.offset_left = -890.0
	_detail_panel.offset_right = -14.0
	_detail_panel.offset_top = -196.0
	_detail_panel.offset_bottom = -14.0
	_detail_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.14, 0.92), Color("#9eb382"), 2))
	root.add_child(_detail_panel)

	var det_vb := VBoxContainer.new()
	det_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	det_vb.add_theme_constant_override("separation", 6)
	_detail_panel.add_child(det_vb)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 14)
	det_vb.add_child(title_row)

	_rarity_badge_label = _make_label("[COMMON]", 16, Color("#9eb382"))
	title_row.add_child(_rarity_badge_label)

	_skin_name_label = _make_label("Nokia Classic Voxel", 22, Color("#ffffff"))
	title_row.add_child(_skin_name_label)

	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(sp2)

	_stock_badge_label = _make_label("STOK MILIKMU: x1", 16, Color("#ffd43b"))
	title_row.add_child(_stock_badge_label)

	_lore_label = _make_label("", 13, Color("#ced4da"))
	_lore_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	det_vb.add_child(_lore_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)
	det_vb.add_child(btn_row)

	_equip_btn = _make_button("[ 🐍 PAKAI SKIN INI ]", 15)
	_equip_btn.custom_minimum_size = Vector2(320.0, 42.0)
	_equip_btn.pressed.connect(_on_equip_pressed)
	btn_row.add_child(_equip_btn)

	_salvage_btn = _make_button("[ ♻️ LEBUR 1 DUPLIKAT (+20 🪙) ]", 14)
	_salvage_btn.custom_minimum_size = Vector2(350.0, 42.0)
	_salvage_btn.pressed.connect(_on_salvage_pressed)
	btn_row.add_child(_salvage_btn)

	_feedback_label = _make_label("Tip: Klik & geser layar untuk memutar podium 360° • Scroll mouse untuk Zoom In/Out!", 12, Color("#9eb382"))
	det_vb.add_child(_feedback_label)


func _connect_signals() -> void:
	EconomyManager.coins_changed.connect(_on_economy_coins_changed)
	InventoryManager.inventory_updated.connect(_refresh_all_ui)
	GameManager.fullscreen_toggled.connect(_on_fullscreen_changed)
	GameManager.mute_toggled.connect(_on_mute_changed)


func _on_economy_coins_changed(_b: int, _d: int) -> void:
	_refresh_all_ui()


func _on_fullscreen_changed(_fs: bool) -> void:
	_refresh_all_ui()


func _on_mute_changed(_m: bool) -> void:
	_refresh_all_ui()


func _refresh_all_ui() -> void:
	if _coins_label != null:
		_coins_label.text = "🪙 SALDO: %d KOIN" % EconomyManager.get_coins()
	if _unlocked_summary_label != null:
		_unlocked_summary_label.text = "KOLEKSI TERBUKA: %d / %d SKIN" % [
			InventoryManager.get_unique_unlocked_count(),
			SkinRegistry.get_skin_count()
		]
	if _fs_btn != null:
		_fs_btn.text = "[F] WIN" if GameManager.is_fullscreen() else "[F] FULL"
	if _mute_btn != null:
		_mute_btn.text = "[M] SFX: OFF" if GameManager.is_muted() else "[M] SFX: ON"

	var equipped_id: String = InventoryManager.get_equipped_skin_id()

	# Refresh 16 tombol di daftar kiri
	for sid_var in _skin_list_buttons.keys():
		var sid: String = str(sid_var)
		var btn: Button = _skin_list_buttons[sid] as Button
		var cfg: Dictionary = SkinRegistry.get_skin_data(sid)
		var r_tier: int = int(cfg.get("rarity", 0))
		var r_col: Color = SkinRegistry.get_rarity_color(r_tier)
		var r_short: String = SkinRegistry.get_rarity_name(r_tier).substr(0, 1)
		var qty: int = InventoryManager.get_owned_count(sid)
		var is_sel: bool = (sid == selected_skin_id)

		if qty > 0:
			var eq_tag: String = " [✓]" if sid == equipped_id else ""
			btn.text = "[%s] %s (x%d)%s" % [r_short, str(cfg.get("name", sid)), qty, eq_tag]
			btn.add_theme_color_override("font_color", r_col.lerp(Color.WHITE, 0.35))
		else:
			btn.text = "[%s] 🔒 ??? (%s)" % [r_short, SkinRegistry.get_rarity_name(r_tier)]
			btn.add_theme_color_override("font_color", Color("#868e96"))

		var b_col: Color = r_col if is_sel else Color("#3b4d66")
		var bg_col: Color = Color(0.16, 0.22, 0.34, 0.98) if is_sel else Color(0.09, 0.13, 0.20, 0.88)
		btn.add_theme_stylebox_override("normal", _make_panel_style(bg_col, b_col, 2 if is_sel else 1))

	# Refresh panel detail kanan bawah
	var sel_cfg: Dictionary = SkinRegistry.get_skin_data(selected_skin_id)
	var sel_tier: int = int(sel_cfg.get("rarity", 0))
	var sel_col: Color = SkinRegistry.get_rarity_color(sel_tier)
	var sel_rate: String = SkinRegistry.get_rarity_rate_text(sel_tier)
	var sel_salvage: int = SkinRegistry.get_salvage_value(sel_tier)
	var sel_qty: int = InventoryManager.get_owned_count(selected_skin_id)

	_detail_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.14, 0.94), sel_col, 2))
	_rarity_badge_label.text = "[ %s • %s ]" % [SkinRegistry.get_rarity_name(sel_tier), sel_rate]
	_rarity_badge_label.add_theme_color_override("font_color", sel_col)

	if sel_qty > 0:
		_skin_name_label.text = str(sel_cfg.get("name", selected_skin_id))
		_stock_badge_label.text = "STOK MILIKMU: x%d" % sel_qty
		_stock_badge_label.add_theme_color_override("font_color", Color("#ffd43b"))
		_lore_label.text = str(sel_cfg.get("lore", ""))

		var is_eq: bool = (equipped_id == selected_skin_id)
		_equip_btn.disabled = is_eq
		_equip_btn.text = "[ ✓ SEDANG DIPAKAI ]" if is_eq else "[ 🐍 PAKAI SKIN INI (EQUIP) ]"

		_salvage_btn.visible = true
		_salvage_btn.disabled = (sel_qty < 2)
		if sel_qty >= 2:
			_salvage_btn.text = "[ ♻️ LEBUR 1 DUPLIKAT (+%d 🪙) ]" % sel_salvage
		else:
			_salvage_btn.text = "[ 🔒 BUTUH >=2 STOK UNTUK LEBUR (+%d 🪙) ]" % sel_salvage
	else:
		_skin_name_label.text = "??? (SKIN BELUM DITEMUKAN)"
		_stock_badge_label.text = "BELUM DIMILIKI (x0)"
		_stock_badge_label.add_theme_color_override("font_color", Color("#ff8577"))
		_lore_label.text = "Siluet 3D terkunci. Putar Mesin Kapsul Gacha 3D (peluang tier %s: %s) atau tukar dari teman untuk membuka skin ini!" % [
			SkinRegistry.get_rarity_name(sel_tier), sel_rate
		]
		_equip_btn.disabled = false
		_equip_btn.text = "[ 🔮 CARI DI MESIN GACHA 3D ]"
		_salvage_btn.visible = false


func _make_panel_style(bg_col: Color, border_col: Color, border_w: int) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = border_col
	st.set_border_width_all(border_w)
	st.set_corner_radius_all(6)
	st.content_margin_left = 12.0
	st.content_margin_right = 12.0
	st.content_margin_top = 7.0
	st.content_margin_bottom = 7.0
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
	btn.add_theme_color_override("font_color", Color("#e7f5ff"))
	btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.11, 0.16, 0.25, 0.92), Color("#4dabf7"), 1))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.19, 0.27, 0.42, 0.97), Color("#a5d8ff"), 1))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.08, 0.12, 0.18, 1.0), Color("#ffd43b"), 1))
	return btn
