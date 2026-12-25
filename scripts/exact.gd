class_name Exact
# Maths for anything that affects a fight. The built-in sin, cos, atan2 and pow come from the
# operating system and can differ in the last digit, which would slowly pull an online match
# between Linux and Windows apart. These only use operations that are the same everywhere.

static func sine(x: float) -> float:
	x -= TAU * roundf(x / TAU)
	if x > PI / 2:
		x = PI - x
	elif x < -PI / 2:
		x = -PI - x
	var q := x * x
	var sum := 1.0
	for n in [18, 16, 14, 12, 10, 8, 6, 4, 2]:   # the Taylor series, from the far end
		sum = 1.0 - sum * q / (n * (n + 1))
	return x * sum

static func cosine(x: float) -> float:
	return sine(x + PI / 2)

static func turned(v: Vector2, by: float) -> Vector2:
	var s := sine(by)
	var c := cosine(by)
	return Vector2(v.x * c - v.y * s, v.x * s + v.y * c)

static func angle(v: Vector2) -> float:
	if v == Vector2.ZERO:
		return 0.0
	var steep := absf(v.y) > absf(v.x)
	var t: float = v.x / v.y if steep else v.y / v.x
	for i in 2:   # halve the angle twice, so that the series below is short
		t = t / (1.0 + sqrt(1.0 + t * t))
	var q := t * t
	var sum := 0.0
	for n in range(23, 0, -2):
		sum = 1.0 / n - q * sum
	var a := 4.0 * t * sum
	if steep:
		return (PI / 2 if v.y > 0 else -PI / 2) - a
	if v.x < 0:
		return a + (PI if v.y >= 0 else -PI)
	return a

static func power(base: float, times: int) -> float:
	var out := 1.0
	for i in times:
		out *= base
	return out
