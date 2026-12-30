extends SceneTree
## Checks gait and behavior without a window:
## godot --headless --path . --script res://tests/test_gait.gd -- --seed=1 --seconds=200
## Add --phone for a screen of 70 x 150 mm. There the feet may leave the screen.

const Gait := preload("res://spider/gait.gd")
const Behavior := preload("res://spider/behavior.gd")
const DELTA := 1.0 / 120.0


func _init() -> void:
	var seconds := 200.0
	var seed_value := 1
	var area := Vector2(600, 340)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed="):
			seed_value = argument.trim_prefix("--seed=").to_int()
		elif argument.begins_with("--seconds="):
			seconds = argument.trim_prefix("--seconds=").to_float()
		elif argument == "--phone":
			area = Vector2(70, 150)
	seed(seed_value)

	var behavior := Behavior.new(area)
	var gait := Gait.new()
	var slipped := 0
	var length_error := 0.0
	var few_planted := 0
	var frames := 0
	var top_speed := 0.0
	var worst_stretch := 0.0
	var time_in := {}
	var visits := 0
	var screen := Rect2(Vector2.ZERO, area)
	var arrived := false
	var body_outside := 0
	var feet_outside := 0
	var steps := int(seconds / DELTA)
	for n in steps:
		# Every 20 s a pointer approaches the spider.
		if n % 2400 > 2300:
			behavior.pointer_moved(behavior.position + Vector2.from_angle(n / 2400) * 32.0, 200.0)
		behavior.step(DELTA)
		time_in[behavior.state] = time_in.get(behavior.state, 0.0) + DELTA
		if behavior.relocated:
			behavior.relocated = false
			gait.place(behavior.position, behavior.heading)
			visits += 1
			continue
		if not behavior.is_visible():
			continue
		var before: Array[Vector3] = []
		var planted: Array[bool] = []
		for leg in gait.legs:
			before.append(leg.foot)
			planted.append(not leg.swinging and not leg.probing)
		gait.probe_amount = behavior.probe_amount
		gait.step(DELTA, behavior.position, behavior.heading, behavior.speed, behavior.omega)
		# Only counts once the spider has come in.
		arrived = arrived or behavior.state == Behavior.State.SIT
		if arrived and not screen.grow(-12.0).has_point(behavior.position):
			body_outside += 1
		var down := 0
		for i in gait.legs.size():
			var leg := gait.legs[i]
			if arrived and not screen.has_point(Vector2(leg.foot.x, leg.foot.y)):
				feet_outside += 1
			if not leg.swinging and not leg.probing:
				down += 1
				if planted[i] and before[i] != leg.foot:
					slipped += 1
			worst_stretch = maxf(worst_stretch, gait._stretch(i))
			for k in Gait.PARTS.size():
				var expected: float = Gait.PARTS[k] * Gait.LEG_LENGTH[i % 4]
				length_error = maxf(length_error, absf(leg.points[k].distance_to(leg.points[k + 1]) - expected) / expected)
		frames += 1
		if down < 3:
			few_planted += 1
		top_speed = maxf(top_speed, behavior.speed)
	print("Seed %d: slipped %d, overstretched %d (max %.3f), segment length ±%.1f %%, fewer than 3 feet down %.2f %%, top speed %.0f mm/s, entries %d, body outside %d, feet outside %d" % [
			seed_value, slipped, gait.overstretched, worst_stretch, length_error * 100.0, 100.0 * few_planted / frames, top_speed, visits, body_outside, feet_outside])
	var shares := ""
	for key in time_in:
		shares += "%s %.0f %%  " % [Behavior.State.keys()[key], time_in[key] / seconds * 100.0]
	print("   ", shares)
	quit()
