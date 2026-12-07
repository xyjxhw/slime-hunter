extends SceneTree

const OUT_DIR := "res://AssetBundle/Sprites"
const CLEAR := Color(0, 0, 0, 0)

const PALETTE := {
	"void": Color("0c1518"),
	"night": Color("13242a"),
	"deep": Color("20373a"),
	"moss": Color("42624b"),
	"grass": Color("5f7f53"),
	"stone": Color("53606a"),
	"stone_light": Color("758074"),
	"cream": Color("eadfbe"),
	"amber": Color("f0ad55"),
	"fox": Color("d86c36"),
	"fox_light": Color("f4a35d"),
	"corrupt": Color("bd5a83"),
	"moon": Color("8bd3d3"),
	"water": Color("315b64"),
	"gold": Color("f5ca72"),
}


func _init() -> void:
	call_deferred("_generate")


func _generate() -> void:
	_generate_player()
	_generate_crossbow()
	_generate_slimes()
	_generate_bosses()
	_generate_bullet()
	_generate_map()
	_generate_icons()
	print("V3_ART_GENERATED=", ProjectSettings.globalize_path(OUT_DIR))
	quit(0)


func _new_image(width: int, height: int, color: Color = CLEAR) -> Image:
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return image


func _save(image: Image, path: String) -> void:
	var error := image.save_png(ProjectSettings.globalize_path(path))
	if error != OK:
		push_error("Failed to save %s: %s" % [path, error_string(error)])


func _rect(image: Image, x: int, y: int, width: int, height: int, color: Color) -> void:
	var clipped := Rect2i(x, y, width, height).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	if clipped.size.x <= 0 or clipped.size.y <= 0:
		return
	if color.a >= 1.0:
		image.fill_rect(clipped, color)
		return
	for py in range(clipped.position.y, clipped.end.y):
		for px in range(clipped.position.x, clipped.end.x):
			_put(image, px, py, color)


func _circle(image: Image, cx: int, cy: int, radius: int, color: Color) -> void:
	var radius_squared := radius * radius
	for y in range(cy - radius, cy + radius + 1):
		for x in range(cx - radius, cx + radius + 1):
			var dx := x - cx
			var dy := y - cy
			if dx * dx + dy * dy <= radius_squared:
				_put(image, x, y, color)


func _ellipse(image: Image, cx: int, cy: int, rx: int, ry: int, color: Color) -> void:
	if rx <= 0 or ry <= 0:
		return
	for y in range(cy - ry, cy + ry + 1):
		for x in range(cx - rx, cx + rx + 1):
			var dx := float(x - cx) / float(rx)
			var dy := float(y - cy) / float(ry)
			if dx * dx + dy * dy <= 1.0:
				_put(image, x, y, color)


func _line(image: Image, start: Vector2i, finish: Vector2i, color: Color, width: int = 1) -> void:
	var dx := absi(finish.x - start.x)
	var sx := 1 if start.x < finish.x else -1
	var dy := -absi(finish.y - start.y)
	var sy := 1 if start.y < finish.y else -1
	var error := dx + dy
	var point := start
	while true:
		_circle(image, point.x, point.y, maxi(0, width / 2), color)
		if point == finish:
			break
		var twice := 2 * error
		if twice >= dy:
			error += dy
			point.x += sx
		if twice <= dx:
			error += dx
			point.y += sy


func _put(image: Image, x: int, y: int, color: Color) -> void:
	if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
		return
	if color.a >= 1.0:
		image.set_pixel(x, y, color)
		return
	var existing := image.get_pixel(x, y)
	var out_alpha := color.a + existing.a * (1.0 - color.a)
	if out_alpha <= 0.0001:
		image.set_pixel(x, y, CLEAR)
		return
	var existing_weight := existing.a * (1.0 - color.a)
	var red := (color.r * color.a + existing.r * existing_weight) / out_alpha
	var green := (color.g * color.a + existing.g * existing_weight) / out_alpha
	var blue := (color.b * color.a + existing.b * existing_weight) / out_alpha
	image.set_pixel(x, y, Color(red, green, blue, out_alpha))


