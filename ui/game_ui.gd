extends CanvasLayer

signal start_requested
signal quit_requested
signal profile_requested
signal settings_requested
signal settings_closed
signal resume_requested
signal restart_requested
signal menu_requested
signal card_selected(index: int)
signal reroll_requested
signal tutorial_finished

const PIXEL_FONT: Font = preload("res://AssetBundle/Uranus_Pixel_11Px.ttf")
const RETICLE_SCRIPT: Script = preload("res://ui/aim_reticle.gd")
const COLOR_TEXT := Color("f2ead7")
const COLOR_MUTED := Color("9cafaa")
const COLOR_GOLD := Color("f5c96a")
const COLOR_PANEL := Color(0.035, 0.073, 0.076, 0.96)
const COLOR_PANEL_2 := Color(0.063, 0.115, 0.116, 0.98)
const COLOR_BORDER := Color("526c65")
const COLOR_TEAL := Color("70d7c4")
const COLOR_RED := Color("e86572")
const COLOR_CYAN := Color("87dce9")
const BOSS_BAR_WIDTH: float = 572.0
const TRACKED_ENEMY_COUNT: int = 12

var _root: Control
var _hud: Control
var _menu_panel: Control
var _profile_panel: Control
var _settings_panel: Control
var _draft_panel: Control
var _pause_panel: Control
var _game_over_panel: Control
var _tutorial_panel: Control
var _boss_bar: Control
var _boss_fill: ColorRect
var _boss_label: Label
var _warning_label: Label
var _toast_label: Label
var _reticle: Control
var _warning_tween: Tween
var _toast_tween: Tween

var _score_label: Label
var _time_label: Label
var _cycle_label: Label
var _hp_label: Label
var _hp_bar: ProgressBar
var _hp_fill: ColorRect
var _exp_label: Label
var _exp_bar: ProgressBar
var _exp_fill: ColorRect
var _dash_label: Label
var _dash_bar: ProgressBar
var _dash_fill: ColorRect
var _item_icon: TextureRect
var _item_label: Label
var _item_bar: ProgressBar
var _item_fill: ColorRect
var _build_label: Label
var _pause_build_label: Label
var _menu_score_label: Label
var _profile_text: Label
var _draft_title: Label
var _draft_buttons: Array[Button] = []
var _card_icons: Array[TextureRect] = []
var _card_titles: Array[Label] = []
var _card_descriptions: Array[Label] = []
var _card_rarities: Array[Label] = []
var _card_levels: Array[Label] = []
var _card_numbers: Array[Label] = []
var _reroll_button: Button
var _game_over_title: Label
var _game_over_stats: Label
var _settings_parent: StringName = &"menu"
var _item_icon_cache: Dictionary = {}
var _card_icon_cache: Dictionary = {}
var _restore_boss_bar_after_modal: bool = false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_interface()
	_show_only(_menu_panel, false)


func _process(_delta: float) -> void:
	if not is_instance_valid(_reticle):
		return
	var gameplay_visible: bool = (
		_hud.visible
		and not _draft_panel.visible
		and not _pause_panel.visible
		and not _game_over_panel.visible
		and not _tutorial_panel.visible
	)
	_reticle.visible = gameplay_visible
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN if gameplay_visible else Input.MOUSE_MODE_VISIBLE)


func _build_interface() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_hud()
	_build_menu()
	_build_profile()
	_build_settings()
	_build_draft()
	_build_pause()
	_build_game_over()
	_build_tutorial()
	_build_warning_and_toast()


func _panel() -> Panel:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _style(COLOR_PANEL, COLOR_BORDER, 1, 9))
	return panel


func _style(color: Color, border: Color, border_width: int = 1, radius: int = 5) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 4)
	return style


