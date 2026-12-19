class_name PlayHUD
extends CanvasLayer
## HUD.gd
## Overlay UI Gameplay Retro-Arcade Nokia 3D lengkap dengan:
## - Baris 1: Skor, High Score, Level, Saldo Snake Coins + Popup +Koin, Kamera 3D, Pause, Fullscreen, SFX
## - Baris 2: Target EXP Progress Bar dinamis + Indikator Hitung Mundur Tikus Langka
## - Baris 3 (Kondisional): Banner Kontrak Taruhan Pre-Run Wager Aktif
## - Virtual D-Pad opsional & deteksi Swipe layar sentuh
## - Modal Level Complete, Pause Menu, dan Game Over dengan Rincian Koin & Stempel Hasil Taruhan.

signal restart_requested
signal pause_toggle_requested
signal camera_switch_requested
signal main_menu_requested
signal next_level_requested
signal level_menu_requested
signal direction_injected(dir_vec: Vector2i)

var _score_label: Label
var _high_score_label: Label
var _level_badge_label: Label
var _coins_label: Label
var _coin_popup_label: Label
var _cam_btn: Button
var _pause_btn: Button
var _fs_btn: Button
var _mute_btn: Button

var _exp_progress_bar: ProgressBar
var _exp_fill_style: StyleBoxFlat
var _exp_text_label: Label
var _mouse_alert_panel: PanelContainer
var _mouse_alert_label: Label
var _is_endless_level: bool = false

var _wager_banner_panel: PanelContainer
var _wager_banner_label: Label

var _waiting_panel: PanelContainer
var _waiting_label: Label

var _dpad_toggle_btn: Button
var _dpad_container: Control

var _pause_overlay: Control
var _level_complete_overlay: Control
var _lc_title_label: Label
var _lc_unlock_label: Label
var _lc_score_label: Label
var _lc_coin_bonus_label: Label
var _lc_next_btn: Button

var _gameover_overlay: Control
var _gameover_reason_label: Label
var _gameover_level_label: Label
var _gameover_score_label: Label
var _gameover_high_label: Label
var _gameover_coins_label: Label
var _gameover_wager_panel: PanelContainer
var _gameover_wager_label: Label
var _gameover_new_badge: Label

var _pulse_clock: float = 0.0
var _exp_tween: Tween = null
var _coin_popup_tween: Tween = null
var _touch_active: bool = false
var _touch_start_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	_build_hud_interface()
	_connect_global_signals()
	_refresh_top_bar()
	update_wager_banner(EconomyManager.active_wager)


func _input(event: InputEvent) -> void:
	if _is_any_modal_open():
		return

	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touch_active = true
			_touch_start_pos = st.position
		else:
			_touch_active = false
	elif event is InputEventScreenDrag and _touch_active:
		var sd := event as InputEventScreenDrag
		var diff := sd.position - _touch_start_pos
		if diff.length() >= 38.0:
			_touch_active = false
			if absf(diff.x) > absf(diff.y):
				direction_injected.emit(GameManager.DIR_RIGHT if diff.x > 0.0 else GameManager.DIR_LEFT)
			else:
				direction_injected.emit(GameManager.DIR_DOWN if diff.y > 0.0 else GameManager.DIR_UP)


func _process(delta: float) -> void:
	_pulse_clock += delta

	if _waiting_panel != null and _waiting_panel.visible:
		_waiting_label.modulate.a = 0.45 + 0.55 * (0.5 + 0.5 * sin(_pulse_clock * 5.0))

	if _is_endless_level and _exp_fill_style != null:
		var glow := 0.82 + 0.18 * sin(_pulse_clock * 4.0)
		_exp_fill_style.bg_color = Color(1.0 * glow, 0.82 * glow, 0.30 * glow, 0.95)

	if _mouse_alert_panel != null and _mouse_alert_panel.visible:
		var pulse := 0.72 + 0.28 * absf(sin(_pulse_clock * 8.5))
		_mouse_alert_panel.modulate = Color(1.0, pulse, 0.75, 1.0)

	if _gameover_overlay != null and _gameover_overlay.visible and _gameover_new_badge.visible:
		var s := 1.0 + 0.06 * sin(_pulse_clock * 7.0)
		_gameover_new_badge.scale = Vector2(s, s)


