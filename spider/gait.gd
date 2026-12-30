extends RefCounted
## Steps and leg poses. All lengths in mm, x to the right, y up, z towards the viewer.
##
## Legs 0..3 are on the left from front to back, 4..7 on the right.

const LEG_COUNT := 8
const LEG_LENGTH: Array[float] = [33.0, 29.0, 25.5, 34.0]
## Shares: coxa, trochanter, femur, patella, tibia, metatarsus, tarsus.
const PARTS: Array[float] = [0.06, 0.04, 0.27, 0.09, 0.24, 0.20, 0.10]
const HIP: Array[Vector2] = [Vector2(2.3, 1.7), Vector2(1.0, 2.1), Vector2(-0.5, 2.1), Vector2(-1.9, 1.6)]
## Foot position while running, seen from the hip: angle to the heading and distance.
const HOME_ANGLE: Array[float] = [28.0, 60.0, 106.0, 150.0]
const HOME_RADIUS: Array[float] = [22.5, 20.0, 17.0, 22.5]
## Tilt of the leg plane. It makes the legs look curved from above.
const PLANE_TILT: Array[float] = [13.0, 7.0, -8.0, -14.0]
## Two groups of four, slightly offset within each group.
const PHASE: Array[float] = [0.0, 0.54, 0.05, 0.47, 0.5, 0.04, 0.55, 0.97]

const TOP_SPEED := 320.0
const SWING_SHARE := 0.45
const REST_SPEED := 4.0
## Beyond this share of the leg length a foot lifts off at once.
const REACH_LIMIT := 0.93

class Leg:
	var foot := Vector3.ZERO
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var swinging := false
	var probing := false
	var progress := 0.0
	var duration := 0.1
	var lift := 3.0
	var rest_angle := 0.0
	var rest_scale := 1.0
	var points := PackedVector3Array()

var legs: Array[Leg] = []
var body := Transform3D.IDENTITY
var phase := 0.0
## 0 = front legs on the ground, 1 = front legs probe the air.
var probe_amount := 0.0
var overstretched := 0

var _height := 2.4
var _clock := 0.0
var _rest_delay := 0.0
var _was_moving := false
var _position := Vector2.ZERO
var _heading := 0.0
var _speed := 0.0
var _omega := 0.0


func _init() -> void:
	for i in LEG_COUNT:
		var leg := Leg.new()
		leg.points.resize(PARTS.size() + 1)
		legs.append(leg)
		_vary_rest(leg)


## Puts all feet in place at once, for example after a relocation outside the screen.
func place(position: Vector2, heading: float) -> void:
	_position = position
	_heading = heading
	_speed = 0.0
	_omega = 0.0
	for i in LEG_COUNT:
		legs[i].foot = _to_ground(_home(i, position, heading, 1.0))
		legs[i].swinging = false
		legs[i].probing = false
	_update_body(0.0)
	for i in LEG_COUNT:
		_solve(i)


func step(delta: float, position: Vector2, heading: float, speed: float, omega: float) -> void:
	_clock += delta
	_position = position
	_heading = heading
	_speed = speed
	_omega = omega
	var pace := absf(speed) + absf(omega) * 14.0
	var moving := pace > REST_SPEED
	if moving and not _was_moving:
		# The first group lifts off at once, otherwise the body drags the legs along.
		phase = 0.0 if randf() < 0.5 else 0.5
	_was_moving = moving

	_update_body(delta)
	var before := phase
	var frequency := pace / _cycle_length(pace)
	phase += frequency * delta
	for i in LEG_COUNT:
		if _wants_probe(i):
			_probe(i, delta)
			continue
		var leg := legs[i]
		if leg.probing:
			leg.probing = false
			_lift_off(i, 0.18, 1.0)
		if leg.swinging:
			_swing(i, delta)
		elif moving and floorf(phase - PHASE[i]) > floorf(before - PHASE[i]):
			_lift_off(i, clampf(SWING_SHARE / frequency * randf_range(0.92, 1.08), 0.035, 0.24), pace)
		elif _stretch(i) > REACH_LIMIT:
			_lift_off(i, clampf(SWING_SHARE / maxf(frequency, 0.1), 0.035, 0.14), pace)
	if not moving:
		_settle(delta)
	phase = fmod(phase, 1000.0)
	for i in LEG_COUNT:
		_keep_in_reach(i)
		_solve(i)


