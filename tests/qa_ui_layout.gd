extends SceneTree

var _pass: int = 0
var _fail: int = 0


func _init() -> void:
	call_deferred("_run")


func _ok(condition: bool, tag: String) -> void:
	if condition:
		_pass += 1
		print("[UI-PASS] ", tag)
	else:
		_fail += 1
		printerr("[UI-FAIL] ", tag)


func _run() -> void:
	await process_frame
	var profile: Node = root.get_node_or_null("ProfileStore")
	profile.set("data", profile.call("default_data"))
	profile.get("data")["tutorial_seen"] = true
	var scene: Node = (load("res://map/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	scene.call("start_run")
	await process_frame
	paused = false

	var ui: CanvasLayer = scene.get_node("GameUI")
	ui.call("show_game_hud")
	await process_frame
	var hud: Control = ui.get("_hud")
	_ok(hud.visible, "战斗 HUD 可见")
	var top_panel: Control = hud.get_child(0)
	var viewport_size := Vector2(1152, 648)
	_ok(top_panel.position.x >= 0.0 and top_panel.position.y >= 0.0, "顶部 HUD 不越过左上边界")
	var top_rect := Rect2(top_panel.position, top_panel.size)
	_ok(top_rect.end.x <= viewport_size.x and top_rect.end.y <= 230.0, "顶部 HUD 不遮挡中央战场")
	var hud_coverage: float = (top_panel.size.x * top_panel.size.y) / (viewport_size.x * viewport_size.y)
	_ok(hud_coverage <= 0.2, "常驻 HUD 覆盖率不超过 20%")

	var draft_panel: Control = ui.get("_draft_panel")
	var pause_panel: Control = ui.get("_pause_panel")
	var game_over_panel: Control = ui.get("_game_over_panel")
	for panel in [draft_panel, pause_panel, game_over_panel]:
		_ok(panel.size.x <= viewport_size.x and panel.size.y <= viewport_size.y, "模态面板位于设计分辨率内")

	ui.call("show_boss_warning", "危险预警")
	await process_frame
	ui.call("show_boss_bar", 100, 100, 1)
	ui.call("show_draft", &"level", [], [], false)
	await process_frame
	var warning: Label = ui.get("_warning_label")
	var toast: Label = ui.get("_toast_label")
	var boss_bar: Control = ui.get("_boss_bar")
	_ok(is_zero_approx(warning.modulate.a) and is_zero_approx(toast.modulate.a), "进入升级界面会清理临时提示")
	_ok(not boss_bar.visible, "升级界面隐藏 Boss 血条")
	ui.call("hide_draft")
	await process_frame
	_ok(boss_bar.visible, "关闭升级界面后恢复 Boss 血条")
	ui.call("show_game_hud")
	await process_frame

	var reticle: Control = ui.get("_reticle")
	_ok(reticle.visible, "恢复战斗后显示准星")
	var settings: Node = root.get_node_or_null("SettingsStore")
	_ok(settings != null and settings.has_method("set_reduced_motion"), "设置支持减少界面动画")

	root.remove_child(scene)
	scene.free()
	await process_frame
	print("========== UI RESULT: PASS=%d FAIL=%d ==========" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