func _draw_fox_frame(image: Image, frame_index: int, mode: StringName, frame_count: int) -> void:
	var phase := TAU * float(frame_index) / float(maxi(1, frame_count))
	var bob := int(round(sin(phase)))
	var leg_swing := int(round(sin(phase) * 3.0)) if mode == &"run" else 0
	var lean := int(round(sin(phase) * 1.0)) if mode == &"run" else 0
	var body_offset := Vector2i(24 + lean, 26 + bob)
	var hurt_tint := mode == &"hurt"
	var body_color: Color = Color("e36f45") if hurt_tint else PALETTE["fox"]
	var light_color: Color = Color("ffc08a") if hurt_tint else PALETTE["fox_light"]
	_ellipse(image, 24, 40, 10, 3, Color(0.02, 0.04, 0.04, 0.45))
	if mode == &"dash":
		_ellipse(image, 18, 29, 12, 7, Color(0.35, 0.78, 0.78, 0.22))
		_ellipse(image, 13, 29, 9, 5, Color(0.35, 0.78, 0.78, 0.16))
	_circle(image, body_offset.x - 10, body_offset.y + 4, 4, body_color)
	_circle(image, body_offset.x - 13, body_offset.y + 7, 4, body_color)
	_circle(image, body_offset.x - 15, body_offset.y + 11, 3, light_color)
	_circle(image, body_offset.x - 14, body_offset.y + 11, 1, PALETTE["cream"])
	_rect(image, body_offset.x - 5 + leg_swing, body_offset.y + 9, 3, 7, PALETTE["night"])
	_rect(image, body_offset.x + 2 - leg_swing, body_offset.y + 9, 3, 7, PALETTE["night"])
	_rect(image, body_offset.x - 6 + leg_swing, body_offset.y + 15, 5, 2, PALETTE["void"])
	_rect(image, body_offset.x + 2 - leg_swing, body_offset.y + 15, 5, 2, PALETTE["void"])
	_ellipse(image, body_offset.x, body_offset.y + 2, 7, 8, PALETTE["deep"])
	_rect(image, body_offset.x - 7, body_offset.y - 3, 14, 3, PALETTE["amber"])
	_rect(image, body_offset.x + 5, body_offset.y - 2, 5, 2, PALETTE["gold"])
	_circle(image, body_offset.x, body_offset.y - 8, 7, body_color)
	_circle(image, body_offset.x - 4, body_offset.y - 13, 4, body_color)
	_circle(image, body_offset.x + 4, body_offset.y - 13, 4, body_color)
	_circle(image, body_offset.x - 4, body_offset.y - 13, 2, PALETTE["deep"])
	_circle(image, body_offset.x + 4, body_offset.y - 13, 2, PALETTE["deep"])
	_ellipse(image, body_offset.x + 4, body_offset.y - 6, 5, 3, PALETTE["cream"])
	_rect(image, body_offset.x + 7, body_offset.y - 7, 2, 2, PALETTE["void"])
	_circle(image, body_offset.x + 8, body_offset.y - 7, 1, PALETTE["void"])
	_circle(image, body_offset.x + 10, body_offset.y - 7, 1, PALETTE["void"])
	_rect(image, body_offset.x - 1, body_offset.y - 10, 2, 2, PALETTE["gold"])
	_rect(image, body_offset.x + 3, body_offset.y - 10, 2, 2, PALETTE["gold"])
	if mode == &"hurt":
		_line(image, Vector2i(8, 10), Vector2i(14, 16), Color("ff8a8a"), 1)
		_line(image, Vector2i(14, 10), Vector2i(8, 16), Color("ff8a8a"), 1)
	if mode == &"dash":
		_line(image, Vector2i(0, 21), Vector2i(14, 21), Color(0.5, 0.95, 0.9, 0.45), 1)
		_line(image, Vector2i(0, 29), Vector2i(18, 29), Color(0.5, 0.95, 0.9, 0.3), 1)


