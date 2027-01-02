extends AudioStreamPlayer
## The broadcast, interference and flight alarms are independent of menu sounds.
const HUSH=preload("res://campaign/voyage018/hush.wav")
const MUSIC=preload("res://campaign/voyage018/memory.wav")
var level=-8.
var bank={}
const RATE=22050

func begin(m,muted):
	stop()
	level=-7.
	var sample=""
	if m.phase=="warp":
		if m.s.transit=="echo":
			level=-20. if m.s.gear==2 else -5.
			stream=HUSH
		else: sample="alarm" if m.s.transit=="ring" else "jet"
	elif m.phase in ["decision","result","signal"]:
		if m.event==29 and m.phase!="signal":
			level=-8.
			stream=MUSIC
		elif m.phase=="signal":
			sample="pulse" if m.event==2 else "tune"
		elif m.phase=="result":
			sample={7:["jet","send","wind"],4:["resonate","relay","send"],17:["crystal","stack","crystal"],
				20:["relay","tune","tools"],14:["relay","flash","tools"],2:["green","drain","pulse"],
				1:["drain","green","pulse"],32:["clock"],31:["wind"],9:["drain","power","jet"],
				5:["drop","surf","surf"],15:["drain","alarm","jet"],21:["green","drain","jet"]}[m.event][m.s.answer]
		else:
			sample={7:"grind",4:"resonate",17:"crystal",20:"relay",14:"flash",2:"screech",1:"drain",
				32:"clock",31:"wind",9:"power",5:"metal",15:"scan",21:"air"}[m.event]
	else: return
	if sample:
		if not bank.has(sample): bank[sample]=synthesize(sample)
		stream=bank[sample]
	volume_db=-80. if muted else level
	stream_paused=false
	play()

func synthesize(key):
	var rng=RandomNumberGenerator.new()
	rng.seed=key.hash()
	var wave=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=RATE
	var length=3.4 if key in ["clock","stack","wind","power","surf","crystal"] else 1.8
	var count=int(length*RATE)
	var bytes=PackedByteArray()
	bytes.resize(count*2)
	var low=0.
	for i in count:
		var t=i/float(RATE)
		var x=TAU*t
		var white=rng.randf_range(-1,1)
		low=low*.93+white*.07
		var value=0.
		match key:
			"jet": value=(low*1.3+.23*sin(x*(55.+t*33.)))*sin(PI*t/length)
			"alarm": value=sin(432*x)*.4*maxf(0.,sin(x*2.))
			"pulse","green","send","tune":
				var n=.48 if key=="green" else (.19 if key=="pulse" else .265)
				var f=810. if key=="green" else (615. if key=="pulse" else 1015.)
				value=sin(x*f)*.45*exp(-fmod(t,n)*21.) if t<n*(2 if key=="green" else 4) else 0.
			"clock": value=white*.5*(exp(-fmod(t,.91)*90.)+exp(-fmod(t+.29,1.07)*95.))
			"crystal","stack","tools","relay":
				var dt=fmod(t,{"crystal":1.43,"stack":.57,"tools":.71,"relay":.28}[key])
				var hz=443 if key=="tools" or key=="relay" else 1285
				value=(sin(x*hz)*.32+sin(x*hz*1.52)*.13+white*.35*exp(-dt*80))*exp(-dt*10.)
			"grind","screech","metal": value=(low+white*.11+.19*sin(x*(228. if key=="grind" else 512.)+sin(x*5.)*27))*sin(PI*t/length)
			"resonate","power": value=.3*sin(x*98.+.65*sin(x*1.2))+.16*sin(x*102)+low*.4
			"flash","scan","drain": value=(.34*sin(x*(483.+(-116. if key=="drain" else 145.)*t))+low)*sin(PI*t/length)
			_: value=(low*1.62+.11*white)*(.62+.36*sin(x*.67))*sin(PI*t/length)
		var fade=clampf(minf(t,length-t)*42.,0.,1.)
		bytes.encode_s16(i*2,int(clampf(value*fade,-1.,1.)*26500))
	wave.data=bytes
	return wave
