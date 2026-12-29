extends Node3D
## Spielablauf: Zuhause (bauen, Auftrag) -> Welt erkunden -> jagen -> heim.

const CAM_YAW := PI / 4.0
const SAVE_PATH := "user://save2.json"
const GIANT_STAY := 45.0
const RESPAWN := 90.0

var player: Player
var critters: Array = []
var boss: Boss
var hud: Hud
var touch: TouchControls
var cam: Camera3D
var ui: CanvasLayer
var menu: Control
var over := true
var hunt_time := 0.0
var hunt_id := 0
var shake_amount := 0.0
var pylons: Array = []
var world: Node3D
var use_touch := false
var using_pad := false
var save := {"materials": {}, "credits": 30, "levels": {"blades": 0, "hammer": 0},
	"owned": [], "slots": {"blades": [], "hammer": []}, "found": [], "weapon": "blades"}
var room := {}          # aktueller Raum
var room_id := ""       # Oberwelt-Schlüssel, im Nest ""
var nest: Array = []
var nest_spot := ""
var nest_depth := -1
var gates: Array = []   # {"pos", "dir", "to"}
var gate_lock := 0.0
var giant := {}         # Zustand des wandernden Giants
var order_active := false
var rng := RandomNumberGenerator.new()
var fps_timer := 0.0
var home_button: Button

func _ready() -> void:
	_setup_input()
	_load_save()
	rng.randomize()
	GameLog.add("start", {"waffe": save.weapon})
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
	new_trip()

# ---------------------------------------------------------------- Aufbau

func _setup_input() -> void:
	var keys := {
		"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN],
		"attack": [KEY_J], "heavy": [KEY_K], "dodge": [KEY_SPACE], "module": [KEY_Q], "repair": [KEY_E], "camp": [KEY_ESCAPE], "use": [KEY_F],
	}
	var pad := {"attack": JOY_BUTTON_X, "heavy": JOY_BUTTON_Y, "dodge": JOY_BUTTON_A, "module": JOY_BUTTON_RIGHT_SHOULDER, "repair": JOY_BUTTON_B, "camp": JOY_BUTTON_START}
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
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("8f846c")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("fdf8ef")
	env.environment.ambient_light_energy = 0.45
	add_child(env)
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
	_move_camera(Vector3.ZERO)

# ---------------------------------------------------------------- Ausflug und Räume

## Start zuhause: Nest und Giant werden neu verteilt.
func new_trip() -> void:
	_clear_all()
	nest = Rooms.build_nest(rng)
	nest_spot = Rooms.NEST_SPOTS[rng.randi() % Rooms.NEST_SPOTS.size()]
	giant = {"step": rng.randi() % Rooms.ROUTE.size(), "timer": GIANT_STAY, "hp": -1.0, "broken": [], "dead": 0.0}
	GameLog.add("ausflug", {"nest": nest_spot, "giant": Rooms.ROUTE[giant.step]})
	player = Player.new()
	player.game = self
	_equip()
	player.hp = player.max_hp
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
	enter_room("home", -1, "")

func _clear_all() -> void:
	over = true
	Engine.time_scale = 1.0
	get_tree().paused = false
	if player and is_instance_valid(player) and player.get_parent():
		player.get_parent().remove_child(player)
	for n in [menu, hud, touch, player, world]:
		if n and is_instance_valid(n):
			n.queue_free()
	menu = null
	hud = null
	touch = null
	player = null
	boss = null
	critters.clear()
	world = null
	order_active = false

## Raum wechseln. from_dir = Seite, durch die man hereinkommt ("" = Mitte).
func enter_room(id: String, depth: int, from_dir: String) -> void:
	_store_giant()
	if player.get_parent():
		player.get_parent().remove_child(player)
	if world:
		world.queue_free()
	boss = null
	critters.clear()
	room_id = id
	nest_depth = depth
	room = nest[depth] if depth >= 0 else Rooms.WORLD[id]
	_build_room()
	world.add_child(player)
	player.position = Vector3.ZERO if from_dir == "" else _gate_pos(from_dir) * ((room.radius - 3.5) / room.radius)
	if id == "home" and from_dir == "":
		player.position = Vector3(1.5, 0, 1.5)
	gate_lock = 0.6
	_spawn_enemy()
	GameLog.add("raum", {"id": id if depth < 0 else "nest%d" % (depth + 1)})

