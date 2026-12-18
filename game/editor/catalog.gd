extends RefCounted
const ROOT="user://Workshop/"
const MODES=["RUN","FLAPPY","SHOOTING"]
const BIN=ROOT+"Trash/"
const SPEEDS=["normal","fast"]

static func folders(path):
	return DirAccess.get_directories_at(path) if DirAccess.dir_exists_absolute(path) else PackedStringArray()

static func fetch(path):
	if not FileAccess.file_exists(path): return {}
	var obj=JSON.parse_string(FileAccess.get_file_as_string(path))
	return obj if obj is Dictionary else {}

static func store(path,obj):
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir())!=OK: return false
	var file=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not file: return false
	file.store_string(JSON.stringify(obj,"  ",false,true))
	file.flush()
	var valid=file.get_error()==OK
	file.close()
	return valid and DirAccess.rename_absolute(path+".tmp",path)==OK

static func variant(folder,fast,approved=false):
	return folder+"/"+SPEEDS[int(fast)]+("_approved" if approved else "")+".json"

static func clean(value):
	var label=value.strip_edges().validate_filename().left(28)
	while label.ends_with("."): label=label.left(-1).strip_edges()
	return label

static func make(mode,title):
	var prefix=MODES[mode]
	var base=ROOT+prefix+"/"
	if DirAccess.make_dir_recursive_absolute(base)!=OK: return ""
	var number=0
	for path in [base,BIN]:
		for item in folders(path):
			if item.begins_with(prefix+"_"):
				number=maxi(number,int(item.get_slice("_",1)))
	var label=clean(title)
	if label.is_empty(): label="새 스테이지"
	var folder=base+prefix+"_%03d_"%(number+1)+label
	return folder if DirAccess.make_dir_absolute(folder)==OK else ""

static func label(folder):
	return folder.get_file().split("_",true,2)[2]

static func rename(folder,title):
	var name=clean(title)
	if name.is_empty(): return ""
	var target=folder.left(-label(folder).length())+name
	if target==folder: return folder
	if DirAccess.dir_exists_absolute(target): return ""
	return target if DirAccess.rename_absolute(folder,target)==OK else ""

static func discard(folder):
	if not folder.get_base_dir().get_file() in MODES or folder.get_base_dir().get_base_dir()!=ROOT.trim_suffix("/"): return false
	if DirAccess.make_dir_recursive_absolute(BIN)!=OK: return false
	var target=BIN+folder.get_file()
	return not DirAccess.dir_exists_absolute(target) and DirAccess.rename_absolute(folder,target)==OK

static func entries(mode):
	var rows=[]
	var base=ROOT+MODES[mode]+"/"
	for item in folders(base):
		if not item.begins_with(MODES[mode]+"_") or item.count("_")<2: continue
		var folder=base+item
		var row={"folder":folder,"name":label(folder),"number":int(item.get_slice("_",1)),"date":0,"levels":[-1,-1],"approved":[false,false]}
		for k in 2:
			for approved in [false,true]:
				var path=variant(folder,bool(k),approved)
				if not FileAccess.file_exists(path): continue
				row.date=maxi(row.date,FileAccess.get_modified_time(path))
				if approved: row.approved[k]=true
				else: row.levels[k]=int(fetch(path).get("review",-1))
		if row.date: rows.append(row)
	return rows

# Preserve legacy files. A marker travels with its folder, including into Trash.
static func import_old():
	var seen={}
	for base in [ROOT+"RUN/",ROOT+"FLAPPY/",ROOT+"SHOOTING/",BIN]:
		for item in folders(base):
			var folder=base+item
			var marker=fetch(folder+"/legacy.json")
			if marker.has("uid"): seen[marker.uid]=folder
	var failures=0
	for dir in ["drafts","approved"]:
		var path=ROOT+dir+"/"
		if not DirAccess.dir_exists_absolute(path): continue
		for file in DirAccess.get_files_at(path):
			if not file.ends_with(".json"): continue
			var obj=fetch(path+file)
			if not obj.has_all(["uid","mode","index","fast_speed","id","review"]) or not int(obj.mode) in [0,1,2]:
				failures+=1
				continue
			if not seen.has(obj.uid):
				var group=make(int(obj.mode),obj.get("title",obj.id))
				if group=="" or not store(group+"/legacy.json",{"uid":obj.uid}):
					failures+=1
					continue
				seen[obj.uid]=group
			var folder=seen[obj.uid]
			if folder.begins_with(BIN): continue
			var dest=variant(folder,obj.fast_speed,dir=="approved")
			if not FileAccess.file_exists(dest) and not store(dest,obj): failures+=1
	return failures
