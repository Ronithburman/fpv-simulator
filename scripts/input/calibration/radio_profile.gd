class_name RadioProfile
extends RefCounted
const CHANNELS := ["throttle","yaw","roll","pitch"]

static func errors(profile: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if profile.get("version") != 1 or profile.get("name") is not String or str(profile.get("name","")).strip_edges().is_empty() or profile.get("device_hint") is not Dictionary or profile.get("channels") is not Dictionary:
		return ["Missing name, version 1, device hint or channels"]
	var seen: Array[int] = []
	for channel in CHANNELS:
		var item: Variant = profile.channels.get(channel)
		if item is not Dictionary:
			result.append(channel+": incomplete")
			continue
		var axis: Variant = item.get("axis")
		if (axis is not int and axis is not float) or not is_finite(float(axis)) or float(axis)!=floor(float(axis)) or axis<0 or axis>=JOY_AXIS_MAX or int(axis) in seen:
			result.append(channel+": invalid or duplicate axis")
		else:
			seen.append(int(axis))
		var valid := true
		for field in ["min","max","center","deadzone"]:
			var value: Variant = item.get(field)
			if (value is not int and value is not float) or not is_finite(float(value)):
				valid = false
		if not valid or item.get("reverse") is not bool:
			result.append(channel+": invalid numeric values/reversal")
			continue
		if item.min < -1.01 or item.max>1.01 or item.max-item.min<0.2 or item.deadzone<0 or item.deadzone>0.2:
			result.append(channel+": invalid range/deadzone")
		if channel!="throttle" and (item.center-item.min<0.1 or item.max-item.center<0.1):
			result.append(channel+": center must be inside measured endpoints")
		if channel=="throttle" and item.deadzone!=0:
			result.append("Throttle requires zero deadzone")
	return result

static func normalize(profile: Dictionary, raw: Dictionary, connected: bool) -> Dictionary:
	if not connected:
		return {"valid":false,"reason":"Device disconnected or not explicitly selected"}
	var problems := errors(profile)
	if not problems.is_empty():
		return {"valid":false,"reason":"; ".join(problems)}
	var output := {}
	for channel in CHANNELS:
		var c: Dictionary = profile.channels[channel]
		var value: Variant = raw.get(int(c.axis))
		if (value is not int and value is not float) or not is_finite(float(value)):
			return {"valid":false,"reason":"Missing/nonfinite axis sample"}
		var v := float(value)
		var normalized: float
		if channel=="throttle":
			normalized = clampf((v-c.min)/(c.max-c.min),0,1)
			if c.reverse:
				normalized = 1-normalized
		else:
			normalized = (v-c.center)/(c.max-c.center if v>=c.center else c.center-c.min)
			normalized = clampf(normalized,-1,1)
			normalized = signf(normalized)*maxf(0,absf(normalized)-c.deadzone)/(1-c.deadzone)
			if c.reverse:
				normalized = -normalized
		output[channel] = normalized
	return {"valid":true,"values":output,"reason":"Calibrated preview only — not a flight source"}
