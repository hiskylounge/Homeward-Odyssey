extends "res://campaign/route8/course.gd"
## x, y and time are shared by the simulation, warning cues and artwork.
const TRACKS={
	"tow":[[3.75,580.]],
	"survey":[[2.3,432.],[4.85,628.]],
	"guard":[[2.25,590.],[4.75,405.]],
	"cloud":[[2.15,456.],[4.55,632.]],
	"reef":[[2.10,614.],[4.42,413.]],
	"mirror":[[2.1,430.],[4.1,589.],[6.15,493.]],
	"ring":[[2.30,495.],[4.35,633.],[6.4,451.]],
	"storm":[[2.40,590.],[4.85,425.]]
}
const MISSIONS={
	"dune":["모래에 잠기는 선교까지 달린다","떠오르는 모래턱을 넘는다"],
	"ledge":["채굴기 아래까지 내려간다","높은 벽은 두 번 점프"],
	"tower":["송전선을 따라 제어기로 달린다","전류가 켜진 붉은 구간만 점프"],
	"pool":["방울이 굳기 전에 물가까지 달린다","낮은 중력으로 긴 파도를 넘는다"],
	"tow":["수송선 위에 견인줄을 건다","흔들리는 고리 중앙에 맞춘다"],
	"survey":["협곡의 파동 두 개를 채집한다","두 파동의 중심을 지난다"],
	"guard":["수호자를 향해 화망을 돌파한다","움직이는 조준선 사이로 진입"],
	"cloud":["번개 사이로 부표를 찾는다","하강 기류에 앞서 기수를 든다"],
	"reef":["암초 너머의 등대에 접근한다","두 암초 사이로 고도를 바꾼다"],
	"mirror":["세 반사경의 각도를 바꾼다","거울의 빛나는 축을 지난다"],
	"ring":["별고리에서 빠져나간다","암석 사이로 세 번 통과"],
	"storm":["자기 폭풍을 가로지른다","전류가 미는 방향을 주시한다"]
}
var mission=""
var gates=[]
var passed=0
var pace=1.
var boosts=[]
var protected_time=0.
var gust=0.
var easy=false

func _init(m):
	super("wire" if m.mode=="RUN" else "solo",m.mode)
	easy=m.s.slow
	if m.mode=="RUN":
		mission={4:"ledge",7:"dune",9:"tower",5:"pool"}[m.event]
		rocks={
			"dune":[[2.72,78,88],[4.61,98,92],[6.18,108,95]],
			"ledge":[[2.89,89,85],[5.46,247,103],[7.9,91,82]],
			"tower":[[2.73,86,103],[6.42,105,97]],
			"pool":[[2.93,75,188],[5.60,95,217]]
		}[mission]
		if easy:
			for r in rocks: r[1]*=.65
		duration=rocks.back()[0]+1.16
	else:
		mission=m.s.transit if m.is_ring else {7:"tow",4:"survey",1:"reef",14:"guard",2:"cloud",9:"mirror"}[m.event]
		gates=TRACKS[mission]
		target=gate_y(0)
		radius=(170 if easy else (142 if mission in ["ring","storm"] else 120))+m.s.flight_bonus
		shield=m.s.hull
		boosts=m.s.flight_sources.duplicate()
		if "냉각" in boosts: pace=.82
		vy=-86.
		duration=gates.back()[0]+.54

func gate_y(j):
	var shift=0.
	if mission=="guard": shift=sin(time*2.24+j)*53.
	if mission=="tow": shift=sin(time*3.1)*48.
	if mission=="storm" and "S02" in boosts: shift=(-52. if j==0 else 50.)
	return gates[j][1]+shift

func gate_pos(j):
	return Vector2(X+(gates[j][0]-time)*SPEED,gate_y(j))

func wind():
	if mission=="cloud" and time>1.0 and time<3.85: return 82.
	if mission=="tow" and time<2.0: return 74.*sin(time*3.8)
	if mission=="storm" and not "S02" in boosts: return 107.*sin(time*2.57)
	return 0.

func tick(dt,held):
	super(dt*pace,held)

func jump_in():
	# Start the first jump early enough to be above the cliff at its leading edge.
	if mission=="ledge" and not easy and time>3.4 and time<5.25: return 5.46-time-.36
	if mission=="pool": return super()-.12
	return super()

func run_step(dt):
	if mission=="pool":
		vy-=dt*420.
	if mission=="dune":
		for i in rocks.size():
			rocks[i][1]=(54. if easy else 76.)+27.*sin(time*4.2+i*.65)
	super(dt)

func collide():
	if shield:
		shield=false
		spent=true
		protected_time=1.15
		y=target
		vy=-90.
	elif protected_time<=0.:
		result="wreck"

func fly_step(dt):
	protected_time=maxf(0.,protected_time-dt)
	gust=wind()
	vy=minf(248.,vy+571.*dt)
	y+=(vy+gust)*dt
	if passed<gates.size(): target=gate_y(passed)
	if y<MIN_Y or y>MAX_Y:
		y=clampf(y,MIN_Y,MAX_Y)
		if passed<gates.size(): collide()
		else: vy=0.
	if result: return
	if passed<gates.size():
		var gate=gate_pos(passed)
		if absf(gate.x-X)<58. and absf(y-gate.y)>radius:
			obstacle=passed
			collide()
			if result: return
		if gate.x<X-58.:
			passed+=1
			if passed<gates.size(): target=gate_y(passed)
	if time>=duration: result="safe"
