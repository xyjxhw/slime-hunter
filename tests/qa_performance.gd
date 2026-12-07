extends SceneTree

var _pass: int = 0
var _fail: int = 0


func _init() -> void:
	call_deferred("_run")


func _ok(condition: bool, tag: String) -> void:
	if condition:
		_pass += 1
		print("[PERF-PASS] ", tag)
	else:
		_fail += 1
		printerr("[PERF-FAIL] ", tag)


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
	var started := Time.get_ticks_msec()
	for i in range(240):
		scene.call("_update_spawning", 1.0)
	await process_frame
	var enemy_count: int = scene.get_node("EnemyContainer").get_child_count()
	_ok(enemy_count <= 42, "敌人数量受 42 上限约束")
	_ok(enemy_count >= 20, "压力测试能生成足够敌人")

	var projectiles: Node2D = scene.get_node("ProjectileContainer")
	for i in range(180):
		scene.call("spawn_enemy_projectile", Vector2(0, 0), Vector2.RIGHT.rotated(float(i)), 4, 45.0)
	for projectile in projectiles.get_children():
		if projectile.has_method("_process"):
			projectile.call("_process", 0.016)
	var elapsed_ms := Time.get_ticks_msec() - started
	_ok(projectiles.get_child_count() <= 180, "投射物压力测试没有产生额外节点")
	_ok(elapsed_ms < 5000, "压力场景调度耗时低于 5 秒")

	root.remove_child(scene)
	scene.queue_free()
	await process_frame
	print("========== PERF RESULT: PASS=%d FAIL=%d elapsed=%dms ==========" % [_pass, _fail, elapsed_ms])
	quit(0 if _fail == 0 else 1)