func flash_coin_gain(gain: int) -> void:
	if _coin_popup_label == null or gain <= 0:
		return
	_coin_popup_label.text = "+%d 🪙" % gain
	_coin_popup_label.visible = true
	_coin_popup_label.modulate.a = 1.0

	if _coin_popup_tween != null and _coin_popup_tween.is_valid():
		_coin_popup_tween.kill()
	_coin_popup_tween = create_tween()
	_coin_popup_tween.tween_interval(0.65)
	_coin_popup_tween.tween_property(_coin_popup_label, "modulate:a", 0.0, 0.35)
	_coin_popup_tween.tween_callback(func() -> void: _coin_popup_label.visible = false)


func update_wager_banner(wager: Dictionary) -> void:
	if _wager_banner_panel == null:
		return
	var is_active := bool(wager.get("active", false))
	if not is_active:
		_wager_banner_panel.visible = false
		return

	_wager_banner_panel.visible = true
	var status := str(wager.get("status", "IN_PROGRESS"))
	var bet := int(wager.get("bet_amount", 0))
	var cur := int(wager.get("current_apples", 0))
	var tgt := int(wager.get("target_apples", 1))
	var payout := int(wager.get("payout", 0))

	if status == "WON":
		_wager_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.24, 0.11, 0.94), Color("#ffd54f"), 2))
		_wager_banner_label.text = "✅ TARUHAN MENANG & AMAN! +%d 🪙 TELAH MASUK KE DOMPET!" % payout
		_wager_banner_label.add_theme_color_override("font_color", Color("#ffe066"))
	else:
		_wager_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.24, 0.11, 0.06, 0.93), Color("#ff9f43"), 2))
		_wager_banner_label.text = "🔥 TARUHAN AKTIF: %d 🪙  |  TARGET APEL: %d / %d  ->  PAYOUT: %d 🪙" % [bet, cur, tgt, payout]
		_wager_banner_label.add_theme_color_override("font_color", Color("#ffd8a8"))


func configure_level_header(level_num: int, level_name: String, cur_exp: int, tgt_exp: int) -> void:
	if _level_badge_label != null:
		_level_badge_label.text = "LV%d [%s]" % [level_num, level_name]
	_is_endless_level = (tgt_exp <= 0)
	update_exp_progress(cur_exp, tgt_exp, true)


