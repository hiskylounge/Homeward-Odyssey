extends RefCounted
## Reuse the same collision rules and sprites as the eight-stop demo.
const Course=preload("res://campaign/route8/course.gd")
const STEP=1.0/120.0
var c
var elapsed=0.0
var guidance=false
var jam=0.0
var warning=false
var m
var initial_life=0
var radio=[]
var name=""
var tip=""
var gentle=false

func _init(model):
	m=model
	var s=m.s
	var key=s.event if s.event else m.id
	var mode=s.mode
	var varied=abs(key.hash())
	c=Course.new(["","wire","hook" if m.num==7 else "copy","fire"][mode],["","RUN","FLAPPY","SHOOTING"][mode])
	var last=m.id=="5-1"
	var supports=s.support
	radio=s.replies.duplicate()
	if s.tries>0:
		for n in radio.size():
			if "선장" in radio[n]: radio[n]="다시 받은 안전선으로 접근한다. 첫 암초에 주의."
	name=m.event.name if s.event else {"P-2":"격벽 안쪽으로","P-3":"아크-벨을 향해","1-3":"쏟아지는 파편","2-1":"아크-벨 화물 부두","3-1":"중심 전선","3-2":"연결교","4-3":"압류 격납고","5-1":"변경 도약 관문"}.get(m.id,"아르고-4")
	if m.id=="P-3": radio.append(["오르   “저 별까지 가면 길을 물어볼 수 있어.”","나침반에 아크-벨로 가는 길이 그려진다.","귀를 긁던 소리가 잦아든다. 출구가 보인다."][s.gear])
	gentle=s.assist
	guidance=s.gear==1 or gentle or (supports and not last) or 42 in supports or 71 in supports or 80 in supports
	warning=gentle or 79 in supports or 82 in supports or 83 in supports or (s.gear==0 and s.T)
	if m.id in ["3-2","5-1"] or m.num in [2,35,37,40,66,67,68,72]:
		jam=0.35 if s.gear==2 or 40 in supports else 1.7
	if mode==1:
		tip="발밑이 켜질 때 뛰기   ·   공중에서 한 번 더 점프 가능"
		c.rocks=[]
		var t=2.35
		for j in (2 if m.id=="P-2" else (4 if m.chapter>=3 else 3)):
			c.rocks.append([t,62 if gentle else 78+(varied+j*25)%46,65 if gentle else 89])
			t+=1.85+0.13*((varied+j)%4)
		c.duration=c.rocks.back()[0]+1.45
	elif mode==2:
		tip="짧게 누르면 상승   ·   놓으면 하강   ·   기체 중심을 고리에 맞추기"
		if m.num!=7:
			c.target=455+(varied%204)
			c.radius=125 if last else 148
			c.duration=4.2
		if guidance: c.radius+=20
		if gentle: c.radius+=55
		c.shield=gentle or (last and (s.gear==2 or 78 in supports))
		if last:
			radio.append(["베라의 무전이 사격 직전에 도착한다." if s.T else "끊긴 무전 사이로 적의 조준 신호가 들린다.","나침반에 진입 각도가 그려진다.","남은 회로에서 짧게 불이 들어온다. 한 번은 버틴다."][s.gear])
	elif mode==3:
		tip="누르는 동안 상승하며 발사   ·   놓으면 하강   ·   붉은 탄 피하기"
		c.life=4 if gentle else 2
		c.turret=3+(varied%2) if not last else 5
		if last:
			radio.clear()
			if 81 in supports:
				c.turret-=1
				radio.append("저항군이 측면 포대 하나를 격파했다.")
			if s.T:
				c.next_shot+=1.75
				radio.append("베라   “오른쪽을 비웠다. 지금 쏴!”")
			else: radio.append("포대가 양쪽에서 조준한다. 먼저 사격하자.")
		if gentle: c.turret=2
		initial_life=c.life
	if s.approach>=0: name+="   ·   "+m.event.ways[s.approach].label

func step(dt,held):
	elapsed+=minf(dt,0.1)*(0.78 if gentle else 1.0)
	while elapsed>=STEP and not c.result:
		c.tick(STEP,held)
		elapsed-=STEP

func outcome():
	if c.result not in ["reach","take","hook","pass"]: return 0
	return 2 if c.spent or (m.s.mode==3 and c.life<initial_life) else 1