func _generate_player() -> void:
	var modes := [
		{"name": "Idle", "mode": &"idle", "frames": 4},
		{"name": "Run", "mode": &"run", "frames": 6},
		{"name": "Hurt", "mode": &"hurt", "frames": 2},
		{"name": "Dash", "mode": &"dash", "frames": 4},
		{"name": "GameOver", "mode": &"game_over", "frames": 6},
	]
	for entry in modes:
		var count: int = int(entry["frames"])
		var sheet := _new_image(48 * count, 48)
		for frame in range(count):
			var image := _new_image(48, 48)
			_draw_fox_frame(image, frame, entry["mode"], count)
			if entry["mode"] == &"game_over":
				var fade := int(55.0 * float(frame) / float(maxi(1, count - 1)))
				for y in range(48):
					for x in range(48):
						var color := image.get_pixel(x, y)
						if color.a > 0.0:
							image.set_pixel(x, y, Color(color.r, color.g, color.b, 1.0 - float(fade) / 100.0))
			sheet.blit_rect(image, Rect2i(0, 0, 48, 48), Vector2i(frame * 48, 0))
		_save(sheet, "%s/FoxyV3%s.png" % [OUT_DIR, entry["name"]])


func _generate_crossbow() -> void:
	var image := _new_image(32, 16)
	_rect(image, 5, 7, 18, 3, PALETTE["deep"])
	_rect(image, 8, 5, 13, 7, PALETTE["stone"])
	_line(image, Vector2i(7, 2), Vector2i(7, 12), PALETTE["stone_light"], 2)
	_line(image, Vector2i(7, 2), Vector2i(15, 7), PALETTE["cream"], 1)
	_line(image, Vector2i(7, 12), Vector2i(15, 7), PALETTE["cream"], 1)
	_rect(image, 19, 6, 10, 2, PALETTE["gold"])
	_rect(image, 27, 5, 3, 4, PALETTE["amber"])
	_save(image, "%s/FoxyCrossbow.png" % OUT_DIR)


func _slime_spec(name: String, color: String, accent: String, feature: StringName) -> Dictionary:
	return {"name": name, "color": Color(color), "accent": Color(accent), "feature": feature}


func _generate_slimes() -> void:
	var specs := [
		_slime_spec("SlimeBasic", "639b58", "a9d675", &"leaf"),
		_slime_spec("SlimeSwift", "58b7c7", "c4fbff", &"swift"),
		_slime_spec("SlimeSpitter", "8c5fa6", "e0a1ff", &"spitter"),
		_slime_spec("SlimeSplitter", "cf7747", "ffc16d", &"splitter"),
		_slime_spec("SlimeArmored", "687174", "b0b9b2", &"armored"),
		_slime_spec("SlimeMini", "c8864e", "f4c276", &"mini"),
		_slime_spec("SlimeShield", "4b9c8e", "d6fff3", &"shield"),
		_slime_spec("SlimeBomber", "a44d46", "ffb46b", &"bomber"),
		_slime_spec("SlimeBurrower", "715641", "bce1d3", &"burrower"),
		_slime_spec("SlimeHealer", "7caa67", "fff0b8", &"healer"),
		_slime_spec("FungusSlime", "8ba64b", "d8f68a", &"fungus"),
		_slime_spec("TreasureSlime", "c89238", "ffe08a", &"treasure"),
	]
	for spec in specs:
		var sheet := _new_image(48 * 8, 48)
		for frame in range(8):
			var image := _new_image(48, 48)
			_draw_slime(image, spec, frame)
			sheet.blit_rect(image, Rect2i(0, 0, 48, 48), Vector2i(frame * 48, 0))
		_save(sheet, "%s/%s.png" % [OUT_DIR, spec["name"]])