func _bar_style(color: Color, border: Color, radius: int = 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style


func _configure_progress_bar(bar: ProgressBar, height: float) -> void:
	bar.custom_minimum_size = Vector2(0, height)
	bar.size.y = height
	bar.show_percentage = false
	bar.add_theme_font_size_override("font_size", 1)
	bar.add_theme_constant_override("outline_size", 0)
	bar.clip_contents = true


func _make_meter(
	parent: Control,
	position_value: Vector2,
	width: float,
	height: float,
	fill_color: Color,
	background_color: Color = Color("162225"),
	border_color: Color = Color("35494b")
) -> ColorRect:
	var background := Panel.new()
	background.position = position_value
	background.size = Vector2(width, height)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_theme_stylebox_override("panel", _bar_style(background_color, border_color, maxi(2, int(height / 2.0))))
	parent.add_child(background)
	var fill := ColorRect.new()
	fill.position = Vector2(1, 1)
	fill.size = Vector2(maxf(0, width - 2), maxf(1, height - 2))
	fill.color = fill_color
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_child(fill)
	return fill


func _rule(parent: Control, x: float, y: float, width: float, color: Color = COLOR_BORDER, height: float = 1.0) -> ColorRect:
	var line := ColorRect.new()
	line.color = color
	line.position = Vector2(x, y)
	line.size = Vector2(width, height)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
	return line


func _label(text: String, size: int = 22, color: Color = COLOR_TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", PIXEL_FONT)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String, min_size: Vector2 = Vector2(190, 48)) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.add_theme_font_override("font", PIXEL_FONT)
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", COLOR_GOLD)
	button.add_theme_color_override("font_disabled_color", Color(0.42, 0.42, 0.46, 1.0))
	button.add_theme_stylebox_override("normal", _style(COLOR_PANEL_2, Color("586176"), 1, 5))
	button.add_theme_stylebox_override("hover", _style(Color("1b3031"), COLOR_GOLD, 1, 5))
	button.add_theme_stylebox_override("pressed", _style(Color("102021"), Color("fff0a8"), 2, 5))
	button.add_theme_stylebox_override("focus", _style(Color(0.07, 0.12, 0.12, 0.96), COLOR_GOLD, 1, 5))
	button.add_theme_stylebox_override("disabled", _style(Color(0.035, 0.037, 0.045, 0.9), Color(0.22, 0.22, 0.25, 1.0), 1, 5))
	return button


func _primary_button(text: String, min_size: Vector2 = Vector2(300, 50)) -> Button:
	var button := _button(text, min_size)
	button.add_theme_color_override("font_color", Color("17201d"))
	button.add_theme_color_override("font_hover_color", Color("0b1514"))
	button.add_theme_stylebox_override("normal", _style(COLOR_GOLD, Color("ffe6a1"), 1, 5))
	button.add_theme_stylebox_override("hover", _style(Color("ffe09a"), Color("fff3cb"), 1, 5))
	button.add_theme_stylebox_override("pressed", _style(Color("dfad4f"), Color("fff3cb"), 2, 5))
	button.add_theme_stylebox_override("focus", _style(COLOR_GOLD, Color("fff3cb"), 2, 5))
	return button


func _style_slider(slider: HSlider) -> void:
	slider.add_theme_stylebox_override("slider", _bar_style(Color("172426"), Color("385256"), 4))
	slider.add_theme_stylebox_override("grabber_area", _bar_style(COLOR_TEAL, Color("b7fff2"), 4))
	slider.add_theme_stylebox_override("grabber_area_highlight", _bar_style(COLOR_GOLD, Color("fff1bd"), 4))


func _style_check(button: CheckButton) -> void:
	button.add_theme_font_override("font", PIXEL_FONT)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", COLOR_GOLD)


func _full_overlay(color: Color = Color(0.01, 0.012, 0.018, 0.78)) -> ColorRect:
	var overlay := ColorRect.new()
	overlay.color = color
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	return overlay


func _build_hud() -> void:
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud)

	# Survival status stays compact at the upper-left.
	var status := _panel()
	status.position = Vector2(20, 18)
	status.size = Vector2(370, 86)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(status)
	_rule(status, 0, 0, 4, COLOR_GOLD, 86)
	_score_label = _label("SCORE  000000", 14, COLOR_GOLD)
	_score_label.position = Vector2(16, 8)
	_score_label.size = Vector2(336, 22)
	status.add_child(_score_label)
	_hp_label = _label("生命 100/100", 18)
	_hp_label.position = Vector2(16, 31)
	_hp_label.size = Vector2(112, 24)
	status.add_child(_hp_label)
	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(126, 35)
	_hp_bar.size = Vector2(226, 11)
	_hp_bar.show_percentage = false
	_hp_bar.max_value = 100
	_hp_bar.value = 100
	_hp_bar.add_theme_stylebox_override("background", _bar_style(Color("1a2527"), Color("405256"), 3))
	_hp_bar.add_theme_stylebox_override("fill", _bar_style(COLOR_RED, Color("ff9aa4"), 3))
	_configure_progress_bar(_hp_bar, 11.0)
	_hp_bar.hide()
	status.add_child(_hp_bar)
	_hp_fill = _make_meter(status, Vector2(126, 34), 226, 10, COLOR_RED, Color("1a2527"), Color("405256"))
	_exp_label = _label("等级 1 · 0/5", 13, COLOR_CYAN)
	_exp_label.position = Vector2(16, 58)
	_exp_label.size = Vector2(104, 20)
	status.add_child(_exp_label)
	_exp_bar = ProgressBar.new()
	_exp_bar.position = Vector2(126, 62)
	_exp_bar.size = Vector2(226, 7)
	_exp_bar.show_percentage = false
	_exp_bar.max_value = 5
	_exp_bar.add_theme_stylebox_override("background", _bar_style(Color("172426"), Color("385256"), 3))
	_exp_bar.add_theme_stylebox_override("fill", _bar_style(COLOR_TEAL, Color("b7fff2"), 3))
	_configure_progress_bar(_exp_bar, 7.0)
	_exp_bar.hide()
	status.add_child(_exp_bar)
	_exp_fill = _make_meter(status, Vector2(126, 61), 226, 7, COLOR_TEAL, Color("172426"), Color("385256"))

	# A small centered timer keeps time visible without stretching a bar across the scene.
	var clock := _panel()
	clock.position = Vector2(470, 18)
	clock.size = Vector2(212, 56)
	clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(clock)
	_time_label = _label("00:00", 22, COLOR_TEXT)
	_time_label.position = Vector2(16, 7)
	_time_label.size = Vector2(180, 28)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.add_child(_time_label)
	_cycle_label = _label("第 1 轮", 12, COLOR_MUTED)
	_cycle_label.position = Vector2(16, 34)
	_cycle_label.size = Vector2(180, 16)
	_cycle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.add_child(_cycle_label)

	# Utility inputs are grouped at the upper-right with visible cooldown feedback.
	var utility := _panel()
	utility.position = Vector2(872, 18)
	utility.size = Vector2(260, 86)
	utility.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(utility)
	_dash_label = _label("冲刺 · 就绪", 13, COLOR_CYAN)
	_dash_label.position = Vector2(14, 7)
	_dash_label.size = Vector2(230, 18)
	utility.add_child(_dash_label)
	_dash_bar = ProgressBar.new()
	_dash_bar.position = Vector2(14, 29)
	_dash_bar.size = Vector2(232, 5)
	_dash_bar.show_percentage = false
	_dash_bar.max_value = 1.0
	_dash_bar.value = 1.0
	_dash_bar.add_theme_stylebox_override("background", _bar_style(Color("172426"), Color("344b4d"), 2))
	_dash_bar.add_theme_stylebox_override("fill", _bar_style(COLOR_CYAN, Color("d5fbff"), 2))
	_configure_progress_bar(_dash_bar, 5.0)
	_dash_bar.hide()
	utility.add_child(_dash_bar)
	_dash_fill = _make_meter(utility, Vector2(14, 29), 232, 6, COLOR_CYAN, Color("172426"), Color("344b4d"))
	_item_icon = TextureRect.new()
	_item_icon.position = Vector2(14, 43)
	_item_icon.size = Vector2(24, 24)
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_item_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	utility.add_child(_item_icon)
	_item_label = _label("E · 冰冻炸弹", 13, COLOR_GOLD)
	_item_label.position = Vector2(46, 45)
	_item_label.size = Vector2(198, 20)
	utility.add_child(_item_label)
	_item_bar = ProgressBar.new()
	_item_bar.position = Vector2(14, 73)
	_item_bar.size = Vector2(232, 4)
	_item_bar.show_percentage = false
	_item_bar.max_value = 1.0
	_item_bar.value = 1.0
	_item_bar.add_theme_stylebox_override("background", _bar_style(Color("211f1a"), Color("4e4633"), 2))
	_item_bar.add_theme_stylebox_override("fill", _bar_style(COLOR_GOLD, Color("fff0af"), 2))
	_configure_progress_bar(_item_bar, 4.0)
	_item_bar.hide()
	utility.add_child(_item_bar)
	_item_fill = _make_meter(utility, Vector2(14, 73), 232, 5, COLOR_GOLD, Color("211f1a"), Color("4e4633"))
	_build_label = _label("", 1, COLOR_MUTED)
	_build_label.hide()

	_boss_bar = Control.new()
	_boss_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_boss_bar.offset_top = -88.0
	_boss_bar.visible = false
	_hud.add_child(_boss_bar)
	var boss_panel := _panel()
	boss_panel.position = Vector2(266, 8)
	boss_panel.size = Vector2(620, 66)
	boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.add_child(boss_panel)
	_rule(boss_panel, 0, 0, 4, COLOR_RED, 66)
	_boss_label = _label("BOSS", 16, Color("ffcbd0"))
	_boss_label.position = Vector2(24, 7)
	_boss_label.size = Vector2(BOSS_BAR_WIDTH, 22)
	_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_panel.add_child(_boss_label)
	var bg := ColorRect.new()
	bg.color = Color(0.018, 0.026, 0.028, 0.96)
	bg.position = Vector2(24, 38)
	bg.size = Vector2(BOSS_BAR_WIDTH, 12)
	boss_panel.add_child(bg)
	_boss_fill = ColorRect.new()
	_boss_fill.color = COLOR_RED
	_boss_fill.position = Vector2(26, 40)
	_boss_fill.size = Vector2(BOSS_BAR_WIDTH - 4.0, 8)
	boss_panel.add_child(_boss_fill)


func _build_menu() -> void:
	var overlay := _full_overlay()
	overlay.name = "MenuOverlay"
	_menu_panel = overlay
	_root.add_child(_menu_panel)
	var panel := _panel()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-300, -270)
	panel.size = Vector2(600, 540)
	overlay.add_child(panel)
	_rule(panel, 0, 0, 4, COLOR_GOLD, 132)
	var eyebrow := _label("FOX HUNTER  /  TWILIGHT WOODS", 11, COLOR_TEAL)
	eyebrow.position = Vector2(44, 26)
	eyebrow.size = Vector2(512, 18)
	panel.add_child(eyebrow)
	var title := _label("史莱姆猎人", 50, COLOR_GOLD)
	title.position = Vector2(44, 51)
	title.size = Vector2(512, 66)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	panel.add_child(title)
	var subtitle := _label("暮林无尽  ·  站定射击  ·  冲刺求生", 18, COLOR_MUTED)
	subtitle.position = Vector2(44, 118)
	subtitle.size = Vector2(512, 26)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	panel.add_child(subtitle)
	_rule(panel, 44, 158, 512, Color(0.32, 0.43, 0.40, 0.8), 1)
	var vertical := VBoxContainer.new()
	vertical.position = Vector2(44, 184)
	vertical.size = Vector2(300, 244)
	vertical.add_theme_constant_override("separation", 8)
	panel.add_child(vertical)
	var start := _primary_button("开始狩猎", Vector2(300, 52))
	start.pressed.connect(func(): start_requested.emit())
	vertical.add_child(start)
	var profile := _button("猎人档案", Vector2(300, 48))
	profile.pressed.connect(func(): profile_requested.emit())
	vertical.add_child(profile)
	var settings := _button("设置", Vector2(300, 48))
	settings.pressed.connect(func():
		_settings_parent = &"menu"
		show_settings(&"menu")
	)
	vertical.add_child(settings)
	var quit := _button("退出", Vector2(300, 48))
	quit.pressed.connect(func(): quit_requested.emit())
	vertical.add_child(quit)
	var field_note := _label("固定暮林猎场\n无尽轮次与 Boss 挑战\n\n每局构筑都会留下不同答案", 14, COLOR_MUTED)
	field_note.position = Vector2(382, 192)
	field_note.size = Vector2(174, 128)
	field_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	field_note.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	panel.add_child(field_note)
	_rule(panel, 44, 448, 512, Color(0.24, 0.34, 0.32, 0.7), 1)
	_menu_score_label = _label("最高分  0", 18, COLOR_MUTED)
	_menu_score_label.position = Vector2(44, 466)
	_menu_score_label.size = Vector2(512, 24)
	_menu_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	panel.add_child(_menu_score_label)
	var hint := _label("WASD 移动  ·  鼠标瞄准  ·  空格冲刺  ·  Esc 暂停", 14, Color("858b98"))
	hint.position = Vector2(44, 498)
	hint.size = Vector2(512, 20)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	panel.add_child(hint)


