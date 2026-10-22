class_name RadioCalibration
extends RefCounted
var channels: Dictionary = {}
var channel := "throttle"
var detecting := false
var candidate := -1
var assigned := -1
var baseline: Dictionary = {}
var travel: Dictionary = {}
var low := INF
var high := -INF
var center := 0.0
var centered := false

func begin(name: String, raw: Dictionary) -> void:
	channel = name
	channels.erase(name) # Recalibration invalidates this draft channel until finished.
	baseline = raw.duplicate()
	travel.clear()
	candidate = -1
	assigned = -1
	low = INF
	high = -INF
	centered = false
	detecting = true

func sample(raw: Dictionary) -> void:
	if detecting:
		for axis in raw:
			if baseline.has(axis) and is_finite(float(raw[axis])):
				travel[axis] = maxf(float(travel.get(axis,0)),absf(float(raw[axis])-float(baseline[axis])))
		var best := 0.0
		var second := 0.0
		var proposed := -1
		for axis in travel:
			var movement: float = travel[axis]
			if movement>best:
				second = best
				best = movement
				proposed = axis
			else:
				second = maxf(second,movement)
		candidate = proposed if best>=0.2 and best>second*1.5 else -1
	elif assigned>=0 and raw.has(assigned) and is_finite(float(raw[assigned])):
		low = minf(low,float(raw[assigned]))
		high = maxf(high,float(raw[assigned]))

func confirm() -> bool:
	if candidate<0:
		return false
	for other in channels:
		if other!=channel and channels[other].axis==candidate:
			return false
	assigned = candidate
	detecting = false
	return true

func capture_center(raw: Dictionary) -> bool:
	if channel=="throttle" or assigned<0 or not raw.has(assigned) or not is_finite(float(raw[assigned])):
		return false
	center = float(raw[assigned])
	centered = true
	return true

func finish(reverse: bool, deadzone: float) -> bool:
	if assigned<0 or not is_finite(low) or not is_finite(high) or high-low<0.2 or (channel!="throttle" and (not centered or center-low<0.1 or high-center<0.1)):
		return false
	channels[channel] = {"axis":assigned,"min":low,"max":high,"center":center if channel!="throttle" else (low+high)/2,"reverse":reverse,"deadzone":deadzone if channel!="throttle" else 0.0}
	assigned = -1
	return true

func profile(name: String, hint: Dictionary) -> Dictionary:
	return {"version":1,"name":name.strip_edges(),"device_hint":hint.duplicate(true),"channels":channels.duplicate(true)}
