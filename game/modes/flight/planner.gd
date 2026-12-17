extends RefCounted
const Motion=preload("res://modes/flight/motion.gd")

# Search impulse times on the 60 Hz clock. Conservative rectangular corridors
# guide the search; only a complete replay against actual shapes can pass.
static func course(lanes,x):
	var left=0.0
	var center=540.0
	for lane in lanes:
		if x<lane.left: return lerpf(center,lane.mid,clampf((x-left)/(lane.left-left),0,1))
		if x<=lane.right: return lane.mid
		left=lane.right
		center=lane.mid
	return center

static func plan(stage,settings,fast,variant=0):
	var model=Motion.new(stage,settings,fast)
	if stage.get("kind") in ["free","canyon"]:
		return preload("res://modes/flight/free_search.gd").plan(model,variant)
	var tick=0
	var inputs=[]
	var limit=int(stage.duration*60)
	var offset=[0,12,-12,22,-22,6,-6][variant%7]
	var rise=0.5*model.impulse*model.apex
	var lanes=model.field.lanes
	var stride=1 if variant>0 else 3
	while tick<limit:
		inputs.append(tick)
		model.press()
		var best=INF
		var next=1
		for k in range(1,mini(361,limit-tick+1),stride):
			var at=(tick+k)/60.0
			var y=model.sample(at)[0]
			var ideal=course(lanes,model.vx*at)+rise*0.5+offset
			var score=absf(y-ideal)
			if k<model.apex*60: score+=rise*2
			if score<best:
				best=score
				next=k
			if y>ideal+120 and k>model.apex*60: break
		if tick+next>=limit: break
		tick+=next
		model.t=tick/60.0
		var p=model.sample(model.t)
		model.y=p[0]
		model.vy=p[1]
	return inputs

static func replay(stage,settings,fast,inputs):
	var model=Motion.new(stage,settings,fast)
	var cursor=0
	for tick in int(stage.duration*60):
		if cursor<inputs.size() and tick==inputs[cursor]:
			model.press()
			cursor+=1
		model.advance(1.0/60)
		if model.outcome!="": break
	return model
