class_name LeadComputer
extends RefCounted

# Exact analytical quadratic intercept calculator for vintage starfighter lead pips.


static func compute_lead_point(shooter_pos: Vector3, proj_speed: float, target_pos: Vector3, target_vel: Vector3) -> Vector3:
	if proj_speed <= 0.1:
		return target_pos
	var rel: Vector3 = target_pos - shooter_pos
	var a: float = target_vel.dot(target_vel) - proj_speed * proj_speed
	var b: float = 2.0 * rel.dot(target_vel)
	var c: float = rel.dot(rel)

	var t: float = -1.0
	if absf(a) < 0.0001:
		if absf(b) > 0.0001:
			t = -c / b
	else:
		var disc: float = b * b - 4.0 * a * c
		if disc >= 0.0:
			var sq: float = sqrt(disc)
			var t1: float = (-b - sq) / (2.0 * a)
			var t2: float = (-b + sq) / (2.0 * a)
			if t1 > 0.01 and t2 > 0.01:
				t = minf(t1, t2)
			elif t1 > 0.01:
				t = t1
			elif t2 > 0.01:
				t = t2

	if t <= 0.0 or t > 8.0:
		# Fallback linear approximation
		t = clampf(rel.length() / proj_speed, 0.0, 4.0)
	return target_pos + target_vel * t
