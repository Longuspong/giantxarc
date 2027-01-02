class_name GameLog
## Spiel-Log ohne persönliche Daten. Export: Knopf -> Zwischenablage.

const PATH := "user://spiellog.txt"
const MAX_CHARS := 60000

static func add(event: String, data := {}) -> void:
	var line := "%d %s %s\n" % [Time.get_ticks_msec() / 1000, event, JSON.stringify(data) if data else ""]
	var f := FileAccess.open(PATH, FileAccess.READ_WRITE if FileAccess.file_exists(PATH) else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_string(line)

static func version() -> String:
	return ProjectSettings.get_setting("application/config/version")

## Nur Sitzungen ab der ersten mit der aktuellen Version, sonst mischen sich alte Werte darunter.
static func export_text() -> String:
	var head := "giantxarc %s | %s %s | %s | Zeiten in s seit App-Start\n" % [
		version(), OS.get_name(), OS.get_model_name(), DisplayServer.screen_get_size()]
	var body := FileAccess.get_file_as_string(PATH) if FileAccess.file_exists(PATH) else ""
	var first := body.find('"version":"%s"' % version())
	if first > 0:
		body = body.substr(body.rfind("\n", first) + 1)
	return head + body.right(MAX_CHARS)

## Fängt das Log neu an, damit das nächste Kopieren nur noch Neues enthält. state = Kurzstand für die erste Zeile.
static func clear(state := {}) -> void:
	DirAccess.remove_absolute(PATH)
	add("start", {"version": version(), "neu": true}.merged(state))
