class_name Iris
extends CanvasLayer
## Sechseck-Blende für die wenigen echten Ortswechsel (Nest, Heimkehr).

const SHADER := "
shader_type canvas_item;
uniform vec2 center = vec2(0.5);
uniform float open = 0.0;
uniform vec2 res = vec2(1.0);
void fragment() {
	vec2 p = abs(UV * res - center);
	float d = max(p.x * 0.866 + p.y * 0.5, p.y);
	float edge = smoothstep(open + 12.0, open + 10.0, d);
	vec3 ink = vec3(0.122, 0.165, 0.267);
	COLOR = vec4(mix(ink, vec3(0.161, 0.714, 0.847), edge), smoothstep(open - 1.0, open + 1.0, d));
}"

var rect: ColorRect

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	rect = ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = SHADER
	rect.material = m
	add_child(rect)

func _set_open(value: float) -> void:
	rect.material.set_shader_parameter("open", value)

func _run(center: Vector2, from: float, to: float, time: float) -> void:
	rect.visible = true
	rect.material.set_shader_parameter("res", rect.size)
	rect.material.set_shader_parameter("center", center)
	var t := create_tween()
	t.tween_method(_set_open, from, to, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if to < from else Tween.EASE_OUT)
	await t.finished

func close(center: Vector2) -> void:
	await _run(center, rect.size.length(), -14.0, 0.38)

func open(center: Vector2) -> void:
	await _run(center, -14.0, rect.size.length(), 0.5)
	rect.visible = false
