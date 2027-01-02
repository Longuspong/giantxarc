extends SceneTree
## Rauchtest in unabhängigen Teilen: welt, jagd, nest, basis, zwei, waffen, kampf, pruefstand, marder, schmiede, kombos. Alle zusammen: tests/run.sh
## godot --headless --fixed-fps 60 -s tests/bot.gd -- --part=welt [--shots=<ordner>]
## Eigenes XDG_DATA_HOME verwenden: der Test löscht den Spielstand.

var shots := ""
var part := "welt"
var failed := false
var game
var max_step := 0.0       # größter Sprung von Spieler oder Kamera je Bild
var last_pos := Vector3.ZERO
var last_cam := Vector3.ZERO

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	_run()

func _shot(name: String) -> void:
	if shots == "":
		return
	# Nur für Bilder zeichnen (braucht --fixed-fps); spart Zeit ohne Grafikkarte.
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(shots.path_join(name + ".png"))
	RenderingServer.render_loop_enabled = false

func _check(what: String, value: bool) -> void:
	print("%s: %s" % [what, "ok" if value else "FEHLER"])
	failed = failed or not value

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _release() -> void:
	for a in ["left", "right", "up", "down", "attack", "heavy", "skill", "dodge"]:
		Input.action_release(a)

func _steer(goal: Vector3) -> float:
	var to: Vector3 = Kit.flat(goal - game.player.position)
	var side: Vector2 = Vector2(to.x, to.z).rotated(game.CAM_YAW).normalized()
	for a in ["left", "right", "up", "down"]:
		Input.action_release(a)
	Input.action_press("right" if side.x > 0 else "left", abs(side.x))
	Input.action_press("down" if side.y > 0 else "up", abs(side.y))
	return to.length()

func _walk(goal: Vector3, near := 1.0) -> bool:
	var frames := 0
	last_pos = game.player.position
	last_cam = game.cam_focus
	while _steer(goal) > near:
		game.player.hp = game.player.max_hp
		await physics_frame
		max_step = max(max_step, game.player.position.distance_to(last_pos), game.cam_focus.distance_to(last_cam))
		last_pos = game.player.position
		last_cam = game.cam_focus
		frames += 1
		if frames > 60 * 25:
			_release()
			print("  hängt bei ", game.player.position, " Ziel ", goal)
			return false
	_release()
	return true

## Zu Fuß durch den Gang in den Nachbarraum.
func _go(to: Room, shot := "") -> bool:
	var from: Room = game.room
	for l in from.links:
		if from.other(l) != to:
			continue
		var pts: PackedVector2Array = l.pts.duplicate()
		if l.b == from:
			pts.reverse()
		for i in pts.size():
			if not await _walk(Vector3(pts[i].x, 0, pts[i].y), 1.2):
				return false
			if i == 7 and shot != "":
				await _shot(shot)
		await _walk(to.center + (Vector3(pts[-1].x, 0, pts[-1].y) - to.center) * 0.8, 1.2)
	return game.room == to

func _wait_travel() -> void:
	var frames := 0
	while game.travelling and frames < 600:
		await physics_frame
		frames += 1

func _fight() -> void:
	var frames := 0
	while frames < 60 * 300:
		var here: Array = game.critters.filter(func(c): return c.room == game.room)
		var target = game.boss if game.boss and game.boss.state != "dead" and game.boss.room == game.room else (here[0] if here else null)
		if not target:
			break
		var p: Player = game.player
		p.hp = p.max_hp
		game.using_pad = true
		var dist := _steer(target.position)
		if dist <= (3.6 * target.size if target is Boss else 1.8):
			for a in ["left", "right", "up", "down"]:
				Input.action_release(a)
		if frames % 8 == 0 and dist < 6.0:  # sonst schlägt er nur in die Luft
			Input.action_press("skill" if p.skill_ready() and p.drawn else ("heavy" if p.weapon == "sword" and frames % 64 > 24 else "attack"))
		elif frames % 8 == 4:
			Input.action_release("attack")
			Input.action_release("heavy")
			Input.action_release("skill")
		await physics_frame
		frames += 1
		if not is_instance_valid(target):
			continue
		if shots != "" and target is Boss and target.open_hits == 6:
			await _shot("offene_stelle")
		if frames == 500 and target is Boss:
			await _shot("kampf")
	_release()
	while Engine.time_scale < 1.0:
		await physics_frame
	_check("Sieg", frames < 60 * 300)

func _set_giant(id: String) -> void:
	var g: Dictionary = game.world.giants.rammbock
	g.step = Giants.DEFS.rammbock.route.find(id)
	g.timer = 9999.0
	game.world._draw_tracks("rammbock")
	# Der Gast hat eigene Testteile.
	game.world.giants.marder.dead = 9999.0
	game.world._draw_tracks("marder")

## Unbewegter Giant zum Draufhauen.
func _dummy(id := "rammbock", alpha := false) -> Boss:
	var b := Boss.new()
	b.game = game
	b.room = game.room
	b.id = id
	b.alpha = alpha
	game.world.add_child(b)
	game.world.bosses.append(b)
	b.set_physics_process(false)
	return b

func _drop(b: Boss) -> void:
	b.clear_telegraphs()
	game.world.bosses.erase(b)
	b.queue_free()

## Ein Schlag, wie ihn Player._make_hit() liefert.
func _hit(damage: float, mix: Dictionary, more := {}) -> Dictionary:
	return {"damage": damage, "mix": mix, "crit": false, "part": {}, "stagger": 0.0, "reach": 3.0, "arc": 120, "element": "titan"}.merged(more, true)

## Treffer mit einem Standardschlag, bis das Teil ab ist.
func _hits_to_break(mix: Dictionary, part: String, from: Vector3) -> int:
	var b := _dummy()
	b.position = Vector3.ZERO
	b.hp = 1e9
	var hits := 0
	while not b.broken(part) and hits < 500:
		b.take_hit(from, -from.normalized(), _hit(60.0, mix, {"arc": 60}))
		hits += 1
	_drop(b)
	return hits

func _press(key: String, frames := 2) -> void:
	Input.action_press(key)
	await _frames(frames)
	Input.action_release(key)

## Wartet, bis die Figur wieder frei ist.
func _ready_again(limit := 120) -> void:
	for i in limit:
		if game.player.state == "idle" and Engine.time_scale == 1.0:
			return
		await physics_frame

func _run() -> void:
	DirAccess.remove_absolute("user://save2.json")
	var t0 := Time.get_ticks_msec()
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	print("Weltaufbau: %d ms" % (Time.get_ticks_msec() - t0))
	if shots != "":
		RenderingServer.render_loop_enabled = false
	var w: World = game.world
	game.save.tutorial = part != "schmiede"
	await _frames(60)
	match part:
		"welt": await _part_welt(w)
		"jagd": await _part_jagd(w)
		"nest": await _part_nest(w)
		"basis": await _part_basis(w)
		"zwei": await _part_zwei(w)
		"waffen": await _part_waffen(w)
		"kampf": await _part_kampf(w)
		"pruefstand": await _part_pruefstand(w)
		"marder": await _part_marder(w)
		"schmiede": await _part_schmiede(w)
		"kombos": await _part_kombos(w)
	print("Teil %s: %s" % [part, "FEHLER" if failed else "bestanden"])
	quit(1 if failed else 0)

func _part_welt(w: World) -> void:
	await _shot("zuhause")
	if shots != "":
		game.cam.size = 190.0
		game.cam_focus = Room.to_world(Vector2(12, 92))
		game.set_process(false)
		game._move_camera()
		await _shot("uebersicht")
		game.set_process(true)
		game.cam.size = 15.0
		game.snap_camera()
	_check("Start zuhause", game.room.id == "home" and game.boss == null)
	# Rundgang: jeder Raum zu Fuß, ohne Sprung.
	_set_giant("pipes")
	_check("Zuhause -> Schrottfeld", await _go(w.rooms.field, "gang_field"))
	await _shot("raum_field")
	_check("Rudel ohne Giant", game.critters.size() >= 3 and game.boss == null)
	await _fight()
	_check("Raum geleert", w.rooms.field.cleared)
	_check("-> Nadelhain", await _go(w.rooms.grove, "gang_grove"))
	await _shot("raum_grove")
	_check("-> Kraterrand", await _go(w.rooms.crater, "gang_crater"))
	await _shot("raum_crater")
	_check("-> Frachterwrack", await _go(w.rooms.wreck, "gang_wreck"))
	await _shot("raum_wreck")
	_check("-> zurück Kraterrand", await _go(w.rooms.crater))
	_check("Giant streift ahnungslos", game.boss == null or game.boss.state == "roam")
	_check("-> Röhrenwerk", await _go(w.rooms.pipes, "gang_pipes"))
	await _shot("raum_pipes")
	_check("Giant hier", game.boss != null and game.boss.room == w.rooms.pipes)
	_check("-> Kühlbecken", await _go(w.rooms.basin, "gang_basin"))
	await _shot("raum_basin")
	_check("-> Schrottfeld", await _go(w.rooms.field))
	_check("Keine Sprünge (max %.2f m je Bild)" % max_step, max_step < 0.6)
	_check("Alle Orte entdeckt", game.save.visited.size() == 7)

func _part_jagd(w: World) -> void:
	_set_giant("grove")
	await _go(w.rooms.field)
	# Giant: Schaden bleibt, wenn man flieht und wiederkommt.
	_set_giant("grove")
	await _go(w.rooms.grove)
	game.boss.hp -= 100.0
	var hp: float = game.boss.hp
	await _go(w.rooms.field)
	await _walk(w.rooms.field.mouth(w.rooms.home))
	await _frames(120)
	_check("Giant schläft außer Sicht", game.boss == null)
	await _go(w.rooms.grove)
	_check("Giant behält Schaden", game.boss != null and is_equal_approx(game.boss.hp, hp))
	await _fight()
	_check("Teile als Material", game.save.materials.get("Titan-Systemkern", 0) == 1)