func update_exp_progress(cur_exp: int, tgt_exp: int, instant: bool = false) -> void:
	if _exp_progress_bar == null or _exp_text_label == null:
		return

	if tgt_exp <= 0:
		_is_endless_level = true
		_exp_progress_bar.max_value = 100.0
		_exp_progress_bar.value = 100.0
		_exp_text_label.text = "★ ENDLESS MASTER MODE (∞) ★"
		_exp_text_label.add_theme_color_override("font_color", Color("#ffe066"))
		return

	_is_endless_level = false
	_exp_fill_style.bg_color = Color("#9fd86b")
	_exp_progress_bar.max_value = float(tgt_exp)

	var clamped_exp := clampi(cur_exp, 0, tgt_exp)
	var pct := int(round((float(clamped_exp) / float(tgt_exp)) * 100.0))

	var blocks_total := mini(tgt_exp, 10)
	var blocks_filled := int(round((float(clamped_exp) / float(tgt_exp)) * float(blocks_total)))
	var bar_str := ""
	for i in range(blocks_total):
		bar_str += "■" if i < blocks_filled else "□"

	_exp_text_label.text = "[%s] %d/%d (%d%%)" % [bar_str, clamped_exp, tgt_exp, pct]
	_exp_text_label.add_theme_color_override("font_color", Color("#d4e6b5"))

	if _exp_tween != null and _exp_tween.is_valid():
		_exp_tween.kill()

	if instant:
		_exp_progress_bar.value = float(clamped_exp)
	else:
		_exp_tween = create_tween()
		_exp_tween.tween_property(_exp_progress_bar, "value", float(clamped_exp), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func set_mouse_timer_indicator(active: bool, time_left: float) -> void:
	if _mouse_alert_panel == null:
		return
	_mouse_alert_panel.visible = active
	if active and _mouse_alert_label != null:
		_mouse_alert_label.text = "🐭 TIKUS LANGKA: %.1fs!" % maxf(0.0, time_left)
		var urgent := time_left <= 3.0
		_mouse_alert_label.add_theme_color_override("font_color", Color("#ff7b72") if urgent else Color("#ffe066"))


func set_waiting_for_input(waiting: bool) -> void:
	if _waiting_panel != null:
		_waiting_panel.visible = waiting


func set_paused_overlay(is_paused: bool) -> void:
	if _pause_overlay != null:
		_pause_overlay.visible = is_paused
	if _pause_btn != null:
		_pause_btn.text = "[P] RESUME" if is_paused else "[P] PAUSE"


func show_level_complete(cleared_lv: int, cleared_name: String, next_lv: int, next_name: String, cumulative_score: int, clear_coin_bonus: int = 0) -> void:
	if _level_complete_overlay == null:
		return
	set_waiting_for_input(false)
	_lc_title_label.text = "★ LEVEL %d [%s] SELESAI! ★" % [cleared_lv, cleared_name]
	_lc_unlock_label.text = "🔓 LEVEL %d: %s TELAH TERBUKA!" % [next_lv, next_name]
	_lc_score_label.text = "SKOR KUMULATIF SAAT INI : %04d" % cumulative_score
	_lc_coin_bonus_label.visible = clear_coin_bonus > 0
	_lc_coin_bonus_label.text = "🪙 BONUS LULUS LEVEL : +%d SNAKE COINS! (SALDO: %d 🪙)" % [clear_coin_bonus, EconomyManager.get_coins()]
	_lc_next_btn.text = "[ ▶ LANJUT KE LEVEL %d: %s (SPASI) ]" % [next_lv, next_name]
	_level_complete_overlay.visible = true


func hide_level_complete() -> void:
	if _level_complete_overlay != null:
		_level_complete_overlay.visible = false


func show_game_over(
	reason: String,
	level_reached: int,
	level_name: String,
	final_score: int,
	high_score: int,
	is_new_high: bool,
	session_coins: int = 0,
	wager_report: Dictionary = {}
) -> void:
	if _gameover_overlay == null:
		return

	var reason_msg := "TABRAKAN TERJADI!"
	match reason:
		"WALL":
			reason_msg = "MENABRAK DINDING ARENA!"
		"SELF":
			reason_msg = "MENGGIGIT EKOR SENDIRI!"
		"OBSTACLE":
			reason_msg = "MENABRAK RINTANGAN LEVEL!"

	_gameover_reason_label.text = reason_msg
	_gameover_level_label.text = "LEVEL : %d (%s)" % [level_reached, level_name]
	_gameover_score_label.text = "SCORE : %04d   |   HIGH : %04d" % [final_score, high_score]

	var high_bonus_note := (" (Termasuk +%d 🪙 Rekor Baru!)" % EconomyManager.NEW_HIGH_SCORE_BONUS_COINS) if (is_new_high and final_score > 0) else ""
	_gameover_coins_label.text = "🪙 KOIN SESI INI : +%d 🪙%s   •   SALDO DOMPET : %d 🪙" % [session_coins, high_bonus_note, EconomyManager.get_coins()]

	if bool(wager_report.get("active", false)):
		_gameover_wager_panel.visible = true
		var st := str(wager_report.get("status", "LOST"))
		var bet := int(wager_report.get("bet_amount", 0))
		var cur := int(wager_report.get("current_apples", 0))
		var tgt := int(wager_report.get("target_apples", 0))
		var pay := int(wager_report.get("payout", 0))
		if st == "WON":
			_gameover_wager_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.23, 0.11, 0.95), Color("#ffd54f"), 2))
			_gameover_wager_label.text = "✅ KONTRAK TARUHAN SUKSES! (+%d 🪙 TELAH DICAIRKAN)" % pay
			_gameover_wager_label.add_theme_color_override("font_color", Color("#ffe066"))
		else:
			var remain := maxi(1, tgt - cur)
			_gameover_wager_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.28, 0.08, 0.08, 0.95), Color("#ff6b6b"), 2))
			_gameover_wager_label.text = "❌ TARUHAN GAGAL (-%d 🪙 HANGUS!) — Kurang %d apel lagi!" % [bet, remain]
			_gameover_wager_label.add_theme_color_override("font_color", Color("#ffc9c9"))
	else:
		_gameover_wager_panel.visible = false

	_gameover_new_badge.visible = is_new_high and final_score > 0
	_gameover_overlay.visible = true


