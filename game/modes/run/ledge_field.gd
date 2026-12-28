extends RefCounted

const Strip=preload("res://modes/run/track.gd").Strip
const EPS=0.00001
var blocks=[]
var dynamic=[]
var zones=[]
var tunnels=[]
var changed=false
var elapsed=0.0
var transport=0.0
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
			"fx":fx,"shield":fx.get("shield",not row.one_way),"gone":fx.get("blink",{}).get("delay",0)>0,"warning":0.0,"offset":0.0,"touch":-1.0,
			"movement":-1.0,"vented":false,"pool":null,"slot":-1}
		if fx.has("7"):
			var z=fx["7"]
			b.pool={"start":-1.0,"floor":row.y,"level":row.y-200,"kind":2+int(z.style),"rate":z.v,"cap":z.w}
		blocks.append(b)
		if row.get("underpass",false): tunnels.append(row)
		if fx.has("0") or fx.has("1"): zones.append(b)
		if fx.has("4") or fx.has("5") or fx.has("6") or fx.has("7") or fx.has("move") or fx.has("blink"): dynamic.append(b)

# The passage stays open even if its floor crumbles or moves away.
const ROOF=32.0
static func exit_x(row):
	return row.x+row.width-minf(row.width,row.get("exit_width",minf(600,row.width*.4)))

# A deck that meets the terrain or another deck has a walk-out exit.
# A high, closed end retains its jump-through window.
static func side_exit(track,row,rows):
	var end=row.x+row.width
	var s=track.parts[track.index(end)]
	if end>s.right or s.height(end)<=row.y+EPS: return true
	for other in rows:
		if other.get("underpass",false) and other.x<=end+EPS and other.x+other.width>end+EPS and absf(other.y-row.y)<EPS:
			return true
	return false

static func cutout(row,top,avatar):
	return top-row.y<=ROOF+avatar+EPS

var side_routes={}
func configure_routes(track):
	for row in tunnels:
		if side_exit(track,row,tunnels): side_routes[row.x]=true

func jump_exit(row,at):
	return at>=exit_x(row) and (not side_routes.has(row.x) or row.get("effects",{}).get("up_exit",false))

func tunnel(at):
	for row in tunnels:
		if at>=row.x-EPS and at<=row.x+row.width+EPS: return row
	return null

func below(s,at,feet):
	return at<=s.right and feet<s.height(at)-EPS and tunnel(at)!=null

func open_face(at,top,feet):
	var row=tunnel(at)
	return row!=null and (jump_exit(row,at) or cutout(row,top,height) or feet+height<=top-ROOF+EPS)

func roof(s,at,feet):
	if at>s.right or feet>=s.height(at)-EPS: return INF
	var row=tunnel(at)
	if row==null or jump_exit(row,at) or cutout(row,s.height(at),height): return INF
	return s.height(at)-ROOF-height

func passage_limit(m,at):
	if not tunnels: return at
	var current=m.track.parts[m.part]
	var dest=m.track.parts[m.track.index(at)]
	# Stop at a closed end until the player jumps through the marked exit.
	if below(current,m.x,m.y):
		var edge=at+signf(at-m.x)*radius
		var wall=m.track.parts[m.track.index(edge)]
		if edge<=wall.right and m.y<wall.height(edge)-EPS and not tunnel(edge) and not (at>m.x and side_routes.has(tunnel(m.x).x)):
			var row=tunnel(m.x)
			return maxf(m.x,row.x+row.width-radius) if at>m.x else minf(m.x,row.x+radius)
		if at<=dest.right and m.y<dest.height(at)-EPS and not tunnel(at): return m.x
	if roof(dest,at,m.y)<m.y-EPS and (below(current,m.x,m.y) or m.x>current.right):
		return m.x
	return at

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
	configure_routes(m.track)
	for b in zones:
		if b.fx.has("0"):
			b.slot=m.settings.size()
			m.settings.append(b.fx["0"].v)

func copy_state(other):
	elapsed=other.elapsed
	side_routes=other.side_routes.duplicate()
	for b in blocks:
		var src=other.blocks[b.floor.id]
		for key in ["gone","touch","movement","vented","slot","bottom","warning","offset"]: b[key]=src[key]
		b.floor.left=src.floor.left
		b.floor.right=src.floor.right
		b.floor.start=src.floor.start
		b.floor.end=src.floor.end
		if src.pool: b.pool=src.pool.duplicate()

# Local fields stop at a solid roof. Open exits still transmit effects.
func effect_cap(b,track,at):
	if not tunnels: return INF
	var strip=track.parts[track.index(at)]
	return roof(strip,at,b.floor.start)+height

func zone(m,key):
	var best=null
	for b in zones:
		if b.gone or not b.fx.has(key): continue
		var s=b.floor
		if m.support:
			if m.support==s: return b
			continue
		if m.x<s.left or m.x>s.right or m.y<s.start-EPS or m.y>s.start+b.fx[key].height: continue
		if m.y>=effect_cap(b,m.track,m.x): continue
		if not best or s.start>best.floor.start: best=b
	return best