func _part_nest(w: World) -> void:
	_set_giant("pipes")
	await _go(w.rooms.field)
	await _go(w.rooms.grove)
	w._clear_nest()
	w._place_nest("grove")
	await _shot("nestplatz_fern")
	await _walk(w.rooms.grove.nest_pos + Kit.flat(w.rooms.grove.center - w.rooms.grove.nest_pos).normalized() * 4.0)
	await _shot("nestplatz")
	await _walk(w.rooms.grove.nest_pos, 1.6)
	await _frames(15)
	await _shot("blende")
	while not w.in_nest():
		await physics_frame
	await _frames(8)
	await _shot("blende_auf")
	await _wait_travel()
	_check("Im Nest", w.in_nest() and w.depth() == 0)
	var way_out: Dictionary = w.portals[-1]
	await _shot("ankunft")
	await _walk(way_out.pos, 1.0)
	await _frames(20)
	_check("Ankunft: Aufstieg greift nicht sofort", w.in_nest() and not game.travelling and not way_out.beam[0].visible)
	await _walk(w.nest_rooms[0].center)
	await _frames(2)
	_check("Aufstieg später offen", way_out.armed and way_out.beam[0].visible)
	max_step = 0.0
	for d in 3:
		await _shot("nest%d" % d)
		await _fight()
		if d < 2:
			_check("Nest Tiefe %d" % (d + 2), await _go(w.nest_rooms[d + 1], "nestgang%d" % d))
	_check("Keine Sprünge im Nest (max %.2f)" % max_step, max_step < 0.6)
	var lift: Dictionary = w.portals[-1]
	await _walk(lift.pos + Kit.flat(game.player.position - lift.pos).normalized() * 4.0)
	await _frames(5)
	await _shot("aufstieg")
	await _walk(lift.pos, 1.3)
	await _frames(5)
	await _wait_travel()
	_check("Aufstieg endet am Nesteingang", game.room == w.rooms.grove and game.player.position.distance_to(w.rooms.grove.nest_pos) < 5.0)
	await _frames(120)
	_check("Kein Zurückfallen ins Nest", game.room == w.rooms.grove and not game.travelling)
	await _walk(w.rooms.grove.center)
	await _walk(w.rooms.grove.nest_pos, 1.6)
	await _frames(30)
	_check("Geräumtes Nest bleibt zu", not w.in_nest())
	w.nest_timer = 0.1
	await _go(w.rooms.field)
	await _go(w.rooms.home)
	await _frames(60)
	_check("Neues Nest woanders", w.nest_spot != "grove" and w.nest_state == "open")
	_check("Zuhause erholt", game.player.repairs == 3)

func _part_basis(w: World) -> void:
	# Werkbank.
	game.save.materials = {"Schrott": 30, "Sägeblatt": 1, "Alpha-Servo": 3, "Rammschild-Segment": 2, "Titan-Systemkern": 1}
	game.travel_home()
	await _wait_travel()
	game.open_home()
	game._craft("saw")
	game._craft("servo")
	game._toggle("saw")
	game._toggle("servo")
	await _shot("werkbank")
	_check("Kombi entdeckt", "chainsaw" in game.save.found and game.player.stats.rip == 4)
	var credits: int = game.save.credits
	game._dismantle("saw")
	game._pick_weapon("sword")
	await _shot("werkbank_schwert")
	_check("Zerlegen gibt alles zurück", game.save.materials["Sägeblatt"] == 1 and game.save.credits == credits - 10)
	game._pick_weapon("hammer")
	game.close_home()
	_check("Hammer ausgerüstet", game.player.weapon == "hammer")
	game._accept_order("ram")
	game.close_home()
	_set_giant("field")
	await _go(w.rooms.field)
	await _shot("auftrag")
	await _press("holster")
	await _frames(40)
	Input.action_press("heavy")
	await _frames(130)
	await _shot("geladen")
	_check("Hammer voll geladen", game.player.charge_level() == 3 and game.player.charge_label.visible)
	Input.action_release("heavy")
	await _fight()

	# Der Giant kommt durch den Gang, wenn man in seinem nächsten Raum wartet.
	game.new_trip()
	_set_giant("basin")
	await _go(w.rooms.field)
	await _walk(w.rooms.field.mouth(w.rooms.grove), 2.0)
	await _frames(60)
	w.giants.rammbock.timer = 0.1
	await _frames(30)
	_check("Giant wandert herein", game.boss != null and game.boss.room == w.rooms.field)

	# Alpha-Dorn muss erreichbar sein: von vorn, nachdem der Kopf gebrochen ist.
	var alpha := Boss.new()
	alpha.game = game
	alpha.room = w.rooms.field
	alpha.alpha = true
	w.add_child(alpha)
	alpha.set_physics_process(false)
	alpha._break("head", true)
	alpha.take_hit(Vector3(0, 0, 4.5), Vector3(0, 0, -1), _hit(40.0, Weapons.BREAK))
	_check("Alpha-Dorn treffbar", alpha.parts.spike.hp < alpha.parts.spike.full)
	alpha.queue_free()
	# Die falsche Schadensart schafft es auch, braucht aber viel länger.
	var ram := [_hits_to_break(Weapons.SLASH, "head", Vector3(0, 0, 5)), _hits_to_break(Weapons.BREAK, "head", Vector3(0, 0, 5))]
	var tail := [_hits_to_break(Weapons.SLASH, "tail", Vector3(0, 0, -5)), _hits_to_break(Weapons.BREAK, "tail", Vector3(0, 0, -5))]
	print("  Treffer Rammschild Schnitt/Bruch %s, Schwanzsäge %s" % [ram, tail])
	_check("Bruch bricht, Schnitt trennt", ram[0] > ram[1] * 2 and ram[0] < 500 and tail[1] > tail[0] * 2 and tail[1] < 500)

	# Auftrag mit Etappen: falsche Ereignisse zählen nicht, die Reihenfolge gilt.
	Orders.DEFS["test"] = {"name": "Test", "credits": 5, "steps": [
		{"text": "Teile", "event": "part", "match": {"giant": "rammbock", "part": "tail"}, "count": 2},
		{"text": "Alpha", "event": "kill", "match": {"giant": "rammbock", "alpha": true}, "count": 1}]}
	game.order = Orders.begin("test")
	var purse: int = game.save.credits
	game.order_event("kill", {"giant": "rammbock", "alpha": true})
	game.order_event("part", {"giant": "rammbock", "alpha": false, "part": "head"})
	_check("Auftrag: Falsches zählt nicht", game.order.step == 0 and game.order.count == 0)
	for i in 2:
		game.order_event("part", {"giant": "rammbock", "alpha": false, "part": "tail"})
	game.order_event("kill", {"giant": "rammbock", "alpha": false})
	_check("Auftrag: zweite Etappe", game.order.get("step", -1) == 1)
	game.order_event("kill", {"giant": "rammbock", "alpha": true})
	_check("Auftrag: erfüllt", game.order.is_empty() and game.save.credits == purse + 5)
	Orders.DEFS.erase("test")
	_check("Log hat Einträge", GameLog.export_text().contains("kombi_entdeckt"))
	GameLog.clear({"waffe": "sword"})
	_check("Log löschen: nur noch eine Startzeile", GameLog.export_text().count("\n") == 2 and GameLog.export_text().contains('"neu":true'))

## Zwei Giants wandern lange durch dieselbe Welt, ohne sich je einen Raum zu teilen.
func _part_zwei(w: World) -> void:
	_check("Beide Giants unterwegs", w.giants.size() == 2)
	var shared := 0
	var moves := {"rammbock": 0, "marder": 0}
	var last: Dictionary = w.whereabouts()
	for i in 4000:
		w._update_giants(0.5, game.cam_focus)
		var now: Dictionary = w.whereabouts()
		if now.rammbock == now.marder:
			shared += 1
		for id in now:
			if now[id] != last[id]:
				moves[id] += 1
		last = now
	print("  Raumwechsel ", moves)
	_check("Nie im selben Raum", shared == 0)
	_check("Beide wandern weiter", moves.rammbock > 10 and moves.marder > 10)

	# Beide lebendig nebeneinander: Anzeige folgt dem, der kämpft; Tod des einen lässt den anderen.
	w.giants.rammbock.merge({"step": 0, "timer": 9999.0}, true)  # Schrottfeld
	w.giants.marder.merge({"step": Giants.DEFS.marder.route.find("grove"), "timer": 9999.0}, true)      # Nadelhain
	await _go(w.rooms.field)
	# Mitte des Gangs: auch mit Kampfkamera sind beide Räume nah genug, um wach zu sein.
	await _walk(w.rooms.field.mouth(w.rooms.grove), 1.2)
	for l in w.rooms.field.links:
		if w.rooms.field.other(l) == w.rooms.grove:
			for q in w.rooms.field.half(l):
				await _walk(Vector3(q.x, 0, q.y), 1.0)
	await _frames(30)
	_check("Zwei Giants gleichzeitig belebt", w.bosses.size() == 2)
	var ram: Boss = w.bosses.filter(func(b): return b.id == "rammbock")[0]
	ram.notice()
	_check("Anzeige zeigt den Kämpfenden", game.boss == ram)
	ram.take_hit(ram.position, Vector3(0, 0, 1), _hit(99999.0, Weapons.CORE, {"arc": 360}))
	_check("Nur einer fällt", w.giants.rammbock.dead > 0.0 and w.giants.marder.dead <= 0.0)
	await _frames(60 * 10)
	_check("Wrack verschwindet, Gast bleibt", w.bosses.size() == 1 and w.bosses[0].id == "marder")

