extends RefCounted
## Fixed-step side view. All distances are in the 1920 x 1080 design space.
const X = 418.0
const FLOOR_Y = 814.0
const MIN_Y = 219.0
const MAX_Y = 861.0
const SPEED = 354.0
const GATES = {
	"first":[635.0,3.8,123.0],"second":[439.0,3.45,127.0],
	"ring":[545.0,3.65,142.0],"solo":[495.0,4.1,176.0],
	"hook":[588.0,4.8,115.0],"copy":[445.0,4.2,157.0],"cart":[602.0,4.3,154.0]
}
const Gear = preload("res://campaign/route8/gear.gd")
var device = ""
var shield = false
var spent = false
var high = false
var burst = false
var tension = false
var warn_early = false
var launch_at = 0.62
var fire_interval = 2.05
var phase = ""
var mode = ""
var result = ""
var time = 0.0
var pending = false
var y = 0.0
var vy = 0.0
var jumps = 0
var rocks = []
var target = 0.0
var duration = 0.0
var radius = 0.0
var life = 2
var turret = 3
var shots = []
var rounds = []
var reload_time = 0.0
var next_shot = 1.0
var hurt = 0.0
var flash = 0.0
var ready = false
var obstacle = -1
var tip = ""

func _init(key,kind,hit=false):
	phase = key
	mode = kind
	if kind == "RUN":
		y = FLOOR_Y
		rocks = [[2.48,83,78],[4.86,110,102]]
		if key in ["bench","wire"]: rocks = [[3.8,74,82],[6.03,98,86],[8.25,82,90]]
		if key in ["sea","handle"]: rocks = [[3.8,83,78],[6.18,110,102]]
		if key == "flee" or key == "mine": rocks = [[2.4,94,86],[4.26,87,97],[6.5,128,108]]
		duration = rocks[-1][0] + 1.55
		tip = "바위가 가까워지면 점프하세요. 공중에서 한 번 더 뛸 수 있습니다."
		if key in ["wire","sea","bench","handle"]: tip = "발밑의 표시가 켜지면 Space를 한 번 누르세요. 공중에서 한 번 더 뛸 수 있습니다."
	elif kind == "FLAPPY":
		y = {"second":635.0,"ring":470.0,"hook":410.0}.get(key,510.0)
		target = GATES[key][0]
		duration = GATES[key][1]
		radius = GATES[key][2]
		tip = "짧게 눌러 높이를 맞추세요. 빛나는 원 안으로 통과합니다."
		if key == "hook": tip = "돌풍이 잦아든 뒤 견인 고리 높이에 맞추세요. 연결 기회는 한 번입니다."
		if key == "ring": tip = "안쪽 고리를 잡아 줄을 당기세요. 바깥으로 나가면 혼자 통과합니다."
	else:
		y = 420.0 if key == "shot" else 672.0
		duration = 3.2 if key == "shot" else 13.0
		life = 1 if hit else 2
		turret = 2 if key == "unlock" else 3
		tip = "붉은 조준선에서 벗어나세요. 누르면 상승하며 발사하고 놓으면 내려갑니다." if key == "shot" else "포대와 높이를 맞추고 발사하세요. 붉은 조준선에서 벗어나세요."

func configure(s):
	device = s.gear
	shield = Gear.protected(s)
	var flags = s.flags
	if phase=="bench" and device in Gear.FIELD:
		match device:
			"compass": rocks = [[3.72,75,95],[5.91,69,98],[8.65,84,85]]
			"booster": rocks = [[3.80,99,82],[6.25,82,94]]
			"stabilizer": rocks = [[3.80,72,76],[6.50,88,91],[8.55,98,81]]
		duration = rocks[-1][0]+1.55
	if phase in ["first","second"]:
		high = "high" in flags
		burst = "burst" in flags
		tension = "tension" in flags
		warn_early = "voice" not in flags and not tension
		if high:
			target = 411.0 if phase=="first" else 395.0
			if phase=="first": radius = 78.0
			else: y = 411.0
			tip = "입구가 좁습니다. 미리 상승해서 첫 표지를 통과하고 비슷한 높이로 다음 원을 맞추세요."
		elif burst: tip = "첫 표지 직후 자동으로 한 번 상승합니다. 잠깐 손을 떼고, 다시 눌러 고도를 맞추세요. 완충은 없습니다."
		elif tension: tip = "예고음이 꺼졌습니다. 첫 표지를 지나 견인줄이 당길 때 위로 꺾으세요."
	if phase in ["shot","fire"]:
		if "outer" in flags:
			launch_at += 1.8
			duration += 1.8
			next_shot = 1.7
			fire_interval = 3.1
		if phase=="shot" and "dive" in flags:
			y = 735.0
			launch_at = 0.24
			duration = 2.82

func start():
	ready = true
	if burst and phase=="second": vy = -395.0

