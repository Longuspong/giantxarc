extends Node3D
## Spielablauf: Zuhause (bauen, Auftrag) -> Welt erkunden -> jagen -> heim.
## Räume, Gänge, Nest und Gegner liegen in world.gd.

const CAM_YAW := PI / 4.0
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
var save := {"materials": {}, "credits": 30, "levels": {"blades": 0, "sword": 0, "hammer": 0},
	"owned": [], "slots": {"blades": [], "sword": [], "hammer": []}, "found": [], "weapon": "blades", "visited": ["home"],
	"seen": {},  # wie oft ein Giant-Angriff schon gezeigt wurde, siehe Boss.TEACH
	"settings": {"facing": false, "vibration": true, "shake": true, "areas": false, "outlines": false}}
const SETTINGS := {
	"facing": ["Schläge ganz frei", "Aus: Schläge gehen in Stickrichtung, ein passendes Teil knapp daneben zieht sie zu sich. Ohne Stick suchen sie es selbst.\nEin: Schläge gehen immer genau dahin, wohin du schaust."],
	"areas": ["Bodenflächen immer anzeigen", "Aus: Rote Flächen nur bei Flächenangriffen und solange ein Angriff neu ist."],
	"outlines": ["Umrisse der Giants zeigen", "Zum Testen: blau Körper, gelb ◆, hellblau ✂, orange offen."],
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
	if r.id == "home" and (player.hp < player.max_hp or player.repairs < 3):
		player.hp = player.max_hp
		player.repairs = 3
		popup(player.position, "Erholt", Kit.CHROME)

func show_title(text: String, sub := "") -> void:
	title = {"text": text, "sub": sub, "time": 2.6}

func critter_died(c: Critter) -> void:
	world.critter_died(c)
	gain("Schrott", 1)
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

func _equip() -> void:
	player.weapon = save.weapon
	var mods: Array = save.slots[save.weapon]
	player.stats = Items.stats(save.weapon, save.levels[save.weapon], mods, Items.active_combos(mods), save.owned)
	player.max_hp = player.stats.hp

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

func open_home() -> void:
	if room.id != "home" or travelling:
		return
	over = true
	if touch:
		touch.release_all()
		touch.visible = false
	var stock := []
	for k in save.materials:
		if save.materials[k] > 0:
			stock.append("%s ×%d" % [k, save.materials[k]])
	var box := _panel("WERKBANK", "Credits %d · %s" % [save.credits, ", ".join(stock) if stock else "noch keine Teile"])
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	box.add_child(cols)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	cols.add_child(left)
	cols.add_child(right)
	var w: String = save.weapon
	var level: int = save.levels[w]
	_label(left, "%s +%d · Module %d/%d" % [Weapons.DEFS[w].name, level, save.slots[w].size(), Items.SLOTS], 22)
	var info := _label(left, Weapons.DEFS[w].desc, 15)
	info.custom_minimum_size.x = 320
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var rack := HBoxContainer.new()
	left.add_child(rack)
	for id in Weapons.DEFS:
		_button(rack, Weapons.DEFS[id].short, _pick_weapon.bind(id), 104).disabled = id == w
	var up := _button(left, "Aufwerten (%d Schrott)" % Items.upgrade_cost(level).Schrott if level < Items.UPGRADE_MAX else "Maximal", _upgrade)
	up.disabled = level >= Items.UPGRADE_MAX or not _can_pay(Items.upgrade_cost(level))
	for id in Orders.DEFS:
		var o: Dictionary = Orders.DEFS[id]
		var active: bool = order.get("id", "") == id
		_button(left, "Auftrag läuft" if active else "Auftrag: %s (+%d)" % [o.name, o.credits], _accept_order.bind(id)).disabled = not order.is_empty()
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560, 430)
	right.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for id in Items.RECIPES:
		var r: Dictionary = Items.RECIPES[id]
		var owned: bool = id in save.owned
		var cost := ", ".join(r.cost.keys().map(func(k): return "%d %s" % [r.cost[k], k]))
		_label(list, "%s · %s\n%s" % [r.name, r.desc, "gebaut" if owned else cost], 15)
		var row := HBoxContainer.new()
		list.add_child(row)
		if not owned:
			_button(row, "Bauen", _craft.bind(id), 160).disabled = not _can_pay(r.cost)
			continue
		if r.type == "module":
			var on: bool = id in save.slots[w]
			_button(row, "Ausbauen" if on else "Einbauen", _toggle.bind(id), 160).disabled = not on and save.slots[w].size() >= Items.SLOTS
		_button(row, "Zerlegen (%d)" % Items.DISMANTLE_COST, _dismantle.bind(id), 200).disabled = save.credits < Items.DISMANTLE_COST
	var names := Items.COMBOS.keys().map(func(c): return "%s: %s" % [Items.COMBOS[c].name, Items.COMBOS[c].desc] if c in save.found else "???")
	var codex := _label(list, "Logbuch · Kombinationen\n" + "\n".join(names), 15)
	codex.custom_minimum_size.x = 520
	codex.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var foot := HBoxContainer.new()
	box.add_child(foot)
	_button(foot, "Log kopieren", _copy_log, 190)
	_button(foot, "Kombos und Farben", open_guide.bind(save.weapon, open_home), 230)
	_button(foot, "Einstellungen", open_settings.bind(open_home), 190)
	_button(foot, "Schließen", close_home, 260)

func close_home() -> void:
	if menu:
		menu.queue_free()
		menu = null
	if touch:
		touch.visible = true
	over = false

func _can_pay(cost: Dictionary) -> bool:
	return cost.keys().all(func(k): return save.materials.get(k, 0) >= cost[k])

func _pay(cost: Dictionary, sign_: int) -> void:
	for k in cost:
		save.materials[k] = save.materials.get(k, 0) - cost[k] * sign_