## Schlagfolgen, Abbrechen, Dash, Rolle, Haltungen, Waffe ziehen und wegstecken.
func _part_waffen(w: World) -> void:
	_set_giant("pipes")
	await _go(w.rooms.field)
	await _fight()
	await _walk(w.rooms.field.center, 1.0)
	await _ready_again()
	var p: Player = game.player
	_check("Der erste Schlag zieht die Waffe", p.drawn)

	# Kritisch: nur Waffen mit Grundchance, genau doppelter Schaden.
	_check("Nur Doppelklingen haben Grundchance", Weapons.DEFS.blades.crit > 0.0 and Weapons.DEFS.sword.crit == 0.0 and Weapons.DEFS.hammer.crit == 0.0)
	var share := [0, 0]
	for i in 8000:
		p.overdrive = 1e6 if i % 2 else 0.0
		share[i % 2] += int(p._make_hit(Weapons.LIGHT.blades[0]).crit)
	p.overdrive = 0.0
	_check("Krit etwa jeder 5. Treffer, überladen jeder 2. %s" % [share], absf(share[0] / 4000.0 - 0.2) < 0.03 and absf(share[1] / 4000.0 - 0.5) < 0.04)

	# Wegstecken: gehalten nach dem Ausweichen, dann rennen; der Knopf zieht wieder.
	game._pick_weapon("blades")
	game.close_home()
	p = game.player
	p.drawn = true
	game.using_pad = true
	_steer(p.position + Vector3(0, 0, -50))
	Input.action_press("dodge")
	await _frames(20)
	_check("Ausweichen sofort beim Drücken", p.hits == 0 and p.stamina < 100.0)
	await _frames(70)
	_check("Halten steckt die Waffe weg und rennt", not p.drawn and p.sprinting)
	var at := p.position
	await _frames(30)
	var fast: float = p.position.distance_to(at) / 0.5
	_release()
	await _frames(20)
	await _shot("weggesteckt")
	await _press("heavy")
	_check("Weggesteckt kein schwerer Schlag", p.state == "idle")
	await _press("holster")
	await _frames(40)
	_check("Der kleine Knopf zieht die Waffe", p.drawn and p.state == "idle")
	_steer(p.position + Vector3(0, 0, 50))
	at = p.position
	await _frames(30)
	var slow: float = p.position.distance_to(at) / 0.5
	_release()
	_check("Gezogen langsamer (%.1f statt %.1f m/s)" % [slow, fast], slow < 6.6 and fast > 9.0)

	# Schnitt-Dash: durch den Gegner hindurch, Schnittschaden, der zweite ist frei, kein dritter.
	game.using_pad = false
	p.position = w.rooms.field.center + Vector3(0, 0, 3.4)
	p.facing = Vector3(0, 0, -1)
	p.stamina = 100.0
	var target := _dummy()
	target.position = w.rooms.field.center
	target.rotation.y = 0.0
	await _press("dodge")
	await _frames(4)
	await _shot("dash")
	_check("Dash schützt nicht", p.invuln <= 0.0)
	await _frames(24)
	_check("Dash trifft einmal und geht hindurch", target.hits == 1 and p.position.z < target.position.z and p.dash_free > 0.0)
	_check("Dash trennt: Schwanzsäge getroffen", target.parts.tail.hp < target.parts.tail.full)
	var energy := p.stamina
	p.dodge_dir = Vector3.ZERO
	p.facing = Vector3(0, 0, 1)
	await _press("dodge")
	await _frames(2)
	_check("Zweiter Dash ist kostenlos", p.stamina >= energy and p.dodge.length == Weapons.DODGE.blades.length)
	await _frames(30)
	_check("Zweiter Dash trifft, danach kein freier mehr", target.hits == 2 and p.dash_free <= 0.0)
	# Aus dem Dash in den Drehangriff, jeder Klingenschlag ist abbrechbar.
	p.stamina = 100.0
	await _press("dodge")
	await _press("attack")
	for i in 40:
		if p.state == "attack":
			break
		await physics_frame
	_check("Dash, leicht = Drehangriff", p.attack.get("pose", "") == "twirl")
	await _press("dodge")
	_check("Klingen brechen jederzeit ab", p.state == "dodge")
	_drop(target)
	await _ready_again()

	# Schwert: Folgen, Abbrechen nur bei leichten Schlägen, Rolle mit Anschluss.
	game._pick_weapon("sword")
	game.close_home()
	p = game.player
	p.drawn = true
	p.position = w.rooms.field.center
	target = _dummy()
	target.position = p.position + Vector3(0, 0, 4.0)
	game.using_pad = true
	var run := func(keys: Array) -> Array:
		await _ready_again()
		p.combo_window = 0.0
		var poses := []
		for key in keys:
			var before: int = p.chain
			Input.action_press(key)
			await _frames(2)
			Input.action_release(key)
			for i in 90:
				if p.chain != before and p.state == "attack" and p.attack_done:
					break
				await physics_frame
			poses.append(p.attack.pose)
		return poses
	var folge: Array = await run.call(["attack", "attack", "attack"])
	_check("A A A %s" % [folge], folge == ["saber_r", "saber_l", "stab"])
	folge = await run.call(["heavy", "heavy", "heavy"])
	_check("S S S %s" % [folge], folge == ["chop", "sweep", "leap"])
	folge = await run.call(["attack", "attack", "heavy"])
	_check("A A S endet im Aufwärtshieb %s" % [folge], folge[2] == "rise")
	folge = await run.call(["heavy", "attack", "attack"])
	_check("S A hält die Kombo am Laufen %s" % [folge], folge == ["chop", "saber_l", "saber_l"])
	_check("Treffer machen wütend (%.0f)" % p.meter, p.meter > 30.0)
	await _ready_again()
	p.stamina = 100.0
	await _press("heavy", 3)
	await _press("dodge", 3)
	_check("Schwerer Hieb nicht abbrechbar", p.state == "attack")
	for i in 60:
		if p.state == "dodge":
			break
		await physics_frame
	_check("Danach geht die gemerkte Rolle", p.state == "dodge" and p.invuln > 0.0)
	await _press("attack")
	for i in 40:
		if p.state == "attack":
			break
		await physics_frame
	_check("Rolle, leicht = Ausfallstoß mit Kernschaden", p.state == "attack" and p.attack.mix == Weapons.CORE)
	await _ready_again()
	await _press("dodge")
	await _press("heavy")
	await _frames(26)
	_check("Rolle, schwer = Rollhieb", p.state == "attack" and p.attack.damage == Weapons.LINKS.rollcut.damage)

	# Haltungen.
	await _ready_again()
	p.meter = 50.0
	await _press("skill")
	_check("Ohne volle Wut keine Haltung", p.stance_pick <= 0.0)
	p.meter = 100.0
	await _press("skill")
	_check("Haltung wird gewählt", p.stance_pick > 1.5 and p.meter == 100.0)
	await _shot("haltung_waehlen")
	p.stamina = 100.0
	await _press("dodge")
	_check("Ausweichen geht auch beim Wählen", p.state == "dodge" and p.stance_pick > 0.0)
	await _ready_again()
	await _press("heavy")
	_check("F, schwer = Rupture", p.stance.get("id", "") == "rupture" and p.meter == 0.0 and p.state == "idle")
	target.position = p.position + Vector3(0, 0, 5.8)
	target.hits = 0
	target.hp = target.max_hp
	game.using_pad = false
	p.facing = Vector3(0, 0, 1)
	game.cam_focus = p.position
	p.attack = Weapons.HEAVY.sword[0]
	p.last_kind = "heavy"
	p._resolve_attack()
	await _frames(8)
	await _shot("welle")
	await _frames(40)
	_check("Energiewelle trifft mehrere Stellen, jede einmal (%d)" % target.hits, target.hits >= 3 and target.hits <= target.shapes.size())
	p.stance_time = 0.01
	await _frames(3)
	_check("Haltung endet", p.stance.is_empty())
	# Haltungen: eigene Schlagfolgen, jeder Schlag in einer Schadensart.
	game.using_pad = true
	target.position = p.position + Vector3(0, 0, 4.0)
	for q in [["attack", ["saber_r", "saber_l", "stab"], ["iai", "kesa", "gyaku", "iai"], "slash"],
			["heavy", ["whirl_r", "saber_l", "whirl_l", "saber_r"], ["chop", "sweep", "leap"], "break"],
			["skill", ["stab", "saber_r", "stab", "saber_l"], ["pierce", "cleave", "pierce"], "core"]]:
		p.stance = Weapons.STANCES[q[0]]
		p.stance_time = 99.0
		for k in 2:
			var key: String = ["attack", "heavy"][k]
			folge = await run.call(q[1 + k].map(func(_x): return key))
			_check("%s: %s %s" % [p.stance.name, ["leicht", "schwer"][k], folge], folge == q[1 + k])
			_check("  alles %s" % Damage.NAMES[q[3]], Damage.main_type(p._make_hit(p.attack).mix) == q[3])
		await _shot("haltung_" + p.stance.id)
	folge = await run.call(["attack", "heavy", "heavy"])
	_check("Energy: Wechsel beginnt die schwere Folge von vorn %s" % [folge], folge == ["stab", "pierce", "cleave"])
	p.stance_time = 0.0
	game.using_pad = false
	p.stance = {}
	p.meter = 60.0
	p.calm = 0.0
	await _frames(60 * 3)
	_check("Wut hält im Kampf", p.meter == 60.0)
	await _frames(60 * 3)
	_check("Ohne Treffer sinkt sie", p.meter < 55.0 and p.meter > 40.0)
	_drop(target)

	# Hammer: Aufladen kostet Ausdauer, leer schlägt er von selbst zu.
	game._pick_weapon("hammer")
	game.close_home()
	p = game.player
	p.drawn = true
	p.stamina = 12.0
	Input.action_press("heavy")
	await _frames(40)
	_check("Lädt noch", p.state == "charge")
	await _frames(25)
	_check("Ausdauer leer: Schlag kommt von selbst (Stufe 1)", p.state == "attack" and p.attack.damage == Weapons.HAMMER_CHARGE[1].damage)
	await _frames(90)
	_check("  und lädt nicht gleich wieder", p.state == "idle")
	Input.action_release("heavy")
	await _ready_again()
	p.drawn = true
	p.stamina = 100.0
	Input.action_press("heavy")
	await _frames(130)
	_check("Mit Ausdauer volle Ladung, kostet ein Drittel (%.0f)" % p.stamina, p.charge_level() == 3 and p.stamina > 60.0)
	Input.action_release("heavy")
	await _ready_again()

