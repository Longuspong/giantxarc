extends Node3D
## Spielablauf: Zuhause (bauen, Auftrag) -> Welt erkunden -> jagen -> heim.
## Räume, Gänge, Nest und Gegner liegen in world.gd.

const CAM_YAW := PI / 4.0
const SLASH := preload("res://shaders/slash.gdshader")
const SAVE_PATH := "user://save2.json"

var player: Player
var critters: Array:
	get: return world.critters
var boss: Boss:
	get: return world.boss
var hud: Hud
var touch: TouchControls
var cam: Camera3D
var ui: CanvasLayer
var menu: Control
var over := true
var hunt_time := 0.0
var hunt_id := 0
var shake_amount := 0.0
var popup_side := 1.0
var world: World
var use_touch := false
var using_pad := false
var save := {"format": 2, "materials": {}, "credits": 30,
	"levels": _per_weapon(0), "slots": _per_weapon([]),  # Stufe und Module je Waffe
	"owned": [], "armor": {}, "found": [], "weapon": "blades", "visited": ["home"],
	"pin": {},          # gemerktes Stück aus der Schmiede
	"hints": [],        # schon gezeigte Erklärungen
	"tutorial": false,  # Einführung am Prüfstand geschafft
	"seen": {},  # wie oft ein Giant-Angriff schon gezeigt wurde, siehe Boss.TEACH
	"settings": {"facing": false, "vibration": true, "shake": true, "areas": false, "outlines": false}}
const SETTINGS := {
	"facing": ["Schläge ganz frei", "Aus: Schläge gehen in Stickrichtung, ein passendes Teil knapp daneben zieht sie zu sich. Ohne Stick suchen sie es selbst.\nEin: Schläge gehen immer genau dahin, wohin du schaust."],
	"areas": ["Bodenflächen immer anzeigen", "Aus: Rote Flächen nur bei Flächenangriffen und solange ein Angriff neu ist."],
	"outlines": ["Umrisse der Giants zeigen", "Zum Testen, was wirklich getroffen wird: dunkelblau Körper, gelb ◆, hellblau ✂, orange offen."],
	"vibration": ["Vibration", ""],
	"shake": ["Kamerawackeln", ""],
}
var room: Room:
	get: return world.room
var order := {}             # laufender Auftrag, siehe orders.gd
var rng := RandomNumberGenerator.new()
var fps_timer := 0.0
var home_button: Button
var iris: Iris
var lesson := 0             # Schritt der Einführung, siehe LESSONS
var travelling := false
var cam_focus := Vector3.ZERO
var cam_boss := 0.0         # 0 = nur Spieler, 1 = Spieler und Giant im Bild
var cam_offset := Vector3.ZERO
var env: Environment
var title := {"text": "", "sub": "", "time": 0.0}
var tally := {}             # Zähler der laufenden Jagd fürs Log, siehe count()

func _ready() -> void:
	_setup_input()
	_load_save()
	rng.randomize()
	GameLog.add("start", {"version": GameLog.version(), "waffe": save.weapon, "stufe": save.levels[save.weapon]})
	use_touch = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available() or OS.get_cmdline_user_args().has("--touch")
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().quit_on_go_back = false
	_setup_stage()
	ui = CanvasLayer.new()
	add_child(ui)
	home_button = Button.new()
	home_button.text = "WERKBANK" if use_touch else "WERKBANK (F)"
	home_button.theme = Look.theme()
	home_button.custom_minimum_size = Vector2(240, 70)
	home_button.add_theme_font_size_override("font_size", 22)
	home_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	home_button.position += Vector2(-120, -150)
	home_button.focus_mode = Control.FOCUS_NONE
	home_button.pressed.connect(open_home, CONNECT_DEFERRED)
	ui.add_child(home_button)
	world = World.new()
	world.game = self
	add_child(world)
	iris = Iris.new()
	add_child(iris)
	new_trip()
	iris.open(_player_on_screen())

# ---------------------------------------------------------------- Aufbau

func _setup_input() -> void:
	var keys := {
		"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN],
		"attack": [KEY_J], "heavy": [KEY_K], "dodge": [KEY_SPACE], "skill": [KEY_Q], "holster": [KEY_R], "repair": [KEY_E], "camp": [KEY_ESCAPE], "use": [KEY_F],
	}
	var pad := {"attack": JOY_BUTTON_X, "heavy": JOY_BUTTON_Y, "dodge": JOY_BUTTON_A, "skill": JOY_BUTTON_RIGHT_SHOULDER, "holster": JOY_BUTTON_LEFT_SHOULDER, "repair": JOY_BUTTON_B, "camp": JOY_BUTTON_START}
	var axes := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0]}
	for action in keys:
		InputMap.add_action(action, 0.25)
		for k in keys[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)
		if pad.has(action):
			var j := InputEventJoypadButton.new()
			j.button_index = pad[action]
			InputMap.action_add_event(action, j)
		if axes.has(action):
			var m := InputEventJoypadMotion.new()
			m.axis = axes[action][0]
			m.axis_value = axes[action][1]
			InputMap.action_add_event(action, m)

