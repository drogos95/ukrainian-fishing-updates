extends SceneTree
const Catalog = preload("res://game_catalog.gd")

# Validate actual source pixels independently of legacy display metadata.
func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition

func _initialize():
	var catalog = Catalog.new()
	if not _check(catalog.load_catalog(), "Catalog load failed"):
		return
	for i in range(20):
		if not _check(not catalog.location_name(i).is_empty(), "Missing location name: %d" % i):
			return
		var tex: Texture2D = catalog.location_texture(i)
		if not _check(tex != null, "Missing location texture: %d" % i):
			return
		var scene: Dictionary = catalog.scenes[i]
		var path: String = str(scene.image)
		var bytes := FileAccess.get_file_as_bytes(path)
		var source := Image.new()
		var err: Error = ERR_FILE_UNRECOGNIZED
		match path.get_extension().to_lower():
			"jpg", "jpeg":
				err = source.load_jpg_from_buffer(bytes)
			"png":
				err = source.load_png_from_buffer(bytes)
			"webp":
				err = source.load_webp_from_buffer(bytes)
		if not _check(err == OK and not source.is_empty(), "Invalid source photo: %d" % i):
			return
		var actual := source.get_size()
		if not _check(Vector2i(tex.get_width(), tex.get_height()) == actual,
				"Location %d: texture size differs from decoded original (%s vs %s)" % [i, Vector2i(tex.get_width(), tex.get_height()), actual]):
			return
		var declared := Vector2i(int(scene.width), int(scene.height))
		if not _check(declared.x > 0 and declared.y > 0, "Invalid legacy dimensions: %d" % i):
			return
		if declared != actual:
			print("LEGACY_DIMENSION_MISMATCH location=", i, " metadata=", declared, " actual=", actual)
	for key in ["rod", "reel", "line", "hook", "float"]:
		if not _check(catalog.data.gear.has(key), "Missing gear catalog: " + key):
			return
	if not _check(catalog.data.fish.size() == 103, "Wrong fish count"):
		return
	if not _check(catalog.location_texture(-1) == null and catalog.location_texture(20) == null, "Invalid location accepted"):
		return
	print("NATIVE_CATALOG_PASS")
	quit()