func _gate_pos(dir: String) -> Vector3:
	var d: Vector2i = Rooms.DIRS[dir]
	return Vector3(d.x, 0, -d.y).rotated(Vector3.UP, CAM_YAW) * room.radius

func _build_room() -> void:
	world = Node3D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	pylons.clear()
	gates.clear()
	var r: float = room.radius
	Kit.cyl(world, r + 0.8, 1.0, Color(room.ground), Vector3(0, -0.5, 0), 32, 0.12)
	for k in [0.3, 0.65, 0.98]:
		Kit.sector(world, r * k, r * k + 0.12, 360, Color(room.ground).darkened(0.12), 64).position.y = 0.01
	var deco := RandomNumberGenerator.new()
	deco.seed = hash(room.name)
	for i in int(r * 1.3):
		var a := TAU * i / int(r * 1.3) + deco.randf() * 0.15
		var sz := Vector3(deco.randf_range(1, 3), deco.randf_range(0.6, 2.4), deco.randf_range(1, 2.5))
		var rim := Vector3(sin(a), 0, cos(a)) * (r + 1.8)
		var free := true
		for dir in Rooms.DIRS:
			if _has_exit(dir) and rim.distance_to(_gate_pos(dir)) < 4.5:
				free = false
		if free:
			Kit.box(world, sz, [Kit.STEEL, Kit.FRAME, Color("b9ab93")][i % 3], rim + Vector3(0, sz.y * 0.3 - 0.6, 0), 0.05).rotation.y = a
	for dir in Rooms.DIRS:
		if _has_exit(dir):
			_add_gate(dir, _gate_pos(dir) * ((r - 0.8) / r))
	for i in room.pylons:
		var a: float = TAU * i / room.pylons + PI / 3.0
		var n := Node3D.new()
		n.position = Vector3(sin(a), 0, cos(a)) * r * 0.55
		world.add_child(n)
		Kit.cyl(n, 1.0, 2.6, Kit.FRAME, Vector3(0, 1.3, 0), 6, 0.06)
		Kit.cyl(n, 1.04, 0.3, Kit.SHIELD, Vector3(0, 2.2, 0), 6, 0.0, true)
		pylons.append(n)
	_add_landmark(room.landmark, Vector3(-1, 0, -1).normalized() * r * 0.72)
	if nest_depth < 0 and room_id == nest_spot:
		var p := Vector3(1, 0, -1).normalized() * r * 0.45
		for k in 3:
			Kit.cyl(world, 2.2 - k * 0.6, 0.7, Color("5d5468").darkened(k * 0.2), p + Vector3(0, 0.35 + k * 0.6, 0), 6, 0.07)
		Kit.sector(world, 2.4, 2.9, 360, Color("7b61d1")).position += p
		gates.append({"pos": p, "dir": "nest", "range": 3.0})
	_add_tracks()

func _has_exit(dir: String) -> bool:
	if nest_depth >= 0:
		return dir == room.back or dir == room.next
	return Rooms.neighbor(room_id, dir) != ""

func _add_gate(dir: String, pos: Vector3) -> void:
	Kit.sector(world, 1.6, 2.1, 360, Kit.SHIELD).position += pos
	var side := pos.normalized().cross(Vector3.UP)
	for k in [-2.6, 2.6]:
		Kit.box(world, Vector3(0.6, 3.0, 0.6), Kit.FRAME, pos + side * k + Vector3(0, 1.5, 0), 0.05)
	gates.append({"pos": pos, "dir": dir, "range": 2.0})

func _add_landmark(kind: String, p: Vector3) -> void:
	match kind:
		"house":
			Kit.box(world, Vector3(4, 2.4, 3), Kit.CHROME, p + Vector3(0, 1.2, 0), 0.07)
			Kit.box(world, Vector3(4.4, 0.6, 3.4), Kit.PLAYER, p + Vector3(0, 2.7, 0), 0.07)
		"crane":
			Kit.box(world, Vector3(0.8, 7, 0.8), Kit.F10, p + Vector3(0, 3.5, 0), 0.07)
			Kit.box(world, Vector3(5, 0.6, 0.6), Kit.F10, p + Vector3(2, 6.8, 0), 0.07)
		"mast":
			Kit.cyl(world, 0.3, 8, Kit.CHROME, p + Vector3(0, 4, 0), 6, 0.07)
			Kit.cyl(world, 1.2, 0.3, Kit.SHIELD, p + Vector3(0, 7.5, 0), 6, 0.05, true)
		"tank":
			Kit.cyl(world, 2.2, 3.5, Color("7fa8ad"), p + Vector3(0, 1.75, 0), 10, 0.07)
		"rock":
			for k in 3:
				Kit.box(world, Vector3.ONE * (3.0 - k * 0.8), Color("8f6a58"), p + Vector3(k * 0.5, 1.0 + k * 1.6, 0), 0.07).rotation = Vector3(0.4 * k, k, 0.3)

