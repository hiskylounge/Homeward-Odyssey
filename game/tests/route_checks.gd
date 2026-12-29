extends SceneTree
const Main=preload("res://campaign/main.gd")
var errors=0

func check(ok,what):
	if not ok:
		errors+=1
		printerr("FAIL ",what)

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"): quit(2); return
	run.call_deferred()

func run():
	var ui=Main.new()
	root.add_child(ui)
	seed(29)
	ui.begin("P01")
	check(not ui.trip.chapter_start("A4-11","B"),"no debug in real saves")
	for i in 4:
		ui.trials()
		ui.equipment_trial()
		ui.stack.get_child(i+3).pressed.emit()
		var t=ui.trip
		check(t.state.flags.get(t.arc.cfg.gear[i],false),"equipped")
		var reply=i%3
		check(t.resolve("A2-01",0) and t.resolve("A2-02",0) and t.resolve("A2-03",reply),"meeting")
		check(t.state.fuel==3+reply and t.state.flags.joined==(reply!=2),"supply")
		check(t.resolve("A2-04",0),"first offers")
		var offers=t.state.run.offers.duplicate(true)
		check(t.restore() and is_equal_approx(t.state.fuel,3+reply),"resume")
		check(t.options().size()==(2 if i==1 else 1),"route count")
		check(t.options()[0].label.contains("?")==(i!=1),"masked cost")
		check(t.state.run.offers[0].event==offers[0].event,"keep destination")
		if i==3: check(offers[0].cost==maxi(1,offers[0].distance-1),"booster")
		t.state.run.offers[0].cost=3
		t.state.fuel=1
		if i==1:
			check(not t.resolve("LEG2",0) and t.state.fuel==1,"fuel guard")
		else:
			check(t.resolve("LEG2",0) and t.state.node=="END-bad","drift")
	for path in ["A","B","C"]:
		ui.trials()
		ui.chapter_start("A4-11",path)
		var t=ui.trip
		check(t.restore() and t.resolve("A4-11",0),"late entry")
		check(t.state.run.path==path and t.state.node=="LEG43","path")
		var amount=t.state.run.offers[0].cost
		t.state.run.offers[0].flight="SHOOTING"
		check(t.resolve("LEG43",0) and t.restore() and t.state.fuel==5-amount,"charge once")
		check(t.resolve("CROSS",0,false) and t.state.node=="END-bad","fatal flight")
		check(t.restore() and t.resolve("END-bad",0) and t.state.node=="SUMMARY","epilogue")
	ui.trials()
	ui.chapter_start("A3-01","C")
	var trip=ui.trip
	check(trip.resolve("A3-01",0),"3 preview")
	trip.state.run.offers[0].event="3막-S38"
	trip.state.run.offers[0].flight=""
	check(trip.resolve("LEG31",0) and trip.can_explore(),"arrive")
	check(trip.resolve("3막-S38",0,false) and trip.state.run.counts[1]==1,"side failure")
	check(trip.state.run.jumps==1 and trip.restore(),"travel count")
	check(trip.explore(true,15,15) and not trip.explore(true,15,15),"one exploration")
	check(trip.state.run.visits==1 and trip.state.run.counts[1]==1,"separate counters")
	ui.trials()
	ui.chapter_start("A4-01","A")
	check(ui.trip.resolve("A4-01",0) and ui.trip.state.node=="LEG41","4 preview")
	ui.title()
	check(ui.trip.state.node=="P01","real save intact")
	await process_frame
	print("ROUTE CHECKS errors ",errors)
	quit(int(errors>0))