func _setup_stage() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(Rooms.WORLD.home.sky)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fdf8ef")
	env.ambient_light_energy = 0.45
	var holder := WorldEnvironment.new()
	holder.environment = env
	add_child(holder)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-52), deg_to_rad(-10), 0)
	sun.light_energy = 0.7
	add_child(sun)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 18.0
	cam.rotation = Vector3(deg_to_rad(-40), CAM_YAW, 0)
	cam.far = 200.0
	add_child(cam)
	_move_camera()

# ---------------------------------------------------------------- Ausflug und Reisen

## Start zuhause: Nest und Giant werden neu verteilt.
func new_trip() -> void:
	_clear_all()
	player = Player.new()
	player.game = self
	_equip()
	player.hp = player.max_hp
	player.position = world.rooms.home.center + Room.to_world(Vector2(1.5, -2.0))
	world.add_child(player)
	world.start_trip()
	GameLog.add("ausflug", {"nest": world.nest_spot, "giants": world.whereabouts()})
	tally.clear()
	hud = Hud.new()
	hud.game = self
	ui.add_child(hud)
	if use_touch:
		touch = TouchControls.new()
		touch.game = self
		touch.process_mode = Node.PROCESS_MODE_PAUSABLE
		touch.pause_pressed.connect(pause)
		ui.add_child(touch)
	cam.size = 15.0 if use_touch else 18.0
	hunt_time = 0.0
	over = false
	world.enter(world.rooms.home)
	snap_camera()

func _clear_all() -> void:
	over = true
	Engine.time_scale = 1.0
	get_tree().paused = false
	for n in [menu, hud, touch, player]:
		if n and is_instance_valid(n):
			n.queue_free()
	menu = null
	hud = null
	touch = null
	player = null
	order = {}

## Ortswechsel hinter der Blende. into = Loch oder Lichtschacht, in dem man verschwindet.
func travel(into: Vector3, action: Callable) -> void:
	if travelling:
		return
	travelling = true
	over = true
	if touch:
		touch.release_all()
	if into != Vector3.INF:
		var sink := player.create_tween().set_parallel()
		sink.tween_property(player, "position", Vector3(into.x, -0.6, into.z), 0.34)
		sink.tween_property(player, "scale", Vector3.ONE * 0.25, 0.38)
	await iris.close(_player_on_screen())
	action.call()
	player.scale = Vector3.ONE
	player.invuln = max(player.invuln, 1.0)
	snap_camera()
	over = false
	await iris.open(_player_on_screen())
	travelling = false

func travel_home() -> void:
	get_tree().paused = false
	if menu:
		menu.queue_free()
		menu = null
	travel(Vector3.INF, new_trip)

func room_entered(r: Room) -> void:
	GameLog.add("raum", {"id": r.id})
	order_event("room", {"id": r.id})
	var fresh: bool = not r.id in save.visited and r.data.biome != "nest"
	if fresh:
		save.visited.append(r.id)
		_store_save()
		GameLog.add("entdeckt", {"id": r.id})
	show_title(r.data.name, "Neu entdeckt" if fresh else "")
	if r.id == "home" and (player.hp < player.max_hp or player.repairs < 3 + player.stats.kits):
		player.hp = player.max_hp
		player.repairs = 3 + player.stats.kits
		popup(player.position, "Erholt", Kit.CHROME)

func show_title(text: String, sub := "") -> void:
	title = {"text": text, "sub": sub, "time": 2.6}

func critter_died(c: Critter) -> void:
	world.critter_died(c)
	gain("Schrott", 1 + player.stats.scavenge)
	save.credits += 2
	GameLog.add("sieg", {"gegner": "schrottling"})
	order_event("critter", {})
	_store_save()

# ---------------------------------------------------------------- Beute und Ereignisse

func gain(item: String, count: int) -> void:
	save.materials[item] = save.materials.get(item, 0) + count
	popup(player.position, "+%d %s" % [count, item], Kit.CHROME)
	_store_save()

## Deterministisch: genau das gebrochene Teil, sofort und sicher.
func part_broken(b: Boss, id: String) -> void:
	if b.def.has("practice"):
		return
	GameLog.add("teil", {"teil": id, "gegner": b.tag(), "waffe": player.weapon, "zeit": int(hunt_time)})
	gain(b.parts[id].drop, 1)
	order_event("part", {"giant": b.id, "alpha": b.alpha, "part": id, "item": b.parts[id].drop})

func enemy_died(b: Boss) -> void:
	GameLog.add("sieg", {"gegner": b.tag(), "waffe": player.weapon, "leben": int(player.hp), "treffer": b.hits, "offen": b.open_hits, "krits": b.crits, "dauer": int(b.fight_time)}.merged(_tally()))
	for item in b.def.loot:
		gain(item, b.def.loot[item])
	save.credits += b.def.credits
	order_event("kill", {"giant": b.id, "alpha": b.alpha})
	world.boss_died(b)
	_store_save()