## Schaden nach Ort, Zielen, Unterbrechen, neue Angriffe, Overclock und Pylonen.
func _part_kampf(w: World) -> void:
	_set_giant("pipes")
	await _go(w.rooms.field)
	for c in game.critters.duplicate():
		c.queue_free()
		game.critters.erase(c)
	await _walk(w.rooms.field.center, 1.0)
	var p: Player = game.player

	# Schadensarten nach Trefferort.
	var b := _dummy()
	b.position = w.rooms.field.center
	b.rotation.y = 0.0
	var life := func(from: Vector3, mix: Dictionary, reach := 3.0) -> int:
		var before: float = b.hp
		b.take_hit(b.position + from, -from.normalized(), _hit(100.0, mix, {"reach": reach}))
		return roundi(before - b.hp)
	# Reine Arten, damit sich die Tabelle nachrechnen lässt.
	var cut := {"slash": 1.0}
	var smash := {"break": 1.0}
	var burn := {"core": 1.0}
	var front := Vector3(0, 0, 5)
	# Nur der Kopf ist in Reichweite, der Rumpf dahinter nicht.
	var all := {"arc": 360, "reach": INF}
	var short: float = (b._gap("head", b.position + front, Vector3.ZERO, all) + b._gap("body", b.position + front, Vector3.ZERO, all)) * 0.5
	_check("Heiles Teil: alle 50 %", [life.call(front, cut, short), life.call(front, smash, short), life.call(front, burn, short)] == [50, 50, 50])
	_check("Kern geht am heilen Teil vorbei auf den Rumpf", life.call(front, burn) == 100 and life.call(front, cut) == 50)
	_check("Rumpf: 60, 60, 100 %", [life.call(Vector3(3.2, 0, -2.2), cut, 1.75), life.call(Vector3(3.2, 0, -2.2), smash, 1.75), life.call(Vector3(3.2, 0, -2.2), burn, 1.75)] == [60, 60, 100])
	var full: float = b.hp
	b._break("head")
	_check("Kernschock: 5 %% Leben je Teil", is_equal_approx(full - b.hp, b.max_hp * 0.05))
	_check("Offene Stelle: 100, 100, 200 %", [life.call(front, cut), life.call(front, smash), life.call(front, burn)] == [100, 100, 200])
	_drop(b)
	b = _dummy()
	b.position = w.rooms.field.center
	b.take_hit(b.position + front, Vector3(0, 0, -1), _hit(100.0, smash))
	b.take_hit(b.position + front, Vector3(0, 0, -1), _hit(100.0, cut))
	_check("Teil: passend 100, falsch 25 %", is_equal_approx(b.parts.head.full - b.parts.head.hp, 125.0))
	for w_ in Weapons.LIGHT:
		_check("  %s macht ein wenig Schnitt und Bruch" % w_, Weapons.LIGHT[w_].all(func(a): return a.mix.get("slash", 0.0) >= 0.1 and a.mix.get("break", 0.0) >= 0.1))

	# Umrisse: schmal von der Seite, lang nach vorn, und der Spieler steht am Körper statt an einem Kreis.
	b.rotation.y = 0.7
	b._trace()
	var reach_at := func(from: Vector3) -> float: return b._touching(b._to_world(from))
	_check("Umriss: Seite %.1f m, vorn %.1f m" % [6.0 - reach_at.call(Vector3(6, 0, -1.4)), 6.0 - reach_at.call(Vector3(0, 0, 6))], 6.0 - reach_at.call(Vector3(6, 0, -1.4)) < 1.9 and 6.0 - reach_at.call(Vector3(0, 0, 6)) > 2.6)
	p.position = b._to_world(Vector3(0.9, 0, 0.0))
	for i in 20:
		b._push_out(p, 1.0 / 60.0)
	_check("Spieler wird an die Kante geschoben (%.2f m, %s)" % [b._touching(p.position), b._local(p.position)], absf(b._touching(p.position) - Player.RADIUS) < 0.1)
	_check("Schlag neben den Giant trifft nicht", b.pick(b._to_world(Vector3(2.6, 0, -3.4)), b._to_world(Vector3(1, 0, 0)) - b.position, {"reach": 3.0, "arc": 90}, "slash") == "")
	_drop(b)

	# Zielen: die Schadensart sucht ihr Teil, der Stick geht vor, die Einstellung schaltet das Nachdrehen ab.
	b = _dummy()
	b.position = w.rooms.field.center
	b.rotation.y = 0.0
	game.using_pad = true
	p.position = b.position + Vector3(2.9, 0, 1.9)   # schräg vorn: Schild und Schulter in Reichweite
	var angle := func(dir: Vector3, part: String) -> float: return rad_to_deg(dir.angle_to(Kit.flat(b.spot_of(part) - p.position)))
	_check("Bruch zielt auf ein Teil zum Brechen", minf(angle.call(game.aim_direction(p, "break", 3.5), "left"), angle.call(game.aim_direction(p, "break", 3.5), "head")) < 1.0)
	b._break("head", true)
	_check("Kern zielt auf die offene Stelle", angle.call(game.aim_direction(p, "core", 3.5), "head") < 1.0)
	_steer(p.position + Vector3(0, 0, -20))
	var dir: Vector3 = game.aim_direction(p, "break", 3.5)
	_check("Stick gewinnt: höchstens 40 Grad Hilfe", dir.angle_to(Vector3(0, 0, -1)) < deg_to_rad(41))
	_release()
	_steer(p.position + Vector3(20, 0, 0))
	_check("Vom Giant weg schlägt man frei", game.aim_direction(p, "break", 3.5).angle_to(Vector3(1, 0, 0)) < 0.05)
	_release()
	_steer(p.position + Vector3(-20, 0, 4))
	_check("Hammer geladen: genau in Stickrichtung", game.aim_direction(p, "break", 3.5, 0.0).angle_to(Vector3(-20, 0, 4)) < 0.05)
	_release()
	_steer(p.position + Vector3(0, 0, -20))
	game.save.settings.facing = true
	_check("Blickrichtung: kein Nachdrehen", game.aim_direction(p, "break", 3.5).angle_to(Vector3(0, 0, -1)) < 0.05)
	_release()
	_check("Blickrichtung: ohne Stick bleibt der Blick", game.aim_direction(p, "break", 3.5) == Vector3.ZERO)
	game.save.settings.facing = false
	p.drawn = true
	await _frames(3)
	await _frames(6)
	_check("Nächstes Ziel ist markiert %s" % [b.marks.keys()], b.marks.has("head"))
	game.save.settings.outlines = true
	await _frames(4)
	await _shot("ziel_markiert")
	game.save.settings.outlines = false
	await _frames(4)
	_drop(b)

	# Unterbrechen: nur sichtbar Aufgeladenes, nur mit unterbrechenden Schlägen.
	b = _dummy()
	b.position = p.position + Vector3(0, 0, 4.5)
	b.rotation.y = PI
	var heavy := _hit(10.0, Weapons.BREAK, {"reach": 6.0, "arc": 360, "interrupts": true})
	b.notice()
	b.begin_attack("bite")
	b.take_hit(p.position, Vector3(0, 0, 1), heavy)
	_check("Biss lässt sich nicht unterbrechen", b.state == "windup")
	for id in ["mortar", "slam", "tail"]:
		b.state = "walk"
		b.begin_attack(id)
		b.timer = 0.3
		b.take_hit(p.position, Vector3(0, 0, 1), heavy)
		_check("%s lässt sich nicht unterbrechen und leuchtet nicht" % id, b.state == "windup" and b.shining() == "")
	b.stagger = b.def.stagger - 1.0
	b.take_hit(p.position, Vector3(0, 0, 1), heavy.merged({"stagger": 50.0}, true))
	_check("Volle Betäubung bricht den Angriff nicht ab", b.state == "windup" and b.dazed)
	b._execute()
	b._physics_process(1.0 / 60.0)
	_check("  er fällt erst danach", b.state == "down")
	for id in ["charge", "beam"]:
		b.state = "walk"
		b.begin_attack(id)
		_check("%s lädt sichtbar auf, 1,3 s" % id, b.charging() and is_equal_approx(b.timer, 1.3))
		b.timer = 1.1
		b.take_hit(p.position, Vector3(0, 0, 1), heavy)
		b._update_glow()
		_check("  Zufallstreffer ganz am Anfang zählt nicht, noch kein Ring", b.charging() and not b.base_ring.visible)
		b.timer = 0.3
		b._update_glow()
		_check("  Ring zeigt: jetzt", b.base_ring.visible)
		Models.animate(b, 0.5)
		await _shot("laden_" + id)
		b.take_hit(p.position, Vector3(0, 0, 1), _hit(10.0, Weapons.SLASH, {"reach": 6.0}))
		_check("  leichter Schlag reicht nicht", b.charging())
		b.take_hit(p.position, Vector3(0, 0, 1), heavy)
		_check("  schwerer Hieb wirft ihn 6 s um", b.state == "down" and is_equal_approx(b.timer, 6.0) and b.telegraphs.is_empty())
	for i in 30:
		Models.animate(b, 1.0 / 60.0)
	await _shot("umgefallen")
	b.state = "walk"
	b.begin_attack("charge")
	b.tried_to_interrupt(p.position)
	b._execute()
	b.take_hit(p.position, Vector3(0, 0, 1), heavy)
	_check("Zu spät zählt als Versuch", b.state == "active" and game.tally.get("zu_spaet", 0) == 1)
	b.state = "walk"
	b.impulse()
	_check("Impuls ohne Aufladen: nur Wucht", b.state == "walk" and b.stagger > 50.0)
	b.begin_attack("beam")
	b.timer = 0.5
	b.impulse()
	_check("Impuls unterbricht Aufgeladenes", b.state == "down" and is_equal_approx(b.timer, 6.0))
	# Beim Aufladen zählt das glühende Teil als offene Stelle.
	b.state = "walk"
	b.begin_attack("charge")
	var hp: float = b.hp
	b.take_hit(p.position, Vector3(0, 0, 1), _hit(100.0, burn, {"reach": 6.0}))
	_check("Glühendes Teil: 200 % Kern", roundi(hp - b.hp) == 200)
	_drop(b)

	# Strahl schwenkt von seiner rechten zur linken Seite, im Overclock auch zurück.
	b = _dummy()
	b.position = w.rooms.field.center
	b.rotation.y = 0.0
	p.position = b.position + Vector3(0, 0, -9)
	b.begin_attack("beam")
	b._execute()
	var first: float = Kit.yaw(b._lines()[0])
	b._run_active(0.6, 1.0, p)
	await _shot("strahl")
	b._run_active(0.5, 1.0, p)
	var last: float = Kit.yaw(b._lines()[0])
	_check("Strahl schwenkt rechts nach links (%.0f bis %.0f Grad)" % [rad_to_deg(first), rad_to_deg(last)], first < -0.7 and last > 0.6)
	_check("Danach ist Schluss", b.repeats == 0)
	b.clear_telegraphs()
	b.overclock = true
	b.begin_attack("beam")
	b._execute()
	b._run_active(1.2, 1.0, p)
	_check("Overclock: schwenkt zurück", b.state == "active" and b.passes == 1)
	b._run_active(1.1, 1.0, p)
	_check("  und endet rechts", Kit.yaw(b._lines()[0]) < -0.6)
	# Biss: schmal, im Overclock dreimal, ohne rote Fläche nach den ersten Malen.
	b.clear_telegraphs()
	b.state = "walk"
	b.begin_attack("bite")
	var bites := 0
	while b.state == "windup" and bites < 9:
		b._execute()
		bites += 1
	_check("Drei Bisse im Overclock", bites == 3)
	b.overclock = false
	var shown := []
	game.save.seen.clear()
	for i in 5:
		b.state = "walk"
		b.begin_attack("bite")
		shown.append(b.telegraphs.size())
	_check("Fläche nur die ersten drei Male %s" % [shown], shown == [1, 1, 1, 0, 0])
	game.save.settings.areas = true
	b.begin_attack("bite")
	_check("Einstellung zeigt sie immer", b.telegraphs.size() == 1)
	game.save.settings.areas = false
	for id in ["slam", "bite", "tail"]:
		b.state = "walk"
		b.begin_attack(id)
		b.timer = 0.1
		for i in 30:
			Models.animate(b, 1.0 / 60.0)
		await _shot("ausholen_" + id)
	_drop(b)
	p.hp = p.max_hp

	# Ein echter Ablauf: bei Leuchten schwer schlagen.
	game._pick_weapon("sword")
	game.close_home()
	p = game.player
	p.drawn = true
	b = _dummy()
	b.position = w.rooms.field.center
	b.rotation.y = 0.0
	p.position = b.position + Vector3(0, 0, 4.4)
	b.notice()
	b.begin_attack("charge")
	b.set_physics_process(true)
	await _frames(24)   # 0,4 s zum Reagieren
	await _press("heavy")
	await _frames(40)
	_check("Schwert unterbricht nach 0,4 s Reaktion", b.state == "down" and b.verdict.begins_with("Unterbrochen"))
	print("  ", b.verdict)
	_drop(b)
	await _ready_again()
	p.hp = p.max_hp

	# Overclock hört wieder auf.
	var hot := _dummy()
	hot.position = w.rooms.field.center + Vector3(12, 0, 0)
	hot.notice()
	hot.hp = hot.max_hp * 0.35
	hot._update_overclock(0.01)
	_check("Overclock startet", hot.overclock)
	for i in 160:
		hot._update_overclock(0.1)
	_check("Overclock endet mit Überhitzung", not hot.overclock and hot.state == "down")
	for i in 230:
		hot._update_overclock(0.1)
	_check("Pause danach", not hot.overclock)
	for i in 40:
		hot._update_overclock(0.1)
	_check("Kommt später wieder", hot.overclock)
	_drop(hot)

	# Pylonen: keine in der Welt, der Mörser lässt welche stehen, der Sturm zerlegt sie.
	_check("Keine Pylonen ohne Rammbock", w.all_rooms().all(func(r): return r.pylons.is_empty()))
	var ram := _dummy()
	ram.position = w.rooms.field.center
	p.position = ram.position + Vector3(0, 0, 9)
	var planted := 0
	for i in 6:
		ram.begin_attack("mortar")
		ram._execute()
		planted = maxi(planted, w.rooms.field.pylons.size())
		if i == 0:
			_check("Mörser lässt nur vereinzelt Pylonen stehen (%d)" % planted, planted >= 1 and planted <= 2)
			await _frames(20)
			await _shot("pylonen")
	_check("Nie mehr als vier", planted <= World.PYLON_MAX and planted >= 3)
	ram.attack = "mortar"
	ram.last_attack = "mortar"
	ram._choose_attack(p.position - ram.position)
	_check("Danach stürmt er", ram.attack == "charge")
	var pole: Node3D = w.rooms.field.pylons[0]
	var from := Kit.flat(w.rooms.field.center - pole.position).normalized()
	ram.position = pole.position + from * 4.5
	ram.rotation.y = Kit.yaw(-from)
	ram._execute()
	for i in 60:
		if ram.state != "active":
			break
		ram._run_active(1.0 / 60.0, 1.0, p)
	_check("Sturm in den Pylon betäubt ihn", ram.state == "down" and not pole in w.rooms.field.pylons)
	ram._die()
	await _frames(70)
	_check("Pylonen versinken mit ihm", w.rooms.field.pylons.is_empty())

