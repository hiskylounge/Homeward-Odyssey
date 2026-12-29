extends SceneTree
# Run under an isolated user:// directory. These fixtures cover transitions
# which an end-to-end success path cannot exercise reliably.
const Journey=preload("res://campaign/journey.gd")
const Storage=preload("res://editor/catalog.gd")
var t=Journey.new(true)
var errors=0
var checks=0

func verify(ok,label):
	checks+=1
	if not ok:
		printerr("FAIL ",label)
		errors+=1

func choose(id,i=0,success=true):
	verify(t.resolve(id,i,success),"resolve "+id)
	verify(t.restore(),"restore "+id)

func leg(id,position=0):
	verify(t.start("A2-01",{"compass":true}),"start")
	var s=t.state
	var r=s.run
	s.fuel=5
	r.act=t.arc.cfg.legs[id].act
	s.node=id
	r.leg=id
	r.step=position
	r.completed=position
	r.jumps=position
	r.counts[r.act-2]=position
	return s

func send_to(s,id,flight=""):
	s.run.offers=[{"event":id,"cost":1,"flight":flight,"distance":1}]
	choose(s.node)

func final_beacon():
	var s=leg("LEG2",6)
	send_to(s,"2막-S08","FLAPPY")
	verify(t.state.run.completed==6 and t.state.run.jumps==7,"flight not counted")
	choose("CROSS")
	verify(t.state.run.completed==6 and t.state.run.step==6,"arrival not counted")
	choose("2막-S08")
	verify(t.state.run.phase=="post" and t.state.run.completed==6,"post not counted")
	choose("2막-S08")
	verify(t.state.node=="LEG2" and t.state.run.step==7,"one resolved planet")
	verify(t.state.run.offers.size()==1 and t.state.run.offers[0].event=="2막-S14","last trip reserved")
	t.state.run.offers[0].flight=""
	choose("LEG2")
	choose("2막-S14",0,false)
	verify(t.state.node=="A2-05" and t.state.run.completed==8 and t.state.run.counts[0]==8,"no ninth trip")
	s=leg("LEG2",7)
	verify("2막-S08" not in t.arc.candidates(s),"no late opener")
	send_to(s,"2막-S16")
	choose("2막-S16")
	verify(t.state.node=="A2-05" and t.state.run.completed==8,"observation counted")

func direct_links():
	var s=leg("LEG32",1)
	s.run.done={"2막-S25":true,"2막-S10":true}
	s.run.marks={"R_FIRST":true,"M_BASE":true,"X_SAMPLE":true}
	t.arc.prepare(s)
	var ids=s.run.offers.map(func(o):return o.event)
	verify(ids.size()==2 and ids.has("3막-S58") and ids.has("3막-S53"),"both direct links before alternatives")
	s.run.offers[0].flight=""
	choose("LEG32")
	choose(ids[0],1)
	if t.state.node==ids[0]: choose(ids[0])
	verify(t.state.node=="LEG32" and t.state.run.offers.size()==1 and t.state.run.offers[0].event==ids[1],"never drop second link")
	s=leg("LEG42",2)
	s.run.marks.X_TRACK=true
	t.arc.prepare(s)
	verify(s.run.offers.size()==1 and s.run.offers[0].event=="4막-S68","last checkpoint reserved")
	s=leg("LEG31")
	s.run.marks.X_SAMPLE=true
	send_to(s,"3막-S42")
	choose("3막-S42")
	verify(t.state.node=="CONTACT" and t.state.run.completed==0,"contact follows same encounter")
	choose("CONTACT",1)
	verify(t.state.node=="LEG31" and t.state.run.completed==1,"refused contact counts once")
	verify(t.explore(false,5,15) and t.restore() and t.state.run.completed==1 and not t.can_explore(),"optional run does not count")
	s=leg("LEG2")
	s.flags.translator=true
	s.run.rep=-1
	send_to(s,"2막-S13")
	choose("2막-S13",2)
	verify(t.state.run.phase=="fallback" and t.state.run.completed==0,"failed negotiation")
	choose("2막-S13",0,false)
	verify(t.state.run.completed==1 and t.state.node=="LEG2","fallback counts once")
	s=leg("LEG2")
	send_to(s,"2막-S01","SHOOTING")
	choose("CROSS",0,false)
	verify(t.state.node=="END-bad" and t.state.run.completed==0 and t.state.run.jumps==1,"loss before planet")

func calls():
	var s=leg("LEG42",2)
	s.run.marks={"T_CLUE":true,"T_ANALYSIS":true,"M_BASE":true,"M_TECH":true,"X_TRACK":true,"X_SAMPLE":true}
	send_to(s,"4막-S68")
	choose("4막-S68",1)
	for id in ["E01","E02","E03"]:
		verify(t.state.node=="COMMS","bridge before "+id)
		choose("COMMS")
		choose(id,1)
		verify(t.state.run.completed==3 and t.state.run.counts[2]==3 and t.state.run.jumps==3,"separate "+id)
	verify(t.state.node=="A4-04","arrive at port")

func old_save():
	var s=leg("LEG2",1)
	var r=s.run
	r.erase("completed")
	r.erase("destination")
	s.node="CROSS"
	r.mode="FLAPPY"
	s.fuel=3
	r.queue=["2막-S02","2막-S04","2막-S09"]
	verify(Storage.store(t.path,s) and t.restore(),"legacy flight")
	verify(t.state.run.destination=="2막-S02" and t.state.run.step==0,"keep first paid destination")
	choose("CROSS")
	choose("2막-S02")
	var saved=t.state.duplicate(true)
	saved.run.erase("completed")
	saved.run.erase("destination")
	saved.run.step=1
	saved.run.queue=["2막-S04","2막-S09"]
	verify(Storage.store(t.path,saved) and t.restore(),"legacy post choice")
	choose("2막-S02",1)
	verify(t.state.fuel==3 and t.state.run.completed==1 and t.state.run.step==1,"no duplicate charge")
	verify(t.state.node=="LEG2" and not t.state.run.done.has("2막-S04") and not t.state.run.has("queue"),"queued extras removed")
	verify(t.restore() and t.state.run.completed==1,"idempotent upgrade")

func no_compass():
	var s=leg("LEG2")
	s.flags.compass=false
	s.run.done["2막-S08"]=true
	s.run.marks.beacon=true
	t.arc.prepare(s)
	verify(t.options().size()==1 and s.run.offers[0].event=="2막-S14","automatic route takes link")
	s=leg("LEG31")
	s.flags.compass=false
	s.run.done={"2막-S10":true,"2막-S25":true}
	s.run.marks={"T_CLUE":true,"R_FIRST":true,"X_SAMPLE":true,"D_EARLY":true,"M_BASE":true}
	var choices=t.arc.candidates(s)
	verify(choices.size()==5 and "3막-S37" in choices,"five available trips, shared source")
	verify(choices[0] in ["3막-S53","3막-S58"] and choices[1] in ["3막-S53","3막-S58"],"direct links before clues")
	verify(choices.count("3막-S58")==1,"one destination for multiple reasons")

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"): quit(2); return
	seed(441)
	final_beacon()
	direct_links()
	calls()
	old_save()
	no_compass()
	print("FREE TRAVEL checks ",checks," errors ",errors)
	quit(int(errors>0))