## Spuren zum Ausgang, hinter dem der Giant gerade ist (nur im Nachbarraum).
func _add_tracks() -> void:
	if nest_depth >= 0 or giant.dead > 0.0:
		return
	for dir in Rooms.DIRS:
		if Rooms.neighbor(room_id, dir) == Rooms.ROUTE[giant.step]:
			var end := _gate_pos(dir)
			for k in 4:
				var mark := Kit.sector(world, 0.0, 0.45, 360, Color(Kit.ENEMY, 0.8), 6)
				mark.position += end * (0.35 + k * 0.12) + end.normalized().cross(Vector3.UP) * (0.5 if k % 2 == 0 else -0.5)

func _spawn_enemy() -> void:
	var variant := ""
	if nest_depth >= 0:
		variant = "" if room.get("cleared", false) else room.enemy
	elif giant.dead <= 0.0 and Rooms.ROUTE[giant.step] == room_id:
		variant = "giant"
	elif room_id in ["field", "basin"]:
		variant = "pack"
	if variant == "":
		return
	if variant == "pack":
		_spawn_pack()
		return
	boss = Boss.new()
	boss.game = self
	boss.variant = variant
	boss.position = Vector3(-4, 0, -4)
	boss.rotation.y = PI / 4.0
	boss.timer = 2.0
	world.add_child(boss)
	if variant == "giant":
		for id in giant.broken:
			boss._break(id, true)
		if giant.hp > 0.0:
			boss.hp = giant.hp
	GameLog.add("gegner", {"art": variant})

func _spawn_pack() -> void:
	var count := rng.randi_range(3, 5)
	for i in count:
		var c := Critter.new()
		c.game = self
		var a := TAU * i / count + rng.randf()
		c.position = Vector3(sin(a), 0, cos(a)) * rng.randf_range(3.0, 6.0)
		# Nicht direkt am Eingang auftauchen.
		if c.position.distance_to(player.position) < 5.0:
			c.position = -c.position
		world.add_child(c)
		critters.append(c)
	GameLog.add("gegner", {"art": "rudel", "anzahl": count})

func critter_died(c: Critter) -> void:
	critters.erase(c)
	gain("Schrott", 1)
	save.credits += 2
	GameLog.add("sieg", {"gegner": "schrottling"})
	if critters.is_empty() and nest_depth >= 0:
		room["cleared"] = true
	_store_save()

func _store_giant() -> void:
	if boss and is_instance_valid(boss):
		boss._clear_telegraphs()
		if boss.variant == "giant" and boss.state != "dead":
			giant.hp = boss.hp
			giant.broken = boss.parts.keys().filter(func(id): return boss.broken(id))

func _update_world(delta: float) -> void:
	gate_lock = max(0.0, gate_lock - delta)
	# Der Giant wandert auch, wenn sein Raum nicht gezeichnet wird.
	if giant.dead > 0.0:
		giant.dead -= delta
		if giant.dead <= 0.0:
			giant.hp = -1.0
			giant.broken = []
	elif not (boss and boss.variant == "giant"):
		giant.timer -= delta
		if giant.timer <= 0.0:
			giant.timer = GIANT_STAY
			giant.step = (giant.step + 1) % Rooms.ROUTE.size()
	if gate_lock > 0.0:
		return
	for g in gates:
		if Kit.flat(player.position - g.pos).length() < g.range:
			_use_gate(g.dir)
			return

func _use_gate(dir: String) -> void:
	var opposite := {"n": "s", "s": "n", "e": "w", "w": "e"}
	if dir == "nest":
		enter_room("", 0, nest[0].back)
	elif nest_depth < 0:
		enter_room(Rooms.neighbor(room_id, dir), -1, opposite[dir])
	elif dir == room.next:
		enter_room("", nest_depth + 1, nest[nest_depth + 1].back)
	elif nest_depth == 0:
		enter_room(nest_spot, -1, "")
	else:
		enter_room("", nest_depth - 1, nest[nest_depth - 1].next)