func order_event(event: String, data: Dictionary) -> void:
	if order.is_empty():
		return
	var id: String = order.id
	match Orders.feed(order, event, data):
		"step":
			show_title("Etappe geschafft", Orders.text(order))
			GameLog.add("etappe", {"auftrag": id, "nummer": order.step, "zeit": int(hunt_time)})
		"done":
			order = {}
			save.credits += Orders.DEFS[id].credits
			popup(player.position + Vector3(0, 1, 0), "AUFTRAG ERFÜLLT +%d" % Orders.DEFS[id].credits, Kit.F10)
			GameLog.add("auftrag_erfuellt", {"auftrag": id, "zeit": int(hunt_time)})
			_store_save()

## Zähler für das Log: Schaden je Art, Ausweichen, Unterbrechungen und so weiter.
func count(what: String, amount := 1.0) -> void:
	tally[what] = tally.get(what, 0.0) + amount

func _tally() -> Dictionary:
	var out := {"blickrichtung": save.settings.facing}
	for k in tally:
		out[k] = roundi(tally[k])
	tally.clear()
	return out

func player_died() -> void:
	GameLog.add("tod", {"raum": room.data.name, "gegner": boss.tag() if boss else "", "waffe": player.weapon}.merged(_tally()))
	over = true
	var trip := player
	await get_tree().create_timer(1.4).timeout
	if player != trip or not is_instance_valid(trip):
		return
	var box := _panel("MONARC AUSGEFALLEN", "Gebrochene Teile bleiben dir. Zurück nach Hause.")
	_button(box, "Weiter", travel_home)

# ---------------------------------------------------------------- Zuhause

static func _per_weapon(value) -> Dictionary:
	var out := {}
	for id in Items.WEAPONS:
		out[id] = value.duplicate() if value is Array else value
	return out

func _equip() -> void:
	player.item = save.weapon
	player.weapon = Items.WEAPONS[save.weapon].class
	player.look = save.armor
	var mods: Array = save.slots[save.weapon]
	player.stats = Items.stats(save.weapon, save.levels[save.weapon], mods, Items.active_combos(mods), save.armor.values())
	player.max_hp = player.stats.hp
	player.repairs = 3 + player.stats.kits

## Nach Umbauten die Spielfigur neu aufbauen (Waffe kann wechseln).
func _refit() -> void:
	for c in Items.active_combos(save.slots[save.weapon]):
		if not c in save.found:
			save.found.append(c)
			GameLog.add("kombi_entdeckt", {"id": c})
	_store_save()
	var pos := player.position
	player.get_parent().remove_child(player)
	player.queue_free()
	player = Player.new()
	player.game = self
	_equip()
	player.hp = player.max_hp
	player.position = pos
	world.add_child(player)

## Werkbank: Aufträge und der Weg in die Schmiede.
func open_home() -> void:
	if room.id != "home" or travelling:
		return
	over = true
	if touch:
		touch.release_all()
		touch.visible = false
	var box := _panel("WERKBANK", "%s, %s · %d Credits" % [Items.WEAPONS[save.weapon].name, Items.TIERS[save.levels[save.weapon]].name, save.credits])
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	box.add_child(cols)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for c in [left, right]:
		c.add_theme_constant_override("separation", 8)
		cols.add_child(c)
	_label(left, "Aufträge", 20)
	for id in Orders.DEFS:
		var o: Dictionary = Orders.DEFS[id]
		var active: bool = order.get("id", "") == id
		_button(left, "Läuft: %s" % Orders.text(order) if active else "%s  (+%d)" % [o.name, o.credits], _accept_order.bind(id), 460).disabled = not order.is_empty()
	_label(right, "Ausrüstung", 20)
	var forge := _button(right, "SCHMIEDE" if save.tutorial else "Schmiede: erst am Prüfstand üben", open_forge, 360)
	forge.theme_type_variation = "Primary"
	forge.disabled = not save.tutorial
	forge.custom_minimum_size.y = 84
	if not save.tutorial:
		_button(right, "Einführung überspringen", _end_lessons.bind(true), 360)
	_button(right, "Kombos und Farben", open_guide.bind(player.weapon, open_home), 360)
	_button(right, "Einstellungen", open_settings.bind(open_home), 360)
	_button(right, "Log kopieren", open_log.bind(open_home), 360)
	_button(right, "Schließen", close_home, 360)

func open_forge() -> void:
	if menu:
		menu.queue_free()
	var f := Forge.new()
	f.game = self
	menu = f
	ui.add_child(f)
	f.open_tab("weapons")

func close_forge() -> void:
	open_home()

## Nach jedem Umbau das offene Menü neu zeichnen.
func _refresh() -> void:
	if menu is Forge:
		menu.rebuild()
	elif menu:
		open_home()

