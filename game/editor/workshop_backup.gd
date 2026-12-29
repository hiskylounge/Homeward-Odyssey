extends RefCounted
const Catalog=preload("res://editor/catalog.gd")
const Registry=preload("res://core/map_registry.gd")
const SETTINGS="user://studio_backup.json"
const FILES=Catalog.FILES
var local=ProjectSettings.globalize_path(Catalog.ROOT).simplify_path().trim_suffix("/")
var repo=""
var settings=Catalog.fetch(SETTINGS)

func connect_project():
	var registry=Registry.new()
	registry.studio_root()
	repo=""
	if registry.writable:
		var game=registry.root.simplify_path().get_base_dir().get_base_dir()
		if game.get_file().to_lower()=="game" and Registry.is_project(game):
			repo=game.get_base_dir().path_join("workshop_backup")

func configure(key,value):
	var updated=settings.duplicate()
	updated[key]=value
	if not Catalog.store(SETTINGS,updated): return false
	settings=updated
	return true

func record(result,restore=false):
	var stamp=Time.get_datetime_string_from_system(false,true)
	var key="restore" if restore else "backup"
	if not configure(key,stamp+"   "+result):
		return result+"   ·   상태 저장 실패"
	return result

func linked(path):
	var parent=DirAccess.open(path.get_base_dir())
	return parent!=null and parent.is_link(path.get_file())

func number_of(rel):
	return rel.get_file().get_slice("_",1).to_int()

func groups(base):
	var list=[]
	if base=="" or linked(base): return list
	for mode in Catalog.MODES:
		var dir=base.path_join(mode)
		if linked(dir): continue
		for leaf in Catalog.folders(dir):
			var rel=mode+"/"+leaf
			if leaf.begins_with(mode+"_") and leaf.count("_")>=2 and Registry.valid_id(mode+"_"+leaf.get_slice("_",1)+"_N"):
				list.append(rel)
	list.sort()
	return list

func variants(base,rel):
	var found=[]
	for name in FILES:
		if FileAccess.file_exists(Catalog.slot(base.path_join(rel),name)): found.append(name)
	return found

func valid_source(path,rel,name):
	var data=Catalog.fetch(path)
	if not data.get("uid") is String or data.uid.is_empty(): return false
	if name=="legacy.json": return true
	if typeof(data.get("review")) not in [TYPE_FLOAT,TYPE_INT] or data.review!=int(data.review) or data.review<0 or data.review>4: return false
	if name.ends_with("_approved.json") and data.review!=4: return false
	# Check the layout using the registry schema without changing the stored review.
	data.review=4
	return Registry.valid(data,Registry.key(Catalog.MODES.find(rel.get_slice("/",0)),number_of(rel),name.begins_with("fast")))

