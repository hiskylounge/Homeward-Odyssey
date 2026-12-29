extends RefCounted

const ROOT = "res://data/story/"
const MODES = ["", "RUN", "FLAPPY", "SHOOTING"]
var error = ""

func read(relative):
	var file = FileAccess.open(ROOT + relative + ".json", FileAccess.READ)
	if not file:
		error = relative + ".json을 열 수 없습니다."
		return {}
	var parser = JSON.new()
	if parser.parse(file.get_as_text()) != OK or not parser.data is Dictionary:
		error = "%s.json  ·  %d행  %s" % [relative, parser.get_error_line(), parser.get_error_message()]
		return {}
	return parser.data

func load_section(folder, files):
	var data = {}
	for name in files:
		var part = read(folder + "/" + name)
		if error: return {}
		for id in part:
			if data.has(id) or not part[id] is Dictionary:
				error = name + ".json  ·  잘못된 항목 또는 중복 ID " + id
				return {}
			data[id] = part[id]
	return data

func build(preview):
	var book = load_section("main",["prologue","act1","act2","act3","act4","act5"])
	for id in book:
		var scene = book[id]
		if not scene.get("options") is Array:
			error = id + " 선택지 목록이 없습니다."
			return {}
		var active = []
		for item in scene.options:
			if not item is Dictionary:
				error = id + " 선택지 형식 오류"
				return {}
			if item.get("preview_only",false) and not preview: continue
			item.merge({"flags":{}, "key":"", "mode":""})
			active.append(item)
		scene.options = active
	return book

func validate(book):
	if error: return false
	if not book.has("P01"):
		error = "프롤로그 시작 지점이 없습니다."
		return false
	for id in book:
		var scene = book[id]
		if not scene.get("title") is String or not scene.get("body") is String:
			error = id + " 장면 제목 또는 본문 오류"
			return false
		for opt in scene.options:
			if not opt.get("label") is String or not book.has(opt.get("target")) or not opt.get("mode") in MODES or not opt.get("flags") is Dictionary or not opt.get("key") is String or (opt.mode and opt.key.is_empty()):
				error = id + " 선택지 또는 다음 장면 연결 오류"
				return false
	return true
