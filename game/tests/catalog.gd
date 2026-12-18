extends SceneTree
const Catalog=preload("res://editor/catalog.gd")
var ui
var errors=0
func _init(): run.call_deferred()
func check(ok,label):
	if not ok:
		print("FAIL ",label)
		errors+=1

func snap(id):
	if DisplayServer.get_name()=="headless": return
	ui.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Catalog_"+id+".png")

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="" or not OS.get_environment("APPDATA").contains("catalog-test"): quit(2); return
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	var old=ui.template(1,3,false)
	old.uid="legacy-test"
	var file=Catalog.ROOT+"drafts/legacy-test.json"
	check(Catalog.store(file,old),"legacy fixture")
	old.review=4
	Catalog.store(Catalog.ROOT+"approved/legacy-test.json",old)
	for i in 2: check(Catalog.import_old()==0,"import")
	var imported=Catalog.entries(1).filter(func(row):return Catalog.fetch(row.folder+"/legacy.json").get("uid")=="legacy-test")
	check(imported.size()==1 and imported[0].approved[0] and Catalog.fetch(file).review==0,"legacy pair")
	for mode in 3:
		var count=Catalog.entries(mode).size()
		for i in 12:
			ui.open_data(ui.template(mode,1+i%8,false))
			ui.act("name")
			ui.name_box.text=["기본 비행","운석 지대","경계 항로","구조 작전","협곡 돌파","고리 행성","달빛 지대","탈출 항로","붉은 균열","전초 기지","모래바람","귀환"][i]
			ui.act("apply")
			check(ui.group.contains("_%03d_"%(i+count+1)),"auto number "+ui.group)
		ui.act("open")
		check(ui.library.size()==count+12,"count")
		ui.act("next")
		check(ui.page==1,"page")
		ui.act("prev")
		ui.act("sort")
		ui.act("sort")
		ui.act("sort")
		ui.act("close")
	ui.act("open")
	ui.search.text="귀환"
	ui.filter_rows()
	check(ui.library.size()==1,"filter")
	var folder=ui.library[0].folder
	var uid=ui.d.uid
	ui.act("variant1:0")
	check(ui.group==folder and ui.d.fast_speed and ui.d.uid!=uid and ui.d.review==0,"pair")
	ui.d.review=4
	check(ui.save_copy("approved") and ui.save(),"approve")
	ui.act("open")
	ui.search.text="귀환"
	ui.filter_rows()
	ui.act("rename:0")
	ui.name_box.text="귀환_최종"
	ui.act("apply")
	check(ui.group.ends_with("귀환_최종") and Catalog.fetch(Catalog.variant(ui.group,false)).uid==uid and FileAccess.file_exists(Catalog.variant(ui.group,true,true)),"rename")
	ui.search.clear()
	ui.filter_rows()
	ui.act("next")
	await snap("list")
	ui.search.text="귀환"
	ui.filter_rows()
	ui.act("trash:0")
	ui.act("cancel")
	check(DirAccess.dir_exists_absolute(ui.group),"cancel")
	ui.act("trash:0")
	var prior=ui.group
	ui.act("apply")
	check(not DirAccess.dir_exists_absolute(prior) and DirAccess.dir_exists_absolute(Catalog.BIN+prior.get_file()),"trash")
	ui.act("close")
	ui.open_data(ui.template(2,7,false))
	check(ui.save() and ui.group.contains("_013_"),"no reuse")
	ui.act("open")
	await snap("home")
	print("CATALOG ERRORS ",errors)
	quit(errors)
