extends SceneTree

var _pass: int = 0
var _fail: int = 0


func _init() -> void:
	call_deferred("_run")


func _ok(condition: bool, tag: String) -> void:
	if condition:
		_pass += 1
		print("[V3-PASS] ", tag)
	else:
		_fail += 1
		printerr("[V3-FAIL] ", tag)


func _run() -> void:
	await process_frame
	var profile_store: Node = root.get_node_or_null("ProfileStore")
	_ok(profile_store != null, "档案自动加载")
	profile_store.set("data", profile_store.call("default_data"))
	profile_store.get("data")["tutorial_seen"] = true
	_ok(int(profile_store.get("data").get("version", 0)) == 4, "档案升级到 v4")

	var scene: Node = (load("res://map/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	scene.call("start_run")
	await process_frame
	paused = false

	var player: CharacterBody2D = scene.get_node("player")
	player.call("set_aim_direction", Vector2(0, -1))
	_ok(player.call("get_aim_direction").is_equal_approx(Vector2.UP), "玩家支持 360° 瞄准")
	var projectiles: Node2D = scene.get_node("ProjectileContainer")
	var before: int = projectiles.get_child_count()
	player.velocity = Vector2.ZERO
	player.call("_on_fire")
	await process_frame
	_ok(projectiles.get_child_count() == before + 1, "瞄准方向可以发射子弹")
	var fired_bullet: Area2D = projectiles.get_child(projectiles.get_child_count() - 1)
	_ok(fired_bullet.get("direction").is_equal_approx(Vector2.UP), "子弹使用二维方向向量")
	_ok(player.get_node_or_null("AimPivot/WeaponSprite") != null, "玩家拥有独立旋转武器层")

	var reticle: Control = scene.get_node("GameUI").get("_reticle")
	_ok(reticle != null and reticle.visible, "游戏 HUD 显示自定义准星")
	_ok(scene.get_node_or_null("NavigationRegion2D") != null, "固定地图包含导航区域")
	_ok(scene.get_node_or_null("WorldCollision") != null, "固定地图包含环境碰撞")

	_ok(is_equal_approx(float(scene.call("get_boss_spawn_time")), 540.0), "首轮 Boss 节点为 9 分钟")
	_ok(is_equal_approx(float(scene.call("get_miniboss_time")), 390.0), "首轮小 Boss 在 6:30")
	scene.set("elapsed", 241.0)
	_ok(int(scene.call("get_cycle_phase")) == 2, "中段进入压力阶段")
	scene.set("cycle", 2)
	_ok(float(scene.call("get_boss_spawn_time")) < 540.0, "后续无尽循环加快 Boss 节奏")
	scene.set("cycle", 1)

	var upgrades: Node = scene.get_node("UpgradeManager")
	var ricochet: UpgradeDefinition = upgrades.call("get_definition", &"ricochet")
	var thorns: UpgradeDefinition = upgrades.call("get_definition", &"thorns")
	_ok(ricochet != null and thorns != null, "新增回旋弹与荆棘护体卡")
	var levels: Dictionary = {}
	levels[&"ricochet"] = 2
	levels[&"critical"] = 2
	levels[&"thorns"] = 2
	levels[&"armor"] = 2
	upgrades.set("card_levels", levels)
	_ok(upgrades.call("is_evolution_eligible", &"evolution_moon_star"), "月轮星爆进化条件可用")
	_ok(upgrades.call("is_evolution_eligible", &"evolution_moss_guard"), "苔甲反击进化条件可用")
	_ok(float(upgrades.call("get_stat", &"ricochet_count")) >= 2.0, "回旋弹提供弹射次数")
	_ok(float(upgrades.call("get_stat", &"thorns_damage")) > 0.0, "荆棘护体提供反伤")

	scene.call("spawn_enemy", &"fungus", Vector2(110, 20), false)
	await process_frame
	var fungus: Node = null
	for enemy in scene.get_node("EnemyContainer").get_children():
		if enemy.get("enemy_type") == &"fungus":
			fungus = enemy
	_ok(fungus != null, "新菌伞史莱姆可生成")
	_ok(fungus != null and fungus.get_node_or_null("NavigationAgent2D") != null, "敌人生成导航代理")

	scene.call("show_telegraph", player.position + Vector2(30, 0), 40.0, 0.4)
	await process_frame
	_ok(projectiles.get_child_count() > 0, "危险预警标记可显示")

	scene.set("active_item", &"heal")
	player.hp = 40
	scene.call("use_active_item")
	var hp_after_first: int = player.hp
	scene.set("active_item", &"heal")
	scene.call("use_active_item")
	_ok(player.hp == hp_after_first, "主动道具冷却阻止连续使用")

	var root_ui: Node = scene.get_node("GameUI")
	var icon_path: String = root_ui.call("active_item_icon_path", &"heal")
	_ok(ResourceLoader.exists(icon_path), "主动道具图标资源存在")
	_ok(ResourceLoader.exists("res://AssetBundle/Sprites/icon_ricochet.png"), "卡牌图标资源存在")
	_ok(ResourceLoader.exists("res://AssetBundle/WorldMap/SlimeHunterWorldMap.png"), "史莱姆猎人世界地图资源存在")

	scene.set("boss_spawned", false)
	scene.call("_spawn_boss")
	await process_frame
	var boss: Node = scene.get_node("EnemyContainer").get_node_or_null("boss")
	_ok(boss != null, "重制 Boss 可生成")
	player.set("_invuln_left", 0.0)
	player.set("hp", 100)
	boss.set("position", player.position + Vector2(28, 0))
	boss.call("_do_slam", player)
	await create_timer(0.22).timeout
	_ok(player.get("hp") == 100, "Boss 砸地预警期间不结算伤害")
	await create_timer(0.32).timeout
	_ok(player.get("hp") < 100, "Boss 砸地预警结束后结算伤害")

	root.remove_child(scene)
	scene.free()
	await process_frame
	print("========== V3 RESULT: PASS=%d FAIL=%d ==========" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
