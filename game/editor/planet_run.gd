extends "res://modes/run/comparison/route.gd"

const TYPES=["중력 이상","바람","빙판","간헐천","균열","융기","침하","용암 상승"]
var winds=[]

static func issue(ui,z,others):
	var k=int(z.kind)
	var a=z.a*ui.speed
	var b=z.b*ui.speed
	var prefix="%s %.2f초  ·  "%[TYPES[k],z.a]
	if a>=b: return prefix+"끝을 시작보다 뒤로 지정하세요"
	for other in others:
		if k>=3 and k<=6 and other.kind>=3 and other.kind<=6:
			if z.a<=other.b and z.b>=other.a: return prefix+"분출·균열·지각 변동 사이에 간격을 두세요"
		elif k==other.kind and z.a<other.b and z.b>other.a: return prefix+"같은 종류의 구간이 겹칩니다"
	if k>=3 and k<=6:
		var field=ui.model.track
		var s=field.parts[field.index(a)]
		if a<=s.left or b>=s.right or s.change or s.grade:
			return prefix+"평지 한 조각의 양 끝에서 조금 안쪽으로 배치하세요"
		if k>=4:
			for rock in ui.d.items:
				if rock.x>=a and rock.x<=b: return prefix+"움직이는 지면 위의 암석을 옮기세요"
	return ""

static func visible_env(ui):
	var env=ui.d.get("planet",{"gravity":1.0,"zones":[]}).duplicate(true)
	env.zones=env.zones.filter(func(z):return z.a<ui.d.duration)
	for z in env.zones: z.b=minf(z.b,ui.d.duration)
	return env

static func validate(ui):
	var seen=[]
	for z in visible_env(ui).zones:
		var msg=issue(ui,z,seen)
		if msg: return msg
		seen.append(z)
	return ""

func icy(at:float) -> bool:
	for r in ice_ranges:
		if at>=r[0] and at<r[1]:
			glide_seconds=r[2]
			return true
	return false

func wind_velocity() -> float:
	settings[6]=0
	if ledge_field and ledge_field.zones:
		var local=ledge_field.zone(self,"1")
		if local:
			var z=local.fx["1"]
			settings[3]=z.v
			settings[4]=z.w
			settings[5]=z.calm
			settings[6]=int(z.style)+1
			return super.wind_velocity()
	for r in winds:
		if x>=r.a and x<r.b:
			settings[3]=r.v
			settings[4]=r.w
			settings[5]=r.calm
			settings[6]=int(r.style)+1
			break
	return super.wind_velocity()

func basin(a,b):
	var low=INF
	for s in track.parts:
		var l=maxf(a,s.left)
		var r=minf(b,s.right)
		if l>r: continue
		low=minf(low,minf(s.height(l),s.height(r)))
		if s.change>0: low=minf(low,s.height(clampf(s.left-s.grade/s.change,l,r)))
	return low if is_finite(low) else track.parts[track.index(a)].end

func configure(env):
	settings=DEFAULT_AIR.duplicate()
	settings[1]=env.gravity
	layout_id=1
	ice_ranges=[]
	var zones=env.zones.duplicate(true)
	zones.sort_custom(func(a,b):return a.a<b.a)
	for z in zones:
		z.a*=speed
		z.b*=speed
		match int(z.kind):
			0:
				bands.append([z.a,z.b,settings.size()])
				settings.append(z.v)
			1: winds.append(z)
			2:
				surface=1
				ice_ranges.append([z.a,z.b,z.v])
			3:
				vents.append(z.a)
				vent_specs[z.a]={"width":z.b-z.a,"boost":z.v}
			4:
				split_flat(z.b)
				patches.append({"a":z.a,"b":z.b,"strip":track.parts[track.index(z.a)],"at":-1.0,"gone":false,"delay":z.v})
			5,6:
				motion=1
				var s=split_flat(z.a)
				split_flat(z.b)
				plates.append({"s":s,"base":s.start,"at":-1.0,"done":false,"motion":3 if z.kind==6 else int(z.style)+1,"amp":z.v,"seconds":z.w})
			7:
				lava_kind=2
				var h=basin(z.a,z.b)
				pools.append({"a":z.a,"b":z.b,"floor":h,"start":-1.0,"level":h-(200 if z.style==0 else 100),"phase":"대기","kind":2+int(z.style),"rate":z.v,"cap":z.w})
	track.hazards.clear()
	for i in track.parts.size():
		var s=track.parts[i]
		s.id=i
		if s.gap or s.rise: track.hazards.append(i)
	part=track.index(x)
	update_gravity()

func fork_motion():
	var clone=super.fork_motion()
	clone.course=course.duplicate()
	clone.settings=settings.duplicate()
	clone.bands=bands
	clone.layout_id=layout_id
	clone.gravity_slot=gravity_slot
	clone.winds=winds
	clone.ice_ranges=ice_ranges
	clone.momentum=momentum
	clone.frozen_jump=frozen_jump
	clone.glide_seconds=glide_seconds
	return clone