func _draw_slime(image: Image, spec: Dictionary, frame: int) -> void:
	var phase := TAU * float(frame) / 8.0
	var bob := int(round(sin(phase)))
	var wobble := int(round(cos(phase) * 2.0))
	var feature: StringName = spec["feature"]
	var body_color: Color = spec["color"]
	var accent: Color = spec["accent"]
	var center := Vector2i(24, 31 + bob)
	_ellipse(image, 24, 41, 13, 3, Color(0.02, 0.03, 0.035, 0.45))
	_ellipse(image, center.x, center.y, 14 + wobble, 11 - wobble / 2, PALETTE["void"])
	_ellipse(image, center.x, center.y - 1, 12 + wobble, 9 - wobble / 2, body_color)
	_ellipse(image, center.x - 4, center.y - 5, 4, 3, Color(accent, 0.72))
	_circle(image, center.x + 4, center.y - 2, 2, PALETTE["void"])
	_circle(image, center.x + 7, center.y - 2, 2, PALETTE["void"])
	_circle(image, center.x + 5, center.y - 2, 1, PALETTE["cream"])
	_circle(image, center.x + 8, center.y - 2, 1, PALETTE["cream"])
	_rect(image, center.x + 2, center.y + 3, 4, 1, PALETTE["void"])
	match feature:
		&"leaf":
			_ellipse(image, center.x - 8, center.y - 9, 4, 2, accent)
			_line(image, Vector2i(center.x - 8, center.y - 7), Vector2i(center.x - 7, center.y - 13), PALETTE["deep"], 1)
		&"swift":
			_line(image, Vector2i(8, center.y - 3), Vector2i(17, center.y - 3), accent, 1)
			_line(image, Vector2i(5, center.y + 3), Vector2i(15, center.y + 3), accent, 1)
		&"spitter":
			_circle(image, center.x - 8, center.y + 2, 3, accent)
			_circle(image, center.x - 8, center.y + 2, 1, PALETTE["void"])
			_circle(image, center.x + 7, center.y + 8, 2, accent)
		&"splitter":
			_line(image, Vector2i(center.x - 7, center.y - 6), Vector2i(center.x - 2, center.y), accent, 1)
			_line(image, Vector2i(center.x - 2, center.y), Vector2i(center.x + 3, center.y + 5), accent, 1)
			_line(image, Vector2i(center.x - 2, center.y), Vector2i(center.x + 6, center.y - 7), accent, 1)
		&"armored":
			_rect(image, center.x - 10, center.y - 8, 18, 3, accent)
			_rect(image, center.x - 12, center.y - 4, 22, 2, PALETTE["stone"])
			_rect(image, center.x - 7, center.y + 4, 15, 2, PALETTE["stone"])
		&"mini":
			_circle(image, center.x - 5, center.y - 5, 2, accent)
		&"shield":
			_draw_arc(image, center.x, center.y - 1, 17, accent, 1)
		&"bomber":
			_line(image, Vector2i(center.x, center.y - 10), Vector2i(center.x + 5, center.y - 15), PALETTE["deep"], 2)
			_circle(image, center.x + 6, center.y - 15, 2, accent if frame % 2 == 0 else PALETTE["cream"])
		&"burrower":
			_rect(image, center.x - 8, center.y - 7, 7, 4, PALETTE["night"])
			_rect(image, center.x + 2, center.y - 7, 7, 4, PALETTE["night"])
			_rect(image, center.x - 6, center.y - 6, 3, 2, accent)
			_rect(image, center.x + 4, center.y - 6, 3, 2, accent)
		&"healer":
			_rect(image, center.x - 2, center.y - 12, 4, 10, accent)
			_rect(image, center.x - 6, center.y - 8, 12, 3, accent)
		&"fungus":
			_ellipse(image, center.x, center.y - 10, 11, 4, PALETTE["moss"])
			_circle(image, center.x - 5, center.y - 12, 2, accent)
			_circle(image, center.x + 4, center.y - 13, 2, accent)
			_circle(image, center.x, center.y - 15, 1, PALETTE["cream"])
			for dot in range(5):
				_circle(image, 7 + dot * 8, 12 + (dot % 2) * 4, 1, Color(accent, 0.55))
		&"treasure":
			_rect(image, center.x - 11, center.y - 4, 22, 11, PALETTE["deep"])
			_rect(image, center.x - 11, center.y - 8, 22, 7, spec["color"])
			_rect(image, center.x - 2, center.y - 2, 4, 5, PALETTE["gold"])
			_rect(image, center.x - 10, center.y - 7, 20, 1, accent)


func _draw_arc(image: Image, cx: int, cy: int, radius: int, color: Color, thickness: int) -> void:
	for step in range(48):
		var angle := TAU * float(step) / 48.0
		_circle(
			image,
			cx + int(round(cos(angle) * radius)),
			cy + int(round(sin(angle) * radius)),
			thickness,
			color
		)


