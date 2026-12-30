extends SceneTree
const Lines=preload("res://campaign/story_lines.gd")
const Memory=preload("res://campaign/memory.gd")
const Journey=preload("res://campaign/journey.gd")
const TARGETS=["normal","true","dark","exp","machine","rock","bad"]
var trip=Journey.new(true)
var errors=0
var seen={}
var paths={}
var covered={}
var sample={}
var completed=0
var branches={}

func check(ok,what):
	if not ok:
		errors+=1
		if errors<8: printerr("FAIL ",what)

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"): quit(2); return
	check(not trip.source.error,trip.source.error)
	for aim in TARGETS:
		for trial in range(45):
			seed(100*TARGETS.find(aim)+trial)
			var outcome=travel(aim)
			seen[outcome]=seen.get(outcome,0)+1
			if outcome==aim and not paths.has(aim): paths[aim]=100*TARGETS.find(aim)+trial
			if errors: break
		if errors: break
	for aim in TARGETS: check(paths.has(aim),aim)
	for branch in ["A","B","C"]: check(branches.has(branch),"branch "+branch)
	var report=FileAccess.open("user://samples.json",FileAccess.WRITE)
	report.store_string(JSON.stringify({"samples":sample,"totals":seen,"seeds":paths,"paths":branches,"coverage":covered.keys()}))
	report.close()
	print("simulated ",seen," reproduce ",paths," covered ",covered.size())
	check(completed+seen.get("bad",0)==315,"all simulations reached a result")
	print("Completed ",completed," branches ",branches)
	print("CAMPAIGN ENDINGS errors ",errors)
	quit(int(errors>0))

func travel(aim):
	var legs={}
	var a=trip.arc
	var s={"node":"A2-01","flags":{"compass":true,"initial_system":"compass"},"message":"","log":[]}
	a.initialize(s)
	for step in 230:
		var id=s.node
		var r=s.run
		if id=="SUMMARY":
			if not sample.has(aim) and aim==r.ending:
				sample[aim]={"history":s.log,"path":r.path,"totals":r.counts,"jumps":r.jumps,"completed":r.completed,"marks":r.marks,"traits":r.traits}
			if r.ending!="bad":
				completed+=1
				branches[r.path]=branches.get(r.path,0)+1
				for leg in a.cfg.legs:
					var n={"LEG2":8,"LEG31":2,"LEG32":3,"LEG41":2,"LEG42":3,"LEG43":3 if r.path=="A" else 4}[leg]
					check(legs.get(leg,0)==n,leg+" "+str(legs))
				var sequence=s.log.filter(func(x):return x.node=="LEG43")
				for i in sequence.size(): check(sequence[i].arrival==a.event_id(4,a.cfg.legs.LEG43.paths[r.path][i]),"arrival")
				check(r.counts[0]==8 and r.counts[1]==5 and r.counts[2]==(8 if r.path=="A" else 9),"event counts "+str(r.counts))
				check(r.completed==r.jumps and r.jumps==(21 if r.path=="A" else 22),"travel counts "+str(r.jumps))
				if r.marks.has("beacon"): check(r.done.has("2막-S14"),"missing beacon")
				if r.done.has("2막-S25"): check(r.done.has("3막-S53"),"missing memory")
				if r.done.has("2막-S10") or r.marks.has("R_FIRST"): check(r.done.has("3막-S58"),"missing sanctuary")
				if r.marks.has("X_TRACK"): check(r.done.has("4막-S68"),"missing checkpoint")
				check(a.transmissions(r).is_empty(),"unanswered call")
				check(r.destination=="","unfinished destination")
				check(s.flags.solar_coords,"coordinates")
			return r.ending
		if id.begins_with("END-"):
			var final=a.present(s)
			var pages=Lines.pages(s,final)
			check(pages.back()[1]==final.body,"closing line "+id)
			var recalled=Memory.milestone(s,r.ending)
			if r.ending!="bad": check(recalled and pages.front()[1].contains(recalled),"earned recollection "+id)
			if r.ending=="bad": check(str(pages).contains(r.loss),"loss cause")
			for page in pages: check(page[0]!="동료","crew after ending")
		check(a.valid(s),"state "+id)
		if s.has('planet'):
			s.fuel=mini(5,s.fuel+trip.voyage.policy.exploration.resources[s.planet].rewards[-1])
			s.erase('planet')
			r.visits+=1
		var opts=a.options(s)
		var caption=a.present(s)
		check(not opts.is_empty() and caption.title!="","empty "+id)
		if not opts: return "stuck"
		var best=-999
		var ix=-1
		for i in opts.size():
			var o=opts[i]
			if o.get("blocked",false): continue
			var score=randf()
			if a.cfg.legs.has(id): score-=r.offers[i].cost*5
			if id=="A2-03": score+=100 if i==(2 if aim=="rock" else 0) else 0
			if id=="A5-02" or id=="CONTACT": score-=i*5
			if id=="A3-05": score-=i*4
			if o.get("trait","")==("냉혹함" if aim=="dark" else "이타성"): score+=3
			if id.begins_with("E"):
				if i==(0 if {"true":"E01","exp":"E03","machine":"E02"}.get(aim)==id else 1): score+=20
			var targets={"true":["2막-S28:기본 3","3막-S37:기본 2","4막-S76:기본 1"],"dark":["2막-S10:X03-01","2막-S11:기본 2","2막-S13:기본 2","2막-S21:기본 2","3막-S51:기본 2","3막-S37:기본 2","4막-S76:기본 3"],"exp":["2막-S02:기본 1","2막-S02:EX05-1","2막-S27:기본 2","4막-S68:기본 2"],"machine":["2막-S25:기본 1","2막-S12:기본 1","3막-S48:기본 3","3막-S54:기본 2"],"rock":["2막-S10:기본 1","2막-S11:기본 1","2막-S13:기본 1","3막-S58:기본 1","4막-S84:EX04-1"]}
			if id+":"+o.get("choice","") in targets.get(aim,[]): score+=10
			if score>best:
				ix=i
				best=score
		if ix<0:
			if a.cfg.legs.has(id):
				a.lose(s,"항로 차단")
				continue
			check(false,"all blocked "+id)
			return "stuck"
		if id in a.events.data: covered[id]=true
		var arrival=r.offers[ix].event if id in a.cfg.legs else ""
		var before=r.completed
		var current=r.destination
		if arrival!="": check(not r.done.has(arrival) and not current,"duplicate or stacked "+arrival)
		a.resolve(s,ix,not (aim=="bad" and id=="A2-03"))
		if id in a.cfg.legs: legs[id]=legs.get(id,0)+1
		if arrival: s.log[-1].arrival=arrival
		if current!="" and r.done.has(current):
			check(r.completed==before+1 and not r.destination,"trip not closed once "+current)
			check(not (s.node in a.voyage.events),"second event after "+current)
		else: check(r.completed==before,"non-trip counted "+id)
		if errors: return "error"
	check(false,"loop "+s.node)
	return "stuck"
