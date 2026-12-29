extends SceneTree
const Catalog=preload("res://editor/catalog.gd")
class FailSecondInstall extends "res://editor/workshop_backup.gd":
	var calls=0
	func install(path):
		calls+=1
		if calls==2: return ERR_CANT_CREATE
		return super.install(path)

var ui
var errors=0

func _init(): run.call_deferred()

func check(ok,label):
	if not ok:
		errors+=1
		printerr("FAIL ",label)

func click(x,y):
	var e=InputEventMouseButton.new()
	e.position=Vector2(x,y)
	e.pressed=true
	e.button_index=MOUSE_BUTTON_LEFT
	ui._input(e)

func run():
	# Require both the project and the profile to be disposable copies.
	for base in ["res://","user://"]:
		if not ProjectSettings.globalize_path(base).contains("campaign-test-backup-"):
			quit(2)
			return
	if DirAccess.dir_exists_absolute(Catalog.ROOT):
		quit(2)
		return
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	var panel=ui.backup
	var v=panel.vault
	v.connect_project()
	if not v.repo.contains("campaign-test-backup-") or DirAccess.dir_exists_absolute(v.repo):
		printerr("Unsafe backup path ",v.repo)
		quit(2)
		return
	var folders=[]
	var hashes={}
	for mode in 3:
		var folder=Catalog.make(mode,"얼음_협곡")
		folders.append(folder)
		for fast in [false,true]:
			ui.open_data(ui.template(mode,1 if mode==0 else 7,fast))
			ui.group=folder
			ui.d.review=4
			check(ui.save_copy("approved"),"approval")
			ui.d.review=1
			check(ui.save(),"draft")
			for approved in [false,true]:
				var path=Catalog.variant(folder,fast,approved)
				hashes[path]=FileAccess.get_sha256(path)
	var trash=Catalog.make(0,"폐기")
	check(Catalog.store(Catalog.variant(trash,false),ui.d) and Catalog.discard(trash),"trash")
	ui.act("open")
	await process_frame
	await process_frame
	click(1320,90)
	await process_frame
	await process_frame
	check(panel.active and panel.rows.size()==1,"open")
	click(1650,455)
	await process_frame
	await process_frame
	check(v.groups(v.repo).size()==1,"single backup "+panel.message)
	click(1470,90)
	await process_frame
	await process_frame
	check(v.groups(v.repo).size()==3 and not DirAccess.dir_exists_absolute(v.repo+"/Trash"),"all backup "+panel.message)
	var job=v.plan()
	if job.has("error"):
		printerr(job.error)
		quit(3)
		return
	check(job.same==12 and job.changes.is_empty(),"unchanged")
	for path in hashes:
		check(hashes[path]==FileAccess.get_sha256(path.replace(Catalog.ROOT,v.repo+"/")),"byte copy")
	for folder in folders:
		check(DirAccess.rename_absolute(folder,"user://"+folder.get_file())==OK,"remove fixture")
	var rel=folders[0].trim_prefix(Catalog.ROOT)
	click(420,321)
	await process_frame
	await process_frame
	check(panel.restore and panel.rows.size()==1,"backup browser")
	click(1650,455)
	await process_frame
	await process_frame
	check(Catalog.entries(2).size()==1 and Catalog.entries(1).is_empty(),"single restore")
	click(1470,90)
	await process_frame
	await process_frame
	check(Catalog.entries(0).size()==1 and Catalog.entries(1).size()==1,"all restore")
	for path in hashes: check(FileAccess.get_sha256(path)==hashes[path],"preserve "+path)
	var reg=ui.campaign.store
	reg.root="user://published"
	reg.writable=true
	for folder in folders:
		for fast in [false,true]:
			var src=reg.source(folder,fast)
			check(reg.publish(folder,fast,src,{})=="" and reg.lookup(src.map_id)==src,"register")
	panel.close(ui)
	ui.tab=0
	ui.open_variant(Catalog.entries(0)[0],0,false)
	var uid_before=ui.d.uid
	ui.d.seed=701
	check(ui.save() and ui.d.uid==uid_before,"edit restored")
	var diff=v.plan()
	check(diff.changes.size()==1 and diff.conflicts.size()==1 and v.apply(diff)!="","confirm")
	ui.d.seed=702
	ui.save()
	check(v.apply(diff,true)!="","stale")
	ui.act("open")
	panel.open(ui)
	panel.restore=true
	panel.request(ui,rel)
	check(not panel.pending.is_empty(),"prompt")
	await process_frame
	await process_frame
	click(1200,912)
	check(ui.d.seed==702 and not panel.pending,"cancel restore")
	panel.request(ui,rel)
	await process_frame
	await process_frame
	click(1480,912)
	check(ui.d.seed!=702 and ui.d.uid==uid_before,"active reload")
	await process_frame
	await process_frame
	click(812,96)
	check(v.settings.get("auto",false) and Catalog.fetch(v.SETTINGS).get("auto",false),"toggle")
	panel.close(ui)
	ui.act("close")
	ui.d.seed=703
	ui.save()
	await process_frame
	check(panel.auto_prompt,"auto conflict")
	panel.execute(ui,true)
	check(v.plan().same==12 and v.settings.has("backup"),"auto status")
	check(v.configure("auto",false),"disable")
	ui.d.review=4
	check(ui.save_copy("approved") and ui.save(),"reapprove")
	var prev=reg.lookup("RUN_001_N")
	check(reg.publish(folders[0],false,reg.source(folders[0],false),prev)=="" and reg.lookup("RUN_001_N").data.seed==703,"re-register")
	var renamed=Catalog.rename(folders[0],"새_이름")
	job=v.plan()
	check(job.moves.size()==5 and v.apply(job,true)=="" and v.plan().same==12,"rename")
	var bad=Catalog.variant(renamed,false)
	var original=Catalog.fetch(bad)
	Catalog.store(bad,{})
	check(v.plan().has("error"),"invalid source")
	Catalog.store(bad,original)
	var broken=FailSecondInstall.new()
	broken.repo=v.repo
	var pair=[bad,Catalog.variant(renamed,true)]
	for file in pair:
		var next=Catalog.fetch(file)
		next.seed=1101
		Catalog.store(file,next)
	for restore in [false,true]:
		broken.calls=0
		var before=broken.plan(restore)
		check(broken.apply(before,true)!="" and broken.calls==2,"inject failure")
		check(broken.plan(restore)==before,"rollback all files")
	var other=Catalog.make(2,"차단")
	ui.open_data(ui.template(2,7,false))
	ui.group=other
	ui.save()
	var blocker=v.repo+"/"+other.trim_prefix(Catalog.ROOT)
	Catalog.store(blocker,{"blocked":true})
	original.seed=900
	Catalog.store(bad,original)
	var dest=bad.replace(Catalog.ROOT,v.repo+"/")
	var old_hash=FileAccess.get_sha256(dest)
	check(v.apply(v.plan(),true)!="" and FileAccess.get_sha256(dest)==old_hash and Catalog.fetch(bad).seed==900,"failed batch")
	print("BACKUP TEST errors ",errors)
	quit(errors)
