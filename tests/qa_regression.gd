extends SceneTree
## 回归用例：覆盖六项 P0 修复。每条断言在修复前必须失败、修复后必须通过。
## 用法：godot --headless --path . --script res://tests/qa_regression.gd

var _pass: int = 0
var _fail: int = 0


func _ok(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  [PASS] ", label)
	else:
		_fail += 1
		print("  [FAIL] ", label)


func _init() -> void:
	call_deferred("_run")


## 推进 n 个物理帧。SceneTree 的 physics_frame 信号在 paused 时仍会发出，
## 但被测节点的 _physics_process 会被暂停——这正是我们要验证的行为。
func _advance_physics(n: int) -> void:
	for i in n:
		await physics_frame


## 每个用例用独立场景实例：GAME_OVER 等终态无法在同一实例上复位。
func _fresh_scene() -> Node:
	var packed: PackedScene = load("res://map/main.tscn")
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	return scene


func _dispose(scene: Node) -> void:
	paused = false
	scene.queue_free()
	await process_frame
	await process_frame


func _run() -> void:
	print("========== P0 回归套件 ==========")
	await _r07_pause_freeze()
	await _r09_fair_spawn()
	await _r02_regen_rate()
	await _r01_boss_aoe()
	await _r05_exp_concentrate()
	await _r06_pickup_no_autofly()

	print("========== RESULT: PASS=%d FAIL=%d ==========" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


## R-07 暂停冻结：进入 DRAFT / PAUSED / GAME_OVER 三态，
## 断言敌人位移 ≈ 0 且玩家 HP 不变。同时守住 process_mode 与 create_timer 两个修复点。
func _r07_pause_freeze() -> void:
	print("-- R-07 暂停冻结 --")
	var scene: Node = await _fresh_scene()
	var player: CharacterBody2D = scene.get_node("player")
	var enemies: Node2D = scene.get_node("EnemyContainer")
	scene.call("start_run")
	await create_timer(0.1).timeout

	for i in 3:
		scene.call("spawn_enemy", &"basic", player.position + Vector2(40 + i * 12, 0), false)
	await create_timer(0.1).timeout

	for mode in ["DRAFT", "PAUSED", "GAME_OVER"]:
		var hp_before: int = player.get("hp")
		var pos_before: Array = []
		for e in enemies.get_children():
			pos_before.append(e.global_position)

		if mode == "DRAFT":
			scene.set("state", 3)  # RunState.DRAFT
			paused = true
		elif mode == "PAUSED":
			scene.call("_pause_run")
		else:
			player.call("take_damage", 9999)
			await process_frame

		await _advance_physics(120)

		var max_drift: float = 0.0
		var idx: int = 0
		for e in enemies.get_children():
			if is_instance_valid(e) and idx < pos_before.size():
				max_drift = maxf(max_drift, e.global_position.distance_to(pos_before[idx]))
			idx += 1
		var hp_after: int = player.get("hp")

		if mode != "GAME_OVER":
			_ok(max_drift < 1.0, "%s 态敌人静止（最大位移 %.2fpx）" % [mode, max_drift])
			_ok(hp_after == hp_before, "%s 态玩家不掉血（%d→%d）" % [mode, hp_before, hp_after])
		else:
			_ok(max_drift < 1.0, "GAME_OVER 态敌人静止（最大位移 %.2fpx）" % max_drift)

		if mode == "DRAFT":
			scene.set("state", 2)  # RUNNING
			paused = false
		elif mode == "PAUSED":
			scene.call("_resume_run")
		await create_timer(0.05).timeout
		if mode == "GAME_OVER":
			break

	await _dispose(scene)


## R-09 公平生成：400 次 _find_fair_spawn_position 结果必须零违规。
## 修复前阈值 258 > 生成偏移 248，恒成立 → 接受率 0%，400/400 违规。
func _r09_fair_spawn() -> void:
	print("-- R-09 公平生成 --")
	var scene: Node = await _fresh_scene()
	scene.call("start_run")
	await create_timer(0.1).timeout

	var view_half_w: float = 240.0
	var view_half_h: float = 135.0
	# 读生产常量，避免测试与实现各写一份阈值而再次脱节
	var margin: float = float(scene.get("SPAWN_VIEW_MARGIN"))
	var cam: Vector2 = Vector2(scene.get("_camera_x"), scene.get("_camera_y"))

	var violations: int = 0
	for i in 400:
		var pos: Vector2 = scene.call("_find_fair_spawn_position")
		if absf(pos.x - cam.x) < view_half_w and absf(pos.y - cam.y) < view_half_h:
			violations += 1
	_ok(violations == 0, "400 次公平生成零违规（实际违规 %d）" % violations)

	# 候选接受率：修复前（余量 18 > 偏移 8）必然 0%
	var accepted: int = 0
	var total: int = 2000
	for i in total:
		var pos2: Vector2 = scene.call("_random_spawn_position")
		var inside2 := absf(pos2.x - cam.x) < view_half_w + margin \
			and absf(pos2.y - cam.y) < view_half_h + margin
		if pos2.distance_to(cam) >= 82.0 and not inside2:
			accepted += 1
	var rate: float = float(accepted) / float(total)
	_ok(rate > 0.10, "随机候选接受率 %.1f%% > 10%%（余量 %.1f）" % [rate * 100.0, margin])

	await _dispose(scene)


## R-02 再生卡速率：1 级 regen 应为 0.75 HP/s，不是 60 HP/s。
## 注意：regen 每帧从 upgrades.get_stat() 读取，player 上没有 regen 变量，
## 必须通过真实的卡牌等级路径注入。
func _r02_regen_rate() -> void:
	print("-- R-02 再生卡速率 --")
	var scene: Node = await _fresh_scene()
	var player: CharacterBody2D = scene.get_node("player")
	var upgrades: Node = scene.get_node("UpgradeManager")
	scene.call("start_run")
	await create_timer(0.1).timeout

	# 注入 1 级 regen（0.75 HP/s）
	var levels: Dictionary = upgrades.get("card_levels")
	levels[&"regen"] = 1
	upgrades.set("card_levels", levels)
	player.call("refresh_stats")
	await process_frame

	var regen_value: float = float(upgrades.call("get_stat", &"regen"))
	_ok(regen_value > 0.0, "regen 属性已生效（%.2f HP/s）" % regen_value)

	player.set("hp", 50)
	var hp0: float = float(player.get("hp"))
	await _advance_physics(120)
	var gained: float = float(player.get("hp")) - hp0
	# 0.75 HP/s × 2s = 1.5 HP，允许取整误差
	_ok(gained >= 1.0 and gained <= 3.0, "regen 实测 2s 回复 %.1f HP（期望约 1.5）" % gained)
	_ok(gained < 10.0, "regen 未退化为 60 HP/s（实测 %.1f HP/s）" % (gained / 2.0))

	await _dispose(scene)


## R-01 Boss 范围伤害：Boss 必须能被范围伤害、灼烧命中，并具备冰冻/碎冰接口。
func _r01_boss_aoe() -> void:
	print("-- R-01 Boss 范围伤害 --")
	var scene: Node = await _fresh_scene()
	var player: CharacterBody2D = scene.get_node("player")
	scene.call("start_run")
	await create_timer(0.1).timeout
	scene.call("_spawn_boss")
	await create_timer(0.1).timeout

	var boss: Node = scene.get("_current_boss")
	if not is_instance_valid(boss):
		_ok(false, "Boss 未能生成")
		await _dispose(scene)
		return

	boss.set("position", player.position + Vector2(30, 0))
	var hp_before: int = boss.get("hp")
	scene.call("damage_enemies_in_radius", boss.global_position, 60.0, 40.0, null)
	await process_frame
	var hp_after: int = boss.get("hp")
	_ok(hp_after < hp_before, "Boss 受到范围伤害（%d→%d）" % [hp_before, hp_after])

	var hp_b2: int = boss.get("hp")
	boss.set("_burn_dps", 10.0)
	boss.set("_burn_left", 1.0)
	await _advance_physics(30)
	_ok(boss.get("hp") < hp_b2, "Boss 结算灼烧伤害（%d→%d）" % [hp_b2, boss.get("hp")])

	_ok(boss.has_method("apply_freeze"), "Boss 具备 apply_freeze 接口")
	_ok(boss.has_method("get_total_damage"), "Boss 具备 get_total_damage 接口")
	_ok(boss.has_method("_apply_damage"), "Boss 具备 _apply_damage 接口")

	await _dispose(scene)


## R-05 经验浓缩卡：17 张卡满级后选该卡不得软锁升级系统。
## 触发路径：卡池耗尽 → roll_cards 返回三张备用卡 → 选「经验浓缩」→
## apply_upgrade 内部 add_exp(50) 与尾部 draft_finished 重入。
func _r05_exp_concentrate() -> void:
	print("-- R-05 经验浓缩卡软锁 --")
	var scene: Node = await _fresh_scene()
	var upgrades: Node = scene.get_node("UpgradeManager")
	scene.call("start_run")
	await create_timer(0.1).timeout

	# 把所有非备用卡推到满级，使卡池耗尽
	var levels: Dictionary = {}
	var defs: Dictionary = upgrades.get("_definitions")
	for card_id in defs.keys():
		if card_id in [&"supply", &"score_focus", &"exp_focus"]:
			continue
		levels[card_id] = defs[card_id].get("max_level")
	upgrades.set("card_levels", levels)

	upgrades.call("queue_boss_draft")
	await process_frame
	await process_frame

	var current: Array = upgrades.call("get_current_cards")
	_ok(not current.is_empty(), "卡池耗尽后生成备用卡（%d 张）" % current.size())
	if current.is_empty():
		await _dispose(scene)
		return

	# 找到「经验浓缩」并选它
	var exp_index: int = -1
	for i in current.size():
		if current[i].get("id") == &"exp_focus":
			exp_index = i
			break
	_ok(exp_index >= 0, "备用卡中含「经验浓缩」")
	if exp_index < 0:
		await _dispose(scene)
		return

	upgrades.call("apply_upgrade", current[exp_index])
	await process_frame
	await process_frame

	# 修复后：要么仍在出卡（队列非空），要么已正常收尾；绝不能是
	# _draft_active=true 却没有任何面板在等玩家（那才是软锁）。
	var active: bool = bool(upgrades.get("_draft_active"))
	var state_now: int = int(scene.get("state"))
	var consistent: bool = (active and state_now == 3) or (not active and state_now != 3)
	_ok(consistent, "选卡后状态一致（_draft_active=%s, state=%d）" % [str(active), state_now])

	# 再加大量经验，必须仍能继续出卡
	upgrades.call("add_exp", 500)
	await process_frame
	await process_frame
	var active2: bool = bool(upgrades.get("_draft_active"))
	var state2: int = int(scene.get("state"))
	var ok2: bool = (active2 and state2 == 3) or (not active2 and state2 != 3)
	_ok(ok2, "经验浓缩卡后升级系统仍可出卡（_draft_active=%s, state=%d）" % [str(active2), state2])

	await _dispose(scene)


## R-06 经验拾取：去掉自动吸附后，拾取物必须靠玩家移动才能拾取。
## 注意区分两种消失：被吸走（_collect → collect_xp）与自然过期（lifetime 到 0）。
## 旧实现 lifetime<=3.0 就无视距离飞向玩家；现在只有进入拾取半径才吸附。
func _r06_pickup_no_autofly() -> void:
	print("-- R-06 经验拾取无自动吸附 --")
	var scene: Node = await _fresh_scene()
	var player: CharacterBody2D = scene.get_node("player")
	var pickups: Node2D = scene.get_node("PickupContainer")
	scene.call("start_run")
	await create_timer(0.1).timeout

	# 在 300px 外放一个拾取物（远超 45px 拾取半径）
	scene.call("_spawn_pickup", player.position + Vector2(300, 0), 5, &"xp")
	await process_frame
	var pickup: Node = pickups.get_child(0) if pickups.get_child_count() > 0 else null
	_ok(pickup != null, "拾取物已生成")
	if pickup == null:
		await _dispose(scene)
		return

	# 把寿命拉长，避免自然过期干扰判定
	pickup.set("lifetime", 60.0)

	var exp_before: int = int(scene.get_node("UpgradeManager").get("exp"))
	var level_before: int = int(scene.get_node("UpgradeManager").get("level"))

	# 原地不动 15 秒：远超旧的 3s 吸附阈值
	await _advance_physics(900)

	var still_there: bool = is_instance_valid(pickup) and pickup.is_inside_tree()
	var exp_after: int = int(scene.get_node("UpgradeManager").get("exp"))
	var level_after: int = int(scene.get_node("UpgradeManager").get("level"))

	_ok(still_there, "15s 后拾取物仍在原地（未被自动吸走）")
	_ok(exp_after == exp_before and level_after == level_before,
		"15s 内未获得经验（exp %d→%d）" % [exp_before, exp_after])

	await _dispose(scene)