func plan(restore=false,only=""):
	if repo=="": return {"error":"본편 관리 → 프로젝트 연결에서 game 폴더를 선택하세요."}
	var src=repo if restore else local
	var dst=local if restore else repo
	if not DirAccess.dir_exists_absolute(src): return {"error":"원본 폴더 없음   ·   "+src}
	for base in [src,dst]:
		if linked(base): return {"error":"연결 폴더 사용 불가   ·   "+base}
		for mode in Catalog.MODES:
			if linked(base.path_join(mode)): return {"error":"연결 폴더 사용 불가   ·   "+mode}
	var sources=groups(src)
	var targets=groups(dst)
	var result={"restore":restore,"only":only,"src":src,"dst":dst,"changes":[],"moves":{},"conflicts":[],"same":0,"snapshot":{}}
	if only!="" and not only in sources: return {"error":"선택한 원본을 찾지 못했습니다."}
	for rel in sources:
		if only!="" and rel!=only: continue
		var prefix=rel.get_slice("_",0)+"_"+rel.get_file().get_slice("_",1)+"_"
		var matches=targets.filter(func(item): return item.begins_with(prefix))
		if matches.size()>1 or sources.filter(func(item): return item.begins_with(prefix)).size()>1:
			return {"error":"중복 맵 번호 확인 필요   ·   "+prefix}
		var old=rel if matches.is_empty() else matches[0]
		var origin=src.path_join(rel)
		var dest=dst.path_join(old)
		if linked(origin) or linked(dest): return {"error":"연결 폴더 사용 불가   ·   "+rel}
		if FileAccess.file_exists(dest): return {"error":"대상 폴더 경로에 파일이 있습니다   ·   "+old}
		var files=variants(src,rel)
		if files.is_empty(): continue
		if files==["legacy.json"]: return {"error":"맵 파일 누락   ·   "+rel}
		var shared=false
		var unrelated=false
		for name in FILES:
			var a=Catalog.slot(origin,name)
			var b=Catalog.slot(dest,name)
			for path in [a,b]:
				var bare=path.get_base_dir().path_join(name)
				if path!=bare and FileAccess.file_exists(bare): return {"error":"중복 파일 확인 필요   ·   "+bare}
			if name!="legacy.json" and (name in files or FileAccess.file_exists(b)):
				var wanted=dest.path_join(Catalog.label(rel)+"_"+name)
				if b!=wanted:
					if FileAccess.file_exists(wanted) and not (OS.get_name()=="Windows" and b.to_lower()==wanted.to_lower()):
						return {"error":"파일명 충돌   ·   "+wanted}
					result.moves[b]=wanted
					if old==rel: result.conflicts.append(old+"/"+name+" → "+wanted.get_file())
			if linked(a) or linked(b) or FileAccess.file_exists(b+".backup_tmp") or FileAccess.file_exists(b+".backup_old"):
				return {"error":"연결 또는 미완료 파일 확인 필요   ·   "+old+"/"+name}
			if not name in files: continue
			var sha=FileAccess.get_sha256(a)
			if sha=="" or not valid_source(a,rel,name): return {"error":"원본 검증 실패   ·   "+rel+"/"+name}
			var before=""
			if FileAccess.file_exists(b):
				before=FileAccess.get_sha256(b)
				if before=="": return {"error":"대상 읽기 실패   ·   "+old+"/"+name}
				if Catalog.fetch(a).uid==Catalog.fetch(b).get("uid"): shared=true
				else: unrelated=true
			result.snapshot[a]=sha
			if before==sha:
				result.same+=1
				continue
			if before!="": result.conflicts.append(old+"/"+b.get_file())
			result.changes.append({"a":a,"b":b,"before":before,"sha":sha})
		if unrelated:
			for extra in variants(dst,old):
				if extra not in files: return {"error":"서로 다른 UID의 맵이 섞일 수 있습니다. 대상 묶음을 먼저 분리하세요   ·   "+old}
		if old!=rel:
			if not shared: return {"error":"같은 번호의 다른 맵입니다. 별도 복제 후 정리하세요   ·   "+old}
			result.moves[dest]=dst.path_join(rel)
			result.conflicts.append(old+" → "+rel.get_file())
	if result.snapshot.is_empty(): return {"error":"대상 맵이 없습니다."}
	return result

# First verify every temporary copy. Retain originals until the entire batch succeeds.
func install(path):
	return DirAccess.rename_absolute(path+".backup_tmp",path)

func apply(job,confirmed=false):
	if job.has("error"): return job.error
	if job.conflicts and not confirmed: return "덮어쓰기 확인 필요"
	if plan(job.restore,job.only)!=job: return "파일이 변경됐습니다. 다시 확인하세요."
	var temps=[]
	var saved=[]
	var installed=[]
	var moved=[]
	var created=[]
	var failure=""
	for item in job.changes:
		var folder=item.b.get_base_dir()
		if not DirAccess.dir_exists_absolute(folder):
			if DirAccess.make_dir_recursive_absolute(folder)!=OK:
				failure=folder
				break
			created.append(folder)
		var tmp=item.b+".backup_tmp"
		temps.append(tmp)
		if DirAccess.copy_absolute(item.a,tmp)!=OK or FileAccess.get_sha256(tmp)!=item.sha:
			failure=item.a
			break
	if failure=="":
		for item in job.changes:
			var b=item.b
			if item.before!="":
				if FileAccess.get_sha256(b)!=item.before or DirAccess.rename_absolute(b,b+".backup_old")!=OK:
					failure=b
					break
				saved.append(b)
			if FileAccess.file_exists(b) or install(b)!=OK:
				failure=b
				break
			installed.append(b)
	if failure=="":
		for old in job.moves:
			if not Catalog.move_path(old,job.moves[old]):
				failure=old
				break
			moved.append(old)
	if failure!="":
		var recovered=true
		moved.reverse()
		for old in moved:
			if not Catalog.move_path(job.moves[old],old): recovered=false
		for b in installed:
			if DirAccess.remove_absolute(b)!=OK: recovered=false
		for b in saved:
			if FileAccess.file_exists(b) or DirAccess.rename_absolute(b+".backup_old",b)!=OK: recovered=false
		for tmp in temps:
			if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
		for folder in created: DirAccess.remove_absolute(folder)
		return ("실패 · 원본 유지   " if recovered else "복구 확인 필요 · .backup_old 보존   ")+failure
	for b in saved:
		var folder=b.get_base_dir()
		var old=job.moves.get(folder,folder).path_join(b.get_file())+".backup_old"
		if DirAccess.remove_absolute(old)!=OK: return "적용 완료 · 이전 파일 정리 필요   "+old
	return ""