func hide_game_over() -> void:
	if _gameover_overlay != null:
		_gameover_overlay.visible = false


func _is_any_modal_open() -> bool:
	var p := _pause_overlay != null and _pause_overlay.visible
	var lc := _level_complete_overlay != null and _level_complete_overlay.visible
	var go := _gameover_overlay != null and _gameover_overlay.visible
	return p or lc or go


func _connect_global_signals() -> void:
	GameManager.score_changed.connect(_on_score_changed)
	GameManager.camera_mode_changed.connect(_on_camera_mode_changed)
	GameManager.fullscreen_toggled.connect(_on_fullscreen_toggled)
	GameManager.mute_toggled.connect(_on_mute_toggled)
	EconomyManager.coins_changed.connect(_on_coins_changed)
	EconomyManager.wager_updated.connect(update_wager_banner)


func _refresh_top_bar() -> void:
	_on_score_changed(GameManager.current_score, SaveManager.get_high_score())
	_on_coins_changed(EconomyManager.get_coins(), 0)
	_on_fullscreen_toggled(GameManager.is_fullscreen())
	_on_mute_toggled(GameManager.is_muted())


func _on_score_changed(new_score: int, high_score: int) -> void:
	if _score_label != null:
		_score_label.text = "SCORE: %04d" % new_score
	if _high_score_label != null:
		_high_score_label.text = "HIGH: %04d" % high_score


