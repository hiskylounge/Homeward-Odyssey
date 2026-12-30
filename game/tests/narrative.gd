extends SceneTree
# Exhaust the authored choices separately from the random-route tests.
const Journey=preload("res://campaign/journey.gd")
const Lines=preload("res://campaign/story_lines.gd")
const Memory=preload("res://campaign/memory.gd")
var t=Journey.new(true)
var a=t.arc
var seen={}
var failed={}
var checked=0
var errors=0
var observations=0
var followups={}

func check(ok,what):
	checked+=1
	if not ok:
		if errors<16: printerr("FAIL ",what)
		errors+=1

func clean(value):
	for token in ["FLAPPY","SHOOTING","RUN","막-S","기본 1","선택지 참조","★","X_TRACK","EX04","ML0","모티브","이타성 +"]:
		if value.contains(token): return false
	return not value.is_empty()

func fixture(id,crew):
	var s={"node":id,"log":[],"message":"","flags":{"joined":crew,"together":crew},"fuel":3}
	a.initialize(s)
	var r=s.run
	r.act=int(id.left(1)) if id.contains("막-S") else 4
	r.leg={2:"LEG2",3:"LEG31",4:"LEG41"}[r.act]
	r.rep=4
	r.snapshot=4
	r.done={"2막-S10":true,"2막-S25":true}
	r.done.erase(id)
	r.marks={"R_MID":true,"beacon":true}
	r.jumps=1
	r.destination=id if id.contains("막-S") and id!="4막-S71" else ""
	s.flags.translator=true
	s.flags.compass=true
	if id=="4막-S73": r.path="B"
	return s

func walk(s):
	var id=s.node
	var r=s.run
	var phase=r.phase
	var scene=a.present(s)
	var pages=Lines.pages(s,scene)
	check(clean(scene.body) and clean(scene.title),"scene "+id)
	for line in pages:
		check(clean(line[1]),"dialogue "+id)
		if not s.flags.together: check(line[0]!="동료" and not line[1].contains("동료"),"phantom "+id)
	var choices=a.options(s)
	check(choices.size() in [1,2,3],"choice count "+id)
	for i in choices.size():
		var o=choices[i]
		check(clean(o.label),"label "+o.key)
		if o.choice=="관찰": check(choices.size()==1 and not o.mode,"observation "+id)
		if o.mode: check(o.mode in ["RUN","FLAPPY","SHOOTING"],o.key)
		if not s.flags.together: check(not o.label.contains("동료"),"crew choice "+o.key)
		var outcomes=[true,false] if o.mode else [true]
		for won in outcomes:
			var after=s.duplicate(true)
			a.resolve(after,i,won)
			var entry=after.log.back()
			seen[entry.key]=true
			if not won: failed[entry.key]=true
			check(entry.success==won and entry.key==o.key and entry.choice==o.label,"settle "+o.key)
			check(clean(entry.result),"outcome "+entry.key+" "+entry.result)
			if phase=="" and id.contains("막-S"): check(entry.get("thought","")==a.events.data[id].thought,"memory "+o.key)
			if not s.flags.together: check(not entry.has("reply") and not entry.result.contains("동료"),"crew outcome "+o.key)
			if not won:
				check(after.node!=id and after.run.phase=="" and after.run.rep==r.rep,"no reward chain "+o.key)
				check(entry.result.begins_with(o.log_failure),"failure "+o.key)
			elif id.contains("막-S") and o.choice!="EX04-1":
				check(entry.result.begins_with(o.log_success),"success "+o.key)
			if after.node==id:
				check(phase=="" and after.run.phase=="post" and after.run.completed==0,"one followup "+id)
				if phase=="":
					followups[id]=true
					check(a.present(after).body==a.events.data[id].post,"specific followup "+id)
					walk(after)
			elif r.destination:
				check(after.run.completed==1 and after.run.done.has(id),"trip "+o.key)

func past_choices():
	var s=fixture("3막-S51",false)
	a.resolve(s,0,true)
	s.node="4막-S72"
	check(not a.present(s).body.contains("일지에 적은"),"heard pulse only")
	s=fixture("3막-S51",false)
	a.resolve(s,1,true)
	s.node="4막-S72"
	check(a.present(s).body.contains("일지에 적은"),"recorded pulse")
	s=fixture("4막-S73",false)
	check(a.present(s).body.contains("내 몸") and not a.present(s).body.contains("아버지"),"B body first")
	s.run.path="C"
	check(a.present(s).body.contains("아버지"),"C memory")
	s=fixture("2막-S13",true)
	s.run.snapshot=-1
	a.resolve(s,2,true)
	check(not s.log.back().success and s.run.phase=="fallback" and a.options(s).size()==2,"negotiation")
	check(not a.present(s).body.contains("다른 방법"),"specific response")
	a.resolve(s,0,false)
	check(s.run.completed==1 and s.log.size()==2,"one fallback")
	s=fixture("2막-S21",true)
	s.fuel=0
	check(a.options(s)[0].blocked,"no fuel")
	s.fuel=1
	s.run.reply=0
	a.resolve(s,0,true)
	check(s.fuel==0 and s.log[-1].reply.contains("문을 열어"),"earlier invitation")
	var diary=s.log.duplicate(true)
	s.flags.together=false
	s.node="4막-S76"
	check(not str(Lines.pages(s,a.present(s))).contains("동료") and diary==s.log,"preserve past only")
	for k in a.cfg.traits:
		s.log=[{"traits":[k]}]
		check(Memory.voice(s,1)==Memory.VOICE[k][1],"trait "+k)
	s.log=[{"node":"A1-01","choice":"출발","result":"","success":true}]
	check(not Memory.voice(s,0) and not Memory.chose(s,"2막-S08 / 기본 1"),"old log")
	s=fixture("E03",true)
	s.run.plan="machine"
	check(a.present(s).body.contains("취소"),"replace before committing")
	a.resolve(s,0,true)
	check(s.run.plan=="exp" and s.log[-1].result.contains("취소"),"replace promise")
	s=fixture("3막-S58",false)
	s.flags.translator=false
	s.run.done.clear()
	check(not a.present(s).body.contains("산맥에서") and a.options(s).size()==2,"no earlier encounter")
	for key in ["4막-S71","4막-S75"]:
		s=fixture(key,true)
		check(a.options(s).size()==3,"paired "+key)
		s.flags.together=false
		check(a.options(s).all(func(o):return o.get("companion","공통")=="공통"),"after separation "+key)

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"): quit(2); return
	check(not t.source.error,t.source.error)
	for id in t.voyage.events:
		var event=t.voyage.events[id]
		var cue=a.signals[id]
		check(clean(cue.action) and clean(cue.report) and not cue.report.contains(t.book[id].title),"clue "+id)
		if event.options.is_empty(): observations+=1
		for crew in [true,false]:
			var s=fixture(id,crew)
			walk(s)
			if id=="3막-S57":
				s.run.snapshot=-4
				walk(s)
	for id in ["E01","E02","E03","M4-검문"]: walk(fixture(id,false))
	for e in a.events.data.values():
		for o in e.options:
			check(seen.has(o.key),"untested "+o.key)
			if o.mode in ["SHOOTING","FLAPPY","RUN"]: check(failed.has(o.key),"untested loss "+o.key)
	past_choices()
	check(t.voyage.events.size()==88 and observations==19,"all stories")
	print("NARRATIVE checks ",checked," events ",t.voyage.events.size()," outcomes ",seen.size()," action losses ",failed.size()," observations ",observations," follow-ups ",followups.size()," errors ",errors)
	quit(int(errors>0))
