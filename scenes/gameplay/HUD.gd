class_name PlayHUD
extends CanvasLayer
## HUD.gd
## Overlay UI bergaya Retro-Arcade Nokia di atas viewport 3D untuk Bagian 1
## (dirancang modular agar siap diperluas dengan EXP Bar & Timer Tikus pada Bagian 2).

signal restart_requested
signal pause_toggle_requested
signal camera_switch_requested

var _score_label: Label
var _high_score_label: Label
var _cam_btn: Button
var _pause_btn: Button
var _fs_btn: Button
var _mute_btn: Button

var _waiting_panel: PanelContainer
var _waiting_label: Label
var _pause_overlay: Control
var _gameover_overlay: Control
var _gameover_reason_label: Label
var _gameover_score_label: Label
var _gameover_high_label: Label
var _gameover_new_badge: Label

var _pulse_clock: float = 0.0


func _ready() -> void:
	_build_hud_interface()
	_connect_global_signals()
	_refresh_top_bar()


func _process(delta: float) -> void:
	_pulse_clock += delta
	if _waiting_panel != null and _waiting_panel.visible:
		_waiting_label.modulate.a = 0.45 + 0.55 * (0.5 + 0.5 * sin(_pulse_clock * 5.0))
	if _gameover_overlay != null and _gameover_overlay.visible and _gameover_new_badge.visible:
		var s := 1.0 + 0.06 * sin(_pulse_clock * 7.0)
		_gameover_new_badge.scale = Vector2(s, s)


func set_waiting_for_input(waiting: bool) -> void:
	if _waiting_panel != null:
		_waiting_panel.visible = waiting


func set_paused_overlay(is_paused: bool) -> void:
	if _pause_overlay != null:
		_pause_overlay.visible = is_paused
	if _pause_btn != null:
		_pause_btn.text = "[P] RESUME" if is_paused else "[P] PAUSE"


func show_game_over(reason: String, final_score: int, high_score: int, is_new_high: bool) -> void:
	if _gameover_overlay == null:
		return

	var reason_msg := "TABRAKAN TERJADI!"
	match reason:
		"WALL":
			reason_msg = "MENABRAK DINDING ARENA! [WALL]"
		"SELF":
			reason_msg = "MENGGIGIT EKOR SENDIRI! [SELF]"
		"OBSTACLE":
			reason_msg = "MENABRAK RINTANGAN LEVEL! [OBSTACLE]"

	_gameover_reason_label.text = reason_msg
	_gameover_score_label.text = "SCORE : %04d" % final_score
	_gameover_high_label.text = "HIGH  : %04d" % high_score
	_gameover_new_badge.visible = is_new_high and final_score > 0
	_gameover_overlay.visible = true


func hide_game_over() -> void:
	if _gameover_overlay != null:
		_gameover_overlay.visible = false


func _connect_global_signals() -> void:
	GameManager.score_changed.connect(_on_score_changed)
	GameManager.camera_mode_changed.connect(_on_camera_mode_changed)
	GameManager.fullscreen_toggled.connect(_on_fullscreen_toggled)
	GameManager.mute_toggled.connect(_on_mute_toggled)


func _refresh_top_bar() -> void:
	_on_score_changed(GameManager.current_score, SaveManager.get_high_score())
	_on_fullscreen_toggled(GameManager.is_fullscreen())
	_on_mute_toggled(GameManager.is_muted())


func _on_score_changed(new_score: int, high_score: int) -> void:
	if _score_label != null:
		_score_label.text = "SCORE: %04d" % new_score
	if _high_score_label != null:
		_high_score_label.text = "HIGH: %04d" % high_score


func _on_camera_mode_changed(mode_name: String) -> void:
	if _cam_btn != null:
		_cam_btn.text = "[C] CAM: %s" % mode_name


func _on_fullscreen_toggled(is_fs: bool) -> void:
	if _fs_btn != null:
		_fs_btn.text = "[F] WIN" if is_fs else "[F] FULL"


func _on_mute_toggled(muted: bool) -> void:
	if _mute_btn != null:
		_mute_btn.text = "[M] SFX: OFF" if muted else "[M] SFX: ON"