func home_direction() -> Vector2:
	var id := nest_spot if nest_depth >= 0 else room_id
	return Vector2(Rooms.WORLD.home.pos - Rooms.WORLD[id].pos)

# ---------------------------------------------------------------- Beute und Ereignisse

func part_factor(weapon: String, kind: String) -> float:
	var f: float = Items.AFFINITY[weapon][kind]
	if kind == "sever" and "saw" in player.mods:
		f += 0.4
	if kind == "break" and "ram" in player.mods:
		f += 0.4
	return f

func gain(item: String, count: int) -> void:
	save.materials[item] = save.materials.get(item, 0) + count
	popup(player.position, "+%d %s" % [count, item], Kit.CHROME)
	_store_save()

## Deterministisch: genau das gebrochene Teil, sofort und sicher.
func part_broken(b: Boss, id: String) -> void:
	GameLog.add("teil", {"teil": id, "gegner": b.variant, "waffe": player.weapon, "zeit": int(hunt_time)})
	gain(b.parts[id].drop, 1)

func enemy_died(b: Boss) -> void:
	GameLog.add("sieg", {"gegner": b.variant, "waffe": player.weapon, "leben": int(player.hp)})
	gain("Schrott", 5)
	gain("Alpha-Kern", 1)
	save.credits += 20
	if order_active:
		order_active = false
		save.credits += 60
		popup(player.position + Vector3(0, 1, 0), "AUFTRAG ERFÜLLT +60", Kit.F10)
		GameLog.add("auftrag_erfuellt", {"zeit": int(hunt_time)})
	if b.variant == "giant":
		giant.dead = RESPAWN
	if nest_depth >= 0:
		room["cleared"] = true
	_store_save()

func player_died() -> void:
	GameLog.add("tod", {"raum": room.name, "gegner": boss.variant if boss else ""})
	over = true
	var trip := player
	await get_tree().create_timer(1.4).timeout
	if player != trip or not is_instance_valid(trip):
		return
	var box := _panel("MONARC AUSGEFALLEN", "Gebrochene Teile bleiben dir. Zurück nach Hause.")
	_button(box, "Weiter", new_trip)

# ---------------------------------------------------------------- Zuhause

func _equip() -> void:
	player.weapon = save.weapon
	player.mods = save.slots[save.weapon]
	player.combos = _active_combos(player.mods)
	player.damage_mult = (1.0 + 0.08 * save.levels[save.weapon]) * (1.15 if "spike" in player.mods else 1.0)
	player.max_hp = 130.0 if "armor" in save.owned else 100.0

func _active_combos(mods: Array) -> Array:
	return Items.COMBOS.keys().filter(func(c): return Items.COMBOS[c].needs.all(func(m): return m in mods))

## Nach Umbauten die Spielfigur neu aufbauen (Waffe kann wechseln).
func _refit() -> void:
	for c in _active_combos(save.slots[save.weapon]):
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
	if room_id != "home":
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
	_button(left, "Waffe wechseln", _swap_weapon)
	var up := _button(left, "Aufwerten (%d Schrott)" % Items.upgrade_cost(level).Schrott if level < Items.UPGRADE_MAX else "Maximal", _upgrade)
	up.disabled = level >= Items.UPGRADE_MAX or not _can_pay(Items.upgrade_cost(level))
	_button(left, "Auftrag läuft" if order_active else "Auftrag annehmen (+60)", _accept_order).disabled = order_active
	_button(left, "Log kopieren", _copy_log)
	var names := Items.COMBOS.keys().map(func(c): return "%s: %s" % [Items.COMBOS[c].name, Items.COMBOS[c].desc] if c in save.found else "???")
	var codex := _label(left, "Logbuch\n" + "\n".join(names), 15)
	codex.custom_minimum_size.x = 320
	codex.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	_button(box, "Schließen", close_home)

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

func _swap_weapon() -> void:
	save.weapon = "hammer" if save.weapon == "blades" else "blades"
	GameLog.add("waffe", {"waffe": save.weapon})
	_refit()
	open_home()

func _upgrade() -> void:
	_pay(Items.upgrade_cost(save.levels[save.weapon]), 1)
	save.levels[save.weapon] += 1
	GameLog.add("aufgewertet", {"waffe": save.weapon, "stufe": save.levels[save.weapon]})
	_refit()
	open_home()

