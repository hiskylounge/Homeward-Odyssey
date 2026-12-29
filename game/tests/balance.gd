extends SceneTree

class MemoryTrip extends "res://campaign/journey.gd":
	func commit(next):
		state=next
		return true

var t=MemoryTrip.new(true)
var a=t.arc
var errors=0
var examples={}
var trace

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"): quit(2); return
	trace=FileAccess.open("user://trace.txt",FileAccess.WRITE)
	var report=FileAccess.open("user://balance.tsv",FileAccess.WRITE)
	report.store_line("start\treply\trun\tmap\tact2\tfirst\tact3\tact4\tact5\treturn\tmeanDone\tmeanRun\tmeanConsecutive\tmeanForced\tescape\tship\tdrift\tblocked\tother\ttranslated\triskFiltered\tmulti\tsavedFuel\tadded\tskipStop\tnewTranslator\tnewCompass\tnewStabilizer\tnewBooster")
	for gear in a.cfg.gear:
		for reply in 3:
			for supply in [0,70,100]:
				for rate in [100,90]:
					var row=[gear,reply+1,supply,rate,100]
					for i in 24: row.append(0)
					for n in 100: simulate(row,n)
					if row[9]+row[14]+row[15]+row[16]+row[17]+row[18]!=100: errors+=1
					for i in range(10,14): row[i]=row[i]/100.0
					report.store_line("\t".join(row.map(func(x):return str(x))))
	report.close()
	trace.close()
	print(examples)
	print("BALANCE errors ",errors)
	quit(int(errors>0))

func simulate(row,n):
	seed(n)
	var rng=RandomNumberGenerator.new()
	rng.seed=10000+n
	var s={"node":"A2-01","flags":{"initial_system":row[0]},"message":"","log":[]}
	s.flags[row[0]]=true
	a.initialize(s)
	var last=-2
	var added={}
	for turn in 230:
		var id=s.node
		var r=s.run
		if id=="SUMMARY":
			for act in range(3,6): row[act+3]+=int(r.act>=act)
			row[9]+=int(r.ending!="bad")
			row[10]+=r.completed
			row[11]+=r.visits
			row[23]+=added.size()
			for k in added: row[25+a.cfg.gear.find(k)]+=1
			var snapshot=r.duplicate()
			snapshot.loss=r.loss!=""
			trace.store_line(str([row.slice(0,4),n,snapshot,s.flags,s.get("fuel"),s.log.map(func(x):return [x.node,x.key,x.success,x.get("gain")])]))
			return
		t.state=s
		var opts=t.options()
		var leg=a.cfg.legs.has(id)
		var ix=-1
		var fuel=s.get("fuel",0)
		var planet=s.get("planet",-1)
		for i in opts.size():
			if opts[i].get("blocked",false): continue
			if ix<0 or (leg and s.flags.compass and r.offers[i].cost<r.offers[ix].cost): ix=i
		if id=="A2-03": ix=row[1]-1
		if leg and r.jumps==0: row[5]+=1
		if leg and ix<0 and t.can_explore(): row[13]+=1
		if leg and row[2] and t.can_explore() and fuel<a.cfg.capacity:
			row[12]+=int(last+1==r.jumps)
			last=r.jumps
			t.explore(row[2]==100,row[2],100)
			s=t.state
			r=s.run
			opts=t.options()
			if s.node=="END-bad": ix=-1
			else:
				ix=0
				if s.flags.compass:
					for i in opts.size():
						if r.offers[i].cost<r.offers[ix].cost: ix=i
		if ix<0:
			if not leg: errors+=1; return
			if s.node!="END-bad":
				row[24]+=1
				# Policy stops here. In game exploration is still possible.
				s.node="SUMMARY"
				r.ending="bad"
			failure(row,17,n,id,fuel,planet,ix)
			continue
		if leg:
			trace.store_line(str([r.offers,s.fuel,ix,opts.map(func(o):return o.blocked)]))
			row[21]+=int(opts.filter(func(o):return not o.blocked).size()>1)
			var offer=r.offers[ix]
			row[22]+=offer.distance-offer.cost
			if r.act==3 and s.flags.stabilizer:
				for risk in ["3막-S35","3막-S40"]: row[20]+=int(not r.done.has(risk))
		if id in ["2막-S05","2막-S13","3막-S58"] and not r.phase and s.flags.translator: row[19]+=1
		trace.store_line(str([id,ix,s.get("fuel"),s.get("planet"),r.completed,r.phase]))
		var won=not opts[ix].mode or rng.randi_range(1,100)<=row[3]
		a.resolve(s,ix,won)
		for k in a.cfg.gear:
			if k!=row[0] and s.flags[k]: added[k]=true
		if s.node=="END-bad":
			var cause=14 if id=="A2-03" else 15 if id=="CROSS" else 16 if leg else 17 if won else 18
			failure(row,cause,n,id,fuel,planet,ix)
	errors+=1

func failure(row,cause,n,id,fuel,planet,ix):
	row[cause]+=1
	if not examples.has(cause): examples[cause]=[row.slice(0,4),n,id,fuel,planet,ix]