func _build_profile() -> void:
	var overlay := _full_overlay()
	_profile_panel = overlay
	_root.add_child(_profile_panel)
	var panel := _panel()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-390, -250)
	panel.size = Vector2(780, 500)
	overlay.add_child(panel)
	_rule(panel, 0, 0, 4, COLOR_TEAL, 104)
	var eyebrow := _label("HUNTER RECORD  /  暮林记录", 11, COLOR_TEAL)
	eyebrow.position = Vector2(42, 24)
	eyebrow.size = Vector2(696, 18)
	panel.add_child(eyebrow)
	var title := _label("猎人档案", 34, COLOR_GOLD)
	title.position = Vector2(42, 47)
	title.size = Vector2(696, 46)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	panel.add_child(title)
	_rule(panel, 42, 104, 696, Color(0.29, 0.42, 0.38, 0.75), 1)
	_profile_text = _label("", 19)
	_profile_text.position = Vector2(42, 132)
	_profile_text.size = Vector2(696, 278)
	_profile_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_profile_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_profile_text.add_theme_constant_override("line_spacing", 8)
	panel.add_child(_profile_text)
	var back := _button("返回主菜单", Vector2(190, 46))
	back.position = Vector2(548, 430)
	back.pressed.connect(func():
		_profile_panel.hide()
		_menu_panel.show()
	)
	panel.add_child(back)
	_profile_panel.hide()


