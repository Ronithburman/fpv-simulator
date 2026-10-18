class_name KeyboardFlightInput
extends RefCounted
var held: Dictionary = {}
var blocked: Dictionary = {}
var throttle := 0.0
var sticks := Vector3.ZERO
const KEYS := [KEY_W, KEY_S, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_A, KEY_D]

func clear() -> void:
	for key in held:
		blocked[key] = true
	held.clear()
	throttle = 0.0
	sticks = Vector3.ZERO

func key_event(key: int, pressed: bool) -> void:
	if not pressed:
		held.erase(key)
		blocked.erase(key)
	elif key in KEYS and not blocked.has(key):
		held[key] = true

func axis(positive: int, negative: int) -> float:
	return float(held.has(positive)) - float(held.has(negative))

func advance(dt: float) -> void:
	throttle = clampf(throttle + axis(KEY_W, KEY_S)*0.3*dt, 0, 1)
	var target := Vector3(axis(KEY_RIGHT,KEY_LEFT), axis(KEY_UP,KEY_DOWN), axis(KEY_D,KEY_A))
	sticks = sticks.lerp(target, 1-exp(-dt/0.12)).clamp(-Vector3.ONE, Vector3.ONE)