func close_home() -> void:
	if menu:
		menu.queue_free()
		menu = null
	if touch:
		touch.visible = true
	over = false

func owns(id: String) -> bool:
	return id in save.owned or (Items.WEAPONS.has(id) and not Items.WEAPONS[id].has("cost"))

func stock(item: String) -> int:
	return save.credits if item == "Credits" else save.materials.get(item, 0)

func can_pay(cost: Dictionary) -> bool:
	return cost.keys().all(func(k): return stock(k) >= cost[k])

func _pay(cost: Dictionary, sign_: int) -> void:
	for k in cost:
		if k == "Credits":
			save.credits -= cost[k] * sign_
		else:
			save.materials[k] = save.materials.get(k, 0) - cost[k] * sign_

## Waffe bauen oder eine Stufe höher schmieden.
func forge_weapon(id: String) -> void:
	_pay(Items.goal_cost({"tab": "weapons", "id": id}, save), 1)
	if owns(id):
		save.levels[id] += 1
	else:
		save.owned.append(id)
		save.levels[id] = 1  # aus Giant-Teilen: gleich gehärtet
		save.weapon = id
	_forged("weapons", id, {"stufe": Items.TIERS[save.levels[id]].name})

func forge_piece(id: String) -> void:
	_pay(Items.piece(id).cost, 1)
	save.owned.append(id)
	save.armor[id.split("_")[1]] = id
	_forged("armor", id, {})

func _craft(id: String) -> void:
	_pay(Items.RECIPES[id].cost, 1)
	save.owned.append(id)
	_forged("modules", id, {})

func _forged(tab: String, id: String, more: Dictionary) -> void:
	GameLog.add("gebaut", {"id": id}.merged(more))
	if save.pin == {"tab": tab, "id": id}:
		save.pin = {}
	vibrate(40)
	_refit()
	_refresh()

func wear_piece(id: String) -> void:
	var slot: String = id.split("_")[1]
	if save.armor.get(slot, "") == id:
		save.armor.erase(slot)
	else:
		save.armor[slot] = id
	GameLog.add("ruestung", {"angelegt": save.armor.values()})
	_refit()
	_refresh()

## Gibt alles zurück, kostet nur ein paar Credits.
func _dismantle(id: String) -> void:
	_pay(Items.RECIPES[id].cost if Items.RECIPES.has(id) else Items.piece(id).cost, -1)
	save.credits -= Items.DISMANTLE_COST
	save.owned.erase(id)
	for w in save.slots:
		save.slots[w].erase(id)
	for slot in save.armor.keys():
		if save.armor[slot] == id:
			save.armor.erase(slot)
	GameLog.add("zerlegt", {"id": id})
	_refit()
	_refresh()

func _toggle(id: String) -> void:
	var slot: Array = save.slots[save.weapon]
	if id in slot:
		slot.erase(id)
	else:
		slot.append(id)
	GameLog.add("module", {"waffe": save.weapon, "aktiv": slot})
	_refit()
	_refresh()

func _pick_weapon(id: String) -> void:
	save.weapon = id
	GameLog.add("waffe", {"waffe": save.weapon})
	_refit()
	_refresh()

func pin_goal(goal: Dictionary) -> void:
	save.pin = goal
	_store_save()
	_refresh()

## Material aus einer Fundstelle.
func found(item: String, count: int) -> void:
	gain(item, count + player.stats.scavenge)
	GameLog.add("fund", {"material": item})
	order_event("find", {"item": item})

# ---------------------------------------------------------------- Einführung

## Am Prüfstand, nur bei neuem Spielstand: [Text, geschafft?].
var LESSONS := [
	["Lauf zum Prüfstand, dem Übungsgegner rechts oben", func(): return Kit.flat(player.position - _stand().position).length() < 4.5],
	["SCHLAG halten: Das zieht die Waffe und führt die Kombo", func(): return player.hits >= 6],
	["Ausweichen, der Knopf darüber: aus einem Treffer raus oder durch ihn hindurch", func(): return player.dodges >= 2],
	["Lauf um ihn herum und schlag die gelbe Platte ◆ oder den Kabelarm ✂ ab", func(): return _stand().broken("plate") or _stand().broken("cable")],
]

func _stand() -> Boss:
	return world.bosses.filter(func(b): return b.def.has("practice"))[0]

func lesson_text() -> String:
	return "" if save.tutorial or room.id != "home" else "%d/%d  %s" % [lesson + 1, LESSONS.size(), LESSONS[lesson][0]]

func _teach() -> void:
	if save.tutorial or room.id != "home" or over or not world.bosses.any(func(b): return b.def.has("practice")):
		return
	if LESSONS[lesson][1].call():
		lesson += 1
		vibrate(30)
		if lesson >= LESSONS.size():
			_end_lessons(false)