func absorb():
	if hurt>0.0: return true
	if not shield: return false
	shield = false
	spent = true
	hurt = 1.0
	return true

func arrival_time():
	return launch_at+(1510.0-X)/486.0

func press():
	if not ready or result: return
	if mode == "RUN" and jumps < 2:
		jumps += 1
		vy = -905.0 if jumps == 1 else -765.0
	elif mode == "FLAPPY":
		vy = -264.0
	elif mode == "SHOOTING":
		pending = true

# Jump apex is at 0.44 s. Keep the whole cue inside the clearance window.
func jump_in():
	for rock in rocks:
		if rock[0] - time > 0.27: return rock[0] - time
	return -1.0

func rock_x(r):
	return X + (r[0]-time)*SPEED

func gate_x():
	return X + (duration-time)*328.0

func gun_y():
	return 392.0 if phase == "shot" else 478.0 + 89.0 * sin(time*1.14)

func first_x():
	return 1510.0 - maxf(time-launch_at,0.0)*486.0

func tick(dt,held):
	if not ready or result: return
	time += dt
	hurt = maxf(0.0,hurt-dt)
	flash = maxf(0.0,flash-dt)
	match mode:
		"RUN": run_step(dt)
		"FLAPPY": fly_step(dt)
		"SHOOTING": shoot_step(dt,held)

func run_step(dt):
	vy += 2020.0 * dt
	y += vy * dt
	if y >= FLOOR_Y:
		y = FLOOR_Y
		vy = 0.0
		jumps = 0
	for j in rocks.size():
		var rock = rocks[j]
		if absf(rock_x(rock)-X) < rock[2]*0.5 + 21.0 and y > FLOOR_Y - rock[1] + 9.0:
			obstacle = j
			result = {"sea":"miss","bench":"slip","handle":"slip","sand":"miss","flee":"fall","wire":"miss","mine":"fall"}[phase]
			return
	if time >= duration:
		result = {"sea":"safe","bench":"ok","handle":"ok","sand":"run","flee":"go","wire":"reach","mine":"look"}[phase]

func fly_step(dt):
	vy = minf(248.0,vy + dt*571.0)
	y += vy*dt
	if phase == "hook" and time < 2.1: y += sin(time*4.4)*95.0*dt
	if y < MIN_Y or y > MAX_Y:
		y = clampf(y,MIN_Y,MAX_Y)
		if absorb():
			vy = 102.0 if y==MIN_Y else -230.0
			return
		result = {"hook":"miss","copy":"fail","cart":"fail"}.get(phase,"wreck")
		return
	if time < duration: return
	var d = absf(y-target)
	if d > 228.0 and phase in ["first","second","solo"]:
		# Saving the ship cannot count as reaching a marker.
		result = ("side" if phase=="solo" else "miss") if absorb() else "wreck"
	elif phase == "ring":
		result = "recover" if d <= radius else ("out" if d > 226.0 else "lose")
	elif phase == "solo":
		result = "safe" if d <= radius else "side"
	elif phase == "hook":
		result = "hook" if d <= radius else "miss"
	elif phase in ["copy","cart"]:
		result = ("take" if phase == "copy" else "look") if d <= radius else "fail"
	else:
		result = "hit" if d <= radius else "miss"

func shoot_step(dt,held):
	var down = held or pending
	vy = move_toward(vy,-332.0 if down else 228.0,dt*1450.0)
	y = clampf(y + vy*dt,MIN_Y,MAX_Y)
	reload_time -= dt
	if down and reload_time <= 0.0:
		reload_time = 0.175
		shots.append(Vector2(X+78,y))
	pending = false
	for j in range(shots.size()-1,-1,-1):
		var pt = shots[j] + Vector2(1040.0*dt,0)
		shots[j] = pt
		if pt.x >= 1446.0:
			if phase != "shot" and absf(pt.y-gun_y()) <= 88.0:
				turret -= 1
				flash = 0.14
			shots.remove_at(j)
	if phase == "shot":
		if absf(first_x()-X) < 80.0 and absf(y-gun_y()) < 95.0: result = "clear" if absorb() else "hit"
		elif time >= duration: result = "clear"
		return
	if turret <= 0:
		result = "pass" if phase == "fire" else "open"
		return
	if time >= next_shot:
		rounds.append(Vector2(1490,gun_y()))
		next_shot += fire_interval
	for j in range(rounds.size()-1,-1,-1):
		var pt = rounds[j] - Vector2(512.0*dt,0)
		rounds[j] = pt
		if absf(pt.x-X)<75.0 and absf(pt.y-y)<50.0 and hurt <= 0.0:
			if not absorb():
				life -= 1
				hurt = 0.75
			rounds.remove_at(j)
		elif pt.x < 0: rounds.remove_at(j)
	if time >= duration or life <= 0: result = "wreck" if phase == "fire" else "fail"
