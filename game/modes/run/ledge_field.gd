extends RefCounted

const Strip=preload("res://modes/run/track.gd").Strip
const EPS=0.00001
var blocks=[]
var dynamic=[]
var zones=[]
var changed=false
var radius:float
var height:float

func _init(rows,course):
	radius=course.capsule_size.x*0.5
	height=course.avatar_height
	for row in rows:
		var floor_strip=Strip.new()
		floor_strip.left=row.x
		floor_strip.right=row.x+row.width
		floor_strip.start=row.y
		floor_strip.end=row.y
		floor_strip.id=blocks.size()
		var fx=row.get("effects",{})
		var b={"floor":floor_strip,"bottom":row.y-row.depth,"one_way":row.one_way,"row":row,
			"fx":fx,"shield":fx.get("shield",not row.one_way),"gone":false,"touch":-1.0,
			"movement":-1.0,"vented":false,"pool":null,"slot":-1}
		if fx.has("7"):
			var z=fx["7"]
			b.pool={"start":-1.0,"floor":row.y,"level":row.y-200,"kind":2+int(z.style),"rate":z.v,"cap":z.w}
		blocks.append(b)
		if fx.has("0") or fx.has("1"): zones.append(b)
		if fx.has("4") or fx.has("5") or fx.has("6") or fx.has("7"): dynamic.append(b)

func overlaps(at,s):
	return at+radius>s.left+EPS and at-radius<s.right-EPS

# Resolve sides first, then sweep feet/head vertically at the resulting X.
# Exact tangencies allow walking across seams and jumping beside a wall.
func horizontal(x,y,at):
	for b in blocks:
		if b.gone: continue
		var s=b.floor
		if b.one_way or y>=s.start-EPS or y+height<=b.bottom+EPS: continue
		if x+radius<=s.left+EPS: at=minf(at,s.left-radius)
		elif x-radius>=s.right-EPS: at=maxf(at,s.right+radius)
	return at

func floor_between(at,from_y,to_y):
	var best=null
	for b in blocks:
		if b.gone: continue
		var s=b.floor
		if s.start>from_y+EPS or s.start<to_y-EPS or not overlaps(at,s): continue
		if best==null or s.start>best.start: best=s
	return best

func ceiling(at,feet):
	var stop=INF
	for b in blocks:
		if b.gone or b.one_way or b.bottom<feet+height-EPS or not overlaps(at,b.floor): continue
		stop=minf(stop,b.bottom-height)
	return stop

func spawn_height(at,feet):
	# A section boundary may cut through several stacked solid blocks.
	for i in blocks.size()+1:
		var top=feet
		for b in blocks:
			if not b.gone and not b.one_way and overlaps(at,b.floor) and feet+height>b.bottom+EPS:
				top=maxf(top,b.floor.start)
		if top==feet: return top
		feet=top
	return feet

func bind(m):
	for b in zones:
		if b.fx.has("0"):
			b.slot=m.settings.size()
			m.settings.append(b.fx["0"].v)

func copy_state(other):
	for b in blocks:
		var src=other.blocks[b.floor.id]
		for key in ["gone","touch","movement","vented","slot","bottom"]: b[key]=src[key]
		b.floor.start=src.floor.start
		b.floor.end=src.floor.end
		if src.pool: b.pool=src.pool.duplicate()

func zone(m,key):
	var best=null
	for b in zones:
		if b.gone or not b.fx.has(key): continue
		var s=b.floor
		if m.support:
			if m.support==s: return b
			continue
		if m.x<s.left or m.x>s.right or m.y<s.start-EPS or m.y>s.start+b.fx[key].height: continue
		if not best or s.start>best.floor.start: best=b
	return best

func trigger(m):
	if not m.support or m.fail: return
	var b=blocks[m.support.id]
	if b.touch<0: b.touch=m.now
	if b.pool and b.pool.start<0: b.pool.start=m.now
	if b.fx.has("3") and not b.vented:
		b.vented=true
		m.frozen_jump=m.icy(m.x)
		m.jumps=1
		m.begin_flight(m.course.launch_speed()*b.fx["3"].v)
		m.mark("jump")

func advance(m,dt):
	changed=false
	trigger(m)
	for b in dynamic:
		if b.gone: continue
		var s=b.floor
		if b.fx.has("4") and b.touch>=0 and m.now>=b.touch+b.fx["4"].v:
			b.gone=true
			changed=true
			if m.support==s:
				m.coyote_end=m.now+m.course.coyote_seconds
				m.begin_flight(0)
				m.mark("fall")
			continue
		var up=b.fx.has("5")
		if not up and not b.fx.has("6"): continue
		var z=b.fx["5" if up else "6"]
		if b.movement<0:
			if up and z.style==0:
				if m.x<s.left-700 or m.x>s.right+700 or absf(m.y-s.start)>700: continue
			elif b.touch<0: continue
			b.movement=m.now
		var target=b.row.y+z.v*(1 if up else -1)*smoothstep(0,1,(m.now+dt-b.movement)/z.w)
		if target==s.start: continue
		if target>s.start:
			# Limit a rising deck at a solid ceiling instead of embedding the rider.
			if overlaps(m.x,s) and m.y>=s.start and m.y<target and m.support!=s:
				if not m.air or m.vy<=0 or (target-s.start)/dt>m.vy:
					s.start=m.y
					m.support=s
					m.land(s)
			if m.support==s: target=minf(target,ceiling(m.x,m.y))
		elif not b.one_way and overlaps(m.x,s) and m.y+m.course.avatar_height<=b.bottom+EPS:
			target=maxf(target,m.y+m.course.avatar_height+b.row.depth)
		if target<s.start and m.support==s:
			var below=floor_between(m.x,s.start-2*EPS,target)
			if below: m.stand_on(below)
		s.start=target
		s.end=target
		b.bottom=target-b.row.depth
		if m.support==s: m.y=target
		if m.support==s and m.x<=m.track.parts[m.part].right and target<m.track.parts[m.part].height(m.x):
			m.support=null
			m.y=m.track.parts[m.part].height(m.x)
		changed=true
	if changed and m.skyfall:
		for ray in m.skyfall.active:
			if ray.stop<=m.now: continue
			var future=ray.duplicate()
			future.x+=ray.vx*(m.now-ray.at)
			future.y+=ray.vy*(m.now-ray.at)
			future.at=m.now
			m.Geo.environment(m,future)
			ray.stop=future.stop
			ray.surface=future.surface

func after_move(m):
	trigger(m)
	for b in dynamic:
		if not b.pool or b.pool.start<0: continue
		var p=b.pool
		p.floor=b.floor.start
		m.sample_lava(p)
		if m.x>=b.floor.left and m.x<=b.floor.right and m.y>=p.floor-EPS and m.y<=p.level:
			m.fail="LAVA"
