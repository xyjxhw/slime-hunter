extends SceneTree

var _pass: int = 0
var _fail: int = 0


func _init() -> void:
	call_deferred("_run")


func _ok(condition: bool, tag: String, detail: String = "") -> void:
	if condition:
		_pass += 1
		print("[V2-PASS] ", tag, " ", detail)
	else:
		_fail += 1
		printerr("[V2-FAIL] ", tag, " ", detail)


func _run() -> void:
	await process_frame
	var profile_store: Node = root.get_node_or_null("ProfileStore")
	_ok(profile_store != null, "玩家档案自动加载")
	if profile_store == null:
		_finish()
		return
	profile_store.set("data", profile_store.call("default_data"))
	profile_store.get("data")["tutorial_seen"] = true

	var packed: PackedScene = load("res://map/main.tscn") as PackedScene
	_ok(packed != null, "主场景可加载")
	if packed == null:
		_finish()
		return

	var scene: Node = packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	_ok(scene.get_node_or_null("GameUI") != null, "HUD 已创建")
	_ok(scene.get_node_or_null("player") != null, "玩家节点存在")

	scene.call("start_run")
	await process_frame
	paused = false
	_ok(bool(scene.call("is_run_active")), "开始后进入运行状态")

	var upgrades: Node = scene.get_node("UpgradeManager")
	_ok(upgrades.get_script() != null, "升级管理器挂载")
	_ok(upgrades.get_exp_needed() == 5, "初始经验门槛为 5")
	_ok(is_equal_approx(float(upgrades.call("get_stat", &"fire_rate_multiplier")), 1.2), "开局射速为 1.2 倍")
	var player: CharacterBody2D = scene.get_node("player")
	_ok(absf(player.get_node("Timer").wait_time - 5.0 / 6.0) < 0.001, "初始射击间隔匹配 1.2 倍射速")
	_ok(absf(float(player.call("get_base_move_speed")) - 80.0) < 0.01, "角色基础移速已减少 20%")
	var projectiles: Node2D = scene.get_node("ProjectileContainer")
	var shots_before: int = projectiles.get_child_count()
	player.velocity = Vector2.ZERO
	player.call("_on_fire")
	await process_frame
	_ok(projectiles.get_child_count() == shots_before + 1, "玩家开火会产生可见子弹")
	var timer_before: int = projectiles.get_child_count()
	await create_timer(1.1).timeout
	_ok(projectiles.get_child_count() > timer_before, "自动射击 Timer 会自然发射子弹")
	var enemy_projectile_before: int = projectiles.get_child_count()
	scene.call("spawn_enemy_projectile", Vector2(-500, 100), Vector2.RIGHT, 8, 62.5)
	await create_timer(0.12).timeout
	_ok(projectiles.get_child_count() > enemy_projectile_before, "远程炮弹不会因旧地图边界立即消失")
	var arena: Rect2 = scene.call("get_arena_rect")
	_ok(arena.size.x > 384.0, "地图横向范围扩大")
	_ok(arena.size.x >= 1000.0 and arena.size.y >= 600.0, "开放世界同时支持横向和纵向探索")
	var region_paths: Array[String] = []
	for region in scene.get_node("Background").get_children():
		if region is Sprite2D and region.texture != null:
			region_paths.append(region.texture.resource_path)
	var unique_regions: Dictionary = {}
	for path in region_paths:
		unique_regions[path] = true
	_ok(region_paths.size() == 1 and region_paths[0].ends_with("SlimeHunterWorldMap.png"), "运行时使用单一史莱姆猎人开放世界地图")
	_ok(arena.position.y < 0.0 and arena.end.y > 0.0, "开放地图允许上下区域移动")
	_ok(WorldWalkable.is_land(Vector2(0.0, 0.0)) and not WorldWalkable.is_land(Vector2(-1408.0, -960.0)), "蓝色海面标记为不可活动")
	player.position = Vector2(9999, -9999)
	player.call("_clamp_to_arena")
	_ok(arena.has_point(player.position), "玩家位置限制在安全地图内")
	player.position = Vector2(0, 9999)
	player.call("_clamp_to_arena")
	_ok(arena.has_point(player.position) and WorldWalkable.is_land(player.position), "角色下边界贴合陆地，海面不可进入")
	_ok(absf(float(player.call("get_dash_distance")) - 35.0) < 0.01, "冲刺距离缩短为原来的一半")
	player.position = Vector2(-75, 67)
	scene.set("_camera_x", 0.0)
	scene.set("_camera_y", 0.0)
	for i in range(48):
		var sample_spawn: Vector2 = scene.call("_random_spawn_position")
	var nearby_spawns: bool = true
	for i in range(24):
		var local_spawn: Vector2 = scene.call("_random_spawn_position")
		if absf(local_spawn.x - float(scene.get("_camera_x"))) > 330.0 or absf(local_spawn.y - float(scene.get("_camera_y"))) > 330.0:
			nearby_spawns = false
	_ok(nearby_spawns, "敌人围绕当前镜头四边生成")
	upgrades.call("add_exp", 5)
	await process_frame
	_ok(int(upgrades.get("level")) == 2, "经验满后升到 2 级")
	var cards: Array = upgrades.call("get_current_cards")
	_ok(cards.size() == 3, "升级提供三张卡")
	_ok(cards[0] != cards[1] and cards[0] != cards[2] and cards[1] != cards[2], "三张卡不重复")
	var ui_node: Node = scene.get_node("GameUI")
	var reroll_button: Button = ui_node.get("_reroll_button")
	_ok(reroll_button.text == "刷新" and not reroll_button.disabled, "刷新按钮默认可用")
	_ok(upgrades.call("reroll"), "每个选择可刷新一次")
	await process_frame
	_ok(reroll_button.text == "刷新已使用" and reroll_button.disabled, "刷新后按钮变暗并禁用")
	_ok(not upgrades.call("reroll"), "同一选择不能刷新两次")
	scene.call("_on_card_selected", 0)
	await process_frame
	_ok(not paused, "选卡后恢复运行")

	var hp_before: int = player.hp
	player.call("_start_dash")
	player.call("take_damage", 30)
	_ok(player.hp == hp_before, "冲刺无敌帧阻止伤害")
	_ok(player.get_dash_ratio() < 1.0, "冲刺进入冷却")

	scene.call("spawn_enemy", &"basic", Vector2(120, 40), false)
	scene.call("spawn_enemy", &"swift", Vector2(-170, 20), false)
	scene.call("spawn_enemy", &"spitter", Vector2(130, -80), false)
	scene.call("spawn_enemy", &"splitter", Vector2(-160, -70), false)
	scene.call("spawn_enemy", &"armored", Vector2(160, 70), false)
	scene.call("spawn_enemy", &"shield", Vector2(80, 40), false)
	scene.call("spawn_enemy", &"bomber", Vector2(-80, 40), false)
	scene.call("spawn_enemy", &"burrower", Vector2(40, 80), false)
	scene.call("spawn_enemy", &"healer", Vector2(-20, 80), false)
	scene.call("spawn_enemy", &"fungus", Vector2(60, -90), false)
	scene.call("spawn_enemy", &"treasure", Vector2(-40, 80), false)
	await process_frame
	var enemy_container: Node2D = scene.get_node("EnemyContainer")
	_ok(enemy_container.get_child_count() >= 11, "基础、职能与菌伞敌人都可生成")
	_ok(float(enemy_container.get_child(0).get("move_speed")) <= 24.0, "普通史莱姆移速已减少 40%")
	_ok(float(enemy_container.get_child(1).call("get_charge_distance")) <= 8.0, "迅捷史莱姆冲刺距离减半")
	_ok(absf(float(enemy_container.get_child(2).call("get_projectile_speed")) - 62.5) < 0.01, "远程史莱姆炮弹速度减半")
	_ok(int(upgrades.call("get_available_card_count")) >= 14, "强化卡不再受成就模块限制")

	var target: Node = enemy_container.get_child(0)
	target.hp = 10
	var bullet: Area2D = (load("res://map/bullet.tscn") as PackedScene).instantiate()
	bullet.damage = 10
	bullet.setup_direction(Vector2.UP)
	scene.get_node("ProjectileContainer").add_child(bullet)
	await process_frame
	target.call("_on_area_entered", bullet)
	await process_frame
	_ok(int(scene.get("kills")) >= 1, "子弹命中可击杀敌人")

	var pickups: Node2D = scene.get_node("PickupContainer")
	_ok(pickups.get_child_count() >= 1, "击杀会生成经验拾取物")

	scene.set("active_item", &"heal")
	player.hp = 50
	scene.call("use_active_item")
	_ok(player.hp > 50, "主动道具栏可使用急救果")
	_ok(float(scene.call("get_item_cooldown_ratio")) < 1.0, "主动道具使用后进入统一冷却")
	scene.set("active_item", &"shock")
	scene.call("_spawn_pickup", player.position + Vector2(100, 0), 1, &"item", &"freeze")
	await process_frame
	var item_pickup: Node = pickups.get_child(pickups.get_child_count() - 1)
	_ok(item_pickup.get("kind") == &"item", "主动道具可以在地图中掉落")
	item_pickup.call("force_collect")
	_ok(scene.get("active_item") == &"freeze", "拾取主动道具会装备到道具栏")

	scene.set("event_spawned", false)
	scene.call("_trigger_random_event")
	_ok(bool(scene.get("event_spawned")), "随机遭遇事件可触发")

	scene.set("miniboss_spawned", false)
	scene.call("_spawn_miniboss")
	await process_frame
	_ok(scene.get_node("EnemyContainer").get_node_or_null("miniboss") != null, "滚轮小 Boss 可生成")

	var levels: Dictionary = upgrades.get("card_levels")
	levels[&"frost"] = 2
	levels[&"pierce"] = 2
	levels[&"burn"] = 2
	levels[&"rapid"] = 2
	levels[&"dash_impact"] = 2
	levels[&"dash"] = 2
	levels[&"thick_skin"] = 2
	levels[&"regen"] = 2
	levels[&"ricochet"] = 2
	levels[&"critical"] = 2
	levels[&"thorns"] = 2
	levels[&"armor"] = 2
	levels[&"evolution_immortal"] = 1
	upgrades.set("card_levels", levels)
	_ok(upgrades.call("get_eligible_evolution_ids").size() == 6, "六张组合进化卡满足条件后解锁")
	_ok(upgrades.call("get_max_hp") > 100, "不灭之躯进化提供额外生命")
	var evolution_roll: Array = upgrades.call("roll_cards", &"boss")
	var has_evolution: bool = false
	for card in evolution_roll:
		if String(card.get("id")).begins_with("evolution_"):
			has_evolution = true
	_ok(has_evolution, "Boss 奖励保证提供至少一张进化卡")

	player.position = Vector2(500, 67)
	scene.call("_update_camera", 1.0)
	_ok(scene.get_node("Camera2D").position.x > 0.0, "摄像机随玩家在超宽地图横向移动")
	player.position = Vector2(-75, 67)
	scene.call("_update_camera", 1.0)

	scene.set("boss_spawned", false)
	scene.call("_spawn_boss")
	await process_frame
	var boss: Node = scene.get_node("EnemyContainer").get_node_or_null("boss")
	_ok(boss != null, "Boss 可生成")
	if boss != null:
		_ok(int(boss.get("max_hp")) >= 500, "Boss 生命配置生效")
		_ok(float(boss.get("move_speed")) <= 15.0, "Boss 移速已减少 40%")
		var boss_hp_before: int = int(boss.get("hp"))
		var boss_bullet: Area2D = (load("res://map/bullet.tscn") as PackedScene).instantiate()
		boss_bullet.damage = 20
		scene.get_node("ProjectileContainer").add_child(boss_bullet)
		await process_frame
		boss.call("_on_area_entered", boss_bullet)
		_ok(int(boss.get("hp")) == boss_hp_before - 20, "Boss 受击扣除生命")

	var sample_data: Dictionary = profile_store.call("default_data")
	_ok(sample_data.has("high_score") and sample_data.has("best_cycle"), "新版档案包含纪录字段")
	_ok(not sample_data.has("unlocked") and not sample_data.has("achievements"), "新版档案已移除成就模块")

	root.remove_child(scene)
	scene.free()
	await process_frame
	await process_frame
	_finish()


func _finish() -> void:
	print("========== V2 RESULT: PASS=%d FAIL=%d ==========" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