func _end_lessons(skipped: bool) -> void:
	lesson = 0
	save.tutorial = true
	GameLog.add("einfuehrung", {"uebersprungen": skipped})
	for item in {"Legierung": 4, "Kristall": 3, "Schrott": 4}:
		save.materials[item] = save.materials.get(item, 0) + {"Legierung": 4, "Kristall": 3, "Schrott": 4}[item]
	_store_save()
	if skipped:
		_refresh()
	else:
		show_title("Schmiede offen", "An der Werkbank. Ein paar Vorräte liegen schon bereit")

func _accept_order(id: String) -> void:
	order = Orders.begin(id)
	hunt_time = 0.0
	GameLog.add("auftrag", {"auftrag": id})
	open_home()

## Log kopieren und danach auf Wunsch leeren, damit beim nächsten Mal nur Neues drinsteht.
func open_log(back: Callable) -> void:
	var text := GameLog.export_text()
	DisplayServer.clipboard_set(text)
	var box := _panel("LOG KOPIERT", "%d Zeilen liegen in der Zwischenablage.\nErst einfügen und abschicken, dann löschen." % (text.count("\n") - 1))
	_button(box, "Bisheriges Log löschen", func():
		GameLog.clear({"waffe": save.weapon, "stufe": save.levels[save.weapon]})
		var done := _panel("LOG GELÖSCHT", "Ab jetzt wird neu aufgezeichnet.")
		_button(done, "Zurück", back), 420)
	_button(box, "Behalten", back, 420)

func _panel(title: String, text: String) -> VBoxContainer:
	if menu:
		menu.queue_free()
	menu = CenterContainer.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu)
	ui.move_child(menu, -1)
	menu.theme = Look.theme()
	var panel := PanelContainer.new()
	menu.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	_label(box, title, 30)
	_label(box, text, 18)
	return box

func _label(parent: Node, text: String, size_px: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Kit.INK)
	l.add_theme_font_size_override("font_size", size_px)
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, action: Callable, width := 320) -> Button:
	var b := Button.new()
	b.text = text
	b.mouse_filter = Control.MOUSE_FILTER_PASS  # Liste bleibt wischbar
	b.custom_minimum_size = Vector2(width, 56 if use_touch else 46)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(action, CONNECT_DEFERRED)
	parent.add_child(b)
	if not use_touch and parent.get_viewport().gui_get_focus_owner() == null:
		b.grab_focus.call_deferred()
	return b

func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if data is Dictionary:
		for k in save:
			if not data.has(k):
				continue
			if save[k] is Dictionary:  # neue Einträge späterer Versionen behalten ihre Vorgabe
				save[k].merge(data[k], true)
			else:
				save[k] = data[k]
		if not data.has("format"):
			Items.convert(save)
			save.tutorial = save.visited.size() > 1
		for k in save.materials.keys():
			save.materials[k] = int(save.materials[k])
			if Items.RENAMED.has(k):
				save.materials[Items.RENAMED[k]] = int(save.materials.get(Items.RENAMED[k], 0)) + save.materials[k]
				save.materials.erase(k)
		for k in save.levels:
			save.levels[k] = int(save.levels[k])
		save.credits = int(save.credits)

func _store_save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(save))

# ---------------------------------------------------------------- Pause

func pause() -> void:
	if over or get_tree().paused:
		return
	if touch:
		touch.release_all()
		touch.visible = false
	get_tree().paused = true
	_pause_menu()

func _pause_menu() -> void:
	var box := _panel("PAUSE", "Die Jagd ist angehalten.")
	_button(box, "Weiter", resume)
	_button(box, "Log kopieren", open_log.bind(_pause_menu))
	_button(box, "Kombos und Farben", open_guide.bind(player.weapon, _pause_menu))
	_button(box, "Einstellungen", open_settings.bind(_pause_menu))
	_button(box, "Heimkehren", travel_home)

## Was die Farben im Kampf bedeuten: [Farbe, Name, Erklärung].
var COLORS := [
	[Damage.COLORS.slash, "Blau: Schnitt", "Schadenszahl und Schwung. Trennt Teile mit ✂ ab."],
	[Damage.COLORS["break"], "Gelb: Bruch", "Schadenszahl und Schwung. Bricht Teile mit ◆."],
	[Damage.COLORS.core, "Rot: Kern", "Schadenszahl und Schwung. Nimmt am meisten Leben,\nan offenen Stellen doppelt."],
	[Kit.STEEL, "Blasse Zahl", "Diese Art taugt für dieses Teil kaum."],
	[Kit.ENEMY, "Orange am Giant", "Offene Stelle, hier ist ein Teil ab."],
	[Kit.PHASE, "Türkis am Giant", "Er lädt auf. Ring am Boden: jetzt unterbrechen! Auch im Sprung."],
	[Kit.DANGER, "Rot am Boden", "Hier trifft gleich sein Angriff."],
	[Kit.FIRE, "Feuerrot", "Feuer: Der Giant brennt, oder du. Ausweichen löscht."],
	[Color.WHITE, "✂ oder ◆ über einem Teil", "Das trifft dein nächster Schlag."],
]