func _build_settings() -> void:
	var overlay := _full_overlay()
	_settings_panel = overlay
	_root.add_child(_settings_panel)
	var panel := _panel()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-340, -240)
	panel.size = Vector2(680, 480)
	overlay.add_child(panel)
	_rule(panel, 0, 0, 4, COLOR_GOLD, 94)
	var eyebrow := _label("SYSTEM  /  声音与显示", 11, COLOR_TEAL)
	eyebrow.position = Vector2(42, 20)
	eyebrow.size = Vector2(596, 18)
	panel.add_child(eyebrow)
	var title := _label("设置", 32, COLOR_GOLD)
	title.position = Vector2(42, 42)
	title.size = Vector2(596, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	panel.add_child(title)
	_rule(panel, 42, 98, 596, Color(0.29, 0.42, 0.38, 0.75), 1)
	var music_label := _label("音乐音量", 16)
	music_label.position = Vector2(42, 120)
	panel.add_child(music_label)
	var music := HSlider.new()
	music.position = Vector2(184, 116)
	music.size = Vector2(420, 28)
	music.min_value = 0.0
	music.max_value = 1.0
	music.step = 0.05
	music.value = SettingsStore.music_volume
	_style_slider(music)
	music.value_changed.connect(func(value: float): SettingsStore.set_music_volume(value))
	panel.add_child(music)
	var sfx_label := _label("音效音量", 16)
	sfx_label.position = Vector2(42, 166)
	panel.add_child(sfx_label)
	var sfx := HSlider.new()
	sfx.position = Vector2(184, 162)
	sfx.size = Vector2(420, 28)
	sfx.min_value = 0.0
	sfx.max_value = 1.0
	sfx.step = 0.05
	sfx.value = SettingsStore.sfx_volume
	_style_slider(sfx)
	sfx.value_changed.connect(func(value: float): SettingsStore.set_sfx_volume(value))
	panel.add_child(sfx)
	_rule(panel, 42, 212, 596, Color(0.20, 0.30, 0.29, 0.7), 1)
	var shake := CheckButton.new()
	shake.text = "屏幕震动"
	shake.position = Vector2(42, 230)
	shake.button_pressed = SettingsStore.screen_shake
	_style_check(shake)
	shake.toggled.connect(func(value: bool): SettingsStore.set_screen_shake(value))
	panel.add_child(shake)
	var fullscreen := CheckButton.new()
	fullscreen.text = "全屏显示"
	fullscreen.position = Vector2(338, 230)
	fullscreen.button_pressed = SettingsStore.fullscreen
	_style_check(fullscreen)
	fullscreen.toggled.connect(func(value: bool): SettingsStore.set_fullscreen(value))
	panel.add_child(fullscreen)
	var reduced_motion := CheckButton.new()
	reduced_motion.text = "减少界面动画"
	reduced_motion.position = Vector2(42, 276)
	reduced_motion.button_pressed = SettingsStore.reduced_motion
	_style_check(reduced_motion)
	reduced_motion.toggled.connect(func(value: bool): SettingsStore.set_reduced_motion(value))
	panel.add_child(reduced_motion)
	var close := _primary_button("完成", Vector2(190, 46))
	close.position = Vector2(448, 394)
	close.pressed.connect(_close_settings)
	panel.add_child(close)
	_settings_panel.hide()


func _build_draft() -> void:
	var overlay := _full_overlay(Color(0.008, 0.016, 0.018, 0.88))
	_draft_panel = overlay
	_root.add_child(_draft_panel)
	var panel := _panel()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-500, -250)
	panel.size = Vector2(1000, 500)
	overlay.add_child(panel)
	_rule(panel, 0, 0, 4, COLOR_GOLD, 94)
	var eyebrow := _label("LEVEL UP  /  BUILD YOUR HUNT", 11, COLOR_TEAL)
	eyebrow.position = Vector2(34, 18)
	eyebrow.size = Vector2(800, 18)
	panel.add_child(eyebrow)
	_draft_title = _label("升级 · 选择一项强化", 30, COLOR_GOLD)
	_draft_title.position = Vector2(34, 39)
	_draft_title.size = Vector2(900, 42)
	_draft_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	panel.add_child(_draft_title)
	_rule(panel, 34, 90, 932, Color(0.29, 0.42, 0.38, 0.75), 1)
	for i in range(3):
		var button := _button("", Vector2(292, 302))
		button.position = Vector2(34 + i * 318, 108)
		button.pressed.connect(func(): card_selected.emit(i))
		panel.add_child(button)
		_draft_buttons.append(button)
		var number_label := _label("0%d" % (i + 1), 11, Color(COLOR_MUTED, 0.7))
		number_label.position = Vector2(14, 10)
		number_label.size = Vector2(40, 18)
		number_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(number_label)
		_card_numbers.append(number_label)
		var icon := TextureRect.new()
		icon.position = Vector2(126, 24)
		icon.size = Vector2(40, 40)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(icon)
		_card_icons.append(icon)
		var card_title := _label("", 22, COLOR_TEXT)
		card_title.position = Vector2(18, 82)
		card_title.size = Vector2(256, 32)
		card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(card_title)
		_card_titles.append(card_title)
		var card_description := _label("", 15, COLOR_MUTED)
		card_description.position = Vector2(24, 128)
		card_description.size = Vector2(244, 78)
		card_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card_description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		card_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card_description.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(card_description)
		_card_descriptions.append(card_description)
		var rarity_label := _label("", 12, COLOR_GOLD)
		rarity_label.position = Vector2(24, 222)
		rarity_label.size = Vector2(244, 20)
		rarity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rarity_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(rarity_label)
		_card_rarities.append(rarity_label)
		var level_label := _label("", 12, COLOR_MUTED)
		level_label.position = Vector2(24, 250)
		level_label.size = Vector2(244, 18)
		level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(level_label)
		_card_levels.append(level_label)
	_rule(panel, 34, 426, 932, Color(0.20, 0.30, 0.29, 0.65), 1)
	_reroll_button = _button("刷新选项", Vector2(230, 44))
	_reroll_button.position = Vector2(736, 438)
	_reroll_button.pressed.connect(func(): reroll_requested.emit())
	panel.add_child(_reroll_button)
	var hint := _label("方向键选择 · Enter 确认", 14, COLOR_MUTED)
	hint.position = Vector2(34, 444)
	hint.size = Vector2(440, 24)
	panel.add_child(hint)
	_draft_panel.hide()