func _accept_order() -> void:
	order_active = true
	hunt_time = 0.0
	GameLog.add("auftrag")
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
			if data.has(k):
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
	var box := _panel("PAUSE", "Die Jagd ist angehalten.")
	_button(box, "Weiter", resume)
	_button(box, "Log kopieren", func(): DisplayServer.clipboard_set(GameLog.export_text()))
	_button(box, "Heimkehren", new_trip)

func resume() -> void:
	if menu:
		menu.queue_free()
		menu = null
	if touch:
		touch.visible = true
	get_tree().paused = false

## Android-Zurück und Wechsel in den Hintergrund.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if get_tree().paused:
			resume()
		elif not over:
			pause()
		elif menu and room_id == "home" and player.state != "dead":
			close_home()
		else:
			get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		pause()

func vibrate(ms: int) -> void:
	if OS.has_feature("mobile"):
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
		hunt_time += delta
		_update_world(delta)
		fps_timer += delta
		if fps_timer > 30.0:
			fps_timer = 0.0
			GameLog.add("fps", {"fps": Engine.get_frames_per_second(), "raum": room.name})
	if home_button:
		home_button.visible = room_id == "home" and not over
	shake_amount = max(0.0, shake_amount - delta * 1.8)
	var focus := Vector3.ZERO
	if player:
		focus = player.position
		if boss and is_instance_valid(boss) and boss.position.distance_to(player.position) < 16.0:
			focus = player.position.lerp(boss.position, 0.45 if use_touch else 0.35)
	_move_camera(focus)

func _move_camera(focus: Vector3) -> void:
	cam.position = focus + cam.basis.z * 60.0
	cam.h_offset = randf_range(-1, 1) * shake_amount * 0.4
	cam.v_offset = randf_range(-1, 1) * shake_amount * 0.4

## Maus: Richtung zum Zeiger. Touch/Pad: automatisch auf den nahen Boss.
func aim_direction(p: Player) -> Vector3:
	if use_touch or using_pad:
		var best := Vector3.ZERO
		var best_d := 7.5
		for t in critters + ([boss] if boss and boss.state != "dead" else []):
			var to := Kit.flat(t.position - p.position)
			var d: float = to.length() - (t.radius if t is Boss else 0.0)
			if d < best_d:
				best_d = d
				best = to.normalized()
		return best
	var mouse := get_viewport().get_mouse_position()
	var hit = Plane(Vector3.UP, 1.0).intersects_ray(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse))
	return Vector3.ZERO if hit == null else Kit.flat(hit - p.position).normalized()

func inside(pos: Vector3, radius: float) -> bool:
	return Kit.flat(pos).length() <= room.radius - radius

func confine(pos: Vector3, radius: float) -> Vector3:
	var f := Kit.flat(pos).limit_length(room.radius - radius)
	for n in pylons:
		var off: Vector3 = f - n.position
		if off.length() < 1.0 + radius:
			f = n.position + off.normalized() * (1.0 + radius)
	f.y = 0.0
	return f

func smash_pylon(pos: Vector3) -> bool:
	for n in pylons:
		if Kit.flat(pos - n.position).length() < 1.9:
			burst(n.position + Vector3(0, 1.5, 0), Kit.SHIELD, 20)
			pylons.erase(n)
			n.queue_free()
			return true
	return false

# ---------------------------------------------------------------- Effekte

func shake(amount: float) -> void:
	shake_amount = max(shake_amount, amount)

func hitstop(time: float) -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(time, true, false, true).timeout
	Engine.time_scale = 1.0

func popup(pos: Vector3, text: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.outline_modulate = Kit.INK
	l.outline_size = 14
	l.font_size = 64 if text.length() < 8 else 72
	l.pixel_size = 0.009
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos + Vector3(0, 3.0, 0)
	world.add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "position:y", l.position.y + 1.4, 0.7)
	t.tween_callback(l.queue_free)

func _fade(node: MeshInstance3D, time: float) -> void:
	var t := node.create_tween()
	t.tween_property(node.material_override, "albedo_color:a", 0.0, time)
	t.tween_callback(node.queue_free)

func swing(pos: Vector3, dir: Vector3, reach: float, arc: float, color: Color) -> void:
	var s := Kit.sector(world, reach * 0.45, reach, arc, Color(color, 0.7))
	s.position = pos + Vector3(0, 0.9, 0)
	s.rotation.y = Kit.yaw(dir)
	_fade(s, 0.18)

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