## Kombo-Tabelle je Waffe und Farben. page = Waffe oder "colors", back = Menü, in das man zurückkehrt.
func open_guide(page: String, back: Callable) -> void:
	var box := _panel("KOMBOS UND FARBEN", "L = SCHLAG · S = SCHWER · D = %s · F = Fähigkeit" % "/".join(["DASH", "ROLLE"]))
	var tabs := HBoxContainer.new()
	box.add_child(tabs)
	for id in Weapons.DEFS:
		_button(tabs, Weapons.DEFS[id].short, open_guide.bind(id, back), 190).disabled = id == page
	_button(tabs, "Farben", open_guide.bind("colors", back), 190).disabled = page == "colors"
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", 18)
	table.add_theme_constant_override("v_separation", 7)
	table.custom_minimum_size.y = 400
	box.add_child(table)
	var rows: Array = COLORS.map(func(c): return [c[1], c[2], c[0]]) if page == "colors" else Weapons.GUIDE[page].map(func(g): return [g[0], g[1], Damage.COLORS.get(g[2])])
	for row in rows:
		var chip := Panel.new()
		chip.custom_minimum_size = Vector2(22, 22)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var style := StyleBoxFlat.new()
		style.bg_color = row[2] if row[2] != null else Color.TRANSPARENT
		style.border_color = Kit.INK if row[2] != null else Color.TRANSPARENT
		style.set_border_width_all(2)
		chip.add_theme_stylebox_override("panel", style)
		table.add_child(chip)
		_label(table, row[0], 19).custom_minimum_size.x = 190
		_label(table, row[1], 17).custom_minimum_size.x = 640
	_button(box, "Zurück", back)

## back = Menü, in das man zurückkehrt.
func open_settings(back: Callable) -> void:
	var box := _panel("EINSTELLUNGEN", "Gelten sofort und bleiben gespeichert.")
	for key in SETTINGS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		box.add_child(row)
		_button(row, "Ein" if save.settings[key] else "Aus", _flip_setting.bind(key, back), 110)
		var text := _label(row, SETTINGS[key][0] + ("\n" + SETTINGS[key][1] if SETTINGS[key][1] else ""), 17)
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_button(box, "Zurück", back)

func _flip_setting(key: String, back: Callable) -> void:
	save.settings[key] = not save.settings[key]
	GameLog.add("einstellung", {"id": key, "an": save.settings[key]})
	_store_save()
	open_settings(back)

func resume() -> void:
	if menu:
		menu.queue_free()
		menu = null
	if touch:
		touch.visible = true
	get_tree().paused = false

## Android-Zurück und Wechsel in den Hintergrund.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and travelling:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if get_tree().paused:
			resume()
		elif not over:
			pause()
		elif menu and room.id == "home" and player.state != "dead":
			close_home()
		else:
			get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		pause()

func vibrate(ms: int) -> void:
	if save.settings.vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

# ---------------------------------------------------------------- Laufend

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and abs(event.axis_value) > 0.4):
		using_pad = true
	elif event is InputEventKey or event is InputEventMouse:
		using_pad = false
	# Mausklicks nur im Spiel; aus Touch emulierte Klicks ignorieren.
	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var action := "attack" if event.button_index == MOUSE_BUTTON_LEFT else ("heavy" if event.button_index == MOUSE_BUTTON_RIGHT else "")
		if action != "":
			if event.pressed:
				Input.action_press(action)
			else:
				Input.action_release(action)
	if event.is_action_pressed("camp"):
		_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	if event.is_action_pressed("use") and not over:
		open_home()

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if not over:
		_mark_targets()
		_teach()
		hunt_time += delta
		world.update(delta, cam_focus)
		title.time -= delta
		fps_timer += delta
		if fps_timer > 30.0:
			fps_timer = 0.0
			GameLog.add("fps", {"fps": Engine.get_frames_per_second(), "raum": room.data.name})
	if home_button:
		home_button.visible = room.id == "home" and not over
	shake_amount = max(0.0, shake_amount - delta * 1.8)
	# Hintergrund gleitet in die Stimmung des neuen Raums.
	env.background_color = env.background_color.lerp(Color(room.data.sky), 1.0 - exp(-1.8 * delta))
	if not travelling or not over:
		cam_focus = cam_focus.lerp(_camera_goal(delta), 1.0 - exp(-7.0 * delta))
	_move_camera()