func _build_pause() -> void:
	var overlay := _full_overlay()
	_pause_panel = overlay
	_root.add_child(_pause_panel)
	var panel := _panel()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-190, -230)
	panel.size = Vector2(380, 460)
	overlay.add_child(panel)
	_rule(panel, 0, 0, 4, COLOR_GOLD, 94)
	var eyebrow := _label("PAUSE  /  当前狩猎", 11, COLOR_TEAL)
	eyebrow.position = Vector2(42, 20)
	eyebrow.size = Vector2(296, 18)
	panel.add_child(eyebrow)
	var title := _label("已暂停", 32, COLOR_GOLD)
	title.position = Vector2(42, 42)
	title.size = Vector2(296, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	panel.add_child(title)
	_rule(panel, 42, 98, 296, Color(0.29, 0.42, 0.38, 0.75), 1)
	var vertical := VBoxContainer.new()
	vertical.position = Vector2(42, 116)
	vertical.size = Vector2(296, 216)
	vertical.add_theme_constant_override("separation", 8)
	panel.add_child(vertical)
	var resume := _primary_button("继续狩猎", Vector2(296, 48))
	resume.pressed.connect(func(): resume_requested.emit())
	vertical.add_child(resume)
	var settings := _button("设置", Vector2(296, 48))
	settings.pressed.connect(func():
		_settings_parent = &"pause"
		show_settings(&"pause")
	)
	vertical.add_child(settings)
	var restart := _button("重新开始", Vector2(296, 48))
	restart.pressed.connect(func(): restart_requested.emit())
	vertical.add_child(restart)
	var menu := _button("返回主菜单", Vector2(296, 48))
	menu.pressed.connect(func(): menu_requested.emit())
	vertical.add_child(menu)
	_pause_build_label = _label("本局构筑\n尚无强化", 13, COLOR_MUTED)
	_pause_build_label.position = Vector2(42, 356)
	_pause_build_label.size = Vector2(296, 70)
	_pause_build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_pause_build_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(_pause_build_label)
	_pause_panel.hide()


func _build_game_over() -> void:
	var overlay := _full_overlay(Color(0.01, 0.012, 0.018, 0.86))
	_game_over_panel = overlay
	_root.add_child(_game_over_panel)
	var panel := _panel()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-310, -250)
	panel.size = Vector2(620, 500)
	overlay.add_child(panel)
	_rule(panel, 0, 0, 4, COLOR_RED, 100)
	var eyebrow := _label("HUNT REPORT  /  本局结算", 11, Color("eaa2a8"))
	eyebrow.position = Vector2(42, 22)
	eyebrow.size = Vector2(536, 18)
	panel.add_child(eyebrow)
	_game_over_title = _label("狩猎结束", 38, Color("ff9aa3"))
	_game_over_title.position = Vector2(42, 46)
	_game_over_title.size = Vector2(536, 48)
	_game_over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	panel.add_child(_game_over_title)
	_rule(panel, 42, 104, 536, Color(0.42, 0.30, 0.31, 0.75), 1)
	_game_over_stats = _label("", 18)
	_game_over_stats.position = Vector2(42, 128)
	_game_over_stats.size = Vector2(536, 252)
	_game_over_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_game_over_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_game_over_stats.add_theme_constant_override("line_spacing", 7)
	panel.add_child(_game_over_stats)
	var retry := _primary_button("再次挑战", Vector2(250, 48))
	retry.position = Vector2(42, 414)
	retry.pressed.connect(func(): restart_requested.emit())
	panel.add_child(retry)
	var menu := _button("返回主菜单", Vector2(250, 48))
	menu.position = Vector2(328, 414)
	menu.pressed.connect(func(): menu_requested.emit())
	panel.add_child(menu)
	_game_over_panel.hide()