func _on_coins_changed(new_balance: int, _delta: int) -> void:
	if _coins_label != null:
		_coins_label.text = "🪙 %d" % new_balance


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
	# 1. TOP PANEL 2 BARIS + WAGER BANNER
	# ==========================================
	var top_stack := VBoxContainer.new()
	top_stack.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_stack.offset_left = 14.0
	top_stack.offset_top = 10.0
	top_stack.offset_right = -14.0
	top_stack.add_theme_constant_override("separation", 6)
	top_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_stack)

	var top_panel := PanelContainer.new()
	top_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.12, 0.06, 0.90), Color("#9eb382"), 2))
	top_stack.add_child(top_panel)

	var top_vbox := VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 6)
	top_panel.add_child(top_vbox)

	# --- BARIS 1 ---
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 12)
	top_vbox.add_child(row1)

	_score_label = _make_label("SCORE: 0000", 18, Color("#d4e6b5"))
	row1.add_child(_score_label)

	row1.add_child(_make_label("|", 16, Color("#4e633d")))

	_high_score_label = _make_label("HIGH: 0000", 18, Color("#9eb382"))
	row1.add_child(_high_score_label)

	row1.add_child(_make_label("|", 16, Color("#4e633d")))

	_level_badge_label = _make_label("LV1 [CLASSIC]", 17, Color("#a9e378"))
	row1.add_child(_level_badge_label)

	row1.add_child(_make_label("|", 16, Color("#4e633d")))

	_coins_label = _make_label("🪙 100", 18, Color("#ffd54f"))
	row1.add_child(_coins_label)

	_coin_popup_label = _make_label("+5 🪙", 15, Color("#ffe082"))
	_coin_popup_label.visible = false
	row1.add_child(_coin_popup_label)

	var spacer1 := Control.new()
	spacer1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row1.add_child(spacer1)

	_cam_btn = _make_top_button("[C] CAM: ANGLED 3D")
	_cam_btn.pressed.connect(func() -> void: camera_switch_requested.emit())
	row1.add_child(_cam_btn)

	_pause_btn = _make_top_button("[P] PAUSE")
	_pause_btn.pressed.connect(func() -> void: pause_toggle_requested.emit())
	row1.add_child(_pause_btn)

	_fs_btn = _make_top_button("[F] FULL")
	_fs_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		GameManager.toggle_fullscreen()
	)
	row1.add_child(_fs_btn)

	_mute_btn = _make_top_button("[M] SFX: ON")
	_mute_btn.pressed.connect(func() -> void: GameManager.toggle_mute())
	row1.add_child(_mute_btn)

	# --- BARIS 2: TARGET EXP PROGRESS BAR & ALERT TIKUS LANGKA ---
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 12)
	top_vbox.add_child(row2)

	var exp_title := _make_label("TARGET EXP:", 14, Color("#9eb382"))
	row2.add_child(exp_title)

	_exp_progress_bar = ProgressBar.new()
	_exp_progress_bar.show_percentage = false
	_exp_progress_bar.custom_minimum_size = Vector2(210.0, 18.0)
	_exp_progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("#182212")
	bar_bg.border_color = Color("#5b7048")
	bar_bg.set_border_width_all(1)
	bar_bg.set_corner_radius_all(3)
	_exp_fill_style = StyleBoxFlat.new()
	_exp_fill_style.bg_color = Color("#9fd86b")
	_exp_fill_style.set_corner_radius_all(3)
	_exp_progress_bar.add_theme_stylebox_override("background", bar_bg)
	_exp_progress_bar.add_theme_stylebox_override("fill", _exp_fill_style)
	row2.add_child(_exp_progress_bar)

	_exp_text_label = _make_label("[□□□□□□□□] 0/8 (0%)", 14, Color("#d4e6b5"))
	row2.add_child(_exp_text_label)

	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row2.add_child(spacer2)

	_mouse_alert_panel = PanelContainer.new()
	var alert_style := _make_panel_style(Color(0.24, 0.16, 0.04, 0.95), Color("#ffd54f"), 1)
	alert_style.content_margin_top = 2.0
	alert_style.content_margin_bottom = 2.0
	alert_style.content_margin_left = 10.0
	alert_style.content_margin_right = 10.0
	_mouse_alert_panel.add_theme_stylebox_override("panel", alert_style)
	_mouse_alert_panel.visible = false
	row2.add_child(_mouse_alert_panel)

	_mouse_alert_label = _make_label("🐭 TIKUS LANGKA: 8.0s!", 14, Color("#ffe066"))
	_mouse_alert_panel.add_child(_mouse_alert_label)

	# --- BARIS 3 (KONDISIONAL): BANNER KONTRAK TARUHAN PRE-RUN WAGER ---
	_wager_banner_panel = PanelContainer.new()
	_wager_banner_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_wager_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wb_style := _make_panel_style(Color(0.24, 0.11, 0.06, 0.93), Color("#ff9f43"), 2)
	wb_style.content_margin_top = 4.0
	wb_style.content_margin_bottom = 4.0
	wb_style.content_margin_left = 16.0
	wb_style.content_margin_right = 16.0
	_wager_banner_panel.add_theme_stylebox_override("panel", wb_style)
	_wager_banner_panel.visible = false
	top_stack.add_child(_wager_banner_panel)

	_wager_banner_label = _make_label("", 14, Color("#ffd8a8"))
	_wager_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wager_banner_panel.add_child(_wager_banner_label)

	# ==========================================
	# 2. PROMPT WAITING FOR INPUT
	# ==========================================
	_waiting_panel = PanelContainer.new()
	_waiting_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_waiting_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_waiting_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_waiting_panel.offset_left = -310.0
	_waiting_panel.offset_right = 310.0
	_waiting_panel.offset_top = -86.0
	_waiting_panel.offset_bottom = -30.0
	_waiting_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_waiting_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.12, 0.06, 0.88), Color("#879571"), 2))
	root.add_child(_waiting_panel)

	_waiting_label = _make_label("ULAR SIAP — TEKAN [W/A/S/D], [PANAH], ATAU [SWIPE] UNTUK MULAI", 15, Color("#d4e6b5"))
	_waiting_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_waiting_panel.add_child(_waiting_label)

	# ==========================================
	# 3. VIRTUAL D-PAD OPSIONAL (POJOK KANAN BAWAH)
	# ==========================================
	_build_virtual_dpad(root)

	# ==========================================
	# 4. PAUSE OVERLAY
	# ==========================================
	_pause_overlay = _build_modal_backdrop(root)
	_pause_overlay.visible = false

	var pause_card := PanelContainer.new()
	pause_card.set_anchors_preset(Control.PRESET_CENTER)
	pause_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pause_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	pause_card.custom_minimum_size = Vector2(460.0, 260.0)
	pause_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.12, 0.06, 0.96), Color("#9eb382"), 3))
	_pause_overlay.add_child(pause_card)

	var pause_vbox := VBoxContainer.new()
	pause_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_vbox.add_theme_constant_override("separation", 14)
	pause_card.add_child(pause_vbox)

	var pause_title := _make_label("PERMAINAN DIJEDA", 28, Color("#d4e6b5"))
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_vbox.add_child(pause_title)

	var pause_sub := _make_label("Tekan [P] atau [SPASI] untuk melanjutkan", 15, Color("#9eb382"))
	pause_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_vbox.add_child(pause_sub)

	var resume_btn := _make_action_button("[ ▶ LANJUTKAN PERMAINAN ]")
	resume_btn.pressed.connect(func() -> void: pause_toggle_requested.emit())
	pause_vbox.add_child(resume_btn)

	var pause_menu_btn := _make_action_button("[ 🏠 KEMBALI KE MENU UTAMA ]")
	pause_menu_btn.pressed.connect(func() -> void: main_menu_requested.emit())
	pause_vbox.add_child(pause_menu_btn)

	# ==========================================
	# 5. LEVEL COMPLETE SELEBRASI OVERLAY
	# ==========================================
	_level_complete_overlay = _build_modal_backdrop(root)
	_level_complete_overlay.visible = false

	var lc_card := PanelContainer.new()
	lc_card.set_anchors_preset(Control.PRESET_CENTER)
	lc_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lc_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	lc_card.custom_minimum_size = Vector2(560.0, 355.0)
	lc_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.13, 0.06, 0.97), Color("#ffd54f"), 3))
	_level_complete_overlay.add_child(lc_card)

	var lc_vbox := VBoxContainer.new()
	lc_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	lc_vbox.add_theme_constant_override("separation", 12)
	lc_card.add_child(lc_vbox)

	_lc_title_label = _make_label("★ LEVEL 1 [CLASSIC] SELESAI! ★", 26, Color("#ffe066"))
	_lc_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lc_vbox.add_child(_lc_title_label)

	_lc_unlock_label = _make_label("🔓 LEVEL 2: TUNNELS TELAH TERBUKA!", 18, Color("#a9e378"))
	_lc_unlock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lc_vbox.add_child(_lc_unlock_label)

	_lc_score_label = _make_label("SKOR KUMULATIF SAAT INI : 0080", 17, Color("#d4e6b5"))
	_lc_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lc_vbox.add_child(_lc_score_label)

	_lc_coin_bonus_label = _make_label("🪙 BONUS LULUS LEVEL : +50 SNAKE COINS!", 16, Color("#ffd54f"))
	_lc_coin_bonus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lc_vbox.add_child(_lc_coin_bonus_label)

	var lc_hint := _make_label("Ular akan di-reset ke ukuran awal (3 segmen) & diam menunggu input Anda.", 13, Color("#9eb382"))
	lc_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lc_vbox.add_child(lc_hint)

	_lc_next_btn = _make_action_button("[ ▶ LANJUT KE LEVEL BERIKUTNYA (SPASI) ]")
	_lc_next_btn.custom_minimum_size = Vector2(430.0, 44.0)
	_lc_next_btn.pressed.connect(func() -> void: next_level_requested.emit())
	lc_vbox.add_child(_lc_next_btn)

	var lc_menu_btn := _make_action_button("[ 📋 LIHAT MENU LEVEL (ESC) ]")
	lc_menu_btn.custom_minimum_size = Vector2(430.0, 40.0)
	lc_menu_btn.pressed.connect(func() -> void: level_menu_requested.emit())
	lc_vbox.add_child(lc_menu_btn)

	# ==========================================
	# 6. GAME OVER OVERLAY LENGKAP + LAPORAN KOIN & WAGER
	# ==========================================
	_gameover_overlay = _build_modal_backdrop(root)
	_gameover_overlay.visible = false

	var go_card := PanelContainer.new()
	go_card.set_anchors_preset(Control.PRESET_CENTER)
	go_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	go_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	go_card.custom_minimum_size = Vector2(560.0, 410.0)
	go_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.11, 0.06, 0.96), Color("#d94c3d"), 3))
	_gameover_overlay.add_child(go_card)

	var go_vbox := VBoxContainer.new()
	go_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	go_vbox.add_theme_constant_override("separation", 10)
	go_card.add_child(go_vbox)

	var go_title := _make_label("GAME OVER", 34, Color("#f05a48"))
	go_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	go_vbox.add_child(go_title)

	_gameover_reason_label = _make_label("MENABRAK DINDING ARENA!", 15, Color("#f2b8ad"))
	_gameover_reason_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	go_vbox.add_child(_gameover_reason_label)

	var sep_bar := ColorRect.new()
	sep_bar.custom_minimum_size = Vector2(420.0, 2.0)
	sep_bar.color = Color("#3b4f2d")
	go_vbox.add_child(sep_bar)

	_gameover_level_label = _make_label("LEVEL : 1 (CLASSIC)", 16, Color("#a9e378"))
	_gameover_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	go_vbox.add_child(_gameover_level_label)

	_gameover_score_label = _make_label("SCORE : 0000   |   HIGH : 0000", 20, Color("#d4e6b5"))
	_gameover_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	go_vbox.add_child(_gameover_score_label)

	_gameover_coins_label = _make_label("🪙 KOIN SESI INI : +0 🪙   •   SALDO DOMPET : 100 🪙", 15, Color("#ffd54f"))
	_gameover_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	go_vbox.add_child(_gameover_coins_label)

	_gameover_wager_panel = PanelContainer.new()
	_gameover_wager_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_gameover_wager_panel.visible = false
	go_vbox.add_child(_gameover_wager_panel)

	_gameover_wager_label = _make_label("", 14, Color("#ffc9c9"))
	_gameover_wager_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gameover_wager_panel.add_child(_gameover_wager_label)

	_gameover_new_badge = _make_label("★ REKOR SKOR TERTINGGI BARU! (+75 🪙) ★", 16, Color("#ffd15c"))
	_gameover_new_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gameover_new_badge.pivot_offset = Vector2(220.0, 12.0)
	_gameover_new_badge.visible = false
	go_vbox.add_child(_gameover_new_badge)

	var retry_btn := _make_action_button("[ ↻ MAIN LAGI — MODE REGULER (SPASI) ]")
	retry_btn.custom_minimum_size = Vector2(370.0, 42.0)
	retry_btn.pressed.connect(func() -> void: restart_requested.emit())
	go_vbox.add_child(retry_btn)

	var go_menu_btn := _make_action_button("[ 🏠 MENU UTAMA / PASANG TARUHAN BARU (ESC) ]")
	go_menu_btn.custom_minimum_size = Vector2(370.0, 40.0)
	go_menu_btn.pressed.connect(func() -> void: main_menu_requested.emit())
	go_vbox.add_child(go_menu_btn)