## Der Gast: umkreisen, abtrennen in Stufen, langsamer werden.
func _part_marder(w: World) -> void:
	game.save.weapon = "blades"
	game._refit()
	var g: Dictionary = w.giants.marder
	g.step = Giants.DEFS.marder.route.find("field")
	g.timer = 9999.0
	w.giants.rammbock.dead = 9999.0
	await _go(w.rooms.field)
	var b: Boss = game.boss
	_check("Drahtmarder im Schrottfeld", b != null and b.id == "marder")
	if b == null:
		return
	_check("Schweifkabel erst verdeckt", b.covered("tail"))
	await _shot("marder_ruhe")
	b.notice()
	var seen := {}
	var far := 0.0
	var shots_taken := {}
	last_pos = b.position
	for i in 60 * 45:
		var p: Player = game.player
		p.hp = p.max_hp
		_steer(b.position)
		if Kit.flat(b.position - p.position).length() < 4.0:
			_release()
		await physics_frame
		far = maxf(far, b.position.distance_to(last_pos))
		last_pos = b.position
		seen[b.attack] = true
		if shots != "" and b.state in ["windup", "active", "hop"] and b.timer < 0.25 and not shots_taken.has(b.attack + b.state):
			shots_taken[b.attack + b.state] = true
			await _shot("marder_%s_%s" % [b.attack, b.state])
			last_pos = b.position  # beim Aufnehmen vergehen mehrere Bilder
		if not b.room.contains(b.position, 0.0):
			_check("Bleibt in seinem Raum", false)
			break
	print("  gesehene Angriffe ", seen.keys())
	_check("Nutzt viele Angriffe", seen.size() >= 5)
	_check("Keine Sprünge (max %.2f)" % far, far < 0.7)
	var quick: float = b._agility()
	var back := func(): return b.position - b._forward() * 8.0
	var tries := 0
	while not b.broken("tail") and tries < 400:
		b.take_hit(back.call(), b._forward(), _hit(20.0, Weapons.SLASH, {"reach": 6.0, "arc": 60}))
		tries += 1
		if b.broken("tip") and not shots_taken.has("stumpf"):
			shots_taken["stumpf"] = true
			_check("Nach der Spitze liegt das Kabel frei", not b.covered("tail") and b.parts.tail.hp > 0.0)
			await _shot("marder_stumpf")
	_check("Schweif in zwei Stufen ab", b.broken("tip") and b.broken("tail") and game.save.materials.get("Peitschenspitze", 0) == 1 and game.save.materials.get("Drahtspule", 0) == 1)
	b.notice()
	b.hp = b.max_hp
	_check("Wird mit jedem Teil langsamer", b._agility() < quick)
	_check("Kein Peitschen ohne Schweif", not b._can_use("whip") and b._can_use("spin"))
	b._break("left")
	_check("Kein Sichelkreis mit einer Sichel", not b._can_use("spin"))
	b.hop_wait = 0.0
	b.timer = 1.0
	_check("Mit drei fehlenden Teilen kein Wegspringen", not b._wants_hop(Vector3(0, 0, 2)))
	await _shot("marder_zerlegt")
	await _fight()
	_check("Beute", game.save.materials.get("Feuer-Systemkern", 0) == 1)
	await _frames(20)
	await _shot("marder_tot")

	# Unterbrechen: Laser beim Aufladen, Sprünge im Flug, sonst nichts.
	game._pick_weapon("sword")
	game.close_home()
	var p: Player = game.player
	p.drawn = true
	p.position = w.rooms.field.center
	var m := _dummy("marder")
	m.position = p.position + Vector3(0, 0, 6)
	m.rotation.y = PI
	m.notice()
	var hard := _hit(10.0, Weapons.BREAK, {"reach": 9.0, "arc": 360, "interrupts": true})
	for id in ["claw", "spin", "whip", "leap"]:
		m.state = "walk"
		m.begin_attack(id)
		m.timer = 0.1
		m.take_hit(p.position, Vector3(0, 0, 1), hard)
		_check("%s: beim Ausholen kein Unterbrechen" % id, m.state == "windup" and m.shining() == "")
	m.state = "walk"
	m.begin_attack("wires")
	m.timer = 0.4
	for i in 20:
		Models.animate(m, 1.0 / 60.0)
	m._update_glow()
	await _shot("marder_laser_laedt")
	m.take_hit(p.position, Vector3(0, 0, 1), hard)
	_check("Laser: beim Aufladen unterbrochen", m.state == "down" and game.tally.get("unterbrochen", 0) == 1)
	# Im Flug: Der Hieb ist erst halb ausgeholt, der Giant springt hinein.
	for id in ["leap", "zigzag"]:
		m.state = "walk"
		m.position = p.position + Vector3(0, 0, 6)
		m.rotation.y = PI
		m.begin_attack(id)
		m._execute()
		_check("%s: im Sprung abfangbar" % id, m.jumping() and m.can_interrupt())
		p.hp = p.max_hp
		p.invuln = 0.0
		p.facing = Vector3(0, 0, 1)
		p._start_attack(Weapons.HEAVY.sword[0], "heavy")
		p.timer = 0.26
		m.set_physics_process(true)
		for i in 20:
			await physics_frame
			if m.state == "down":
				break
		_check("  Hieb holt ihn aus der Luft, ohne Schaden (%.0f)" % p.hp, m.state == "down" and p.hp == p.max_hp)
		await _shot("marder_abgefangen")
		m.set_physics_process(false)
		await _ready_again()
	_check("Als abgefangen gezählt", game.tally.get("abgefangen", 0) == 2)
	_drop(m)

	# Neue Module und Kombinationen wirken.
	var s := Items.stats("hammer", 0, ["sickle", "whip"], Items.active_combos(["sickle", "whip"]), [])
	_check("Modul gibt auch dem Hammer Krit", is_equal_approx(s.crit, 0.1) and s.ambush == 1 and is_equal_approx(s.dodge_cost, 0.75))
	s = Items.stats("sword", 0, ["splinter", "cell"], Items.active_combos(["splinter", "cell"]), [])
	_check("Impuls-Kombination", s.impulse_rush == 5.0 and is_equal_approx(s.impulse_stun, 1.3))

