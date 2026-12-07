extends SceneTree

var _pass: int = 0
var _fail: int = 0


func _init() -> void:
	call_deferred("_run")


func _ok(condition: bool, tag: String) -> void:
	if condition:
		_pass += 1
		print("[PACING-PASS] ", tag)
	else:
		_fail += 1
		printerr("[PACING-FAIL] ", tag)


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
	paused = false
	var player: Node = scene.get_node("player")
	player.set("_invuln_left", 99999.0)
	scene.get_node("UpgradeManager").set("level", 16)

	for i in range(5100):
		scene.call("_process", 0.1)
	_ok(bool(scene.get("boss_warning_shown")), "8:30 显示 Boss 预警")
	_ok(not bool(scene.get("boss_spawned")), "9 分钟前 Boss 未提前生成")
	for i in range(301):
		scene.call("_process", 0.1)
	_ok(bool(scene.get("boss_spawned")), "约 9 分钟后 Boss 生成")
	var boss: Node = scene.get_node("EnemyContainer").get_node_or_null("boss")
	_ok(boss != null, "Boss 节点存在")
	_ok(boss != null and int(boss.get("max_hp")) > 500, "Boss 生命随玩家成长缩放")
	_ok((scene.get("event_spawned") == true) and (scene.get("late_event_spawned") == true), "两次随机事件均已触发")

	if boss != null:
		boss.call("_die")
		await process_frame
		_ok(int(scene.get("bosses_defeated")) == 1, "Boss 击败计入本局统计")
		_ok(bool(scene.get("boss_pending_advance")), "Boss 击败等待战利品选择")
		scene.call("_on_card_selected", 0)
		await process_frame
		_ok(int(scene.get("cycle")) == 2, "选择战利品后进入第二轮")
		_ok(float(scene.call("get_boss_spawn_time")) < 540.0, "第二轮 Boss 时间缩短")

	root.remove_child(scene)
	scene.queue_free()
	await process_frame
	print("========== PACING RESULT: PASS=%d FAIL=%d ==========" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
