class_name RadioProfileStore
extends RefCounted
const ROOT := "user://controller_profiles"

static func save(profile: Dictionary, directory: String = ROOT) -> String:
	if not RadioProfile.errors(profile).is_empty():
		return ""
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:
		return ""
	# Immutable unique revisions: never overwrite a previously saved profile.
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	var path := directory.path_join(id+".json")
	var temporary := path+".tmp"
	var file := FileAccess.open(temporary,FileAccess.WRITE)
	if file==null:
		return ""
	file.store_string(JSON.stringify(profile,"  ",true,true))
	file.flush()
	var error := file.get_error()
	file.close()
	if error!=OK or DirAccess.rename_absolute(temporary,path)!=OK:
		return ""
	return path

static func load_profile(path: String) -> Dictionary:
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>65536:
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text())!=OK:
		return {}
	var parsed: Variant = parser.data
	if parsed is not Dictionary or not RadioProfile.errors(parsed).is_empty():
		return {}
	parsed.version = int(parsed.version)
	for channel in RadioProfile.CHANNELS:
		parsed.channels[channel].axis = int(parsed.channels[channel].axis)
	return parsed

static func list_profiles(directory: String = ROOT) -> Array[String]:
	var paths: Array[String] = []
	var dir := DirAccess.open(directory)
	if dir!=null:
		for filename in dir.get_files():
			if filename.ends_with(".json"):
				paths.append(directory.path_join(filename))
	paths.sort()
	return paths
