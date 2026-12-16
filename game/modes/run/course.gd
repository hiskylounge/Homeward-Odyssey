extends Resource

@export var stage_id := "RUN_01"
@export_range(60,90) var target_seconds := 60
@export_range(100,2000) var base_speed := 600.0
@export_range(1,3) var fast_ratio := 1.6
@export_range(1,500) var jump_height := 270.0
@export_range(0.1,1.5) var apex_seconds := 0.6
@export_range(1,3) var fall_ratio := 1.5
@export_range(1,3.5) var base_view := 1.4
@export var capsule_size := Vector2(60,120)
@export var foot_gap := 8.0

@export_group("Momentum")
@export var max_extra := 0.4
@export var decay_seconds := 2.0
@export var jump_bonus := 0.2
@export var slope_adjust := 0.1
@export var slope_limit := 30.0
@export var coyote_seconds := 0.1
@export var takeoff_fraction := 0.3
@export var flight_min := 0.3
@export_group("Camera")
@export var view_limit := 2.5
@export var ahead_seconds := 3.0
@export var unlock_height := 15.12
@export var avatar_height := 151.2

@export_group("Run animation")
@export_range(0.5,4.0,0.025) var normal_cycles_per_second := 1.5
@export_range(0.5,4.0,0.025) var fast_cycles_per_second := 1.875

func launch_speed() -> float:
	return 2.0 * jump_height / apex_seconds

func gravity() -> float:
	return launch_speed() / apex_seconds
