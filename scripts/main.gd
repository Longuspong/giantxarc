extends Node3D
## Spielablauf: Lager (Waffe wählen, aufwerten) -> Jagd -> Beute.

const CAM_YAW := PI / 4.0
const ARENA_RADIUS := 17.0
const SAVE_PATH := "user://save.json"
const UPGRADE_COST := 3
const MAX_LEVEL := 5

var player: Player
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
var save := {"materials": {}, "levels": {"blades": 0, "hammer": 0}}

func _ready() -> void:
	_setup_input()
	_load_save()
	use_touch = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available() or OS.get_cmdline_user_args().has("--touch")
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().quit_on_go_back = false
	_setup_stage()
	ui = CanvasLayer.new()
	add_child(ui)
	show_camp()

# ---------------------------------------------------------------- Aufbau

func _setup_input() -> void:
	var keys := {
		"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT], "up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN],
		"attack": [KEY_J], "heavy": [KEY_K], "dodge": [KEY_SPACE], "module": [KEY_Q], "repair": [KEY_E], "camp": [KEY_ESCAPE],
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

func _build_arena() -> void:
	if world:
		world.queue_free()
	world = Node3D.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	pylons.clear()
	Kit.cyl(world, ARENA_RADIUS + 0.8, 1.0, Kit.GROUND, Vector3(0, -0.5, 0), 32, 0.12)
	for r in [5.0, 11.0, ARENA_RADIUS - 0.3]:
		Kit.sector(world, r, r + 0.12, 360, Kit.GROUND_LINE, 64).position.y = 0.01
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# Wrackteile am Rand
	for i in 22:
		var a := TAU * i / 22.0 + rng.randf() * 0.15
		var s := Vector3(rng.randf_range(1, 3), rng.randf_range(0.6, 2.4), rng.randf_range(1, 2.5))
		var b := Kit.box(world, s, [Kit.STEEL, Kit.FRAME, Color("b9ab93")][i % 3], Vector3(sin(a), 0, cos(a)) * (ARENA_RADIUS + 1.8) + Vector3(0, s.y * 0.3 - 0.6, 0), 0.05)
		b.rotation = Vector3(rng.randf_range(-0.2, 0.2), a, rng.randf_range(-0.2, 0.2))
	for i in 3:
		var a := TAU * i / 3.0 + PI / 3.0
		var n := Node3D.new()
		n.position = Vector3(sin(a), 0, cos(a)) * 10.0
		world.add_child(n)
		Kit.cyl(n, 1.0, 2.6, Kit.FRAME, Vector3(0, 1.3, 0), 6, 0.06)
		Kit.cyl(n, 1.04, 0.3, Kit.SHIELD, Vector3(0, 2.2, 0), 6, 0.0, true)
		pylons.append(n)

# ---------------------------------------------------------------- Ablauf

func start_hunt(weapon: String) -> void:
	_clear_hunt()
	_build_arena()
	player = Player.new()
	player.game = self
	player.weapon = weapon
	player.damage_mult = 1.0 + 0.08 * save.levels[weapon]
	player.position = Vector3(5, 0, 5)
	player.facing = Vector3(-1, 0, -1).normalized()
	world.add_child(player)
	boss = Boss.new()
	boss.game = self
	boss.position = Vector3(-4, 0, -4)
	boss.rotation.y = PI / 4.0
	world.add_child(boss)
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
	hunt_id += 1
	over = false

func _clear_hunt() -> void:
	over = true
	Engine.time_scale = 1.0
	get_tree().paused = false
	if boss:
		boss._clear_telegraphs()
	for n in [menu, hud, touch]:
		if n:
			n.queue_free()
	menu = null
	hud = null
	touch = null
	player = null
	boss = null