func _build_tutorial() -> void:
	var overlay := _full_overlay(Color(0.01, 0.016, 0.018, 0.42))
	_tutorial_panel = overlay
	_root.add_child(_tutorial_panel)
	var panel := _panel()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-400, 72)
	panel.size = Vector2(800, 238)
	overlay.add_child(panel)
	_rule(panel, 0, 0, 4, COLOR_GOLD, 238)
	var title := _label("狩猎守则", 28, COLOR_GOLD)
	title.position = Vector2(38, 22)
	title.size = Vector2(510, 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	panel.add_child(title)
	var body := _label("站定自动射击，移动立即停火。\nWASD 走位 · 鼠标瞄准 · SPACE 冲刺 · E 使用道具\n应对暮林事件，在月亮被污染前迎战 Boss。", 16)
	body.position = Vector2(38, 76)
	body.size = Vector2(510, 104)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_constant_override("line_spacing", 8)
	panel.add_child(body)
	var close := _primary_button("开始狩猎", Vector2(190, 46))
	close.position = Vector2(570, 164)
	close.pressed.connect(func():
		_tutorial_panel.hide()
		ProfileStore.mark_tutorial_seen()
		tutorial_finished.emit()
	)
	panel.add_child(close)
	_tutorial_panel.hide()


func _build_warning_and_toast() -> void:
	_warning_label = _label("", 30, Color("ff7e8b"))
	_warning_label.position = Vector2(276, 112)
	_warning_label.size = Vector2(600, 50)
	_warning_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning_label.add_theme_constant_override("outline_size", 7)
	_warning_label.add_theme_color_override("font_outline_color", Color(0.02, 0.035, 0.04, 0.95))
	_warning_label.modulate.a = 0.0
	_root.add_child(_warning_label)
	_toast_label = _label("", 18, COLOR_GOLD)
	_toast_label.position = Vector2(326, 162)
	_toast_label.size = Vector2(500, 32)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_constant_override("outline_size", 6)
	_toast_label.add_theme_color_override("font_outline_color", Color(0.02, 0.035, 0.04, 0.95))
	_toast_label.modulate.a = 0.0
	_root.add_child(_toast_label)
	_reticle = Control.new()
	_reticle.set_script(RETICLE_SCRIPT)
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle.z_index = 30
	_reticle.hide()
	_root.add_child(_reticle)


func _show_only(panel: Control, animate: bool = true) -> void:
	for child in [_hud, _menu_panel, _profile_panel, _settings_panel, _draft_panel, _pause_panel, _game_over_panel, _tutorial_panel]:
		if is_instance_valid(child):
			child.hide()
	panel.show()
	if animate:
		_reveal(panel)
	else:
		panel.modulate.a = 1.0
	_hide_transient()


func _reveal(panel: Control) -> void:
	panel.modulate.a = 1.0
	if SettingsStore.reduced_motion:
		return
	panel.modulate.a = 0.0
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "modulate:a", 1.0, 0.16)


func show_main_menu(profile: Dictionary) -> void:
	_show_only(_menu_panel)
	_menu_score_label.text = "最高分  %d  ·  最佳轮次  %d" % [int(profile["high_score"]), int(profile["best_cycle"])]


func show_game_hud() -> void:
	_menu_panel.hide()
	_profile_panel.hide()
	_settings_panel.hide()
	_draft_panel.hide()
	_pause_panel.hide()
	_game_over_panel.hide()
	_hud.show()
	_hide_transient()