## Übungsgegner zuhause und die Einstellungen.
func _part_pruefstand(w: World) -> void:
	var b: Boss = null
	for o in w.bosses:
		b = o
	_check("Prüfstand steht zuhause, zählt aber nicht als Kampf", b != null and b.def.has("practice") and game.boss == null and not game.fighting())
	if b == null:
		return
	game.save.weapon = "sword"
	game._refit()
	var p: Player = game.player
	await _walk(b._to_world(Vector3(0, 0, 3.6)), 0.5)
	game.using_pad = true
	p.drawn = true
	await _frames(5)
	await _shot("pruefstand")
	# Der Körper gibt bei Treffern nach, kommt aber immer an seinen Platz zurück.
	var dummy := b
	var home: Vector3 = dummy.body.position
	for i in 40:
		dummy.take_hit(dummy.position + Vector3(0, 0, 3), Vector3(0, 0, -1), _hit(20.0, Weapons.BREAK))
		await _frames(3)
	await _frames(60)
	_check("Übungsgegner wandert durch Treffer nicht weg", dummy.body.position.distance_to(home) < 0.05)
	var starts := []
	var t := 0
	var was := false
	while starts.size() < 3 and t < 60 * 20:
		await physics_frame
		t += 1
		if b.charging() and not was:
			starts.append(t / 60.0)
			if starts.size() == 2:
				await _frames(40)
				await _shot("pruefstand_laedt")
				t += 40
		was = b.charging()
	_check("Lädt alle 5 s auf %s" % [starts], absf(starts[1] - starts[0] - 5.0) < 0.2)
	await _frames(20)
	await _press("heavy")
	await _frames(40)
	_check("Unterbrechung gelingt: " + b.verdict, b.state == "down" and b.verdict.begins_with("Unterbrochen"))
	await _shot("pruefstand_genau")
	while not b.charging():
		await physics_frame
	await _frames(64)
	await _press("heavy")
	await _frames(30)
	_check("Zu spät wird gemeldet", b.verdict == "Zu spät")
	# Teile gehen kaputt und wachsen nach, er selbst nicht.
	b.take_hit(b._to_world(Vector3(3, 0, 0)), Vector3(-1, 0, 0).rotated(Vector3.UP, b.rotation.y), _hit(9000.0, Weapons.BREAK))
	_check("Platte bricht, Leben bleibt", b.broken("plate") and b.hp == b.max_hp and game.save.materials.is_empty())
	_check("Anzeige je Art %s" % [b.readout()], b.readout()["break"] > 100.0)
	await _frames(60 * 7)
	_check("Platte wächst nach", not b.broken("plate") and not b.spots.has("plate"))
	# Einstellungen aus der Pause und wieder zurück.
	game.pause()
	game.open_settings(game._pause_menu)
	await _shot("einstellungen")
	if shots == "":
		root.size = Vector2i(1280, 720)  # ohne Fenster ist es 64 x 64, dann stimmen die Schrifthöhen nicht
	for page in ["sword", "blades", "hammer", "axe", "colors"]:
		game.open_guide(page, game._pause_menu)
		await _frames(4)
		await _shot("kombos_" + page)
		var panel: Control = game.menu.get_child(0)
		_check("Kombo-Tabelle %s passt auf den Schirm %s" % [page, panel.size], panel.size.y <= 715.0 and panel.size.x <= 1270.0)
	game._flip_setting("facing", game._pause_menu)
	_check("Einstellung gemerkt", game.save.settings.facing and JSON.parse_string(FileAccess.get_file_as_string("user://save2.json")).settings.facing)
	game.resume()

