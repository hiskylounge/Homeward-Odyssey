extends "res://campaign/route8/canvas.gd"
var m
var speakers=[]
var feedback={}
var quiet=false
var overflow=[]

func fit(x,y,t,size,w,col=ICE,strong=false,align=HORIZONTAL_ALIGNMENT_LEFT):
	var f=bold if strong else face
	while size>20 and f.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>w: size-=1
	if f.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>w+1 and not t in overflow: overflow.append(t)
	text(x,y,t,size,col,w,strong,align)

func build_sounds():
	for i in 4:
		var speaker = AudioStreamPlayer.new()
		add_child(speaker)
		speakers.append(speaker)
	for pair in [["select",740,0.065],["jump",340,0.135],["tug",166,0.36],["pulse",210,0.085],["cue",965,0.28],["fail",132,0.25],["done",610,0.19]]:
		var wav = AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = 22050
		var bytes = PackedByteArray()
		var n = int(pair[2]*wav.mix_rate)
		bytes.resize(n*2)
		for i in n:
			var t = float(i)/n
			var bend = 1.0 + (0.45*t if pair[0]=="jump" else -0.27*t)
			var sample = sin(TAU*pair[1]*i/wav.mix_rate*bend)*sin(t*PI)*pow(1-t,1.4)
			bytes.encode_s16(i*2,int(5900*sample))
		wav.data = bytes
		feedback[pair[0]] = wav

func play(id):
	if quiet or speakers.is_empty(): return
	var speaker = speakers.pop_front()
	speaker.stream = feedback[id]
	speaker.play()
	speakers.append(speaker)


func halo(x,y,r,col):
	for i in 4:
		ring(x,y,r-i*8,Color(col,0.08+i*0.018),3)
	for i in 40:
		var a=Vector2.from_angle(i*TAU/40+age*0.04)
		draw_line(Vector2(x,y)+a*(r+5),Vector2(x,y)+a*(r+11+(9 if i%5==0 else 0)),Color(col,0.46),2)

func watch(at):
	draw_set_transform(at,-0.21,Vector2.ONE)
	var bronze=Color("e4b472")
	ring(0,-237,44,bronze,10)
	box(-19,-242,38,56,bronze)
	for i in 6: box(-19,-243+i*5,40,2,Color("755231"))
	draw_circle(Vector2.ZERO,207,Color("523c2a"))
	ring(0,0,205,bronze,6)
	draw_circle(Vector2.ZERO,181,Color("132133"))
	ring(0,0,180,GOLD,4)
	ring(0,0,136,Color(bronze,0.45))
	for i in 60:
		var a=Vector2.from_angle(i*TAU/60)
		draw_line(a*(145 if i%5==0 else 161),a*169,bronze,5 if i%5==0 else 2)
	for hand in [[3.9,87,10],[5.66,131,7],[(-1.5 if m and m.id=="P-1" else floor(age)*TAU/60-1.5),150,3]]:
		draw_line(Vector2.ZERO,Vector2.from_angle(hand[0])*hand[1],RED if hand[2]==3 else GOLD,hand[2],true)
	glow(Vector2.ZERO,9,GOLD)
	draw_set_transform(Vector2.ZERO)
