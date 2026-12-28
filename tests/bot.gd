extends SceneTree
## Rauchtest: ein Bot jagt mit beiden Waffen. godot --headless -s tests/bot.gd
## Mit Fenster und --shots=<ordner> werden Screenshots gespeichert.

var shots := ""

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	_run()

func _shot(name: String) -> void:
	if shots != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shots.path_join(name + ".png"))

func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	var before: Dictionary = game.save.duplicate(true)
	await _frames(10)
	await _shot("lager")
	var failed := false
	for weapon in ["blades", "hammer"]:
		game.start_hunt(weapon)
		var frames := 0
		var seen := {}
		var held := 0
		while not game.over and frames < 60 * 240:
			var p: Player = game.player
			var b: Boss = game.boss
			p.hp = Player.MAX_HP  # unsterblich: geprüft wird die Technik
			game.using_pad = true
			var to: Vector3 = b.position - p.position
			var side: Vector2 = Vector2(to.x, to.z).rotated(game.CAM_YAW).normalized()
			for a in ["left", "right", "up", "down"]:
				Input.action_release(a)
			if to.length() > 3.6:
				Input.action_press("right" if side.x > 0 else "left", abs(side.x))
				Input.action_press("down" if side.y > 0 else "up", abs(side.y))
			if weapon == "hammer" and (frames / 300) % 2 == 0:
				held += 1
				if held % 130 < 115:
					Input.action_press("heavy")
				else:
					Input.action_release("heavy")
			else:
				Input.action_release("heavy")
				var button := "heavy" if p.meter >= 100.0 else "attack"
				if frames % 8 == 0:
					Input.action_press(button)
				elif frames % 8 == 4:
					Input.action_release("attack")
					Input.action_release("heavy")
			if frames % 900 == 450:
				Input.action_press("module")
			elif frames % 900 == 455:
				Input.action_release("module")
			seen[b.attack] = true
			await physics_frame
			frames += 1
			if shots != "" and frames in [200, 620, 1100]:
				await _shot("%s_%d" % [weapon, frames])
		var won: bool = game.boss.hp <= 0.0
		var broken: Array = game.boss.parts.keys().filter(func(id): return game.boss.broken(id))
		print("%s: won=%s t=%.0fs hp=%.0f broken=%s attacks=%s" % [weapon, won, game.hunt_time, game.boss.hp, broken, seen.keys()])
		failed = failed or not won
		await _frames(150)
		await _shot(weapon + "_ende")
	# Jeder Angriff einmal erzwungen, damit kein Zweig ungetestet bleibt.
	game.start_hunt("blades")
	for id in ["slam", "bite", "tail", "charge", "beam", "mortar"]:
		game.boss.begin_attack(id)
		await _frames(40)
		await _shot("angriff_" + id)
		await _frames(200)
	game.use_touch = true
	game.start_hunt("hammer")
	await _frames(60)
	await _shot("touch")
	game.show_camp()
	game.save = before
	game._store_save()
	await _frames(5)
	quit(1 if failed else 0)

func _frames(n: int) -> void:
	for i in n:
		await physics_frame