## Etwas voraus in Laufrichtung; im Kampf schwenkt sie weich zwischen Spieler und Giant.
func _camera_goal(delta: float) -> Vector3:
	var fight := fighting()
	if fight:
		cam_offset = Kit.flat(boss.position - player.position) * (0.45 if use_touch else 0.35)
		if use_touch:
			# Die Daumen verdecken den unteren Rand: Kampf in die obere Bildmitte rücken,
			# umso mehr, je weiter unten der Giant steht.
			var down := Vector3(0, 0, 1).rotated(Vector3.UP, CAM_YAW)
			var below := clampf(cam_offset.dot(down) / 4.0, 0.0, 1.0)
			cam_offset += down * (0.8 + 2.4 * below)
	cam_boss = move_toward(cam_boss, 1.0 if fight else 0.0, delta * 1.1)
	var ahead := player.facing * 2.2 if player.moving else Vector3.ZERO
	return player.position + ahead.lerp(cam_offset, smoothstep(0.0, 1.0, cam_boss))

## Kämpft gerade ein Giant in der Nähe?
func fighting() -> bool:
	return boss != null and not boss.state in ["roam", "dead"] and Kit.flat(boss.position - player.position).length() < 18.0

func snap_camera() -> void:
	cam_focus = player.position
	cam_boss = 0.0
	env.background_color = Color(room.data.sky)
	_move_camera()

func _player_on_screen() -> Vector2:
	return cam.unproject_position(player.position + Vector3(0, 0.8, 0))

func _move_camera() -> void:
	cam.position = cam_focus + cam.basis.z * 60.0
	var wobble := shake_amount * 0.4 if save.settings.shake else 0.0
	cam.h_offset = randf_range(-1, 1) * wobble
	cam.v_offset = randf_range(-1, 1) * wobble

func by_mouse() -> bool:
	return not use_touch and not using_pad

## Wohin geht der nächste Schlag? type = Schadensart, reach = Reichweite samt Ausfallschritt,
## help = so viele Grad neben dem Stick darf ein passendes Teil noch liegen. ZERO = Blick behalten.
## Maus: zum Zeiger. Touch/Pad: mit Stick in dessen Richtung, ohne Stick zum passenden Teil.
func aim_direction(p: Player, type: String, reach: float, help := 40.0) -> Vector3:
	if not by_mouse():
		var stick := p._move_input().normalized()
		if save.settings.facing:
			return stick
		var best := []
		for b in world.bosses:
			if b.state != "dead" and (stick == Vector3.ZERO or help > 0.0):
				var found: Array = b.aim_spot(p.position, stick, type, reach, help)
				if found and (best.is_empty() or found[0] < best[0]):
					best = found
		for c in critters:
			var to := Kit.flat(c.position - p.position)
			var d: float = to.length()
			if d < Boss.AIM_RANGE and (best.is_empty() or d < best[0]) and (stick == Vector3.ZERO or stick.angle_to(to) < deg_to_rad(help + 15.0)):
				best = [d, to.normalized()]
		if best.is_empty() and not fighting():
			for f in world.finds:
				var to := Kit.flat(f.position - p.position)
				if to.length() < 4.0 and (stick == Vector3.ZERO or stick.angle_to(to) < deg_to_rad(50)) and (best.is_empty() or to.length() < best[0]):
					best = [to.length(), to.normalized()]
		return stick if best.is_empty() else best[1]
	var mouse := get_viewport().get_mouse_position()
	var hit = Plane(Vector3.UP, 1.0).intersects_ray(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse))
	return Vector3.ZERO if hit == null else Kit.flat(hit - p.position).normalized()

## Teile, die der nächste leichte oder schwere Schlag träfe, bekommen ein kleines Zeichen.
func _mark_targets() -> void:
	if Engine.get_process_frames() % 4 != 0:
		return
	for b in world.bosses:
		b.marks.clear()
	if not player.drawn:
		return
	for a in player.next_attacks():
		var type := Damage.main_type(player._mix(a))
		var dir := aim_direction(player, type, a.range + a.lunge, Weapons.DEFS[player.weapon].aim)
		if dir == Vector3.ZERO:
			dir = player.facing
		for b in world.bosses:
			if b.state == "dead":
				continue
			var place: String = b.pick(player.position, dir, {"reach": a.range + a.lunge, "arc": a.arc}, type)
			if place != "" and b._suits(place, type):
				b.marks[place] = true

# ---------------------------------------------------------------- Effekte

func shake(amount: float) -> void:
	shake_amount = max(shake_amount, amount)

func hitstop(time: float) -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(time, true, false, true).timeout
	Engine.time_scale = 1.0

## Schadenszahlen in der Farbe der Schadensart. big: 0 normal, 1 offene Stelle, 2 kritisch.
func popup(pos: Vector3, text: String, color: Color, big := 0) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.outline_modulate = Kit.INK
	l.outline_size = 14
	l.font_size = [64 if text.length() < 8 else 72, 84, 112][big]
	l.pixel_size = 0.009
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos + Vector3(0, 3.0, 0)
	# Schadenszahlen abwechselnd nach links und rechts fächern, sonst stapeln sie sich.
	if big > 0 or text.is_valid_int():
		popup_side = -popup_side
		l.position += cam.basis.x * popup_side * randf_range(0.3, 1.5) + Vector3(0, randf_range(-0.5, 0.7), 0)
	world.add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "position:y", l.position.y + 1.4, 0.7)
	t.tween_callback(l.queue_free)