func trigger(m):
	if not m.support or m.fail: return
	var b=blocks[m.support.id]
	if b.touch<0: b.touch=m.now
	if b.fx.has("move") and b.movement<0: b.movement=elapsed
	if b.pool and b.pool.start<0: b.pool.start=m.now
	if b.fx.has("3") and not b.vented:
		b.vented=true
		m.frozen_jump=m.icy(m.x)
		m.jumps=1
		m.begin_flight(m.course.launch_speed()*b.fx["3"].v)
		m.mark("jump")

# Isolated launches and jump previews start the chosen deck on its first visible frame.
func start_visible(row):
	for b in blocks:
		if b.row==row and b.fx.has("blink"):
			b.offset=b.fx.blink.delay
			b.gone=false

func disappear(m,b):
	b.gone=true
	changed=true
	if m.support==b.floor:
		m.coyote_end=m.now+m.course.coyote_seconds
		m.begin_flight(0)
		m.mark("fall")

func blink(m,b):
	var z=b.fx.blink
	var t=elapsed+b.offset-z.delay
	var phase=fposmod(t,z.show+z.hide)
	b.warning=0.0
	if t<0 or phase>=z.show:
		if not b.gone: disappear(m,b)
		return
	if b.gone:
		# Never restore a solid block through the player's body.
		if not b.one_way and overlaps(m.x,b.floor) and m.y<b.floor.start-EPS and m.y+height>b.bottom+EPS: return
		b.gone=false
		changed=true
	if z.show-phase<=z.warning: b.warning=z.show-phase

func travel(m,b,dt):
	var z=b.fx.move
	var s=b.floor
	if b.movement<0:
		if z.ride: return s.start
		b.movement=0.0
	var duration=maxf(EPS,Vector2(z.dx,z.dy).length()/z.speed)
	var t=elapsed-b.movement
	var leg=duration+z.pause
	if z.loop: t=fposmod(t,2*leg)
	var ratio=1.0-clampf((t-leg)/duration,0,1) if z.loop and t>=leg else clampf(t/duration,0,1)
	var left=move_toward(s.left,b.row.x+z.dx*ratio,absf(z.dx)*dt/duration)
	var delta=left-s.left
	if not b.gone and m.support==s:
		transport=delta/dt
	elif not b.gone and not b.one_way and m.y<s.start-EPS and m.y+height>b.bottom+EPS:
		# Stop a solid side at contact until the player clears it.
		if m.x+radius<=s.left+EPS: left=maxf(left,m.x+radius)
		elif m.x-radius>=s.right-EPS: left=minf(left,m.x-radius-b.row.width)
	if s.left!=left:
		s.left=left
		s.right=left+b.row.width
		if not b.gone: changed=true
	return move_toward(s.start,b.row.y+z.dy*ratio,absf(z.dy)*dt/duration)

func advance(m,dt):
	changed=false
	transport=0.0
	trigger(m)
	elapsed+=dt
	for b in dynamic:
		var s=b.floor
		if b.fx.has("blink"): blink(m,b)
		if b.fx.has("move"):
			var dest=travel(m,b,dt)
			if b.gone:
				s.start=dest
				s.end=dest
				b.bottom=dest-b.row.depth
			else: vertical(m,b,dest,dt)
			continue
		if b.gone: continue
		if b.fx.has("4") and b.touch>=0 and m.now>=b.touch+b.fx["4"].v:
			disappear(m,b)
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
		vertical(m,b,target,dt)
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

func vertical(m,b,target,dt):
	var s=b.floor
	if target==s.start: return
	if target>s.start:
		# Limit a rising deck at a solid ceiling instead of embedding the rider.
		if overlaps(m.x,s) and m.y>=s.start and m.y<target and m.support!=s:
			if not m.air or m.vy<=0 or (target-s.start)/dt>m.vy:
				s.start=m.y
				m.support=s
				m.land(s)
		if m.support==s: target=minf(minf(target,ceiling(m.x,m.y)),roof(m.track.parts[m.part],m.x,m.y))
	elif not b.one_way and overlaps(m.x,s) and m.y+m.course.avatar_height<=b.bottom+EPS:
		target=maxf(target,m.y+m.course.avatar_height+b.row.depth)
	if target<s.start and m.support==s:
		var below=floor_between(m.x,s.start-2*EPS,target)
		if below: m.stand_on(below)
	s.start=target
	s.end=target
	b.bottom=target-b.row.depth
	if m.support==s: m.y=target
	if m.support==s and m.x<=m.track.parts[m.part].right and target<m.track.parts[m.part].height(m.x) and not tunnel(m.x):
		m.support=null
		m.y=m.track.parts[m.part].height(m.x)
	changed=true

func after_move(m):
	trigger(m)
	for b in dynamic:
		if b.gone or not b.pool or b.pool.start<0: continue
		var p=b.pool
		p.floor=b.floor.start
		m.sample_lava(p)
		if m.x>=b.floor.left and m.x<=b.floor.right and m.y>=p.floor-EPS and m.y<=p.level and m.y<effect_cap(b,m.track,m.x):
			m.fail="LAVA"