func _craft(id: String) -> void:
	_pay(Items.RECIPES[id].cost, 1)
	save.owned.append(id)
	GameLog.add("gebaut", {"id": id})
	_refit()
	open_home()

func _dismantle(id: String) -> void:
	_pay(Items.RECIPES[id].cost, -1)
	save.credits -= Items.DISMANTLE_COST
	save.owned.erase(id)
	for w in save.slots:
		save.slots[w].erase(id)
	GameLog.add("zerlegt", {"id": id})
	_refit()
	open_home()

func _toggle(id: String) -> void:
	var slot: Array = save.slots[save.weapon]
	if id in slot:
		slot.erase(id)
	else:
		slot.append(id)
	GameLog.add("module", {"waffe": save.weapon, "aktiv": slot})
	_refit()
	open_home()

func _pick_weapon(id: String) -> void:
	save.weapon = id
	GameLog.add("waffe", {"waffe": save.weapon})
	_refit()
	open_home()

func _upgrade() -> void:
	_pay(Items.upgrade_cost(save.levels[save.weapon]), 1)
	save.levels[save.weapon] += 1
	GameLog.add("aufgewertet", {"waffe": save.weapon, "stufe": save.levels[save.weapon]})
	_refit()
	open_home()

func _accept_order(id: String) -> void:
	order = Orders.begin(id)
	hunt_time = 0.0
	GameLog.add("auftrag", {"auftrag": id})
	open_home()

func _copy_log() -> void:
	DisplayServer.clipboard_set(GameLog.export_text())
	popup(player.position, "Log kopiert", Kit.F10)
	close_home()

func _panel(title: String, text: String) -> VBoxContainer:
	if menu:
		menu.queue_free()
	menu = CenterContainer.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu)
	ui.move_child(menu, -1)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fdf8ef")
	style.border_color = Kit.INK
	style.set_border_width_all(3)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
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
		for k in save.materials:
			save.materials[k] = int(save.materials[k])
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
	_button(box, "Log kopieren", func(): DisplayServer.clipboard_set(GameLog.export_text()))
	_button(box, "Kombos und Farben", open_guide.bind(save.weapon, _pause_menu))
	_button(box, "Einstellungen", open_settings.bind(_pause_menu))
	_button(box, "Heimkehren", travel_home)

## Was die Farben im Kampf bedeuten: [Farbe, Name, Erklärung].
var COLORS := [
	[Damage.COLORS.slash, "Blau: Schnitt", "Schadenszahl und Schwung. Trennt Teile mit ✂ ab."],
	[Damage.COLORS["break"], "Gelb: Bruch", "Schadenszahl und Schwung. Bricht Teile mit ◆."],
	[Damage.COLORS.core, "Rot: Kern", "Schadenszahl und Schwung. Nimmt am meisten Leben, an offenen Stellen doppelt."],
	[Kit.STEEL, "Blasse Zahl", "Diese Art taugt für dieses Teil kaum."],
	[Kit.ENEMY, "Orange am Giant", "Offene Stelle, hier ist ein Teil ab."],
	[Kit.PHASE, "Türkis am Giant", "Er lädt auf. Matt: gleich. Hell: jetzt unterbrechen. Auch im Sprung."],
	[Kit.DANGER, "Rot am Boden", "Hier trifft gleich sein Angriff."],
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
		var text := _label(table, row[1], 17)
		text.custom_minimum_size.x = 640
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
func swing(pos: Vector3, dir: Vector3, reach: float, arc: float, color: Color) -> void:
	var holder := Node3D.new()
	world.add_child(holder)
	holder.position = pos + Vector3(0, 0.95, 0)
	holder.rotation.y = Kit.yaw(dir)
	for layer in [[0.42, 1.0, Color(color, 0.7)], [0.16, 0.97, Color(1, 1, 1, 0.85)]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var steps := 24
		var a := deg_to_rad(arc)
		var edge := func(i: int, outer: bool) -> Vector3:
			var k := float(i) / steps
			var thick: float = layer[0] * (1.0 if arc >= 360.0 else pow(sin(PI * k), 0.7))
			var rad: float = reach * (layer[1] if outer else layer[1] - thick)
			return Vector3(sin(a * (k - 0.5)), 0, cos(a * (k - 0.5))) * rad
		for i in steps:
			for v in [edge.call(i, false), edge.call(i, true), edge.call(i + 1, true), edge.call(i, false), edge.call(i + 1, true), edge.call(i + 1, false)]:
				st.add_vertex(v)
		var m := Kit.mesh(holder, st.commit(), layer[2], Vector3(0, 0.02 if layer[0] < 0.3 else 0.0, 0), 0.0)
		m.create_tween().tween_property(m.material_override, "albedo_color:a", 0.0, 0.2)
	var t := holder.create_tween()
	t.tween_interval(0.21)
	t.tween_callback(holder.queue_free)

func ring(pos: Vector3, radius: float, color: Color) -> void:
	var s := Kit.sector(world, radius * 0.82, radius, 360, Color(color, 0.85))
	s.position = pos + Vector3(0, 0.12, 0)
	s.scale = Vector3(0.3, 1, 0.3)
	s.create_tween().tween_property(s, "scale", Vector3.ONE, 0.15)
	_fade(s, 0.35)

func burst(pos: Vector3, color: Color, count: int) -> void:
	for i in count:
		var b := Kit.box(world, Vector3.ONE * randf_range(0.12, 0.35), color, pos, 0.02, true)
		var v := Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		var t := b.create_tween().set_parallel()
		t.tween_property(b, "position", pos + v - Vector3(0, pos.y - 0.2, 0), 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_property(b, "rotation", v, 0.6)
		t.chain().tween_callback(b.queue_free)