func _generate_bosses() -> void:
	for variant in range(2):
		var sheet := _new_image(160 * 4, 160)
		for frame in range(4):
			var image := _new_image(160, 160)
			_draw_boss(image, variant, frame)
			sheet.blit_rect(image, Rect2i(0, 0, 160, 160), Vector2i(frame * 160, 0))
		_save(sheet, "%s/BossV3%s.png" % [OUT_DIR, "Maw" if variant == 0 else "Mother"])
	var mini_sheet := _new_image(128 * 4, 128)
	for frame in range(4):
		var mini := _new_image(128, 128)
		_draw_miniboss(mini, frame)
		mini_sheet.blit_rect(mini, Rect2i(0, 0, 128, 128), Vector2i(frame * 128, 0))
	_save(mini_sheet, "%s/RollerMiniboss.png" % OUT_DIR)


func _draw_boss(image: Image, variant: int, frame: int) -> void:
	var phase := TAU * float(frame) / 4.0
	var pulse := int(round(sin(phase) * 3.0))
	var body := Color("6b2a44") if variant == 0 else Color("5b3b71")
	var accent := Color("ff7d78") if variant == 0 else Color("d697ff")
	_ellipse(image, 80, 137, 55, 8, Color(0.01, 0.02, 0.02, 0.55))
	_ellipse(image, 80, 91, 58 + pulse, 49 - pulse / 2, PALETTE["void"])
	_ellipse(image, 80, 88, 53 + pulse, 45 - pulse / 2, body)
	_ellipse(image, 59, 66, 20, 14, Color(accent, 0.45))
	for eye_x in [55, 103]:
		_circle(image, eye_x, 66, 10, PALETTE["cream"])
		_circle(image, eye_x + (2 if variant == 1 else 0), 67, 5, PALETTE["void"])
		_circle(image, eye_x - 1, 64, 2, PALETTE["gold"])
	if variant == 0:
		_ellipse(image, 79, 103, 31, 17, PALETTE["void"])
		for tooth in range(6):
			_rect(image, 55 + tooth * 9, 92, 4, 8, PALETTE["cream"])
			_rect(image, 58 + tooth * 8, 111, 3, 7, PALETTE["cream"])
		_circle(image, 80, 106, 10, Color("b9465f"))
	else:
		for tentacle in range(5):
			var x := 48 + tentacle * 16
			_line(image, Vector2i(x, 115), Vector2i(x - 7 + tentacle * 3, 135), accent, 3)
			_circle(image, x - 7 + tentacle * 3, 138, 4, body)
		for spore in range(8):
			var angle := TAU * float(spore) / 8.0 + phase * 0.3
			_circle(image, 80 + int(cos(angle) * 67), 84 + int(sin(angle) * 54), 2, Color(accent, 0.7))
	_rect(image, 25, 52, 8, 9, accent)
	_rect(image, 128, 48, 7, 11, accent)


func _draw_miniboss(image: Image, frame: int) -> void:
	var phase := TAU * float(frame) / 4.0
	_ellipse(image, 64, 112, 35, 6, Color(0.02, 0.03, 0.03, 0.5))
	for spoke in range(8):
		var angle := phase + TAU * float(spoke) / 8.0
		var start := Vector2i(64 + int(cos(angle) * 31), 68 + int(sin(angle) * 31))
		var end := Vector2i(64 + int(cos(angle) * 45), 68 + int(sin(angle) * 45))
		_line(image, start, end, PALETTE["stone"], 3)
	_draw_arc(image, 64, 68, 41, PALETTE["void"], 5)
	_draw_arc(image, 64, 68, 36, Color("a86b49"), 4)
	_circle(image, 64, 68, 25, Color("6f9471"))
	_circle(image, 54, 61, 6, PALETTE["void"])
	_circle(image, 74, 61, 6, PALETTE["void"])
	_circle(image, 52, 59, 2, PALETTE["cream"])
	_circle(image, 72, 59, 2, PALETTE["cream"])
	_rect(image, 57, 76, 14, 3, PALETTE["void"])


func _generate_bullet() -> void:
	var image := _new_image(16, 16)
	_ellipse(image, 8, 8, 6, 3, Color(1.0, 0.72, 0.28, 0.26))
	_ellipse(image, 8, 8, 4, 2, PALETTE["gold"])
	_rect(image, 7, 7, 6, 2, PALETTE["cream"])
	_save(image, "%s/BulletV3.png" % OUT_DIR)