func is_settled() -> bool:
	for leg in legs:
		if leg.swinging or leg.probing:
			return false
	return true


func _cycle_length(pace: float) -> float:
	return lerpf(13.0, 31.0, sqrt(clampf(pace / TOP_SPEED, 0.0, 1.0)))


func _update_body(delta: float) -> void:
	var run := clampf(absf(_speed) / TOP_SPEED, 0.0, 1.0)
	_height = lerpf(_height, lerpf(2.5, 3.7, sqrt(run)), 1.0 - exp(-delta * 14.0))
	var beat := phase * TAU
	var sway := minf(run * 3.0, 1.0)
	var yaw := _heading + sin(beat) * 0.022 * sway
	var forward := Vector2.from_angle(yaw)
	var center := _position + forward.orthogonal() * cos(beat) * 0.22 * sway
	var basis := Basis(Vector3.BACK, yaw)
	basis = basis * Basis(Vector3.UP, -0.05 + 0.025 * sin(beat * 2.0) * sway)
	basis = basis * Basis(Vector3.RIGHT, 0.035 * sin(beat) * sway)
	body = Transform3D(basis, Vector3(center.x, center.y, _height + 0.18 * sin(beat * 2.0 + 0.8) * sway))


func _hip(i: int) -> Vector3:
	var hip := HIP[i % 4]
	return body * Vector3(hip.x, hip.y if i < 4 else -hip.y, -0.1)


## Home position of the foot. `rest` blends from running stance (0) to wide sitting stance (1).
func _home(i: int, position: Vector2, heading: float, rest: float) -> Vector2:
	var kind := i % 4
	var side := 1.0 if i < 4 else -1.0
	var leg := legs[i]
	var angle := deg_to_rad(HOME_ANGLE[kind]) + leg.rest_angle * rest
	var radius := HOME_RADIUS[kind] * lerpf(1.0, leg.rest_scale, rest)
	var local := Vector2(HIP[kind].x, HIP[kind].y * side) + Vector2.from_angle(angle * side) * radius
	return position + local.rotated(heading)


func _vary_rest(leg: Leg) -> void:
	leg.rest_angle = deg_to_rad(randf_range(-9.0, 9.0))
	leg.rest_scale = randf_range(1.1, 1.24)


func _to_ground(point: Vector2) -> Vector3:
	return Vector3(point.x, point.y, 0.0)


## The foot lands where its home will be in the middle of the next stance.
func _landing(i: int, time_left: float) -> Vector2:
	var pace := absf(_speed) + absf(_omega) * 14.0
	if pace <= REST_SPEED:
		return _home(i, _position, _heading, 1.0)
	var stance := (1.0 - SWING_SHARE) * _cycle_length(pace) / pace
	var ahead := minf(time_left + stance * 0.5, 0.3)
	var heading := _heading + _omega * ahead
	var middle := _heading + _omega * ahead * 0.5
	return _home(i, _position + Vector2.from_angle(middle) * _speed * ahead, heading, 0.0)


func _lift_off(i: int, duration: float, pace: float) -> void:
	var leg := legs[i]
	leg.swinging = true
	leg.progress = 0.0
	leg.duration = duration
	leg.from = leg.foot
	leg.lift = lerpf(1.6, 3.6, clampf(pace / TOP_SPEED, 0.0, 1.0)) * randf_range(0.85, 1.15)


func _swing(i: int, delta: float) -> void:
	var leg := legs[i]
	leg.progress = minf(leg.progress + delta / leg.duration, 1.0)
	leg.to = _to_ground(_landing(i, (1.0 - leg.progress) * leg.duration))
	var t := leg.progress
	var eased := t * t * (3.0 - 2.0 * t)
	leg.foot = leg.from.lerp(leg.to, eased)
	leg.foot.z = leg.from.z * (1.0 - eased) + leg.lift * sin(PI * pow(t, 0.8))
	if t >= 1.0:
		leg.foot.z = 0.0
		leg.swinging = false


