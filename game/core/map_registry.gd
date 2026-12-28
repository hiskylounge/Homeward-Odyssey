extends RefCounted
const Catalog=preload("res://editor/catalog.gd")
const PACKED="res://data/campaign"
const CONFIG="user://Workshop/campaign_project.json"
var root=PACKED
var writable=false

static func is_project(path):
	return path!="" and FileAccess.file_exists(path.path_join("project.godot")) and FileAccess.file_exists(path.path_join("core/map_registry.gd")) and FileAccess.file_exists(path.path_join("editor/studio.gd"))

func studio_root():
	var paths=[Catalog.fetch(CONFIG).get("game","")]
	if not OS.has_feature("template"): paths.append(ProjectSettings.globalize_path("res://"))
	paths.append(OS.get_executable_path().get_base_dir().get_base_dir())
	paths.append(OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).path_join("GitHub/Homeward-Odyssey/game"))
	for path in paths:
		if is_project(path):
			root=path.path_join("data/campaign")
			writable=true
			return

func choose(path):
	if not is_project(path) or not Catalog.store(CONFIG,{"game":path}): return false
	root=path.path_join("data/campaign")
	writable=true
	return true

static func key(mode,number,fast):
	return "%s_%03d_%s"%[Catalog.MODES[mode],number,"F" if fast else "N"]

static func valid_id(id):
	var parts=id.split("_")
	return parts.size()==3 and parts[0] in Catalog.MODES and parts[2] in ["N","F"] and parts[1].is_valid_int() and parts[1].to_int()>0 and parts[1].length()<=9 and parts[1]=="%03d"%parts[1].to_int()

static func valid(data,id):
	if not valid_id(id) or not data is Dictionary: return false
	if not data.has_all(["uid","id","mode","index","fast_speed","duration","seed","review"]): return false
	if data.review!=4 or not data.uid is String or data.uid.is_empty() or not data.fast_speed is bool: return false
	if data.mode!=Catalog.MODES.find(id.get_slice("_",0)) or data.fast_speed!=id.ends_with("_F"): return false
	if typeof(data.duration) not in [TYPE_INT,TYPE_FLOAT] or data.duration<=0: return false
	if data.mode==0:
		if not data.get("strips") is Array or data.strips.is_empty() or not data.get("items") is Array: return false
		for s in data.strips:
			if not s is Array or s.size()<5 or s[0]<=0: return false
		return data.get("run_control","AUTO") in ["AUTO","FREE"]
	if not data.has_all(["start","safety","kind"]): return false
	var layout=data.get("fast" if data.fast_speed else "normal")
	if data.mode==2 and data.kind!="shooting": return false
	if not data.start is Array or data.start.size()!=2: return false
	if data.kind in ["free","shooting"]: return layout is Dictionary and layout.has_all(["forks","rocks"])
	return data.kind in ["meteor","gate","canyon"] and layout is Array

func file(id):
	return root.path_join(id+".json")

func lookup(id):
	if not valid_id(id): return {}
	var record=Catalog.fetch(file(id))
	if record.get("version")!=1 or record.get("map_id")!=id or not record.get("name") is String: return {}
	if not valid(record.get("data"),id): return {}
	return record

func ids():
	var found=[]
	if DirAccess.dir_exists_absolute(root):
		for f in DirAccess.get_files_at(root):
			if f.ends_with(".json") and valid_id(f.get_basename()): found.append(f.get_basename())
	found.sort()
	return found

func source(folder,fast):
	var leaf=folder.get_file()
	var mode=Catalog.MODES.find(leaf.get_slice("_",0))
	if mode<0 or leaf.count("_")<2: return {}
	var id=key(mode,leaf.get_slice("_",1).to_int(),fast)
	var data=Catalog.fetch(Catalog.variant(folder,fast,true))
	if not valid(data,id): return {}
	return {"version":1.0,"map_id":id,"name":Catalog.label(folder),"data":data}

func publish(folder,fast,expected,previous):
	if not writable: return "game 프로젝트 폴더를 먼저 선택하세요."
	var record=source(folder,fast)
	if not record or record!=expected: return "승인본이 없거나 변경됐습니다. 새로고침 후 확인하세요."
	var id=record.map_id
	var old=lookup(id)
	if old!=previous or (not old and FileAccess.file_exists(file(id))): return "기존 등록 파일을 확인하세요. 교체를 중단했습니다."
	if old and old.data.uid!=record.data.uid: return "다른 원본에서 사용 중인 ID입니다. 기존 등록본은 유지됩니다."
	if not Catalog.store(file(id),record) or lookup(id)!=record: return "등록 실패  ·  프로젝트 쓰기 권한과 파일을 확인하세요."
	return ""
