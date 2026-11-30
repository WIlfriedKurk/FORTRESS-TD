extends Node
class_name Updater
## Asks GitHub once per launch for the latest release of the game and tells the title screen
## when a newer version than Devlog.VERSION exists. Never blocks: no network = no message.

signal checked

const API := "https://api.github.com/repos/WIlfriedKurk/FORTRESS-TD/releases/latest"
const PAGE := "https://github.com/WIlfriedKurk/FORTRESS-TD/releases/latest"

static var done := false        # the check has finished (success or not)
static var available := false   # a newer version exists
static var latest := ""         # e.g. "0.13"
static var download_url := ""   # direct link to the .exe, else the release page
static var notes := ""          # release text
static var asked := false       # the popup was already shown this session

var http: HTTPRequest


func _ready() -> void:
	http = HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	http.request_completed.connect(_on_done)
	var err := http.request(API, ["User-Agent: HoldTheFortress-Updater", "Accept: application/vnd.github+json"])
	if err != OK:
		_finish()


func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var data: Variant = JSON.parse_string(body.get_string_from_utf8())
		if data is Dictionary:
			var tag: String = str(data.get("tag_name", "")).trim_prefix("v").trim_prefix("V")
			if tag != "" and is_newer(tag, Devlog.VERSION):
				available = true
				latest = tag
				notes = str(data.get("body", ""))
				download_url = PAGE
				for a in data.get("assets", []):
					if a is Dictionary and str(a.get("name", "")).ends_with(".exe"):
						download_url = str(a.get("browser_download_url", PAGE))
						break
	_finish()


func _finish() -> void:
	done = true
	checked.emit()


## "0.13" > "0.12", "0.12.1" > "0.12", "1.0" > "0.99".
static func is_newer(a: String, b: String) -> bool:
	var pa := a.split(".")
	var pb := b.split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return x > y
	return false


static func open_download() -> void:
	OS.shell_open(download_url if download_url != "" else PAGE)