## At rest the spider corrects badly placed legs one by one.
func _settle(delta: float) -> void:
	_rest_delay -= delta
	if _rest_delay > 0.0:
		return
	var worst := -1
	var worst_distance := 3.5
	for i in LEG_COUNT:
		if legs[i].swinging or legs[i].probing:
			return
		var home := _to_ground(_home(i, _position, _heading, 1.0))
		var distance := home.distance_to(legs[i].foot)
		if distance > worst_distance:
			worst = i
			worst_distance = distance
	if worst >= 0:
		_lift_off(worst, randf_range(0.12, 0.22), 0.0)
		_rest_delay = randf_range(0.05, 0.5)
	elif randf() < 0.02:
		_vary_rest(legs[randi() % LEG_COUNT])
		_rest_delay = randf_range(2.0, 6.0)


func _wants_probe(i: int) -> bool:
	return i % 4 == 0 and probe_amount > (0.15 if i == 0 else 0.45)


## Front legs rise and slowly probe the air.
func _probe(i: int, delta: float) -> void:
	var leg := legs[i]
	leg.probing = true
	leg.swinging = false
	var t := _clock * 1.7 + i * 2.1
	var side := 1.0 if i < 4 else -1.0
	var angle := deg_to_rad(22.0 + 13.0 * sin(t * 0.83) + 5.0 * sin(t * 2.3)) * side
	var radius := 23.0 + 2.5 * sin(t * 1.31)
	var local := Vector2(HIP[0].x, HIP[0].y * side) + Vector2.from_angle(angle) * radius
	var goal := _position + local.rotated(_heading)
	var height := maxf(0.4, 4.0 + 3.2 * sin(t * 1.9) + 0.8 * sin(t * 5.3))
	leg.foot = leg.foot.lerp(Vector3(goal.x, goal.y, height), 1.0 - exp(-delta * 7.0))


## A foot in the air follows the body. A planted foot is never moved.
func _keep_in_reach(i: int) -> void:
	var leg := legs[i]
	if not leg.swinging and not leg.probing:
		return
	var hip := _hip(i)
	leg.foot = hip + (leg.foot - hip).limit_length(_max_reach(i) * 0.98)


func _max_reach(i: int) -> float:
	return LEG_LENGTH[i % 4] * 0.985


func _stretch(i: int) -> float:
	return _hip(i).distance_to(legs[i].foot) / _max_reach(i)


## Inverse kinematics in the tilted plane through hip and foot.
func _solve(i: int) -> void:
	var leg := legs[i]
	var length := LEG_LENGTH[i % 4]
	var hip := _hip(i)
	var axis := leg.foot - hip
	var distance := axis.length()
	axis /= distance
	var stretch := distance / _max_reach(i)
	if stretch > 1.0:
		overstretched += 1
		stretch = 1.0
	var side := 1.0 if i < 4 else -1.0
	var across := Vector3.BACK.cross(axis).normalized()
	var tilt := deg_to_rad(PLANE_TILT[i % 4]) * side
	var up := (Vector3.BACK * cos(tilt) + across * sin(tilt))
	up = (up - axis * up.dot(axis)).normalized()

	var slack := sqrt(1.0 - stretch * stretch)
	var rise := 0.55 * slack
	var coxa := Vector2.from_angle(rise * 0.5) * PARTS[0] * length
	var start := coxa + Vector2.from_angle(rise) * PARTS[1] * length
	var foot := Vector2(distance, 0.0)
	var slope := 0.95 * slack
	var ankle := foot + Vector2(-cos(slope * 0.6), sin(slope * 0.6)) * PARTS[6] * length
	var heel := ankle + Vector2(-cos(slope), sin(slope)) * PARTS[5] * length

	# Femur and patella form a rigid, slightly bent unit.
	const KNEE_BEND := 0.35
	var femur := PARTS[2] * length
	var patella := PARTS[3] * length
	var upper := sqrt(femur * femur + patella * patella + 2.0 * femur * patella * cos(KNEE_BEND))
	var lower := PARTS[4] * length
	var span := heel - start
	var reach := clampf(span.length(), upper - lower + 0.01, upper + lower - 0.001)
	var bend := acos(clampf((upper * upper + reach * reach - lower * lower) / (2.0 * upper * reach), -1.0, 1.0))
	var direction := span.angle() + bend
	var knee := start + Vector2.from_angle(direction) * upper
	var femur_end := start + Vector2.from_angle(direction + asin(patella * sin(KNEE_BEND) / upper)) * femur

	var flat: Array[Vector2] = [Vector2.ZERO, coxa, start, femur_end, knee, heel, ankle, foot]
	for k in flat.size():
		leg.points[k] = hip + axis * flat[k].x + up * flat[k].y