func _build_virtual_dpad(root: Control) -> void:
	_dpad_toggle_btn = _make_top_button("[DPAD]")
	_dpad_toggle_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_dpad_toggle_btn.offset_left = -96.0
	_dpad_toggle_btn.offset_top = -44.0
	_dpad_toggle_btn.offset_right = -16.0
	_dpad_toggle_btn.offset_bottom = -12.0
	root.add_child(_dpad_toggle_btn)

	_dpad_container = Control.new()
	_dpad_container.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_dpad_container.offset_left = -182.0
	_dpad_container.offset_top = -216.0
	_dpad_container.offset_right = -16.0
	_dpad_container.offset_bottom = -52.0
	_dpad_container.visible = DisplayServer.is_touchscreen_available()
	root.add_child(_dpad_container)

	_dpad_toggle_btn.pressed.connect(func() -> void:
		AudioManager.play_click()
		_dpad_container.visible = not _dpad_container.visible
	)

	var btn_sz := Vector2(52.0, 52.0)
	var up_btn := _make_dpad_button("▲", Vector2(56.0, 0.0), btn_sz)
	up_btn.pressed.connect(func() -> void: direction_injected.emit(GameManager.DIR_UP))
	_dpad_container.add_child(up_btn)

	var left_btn := _make_dpad_button("◀", Vector2(0.0, 56.0), btn_sz)
	left_btn.pressed.connect(func() -> void: direction_injected.emit(GameManager.DIR_LEFT))
	_dpad_container.add_child(left_btn)

	var right_btn := _make_dpad_button("▶", Vector2(112.0, 56.0), btn_sz)
	right_btn.pressed.connect(func() -> void: direction_injected.emit(GameManager.DIR_RIGHT))
	_dpad_container.add_child(right_btn)

	var down_btn := _make_dpad_button("▼", Vector2(56.0, 112.0), btn_sz)
	down_btn.pressed.connect(func() -> void: direction_injected.emit(GameManager.DIR_DOWN))
	_dpad_container.add_child(down_btn)