func _fade(node: MeshInstance3D, time: float) -> void:
	var t := node.create_tween()
	t.tween_property(node.material_override, "albedo_color:a", 0.0, time)
	t.tween_callback(node.queue_free)

## Hieb als Sichel: außen genau die Reichweite, an den Enden spitz.
## Hieb als Sichel, die in Schwungrichtung durchzieht. way = Drehsinn, tilt = wie steil (0 = waagerecht, 1.2 = von oben).
func swing(pos: Vector3, dir: Vector3, reach: float, arc: float, color: Color, way := 1.0, tilt := 0.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 28
	var a := deg_to_rad(arc)
	var lift := 0.45 if tilt > 0.8 else 0.0  # steile Hiebe enden am Boden statt darunter
	for i in steps:
		for c in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
			var k: float = float(i + c[0]) / steps
			var thick: float = 0.46 * (1.0 if arc >= 360.0 else pow(sin(PI * clampf(k, 0.001, 0.999)), 0.6))
			var at := a * (k - 0.5) * way + lift
			st.set_uv(Vector2(k, c[1]))
			st.add_vertex(Vector3(sin(at), 0, cos(at)) * reach * (1.0 if c[1] == 1 else 1.0 - thick))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = SLASH
	mat.set_shader_parameter("tone", Color(color, 1.0))
	m.material_override = mat
	world.add_child(m)
	m.position = pos + Vector3(0, 0.95, 0)
	m.basis = Basis(Vector3.UP, Kit.yaw(dir)) * Basis(Vector3.BACK, tilt)
	var t := m.create_tween()
	t.tween_method(func(v: float): mat.set_shader_parameter("front", v), 0.4, 2.0, 0.26)
	t.tween_callback(m.queue_free)

var _puff: ArrayMesh

## Staubwölkchen: quellen auf, steigen etwas und schrumpfen weg. away = Richtung, in die sie ziehen.
func dust(pos: Vector3, size: float, count := 1, away := Vector3.ZERO) -> void:
	if _puff == null:
		var b := Kit.Batch.new()
		b.ball(Vector3.ONE, Color.WHITE, Vector3.ZERO)
		_puff = ArrayMesh.new()
		b.into(_puff)
	var mat := Kit.mat(room.ground.lightened(0.22), 0.0, true)
	for i in count:
		var n := MeshInstance3D.new()
		n.mesh = _puff
		n.material_override = mat
		world.add_child(n)
		var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		var big := size * randf_range(0.7, 1.15)
		n.position = pos + side * size * (0.3 if count == 1 else 0.9) + Vector3(0, big * 0.3, 0)
		n.rotation.y = randf() * TAU
		n.scale = Vector3.ONE * big * 0.4
		var t := n.create_tween()
		t.tween_property(n, "position", n.position + away * randf_range(0.5, 1.0) + side * size * 0.8 + Vector3(0, big * 0.9, 0), 0.48).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_callback(n.queue_free)
		var g := n.create_tween()
		g.tween_property(n, "scale", Vector3(1.0, 0.75, 1.0) * big, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		g.tween_property(n, "scale", Vector3.ONE * 0.01, 0.34).set_ease(Tween.EASE_IN)

func ring(pos: Vector3, radius: float, color: Color) -> void:
	var s := Kit.sector(world, radius * 0.82, radius, 360, Color(color, 0.85))
	s.position = pos + Vector3(0, 0.12, 0)
	s.scale = Vector3(0.3, 1, 0.3)
	s.create_tween().tween_property(s, "scale", Vector3.ONE, 0.15)
	_fade(s, 0.35)

## Funken: längliche Splitter, die in Flugrichtung zeigen und im Fallen verglühen.
func burst(pos: Vector3, color: Color, count: int) -> void:
	for i in count:
		var v := Vector3(randf_range(-1, 1), randf_range(0.1, 0.9), randf_range(-1, 1)).normalized() * randf_range(1.6, 4.2)
		var w := randf_range(0.05, 0.12)
		var b := Kit.box(world, Vector3(w, w, randf_range(0.3, 0.75)), color.lerp(Color.WHITE, randf_range(0.0, 0.5)), pos, 0.0, true)
		b.basis = Basis.looking_at(v, Vector3.UP if absf(v.normalized().y) < 0.95 else Vector3.RIGHT)
		var t := b.create_tween()
		t.tween_method(func(k: float):
			var out := 1.0 - (1.0 - k) * (1.0 - k)
			b.position = Vector3(pos.x + v.x * 0.8 * out, maxf(0.05, pos.y + v.y * k - (pos.y + v.y) * k * k), pos.z + v.z * 0.8 * out)
			b.scale = Vector3.ONE * (1.0 - 0.8 * k * k), 0.0, 1.0, 0.45)
		t.tween_callback(b.queue_free)
