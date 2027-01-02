class_name Forge
extends Control
## Die Schmiede: links die Liste, in der Mitte der Monarc mit dem gewählten Stück, rechts was es kann und kostet.
## Daten in items.gd; bauen, aufwerten und anlegen erledigt main.gd.

const TABS := {"weapons": "Waffen", "armor": "Rüstung", "modules": "Module", "stock": "Material"}
## Kurze Erklärung, einmal beim ersten Öffnen und jederzeit über das Fragezeichen.
const HELP := {
	"weapons": "Jede Waffe hat ein festes Element. Stärker wird sie über ihre Stufe: roh, gehärtet, veredelt.\nDafür brauchst du Teile, Material und Systemkerne. „Merken“ zeigt dir draußen, was noch fehlt.",
	"armor": "Vier Plätze: Kopf, Harnisch, Beine, Füße. Zwei Teile eines Sets geben den ersten Bonus, vier auch den zweiten.\nZwei halbe Sets gehen genauso. Jeder Giant hat ein Set, und der Schrottplatz hat eines ohne Giant-Teile.",
	"modules": "Zwei Module je Waffe. Manche Paare können mehr, als dransteht: einfach ausprobieren.\nZerlegen kostet ein paar Credits und gibt alles zurück.",
	"stock": "Was du hast und woher es kommt. Giant-Teile sind sicher: Was du abschlägst, bekommst du auch.",
}

var game  # main.gd
var tab := "weapons"
var picked := {}
var help := false
var list_scroll := 0
var list: ScrollContainer
var spin: Node3D
var foot: BoxContainer  # Knöpfe unter den Einzelheiten, immer sichtbar

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Look.theme()
	picked = {"weapons": game.save.weapon, "armor": "scrap_head", "modules": Items.RECIPES.keys()[0]}
	rebuild()

func _process(delta: float) -> void:
	if spin:
		spin.rotation.y += delta * 0.5

func open_tab(id: String) -> void:
	tab = id
	list_scroll = 0
	help = not id in game.save.hints
	if help:
		game.save.hints.append(id)
	rebuild()

func _pick(id: String) -> void:
	picked[tab] = id
	list_scroll = list.scroll_vertical if list else 0
	rebuild()

# ---------------------------------------------------------------- Aufbau

func rebuild() -> void:
	for c in get_children():
		c.queue_free()
	spin = null
	var back := ColorRect.new()
	back.color = Color(Kit.INK, 0.6)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1250, 676)
	center.add_child(panel)
	var box := _box(panel, true, 10)
	var head := _box(box, false, 10)
	_text(head, "SCHMIEDE", 30).custom_minimum_size.x = 190
	for id in TABS:
		var b := _button(head, TABS[id], open_tab.bind(id), 150)
		if id == tab:
			b.theme_type_variation = "Primary"
	_button(head, "?", func():
		help = not help
		rebuild(), 56)
	var purse := _text(head, "%d Credits" % game.save.credits, 20)
	purse.size_flags_horizontal = SIZE_EXPAND_FILL
	purse.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_button(head, "Fertig", game.close_forge, 120)
	if help:
		var note := PanelContainer.new()
		note.add_theme_stylebox_override("panel", Look.flat(Color("fff1c4"), Kit.F10, 3, 10))
		box.add_child(note)
		_text(note, HELP[tab], 17)
	var main := _box(box, false, 16)
	main.size_flags_vertical = SIZE_EXPAND_FILL
	match tab:
		"weapons": _weapons(main)
		"armor": _armor(main)
		"modules": _modules(main)
		"stock": _stock(main)

func _list(parent: Node, width := 330) -> VBoxContainer:
	list = ScrollContainer.new()
	list.custom_minimum_size.x = width
	list.size_flags_vertical = SIZE_EXPAND_FILL
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(list)
	var l := _box(list, true, 6)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	list.set_deferred("scroll_vertical", list_scroll)
	return l

