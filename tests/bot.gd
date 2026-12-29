extends SceneTree
## Rauchtest: läuft die Welt ab, jagt Giant und Alpha, baut und zerlegt.
## godot --headless --fixed-fps 60 -s tests/bot.gd  (mit Fenster: -- --shots=<ordner>)

var shots := ""
var failed := false
var game

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	_run()

func _shot(name: String) -> void:
	if shots != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shots.path_join(name + ".png"))

func _check(what: String, value: bool) -> void:
	print("%s: %s" % [what, "ok" if value else "FEHLER"])
	failed = failed or not value

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

## Läuft durch das Tor in Richtung dir.
func _go(dir: String) -> void:
	# Trefferstopp läuft in Echtzeit, der Test schneller: erst abwarten.
	while Engine.time_scale < 1.0:
		await physics_frame
	await _frames(90)
	for g in game.gates:
		if g.dir == dir:
			game.player.position = g.pos
	await _frames(3)

func _fight() -> void:
	var frames := 0
	while frames < 60 * 300:
		var target = game.boss if game.boss and game.boss.state != "dead" else (game.critters[0] if game.critters else null)
		if not target:
			break
		var p: Player = game.player
		p.hp = p.max_hp
		game.using_pad = true
		var to: Vector3 = target.position - p.position
		var side: Vector2 = Vector2(to.x, to.z).rotated(game.CAM_YAW).normalized()
		for a in ["left", "right", "up", "down"]:
			Input.action_release(a)
		if to.length() > (3.6 * target.size if target is Boss else 1.8):
			Input.action_press("right" if side.x > 0 else "left", abs(side.x))
			Input.action_press("down" if side.y > 0 else "up", abs(side.y))
		if frames % 8 == 0:
			Input.action_press("heavy" if p.weapon == "blades" and p.meter >= 100.0 else "attack")
		elif frames % 8 == 4:
			Input.action_release("attack")
			Input.action_release("heavy")
		# Ohne Tore: die Arena-Ausgänge sollen den Kampf nicht beenden.
		game.gate_lock = 1.0
		await physics_frame
		frames += 1
		if frames == 400:
			await _shot("kampf")
	for a in ["left", "right", "up", "down", "attack", "heavy"]:
		Input.action_release(a)
	_check("Sieg", (not game.boss or game.boss.state == "dead") and game.critters.is_empty())

func _run() -> void:
	game = load("res://main.tscn").instantiate()
	var old_save := FileAccess.get_file_as_string("user://save2.json") if FileAccess.file_exists("user://save2.json") else ""
	DirAccess.remove_absolute("user://save2.json")
	root.add_child(game)
	await _frames(10)
	await _shot("zuhause")
	_check("Start zuhause", game.room_id == "home" and game.boss == null)
	game.giant.step = 1
	await _go("n")
	_check("Rudel ohne Giant", game.critters.size() >= 3 and game.boss == null)
	await _frames(90)
	await _shot("rudel")
	await _fight()
	await _go("s")
	game.giant.step = 0
	await _go("n")
	_check("Schrottfeld mit Giant", game.room_id == "field" and game.boss.variant == "giant")
	game.boss.hp -= 100.0
	var hp: float = game.boss.hp
	await _go("s")
	await _go("n")
	_check("Giant behält Schaden", is_equal_approx(game.boss.hp, hp))
	await _fight()
	_check("Teile als Material", game.save.materials.get("Alpha-Kern", 0) == 1)
	var spot: String = game.nest_spot
	await _frames(90)
	var path := {"basin": ["w"], "grove": ["e"], "crater": ["e", "n"]}
	game.boss = null if not is_instance_valid(game.boss) else game.boss
	for dir in path[spot]:
		await _go(dir)
	_check("Am Nestplatz", game.room_id == spot)
	await _shot("nestplatz")
	await _go("nest")
	_check("Im Nest", game.nest_depth == 0)
	for depth in 3:
		await _shot("nest%d" % depth)
		await _fight()
		if depth < 2:
			await _go(game.room.next)
			_check("Nest Tiefe %d" % (depth + 2), game.nest_depth == depth + 1)
	await _go(game.room.back)
	_check("Zurück aus Tiefe 3", game.nest_depth == 1)
	game.save.materials = {"Schrott": 30, "Sägeblatt": 1, "Alpha-Servo": 3, "Rammschild-Segment": 2, "Alpha-Kern": 1}
	game.new_trip()
	await _frames(5)
	game.open_home()
	game._craft("saw")
	game._craft("servo")
	game._toggle("saw")
	game._toggle("servo")
	_check("Kombi entdeckt", "chainsaw" in game.save.found and "chainsaw" in game.player.combos)
	await _frames(5)
	await _shot("werkbank")
	var credits: int = game.save.credits
	game._dismantle("saw")
	_check("Zerlegen gibt alles zurück", game.save.materials["Sägeblatt"] == 1 and game.save.credits == credits - 10)
	game._swap_weapon()
	game.close_home()
	_check("Hammer ausgerüstet", game.player.weapon == "hammer")
	game.giant.step = 0
	await _go("n")
	await _fight()
	game.new_trip()
	game.giant.step = 0
	await _go("n")
	game.player.position = Vector3(4, 0, 4)
	Input.action_press("heavy")
	await _frames(130)
	_check("Hammer voll geladen", game.player.charge_level() == 3 and game.player.charge_label.visible)
	await _shot("laden")
	Input.action_release("heavy")
	await _frames(60)
	# Alpha-Dorn muss erreichbar sein: von vorn, nachdem der Kopf gebrochen ist.
	var alpha := Boss.new()
	alpha.game = game
	alpha.variant = "alpha"
	game.world.add_child(alpha)
	alpha.set_physics_process(false)
	alpha._break("head", true)
	var front := Vector3(0, 0, 4.5)
	alpha.take_hit(front, Vector3(0, 0, -1), 2.8, 120.0, 40.0, 1.0, 0.0, "hammer")
	_check("Alpha-Dorn treffbar", alpha.parts.spike.hp < 450.0)
	alpha.queue_free()
	_check("Log hat Einträge", GameLog.export_text().contains("kombi_entdeckt"))
	if old_save == "":
		DirAccess.remove_absolute("user://save2.json")
	else:
		FileAccess.open("user://save2.json", FileAccess.WRITE).store_string(old_save)
	quit(1 if failed else 0)
