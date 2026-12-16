extends RefCounted
## Times are integer microseconds relative to the end of countdown.
## Future modes supply the first valid contact time inside the physics step.
signal finished(result: Dictionary)
const SECOND := 1000000
var stage_id: String
var elapsed: int
var target: int
var safety: int
var paused := false
var result := {}
var failure_reason := ""

func _init(id: String, rules: Resource):
	stage_id = id
	target = rules.target_seconds * SECOND
	safety = rules.safety_seconds * SECOND
	elapsed = -rules.countdown_seconds * SECOND

func progress() -> float:
	return clampf(float(elapsed) / target, 0.0, 1.0)

func advance(step_us: int, contact_us: int = -1, reason := "") -> void:
	if paused or not result.is_empty() or step_us < 0:
		return
	var end := elapsed + step_us
	var failed := contact_us >= maxi(0, elapsed) and contact_us <= end and contact_us < target
	elapsed = contact_us if failed else mini(end, target)
	if failed or elapsed == target:
		failure_reason = reason if failed else ""
		result = {"stage_id": stage_id, "success": not failed, "progress": progress()}
		result.make_read_only()
		finished.emit(result)