## Eintrag der Liste: Name, darunter klein der Stand. Der gewählte ist blau.
func _entry(parent: Node, id: String, name_: String, state: String, ready: bool) -> void:
	var b := _button(parent, "%s\n%s" % [name_, state], _pick.bind(id), 310)
	b.custom_minimum_size.y = 64
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 17)
	if picked[tab] == id:
		b.theme_type_variation = "Primary"
	elif ready:
		b.add_theme_color_override("font_color", Look.GOOD)

# ---------------------------------------------------------------- Waffen

func _weapons(main: Node) -> void:
	var l := _list(main)
	for id in Items.WEAPONS:
		var w: Dictionary = Items.WEAPONS[id]
		var owned: bool = game.owns(id)
		var next := _next_tier(id)
		var can: bool = game.can_pay(next) if next else false
		var state: String = Items.TIERS[game.save.levels[id]].name if owned else "nicht gebaut"
		state += " · in der Hand" if id == game.save.weapon else ""
		_entry(l, id, w.name, state + (" · bereit zum %s" % ("Aufwerten" if owned else "Bauen") if can else ""), can)
	var id: String = picked.weapons
	var w: Dictionary = Items.WEAPONS[id]
	var kind: Dictionary = Weapons.DEFS[w.class]
	_preview(main, id, game.save.armor)
	var d := _detail(main, w.name, "%s · Element %s" % [kind.name if kind.name != w.name else "Grundwaffe", Items.ELEMENTS[w.element]])
	_wrapped(d, w.get("desc", kind.desc), 16)
	var bars := GridContainer.new()
	bars.columns = 2
	bars.add_theme_constant_override("h_separation", 12)
	d.add_child(bars)
	for i in Items.BARS.size():
		_text(bars, Items.BARS[i], 15).custom_minimum_size.x = 70
		var color: Color = [Damage.COLORS.slash, Damage.COLORS["break"], Damage.COLORS.core, Kit.STEEL, Kit.PHASE][i]
		_bar(bars, w.bars[i] / 5.0, color)
	_text(d, "Titan: 10 % mehr Wucht, gegen nichts schwach" if w.element == "titan" else "Feuer: 20 % des Schadens. Genug davon, und der Giant brennt. Gegen Feuer-Giants halb so stark", 15, Look.MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var owned: bool = game.owns(id)
	var level: int = game.save.levels[id]
	_text(d, "Stufe: %s (%d %% Schaden)" % [Items.TIERS[level].name, roundi(Items.TIERS[level].damage * 100)] if owned else "Gebaut ist sie gleich gehärtet (120 % Schaden)", 17)
	var next := _next_tier(id)
	if next:
		_cost(d, next, "Nächste Stufe: %s" % Items.TIERS[level + 1].name if owned else "Bauen")
	if next:
		var b := _button(foot, "Bauen" if not owned else ("Härten" if level == 0 else "Veredeln"), game.forge_weapon.bind(id), 150)
		b.theme_type_variation = "Primary"
		b.disabled = not game.can_pay(next)
		_pin(foot, "weapons", id)
	if owned:
		_button(foot, "In der Hand" if id == game.save.weapon else "Nehmen", game._pick_weapon.bind(id), 140).disabled = id == game.save.weapon

func _next_tier(id: String) -> Dictionary:
	return Items.goal_cost({"tab": "weapons", "id": id}, game.save)

# ---------------------------------------------------------------- Rüstung

func _armor(main: Node) -> void:
	var l := _list(main)
	for set_ in Items.SETS:
		var s: Dictionary = Items.SETS[set_]
		_text(l, "%s (%s)" % [s.name, s.from], 17)
		for slot in Items.ARMOR_SLOTS:
			var id: String = set_ + "_" + slot
			var can: bool = not game.owns(id) and game.can_pay(s.pieces[slot].cost)
			var state := "angelegt" if game.save.armor.get(slot, "") == id else ("gebaut" if game.owns(id) else ("bereit zum Bauen" if can else "nicht gebaut"))
			_entry(l, id, s.pieces[slot].name, "%s · %s" % [Items.ARMOR_SLOTS[slot], state], can)
	var id: String = picked.armor
	var set_: String = id.split("_")[0]
	var slot: String = id.split("_")[1]
	var s: Dictionary = Items.SETS[set_]
	var shown: Dictionary = game.save.armor.duplicate()
	shown[slot] = id
	_preview(main, "", shown)
	var d := _detail(main, s.pieces[slot].name, "%s · Set %s · +%d Leben%s" % [Items.ARMOR_SLOTS[slot], s.name, s.hp, "" if s.move == 1.0 else ", %+d %% Tempo" % roundi((s.move - 1.0) * 100)])
	var count: int = Items.set_counts(game.save.armor.values()).get(set_, 0)
	_text(d, "Set-Bonus (angelegt: %d von 4)" % count, 17)
	for k in [[2, "two"], [4, "four"]]:
		_wrapped(d, "%s %d Teile: %s" % ["✔" if count >= k[0] else "○", k[0], s[k[1]].text], 16, Look.GOOD if count >= k[0] else Kit.INK)
	var owned: bool = game.owns(id)
	if not owned:
		_cost(d, s.pieces[slot].cost, "Bauen")
	if not owned:
		var b := _button(foot, "Bauen", game.forge_piece.bind(id), 150)
		b.theme_type_variation = "Primary"
		b.disabled = not game.can_pay(s.pieces[slot].cost)
		_pin(foot, "armor", id)
		return
	var on: bool = game.save.armor.get(slot, "") == id
	_button(foot, "Ablegen" if on else "Anlegen", game.wear_piece.bind(id), 150).theme_type_variation = "Primary"
	_button(foot, "Zerlegen (%d Credits)" % Items.DISMANTLE_COST, game._dismantle.bind(id), 220).disabled = game.save.credits < Items.DISMANTLE_COST

# ---------------------------------------------------------------- Module

func _modules(main: Node) -> void:
	var l := _list(main)
	var w: String = game.save.weapon
	for id in Items.RECIPES:
		var r: Dictionary = Items.RECIPES[id]
		var can: bool = not game.owns(id) and game.can_pay(r.cost)
		_entry(l, id, r.name, "eingebaut" if id in game.save.slots[w] else ("gebaut" if game.owns(id) else ("bereit zum Bauen" if can else "nicht gebaut")), can)
	_preview(main, w, game.save.armor)
	var id: String = picked.modules
	var r: Dictionary = Items.RECIPES[id]
	var d := _detail(main, r.name, "Modul für %s · %d von %d Plätzen belegt" % [Items.WEAPONS[w].name, game.save.slots[w].size(), Items.SLOTS])
	_wrapped(d, r.desc, 18)
	if not game.owns(id):
		_cost(d, r.cost, "Bauen")
	if game.owns(id):
		var on: bool = id in game.save.slots[w]
		var b := _button(foot, "Ausbauen" if on else "Einbauen", game._toggle.bind(id), 150)
		b.theme_type_variation = "Primary"
		b.disabled = not on and game.save.slots[w].size() >= Items.SLOTS
		_button(foot, "Zerlegen (%d Credits)" % Items.DISMANTLE_COST, game._dismantle.bind(id), 220).disabled = game.save.credits < Items.DISMANTLE_COST
	else:
		var b := _button(foot, "Bauen", game._craft.bind(id), 150)
		b.theme_type_variation = "Primary"
		b.disabled = not game.can_pay(r.cost)
		_pin(foot, "modules", id)
	_text(d, "Entdeckte Paare", 17)
	for c in Items.COMBOS:
		_wrapped(d, "%s: %s" % [Items.COMBOS[c].name, Items.COMBOS[c].desc] if c in game.save.found else "???", 15, Look.MUTED)

# ---------------------------------------------------------------- Material

func _stock(main: Node) -> void:
	var l := _list(main, 1110)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 10)
	l.add_child(grid)
	var known := Items.SOURCES.keys()
	for id in Giants.DEFS:
		var d: Dictionary = Giants.DEFS[id]
		for from in [d, d.get("alpha", {})]:
			for item in from.get("loot", {}).keys() + from.get("parts", {}).values().map(func(p): return p.drop):
				if not item in known:
					known.append(item)
	for item in known:
		var have: int = game.save.materials.get(item, 0)
		_text(grid, str(have), 22, Kit.INK if have > 0 else Color("b3ab9a")).custom_minimum_size.x = 60
		_text(grid, item, 19).custom_minimum_size.x = 260
		_text(grid, Items.source(item), 17, Look.MUTED)

