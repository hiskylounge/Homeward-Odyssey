extends RefCounted
const Model=preload("res://campaign/voyage18/model.gd")
const VERSION=1
var replay_model=Model
var schema=VERSION
var folder
var serial=0
var notice=""
var times=[]
var current
var active=-1
var blocked=false

func _init(path="user://voyage18",model_type=Model,rev=VERSION):
	replay_model=model_type
	schema=rev
	folder=ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(folder)

func slot(i):
	return folder.path_join("voyage.%d.json"%i)

func restore(path):
	if not FileAccess.file_exists(path): return {}
	var raw=FileAccess.get_file_as_string(path)
	var parser=JSON.new()
	if parser.parse(raw)!=OK: return {}
	var packet=parser.data
	if not packet is Dictionary or not packet.get("payload") is String: return {}
	if packet.payload.sha256_text()!=packet.get("digest"): return {}
	var d=JSON.parse_string(packet.payload)
	if not d is Dictionary or d.get("version")!=schema or not d.get("run") is String: return {}
	if not d.run.is_valid_filename() or not d.get("tape") is Array or not d.get("seconds") is Array: return {}
	if typeof(d.get("serial"))!=TYPE_FLOAT or typeof(d.get("seed"))!=TYPE_FLOAT: return {}
	var m=replay_model.new(int(d.seed),d.run)
	for cmd in d.tape:
		if typeof(cmd)!=TYPE_FLOAT or cmd!=int(cmd) or not m.push(int(cmd)): return {}
	if JSON.stringify(m.s)!=d.get("snapshot"): return {}
	return {"game":m,"serial":int(d.serial),"seconds":d.seconds}

func load_game():
	current=null
	serial=0
	active=-1
	notice=""
	blocked=false
	for i in 2:
		if not FileAccess.file_exists(slot(i)): continue
		var entry=restore(slot(i))
		if not entry:
			notice="저장이 손상되어 이전 정상 기록으로 돌아왔다."
		elif entry.serial>serial:
			serial=entry.serial
			active=i
			current=entry.game
			times=entry.seconds
	if not current and notice:
		blocked=true
		notice="두 저장본을 읽을 수 없다. 원본을 보존한다. 새 항해는 별도로 시작한다."
	return current

func save_game(m):
	if blocked:
		for i in 2:
			if FileAccess.file_exists(slot(i)) and DirAccess.copy_absolute(slot(i),slot(i)+"."+m.run_id+".broken")!=OK: return false
		blocked=false
	var index=1 if active==0 else 0
	var tmp=slot(index)+".tmp"
	var payload=JSON.stringify({"version":schema,"seed":m.seed_value,"run":m.run_id,"serial":serial+1,"tape":m.tape,"seconds":times,"snapshot":JSON.stringify(m.s)})
	var f=FileAccess.open(tmp,FileAccess.WRITE)
	if not f: return false
	f.store_string(JSON.stringify({"payload":payload,"digest":payload.sha256_text()}))
	f.close()
	if not restore(tmp): return false
	if DirAccess.rename_absolute(tmp,slot(index))!=OK: return false
	active=index
	serial+=1
	current=m
	notice=""
	return true

func archive():
	if active<0: return true
	var dest=folder.path_join(current.run_id+".json")
	return DirAccess.copy_absolute(slot(active),dest)==OK
