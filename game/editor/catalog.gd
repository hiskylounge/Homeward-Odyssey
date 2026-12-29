extends RefCounted
const ROOT="user://Workshop/"
const MODES=["RUN","FLAPPY","SHOOTING"]
const BIN=ROOT+"Trash/"
const SPEEDS=["normal","fast"]
const FILES=["normal.json","normal_approved.json","fast.json","fast_approved.json","legacy.json"]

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

# Speed and review are logical slots. Old folders keep their bare names until renamed.
static func slot(folder,suffix):
	var bare=folder.path_join(suffix)
	if suffix=="legacy.json": return bare
	var named=folder.path_join(label(folder)+"_"+suffix)
	if FileAccess.file_exists(bare) and not FileAccess.file_exists(named): return bare
	return named

static func variant(folder,fast,approved=false):
	return slot(folder,SPEEDS[int(fast)]+("_approved" if approved else "")+".json")

static func clean(value):
	var label=value.strip_edges().validate_filename().left(28)
	while label.ends_with("."): label=label.left(-1).strip_edges()
	return label

static func unique_title(base,title,exclude=""):
	var used={}
	for item in folders(base):
		if item!=exclude and item.count("_")>=2:
			used[label(item).to_lower()]=true
	var candidate=title
	var i=2
	while used.has(candidate.to_lower()):
		var suffix="_"+str(i)
		candidate=title.left(28-suffix.length())+suffix
		i+=1
	return candidate

# Distinguish old same-name folders without changing any saved data.
static func display_names(paths):
	var seen={}
	var result={}
	for path in paths:
		var title=label(path)
		var key=title.to_lower()
		result[path]=title
		if seen.has(key):
			for other in [seen[key],path]:
				result[other]=label(other)+"   ·   동명 폴더 "+other.get_file().get_slice("_",1)
		seen[key]=path
	return result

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
	label=unique_title(base,label)
	var folder=base+prefix+"_%03d_"%(number+1)+label
	return folder if DirAccess.make_dir_absolute(folder)==OK else ""

static func label(folder):
	return folder.get_file().split("_",true,2)[2]

static func rename(folder,title):
	var name=clean(title)
	if name.is_empty(): return ""
	if name!=label(folder) and unique_title(folder.get_base_dir(),name,folder.get_file())!=name: return ""
	var target=folder.left(-label(folder).length())+name
	var case_only=OS.get_name()=="Windows" and target.to_lower()==folder.to_lower()
	if target!=folder and not case_only and DirAccess.dir_exists_absolute(target): return ""
	var moves={}
	for suffix in FILES:
		if suffix=="legacy.json": continue
		var source=slot(folder,suffix)
		var dest=folder.path_join(name+"_"+suffix)
		if not FileAccess.file_exists(source): continue
		if source!=folder.path_join(suffix) and FileAccess.file_exists(folder.path_join(suffix)): return ""
		if source==dest: continue
		if FileAccess.file_exists(dest) and not (case_only and source.to_lower()==dest.to_lower()): return ""
		moves[source]=dest
	if target!=folder: moves[folder]=target
	var done=[]
	for source in moves:
		if not move_path(source,moves[source]):
			done.reverse()
			for prior in done: move_path(moves[prior],prior)
			return ""
		done.append(source)
	return target

static func move_path(source,dest):
	if OS.get_name()=="Windows" and source.to_lower()==dest.to_lower():
		var temp=source+".rename_tmp"
		if FileAccess.file_exists(temp) or DirAccess.dir_exists_absolute(temp): return false
		if DirAccess.rename_absolute(source,temp)!=OK: return false
		if DirAccess.rename_absolute(temp,dest)==OK: return true
		DirAccess.rename_absolute(temp,source)
		return false
	return not FileAccess.file_exists(dest) and not DirAccess.dir_exists_absolute(dest) and DirAccess.rename_absolute(source,dest)==OK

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