# ---------------------------------------------------------------- Bausteine

func _detail(parent: Node, title: String, sub: String) -> VBoxContainer:
	var side := _box(parent, true, 8)
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	var s := ScrollContainer.new()
	s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.size_flags_vertical = SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(s)
	foot = _box(side, false, 8)
	var d := _box(s, true, 7)
	d.size_flags_horizontal = SIZE_EXPAND_FILL
	_text(d, title, 26)
	_text(d, sub, 16, Look.MUTED)
	return d

## Kosten mit Bestand und Herkunft: grün = genug.
func _cost(parent: Node, cost: Dictionary, title: String) -> void:
	_text(parent, title, 17)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 2)
	parent.add_child(grid)
	for item in cost:
		var have: int = game.stock(item)
		_text(grid, "%d/%d" % [have, cost[item]], 17, Look.GOOD if have >= cost[item] else Look.BAD).custom_minimum_size.x = 62
		_text(grid, item, 17)
		_text(grid, Items.source(item), 14, Look.MUTED)

func _pin(parent: Node, tab_: String, id: String) -> void:
	var goal := {"tab": tab_, "id": id}
	var on: bool = game.save.pin == goal
	_button(parent, "Gemerkt ✔" if on else "Merken", game.pin_goal.bind({} if on else goal), 140)

