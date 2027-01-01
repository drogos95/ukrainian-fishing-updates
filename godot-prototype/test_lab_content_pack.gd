extends SceneTree
const Pack = preload("res://lab_content_pack.gd")
const Downloader = preload("res://lab_content_downloader.gd")
const Boot = preload("res://lab_content_boot.gd")
const Runtime = preload("res://lab_content_runtime.gd")
const BASE: int = 100
const REV: int = 3

func _initialize() -> void:
	# Camera projection requires the viewport and rig to be inside the active tree.
	call_deferred("_run_tests")

func _run_tests() -> void:
	var crypto := Crypto.new()
	var key: CryptoKey = crypto.generate_rsa(2048)
	var foreign_key: CryptoKey = crypto.generate_rsa(2048)
	var public_key := CryptoKey.new()
	assert(public_key.load_from_string(key.save_to_string(true),true) == OK)
	var fixture: String = "user://lab-content-fixture.json"
	var file := FileAccess.open(fixture,FileAccess.WRITE)
	assert(file != null)
	file.store_string('{"title":"Рось","revision":3}')
	file.close()
	var pack_path: String = "user://lab-content-test.pck"
	var packer := PCKPacker.new()
	assert(packer.pck_start(pack_path) == OK)
	var prefix: String = "res://lab_content/b100/r3/"
	assert(packer.add_file(prefix+"ros.json",fixture) == OK)
	var visual_fixture: String = "user://lab-content-visual-fixture.json"
	assert(Pack.write_bytes(visual_fixture,'{"schema":1,"flow_speed":0.85}'.to_utf8_buffer()))
	assert(packer.add_file(prefix+"ros-visual.json",visual_fixture) == OK)
	assert(packer.flush() == OK)
	var packed := FileAccess.open(pack_path,FileAccess.READ)
	assert(packed != null)
	var size: int = packed.get_length()
	packed.close()
	var descriptor: Dictionary = {"schema":1,"channel":Pack.CHANNEL,"package":Pack.PACKAGE,"base_code":BASE,"revision":REV,"size_bytes":size,"sha256":FileAccess.get_sha256(pack_path),"kind":"resources-only","engine":Pack.engine_version(),"prefix":prefix}
	var raw: PackedByteArray = JSON.stringify(descriptor).to_utf8_buffer()
	var sig: PackedByteArray = crypto.sign(HashingContext.HASH_SHA256,JSON.stringify(descriptor).sha256_buffer(),key)
	assert(not Pack.authenticate_pack(pack_path,raw,sig,public_key,BASE,2).is_empty())
	assert(Pack.authenticate_pack(pack_path,raw,sig,public_key,BASE,REV).is_empty())
	assert(Pack.authenticate_pack(pack_path,raw,sig,public_key,BASE+1,2).is_empty())
	var foreign_signature: PackedByteArray = crypto.sign(HashingContext.HASH_SHA256,JSON.stringify(descriptor).sha256_buffer(),foreign_key)
	assert(Pack.authenticate_pack(pack_path,raw,foreign_signature,public_key,BASE,2).is_empty())
	var altered: Dictionary = descriptor.duplicate()
	altered["revision"] = 4
	assert(Pack.authenticate_pack(pack_path,JSON.stringify(altered).to_utf8_buffer(),sig,public_key,BASE,2).is_empty())
	assert(Pack.authenticate_pack(fixture,raw,sig,public_key,BASE,2).is_empty())
	assert(Pack.authenticate_pack(pack_path,raw,PackedByteArray(),public_key,BASE,2).is_empty())
	var corrupted: PackedByteArray = FileAccess.get_file_as_bytes(pack_path)
	corrupted[corrupted.size()-1] = corrupted[corrupted.size()-1] ^ 1
	var bad_file := FileAccess.open("user://lab-content-corrupt.pck",FileAccess.WRITE)
	assert(bad_file != null)
	bad_file.store_buffer(corrupted)
	bad_file.close()
	assert(Pack.authenticate_pack("user://lab-content-corrupt.pck",raw,sig,public_key,BASE,2).is_empty())
	# Even correctly signed data must match both host and actual PCK producer.
	var mismatch: Dictionary = descriptor.duplicate()
	mismatch["engine"] = "99.0.0"
	var mismatched_json: String = JSON.stringify(mismatch)
	assert(Pack.verify_descriptor(mismatched_json.to_utf8_buffer(),crypto.sign(HashingContext.HASH_SHA256,mismatched_json.sha256_buffer(),key),public_key,BASE,2).is_empty())
	var wrong_header := FileAccess.get_file_as_bytes(pack_path)
	wrong_header.encode_u32(12,999)
	var wrong_path: String = "user://wrong-header.pck"
	assert(Pack.write_bytes(wrong_path,wrong_header))
	mismatch = descriptor.duplicate()
	mismatch["sha256"] = FileAccess.get_sha256(wrong_path)
	mismatched_json = JSON.stringify(mismatch)
	assert(Pack.authenticate_pack(wrong_path,mismatched_json.to_utf8_buffer(),crypto.sign(HashingContext.HASH_SHA256,mismatched_json.sha256_buffer(),key),public_key,BASE,2).is_empty())
	var staged: String = Pack.revision_directory(BASE,REV)
	# Fixtures use the isolated test user directory; clear only our test files.
	Pack.clear_pending(staged)
	Pack.clear_pending(staged+".pending")
	assert(not Pack.stage_verified("user://lab-content-corrupt.pck",raw,sig,public_key,BASE,2))
	assert(not DirAccess.dir_exists_absolute(staged))
	assert(not Pack.stage_verified(pack_path,raw,foreign_signature,public_key,BASE,2))
	assert(not DirAccess.dir_exists_absolute(staged))
	assert(Pack.stage_verified(pack_path,raw,sig,public_key,BASE,2))
	assert(not DirAccess.dir_exists_absolute(staged+".pending"))
	assert(not Pack.inspect_staged(BASE,REV,public_key,2).is_empty())
	assert(Pack.inspect_staged(BASE,REV,public_key,REV).is_empty())
	assert(Pack.inspect_staged(BASE,REV,foreign_key,2).is_empty())
	assert(not Pack.stage_verified(pack_path,raw,sig,public_key,BASE,2))
	assert(not Pack.inspect_staged(BASE,REV,public_key,2).is_empty())
	assert(Pack.write_bytes(staged.path_join("content.pck"),corrupted))
	assert(Pack.inspect_staged(BASE,REV,public_key,2).is_empty())
	Pack.clear_pending(staged)
	assert(not DirAccess.dir_exists_absolute(staged))
	var transport := Downloader.new()
	assert(not transport.accept_offer())
	assert(not transport.start(null,BASE,2))
	transport.free()
	assert(Downloader.format_size(240) == "240 Б")
	assert(Downloader.format_size(999) == "999 Б")
	assert(Downloader.format_size(1000) == "1.00 КБ")
	assert(Downloader.format_size(12500) == "12.50 КБ")
	assert(Downloader.format_size(1000000) == "1.00 МБ")
	assert(Downloader.format_size(57323792) == "57.32 МБ")
	assert(Downloader.descriptor_url(BASE).ends_with("content-b100.json"))
	assert(Downloader.signature_url(BASE).ends_with("content-b100.sig"))
	assert(Downloader.verified_pack_url(raw,sig,public_key,BASE,2).ends_with("content-b100-r3.pck"))
	assert(Downloader.verified_pack_url(raw,foreign_signature,public_key,BASE,2).is_empty())
	assert(Downloader.verified_pack_url(raw,sig,public_key,BASE,REV).is_empty())
	assert(not Downloader.finish_download(pack_path,HTTPRequest.RESULT_CANT_CONNECT,0,raw,sig,public_key,BASE,2))
	assert(not Downloader.finish_download(pack_path,HTTPRequest.RESULT_SUCCESS,404,raw,sig,public_key,BASE,2))
	assert(not Downloader.finish_download("user://lab-content-corrupt.pck",HTTPRequest.RESULT_SUCCESS,200,raw,sig,public_key,BASE,2))
	assert(not DirAccess.dir_exists_absolute(staged))
	assert(Downloader.finish_download(pack_path,HTTPRequest.RESULT_SUCCESS,200,raw,sig,public_key,BASE,2))
	assert(Downloader.finish_download(pack_path,HTTPRequest.RESULT_SUCCESS,200,raw,sig,public_key,BASE,2))
	assert(not Downloader.finish_download("user://lab-content-corrupt.pck",HTTPRequest.RESULT_SUCCESS,200,raw,sig,public_key,BASE,2))
	assert(Pack.write_bytes(staged.path_join("content.pck"),corrupted))
	assert(Downloader.finish_download(pack_path,HTTPRequest.RESULT_SUCCESS,200,raw,sig,public_key,BASE,2))
	assert(not Pack.inspect_staged(BASE,REV,public_key,2).is_empty())
	Pack.clear_pending(staged)
	assert(Pack.stage_verified(pack_path,raw,sig,public_key,BASE,2))
	var boot := Boot.new(BASE,public_key)
	for suffix in ["",".pending"]:
		var path: String = boot.journal_path()+suffix
		if FileAccess.file_exists(path):
			assert(DirAccess.remove_absolute(path) == OK)
	boot = Boot.new(BASE,public_key)
	assert(boot.ready and boot.begin_boot() == 0)
	var legacy_journal: Dictionary = boot.state.duplicate()
	legacy_journal.erase("scene")
	assert(Boot.valid_state(legacy_journal,BASE))
	for invalid_scene in [-1,0.5,1,2,3,"0",true]:
		legacy_journal["scene"] = invalid_scene
		assert(not Boot.valid_state(legacy_journal,BASE))
	assert(not boot.offer(REV+1) and boot.offer(REV))
	assert(boot.begin_boot() == REV)
	assert(not boot.confirm_boot(REV+1))
	var recovered := Boot.new(BASE,public_key)
	assert(recovered.begin_boot() == 0 and recovered.highest_seen() == REV)
	assert(not recovered.offer(REV))
	assert(DirAccess.remove_absolute(recovered.journal_path()) == OK)
	boot = Boot.new(BASE,public_key)
	assert(boot.offer(REV) and boot.begin_boot() == REV and boot.confirm_boot(REV,true))
	assert(boot.transition_scene(REV,Boot.Scene.DRAWING))
	var bundled := Boot.new(BASE,public_key)
	assert(bundled.begin_boot() == 0 and not bundled.offer(REV))
	assert(DirAccess.remove_absolute(bundled.journal_path()) == OK)
	boot = Boot.new(BASE,public_key)
	assert(boot.offer(REV) and boot.begin_boot() == REV and boot.confirm_boot(REV))
	var confirmed := Boot.new(BASE,public_key)
	assert(confirmed.begin_boot() == REV)
	assert(Pack.write_bytes(staged.path_join("content.pck"),corrupted))
	assert(confirmed.begin_boot() == 0 and confirmed.highest_seen() == REV)
	assert(DirAccess.remove_absolute(confirmed.journal_path()) == OK)
	Pack.clear_pending(staged)
	assert(Pack.stage_verified(pack_path,raw,sig,public_key,BASE,2))
	boot = Boot.new(BASE,public_key)
	assert(boot.offer(REV) and boot.begin_boot() == REV)
	assert(boot.reject_boot(REV) and boot.begin_boot() == 0 and boot.highest_seen() == REV)
	assert(DirAccess.remove_absolute(boot.journal_path()) == OK)
	boot = Boot.new(BASE,public_key)
	assert(boot.offer(REV))
	var runtime := Runtime.new()
	assert(runtime.prepare(BASE,null).is_empty())
	assert(Runtime.validate_visual({"schema":1,"flow_speed":3.0}).is_empty())
	assert(Runtime.validate_visual({"schema":1,"flow_speed":0.8,"script":"bad"}).is_empty())
	assert(Runtime.validate_visual(JSON.parse_string('{"schema":2,"flow_speed":0.85,"shore_texture":"rgb64"}')).get("shore_texture") == "rgb64")
	var parsed_v3: Dictionary = Runtime.validate_visual(JSON.parse_string('{"schema":3,"flow_speed":0.85,"shore_texture":"rgb64","crown_mesh":"tri-f32"}'))
	assert(parsed_v3.get("shore_texture") == "rgb64" and parsed_v3.get("crown_mesh") == "tri-f32")
	var visual_config: Dictionary = runtime.prepare(BASE,public_key)
	assert(runtime.revision == REV and is_equal_approx(float(visual_config.get("flow_speed",0)),0.85))
	assert(runtime.confirm_ready(true))
	assert(runtime.boot.scene_phase() == Boot.Scene.WAITING)
	assert(not runtime.boot.transition_scene(REV+1,Boot.Scene.DRAWING))
	assert(not runtime.boot.transition_scene(REV,Boot.Scene.VERIFIED))
	assert(runtime.observe_scene(true,100))
	assert(runtime.observe_scene(true,159))
	assert(runtime.boot.scene_phase() == Boot.Scene.DRAWING)
	assert(runtime.observe_scene(false,160))
	assert(Boot.new(BASE,public_key).begin_boot() == REV)
	assert(runtime.observe_scene(true,10000))
	assert(runtime.observe_scene(true,10059))
	assert(runtime.boot.scene_phase() == Boot.Scene.DRAWING)
	assert(runtime.observe_scene(true,10060))
	assert(runtime.boot.scene_phase() == Boot.Scene.VERIFIED)
	assert(runtime.confirm_ready())
	var cold := Boot.new(BASE,public_key)
	assert(cold.begin_boot() == REV)
	# Keep the confirmed journal for a live update to the next distinct revision.
	# Godot retains the mounted pack's backing file until process exit.
	# Do not delete it or mount another pack over the same virtual paths.
	# CI uses an isolated XDG_DATA_HOME for these fixtures.
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(prefix+"ros.json"))
	assert(parsed is Dictionary and parsed.get("title") == "Рось" and parsed.get("revision") == REV)
	assert(FileAccess.file_exists(staged.path_join("content.pck")))
	print("SIGNED_PCK_RUNTIME_PASS")
	print("SIGNED_PCK_BOOT_PASS")
	print("SIGNED_PCK_TRANSPORT_PASS")
	print("SIGNED_PCK_STAGING_PASS")
	# Preserve the direct authenticated mounting test with a separate revision.
	var separate_rev: int = REV + 1
	var separate_prefix: String = "res://lab_content/b%d/r%d/" % [BASE,separate_rev]
	var separate_path: String = "user://lab-content-mount-fixture.pck"
	var separate_packer := PCKPacker.new()
	assert(separate_packer.pck_start(separate_path) == OK)
	assert(separate_packer.add_file(separate_prefix+"ros.json",fixture) == OK)
	assert(separate_packer.flush() == OK)
	var separate_file := FileAccess.open(separate_path,FileAccess.READ)
	assert(separate_file != null)
	var separate_size: int = separate_file.get_length()
	separate_file.close()
	var separate_descriptor: Dictionary = descriptor.duplicate()
	separate_descriptor["revision"] = separate_rev
	separate_descriptor["prefix"] = separate_prefix
	separate_descriptor["size_bytes"] = separate_size
	separate_descriptor["sha256"] = FileAccess.get_sha256(separate_path)
	var separate_raw: PackedByteArray = JSON.stringify(separate_descriptor).to_utf8_buffer()
	var separate_sig: PackedByteArray = crypto.sign(HashingContext.HASH_SHA256,JSON.stringify(separate_descriptor).sha256_buffer(),key)
	assert(Pack.mount_verified_fixture(separate_path,separate_raw,separate_sig,public_key,BASE,REV))
	var separate_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(separate_prefix+"ros.json"))
	assert(separate_parsed is Dictionary and separate_parsed.get("title") == "Рось")
	assert(FileAccess.get_file_as_string(prefix+"ros.json") == FileAccess.get_file_as_string(separate_prefix+"ros.json"))
	# Simulate process death after menu confirmation with a real previous PCK.
	assert(Pack.stage_verified(separate_path,separate_raw,separate_sig,public_key,BASE,REV))
	assert(runtime.boot.offer(separate_rev) and runtime.boot.begin_boot() == separate_rev)
	assert(runtime.boot.confirm_boot(separate_rev,true))
	assert(runtime.boot.transition_scene(separate_rev,Boot.Scene.DRAWING))
	runtime.boot = Boot.new(BASE,public_key)
	assert(runtime.boot.begin_boot() == REV)
	assert(runtime.boot.highest_seen() == separate_rev and not runtime.boot.offer(separate_rev))
	assert(FileAccess.get_file_as_string(Boot.HEALTH_LOG).contains("interrupted first 3D draw"))
	assert(Boot.new(BASE,public_key).begin_boot() == REV)
	print("LAB_RECOVERY_PASS")
	# A hot update mounts a new namespace, changes just the existing shader,
	# and commits the same journal that will be used at the next cold start.
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = "shader_type spatial; uniform float flow_speed = 0.85; uniform vec4 deep_color : source_color; uniform vec4 sky_tint : source_color;"
	material.shader = shader
	material.set_shader_parameter("flow_speed",0.85)
	var hot_rev: int = REV + 2
	assert(make_hot_fixture(hot_rev,1.1,key,public_key,descriptor))
	assert(runtime.boot.offer(hot_rev))
	assert(runtime.activate_hot(material))
	assert(runtime.revision == hot_rev and is_equal_approx(float(material.get_shader_parameter("flow_speed")),1.1))
	assert(Boot.new(BASE,public_key).begin_boot() == hot_rev)
	assert(not runtime.activate_hot(material))
	var bad_rev: int = hot_rev + 1
	assert(make_hot_fixture(bad_rev,9.0,key,public_key,descriptor))
	assert(runtime.boot.offer(bad_rev))
	assert(not runtime.activate_hot(material))
	assert(runtime.revision == hot_rev and is_equal_approx(float(material.get_shader_parameter("flow_speed")),1.1))
	var restored := Boot.new(BASE,public_key)
	assert(restored.begin_boot() == hot_rev and restored.highest_seen() == bad_rev)
	assert(not restored.offer(bad_rev))
	var shore := ShaderMaterial.new()
	var shore_shader := Shader.new()
	shore_shader.code = "shader_type spatial; uniform bool use_shore_detail = false; uniform sampler2D shore_detail;"
	shore.shader = shore_shader
	shore.set_shader_parameter("use_shore_detail",false)
	var tex_rev: int = bad_rev + 1
	assert(make_hot_fixture(tex_rev,1.2,key,public_key,descriptor,1))
	assert(runtime.boot.offer(tex_rev))
	assert(runtime.activate_hot(material,shore))
	assert(runtime.revision == tex_rev and shore.get_shader_parameter("use_shore_detail") == true)
	var texture: Texture2D = runtime.visual["shore_texture"]
	assert(texture.get_width() == 64 and texture.get_height() == 64)
	var broken_rev: int = tex_rev + 1
	assert(make_hot_fixture(broken_rev,1.3,key,public_key,descriptor,2))
	assert(runtime.boot.offer(broken_rev))
	assert(not runtime.activate_hot(material,shore))
	assert(runtime.revision == tex_rev and is_equal_approx(float(material.get_shader_parameter("flow_speed")),1.2))
	assert(shore.get_shader_parameter("use_shore_detail") == true)
	assert(Boot.new(BASE,public_key).begin_boot() == tex_rev)
	var base_mesh := SphereMesh.new()
	var crowns := MultiMesh.new()
	crowns.transform_format = MultiMesh.TRANSFORM_3D
	crowns.mesh = base_mesh
	crowns.instance_count = 2
	crowns.set_instance_transform(1,Transform3D(Basis.IDENTITY,Vector3(2,3,4)))
	var old_transform: Transform3D = crowns.get_instance_transform(1)
	var model_rev: int = broken_rev+1
	assert(make_hot_fixture(model_rev,1.25,key,public_key,descriptor,3))
	assert(runtime.boot.offer(model_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh))
	assert(crowns.mesh is ArrayMesh and crowns.mesh != base_mesh)
	assert(crowns.instance_count == 2 and crowns.get_instance_transform(1).is_equal_approx(old_transform))
	var accepted_mesh: Mesh = crowns.mesh
	var invalid_rev: int = model_rev+1
	assert(make_hot_fixture(invalid_rev,1.3,key,public_key,descriptor,4))
	assert(runtime.boot.offer(invalid_rev))
	assert(not runtime.activate_hot(material,shore,crowns,base_mesh))
	assert(crowns.mesh == accepted_mesh and runtime.revision == model_rev)
	assert(Boot.new(BASE,public_key).begin_boot() == model_rev)
	var reset_rev: int = invalid_rev+1
	assert(make_hot_fixture(reset_rev,1.0,key,public_key,descriptor,1))
	assert(runtime.boot.offer(reset_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh))
	assert(crowns.mesh == base_mesh and crowns.get_instance_transform(1).is_equal_approx(old_transform))
	assert(Boot.new(BASE,public_key).begin_boot() == reset_rev)
	var env := Environment.new()
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	var sun := DirectionalLight3D.new()
	Runtime.apply_atmosphere(Runtime.default_atmosphere(),material,env,sun)
	var atmosphere_rev: int = reset_rev+1
	assert(make_hot_fixture(atmosphere_rev,1.1,key,public_key,descriptor,5))
	assert(runtime.boot.offer(atmosphere_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun))
	assert(is_equal_approx(sun.light_energy,0.8) and env.ambient_light_color.is_equal_approx(Color("#c2d4eb")))
	assert(material.get_shader_parameter("deep_color").is_equal_approx(Color("#284c57")))
	var invalid_atmosphere_rev: int = atmosphere_rev+1
	assert(make_hot_fixture(invalid_atmosphere_rev,1.2,key,public_key,descriptor,6))
	assert(runtime.boot.offer(invalid_atmosphere_rev))
	assert(not runtime.activate_hot(material,shore,crowns,base_mesh,env,sun))
	assert(runtime.revision == atmosphere_rev and is_equal_approx(sun.light_energy,0.8))
	assert(Boot.new(BASE,public_key).begin_boot() == atmosphere_rev)
	var reset_atmosphere_rev: int = invalid_atmosphere_rev+1
	assert(make_hot_fixture(reset_atmosphere_rev,1.0,key,public_key,descriptor,1))
	assert(runtime.boot.offer(reset_atmosphere_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun))
	assert(is_equal_approx(sun.light_energy,1.1) and env.ambient_light_color.is_equal_approx(Color("#dce6e4")))
	var river = preload("res://river_scene.gd").new()
	get_root().add_child(river)
	assert(river.initialize(PackedVector2Array([Vector2(0.0,0.35),Vector2(1.0,0.35),Vector2(1.0,0.8),Vector2(0.0,0.8)]),Vector2(393,852)))
	var base_bank: Mesh = river.banks_mesh.mesh
	# The standard visual pack and bare APK must use the same dry surface.
	# Check planting anchors so wind and bent blades do not affect the result.
	var normal_relief: float = river.terrain.DEFAULT_BANK_RELIEF
	assert(base_bank.get_meta("bank_relief")==normal_relief)
	assert(not river.vegetation_roots.is_empty())
	for anchor: Vector3 in river.vegetation_roots:
		assert(absf(river.ground_height_at(Vector2(anchor.x,anchor.z))-anchor.y)<0.001)
	print("LAB_BANK_PLANTING_PASS ",river.vegetation_roots.size())
	# Detail buffers are allocated on the first visit. A menu resume
	# must reuse them; a full location unload must drop every one.
	var cold_nodes: int = river.world.get_child_count()
	assert(river.update_view(true) and river.update_view(false))
	var initial_nodes: int = river.world.get_child_count()
	assert(initial_nodes>cold_nodes)
	for cycle in range(20):
		assert(river.update_view(true) and not river.update_view(true))
		assert(river.view.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
		assert(river.update_view(false) and not river.update_view(false))
		assert(river.view.render_target_update_mode == SubViewport.UPDATE_DISABLED)
		assert(river.create_bank_mesh(normal_relief) == base_bank and river.world.get_child_count() == initial_nodes)
	river.park_location()
	assert(river.world.get_child_count()==cold_nodes)
	assert(river.update_view(true) and river.update_view(false))
	assert(river.world.get_child_count()==initial_nodes)
	print("LAB_RIVER_RESUME_PASS")
	var original_water: PackedVector3Array = river.water_points.duplicate()
	var old_vertices: PackedVector3Array = base_bank.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var relief_rev: int = reset_atmosphere_rev+1
	assert(make_hot_fixture(relief_rev,1.0,key,public_key,descriptor,7))
	assert(runtime.boot.offer(relief_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	var updated_bank: Mesh = river.banks_mesh.mesh
	assert(updated_bank != base_bank)
	var updated_vertices: PackedVector3Array = updated_bank.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert(updated_vertices.size() == old_vertices.size() and river.water_points == original_water)
	var changed: int = 0
	for i in range(old_vertices.size()):
		assert(is_equal_approx(old_vertices[i].x,updated_vertices[i].x) and is_equal_approx(old_vertices[i].z,updated_vertices[i].z))
		if not is_equal_approx(old_vertices[i].y,updated_vertices[i].y):
			assert(i >= int(base_bank.get_meta("wet_columns"))*(river.terrain.WATER_STEPS+1) and old_vertices[i].y > 0.0 and updated_vertices[i].y > old_vertices[i].y)
			changed += 1
	assert(changed > 0)
	var bad_relief_rev: int = relief_rev+1
	assert(make_hot_fixture(bad_relief_rev,1.0,key,public_key,descriptor,8))
	assert(runtime.boot.offer(bad_relief_rev))
	assert(not runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(river.banks_mesh.mesh == updated_bank and runtime.revision == relief_rev)
	var reset_relief_rev: int = bad_relief_rev+1
	assert(make_hot_fixture(reset_relief_rev,1.0,key,public_key,descriptor,1))
	assert(runtime.boot.offer(reset_relief_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(river.banks_mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == old_vertices)
	var church_position: Vector3 = river.church_landmark.position
	var bell_position: Vector3 = river.bell_landmark.position
	var architecture_rev: int = reset_relief_rev+1
	assert(make_hot_fixture(architecture_rev,1.0,key,public_key,descriptor,9))
	assert(runtime.boot.offer(architecture_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(river.landmark_overrides.size() == 1 and river.landmark_overrides[0].get_child_count() == 1)
	assert(not river.church_landmark.get_child(0).visible and river.bell_landmark.get_child(0).visible)
	assert(river.church_landmark.position == church_position and river.bell_landmark.position == bell_position)
	var bad_architecture_rev: int = architecture_rev+1
	assert(make_hot_fixture(bad_architecture_rev,1.0,key,public_key,descriptor,10))
	assert(runtime.boot.offer(bad_architecture_rev))
	assert(not runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(runtime.revision == architecture_rev and river.landmark_overrides.size() == 1)
	var reset_architecture_rev: int = bad_architecture_rev+1
	assert(make_hot_fixture(reset_architecture_rev,1.0,key,public_key,descriptor,1))
	assert(runtime.boot.offer(reset_architecture_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(river.landmark_overrides.is_empty() and river.church_landmark.get_child(0).visible)
	assert(Boot.new(BASE,public_key).begin_boot() == reset_architecture_rev)
	print("SIGNED_PCK_ARCHITECTURE_PASS")
	var weather_rev: int = reset_architecture_rev+1
	assert(make_hot_fixture(weather_rev,1.0,key,public_key,descriptor,11))
	assert(runtime.boot.offer(weather_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(env.fog_enabled and is_equal_approx(env.fog_density,0.015))
	assert(env.fog_light_color.is_equal_approx(Color("#bbc8d2")))
	assert(is_equal_approx(sun.rotation_degrees.x,-12.0) and is_equal_approx(sun.rotation_degrees.y,30.0))
	var bad_weather_rev: int = weather_rev+1
	assert(make_hot_fixture(bad_weather_rev,1.0,key,public_key,descriptor,12))
	assert(runtime.boot.offer(bad_weather_rev))
	assert(not runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(runtime.revision == weather_rev and env.fog_enabled and is_equal_approx(env.fog_density,0.015))
	assert(Boot.new(BASE,public_key).begin_boot() == weather_rev)
	var reset_weather_rev: int = bad_weather_rev+1
	assert(make_hot_fixture(reset_weather_rev,1.0,key,public_key,descriptor,1))
	assert(runtime.boot.offer(reset_weather_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(not env.fog_enabled and is_equal_approx(sun.rotation_degrees.x,-32.0) and is_equal_approx(sun.rotation_degrees.y,-36.0))
	assert(Boot.new(BASE,public_key).begin_boot() == reset_weather_rev)
	print("SIGNED_PCK_WEATHER_PASS")
	var audio_rev: int = reset_weather_rev+1
	assert(make_hot_fixture(audio_rev,1.0,key,public_key,descriptor,13))
	assert(runtime.boot.offer(audio_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	var silent: Dictionary = Runtime.read_visual("res://lab_content/b%d/r%d/" % [BASE,audio_rev],false)
	assert(silent.has("audio") and silent["audio"].is_empty())
	var audio: Dictionary = runtime.visual["audio"]
	assert(audio.size() == 2)
	var ambient: AudioStreamWAV = audio["ambient"]
	var music: AudioStreamWAV = audio["music"]
	assert(ambient.mix_rate == Runtime.AUDIO_RATE and ambient.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	assert(ambient.loop_end == Runtime.AUDIO_RATE and music.data.size() == Runtime.AUDIO_RATE*2)
	var player := AudioStreamPlayer.new()
	get_root().add_child(player)
	Runtime.sync_loop(player,ambient,false,50.0)
	assert(player.stream == ambient and not player.playing and is_equal_approx(player.volume_db,linear_to_db(0.5)))
	Runtime.sync_loop(player,music,false,0.0)
	assert(player.stream == music and not player.playing)
	var bad_audio_rev: int = audio_rev+1
	assert(make_hot_fixture(bad_audio_rev,1.0,key,public_key,descriptor,14))
	assert(runtime.boot.offer(bad_audio_rev))
	assert(not runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(Runtime.read_visual("res://lab_content/b%d/r%d/" % [BASE,bad_audio_rev],false).is_empty())
	assert(runtime.revision == audio_rev and runtime.visual["audio"]["ambient"] == ambient)
	assert(Boot.new(BASE,public_key).begin_boot() == audio_rev)
	var reset_audio_rev: int = bad_audio_rev+1
	assert(make_hot_fixture(reset_audio_rev,1.0,key,public_key,descriptor,1))
	assert(runtime.boot.offer(reset_audio_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(not runtime.visual.has("audio"))
	Runtime.sync_loop(player,null,false,0.0)
	assert(player.stream == null and not player.playing)
	player.free()
	print("SIGNED_PCK_AUDIO_PASS")
	var ui_rev: int = reset_audio_rev+1
	assert(make_hot_fixture(ui_rev,1.0,key,public_key,descriptor,15))
	assert(runtime.boot.offer(ui_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	var background: Texture2D = Runtime.select_home_background(runtime.visual,null)
	assert(background != null and background.get_width() == Runtime.HOME_WIDTH and background.get_height() == Runtime.HOME_HEIGHT)
	var bad_ui_rev: int = ui_rev+1
	assert(make_hot_fixture(bad_ui_rev,1.0,key,public_key,descriptor,16))
	assert(runtime.boot.offer(bad_ui_rev))
	assert(not runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(runtime.revision == ui_rev and Runtime.select_home_background(runtime.visual,null) == background)
	assert(Boot.new(BASE,public_key).begin_boot() == ui_rev)
	var reset_ui_rev: int = bad_ui_rev+1
	assert(make_hot_fixture(reset_ui_rev,1.0,key,public_key,descriptor,1))
	assert(runtime.boot.offer(reset_ui_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(Runtime.select_home_background(runtime.visual,null) == null)
	assert(Runtime.select_home_background(runtime.visual,background) == background)
	print("SIGNED_PCK_HOME_BACKGROUND_PASS")
	var atlas_rev: int = reset_ui_rev+1
	assert(make_hot_fixture(atlas_rev,1.0,key,public_key,descriptor,17))
	assert(runtime.boot.offer(atlas_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	var atlas: Texture2D = runtime.visual["home_atlas"]
	assert(atlas.get_width() == Runtime.BANNER_WIDTH and atlas.get_height() == Runtime.ATLAS_HEIGHT)
	for key_name in Runtime.BANNER_KEYS:
		var banner: AtlasTexture = Runtime.banner_texture(runtime.visual,key_name,null)
		assert(banner != null and banner.atlas == atlas)
		assert(banner.region == Rect2(0,Runtime.BANNER_KEYS.find(key_name)*Runtime.BANNER_HEIGHT,Runtime.BANNER_WIDTH,Runtime.BANNER_HEIGHT))
	assert(Runtime.banner_texture(runtime.visual,"unknown",null) == null)
	var bad_atlas_rev: int = atlas_rev+1
	assert(make_hot_fixture(bad_atlas_rev,1.0,key,public_key,descriptor,18))
	assert(runtime.boot.offer(bad_atlas_rev))
	assert(not runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(runtime.revision == atlas_rev and runtime.visual["home_atlas"] == atlas)
	assert(Boot.new(BASE,public_key).begin_boot() == atlas_rev)
	var reset_atlas_rev: int = bad_atlas_rev+1
	assert(make_hot_fixture(reset_atlas_rev,1.0,key,public_key,descriptor,1))
	assert(runtime.boot.offer(reset_atlas_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(not runtime.visual.has("home_atlas"))
	assert(Runtime.banner_texture(runtime.visual,"settings",atlas).atlas == atlas)
	print("SIGNED_PCK_HOME_ATLAS_PASS")
	var palette_rev: int = reset_atlas_rev+1
	assert(make_hot_fixture(palette_rev,1.0,key,public_key,descriptor,19))
	assert(runtime.boot.offer(palette_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	var original := Theme.new()
	var original_style := StyleBoxFlat.new()
	original_style.bg_color = Color("#142119ed")
	original_style.border_color = Color("#b49a56")
	original_style.content_margin_left = 12
	original_style.set_corner_radius_all(8)
	for kind in ["AcceptDialog","PanelContainer","ItemList","PopupMenu"]:
		original.set_stylebox("panel",kind,original_style)
	for kind in ["Button","OptionButton","CheckButton"]:
		for state in ["normal","hover","pressed","disabled","focus"]:
			original.set_stylebox(state,kind,original_style)
	for slot in ["selected","selected_focus"]:
		original.set_stylebox(slot,"ItemList",original_style)
	original.set_stylebox("hover","PopupMenu",original_style)
	var target: Theme = original.duplicate(true)
	Runtime.apply_menu_palette(target,original,runtime.visual)
	var styled: StyleBoxFlat = target.get_stylebox("panel","AcceptDialog")
	assert(is_equal_approx(styled.bg_color.a,0.72) and styled.bg_color.r < 0.2)
	assert(styled.content_margin_left == 12 and styled.corner_radius_top_left == 8)
	assert(original_style.bg_color == Color("#142119ed"))
	assert(is_zero_approx((target.get_stylebox("focus","Button") as StyleBoxFlat).bg_color.a))
	var bad_palette_rev: int = palette_rev+1
	assert(make_hot_fixture(bad_palette_rev,1.0,key,public_key,descriptor,20))
	assert(runtime.boot.offer(bad_palette_rev))
	assert(not runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(runtime.revision == palette_rev)
	assert(Boot.new(BASE,public_key).begin_boot() == palette_rev)
	var reset_palette_rev: int = bad_palette_rev+1
	assert(make_hot_fixture(reset_palette_rev,1.0,key,public_key,descriptor,1))
	assert(runtime.boot.offer(reset_palette_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	Runtime.apply_menu_palette(target,original,runtime.visual)
	assert((target.get_stylebox("panel","AcceptDialog") as StyleBoxFlat).bg_color == original_style.bg_color)
	print("SIGNED_PCK_MENU_PALETTE_PASS")
	var icon_rev: int = reset_palette_rev+1
	assert(make_hot_fixture(icon_rev,1.0,key,public_key,descriptor,21))
	assert(runtime.boot.offer(icon_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	var icons: Dictionary = runtime.visual["menu_icons"]
	assert(icons.size() == 3 and icons.has("f0") and icons.has("b0") and icons.has("grod-0"))
	var icon_image: Image = icons["f0"]
	assert(icon_image.get_width() == Runtime.ICON_SIDE and icon_image.get_format() == Image.FORMAT_RGBA8)
	var original_icon := Image.create(16,16,false,Image.FORMAT_RGBA8)
	original_icon.fill(Color.WHITE)
	var proxy := ImageTexture.create_from_image(original_icon)
	var icon_rect := TextureRect.new()
	icon_rect.texture = proxy
	Runtime.replace_icon_image(proxy,icon_image,original_icon)
	assert(icon_rect.texture == proxy and proxy.get_width() == Runtime.ICON_SIDE)
	var bad_icon_rev: int = icon_rev+1
	assert(make_hot_fixture(bad_icon_rev,1.0,key,public_key,descriptor,22))
	assert(runtime.boot.offer(bad_icon_rev))
	assert(not runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(runtime.revision == icon_rev and runtime.visual["menu_icons"]["f0"] == icon_image)
	assert(Boot.new(BASE,public_key).begin_boot() == icon_rev)
	assert(not Runtime.valid_icon_key("../f0") and not Runtime.valid_icon_key("f0/other"))
	var reset_icon_rev: int = bad_icon_rev+1
	assert(make_hot_fixture(reset_icon_rev,1.0,key,public_key,descriptor,1))
	assert(runtime.boot.offer(reset_icon_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(not runtime.visual.has("menu_icons"))
	Runtime.replace_icon_image(proxy,null,original_icon)
	assert(icon_rect.texture == proxy and proxy.get_width() == 16)
	icon_rect.free()
	print("SIGNED_PCK_MENU_ICONS_PASS")
	var body_rev: int = reset_icon_rev+1
	assert(make_hot_fixture(body_rev,1.0,key,public_key,descriptor,23))
	assert(runtime.boot.offer(body_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	var bodies: Dictionary = runtime.visual["reel_bodies"]
	assert(bodies.size() == 1 and bodies["reel-0"] is ArrayMesh)
	var rig = preload("res://native_rig_3d.gd").new()
	get_root().add_child(rig)
	assert(rig.initialize())
	assert(rig.equip("float",0,0))
	var equipped_rod: Node3D = rig.rod
	var equipped_reel: Node3D = rig.reel
	for cycle in range(20):
		assert(rig.update_view("float",0,0,0.0,Vector2(393,852),true))
		assert(rig.view.render_target_update_mode == SubViewport.UPDATE_ONCE)
		assert(rig.update_view("",0,0,0.0,Vector2.ZERO,false))
		assert(rig.view.render_target_update_mode == SubViewport.UPDATE_DISABLED)
		assert(rig.rod == equipped_rod and rig.reel == equipped_reel)
	print("LAB_RIG_RESUME_PASS")
	var original_body: MeshInstance3D = rig.reel.find_child("static",true,false)
	var original_bounds: AABB = original_body.mesh.get_aabb()
	var old_tip: Vector3 = rig.guide_tip
	var old_mount: Vector3 = rig.reel_mount
	var old_handle: Transform3D = rig.parts["handle"]["rest"]
	rig.set_reel_body_overrides(bodies)
	assert(rig.equip("float",0,0))
	var changed_body: MeshInstance3D = rig.reel.find_child("static",true,false)
	assert(changed_body.mesh is ArrayMesh and changed_body.mesh.get_surface_count() == 1)
	assert(changed_body.mesh.get_aabb().position.is_equal_approx(original_bounds.position))
	assert(changed_body.mesh.get_aabb().size.is_equal_approx(original_bounds.size))
	assert(rig.guide_tip == old_tip and rig.reel_mount == old_mount and rig.parts["handle"]["rest"] == old_handle)
	var bad_body_rev: int = body_rev+1
	assert(make_hot_fixture(bad_body_rev,1.0,key,public_key,descriptor,24))
	assert(runtime.boot.offer(bad_body_rev))
	assert(not runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(runtime.revision == body_rev and runtime.visual["reel_bodies"]["reel-0"] == bodies["reel-0"])
	var reset_body_rev: int = bad_body_rev+1
	assert(make_hot_fixture(reset_body_rev,1.0,key,public_key,descriptor,1))
	assert(runtime.boot.offer(reset_body_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	rig.set_reel_body_overrides(runtime.visual.get("reel_bodies",{}))
	assert(rig.equip("float",0,0) and rig.reel_body_overrides.is_empty())
	print("SIGNED_PCK_REEL_BODY_PASS")
	var rod_rev: int = reset_body_rev+1
	assert(make_hot_fixture(rod_rev,1.0,key,public_key,descriptor,25))
	assert(runtime.boot.offer(rod_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	var rod_meshes: Dictionary = runtime.visual["rod_bodies"]
	assert(rod_meshes.size() == 1 and rod_meshes["rod-float-0"] is ArrayMesh)
	var original_rod: MeshInstance3D = rig.rod.find_child("static",true,false)
	var rod_bounds: AABB = original_rod.mesh.get_aabb()
	var original_guides: Array = rig.guide_points.duplicate()
	var original_length: float = rig.rod_length
	rig.set_rod_body_overrides(rod_meshes)
	assert(rig.equip("float",0,0))
	var changed_rod: MeshInstance3D = rig.rod.find_child("static",true,false)
	assert(changed_rod.mesh is ArrayMesh and changed_rod.mesh.get_surface_count() == 1)
	assert(changed_rod.mesh.get_aabb().position.is_equal_approx(rod_bounds.position))
	assert(changed_rod.mesh.get_aabb().size.is_equal_approx(rod_bounds.size))
	assert(rig.guide_points == original_guides and rig.rod_length == original_length and rig.reel_mount == old_mount)
	rig.update_camera(Vector2(393,852))
	rig.update_flex(38.0)
	assert(rig.line_route(Vector2(393,852)).size() == original_guides.size()+1 and not rig.flex_materials.is_empty())
	var bad_rod_rev: int = rod_rev+1
	assert(make_hot_fixture(bad_rod_rev,1.0,key,public_key,descriptor,26))
	assert(runtime.boot.offer(bad_rod_rev))
	assert(not runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	assert(runtime.revision == rod_rev and runtime.visual["rod_bodies"]["rod-float-0"] == rod_meshes["rod-float-0"])
	assert(Runtime.valid_rod_body_key("rod-feeder-3") and not Runtime.valid_rod_body_key("rod-feeder-4"))
	var reset_rod_rev: int = bad_rod_rev+1
	assert(make_hot_fixture(reset_rod_rev,1.0,key,public_key,descriptor,1))
	assert(runtime.boot.offer(reset_rod_rev))
	assert(runtime.activate_hot(material,shore,crowns,base_mesh,env,sun,river))
	rig.set_rod_body_overrides(runtime.visual.get("rod_bodies",{}))
	assert(rig.equip("float",0,0) and rig.rod_body_overrides.is_empty())
	rig.free()
	print("SIGNED_PCK_ROD_BODY_PASS")
	river.free()
	sun.free()
	assert(DirAccess.remove_absolute(restored.journal_path()) == OK)
	print("SIGNED_PCK_TERRAIN_PASS")
	print("SIGNED_PCK_ATMOSPHERE_PASS")
	print("SIGNED_PCK_MESH_PASS")
	print("SIGNED_PCK_SHORE_PASS")
	print("SIGNED_PCK_HOT_PASS")
	print("SIGNED_PCK_FOUNDATION_PASS")
	quit(0)

func make_hot_fixture(revision: int, speed: float, key: CryptoKey, public_key: CryptoKey, template: Dictionary, texture_mode: int = 0) -> bool:
	var prefix: String = "res://lab_content/b%d/r%d/" % [BASE,revision]
	var path: String = "user://hot-fixture-%d.pck" % revision
	var config_path: String = "user://hot-visual-%d.json" % revision
	var config: Dictionary = {"schema":1,"flow_speed":speed} if texture_mode == 0 else {"schema":2,"flow_speed":speed,"shore_texture":"rgb64"}
	if texture_mode >= 3:
		config = {"schema":3,"flow_speed":speed,"shore_texture":"rgb64","crown_mesh":"tri-f32"}
	if texture_mode >= 5:
		config["schema"] = 4
		config["atmosphere"] = {"sky_top":"#698bb1","sky_horizon":"#c1c8d9","ambient":"#c2d4eb","sun_color":"#ffddaa","water_deep":"#284c57","water_sky":"#799eb9","ambient_energy":0.9,"sun_energy":99.0 if texture_mode == 6 else 0.8}
	if texture_mode >= 7:
		config["schema"] = 5
		config["bank_relief"] = 8.0 if texture_mode == 8 else 1.6
	if texture_mode >= 9:
		config["schema"] = 6
		config["architecture"] = {"church":[{"shape":"box","position":[0,1,0],"size":[200,2,2] if texture_mode == 10 else [2,2,2],"color":"#f0e0d0"}],"bell":[]}
	if texture_mode >= 11:
		config["schema"] = 7
		config["weather"] = {"fog_enabled":true,"fog_density":2.0 if texture_mode == 12 else 0.015,"fog_color":"#bbc8d2","sun_pitch":-12.0,"sun_yaw":30.0}
	if texture_mode >= 13:
		config["schema"] = 8
		config["audio"] = {"ambient":true,"music":true}
	if texture_mode >= 15:
		config["schema"] = 9
		config["home_background"] = true
	if texture_mode >= 17:
		config["schema"] = 10
		config["home_atlas"] = true
	if texture_mode >= 19:
		config["schema"] = 11
		config["menu_palette"] = {"panel":"#16251d","button":"#223629","edge":"#b49a56","opacity":0.01 if texture_mode == 20 else 0.72}
	if texture_mode >= 21:
		config["schema"] = 12
		config["menu_icons"] = ["f0","b0","grod-0"]
	if texture_mode >= 23:
		config["schema"] = 13
		config["reel_bodies"] = ["reel-0"]
	if texture_mode >= 25:
		config["schema"] = 14
		config["rod_bodies"] = ["rod-float-0"]
	if not Pack.write_bytes(config_path,JSON.stringify(config).to_utf8_buffer()):
		return false
	var packer := PCKPacker.new()
	if packer.pck_start(path) != OK or packer.add_file(prefix+"ros-visual.json",config_path) != OK:
		return false
	if texture_mode != 0:
		var data := PackedByteArray()
		data.resize(12 if texture_mode == 2 else Runtime.SHORE_BYTES)
		data.fill(180)
		var texture_path: String = "user://hot-shore-%d.rgb" % revision
		if not Pack.write_bytes(texture_path,data) or packer.add_file(prefix+"shore.rgb",texture_path) != OK:
			return false
	if texture_mode >= 3:
		var coords := PackedFloat32Array([0.0,0.0,0.0,0.5,0.0,0.0,0.0,2.0 if texture_mode == 4 else 0.5,0.0])
		var model_path: String = "user://hot-crown-%d.tri" % revision
		if not Pack.write_bytes(model_path,coords.to_byte_array()) or packer.add_file(prefix+"crown.tri",model_path) != OK:
			return false
	if texture_mode >= 13:
		for name in ["ambient","music"]:
			var pcm := PackedByteArray()
			pcm.resize(3 if texture_mode == 14 and name == "music" else Runtime.AUDIO_RATE*2)
			pcm.fill(0)
			var pcm_path: String = "user://hot-%s-%d.pcm" % [name,revision]
			if not Pack.write_bytes(pcm_path,pcm) or packer.add_file(prefix+name+".pcm",pcm_path) != OK:
				return false
	if texture_mode >= 15:
		var rgb := PackedByteArray()
		rgb.resize(3 if texture_mode == 16 else Runtime.HOME_BYTES)
		rgb.fill(90)
		var rgb_path: String = "user://hot-home-%d.rgb" % revision
		if not Pack.write_bytes(rgb_path,rgb) or packer.add_file(prefix+"home.rgb",rgb_path) != OK:
			return false
	if texture_mode >= 17:
		var atlas_data := PackedByteArray()
		atlas_data.resize(3 if texture_mode == 18 else Runtime.ATLAS_BYTES)
		atlas_data.fill(100)
		var atlas_path: String = "user://hot-atlas-%d.rgb" % revision
		if not Pack.write_bytes(atlas_path,atlas_data) or packer.add_file(prefix+"banners.rgb",atlas_path) != OK:
			return false
	if texture_mode >= 21:
		for icon_key in ["f0","b0","grod-0"]:
			var icon_bytes := PackedByteArray()
			icon_bytes.resize(3 if texture_mode == 22 and icon_key == "b0" else Runtime.ICON_BYTES)
			icon_bytes.fill(120)
			var icon_path: String = "user://hot-icon-%s-%d.rgba" % [icon_key,revision]
			if not Pack.write_bytes(icon_path,icon_bytes) or packer.add_file(prefix+"icon-"+icon_key+".rgba",icon_path) != OK:
				return false
	if texture_mode >= 23:
		var tetra := PackedFloat32Array([0,0,0,0.5,0,0,0,0.5,0,0,0,0,0,0,0.5,0.5,0,0,0,0,0,0,0.5,0,0,0,0.5,0.5,0,0,0,0,0.5,0,0.5,0])
		var body_path: String = "user://hot-body-%d.tri" % revision
		var body_bytes: PackedByteArray = PackedByteArray([1,2,3]) if texture_mode == 24 else tetra.to_byte_array()
		if not Pack.write_bytes(body_path,body_bytes) or packer.add_file(prefix+"reel-0.tri",body_path) != OK:
			return false
		if texture_mode >= 25:
			var rod_path: String = "user://hot-rod-%d.tri" % revision
			var rod_bytes: PackedByteArray = tetra.to_byte_array() if texture_mode == 25 else PackedByteArray([1,2,3])
			if not Pack.write_bytes(rod_path,rod_bytes) or packer.add_file(prefix+"rod-float-0.tri",rod_path) != OK:
				return false
	if packer.flush() != OK:
		return false
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null:
		return false
	var size: int = file.get_length()
	file.close()
	var d: Dictionary = template.duplicate()
	d["revision"] = revision
	d["prefix"] = prefix
	d["size_bytes"] = size
	d["sha256"] = FileAccess.get_sha256(path)
	var raw: PackedByteArray = JSON.stringify(d).to_utf8_buffer()
	var sig: PackedByteArray = Crypto.new().sign(HashingContext.HASH_SHA256,JSON.stringify(d).sha256_buffer(),key)
	return Pack.stage_verified(path,raw,sig,public_key,BASE,0)
