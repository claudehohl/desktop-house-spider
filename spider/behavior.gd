extends RefCounted
## Decides where the spider goes and how fast. All lengths in mm.
##
## House spiders sit still for long, then sprint abruptly. That is why transitions are hard.

## AWAY only applies before the first appearance. After that the spider stays on screen.
enum State { SIT, PROBE, CREEP, RUN, STARTLE, FLEE, AWAY }

const NAMES := {
	"sit": State.SIT,
	"probe": State.PROBE,
	"creep": State.CREEP,
	"run": State.RUN,
	"flee": State.FLEE,
}
## This far outside, the spider and its shadow are invisible.
const HIDDEN_MARGIN := 48.0
## Targets lie far enough inside to keep the legs on screen too.
const INNER_MARGIN := 38.0
## A phone is narrower than two margins. There the margin is at most this share of the side,
## and the legs may leave the screen.
const MAX_MARGIN_SHARE := 0.35
## A target that is nearer than this is no target.
const MIN_WAY := 15.0
const FLEE_TARGETS := 32
const FEAR_RADIUS := 42.0
const FEAR_RADIUS_FAST := 75.0
const FAST_POINTER := 500.0

var state := State.AWAY
var position := Vector2.ZERO
var heading := 0.0
var speed := 0.0
var omega := 0.0
var probe_amount := 0.0
## Becomes true when the spider was relocated outside the screen.
var relocated := false
var forced := -1

var _area := Vector2(600, 340)
var _timer := 1.2
var _target := Vector2.ZERO
var _cruise := 0.0
var _clock := randf() * 1000.0
var _threat := Vector2.ZERO


func _init(area: Vector2) -> void:
	_area = area
	position = Vector2(-HIDDEN_MARGIN, area.y * 0.5)


func start_inside() -> void:
	position = _area * 0.5
	heading = randf() * TAU
	relocated = true
	_sit(0.6)


func step(delta: float) -> void:
	_clock += delta
	_timer -= delta
	var wish := 0.0
	var turn := 0.0
	match state:
		State.SIT:
			if _timer <= 0.0:
				_choose()
		State.PROBE:
			if _timer <= 0.0:
				_sit(randf_range(0.8, 6.0))
		State.STARTLE:
			if _timer <= 0.0:
				_flee()
		State.AWAY:
			if _timer <= 0.0:
				_enter()
		State.CREEP, State.RUN, State.FLEE:
			var to_target := _target - position
			var off := angle_difference(heading, to_target.angle())
			var quick := state != State.CREEP
			var limit := 11.0 if quick else 2.2
			var wander := 0.5 * sin(_clock * 2.9) + 0.35 * sin(_clock * 6.7 + 1.0)
			turn = clampf(off * (12.0 if quick else 4.0), -limit, limit) + wander * (1.2 if quick else 0.5)
			wish = _cruise * clampf(cos(off) * 1.3 - 0.15, 0.04, 1.0)
			# No steady gliding: the spider hesitates and picks up speed again.
			wish *= 0.85 + 0.15 * sin(_clock * 9.0) if quick else maxf(0.0, 0.75 + 0.6 * sin(_clock * 2.3) * sin(_clock * 0.9))
			var brake := speed * speed / 9000.0 + 3.0
			if to_target.length() < brake or _timer <= 0.0:
				_arrive()
				wish = 0.0
				turn = 0.0
	var sprinting := state == State.RUN or state == State.FLEE
	var rate := 6000.0 if wish < speed else (3600.0 if sprinting else 260.0)
	speed = move_toward(speed, wish, rate * delta)
	omega = move_toward(omega, turn, (160.0 if sprinting or turn == 0.0 else 18.0) * delta)
	heading = wrapf(heading + omega * delta, -PI, PI)
	position += Vector2.from_angle(heading) * speed * delta
	probe_amount = move_toward(probe_amount, 1.0 if state == State.PROBE else 0.0, delta * (1.6 if state == State.PROBE else 5.0))


## The pointer has moved. `pointer_speed` is in mm/s.
func pointer_moved(pointer: Vector2, pointer_speed: float) -> void:
	_threat = pointer
	if state == State.AWAY or state == State.STARTLE:
		return
	var radius := FEAR_RADIUS_FAST if pointer_speed > FAST_POINTER else FEAR_RADIUS
	if pointer.distance_to(position) > radius:
		return
	if state == State.FLEE:
		# The pointer chases it: dodge again, but not on every frame.
		if (_target - position).dot(pointer - position) > 0.0:
			_flee()
		return
	state = State.STARTLE
	_timer = randf_range(0.04, 0.11)


