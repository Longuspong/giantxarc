class_name Look
## Aussehen aller Menüs an einer Stelle: helle Karten, Tintenrand, Blau für das Wichtige.

const PAPER := Color("fdf8ef")
const CARD := Color("fffdf7")
const MUTED := Color("6a7186")
const GOOD := Color("23855a")
const BAD := Color("c0392b")

static var _theme: Theme

static func flat(bg: Color, border := Kit.INK, width := 3, radius := 10, shadow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.corner_detail = 8
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	if shadow > 0:
		s.shadow_color = Color(Kit.INK, 0.28)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, shadow * 0.6)
	return s

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	var states := {"normal": CARD, "hover": Color("fff1c4"), "pressed": Kit.F10, "disabled": Color("ece4d5"), "focus": Color(0, 0, 0, 0)}
	for k in states:
		var s := flat(states[k])
		if k == "disabled":
			s.border_color = Color("b9b09d")
		if k == "focus":
			s.draw_center = false
			s.border_color = Kit.PLAYER
		t.set_stylebox(k, "Button", s)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(k, "Button", Kit.INK)
	t.set_color("font_disabled_color", "Button", Color("8f8a7c"))
	# Wichtige Knöpfe in Blau.
	t.set_type_variation("Primary", "Button")
	for k in {"normal": Kit.PLAYER, "hover": Kit.PLAYER.lightened(0.15), "pressed": Kit.PLAYER.darkened(0.2)}:
		t.set_stylebox(k, "Primary", flat({"normal": Kit.PLAYER, "hover": Kit.PLAYER.lightened(0.15), "pressed": Kit.PLAYER.darkened(0.2)}[k]))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(k, "Primary", Color.WHITE)
	t.set_color("font_color", "Label", Kit.INK)
	t.set_stylebox("panel", "PanelContainer", flat(PAPER, Kit.INK, 4, 18, 14))
	_theme = t
	return t