func _build_hud_interface() -> void:
	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# ==========================================
	# 1. TOP BAR RETRO NOKIA 3D
	# ==========================================
	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 16.0
	top_panel.offset_top = 12.0
	top_panel.offset_right = -16.0
	top_panel.offset_bottom = 64.0
	top_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.13, 0.07, 0.88), Color("#9eb382"), 2))
	root.add_child(top_panel)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 18)
	top_panel.add_child(top_hbox)

	_score_label = _make_label("SCORE: 0000", 20, Color("#d4e6b5"))
	top_hbox.add_child(_score_label)

	var sep1 := _make_label("|", 18, Color("#566b44"))
	top_hbox.add_child(sep1)

	_high_score_label = _make_label("HIGH: 0000", 20, Color("#9eb382"))
	top_hbox.add_child(_high_score_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(spacer)

	_cam_btn = _make_top_button("[C] CAM: ANGLED 3D")
	_cam_btn.pressed.connect(func() -> void: camera_switch_requested.emit())
	top_hbox.add_child(_cam_btn)

	_pause_btn = _make_top_button("[P] PAUSE")
	_pause_btn.pressed.connect(func() -> void: pause_toggle_requested.emit())
	top_hbox.add_child(_pause_btn)

	_fs_btn = _make_top_button("[F] FULL")
	_fs_btn.pressed.connect(func() -> void: GameManager.toggle_fullscreen())
	top_hbox.add_child(_fs_btn)

	_mute_btn = _make_top_button("[M] SFX: ON")
	_mute_btn.pressed.connect(func() -> void: GameManager.toggle_mute())
	top_hbox.add_child(_mute_btn)

	# ==========================================
	# 2. PROMPT WAITING FOR INPUT
	# ==========================================
	_waiting_panel = PanelContainer.new()
	_waiting_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_waiting_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_waiting_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_waiting_panel.offset_left = -290.0
	_waiting_panel.offset_right = 290.0
	_waiting_panel.offset_top = -92.0
	_waiting_panel.offset_bottom = -34.0
	_waiting_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_waiting_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.12, 0.06, 0.86), Color("#879571"), 2))
	root.add_child(_waiting_panel)

	_waiting_label = _make_label("TEKAN [W / A / S / D] ATAU [TOMBOL PANAH] UNTUK MULAI", 17, Color("#d4e6b5"))
	_waiting_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_waiting_panel.add_child(_waiting_label)

	# ==========================================
	# 3. PAUSE OVERLAY
	# ==========================================
	_pause_overlay = _build_modal_backdrop(root)
	_pause_overlay.visible = false

	var pause_card := PanelContainer.new()
	pause_card.set_anchors_preset(Control.PRESET_CENTER)
	pause_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pause_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	pause_card.custom_minimum_size = Vector2(440.0, 210.0)
	pause_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.12, 0.06, 0.95), Color("#9eb382"), 3))
	_pause_overlay.add_child(pause_card)

	var pause_vbox := VBoxContainer.new()
	pause_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_vbox.add_theme_constant_override("separation", 16)
	pause_card.add_child(pause_vbox)

	var pause_title := _make_label("PERMAINAN DIJEDA", 28, Color("#d4e6b5"))
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_vbox.add_child(pause_title)

	var pause_sub := _make_label("Tekan [P] atau [SPASI] untuk melanjutkan", 15, Color("#9eb382"))
	pause_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_vbox.add_child(pause_sub)

	var resume_btn := _make_action_button("[ LANJUTKAN PERMAINAN ]")
	resume_btn.pressed.connect(func() -> void: pause_toggle_requested.emit())
	pause_vbox.add_child(resume_btn)

	# ==========================================
	# 4. GAME OVER OVERLAY
	# ==========================================
	_gameover_overlay = _build_modal_backdrop(root)
	_gameover_overlay.visible = false

	var go_card := PanelContainer.new()
	go_card.set_anchors_preset(Control.PRESET_CENTER)
	go_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	go_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	go_card.custom_minimum_size = Vector2(500.0, 310.0)
	go_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.11, 0.06, 0.96), Color("#d94c3d"), 3))
	_gameover_overlay.add_child(go_card)

	var go_vbox := VBoxContainer.new()
	go_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	go_vbox.add_theme_constant_override("separation", 12)
	go_card.add_child(go_vbox)

	var go_title := _make_label("GAME OVER", 34, Color("#f05a48"))
	go_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	go_vbox.add_child(go_title)

	_gameover_reason_label = _make_label("MENABRAK DINDING ARENA!", 16, Color("#e0b2a4"))
	_gameover_reason_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	go_vbox.add_child(_gameover_reason_label)

	var sep_bar := ColorRect.new()
	sep_bar.custom_minimum_size = Vector2(360.0, 2.0)
	sep_bar.color = Color("#3b4f2d")
	go_vbox.add_child(sep_bar)

	_gameover_score_label = _make_label("SCORE : 0000", 22, Color("#d4e6b5"))
	_gameover_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	go_vbox.add_child(_gameover_score_label)

	_gameover_high_label = _make_label("HIGH  : 0000", 19, Color("#9eb382"))
	_gameover_high_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	go_vbox.add_child(_gameover_high_label)

	_gameover_new_badge = _make_label("★ NEW HIGH SCORE! ★", 18, Color("#ffd15c"))
	_gameover_new_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gameover_new_badge.pivot_offset = Vector2(180.0, 12.0)
	_gameover_new_badge.visible = false
	go_vbox.add_child(_gameover_new_badge)

	var retry_btn := _make_action_button("[ MAIN LAGI (SPASI / ENTER) ]")
	retry_btn.pressed.connect(func() -> void: restart_requested.emit())
	go_vbox.add_child(retry_btn)


func _build_modal_backdrop(parent: Control) -> Control:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.06, 0.03, 0.62)
	parent.add_child(backdrop)
	return backdrop


func _make_panel_style(bg_col: Color, border_col: Color, border_w: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_col
	style.border_color = border_col
	style.set_border_width_all(border_w)
	style.set_corner_radius_all(6)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	return style


func _make_label(txt: String, font_sz: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", col)
	return lbl


func _make_top_button(txt: String) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", Color("#d4e6b5"))
	btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.16, 0.23, 0.13, 0.9), Color("#637850"), 1))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.24, 0.34, 0.19, 0.95), Color("#b7cc97"), 1))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.12, 0.17, 0.10, 1.0), Color("#d4e6b5"), 1))
	return btn


func _make_action_button(txt: String) -> Button:
	var btn := _make_top_button(txt)
	btn.custom_minimum_size = Vector2(300.0, 44.0)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 16)
	return btn