func show_profile() -> void:
	_menu_panel.hide()
	var discovered: Array = ProfileStore.data["discovered_enemies"]
	_profile_text.text = (
		"最高分    %d\n最佳存活    %s\n最佳轮次    第 %d 轮\n累计击杀    %d\nBoss 击败    %d\n\n"
		+ "已发现敌人    %d / %d\n游玩场次    %d\n精英击杀    %d"
	) % [
		int(ProfileStore.data["high_score"]),
		format_time(float(ProfileStore.data["best_time_seconds"])),
		int(ProfileStore.data["best_cycle"]),
		int(ProfileStore.data["total_kills"]),
		int(ProfileStore.data["total_boss_kills"]),
		mini(TRACKED_ENEMY_COUNT, discovered.size()),
		TRACKED_ENEMY_COUNT,
		int(ProfileStore.data["runs_played"]),
		int(ProfileStore.data["total_elite_kills"]),
	]
	_profile_panel.show()
	_reveal(_profile_panel)


func show_settings(parent: StringName) -> void:
	_settings_parent = parent
	_menu_panel.hide()
	_pause_panel.hide()
	_settings_panel.show()
	_reveal(_settings_panel)


func _close_settings() -> void:
	_settings_panel.hide()
	if _settings_parent == &"pause":
		_pause_panel.show()
		_reveal(_pause_panel)
	else:
		_menu_panel.show()
		_reveal(_menu_panel)
	settings_closed.emit()


func show_draft(reason: StringName, cards: Array, descriptions: Array, can_reroll: bool) -> void:
	_hide_transient()
	_hide_boss_bar_for_modal()
	_hud.show()
	_draft_panel.show()
	_reveal(_draft_panel)
	_draft_title.text = "Boss 战利品 · 选择一项强化" if reason == &"boss" else "升级 · 选择一项强化"
	for i in range(_draft_buttons.size()):
		if i < cards.size():
			_draft_buttons[i].show()
			var card = cards[i]
			var parts: PackedStringArray = str(descriptions[i]).split("\n")
			var card_title: String = parts[0] if parts.size() > 0 else str(card.get("title"))
			var card_description: String = parts[1] if parts.size() > 1 else ""
			var card_progress: String = parts[2] if parts.size() > 2 else ""
			var card_rarity: String = parts[3] if parts.size() > 3 else card.rarity_name()
			_draft_buttons[i].text = ""
			_card_titles[i].text = card_title
			_card_descriptions[i].text = card_description
			_card_rarities[i].text = card_rarity
			_card_rarities[i].add_theme_color_override("font_color", card.rarity_color())
			_card_levels[i].text = card_progress.replace("当前 Lv.", "LV.")
			_card_icons[i].texture = _get_card_icon(card)
			var border: Color = card.rarity_color()
			_draft_buttons[i].add_theme_stylebox_override("normal", _style(Color(0.045, 0.085, 0.087, 0.96), border, 1, 7))
			_draft_buttons[i].add_theme_stylebox_override("hover", _style(Color(0.075, 0.135, 0.132, 0.98), COLOR_GOLD, 1, 7))
			_draft_buttons[i].add_theme_stylebox_override("focus", _style(Color(0.075, 0.135, 0.132, 0.98), COLOR_GOLD, 2, 7))
		else:
			_draft_buttons[i].hide()
			_card_icons[i].hide()
			_card_titles[i].hide()
			_card_descriptions[i].hide()
			_card_rarities[i].hide()
			_card_levels[i].hide()
			_card_numbers[i].hide()
		if i < cards.size():
			_card_icons[i].show()
			_card_titles[i].show()
			_card_descriptions[i].show()
			_card_rarities[i].show()
			_card_levels[i].show()
			_card_numbers[i].show()
	_reroll_button.disabled = not can_reroll
	_reroll_button.text = "刷新" if can_reroll else "刷新已使用"
	_draft_buttons[0].grab_focus()


func hide_draft() -> void:
	_draft_panel.hide()
	_restore_boss_bar_after_modal_if_ready()


func show_pause() -> void:
	_hide_transient()
	_hide_boss_bar_for_modal()
	_pause_panel.show()
	_reveal(_pause_panel)


func hide_pause() -> void:
	_pause_panel.hide()
	_restore_boss_bar_after_modal_if_ready()


func show_game_over(
	score: int,
	seconds: float,
	cycle: int,
	kills: int,
	bosses: int,
	build_summary: String,
	new_record: bool = false
) -> void:
	_hide_transient()
	_restore_boss_bar_after_modal = false
	hide_boss_bar()
	_game_over_title.text = "新纪录！" if new_record else "狩猎结束"
	_game_over_stats.text = (
		"得分        %06d\n存活        %s\n到达        第 %d 轮\n击杀        %d\nBoss        %d\n\n本局构筑\n%s"
	) % [score, format_time(seconds), cycle, kills, bosses, build_summary]
	_game_over_panel.show()
	_reveal(_game_over_panel)


func show_tutorial() -> void:
	_hide_transient()
	_tutorial_panel.show()
	_reveal(_tutorial_panel)


