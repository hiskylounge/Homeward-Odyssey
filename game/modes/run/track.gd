extends RefCounted
## Authored commands use world pixels. Each ramp linearly interpolates grade
## (dy/dx), giving an analytic quadratic surface and a continuous tangent.
class Strip:
	var id: int
	var left: float
	var right: float
	var start: float
	var grade: float
	var change: float
	var end: float
	var gap := 0.0
	var rise := 0.0

	func height(at:float) -> float:
		var u := clampf(at,left,right)-left
		return start + u*(grade + change*u*.5)

	func angle(at:float) -> float:
		return atan(grade + change*(clampf(at,left,right)-left))

var parts: Array[Strip] = []
var layout:Dictionary={}
var shapes:Dictionary={}
var label := ""
var seconds := 60
var hazards: Array[int] = []
var length := 0.0

func _init(data:Dictionary):
	label = data.id
	if data.has('items'): layout=data
	seconds = int(data.seconds)
	var level := 0.0
	for row in data.strips:
		var s := Strip.new()
		s.id = parts.size()
		s.left = length
		s.right = length+float(row[0])
		s.start = level
		s.grade = tan(deg_to_rad(row[1]))
		s.change = (tan(deg_to_rad(row[2]))-s.grade)/float(row[0])
		s.end = s.height(s.right)
		if row.size()>3:
			s.gap = row[3]
			s.rise = row[4]
			if s.rise!=0 or s.gap>0:
				hazards.append(s.id)
		length = s.right+s.gap
		level = s.end+s.rise
		parts.append(s)

# Return the preceding strip for a point in a gap.
func index(at:float) -> int:
	var lo := 0
	var hi := parts.size()
	while lo+1<hi:
		var mid := (lo+hi)>>1
		if parts[mid].left <= at:
			lo = mid
		else:
			hi = mid
	return lo