## Der Monarc mit dem Stück, dreht sich langsam. Ohne item mit leeren Händen.
func _preview(parent: Node, item: String, armor: Dictionary) -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Look.flat(Color("dfe7ee"), Kit.INK, 3, 14))
	frame.custom_minimum_size = Vector2(300, 400)
	parent.add_child(frame)
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(holder)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	holder.add_child(view)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, -0.5, 0)
	sun.light_energy = 0.7
	view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("dfe7ee")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Look.PAPER
	env.environment.ambient_light_energy = 0.45
	view.add_child(env)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.3
	cam.position = Vector3(0, 3.3, 5.0)
	cam.rotation.x = -0.42
	view.add_child(cam)
	spin = Node3D.new()
	spin.rotation.y = 0.5
	view.add_child(spin)
	Kit.sector(spin, 0.0, 1.1, 360, Color(Kit.INK, 0.16))
	var m := Monarc.new()
	spin.add_child(m)
	var w: Dictionary = Items.WEAPONS[item if item != "" else "sword"]
	m.build(w.class, w.element, armor)
	for g in m.gear:
		g.visible = item != ""
	m.pose_still()

func _bar(parent: Node, value: float, color: Color) -> void:
	var back := Panel.new()
	back.custom_minimum_size = Vector2(210, 14)
	back.size_flags_vertical = SIZE_SHRINK_CENTER
	back.add_theme_stylebox_override("panel", Look.flat(Color("ece4d5"), Kit.INK, 2, 6))
	parent.add_child(back)
	var fill := Panel.new()
	fill.size = Vector2(210 * value, 14)
	fill.add_theme_stylebox_override("panel", Look.flat(color, Kit.INK, 2, 6))
	back.add_child(fill)

func _box(parent: Node, vertical: bool, gap: int) -> BoxContainer:
	var b: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	parent.add_child(b)
	return b

func _text(parent: Node, text: String, size_px: int, color := Kit.INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _wrapped(parent: Node, text: String, size_px: int, color := Kit.INK) -> void:
	_text(parent, text, size_px, color).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _button(parent: Node, text: String, action: Callable, width: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 52)
	b.mouse_filter = MOUSE_FILTER_PASS
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(action, CONNECT_DEFERRED)
	parent.add_child(b)
	return b
