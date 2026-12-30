extends SceneTree
## Rauchtest in unabhängigen Teilen: welt, jagd, nest, basis, zwei, waffen, marder. Alle zusammen: tests/run.sh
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
	for a in ["left", "right", "up", "down", "attack", "heavy"]:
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
			Input.action_press("heavy" if p.special_ready() else "attack")
		elif frames % 8 == 4:
			Input.action_release("attack")
			Input.action_release("heavy")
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

## Treffer mit einem Standardschlag, bis das Teil ab ist.
func _hits_to_break(weapon: String, part: String, from: Vector3) -> int:
	game.save.weapon = weapon
	game._refit()
	var b := Boss.new()
	b.game = game
	b.room = game.room
	game.world.add_child(b)
	b.set_physics_process(false)
	b.hp = 1e9
	var hits := 0
	while not b.broken(part) and hits < 500:
		b.take_hit(from, -from.normalized(), 2.8, 60.0, 14.0, 1.2, 0.0)
		hits += 1
	b.queue_free()
	return hits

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
	await _frames(60)
	match part:
		"welt": await _part_welt(w)
		"jagd": await _part_jagd(w)
		"nest": await _part_nest(w)
		"basis": await _part_basis(w)
		"zwei": await _part_zwei(w)
		"waffen": await _part_waffen(w)
		"marder": await _part_marder(w)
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
	_check("Teile als Material", game.save.materials.get("Alpha-Kern", 0) == 1)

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
	game.save.materials = {"Schrott": 30, "Sägeblatt": 1, "Alpha-Servo": 3, "Rammschild-Segment": 2, "Alpha-Kern": 1}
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
	alpha.take_hit(Vector3(0, 0, 4.5), Vector3(0, 0, -1), 2.8, 120.0, 40.0, 1.0, 0.0)
	_check("Alpha-Dorn treffbar", alpha.parts.spike.hp < 450.0)
	alpha.queue_free()
	# Spezialisierung: die falsche Waffe schafft es auch, braucht aber viel länger.
	var ram := [_hits_to_break("blades", "head", Vector3(0, 0, 5)), _hits_to_break("hammer", "head", Vector3(0, 0, 5))]
	var tail := [_hits_to_break("blades", "tail", Vector3(0, 0, -5)), _hits_to_break("hammer", "tail", Vector3(0, 0, -5))]
	print("  Treffer Rammschild Klingen/Hammer %s, Schwanzsäge %s" % [ram, tail])
	_check("Hammer bricht, Klingen trennen", ram[0] > ram[1] * 4 and ram[0] < 500 and tail[1] > tail[0] * 4 and tail[1] < 500)

	# Offene Stelle: mehr Schaden, auch wenn daneben noch ein heiles Teil in Reichweite ist.
	var target := Boss.new()
	target.game = game
	target.room = game.room
	target.alpha = true
	w.add_child(target)
	target.set_physics_process(false)
	var strike := func(from: Vector3) -> float:
		var before: float = target.hp
		target.take_hit(from, -from.normalized(), 3.0, 120.0, 100.0, 0.01, 0.0)
		return before - target.hp
	var intact: float = strike.call(Vector3(0, 0, 4.6))
	target._break("head", true)
	var spike_hp: float = target.parts.spike.hp
	var opened: float = strike.call(Vector3(0, 0, 4.6))
	_check("Offene Stelle: +50 %% (%d statt %d)" % [opened, intact], is_equal_approx(opened, intact * 1.5))
	_check("Dorn dahinter bekommt trotzdem Schaden", target.parts.spike.hp < spike_hp)
	_check("Heile Seite ohne Bonus", is_equal_approx(strike.call(Vector3(4.6, 0, 0.3)), intact))
	target.queue_free()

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
	ram.take_hit(ram.position, Vector3(0, 0, 1), 9.0, 360.0, 99999.0, 0.0, 0.0)
	_check("Nur einer fällt", w.giants.rammbock.dead > 0.0 and w.giants.marder.dead <= 0.0)
	await _frames(60 * 10)
	_check("Wrack verschwindet, Gast bleibt", w.bosses.size() == 1 and w.bosses[0].id == "marder")