func is_visible() -> bool:
	return state != State.AWAY


func _choose() -> void:
	if forced >= 0:
		match forced:
			State.PROBE: _probe()
			State.CREEP: _creep()
			State.RUN: _run()
			State.FLEE:
				_threat = position + Vector2.from_angle(randf() * TAU) * 20.0
				_flee()
			_: _sit(5.0)
		return
	var dice := randf()
	if dice < 0.27:
		_probe()
	elif dice < 0.62:
		_creep()
	else:
		_run()


func _sit(duration: float) -> void:
	state = State.SIT
	_timer = duration


func _probe() -> void:
	state = State.PROBE
	_timer = randf_range(1.5, 5.0)


func _creep() -> void:
	state = State.CREEP
	_cruise = randf_range(18.0, 55.0)
	_target = _inside_near(randf_range(15.0, 110.0), 1.3)
	_timer = randf_range(2.0, 7.0)


func _run() -> void:
	state = State.RUN
	_cruise = randf_range(150.0, 300.0)
	_target = _inside_near(randf_range(50.0, 260.0), 2.2)
	_timer = 6.0


func _flee() -> void:
	state = State.FLEE
	_cruise = randf_range(280.0, 320.0)
	_timer = 5.0
	var away := (position - _threat).angle()
	var inner := _inner()
	var best := -INF
	_target = inner.get_center()
	var shortest := minf(80.0, inner.size.length() * 0.5)
	for i in FLEE_TARGETS * 2:
		var candidate := position + Vector2.from_angle(away + randf_range(-2.4, 2.4)) * randf_range(shortest, 260.0)
		if i >= FLEE_TARGETS:
			if best > -INF:
				break
			# On a phone, often no target fits that far away. Then a nearer one will do.
			candidate = inner.position + inner.size * Vector2(randf(), randf())
		if not inner.has_point(candidate) or candidate.distance_to(position) < MIN_WAY:
			continue
		# In a corner the only way out is past the pointer, so keep as far away as possible.
		var closest := Geometry2D.get_closest_point_to_segment(_threat, position, candidate)
		var score := closest.distance_to(_threat) * 4.0 + candidate.distance_to(_threat) + randf() * 60.0
		if score > best:
			best = score
			_target = candidate


func _arrive() -> void:
	if state == State.FLEE:
		_sit(randf_range(3.0, 11.0))
	elif forced >= 0:
		_sit(randf_range(0.3, 0.8))
	elif state == State.RUN and randf() < 0.35:
		# A short stop, then onwards: the typical run in stages.
		_sit(randf_range(0.15, 0.7))
	else:
		_sit(randf_range(1.5, 9.0) if randf() < 0.8 else randf_range(9.0, 24.0))


func _enter() -> void:
	position = _edge_point(randi() % 4)
	_target = _inner().get_center() + Vector2(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4)) * _area
	heading = (_target - position).angle()
	relocated = true
	state = State.RUN
	_cruise = randf_range(90.0, 260.0)
	# On a slanted entry the path would otherwise end before reaching the screen.
	var path := _target - position
	var distance := randf_range(110.0, 260.0)
	while distance < path.length() and not _inner().has_point(position + path.limit_length(distance)):
		distance += 10.0
	_target = position + path.limit_length(distance)
	_timer = 6.0


func _inner() -> Rect2:
	var margin := (Vector2.ONE * INNER_MARGIN).min(_area * MAX_MARGIN_SHARE)
	return Rect2(margin, _area - margin * 2.0)


func _inside_near(distance: float, spread: float) -> Vector2:
	var inner := _inner()
	for i in 16:
		var candidate := position + Vector2.from_angle(heading + randfn(0.0, spread * 0.5)) * distance
		if inner.has_point(candidate):
			return candidate
	var inwards := position.lerp(inner.get_center(), randf_range(0.3, 0.8))
	if inwards.distance_to(position) > MIN_WAY:
		return inwards
	# On a phone, few targets fit, and the spider often sits near the centre already.
	return inner.position + inner.size * Vector2(randf(), randf())


func _edge_point(edge: int) -> Vector2:
	var m := HIDDEN_MARGIN
	match edge:
		0: return Vector2(-m, randf_range(0.1, 0.9) * _area.y)
		1: return Vector2(_area.x + m, randf_range(0.1, 0.9) * _area.y)
		2: return Vector2(randf_range(0.1, 0.9) * _area.x, -m)
		_: return Vector2(randf_range(0.1, 0.9) * _area.x, _area.y + m)
