extends RefCounted
## Seeded random numbers, a bit-for-bit port of `mulberry` in game/index.html.
## The same seed gives the same numbers as the web game, so the same seed builds the same maze
## (and the daily seed matches across web and Godot). Use this for everything in level generation,
## never randf() or RandomNumberGenerator. Checked by tests/run_tests.gd against data/rng_reference.json.
##
## Why the odd maths: JavaScript does this with 32-bit integers, GDScript ints are 64-bit,
## so every step is masked back to 32 bits by hand.

var a: int

func _init(seed_value: int = 1) -> void:
	a = i32(seed_value)

## next number in [0, 1), like rng() on the web
func next() -> float:
	a = i32(a + 0x6D2B79F5)
	var t := imul(a ^ ushr(a, 15), 1 | a)
	t = i32(i32(t + imul(t ^ ushr(t, 7), 61 | t)) ^ t)
	return float((t ^ ushr(t, 14)) & 0xFFFFFFFF) / 4294967296.0

## R(a,b) on the web: a float between lo and hi
func range_f(lo: float, hi: float) -> float:
	return lo + next() * (hi - lo)

## RI(a,b) on the web: an int from lo to hi inclusive
func range_i(lo: int, hi: int) -> int:
	return lo + int(floor(next() * (hi - lo + 1)))

## pick(arr) on the web
func pick(arr: Array):
	return arr[int(floor(next() * arr.size()))]

static func i32(v: int) -> int:
	v &= 0xFFFFFFFF
	return v - 0x100000000 if v >= 0x80000000 else v

static func ushr(v: int, n: int) -> int:
	return (v & 0xFFFFFFFF) >> n

## Math.imul: 32-bit multiply, done in 16-bit halves so it never overflows 64 bits
static func imul(x: int, y: int) -> int:
	x &= 0xFFFFFFFF
	y &= 0xFFFFFFFF
	var xh := x >> 16
	var xl := x & 0xFFFF
	var yh := y >> 16
	var yl := y & 0xFFFF
	return i32(xl * yl + (((xh * yl + xl * yh) & 0xFFFF) << 16))