func update_hud(
	score: int,
	seconds: float,
	cycle: int,
	hp: int,
	max_hp: int,
	level: int,
	exp: int,
	needed: int,
	dash_ratio: float,
	item_cooldown_ratio: float,
	build_summary: String,
	active_item: StringName = &"freeze"
) -> void:
	_score_label.text = "SCORE  %06d" % score
	_time_label.text = format_time(seconds)
	_cycle_label.text = "第 %d 轮" % cycle
	_hp_label.text = "生命 %d/%d" % [hp, max_hp]
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	var hp_ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	_hp_fill.size.x = 224.0 * hp_ratio
	_hp_fill.color = COLOR_RED.lerp(Color("f1a45f"), clampf((1.0 - hp_ratio) * 1.4, 0.0, 1.0))
	_exp_label.text = "等级 %d · %d/%d" % [level, exp, needed]
	_exp_bar.max_value = maxi(1, needed)
	_exp_bar.value = exp
	_exp_fill.size.x = 224.0 * clampf(float(exp) / float(maxi(1, needed)), 0.0, 1.0)
	_dash_label.text = "冲刺 · 就绪" if dash_ratio >= 1.0 else "冲刺 · %.1fs" % (1.0 - dash_ratio)
	_dash_bar.value = dash_ratio
	_dash_fill.size.x = 230.0 * clampf(dash_ratio, 0.0, 1.0)
	_item_label.text = (
		"E · " + active_item_name(active_item)
		if item_cooldown_ratio >= 1.0
		else "E · %s  %.1fs" % [active_item_name(active_item), (1.0 - item_cooldown_ratio) * 8.0]
	)
	_item_bar.value = item_cooldown_ratio
	_item_fill.size.x = 230.0 * clampf(item_cooldown_ratio, 0.0, 1.0)
	var icon_texture: Texture2D = _get_active_item_icon(active_item)
	if _item_icon.texture != icon_texture:
		_item_icon.texture = icon_texture
	_build_label.text = build_summary
	_pause_build_label.text = "本局构筑\n" + build_summary


func show_boss_bar(current: int, maximum: int, phase: int) -> void:
	_boss_bar.show()
	_boss_fill.size.x = (BOSS_BAR_WIDTH - 4.0) * clampf(float(current) / float(maximum), 0.0, 1.0)
	_boss_label.text = "BOSS  ·  %d / %d    阶段 %d" % [current, maximum, phase]


func hide_boss_bar() -> void:
	_boss_bar.hide()


func show_boss_warning(text: String = "BOSS 即将来袭") -> void:
	_warning_label.text = text
	_warning_label.modulate.a = 0.0
	if _warning_tween != null and _warning_tween.is_running():
		_warning_tween.kill()
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	_toast_label.modulate.a = 0.0
	_warning_tween = create_tween()
	if SettingsStore.reduced_motion:
		_warning_label.modulate.a = 1.0
		_warning_tween.tween_interval(1.8)
		_warning_tween.tween_property(_warning_label, "modulate:a", 0.0, 0.2)
	else:
		_warning_tween.tween_property(_warning_label, "modulate:a", 1.0, 0.25)
		_warning_tween.tween_interval(1.6)
		_warning_tween.tween_property(_warning_label, "modulate:a", 0.0, 0.45)
	AudioManager.play_sfx(&"warning", 0.55, -4.0)


func show_toast(text: String) -> void:
	_toast_label.text = text
	_toast_label.modulate.a = 0.0
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	_toast_tween = create_tween()
	if SettingsStore.reduced_motion:
		_toast_label.modulate.a = 1.0
		_toast_tween.tween_interval(1.6)
		_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.2)
	else:
		_toast_tween.tween_property(_toast_label, "modulate:a", 1.0, 0.18)
		_toast_tween.tween_interval(1.4)
		_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.4)


func _hide_transient() -> void:
	if _warning_tween != null and _warning_tween.is_running():
		_warning_tween.kill()
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	if is_instance_valid(_warning_label):
		_warning_label.modulate.a = 0.0
	if is_instance_valid(_toast_label):
		_toast_label.modulate.a = 0.0


func _hide_boss_bar_for_modal() -> void:
	if _boss_bar.visible:
		_restore_boss_bar_after_modal = true
		_boss_bar.hide()


func _restore_boss_bar_after_modal_if_ready() -> void:
	if _draft_panel.visible or _pause_panel.visible:
		return
	if _restore_boss_bar_after_modal:
		_boss_bar.show()
		_restore_boss_bar_after_modal = false


func format_time(seconds: float) -> String:
	var total := maxi(0, int(seconds))
	return "%02d:%02d" % [total / 60, total % 60]


func active_item_name(item_id: StringName) -> String:
	match item_id:
		&"heal":
			return "急救果"
		&"magnet":
			return "磁力菇"
		&"shock":
			return "震荡核心"
		_:
			return "冰冻炸弹"


func active_item_icon_path(item_id: StringName) -> String:
	match item_id:
		&"heal":
			return "res://AssetBundle/Sprites/icon_regen.png"
		&"magnet":
			return "res://AssetBundle/Sprites/icon_magnet.png"
		&"shock":
			return "res://AssetBundle/Sprites/icon_dash_impact.png"
		_:
			return "res://AssetBundle/Sprites/icon_frost.png"


func _get_active_item_icon(item_id: StringName) -> Texture2D:
	if not _item_icon_cache.has(item_id):
		_item_icon_cache[item_id] = load(active_item_icon_path(item_id))
	return _item_icon_cache[item_id]


func _get_card_icon(card: UpgradeDefinition) -> Texture2D:
	var key: StringName = card.icon_key if card.icon_key != &"" else card.id
	if not _card_icon_cache.has(key):
		var path := "res://AssetBundle/Sprites/icon_%s.png" % String(key)
		_card_icon_cache[key] = load(path)
	return _card_icon_cache[key]