func _make_dpad_button(symbol: String, pos: Vector2, sz: Vector2) -> Button:
	var btn := _make_top_button(symbol)
	btn.position = pos
	btn.size = sz
	btn.add_theme_font_size_override("font_size", 20)
	btn.modulate = Color(1.0, 1.0, 1.0, 0.80)
	return btn


func _build_modal_backdrop(parent: Control) -> Control:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.04, 0.06, 0.03, 0.66)
	parent.add_child(backdrop)
	return backdrop


func _make_panel_style(bg_col: Color, border_col: Color, border_w: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_col
	style.border_color = border_col
	style.set_border_width_all(border_w)
	style.set_corner_radius_all(6)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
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
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color("#d4e6b5"))
	btn.add_theme_color_override("font_hover_color", Color("#ffffff"))
	var normal_st := _make_panel_style(Color(0.16, 0.23, 0.13, 0.92), Color("#637850"), 1)
	normal_st.content_margin_top = 4.0
	normal_st.content_margin_bottom = 4.0
	normal_st.content_margin_left = 10.0
	normal_st.content_margin_right = 10.0
	var hover_st := _make_panel_style(Color(0.25, 0.35, 0.20, 0.96), Color("#b7cc97"), 1)
	hover_st.content_margin_top = 4.0
	hover_st.content_margin_bottom = 4.0
	hover_st.content_margin_left = 10.0
	hover_st.content_margin_right = 10.0
	btn.add_theme_stylebox_override("normal", normal_st)
	btn.add_theme_stylebox_override("hover", hover_st)
	btn.add_theme_stylebox_override("pressed", normal_st)
	return btn


func _make_action_button(txt: String) -> Button:
	var btn := _make_top_button(txt)
	btn.custom_minimum_size = Vector2(320.0, 42.0)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 15)
	return btn
