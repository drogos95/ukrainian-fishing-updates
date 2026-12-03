extends RefCounted
var data: Dictionary = {}
var scenes: Array = []

func load_catalog() -> bool:
	var catalog: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/catalog.json"))
	var photos: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/locations.json"))
	if not catalog is Dictionary or not photos is Array:
		return false
	if not catalog.get("locations") is Array or catalog.locations.size() != 20 or photos.size() != 20:
		return false
	if not catalog.get("fish") is Array or catalog.fish.size() != 103:
		return false
	for i in range(20):
		if int(catalog.locations[i].id) != i or int(photos[i].id) != i:
			return false
		if not ResourceLoader.exists(str(photos[i].image)):
			return false
	for i in range(103):
		if int(catalog.fish[i].id) != i:
			return false
	data = catalog
	scenes = photos
	return true

func location_name(id: int) -> String:
	if id < 0 or id >= scenes.size():
		return ""
	return str(data.locations[id].n)

func location_texture(id: int) -> Texture2D:
	if id < 0 or id >= scenes.size():
		return null
	return load(str(scenes[id].image)) as Texture2D