## Einführung, Schmiede, Elemente, Rüstung, Fundstellen und die Klingenaxt.
func _part_schmiede(w: World) -> void:
	if shots == "":
		root.size = Vector2i(1280, 720)
	var p: Player = game.player
	game.using_pad = true
	game.use_touch = true
	# Einführung am Prüfstand, Schritt für Schritt gespielt.
	_check("Neuer Spielstand beginnt mit der Einführung", game.lesson_text().begins_with("1/"))
	game.open_home()
	await _frames(3)
	await _shot("werkbank_neu")
	game.close_home()
	var stand: Boss = game._stand()
	await _walk(stand._to_world(Vector3(0, 0, 3.4)), 0.5)
	await _frames(3)
	_check("Schritt 2 am Prüfstand", game.lesson == 1)
	await _shot("einfuehrung")
	Input.action_press("attack")
	await _frames(300)
	_release()
	_check("Schritt 3 nach einer Kombo", game.lesson == 2)
	for i in 2:
		await _ready_again()
		await _press("dodge")
		await _frames(70)
	_check("Schritt 4 nach dem Ausweichen", game.lesson == 3)
	stand._break("plate", true)
	await _frames(3)
	_check("Geschafft, die Schmiede ist offen", game.save.tutorial and game.save.materials.get("Legierung", 0) == 4)
	await _shot("schmiede_offen")

	# Alter Spielstand: Stufen, Kerne und Rammpanzer ziehen um.
	var old := {"levels": {"blades": 3, "sword": 5, "hammer": 0}, "materials": {"Alpha-Kern": 2, "Marder-Kern": 1}, "owned": ["saw", "armor"], "armor": {}}
	Items.convert(old)
	_check("Alter Spielstand umgerechnet", old.levels == {"blades": 1, "sword": 2, "hammer": 0} and old.materials == {"Titan-Systemkern": 2, "Feuer-Systemkern": 1} and old.owned == ["saw", "ram_chest"] and old.armor.chest == "ram_chest")

	# Jedes Material in einem Rezept hat eine Quelle.
	var lost := []
	for id in Items.WEAPONS:
		for cost in [Items.WEAPONS[id].get("cost", {})] + Items.WEAPONS[id].up:
			lost += cost.keys().filter(func(k): return k != "Credits" and Items.source(k) == "")
	for s in Items.SETS.values():
		for slot in Items.ARMOR_SLOTS:
			lost += s.pieces[slot].cost.keys().filter(func(k): return k != "Credits" and Items.source(k) == "")
	for m in Items.RECIPES.values():
		lost += m.cost.keys().filter(func(k): return k != "Credits" and Items.source(k) == "")
	_check("Zu jedem Material steht die Herkunft da %s" % [lost], lost.is_empty())

	# Schmiede: bauen, härten, anlegen, merken.
	game.open_home()
	await _frames(3)
	await _shot("werkbank")
	game.open_forge()
	var panel := func() -> Vector2: return game.menu.get_child(1).get_child(0).size
	for tab in Forge.TABS:
		if tab != game.menu.tab:
			game.menu.open_tab(tab)
		await _frames(6)
		await _shot("schmiede_%s_hilfe" % tab)
		_check("Schmiede %s mit Erklärung passt auf den Schirm %s" % [tab, panel.call()], game.menu.help and panel.call().y <= 715.0 and panel.call().x <= 1275.0)
	game.menu.open_tab("weapons")
	_check("Erklärung kommt nur einmal", not game.menu.help)
	game.menu._pick("blades_fire")
	game.pin_goal({"tab": "weapons", "id": "blades_fire"})
	await _frames(6)
	await _shot("schmiede_gemerkt")
	_check("Ohne Material kein Bau", not game.can_pay(Items.WEAPONS.blades_fire.cost) and not game.owns("blades_fire"))
	for k in Items.SOURCES.keys() + ["Sägeblatt", "Alpha-Servo", "Rammschild-Segment", "Sichelklinge", "Drahtspule", "Peitschenspitze", "Panzersplitter", "Titan-Systemkern", "Feuer-Systemkern", "Alpha-Systemkern"]:
		game.save.materials[k] = 60
	game.save.credits = 999
	game.forge_weapon("blades_fire")
	await _frames(6)
	await _shot("schmiede_feuerklingen")
	_check("Kabelbrand-Klingen gebaut und gehärtet", game.save.weapon == "blades_fire" and game.player.weapon == "blades" and is_equal_approx(game.player.stats.damage, 1.2) and game.save.pin.is_empty())
	_check("Kosten abgezogen", game.save.materials["Sichelklinge"] == 54 and game.save.credits == 939)
	game.forge_weapon("blades_fire")
	_check("Veredelt ist Schluss", is_equal_approx(game.player.stats.damage, 1.4) and Items.goal_cost({"tab": "weapons", "id": "blades_fire"}, game.save).is_empty())
	game.forge_weapon("axe_fire")
	await _frames(6)
	game.menu._pick("axe_fire")
	await _frames(6)
	await _shot("schmiede_feueraxt")
	# Rüstung: Werte und Boni.
	game.menu.open_tab("armor")
	for set_ in ["scrap", "ram", "wire"]:
		for slot in Items.ARMOR_SLOTS:
			game.forge_piece(set_ + "_" + slot)
		game.menu._pick(set_ + "_chest")
		await _frames(6)
		await _shot("schmiede_set_" + set_)
		var st: Dictionary = game.player.stats
		match set_:
			"scrap": _check("Bergungsset: Kits und Fundstellen", st.kits == 1 and st.scavenge == 1 and st.kit_heal == 65.0 and st.hp == 132.0 and game.player.repairs == 4)
			"ram": _check("Rammwerk: steht fest", st.poise == 1 and is_equal_approx(st.hold_cost, 0.7) and st.hp == 148.0 and st.kits == 0)
			"wire": _check("Kabelbrand: perfektes Ausweichen", is_equal_approx(st.perfect, 0.34) and is_equal_approx(st.dodge_cost, 0.75) and st.hp == 124.0)
	game.wear_piece("ram_head")
	game.wear_piece("ram_chest")
	_check("Zwei halbe Sets", game.player.stats.poise == 0 and game.player.stats.perfect == 0.0 and is_equal_approx(game.player.stats.hold_cost, 0.7) and is_equal_approx(game.player.stats.dodge_cost, 0.75))
	var iron: int = game.save.materials["Alpha-Servo"]
	game._dismantle("ram_chest")
	_check("Zerlegen gibt alles zurück und legt ab", game.save.materials["Alpha-Servo"] == iron + 5 and not game.save.armor.has("chest"))
	game.close_forge()
	game.close_home()

	# Fundstellen liegen in jedem Gebiet und geben Material.
	_check("Fundstellen in der Welt: %d" % w.finds.size(), w.finds.size() >= 18 and w.finds.all(func(f): return f.position.length() > 20.0))
	_set_giant("pipes")
	await _go(w.rooms.field)
	await _fight()
	p = game.player
	var f: Find = w.finds.filter(func(x): return Kit.flat(x.position - w.rooms.field.center).length() < w.rooms.field.radius)[0]
	var item := f.item
	var had: int = game.save.materials[item]
	await _walk(f.position, 2.4)
	await _shot("fundstelle")
	_release()
	Input.action_press("attack")
	for i in 600:
		await physics_frame
		if not is_instance_valid(f):
			break
	_release()
	_check("Fundstelle ohne Zielen abgebaut", not is_instance_valid(f) and game.save.materials[item] >= had + Find.YIELD)
	await _ready_again()

	# Jede Waffe bekommt den Schwanz ab, wenn man genau dahinter steht und draufhaut.
	var tails := {}
	for mix in {"Schwert": Weapons.SLASH, "Hammer": Weapons.SMASH, "Klingen": Weapons.CORE}:
		tails[mix] = _hits_to_break({"Schwert": Weapons.SLASH, "Hammer": Weapons.SMASH, "Klingen": Weapons.CORE}[mix], "tail", Vector3(0, 0, -5.6))
	print("  Treffer bis der Schwanz ab ist: %s" % tails)
	_check("Auch Hammer und Klingen trennen den Schwanz ab, das Schwert am schnellsten", tails.Schwert < tails.Hammer and tails.Hammer < tails.Schwert * 2.6 and tails.Klingen < tails.Schwert * 3.2)

	# Feuer: Belastung, Brand, Feuer gegen Feuer.
	var b := _dummy()
	b.position = p.position + Vector3(0, 0, 5)
	b.state = "walk"
	var hot := _hit(200.0, Weapons.SLASH, {"element": "fire", "arc": 360, "reach": 9.0})
	var blows := 0
	while b.burning <= 0.0 and blows < 60:
		b.take_hit(p.position, Vector3(0, 0, 1), hot)
		blows += 1
	_check("Rammbock brennt nach %d Treffern" % blows, blows == 12)
	var before := b.hp
	for i in 60:
		b._burn(1.0 / 60.0)
	_check("Brand kostet ein halbes Prozent je Sekunde", absf(before - b.hp - b.max_hp * 0.005) < 1.0)
	_check("Danach hält er mehr aus", is_equal_approx(b.load_limit, 720.0))
	_drop(b)
	var fire := Damage.deal(100.0, Weapons.SLASH, "body", "", "fire", "fire")
	var cold := Damage.deal(100.0, Weapons.SLASH, "body", "", "fire", "titan")
	_check("Feuer gegen Feuer: 10 % weniger, gegen Titan gleich", is_equal_approx(fire.life, cold.life * 0.9) and is_equal_approx(fire.load, 10.0) and is_equal_approx(cold.load, 20.0))
	p.hp = 100.0
	p.ignite(3.0)
	await _frames(70)
	_check("Brennen kostet Leben (%.0f)" % p.hp, p.hp <= 96.0 and p.burning > 0.0)
	await _shot("spieler_brennt")
	await _ready_again()
	await _press("dodge")
	_check("Ausweichen löscht", p.burning == 0.0)
	await _frames(60)

	# Klingenaxt: Kombo, Halten, Block, Konter, Vergeltung.
	p.drawn = true
	_check("Axt in der Hand", p.weapon == "axe" and p.item == "axe_fire")
	Input.action_press("attack")
	await _frames(15)
	Input.action_release("attack")
	var plain := 0.0
	while not p.attack_done:
		await physics_frame
	plain = p.power
	await _ready_again()
	p.combo = 0
	Input.action_press("attack")
	while not (p.state == "attack" and p.attack_done):
		await physics_frame
	_check("Gehalten lädt der erste Schlag auf", plain < 1.0 and p.power == 1.0)
	_release()
	await _ready_again()
	p.hp = p.max_hp
	p.stamina = 100.0
	p.invuln = 0.0
	p.meter = 0.0
	Input.action_press("heavy")
	await _frames(12)
	_check("SCHWER halten blockt", p.state == "block")
	await _shot("axt_block")
	p.damage(20.0, p.position + p.facing * 3.0, "test")
	_check("Block: kein Schaden, Ausdauer und Leiste", p.hp == p.max_hp and p.stamina < 90.0 and is_equal_approx(p.meter, 26.0) and p.state == "block")
	await _frames(40)
	while Engine.time_scale < 1.0:
		await physics_frame
	p.damage(20.0, p.position - p.facing * 3.0, "test")
	_check("Von hinten schützt er nicht", p.hp < p.max_hp)
	Input.action_release("heavy")
	await _ready_again()
	p.hp = p.max_hp
	p.invuln = 0.0
	Input.action_press("heavy")
	await _frames(10)
	Input.action_release("heavy")
	await _frames(4)
	p.damage(20.0, p.position + p.facing * 3.0, "test")
	_check("Genau losgelassen: Konter", p.hp == p.max_hp and p.attack.get("counter", false) and game.tally.get("konter", 0) == 1)
	await _shot("axt_konter")
	await _ready_again()
	b = _dummy()
	b.position = p.position + p.facing * 4.0
	b.state = "walk"
	p.meter = 100.0
	_steer(b.position)
	await _press("skill")
	_check("Vergeltung dreht los", p.state == "revenge")
	var life := b.hp
	await _frames(50)
	await _shot("axt_vergeltung")
	await _frames(90)
	_release()
	_check("Vergeltung trifft und endet (%d Schaden)" % (life - b.hp), b.hp < life - 200.0 and p.state != "revenge" and p.meter < 30.0)
	_drop(b)
	# Perfektes Ausweichen: Der Hieb hätte am alten Platz getroffen.
	await _ready_again()
	p.stamina = 100.0
	await _press("dodge")
	p.damage(20.0, p.position, "test")
	_check("Perfekt ausgewichen", p.perfect and game.tally.get("perfekt", 0) >= 1)

