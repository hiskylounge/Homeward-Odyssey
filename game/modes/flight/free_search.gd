extends RefCounted

# Bounded beam on a 6-tick input grid. State stores the exact age of the
# last impulse, so coast, apex and terminal speed follow Motion.sample().
static func plan(m,variant):
	var step=6
	var dt=step/60.0
	var steps=int(m.target*60/step)
	var field=m.field
	var branch=variant%3
	var half=m.size/2
	var rise=[]
	var coast=[]
	for i in range(steps+1): coast.append(m.sample(i*dt)[0])
	m.press()
	for i in range(steps+1): rise.append(m.sample(i*dt)[0]-m.initial_y)
	# y, impulse age (-1 = no input), cost, linked input history
	var beam=[[m.initial_y,-1,0.0,[]]]
	var first=0
	var fork=0
	for index in steps:
		var x=index*dt*m.vx
		var end=x+dt*m.vx
		while first<field.pieces.size() and field.pieces[first].box.end.x<x-half.x: first+=1
		var low=half.y+14
		var high=1080-low
		var blocks=[]
		for j in range(first,field.pieces.size()):
			var box=field.pieces[j].box
			if box.position.x>end+half.x: break
			if box.end.x<x-half.x: continue
			if field.canyon:
				if field.pieces[j].side: high=minf(high,box.position.y-half.y-12)
				else: low=maxf(low,box.end.y+half.y+12)
			else: blocks.append(Vector2(box.position.y-half.y-9,box.end.y+half.y+9))
		while fork<field.forks.size() and x>field.forks[fork][0]+0.45*m.vx: fork+=1
		var aim=540.0
		if field.canyon: aim=(low+high)/2+[0,-35,35,-18,18,-55,55][variant%7]
		if fork<field.forks.size():
			var f=field.forks[fork]
			var top=branch==0 or (branch==2 and fork%2==0)
			var ahead=(f[0]-x)/m.vx
			var weight=clampf((2.2-ahead)/1.7,0,1)
			aim=lerpf(540,215 if top else 865,weight)
			if x<=f[0] and end>=f[0]:
				if top: high=minf(high,f[1]-f[2]/2-half.y)
				else: low=maxf(low,f[1]+f[2]/2+half.y)
		var merged={}
		for state in beam:
			for tap in 2:
				var age=0 if tap else state[1]
				var y=state[0]+rise[age+1]-rise[age] if age>=0 else coast[index+1]
				var a=minf(y,state[0])
				var b=maxf(y,state[0])
				if a<low or b>high: continue
				var clearance=minf(a-low,high-b)
				for pair in blocks:
					clearance=minf(clearance,maxf(pair.x-b,a-pair.y))
				if clearance<=0: continue
				var next_age=age+1 if age>=0 else -1
				var key=roundi(y/18)*64+mini(next_age,16)
				var cost=state[2]*0.82+absf(y-aim)+maxf(0,36-clearance)*4+tap*25
				if merged.has(key) and merged[key][2]<=cost: continue
				var history=[index*step,state[3]] if tap else state[3]
				merged[key]=[y,next_age,cost,history]
		beam=merged.values()
		if beam.is_empty(): return []
		beam.sort_custom(func(a,b):return a[2]<b[2])
		if beam.size()>90: beam.resize(90)
	var path=[]
	var history=beam[0][3]
	while not history.is_empty():
		path.append(history[0])
		history=history[1]
	path.reverse()
	return path
