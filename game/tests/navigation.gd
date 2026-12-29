extends SceneTree
const Journey = preload("res://campaign/journey.gd")
const Storage = preload("res://editor/catalog.gd")
var errors = 0

func check(ok, message):
	if not ok:
		errors += 1
		printerr("FAIL ", message)

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"):
		quit(2)
		return
	var trip = Journey.new(true)
	check(not trip.source.error,trip.source.error)
	var links = Storage.fetch("res://data/story/map_links.json")
	var actions = 0
	var choices = 0
	for event in trip.voyage.events.values():
		for opt in event.options:
			choices += 1
			if opt.mode in ["RUN","FLAPPY","SHOOTING"]:
				actions += 1
				check(links.has(opt.key),opt.key)
	check(trip.voyage.events.size()==88 and choices==193 and actions==75,"V9 catalog")
	for story in [trip,Journey.new()]:
		var steps=story.book["P03-RUN"].options
		check(steps.size()==1 and steps[0].key=="P-03" and steps[0].mode=="RUN" and steps[0].target=="P04","second tutorial accessible")
	var systems=["translator","compass","stabilizer","booster"]
	for i in systems.size():
		check(trip.start("P03") and trip.resolve("P03",0),"discover")
		check(trip.state.node=="P03-OPEN" and trip.options().size()==4,"open box")
		check(trip.resolve("P03-OPEN",i),"find device")
		var saved=Journey.new(true)
		check(saved.restore() and saved.state.node=="P03-FOUND","restore discovery")
		check(saved.state.flags.initial_system==systems[i] and saved.state.message.contains(trip.book["P03-OPEN"].options[i].label),"selected device")
		for device in systems:
			check(saved.state.flags[device]==(device==systems[i]),"one device only")
		check(not saved.resolve("P03-OPEN",0) and saved.resolve("P03-FOUND",0),"no duplicate")
		check(not saved.resolve("P03-RUN",0,false) and saved.restore() and saved.state.node=="P03-RUN","loss keeps device")
		check(saved.resolve("P03-RUN",0) and saved.state.node=="P04","return to ship")
		var flags_at_ship=saved.state.flags.duplicate()
		flags_at_ship.joined=true
		check(trip.start("A2-04",flags_at_ship) and trip.options().size()==1 and trip.resolve("A2-04",0),"no override")
		check(trip.options().size()==(2 if i==1 else 1),"inherited compass")
	var flags = {"joined":true,"together":true}
	for joined in [true,false]:
		flags = {"joined":joined,"together":joined}
		for port in ["4막-S66","4막-S68","4막-S75"]:
			check(trip.start(port,flags),"start "+port)
			var options=trip.options()
			check(options.size()==(3 if port=="4막-S75" else 2),"conditional choice count")
			check(options[0].key.ends_with("동행" if joined else "단독"),"variant")
		for limit in [2,3,4,5]:
			trip.voyage.policy.candidates_by_act.act4=limit
			check(trip.start("NAV",flags),"start navigation")
			for section in ["NAV","NAV2"]:
				var count=2 if section=="NAV" else 3
				for i in count:
					check(trip.state.node==section and trip.state.visited.size()==i,"progress")
					check(trip.options().size()==mini(limit,5-i),"remaining candidates")
					for dest in trip.state.ports:
						check(dest not in trip.state.visited,"no repeated event")
					var resume=Journey.new(true)
					check(resume.restore() and resume.state==JSON.parse_string(JSON.stringify(trip.state)),"stable save")
					check(trip.resolve(section,0),"select destination")
					var selected=trip.state.node
					check(resume.restore() and resume.state.node==selected,"save during event")
					var opt=trip.options()[0]
					# Resolve non-action choices normally, simulate a loss for action choices.
					check(trip.resolve(selected,0,opt.mode==""),"event return")
					if opt.mode!="":
						check(not trip.state.log.back().success and trip.state.log.back().result==opt.log_failure,"failure log")
					check(trip.state.visited.count(selected)==1,"count once")
				if section=="NAV":
					check(trip.resolve("A4-02",1) and trip.resolve("A4-03",0),"between routes")
				else:
					check(trip.state.node=="A4-04","return to main")
	var legacy={"node":"NAV","log":[],"flags":{},"ports":["S70","S78"],"visited":["S69"],"preview":true,"message":"","version":1}
	check(Storage.store(trip.path,legacy) and trip.restore() and trip.state.ports==["4막-S70","4막-S78"],"legacy save")
	check(trip.resolve("NAV",0) and trip.resolve("4막-S70",0),"followup")
	check(trip.state.visited.size()==1 and trip.state.node=="4막-S70-after","wait for second choice")
	check(trip.resolve(trip.state.node,0) and trip.state.node=="A4-02","complete once")
	var normal=Journey.new()
	normal.voyage.policy.candidates_by_act.act4=null
	var start={"route":"","flags":{}}
	check(normal.voyage.prepare(start,"NAV")=="" and start.ports.size()==2,"default two destinations")
	normal.voyage.policy.default_candidates=null
	check(not normal.voyage.prepare({"route":"","flags":{}},"NAV").is_empty(),"no default for unresolved act")
	check(not normal.book.has("NAV_ACT2"),"trial isolated")
	for compass in [true,false]:
		check(trip.start("A2-03") and trip.resolve("A2-03",0),"act 2 entry")
		check(trip.resolve("A2-04",0 if compass else 1),"equip")
		check(trip.options().size()==(2 if compass else 1),"compass routes")
		var resume=Journey.new(true)
		check(resume.restore() and resume.options()==trip.options(),"saved prices")
		var offer=trip.options()[0]
		check(offer.label.contains("?")!=compass and not offer.label.contains(trip.book[offer.target].title),"hidden event")
		check(trip.resolve("NAV_ACT2",0) and trip.state.fuel==3-offer.cost,"charge once")
		check(resume.restore() and resume.state.node==offer.target and resume.state.fuel==trip.state.fuel,"resume on arrival")
		check(trip.resolve(offer.target,0,false) and trip.state.fuel==3-offer.cost and trip.state.visited==[offer.target],"failure counts once")
		trip.state.fuel=1
		trip.state.costs[trip.state.ports[0]]=2
		check(trip.resolve("NAV_ACT2",0)!=compass,"insufficient fuel")
		if compass:
			check(trip.state.node=="NAV_ACT2" and trip.state.fuel==1,"blocked without charge")
		else:
			check(trip.state.node=="A2-DRIFT" and trip.state.fuel==0 and resume.restore(),"drift checkpoint")
	trip.voyage.routes.NAV_ACT2.events=["2막-S01","2막-S04"]
	trip.voyage.policy.fuel_trial.costs=[3]
	check(trip.start("NAV_ACT2",{"compass":true,"joined":false}),"lighthouse trial")
	check(trip.resolve("NAV_ACT2",trip.state.ports.find("2막-S01")) and trip.state.fuel==0,"exact fuel arrival")
	check(trip.resolve("2막-S01",0) and trip.state.fuel==1 and trip.state.ports==["2막-S04"],"reward and remaining route")
	check(trip.can_explore(),"explore after event")
	var saved_ports=trip.state.ports.duplicate()
	var saved_costs=trip.state.costs.duplicate()
	var sample=trip.state.duplicate(true)
	var expected=[[0,0,0,0,0,1],[0,1,1,1,1,2],[0,1,1,2,2,3]]
	var secs=[19.799999,19.8,40.199999,40.2,60.1,60.0]
	for roll in 100:
		check(trip.voyage.resource_index(roll)==(0 if roll<5 else 1 if roll<20 else 2),"resource weights")
	for tier in 3:
		for j in secs.size():
			trip.state=sample.duplicate(true)
			trip.state.planet=tier
			check(trip.explore(j==5,secs[j],60.0),"apply exploration")
			check(trip.state.fuel==1+expected[tier][j],"reward %d/%d"%[tier,j])
			check(not trip.explore(true,60.0,60.0),"no replay")
			check(trip.state.ports==saved_ports and trip.state.costs==saved_costs and trip.state.visited==sample.visited,"offers preserved")
	trip.state=sample.duplicate(true)
	trip.state.planet=2
	trip.state.fuel=4
	check(trip.explore(true,90,90) and trip.state.fuel==5 and trip.state.log.back().gain==1,"cap")
	var loaded=Journey.new(true)
	check(loaded.restore() and not loaded.can_explore(),"no replay after reload")
	check(loaded.resolve("NAV_ACT2",0) and loaded.can_explore(),"next arrival")
	print("NAVIGATION TEST errors ",errors)
	quit(int(errors>0))