## Kombos von Hammer und Klingen. Schritte: A, S0..S3 (loslassen bei Ladestufe), D, F, "A halten".
func _part_kombos(w: World) -> void:
	_set_giant("pipes")
	await _go(w.rooms.field)
	for c in game.critters.duplicate():
		c.queue_free()
		game.critters.erase(c)
	game._pick_weapon("hammer")
	game.close_home()
	game.using_pad = true
	var p: Player = game.player
	p.drawn = true
	var b := _dummy()
	var play := func(steps: Array, meter: float, before := Callable()) -> Array:
		var q: Player = game.player
		_release()
		await _ready_again()
		b.position = w.rooms.field.center
		b.rotation.y = 0.0
		b.hp = b.max_hp
		b.state = "walk"
		b.timer = 9.0
		q.position = b.position + Vector3(0, 0, 4.9)
		q.facing = Vector3(0, 0, -1)
		q.combo_window = 0.0
		q.stamina = 100.0
		q.meter = meter
		q.module_cd = 0.0
		var out := []
		for step: String in steps:
			for i in 200:  # bis der nächste Schlag angenommen wird
				if q.state == "idle" or (q.state == "attack" and q.attack_done and not q.attack.has("again")):
					break
				await physics_frame
			if before.is_valid():
				before.call()
			var was := q.strikes
			var key: String = {"A": "attack", "S": "heavy", "D": "dodge", "F": "skill"}[step[0]]
			Input.action_press(key)
			if step[0] == "S":
				for i in 400:
					await physics_frame
					if q.state == "charge" and q.charge_level() >= int(step[1]):
						break
			elif step == "A halten":
				await _frames(50)
			else:
				await _frames(2)
			if step != "A halten":
				Input.action_release(key)
			if step == "D":
				continue
			for i in 90:
				if q.strikes != was and q.attack_done:
					break
				await physics_frame
			out.append({"pose": q.attack.get("pose", ""), "damage": q.attack.get("damage", 0), "meter": q.meter, "giant": b.state})
		return out
	var poses := func(list: Array) -> Array: return list.map(func(x): return x.pose)

	var got: Array = await play.call(["A", "A", "A", "A", "A"], 0.0)
	_check("Hammer A A A A A: der dritte und fünfte laden", poses.call(got) == ["hammer", "swat", "round", "shove", "hop"] and got.map(func(x): return roundi(x.meter)) == [0, 0, 1, 1, 2])
	await _shot("hammer_hopser")
	got = await play.call(["S3"], 1.0)
	var one: float = got[0].damage
	_check("Volle Ladung mit einer Patrone: mehr als keine, weniger als zwei (%d)" % one, is_equal_approx(one, 200.0 * Weapons.BLAST[1]) and Weapons.BLAST[0] < Weapons.BLAST[1] and Weapons.BLAST[1] < Weapons.BLAST[2])
	_check("Jede weitere Patrone bringt mehr als die davor", Weapons.BLAST[3] - Weapons.BLAST[2] > Weapons.BLAST[2] - Weapons.BLAST[1] and Weapons.BLAST[2] - Weapons.BLAST[1] > Weapons.BLAST[1] - Weapons.BLAST[0])
	got = await play.call(["A", "A", "S1"], 0.0)
	_check("A A S gibt eine Patrone", roundi(got[2].meter) == 1)
	got = await play.call(["S2", "S2", "S3"], 4.0)
	_check("S S S mit 4 Patronen: 2, 3, 0 übrig %s" % [got.map(func(x): return roundi(x.meter))], got.map(func(x): return roundi(x.meter)) == [2, 3, 0] and poses.call(got) == ["hammer", "backswing", "skyfall"])
	_check("  jeder härter als der davor", got[0].damage < got[1].damage and got[1].damage < got[2].damage)
	_check("  der dritte schmettert ihn zu Boden", b.state == "down" and is_equal_approx(b.timer, Weapons.SLAM_TIME))
	await _shot("hammer_schmettern")
	got = await play.call(["A", "A", "S2", "S2", "S3"], 3.0)
	_check("A A S S S reicht mit 3 Patronen", roundi(got[4].meter) == 0 and b.state == "down")
	got = await play.call(["S1", "S1", "S3"], 4.0)
	_check("Unter Stufe 2 gibt es nichts zurück, er bleibt stehen", roundi(got[1].meter) == 2 and b.state != "down")
	# Mitten in einem Angriff, den man sonst nicht abbrechen kann.
	got = await play.call(["S2", "S2", "S3"], 4.0, func():
		b.state = "walk"
		b.begin_attack("slam"))
	_check("  auch mitten im Stampfer", b.state == "down" and b.telegraphs.is_empty())
	got = await play.call(["S0", "A", "A", "A"], 0.0)
	_check("S A A A: Doppelschlag, Stoß, Drehung, zwei Patronen", poses.call(got) == ["hammer", "double", "shove", "whirl"] and roundi(got[3].meter) == 2)

	# Impuls: erst der Schlag, dann die Welle.
	await play.call([], 2.0)
	Input.action_press("skill")
	await _frames(10)
	Input.action_release("skill")
	var waves := func() -> int: return w.get_children().filter(func(n): return n is Impulse).size()
	_check("Impuls holt erst aus", p.state == "attack" and waves.call() == 0 and roundi(p.meter) == 2)
	for i in 60:
		if p.attack_done:
			break
		await physics_frame
	_check("  dann läuft die Welle, eine Patrone weg", waves.call() == 1 and roundi(p.meter) == 1)
	await play.call([], 0.0)
	_check("Ohne Patrone kein Impuls", not p.skill_ready())

	# Aus dem Sprung schweben und aufladen.
	await play.call([], 4.0)
	Input.action_press("dodge")
	await _frames(3)
	Input.action_release("dodge")
	Input.action_press("heavy")
	await _frames(50)
	await _shot("hammer_luft")
	_check("Sprung, S halten: schwebt", p.airborne() and p.height > 2.2)
	p.invuln = 0.0
	p.hp = p.max_hp
	p.damage(44.0, b.position, "sturm")
	_check("  der Sturm geht unten durch", p.hp == p.max_hp and p.state == "charge")
	var was: int = p.strikes
	Input.action_release("heavy")
	for i in 40:
		if p.strikes != was and p.attack_done:
			break
		await physics_frame
	_check("  schmettert nach unten", p.attack.pose == "plunge" and p.attack_hit and not p.airborne())
	await play.call([], 4.0)
	Input.action_press("dodge")
	await _frames(3)
	Input.action_release("dodge")
	Input.action_press("heavy")
	await _frames(40)
	p.invuln = 0.0
	p.damage(20.0, b.position, "moerser", 0.0, true)
	_check("  der Mörser trifft auch oben", p.hp < p.max_hp and not p.airborne())
	_release()
	_check("Mörser und Sprünge gehen in die Luft, Sturm und Strahl nicht", Giants.DEFS.rammbock.attacks.mortar.get("high", false) and Giants.DEFS.marder.attacks.leap.air and not Giants.DEFS.rammbock.attacks.charge.has("high") and not Giants.DEFS.rammbock.attacks.beam.has("high"))

	# Klingen.
	game._pick_weapon("blades")
	game.close_home()
	p = game.player
	p.drawn = true
	got = await play.call(["A", "A", "A", "A", "A"], 0.0)
	_check("Klingen A A A A A", poses.call(got) == ["cut_l", "cut_r", "scissor", "fork", "twirl"])
	got = await play.call(["A", "A", "A", "A halten"], 0.0)
	await _shot("klingen_stiche")
	_check("Vierter gehalten: Stichserie, kostet Ausdauer (%d)" % p.stamina, p.state == "flurry" and p.flurry.pose == "stabs" and p.stamina < 90.0)
	_release()
	got = await play.call(["A"], 0.0)
	await play.call(["A", "A", "A", "A halten"], 0.0)
	for i in 400:
		if p.state != "flurry":
			break
		await physics_frame
	_check("  endet, wenn die Ausdauer leer ist", p.state != "flurry" and p.stamina < 5.0)
	_release()
	await _frames(1)
	Input.action_press("attack")
	await _frames(12)
	_check("  danach der Drehschlag", p.attack.pose == "twirl")
	_release()
	# Von Anfang an gedrückt gehalten (Touch) bleibt die Kombo normal.
	await play.call([], 0.0)
	game.use_touch = true
	Input.action_press("attack")
	var seen := {}
	for i in 110:
		seen[p.state] = true
		await physics_frame
	game.use_touch = false
	_release()
	_check("Durchgehalten: ganze Kombo ohne Serie", not seen.has("flurry") and p.chain >= 4)
	await play.call(["A", "A", "D"], 0.0)
	await _frames(22)
	var first: float = p.dodge.length
	Input.action_press("attack")
	await _frames(3)
	Input.action_release("attack")
	for i in 60:
		if p.state == "attack" and p.attack_done:
			break
		await physics_frame
	_check("Dash, A: Drehangriff, der nächste Dash ist frei", p.attack.pose == "twirl" and not p.attack.has("flurry") and p.dash_free > 0.0)
	Input.action_press("dodge")
	await _frames(3)
	Input.action_release("dodge")
	_check("Zurück gleich weit", p.state == "dodge" and p.dodge.length == first and p.dodge.has("damage"))
	Input.action_press("attack")
	await _frames(70)
	await _shot("klingen_wirbel")
	_check("Gehalten: Drehangriff, solange die Ausdauer reicht", p.state == "flurry" and p.flurry.pose == "cyclone")
	_release()
	_check("Serien: halb und halb", Weapons.FLURRY.stabs.mix == {"break": 0.5, "core": 0.5} and Weapons.FLURRY.cyclone.mix == {"slash": 0.5, "core": 0.5})
	_drop(b)
