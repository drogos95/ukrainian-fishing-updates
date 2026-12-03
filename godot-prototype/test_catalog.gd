extends SceneTree
const Catalog = preload("res://game_catalog.gd")
func _initialize():
	var catalog = Catalog.new()
	assert(catalog.load_catalog())
	for i in range(20):
		assert(not catalog.location_name(i).is_empty())
		var tex: Texture2D = catalog.location_texture(i)
		assert(tex != null)
		assert(tex.get_width() == int(catalog.scenes[i].width))
		assert(tex.get_height() == int(catalog.scenes[i].height))
	for key in ["rod","reel","line","hook","float"]:
		assert(catalog.data.gear.has(key))
	assert(catalog.data.fish.size() == 103)
	assert(catalog.location_texture(-1) == null)
	assert(catalog.location_texture(20) == null)
	print("NATIVE_CATALOG_PASS")
	quit()
