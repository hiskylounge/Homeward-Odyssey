extends SceneTree
const Main=preload("res://campaign/main.gd")
const Journey=preload("res://campaign/journey.gd")
const Storage=preload("res://editor/catalog.gd")
var errors=0

func _init(): run.call_deferred()

func check(value,label):
	if not value:
		errors+=1
		printerr("FAIL ",label)

func run():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"):
		quit(2)
		return
	var ui=Main.new()
	root.add_child(ui)
	var links=Storage.fetch(Main.MAP_LINKS)
	for scene in Journey.new().book.values():
		for opt in scene.options:
			if opt.mode!="":
				var id=links.get(opt.key)
				check(id is String and (id=="" or (Main.Registry.valid_id(id) and id.begins_with(opt.mode+"_"))),"map link "+opt.key)
	ui.links_path="user://links-"+str(Time.get_ticks_usec())+".json"
	ui.begin("P01")
	ui.choose(0)
	ui.choose(0)
	check(not ui.active and ui.trip.state.node=="P02","missing file")
	var invalid=FileAccess.open(ui.links_path,FileAccess.WRITE)
	invalid.store_string("{")
	invalid.close()
	ui.choose(0)
	check(not ui.active and ui.trip.state.node=="P02","broken JSON")
	for value in [null,123,"RUN_BAD","SHOOTING_001_N",""]:
		check(Storage.store(ui.links_path,{"P-02":value}),"write link")
		ui.choose(0)
		check(not ui.active and ui.trip.state.node=="P02","invalid or pending link")
	ui.begin("P01")
	ui.choose(0)
	ui.choose(0)
	check(ui.trip.state.node=="P02" and not ui.active,"missing binding")
	check(Storage.store(ui.links_path,{"P-02":"RUN_001_N"}),"update link without restart")
	ui.registry.root="user://fixture-"+str(Time.get_ticks_usec())
	ui.choose(0)
	check(not ui.active and ui.page.visible,"start error")
	var trial=Main.Trial.new()
	var data=trial.lookup("RUN_TRIAL").data
	data.uid="fixture"
	data.review=4
	var record={"version":1,"name":"test","map_id":"RUN_001_N","data":data}
	check(Storage.store(ui.registry.file(record.map_id),record),"fixture")
	ui.choose(0)
	var p=ui.active
	check(p!=null,"registered launch")
	if p:
		ui.choose(0)
		check(p==ui.active,"duplicate launch")
		p.model.x=p.total-1
		p.model.clock.elapsed=0
		p._physics_process(1.0/60)
		if p.exiting: p._physics_process(6.0)
		await process_frame
		await process_frame
		check(ui.trip.state.node=="P03" and ui.active==null,"RUN finish")
		ui.returned({},p,"RUN_001_N","P02",0)
		check(ui.trip.state.log.size()==2,"duplicate result")
	ui.trials()
	ui.begin("P01")
	for step in 3: ui.apply_choice(0)
	check(ui.trip.state.node=="P03-OPEN","open discovery")
	ui.first.pressed.emit()
	check(ui.stage.deciding and ui.stage.answers.size()==4,"device choices")
	ui.first.pressed.emit()
	check(ui.trip.state.node=="P03-FOUND","device revealed")
	check(Storage.store(ui.links_path,{"P-03":"RUN_001_N"}),"second tutorial fixture")
	ui.trip.book["P03-RUN"].hold_seconds=0.05
	ui.first.pressed.emit()
	check(not ui.stack.visible and not ui.active,"silent cut")
	await create_timer(0.1).timeout
	check(ui.active and ui.active.map_id=="RUN_001_N","automatic launch")
	if ui.active:
		ui.active.back()
		await process_frame
		await process_frame
	check(ui.trip.restore() and ui.trip.state.node=="P03-RUN" and ui.trip.state.flags.translator,"abort keeps device")
	for step in 15:
		ui.apply_choice(0)
	check(ui.trip.state.node=="A2-01","linear path")
	for i in 3:
		ui.begin("A2-03")
		ui.apply_choice(i)
		check(ui.trip.state.flags.joined==(i!=2),"companion")
		check(ui.trip.state.flags.get("extra_fuel",false)==(i==1),"shared flight")
	ui.begin("A3-05")
	ui.choose(1)
	ui.choose(0)
	check(ui.trip.state.node=="A3-07","no map")
	ui.begin("A3-05")
	ui.apply_choice(0)
	ui.choose(2)
	check(ui.trip.state.node=="A3-07","merge")
	ui.begin("NAV")
	var resume=Journey.new(true)
	check(resume.restore() and resume.state.ports==ui.trip.state.ports,"stable candidates")
	for id in ["4막-S70","4막-S79"]:
		ui.begin(id)
		ui.apply_choice(0)
		check(ui.trip.state.node==id+"-after","follow up")
		ui.choose(0)
		check(ui.trip.state.visited==[id] and not id in ui.trip.state.ports,"visit count")
		ui.choose(0)
		ui.apply_choice(1)
		check(ui.trip.state.node=="A4-02","navigation exit")
	ui.begin("4막-S74")
	ui.choose(0)
	check(ui.trip.state.message=="오류 정정","V9 no map")
	for i in 2:
		ui.begin("A4-02")
		ui.choose(i)
		ui.first.pressed.emit()
		var flight=ui.active
		check(flight!=null,"flight")
		if flight:
			var esc=InputEventKey.new()
			esc.pressed=true
			esc.keycode=KEY_ESCAPE
			flight._input(esc)
			await process_frame
			await process_frame
			check(not ui.active and ui.page.visible and ui.trip.state.log.is_empty(),"abort")
		ui.apply_choice(i,false)
		check(ui.trip.state.node=="A4-02","failure")
		ui.apply_choice(i)
		check(ui.trip.state.node=="A4-03","shared return")
	ui.begin("4막-S70")
	ui.apply_choice(0,false)
	check(ui.trip.state.node=="NAV" and ui.trip.state.visited==["4막-S70"],"no followup after failure")
	ui.begin("A4-08J-R")
	ui.apply_choice(0)
	var flight_save=Journey.new(true)
	check(flight_save.restore() and flight_save.state.node=="A4-08J-F","second map checkpoint")
	ui.apply_choice(0)
	check(ui.trip.state.flags.solar_coords and ui.trip.state.node=="A4-09","escape")
	ui.begin("A4-02")
	ui.launch(0,"SHOOTING_TRIAL",Main.Trial.new())
	ui.active.finished.emit({"map_id":"WRONG","success":true,"aborted":false})
	await process_frame
	await process_frame
	check(not ui.active and ui.trip.state.log.is_empty() and ui.page.visible,"mismatched id")
	for i in 2:
		ui.begin("A4-02")
		ui.choose(i)
		ui.first.pressed.emit()
		ui.active.freeze=0
		ui.active.model.t=ui.active.model.target
		ui.active._physics_process(1.0/60)
		if ui.active and ui.active.exiting: ui.active._physics_process(6.0)
		await process_frame
		await process_frame
		check(ui.trip.state.node=="A4-03" and not ui.active,"flight survival")
	ui.trials()
	ui.route_trials()
	ui.first.pressed.emit()
	check(ui.trip.state.node=="NAV" and ui.trip.state.flags.joined,"companion trial")
	ui.trip.voyage.policy.candidates_by_act.act4=5
	ui.begin("NAV2",{"joined":false,"together":false})
	var original=ui.trip.state.ports.duplicate()
	check(original.size()==5,"five candidates")
	ui.stack.get_child(7).pressed.emit()
	check(ui.trip.state.ports==original and ui.first.text.contains(ui.trip.book[original[4]].title),"paging keeps candidates")
	ui.first.pressed.emit()
	check(ui.trip.state.node==original[4],"last page selects correct event")
	ui.begin("NAV_ACT2",{"joined":false,"compass":true})
	ui.choose(0)
	var arrived=ui.trip.state.node
	var fuel=ui.trip.state.fuel
	var resume_planet=Journey.new(true)
	check(resume_planet.restore() and resume_planet.state.planet==ui.trip.state.planet,"resource persists")
	ui.choose(Main.EXPLORE)
	ui.first.pressed.emit()
	ui.active.back()
	await process_frame
	await process_frame
	check(ui.trip.can_explore() and ui.trip.state.fuel==fuel,"abort preserves exploration")
	ui.trip.state.planet=2
	check(Storage.store(ui.links_path,{"PLANET-RUN":"RUN_001_N"}),"registered resource map")
	ui.choose(Main.EXPLORE)
	ui.stack.get_child(4).pressed.emit()
	check(ui.active and ui.active.map_id=="RUN_001_N","registered exploration")
	ui.active.model.now=ui.active.d.duration*0.7
	ui.active.model.clock.result={"success":false}
	ui.active.back()
	await process_frame
	await process_frame
	check(ui.trip.state.fuel==fuel+2 and not ui.trip.can_explore(),"partial fuel")
	check(ui.trip.state.node==arrived and ui.trip.state.visited.is_empty(),"preserve story")
	ui.begin("NAV_ACT2",{"joined":false,"compass":true})
	ui.choose(0)
	ui.trip.state.planet=2
	fuel=ui.trip.state.fuel
	ui.choose(Main.EXPLORE)
	ui.first.pressed.emit()
	ui.active.model.x=ui.active.total-1
	ui.active.model.clock.elapsed=0
	ui.active._physics_process(1.0/60)
	if ui.active and ui.active.exiting: ui.active._physics_process(6.0)
	await process_frame
	await process_frame
	check(ui.trip.state.fuel==fuel+3 and not ui.trip.can_explore(),"finish line pays complete reward")
	ui.begin("NAV_ACT2",{"joined":false,"compass":true})
	ui.choose(0)
	ui.trip.state.planet=2
	fuel=ui.trip.state.fuel
	ui.choose(Main.EXPLORE)
	ui.stack.get_child(5).pressed.emit()
	ui.stack.get_child(4).pressed.emit()
	check(ui.trip.state.fuel==fuel+1 and ui.trip.state.log.back().progress==33,"simulation 33 percent")
	var saved=Journey.new()
	check(saved.restore() and saved.state.node=="P03","save separation")
	print("STORY FLOW TEST errors ",errors)
	quit(int(errors>0))