func _generate_map() -> void:
	var image := _new_image(1200, 720, Color("253b35"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261206
	for y in range(0, 720, 8):
		for x in range(0, 1200, 8):
			var shade := rng.randf_range(-0.018, 0.022)
			var tile := Color("2c4839") + Color(shade, shade, shade, 0.0)
			_rect(image, x, y, 8, 8, tile)
	for i in range(460):
		var x := rng.randi_range(8, 1191)
		var y := rng.randi_range(8, 711)
		_rect(image, x, y, rng.randi_range(1, 3), 2, PALETTE["grass"])
	_rect(image, 0, 270, 1200, 190, Color("5a4d38"))
	_rect(image, 445, 0, 310, 720, Color("514737"))
	for y in range(284, 448, 16):
		for x in range(0, 1200, 16):
			if rng.randf() > 0.3:
				_rect(image, x, y, 15, 1, Color(0.24, 0.20, 0.15, 0.35))
	_rect(image, 250, 185, 700, 350, Color("465158"))
	for y in range(190, 530, 24):
		for x in range(255, 945, 32):
			_rect(image, x, y, 29, 21, Color("58646b"))
			_rect(image, x + 2, y + 2, 25, 2, Color(0.42, 0.48, 0.47, 0.28))
			_rect(image, x + 2, y + 19, 25, 1, Color(0.12, 0.16, 0.17, 0.38))
	_rect(image, 238, 166, 724, 34, Color("303f45"))
	_rect(image, 238, 170, 724, 8, PALETTE["stone_light"])
	for x in [252, 402, 802, 930]:
		_rect(image, x, 115, 26, 90, Color("3e4b50"))
		_rect(image, x - 5, 112, 36, 8, PALETTE["stone_light"])
		_rect(image, x + 4, 202, 18, 15, Color("29373b"))
	# Moon altar, rubble and warm path lights keep the courtyard readable.
	_circle(image, 600, 375, 82, Color(0.12, 0.18, 0.19, 0.34))
	_draw_arc(image, 600, 375, 76, Color("738078"), 3)
	_draw_arc(image, 600, 375, 55, Color("a5aa8f"), 2)
	_draw_arc(image, 600, 375, 28, PALETTE["moon"], 2)
	_circle(image, 600, 375, 10, Color("263f43"))
	_circle(image, 598, 372, 4, PALETTE["cream"])
	for rubble in [
		Vector2i(302, 225), Vector2i(338, 488), Vector2i(746, 250),
		Vector2i(828, 468), Vector2i(420, 208), Vector2i(688, 504),
	]:
		_circle(image, rubble.x, rubble.y, 8, Color("3a474d"))
		_rect(image, rubble.x - 4, rubble.y - 7, 10, 5, Color("69736f"))
	for light_x in [360, 840]:
		_circle(image, light_x, 210, 20, Color(0.95, 0.65, 0.25, 0.08))
		_rect(image, light_x - 2, 190, 4, 26, Color("342f26"))
		_rect(image, light_x - 6, 183, 12, 10, Color("514535"))
		_circle(image, light_x, 188, 3, PALETTE["amber"])
	for moss_patch in range(32):
		var px := rng.randi_range(270, 930)
		var py := rng.randi_range(210, 520)
		_circle(image, px, py, rng.randi_range(2, 6), Color(0.19, 0.29, 0.20, 0.32))
	_ellipse(image, 900, 590, 230, 126, Color("1f3a3d"))
	_ellipse(image, 900, 584, 214, 110, PALETTE["water"])
	for i in range(24):
		var x := rng.randi_range(710, 1090)
		var y := rng.randi_range(500, 680)
		_line(image, Vector2i(x, y), Vector2i(x + rng.randi_range(8, 24), y), Color(0.45, 0.75, 0.72, 0.23), 1)
	for i in range(14):
		var x := rng.randi_range(740, 1060)
		var y := rng.randi_range(510, 660)
		_circle(image, x, y, rng.randi_range(3, 7), Color("4e7653"))
	for reed in range(22):
		var angle := TAU * float(reed) / 22.0
		var rx := 900 + int(cos(angle) * rng.randi_range(150, 215))
		var ry := 584 + int(sin(angle) * rng.randi_range(70, 104))
		_line(image, Vector2i(rx, ry), Vector2i(rx + rng.randi_range(-5, 5), ry - rng.randi_range(8, 18)), Color("497153"), 1)
	var trees := [
		Vector2i(60, 115), Vector2i(120, 80), Vector2i(195, 130), Vector2i(1020, 120),
		Vector2i(1090, 175), Vector2i(1150, 80), Vector2i(80, 545), Vector2i(160, 620),
		Vector2i(260, 660), Vector2i(1005, 300), Vector2i(1130, 380), Vector2i(310, 65),
	]
	for tree in trees:
		_draw_tree(image, tree, rng)
	for i in range(70):
		var x := rng.randi_range(20, 1180)
		var y := rng.randi_range(20, 700)
		_rect(image, x, y, rng.randi_range(1, 3), 1, Color(0.62, 0.83, 0.72, 0.28))
	for band in range(20):
		var alpha := 0.025 * float(20 - band)
		_rect(image, band * 3, band * 2, 1200 - band * 6, 2, Color(0.01, 0.02, 0.025, alpha))
		_rect(image, band * 3, 720 - band * 2 - 2, 1200 - band * 6, 2, Color(0.01, 0.02, 0.025, alpha))
	_save(image, "%s/TwilightHuntMap.png" % OUT_DIR)


func _draw_tree(image: Image, base: Vector2i, rng: RandomNumberGenerator) -> void:
	_rect(image, base.x - 5, base.y - 20, 10, 42, Color("3b3025"))
	_rect(image, base.x - 9, base.y + 18, 18, 5, Color(0.05, 0.07, 0.065, 0.55))
	for layer in range(4):
		var y := base.y - 66 + layer * 13
		var width := 34 - layer * 4
		_ellipse(image, base.x, y, width, 13, Color("18302a") if layer < 2 else Color("244338"))
	for i in range(10):
		var x := base.x + rng.randi_range(-25, 25)
		var y := base.y - rng.randi_range(35, 78)
		_circle(image, x, y, rng.randi_range(3, 8), Color("33543f"))
	_circle(image, base.x - 12, base.y - 66, 4, Color("527357"))


func _generate_icons() -> void:
	var ids := [
		"firepower", "rapid", "pierce", "thick_skin", "armor", "hunter_step", "dash",
		"magnet", "critical", "frost", "burn", "regen", "dash_impact", "shatter",
		"static_hunter", "ricochet", "thorns", "evolution_ice_lance", "evolution_flame_storm",
		"evolution_shockwave", "evolution_immortal", "evolution_moon_star", "evolution_moss_guard",
		"supply", "score_focus", "exp_focus",
	]
	for index in range(ids.size()):
		var image := _new_image(32, 32)
		var accent := PALETTE["gold"] if index < 17 else PALETTE["corrupt"]
		_rect(image, 2, 2, 28, 28, Color("172528"))
		_rect(image, 4, 4, 24, 24, Color("263a38"))
		_rect(image, 3, 3, 26, 1, accent)
		_rect(image, 3, 28, 26, 1, accent)
		var symbol := index % 7
		match symbol:
			0:
				_circle(image, 16, 16, 6, accent)
			1:
				_rect(image, 11, 9, 3, 14, accent)
				_rect(image, 15, 7, 3, 16, PALETTE["cream"])
			2:
				_line(image, Vector2i(8, 22), Vector2i(24, 10), accent, 2)
				_line(image, Vector2i(15, 24), Vector2i(25, 16), PALETTE["cream"], 1)
			3:
				_rect(image, 14, 8, 5, 16, accent)
				_rect(image, 9, 13, 15, 5, accent)
			4:
				_draw_arc(image, 16, 17, 8, accent, 1)
				_circle(image, 16, 17, 3, PALETTE["cream"])
			5:
				_rect(image, 8, 18, 16, 4, accent)
				_circle(image, 10, 20, 3, PALETTE["cream"])
			6:
				_line(image, Vector2i(16, 7), Vector2i(16, 25), PALETTE["cream"], 1)
				_line(image, Vector2i(8, 16), Vector2i(24, 16), PALETTE["cream"], 1)
				_circle(image, 16, 16, 5, accent)
		_save(image, "%s/icon_%s.png" % [OUT_DIR, ids[index]])
