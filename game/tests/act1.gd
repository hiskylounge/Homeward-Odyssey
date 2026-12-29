extends SceneTree
const Main=preload("res://campaign/main.gd")
const Storage=preload("res://editor/catalog.gd")
const Planner=preload("res://modes/flight/planner.gd")
var errors=0

func check(ok,message):
	if not ok:
		errors+=1
		printerr("FAIL ",message)

func _init():
	run.call_deferred()

func play(p):
	var inputs=[]
	if p.d.mode==0:
		check(p.run_path(),"RUN path "+p.d.id)
		inputs=p.check_path
	else:
		inputs=Planner.plan(p.runtime,p.cfg.values,false)
	var index=0
	while not p.ended() and p.tick<3600:
		if index<inputs.size() and p.tick==inputs[index]:
			p.model.press()
			index+=1
		p.advance()
	var ok=p.model.clock.result.get("success",false) if p.d.mode==0 else p.model.outcome=="success"
	print(p.map_id," ",p.d.id," ticks ",p.tick," success ",ok)
	p.back()
	return ok

func run():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"):
		quit(2)
		return
	var ui=Main.new()
	root.add_child(ui)
	ui.links_path="user://empty.json"
	var blank={}
	for id in ui.trip.book:
		if id.begins_with("A1-"): blank[id]=""
	check(Storage.store(ui.links_path,blank),"empty links")
	# Enter from the real story save path inside the isolated test profile.
	ui.begin("P01")
	ui.apply_choice(0)
	ui.apply_choice(0)
	ui.apply_choice(0)
	ui.apply_choice(2)
	ui.trip.resolve("P03-FOUND",0)
	ui.apply_choice(0)
	ui.first.pressed.emit()
	var actions=0
	for n in range(1,14):
		var id="A1-%02d"%n
		if ui.trip.state.node!=id:
			check(false,"expected "+id+" got "+ui.trip.state.node)
			break
		await process_frame
		await process_frame
		check(ui.stack.position.y+ui.stack.size.y<=1080,"layout "+id)
		check(not ui.trip.state.has("fuel") and ui.trip.state.flags.stabilizer,"preserve equipment "+id)
		if n==10: check(ui.stack.get_child(2).text.contains("정신 안정 장치"),"stabilizer")
		var mode=ui.trip.options()[0].mode
		var count=ui.trip.state.log.size()
		ui.first.pressed.emit()
		if mode:
			actions+=1
			if not ui.active:
				check(false,"launch "+id)
				break
			if n==1:
				var p=ui.active
				while not p.ended() and p.tick<600: p.advance()
				check(p.ended(),"unassisted failure")
				p.back()
				await process_frame
				await process_frame
				check(ui.first.text.contains("다시") and ui.trip.state.log.size()==count,"retry unchanged")
				ui.first.pressed.emit()
			check(play(ui.active),"play "+id)
			await process_frame
			await process_frame
		check(ui.trip.restore() and ui.trip.state.log.size()==count+1,"checkpoint "+id)
	check(actions==9 and ui.trip.state.node=="A2-01","meeting")
	ui.title()
	ui.first.pressed.emit()
	check(ui.trip.state.node=="A2-01" and ui.trip.state.flags.initial_system=="stabilizer","meeting resume")
	ui.trials()
	ui.begin("A1-10")
	check(not ui.stack.get_child(2).text.contains("정신 안정 장치"),"ordinary voice")
	ui.begin("A1-02")
	ui.choose(0)
	ui.first.pressed.emit()
	check(ui.active and ui.active.map_id=="RUN_TRIAL","debug preview fallback")
	ui.active.back()
	await process_frame
	await process_frame
	check(ui.trip.state.node=="A1-02" and ui.trip.state.log.is_empty(),"aborted trial")
	blank["A1-02"]="RUN_001_N"
	ui.registry.root="user://test-registry"
	var fixture=Main.Trial.new().lookup("RUN_TRIAL").data
	fixture.uid="act1-test"
	fixture.review=4
	check(Storage.store(ui.registry.file("RUN_001_N"),{"name":"test","map_id":"RUN_001_N","version":1,"data":fixture}),"fixture")
	check(Storage.store(ui.links_path,blank),"new link")
	ui.choose(0)
	ui.first.pressed.emit()
	check(ui.active and ui.active.map_id=="RUN_001_N","registered map wins")
	ui.active.back()
	await process_frame
	await process_frame
	blank["A1-02"]="RUN_999_N"
	check(Storage.store(ui.links_path,blank),"missing registration")
	ui.choose(0)
	ui.first.pressed.emit()
	check(not ui.active and ui.trip.state.node=="A1-02","invalid registration visible")
	ui.begin("P02")
	ui.apply_choice(0,false)
	check(ui.first.text.contains("다시") and ui.trip.state.node=="P02","prologue retry")
	print("ACT I TEST errors ",errors)
	quit(int(errors>0))
