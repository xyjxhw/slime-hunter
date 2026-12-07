extends SceneTree

const GAME_OUTPUT := "E:/ChatGPT/狐狸猎人/v3_game_capture.png"
const MENU_OUTPUT := "E:/ChatGPT/狐狸猎人/v3_menu_capture.png"
const DRAFT_OUTPUT := "E:/ChatGPT/狐狸猎人/v3_draft_capture.png"
const RUINS_OUTPUT := "E:/ChatGPT/狐狸猎人/v3_ruins_capture.png"
const SWAMP_OUTPUT := "E:/ChatGPT/狐狸猎人/v3_swamp_capture.png"
const TRANSITION_1_OUTPUT := "E:/ChatGPT/狐狸猎人/v3_forest_capture.png"
const TRANSITION_2_OUTPUT := "E:/ChatGPT/狐狸猎人/v3_transition_capture.png"
const BOSS_OUTPUT := "E:/ChatGPT/狐狸猎人/v3_boss_capture.png"
const PAUSE_OUTPUT := "E:/ChatGPT/狐狸猎人/v3_pause_capture.png"


func _init() -> void:
	call_deferred("_capture")


func _capture() -> void:
	await process_frame
	var profile_store: Node = root.get_node_or_null("ProfileStore")
	if profile_store != null:
		profile_store.get("data")["tutorial_seen"] = true
	var scene: Node = (load("res://map/main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	await _save_frame(MENU_OUTPUT)
	scene.call("start_run")
	await create_timer(1.0).timeout
	scene.call("spawn_enemy", &"basic", Vector2(-40, -40), false)
	scene.call("spawn_enemy", &"swift", Vector2(80, -60), false)
	scene.call("spawn_enemy", &"spitter", Vector2(130, 40), false)
	scene.call("spawn_enemy", &"fungus", Vector2(-120, 20), false)
	await create_timer(0.4).timeout
	await _save_frame(GAME_OUTPUT)
	var player: CharacterBody2D = scene.get_node("player")
	player.position = Vector2(-400, 75)
	scene.call("_update_camera", 1.0)
	await create_timer(0.2).timeout
	await _save_frame(TRANSITION_1_OUTPUT)
	player.position = Vector2(0, 75)
	scene.call("_update_camera", 1.0)
	scene.call("spawn_enemy", &"shield", Vector2(80, 60), false)
	scene.call("spawn_enemy", &"bomber", Vector2(-80, 60), false)
	await create_timer(0.25).timeout
	await _save_frame(RUINS_OUTPUT)
	player.position = Vector2(400, 75)
	scene.call("_update_camera", 1.0)
	await create_timer(0.2).timeout
	await _save_frame(TRANSITION_2_OUTPUT)
	player.position = Vector2(800, 75)
	scene.call("_update_camera", 1.0)
	scene.call("spawn_enemy", &"burrower", Vector2(700, 60), false)
	scene.call("spawn_enemy", &"treasure", Vector2(900, 80), false)
	scene.call("_spawn_miniboss")
	await create_timer(0.25).timeout
	await _save_frame(SWAMP_OUTPUT)
	scene.get_node("UpgradeManager").call("add_exp", 5)
	await create_timer(0.2).timeout
	await _save_frame(DRAFT_OUTPUT)
	scene.call("_on_card_selected", 0)
	paused = false
	scene.get_node("EnemyContainer").get_children().map(func(child): child.queue_free())
	await process_frame
	scene.set("boss_spawned", false)
	scene.call("_spawn_boss")
	scene.call("show_telegraph", player.position + Vector2(80, 0), 48.0, 0.8,
		Color("ff6f91"))
	await create_timer(0.35).timeout
	await _save_frame(BOSS_OUTPUT)
	scene.call("_pause_run")
	await create_timer(0.22).timeout
	await _save_frame(PAUSE_OUTPUT)
	paused = false
	quit(0)


func _save_frame(path: String) -> void:
	RenderingServer.force_draw(true)
	await process_frame
	var image: Image = root.get_viewport().get_texture().get_image()
	image.save_png(path)
	print("CAPTURE_SAVED=", path)