func finish(won: bool) -> void:
	over = true
	var drops := {}
	if boss:
		for id in boss.parts:
			if boss.broken(id):
				drops[boss.parts[id].drop] = drops.get(boss.parts[id].drop, 0) + 1
	if won:
		drops["Alpha-Kern"] = 1
		drops[Weapons.DEFS[player.weapon].material] = 2
	# Gebrochene Teile zählen auch bei Niederlage.
	for k in drops:
		save.materials[k] = save.materials.get(k, 0) + drops[k]
	_store_save()
	var weapon := player.weapon
	var finished := hunt_id
	await get_tree().create_timer(1.4).timeout
	if hunt_id != finished or not boss:
		return
	var lines := ["Zeit %02d:%02d" % [int(hunt_time) / 60, int(hunt_time) % 60]]
	for k in drops:
		lines.append("+%d  %s" % [drops[k], k])
	if drops.is_empty():
		lines.append("Keine Beute. Brich Teile ab!")
	var box := _panel("JAGD ERFOLGREICH" if won else "MONARC AUSGEFALLEN", "\n".join(lines))
	_button(box, "Nochmal jagen", start_hunt.bind(weapon))
	_button(box, "Zurück ins Lager", show_camp)

func show_camp() -> void:
	_clear_hunt()
	_build_arena()
	var stock := []
	for k in save.materials:
		stock.append("%s ×%d" % [k, save.materials[k]])
	var box := _panel("xARC JAGD", "Ziel: RAMMBOCK, ein verwilderter Alpha-ARC.\nLager: " + (", ".join(stock) if stock else "leer"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	box.add_child(row)
	for id in Weapons.DEFS:
		var def: Dictionary = Weapons.DEFS[id]
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 10)
		row.add_child(col)
		var level: int = save.levels[id]
		_label(col, "%s  +%d" % [def.name, level], 28)
		var d := _label(col, def.desc, 16)
		d.custom_minimum_size = Vector2(380, 90)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_button(col, "Jagen", start_hunt.bind(id))
		var have: int = save.materials.get(def.material, 0)
		var up := _button(col, "Aufwerten: %d/%d %s" % [have, UPGRADE_COST, def.material] if level < MAX_LEVEL else "Maximal", _upgrade.bind(id))
		up.disabled = level >= MAX_LEVEL or have < UPGRADE_COST

func _upgrade(id: String) -> void:
	save.materials[Weapons.DEFS[id].material] -= UPGRADE_COST
	save.levels[id] += 1
	_store_save()
	show_camp()

func _panel(title: String, text: String) -> VBoxContainer:
	if menu:
		menu.queue_free()
	menu = CenterContainer.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("fdf8ef")
	style.border_color = Kit.INK
	style.set_border_width_all(3)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	menu.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	_label(box, title, 40)
	_label(box, text, 18)
	return box

func _label(parent: Node, text: String, size_px: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Kit.INK)
	l.add_theme_font_size_override("font_size", size_px)
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 72 if use_touch else 52)
	b.add_theme_font_size_override("font_size", 24)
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
		for k in data.get("materials", {}):
			save.materials[k] = int(data.materials[k])
		for k in data.get("levels", {}):
			save.levels[k] = int(data.levels[k])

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
	_button(box, "Zurück ins Lager", show_camp)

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
		elif boss:
			show_camp()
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
	if event.is_action_pressed("camp") and boss:
		if get_tree().paused:
			resume()
		elif over:
			show_camp()
		else:
			pause()

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if not over:
		hunt_time += delta
	shake_amount = max(0.0, shake_amount - delta * 1.8)
	var focus := Vector3.ZERO
	if player and boss:
		focus = player.position.lerp(boss.position, 0.45 if use_touch else 0.35)
	_move_camera(focus)

func _move_camera(focus: Vector3) -> void:
	cam.position = focus + cam.basis.z * 60.0
	cam.h_offset = randf_range(-1, 1) * shake_amount * 0.4
	cam.v_offset = randf_range(-1, 1) * shake_amount * 0.4

## Maus: Richtung zum Zeiger. Touch/Pad: automatisch auf den nahen Boss.
func aim_direction(p: Player) -> Vector3:
	if use_touch or using_pad:
		var to := Kit.flat(boss.position - p.position)
		return to.normalized() if to.length() < 7.5 else Vector3.ZERO
	var mouse := get_viewport().get_mouse_position()
	var hit = Plane(Vector3.UP, 1.0).intersects_ray(cam.project_ray_origin(mouse), cam.project_ray_normal(mouse))
	return Vector3.ZERO if hit == null else Kit.flat(hit - p.position).normalized()

func inside(pos: Vector3, radius: float) -> bool:
	return Kit.flat(pos).length() <= ARENA_RADIUS - radius

func confine(pos: Vector3, radius: float) -> Vector3:
	var f := Kit.flat(pos).limit_length(ARENA_RADIUS - radius)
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