## Waffen, Impuls, Overclock und Pylonen.
func _part_waffen(w: World) -> void:
	_set_giant("pipes")
	await _go(w.rooms.field)
	await _fight()
	await _walk(w.rooms.field.center, 1.0)
	var p: Player = game.player

	# Kritisch: nur Waffen mit Grundchance, genau doppelter Schaden.
	_check("Nur Doppelklingen haben Grundchance", Weapons.DEFS.blades.crit > 0.0 and Weapons.DEFS.sword.crit == 0.0 and Weapons.DEFS.hammer.crit == 0.0)
	var dealt := {}
	var b := _dummy()
	b.hp = 1e9
	for part in b.parts.values():
		part.hp = 1e9
	b.position = p.position + Vector3(0, 0, 3.0)
	p.overdrive = 0.0
	p.facing = Vector3(0, 0, 1)
	p.attack = Weapons.LIGHT.blades[0]
	for i in 4000:
		var before: float = b.hp
		b.stagger = 0.0
		p._resolve_attack()
		var d := roundi(before - b.hp)
		dealt[d] = dealt.get(d, 0) + 1
	print("  Schaden je Treffer: ", dealt)
	_check("Krit macht doppelten Schaden, etwa jeder 5. Treffer", dealt.size() == 2 and dealt.has(8) and dealt.has(16) and absf(dealt[16] / 4000.0 - 0.2) < 0.03)
	dealt.clear()
	p.overdrive = 1e6
	for i in 4000:
		var before: float = b.hp
		b.stagger = 0.0
		p._resolve_attack()
		dealt[before - b.hp > 15.0] = dealt.get(before - b.hp > 15.0, 0) + 1
	_check("Überladen: etwa jeder 2. Treffer kritisch", absf(dealt[true] / 4000.0 - 0.5) < 0.04)
	_drop(b)
	Engine.time_scale = 1.0

	# Drehsprung: rundum, zwei Treffer.
	game._pick_weapon("blades")
	game.close_home()
	p = game.player
	var behind := _dummy()
	behind.position = p.position - p.facing * 4.0
	game.using_pad = false
	Input.action_press("heavy")
	await _frames(2)
	Input.action_release("heavy")
	await _frames(40)
	_check("Drehsprung trifft zweimal auch hinten", behind.hits == 2)
	_drop(behind)

	# Schwert: gemischte Kombo zählt gemeinsam weiter, Wechsel füllt doppelt.
	game._pick_weapon("sword")
	game.close_home()
	p = game.player
	game.using_pad = true
	var target := _dummy()
	target.position = p.position + Vector3(0, 0, 4.0)
	var poses := []
	for key in ["attack", "attack", "heavy"]:
		Input.action_press(key)
		var landed: int = p.hits
		await _frames(2)
		Input.action_release(key)
		for i in 90:
			await physics_frame
			if p.hits > landed:
				break
		poses.append([p.attack.pose, p.attack.damage])
	_check("Leicht, leicht, schwer = dritter Hieb", poses[2] == ["chop", 84])
	_check("Wechsel füllt die Leiste doppelt (%.0f)" % p.meter, is_equal_approx(p.meter, 10.0))
	await _frames(60)
	p.meter = 100.0
	target.hits = 0
	p.position = w.rooms.field.center + Vector3(-5, 0, 0)
	p.facing = Vector3(1, 0, 0)
	target.position = p.position + p.facing * 11.0
	game.using_pad = false
	var life: float = target.hp
	# Maus zeigt ins Leere: Richtung von Hand setzen.
	p._use_special()
	_check("Leiste ist verbraucht", p.meter == 0.0 and p.attack.pose == "wave")
	await _frames(40)
	for i in 3:
		await _shot("welle%d" % i)
		await _frames(3)
	await _frames(40)
	_check("Druckwelle trifft auf Entfernung, genau einmal", target.hits == 1 and is_equal_approx(life - target.hp, 260.0))
	_check("Verwundbar für 30 s", is_equal_approx(target.exposed, 30.0))
	life = target.hp
	target.take_hit(target.position + Vector3(4.6, 0, 0.3), Vector3(-1, 0, 0), 3.0, 120.0, 100.0, 0.01, 0.0)
	_check("Verwundbar: 20 % mehr Schaden", is_equal_approx(life - target.hp, 120.0))
	_drop(target)

	# Impuls: immer ein Zeitfenster, am längsten nach einer schweren Fähigkeit.
	var windows := {}
	for id in ["", "slam", "charge"]:
		var g := _dummy()
		g.position = p.position + Vector3(0, 0, 5)
		g.state = "walk"
		if id != "":
			g.begin_attack(id)
		g.impulse(p.position, 6.0)
		windows[id] = g.timer
		_check("Impuls stoppt: %s" % (id if id else "Laufen"), g.state == "down" and g.telegraphs.is_empty())
		_drop(g)
	_check("Schwere Unterbrechung lohnt am meisten %s" % windows, windows.charge > windows.slam and windows.slam > windows[""])
	var dash := _dummy()
	dash.position = p.position + Vector3(0, 0, 5)
	dash.begin_attack("charge")
	dash._execute()
	dash.impulse(p.position, 6.0)
	_check("Impuls stoppt auch den laufenden Sturm", dash.state == "down" and is_equal_approx(dash.timer, Boss.STUN_HEAVY))
	_drop(dash)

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
		if b.position.distance_to(last_pos) > 0.6:
			print("  Ruck ", b.state, " ", b.attack, " ", b.position.distance_to(last_pos), " Rand ", b.room.rim(b.position - b.room.center) - Kit.flat(b.position - b.room.center).length())
		far = maxf(far, b.position.distance_to(last_pos))
		last_pos = b.position
		seen[b.attack] = true
		if shots != "" and b.state in ["windup", "active", "hop"] and b.timer < 0.25 and not shots_taken.has(b.attack + b.state):
			shots_taken[b.attack + b.state] = true
			await _shot("marder_%s_%s" % [b.attack, b.state])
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
		b.take_hit(back.call(), b._forward(), 6.0, 60.0, 14.0, 1.4, 0.0)
		tries += 1
		if b.broken("tip") and not shots_taken.has("stumpf"):
			shots_taken["stumpf"] = true
			_check("Nach der Spitze liegt das Kabel frei", not b.covered("tail") and b.parts.tail.hp > 0.0)
			await _shot("marder_stumpf")
	_check("Schweif in zwei Stufen ab", b.broken("tip") and b.broken("tail") and game.save.materials.get("Peitschenspitze", 0) == 1 and game.save.materials.get("Drahtspule", 0) == 1)
	_check("Wird mit jedem Teil langsamer", b._agility() < quick)
	_check("Kein Peitschen ohne Schweif", not b._can_use("whip") and b._can_use("spin"))
	b._break("left")
	_check("Kein Sichelkreis mit einer Sichel", not b._can_use("spin"))
	b.hop_wait = 0.0
	b.timer = 1.0
	_check("Mit drei fehlenden Teilen kein Wegspringen", not b._wants_hop(Vector3(0, 0, 2)))
	await _shot("marder_zerlegt")
	await _fight()
	_check("Beute", game.save.materials.get("Marder-Kern", 0) == 1)
	await _frames(20)
	await _shot("marder_tot")

	# Neue Module und Kombinationen wirken.
	var s := Items.stats("hammer", 0, ["sickle", "whip"], Items.active_combos(["sickle", "whip"]), [])
	_check("Modul gibt auch dem Hammer Krit", is_equal_approx(s.crit, 0.1) and s.ambush == 1 and is_equal_approx(s.dodge_cost, 0.75))
	s = Items.stats("sword", 0, ["splinter", "cell"], Items.active_combos(["splinter", "cell"]), [])
	_check("Impuls-Kombination", s.impulse_rush == 5.0 and is_equal_approx(s.impulse_stun, 1.3))
