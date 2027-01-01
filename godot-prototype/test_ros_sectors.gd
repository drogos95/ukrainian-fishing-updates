extends SceneTree
# No save or UI required. Exercise sector handoff with real terrain data
# even on the dummy renderer (which cannot read a GPU transform back).
const River = preload("res://river_scene.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var river := River.new()
	root.add_child(river)
	var spot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/locations.json"))[0]
	var poly := PackedVector2Array()
	for p in spot.poly:
		poly.append(Vector2(p[0],p[1]))
	assert(river.initialize(poly,Vector2(spot.width,spot.height)))
	var lod := river.lod
	var anchors := 0
	var source_count := 0
	for batch in river.vegetation_batches:
		anchors += batch.multimesh.instance_count
		source_count += int(batch.get_meta("recipe_count"))
	var total := 0
	var flowers := 0
	for piece in lod._parts:
		var count := floori(float(piece.data.size())/lod.STRIDE)
		assert(count>0 and piece.data.size()==count*lod.STRIDE)
		total += count
		if piece.kind==lod.FLOWERS:
			flowers += count
	assert(total+anchors==source_count+flowers)
	assert(anchors>0 and river.crown_batch.instance_count>0)
	var wood: MultiMeshInstance3D = river.world.get_node("TreeTrunks")
	var outer: MultiMeshInstance3D = river.world.get_node("OuterTreeTrunks")
	assert(wood.multimesh.mesh.radial_segments>outer.multimesh.mesh.radial_segments)
	# A single permanent curved trunk per tree, with no fine geometry
	# paid for by streamed twigs or either of the two far reaches.
	var upstream: MultiMeshInstance3D = river.world.get_node("UpperTreeTrunks")
	assert(wood.multimesh.use_custom_data and wood.multimesh.mesh.rings==3)
	assert(not outer.multimesh.use_custom_data and outer.multimesh.mesh.rings==0)
	assert(wood.multimesh.instance_count==117)
	assert(outer.multimesh.instance_count==84 and upstream.multimesh.instance_count==84)
	assert(river.trunk_obstacles.size()==45)
	var front := PackedFloat32Array()
	for t in river.trunk_obstacles:
		assert(not river.walk_position_allowed(Vector2(t.x,t.z)))
		if absf(t.x)<=river.BANK_LIMIT_M and t.z-river.terrain.near_z(t.x)<10.0:
			front.append(t.x)
	front.sort()
	assert(front.size()==8)
	assert(front[0]<-43.0 and front[-1]>43.0)
	for i in range(1,front.size()):
		var gap := front[i]-front[i-1]
		if front[i-1]<0 and front[i]>0:
			assert(gap>=20.0 and gap<24.0) # Casting clearing.
		else:
			assert(gap>9.0 and gap<13.0)
	# The gap between the two preserved foreground trunks is now open.
	assert(river.walk_position_allowed(Vector2(18.97071,7.975337)))
	assert(not river.walk_position_allowed(Vector2(12.76908,4.334634)))
	assert(not river.walk_position_allowed(Vector2(23.29160,5.738937)))
	print("ROS_TREE_SPACING_AND_COLLISIONS_PASS")
	var town: MeshInstance3D = river.world.get_node("RosSkyline")
	assert(town.mesh.get_surface_count()==1 and town.layers==river.DRY_DETAIL)
	assert(town.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert(town.mesh.surface_get_array_len(0)<=3600)
	assert(town.material_override==river.skyline)
	var original := river.crown_batch.mesh
	river.crown_batch.mesh = SphereMesh.new()
	river.update_view(true)
	var max_visible := []
	for preset in [3,2,1]:
		river.set_quality(preset)
		var tier := river.render_budget.tier
		var peak := 0
		var peak_visible := 0
		var visited := {}
		for step in range(193):
			var x := 48.0-absf(96.0-step)
			var eye := Vector3(x,2,river.terrain.near_z(x)+1.0)
			lod.follow(eye)
			var resident := 0
			var visible_now := 0
			for piece in lod._parts:
				var gap := lod._eye.distance_to(piece.centre)-piece.tolerance
				var limit: float = lod.RANGES[piece.kind][tier]
				if not piece.node:
					assert(gap>limit)
					continue
				assert(gap<=limit+lod.RELEASE+1.0)
				visited[piece] = true
				var mm := piece.node.multimesh
				assert(mm.instance_count*lod.STRIDE==piece.data.size())
				if piece.kind==lod.WOOD:
					assert(mm.mesh==lod._branch and mm.mesh.rings==0)
					assert(mm.mesh.radial_segments==5 and not mm.use_custom_data)
				elif piece.kind==lod.GRASS or piece.kind==lod.REEDS:
					var detailed := lod._near_reeds if piece.kind==lod.REEDS else lod._near_grass
					var basic := piece.source.multimesh.mesh
					assert(detailed.surface_get_array_index_len(0)>basic.surface_get_array_index_len(0))
					var distance := lod._last.distance_to(piece.centre)
					if tier>=2 or distance>=19.0:
						assert(mm.mesh==basic)
					elif distance<15.0:
						assert(mm.mesh==detailed)
					else:
						assert(mm.mesh==basic or mm.mesh==detailed)
				else:
					assert(mm.mesh==piece.source.multimesh.mesh)
				assert(piece.node.material_override==piece.source.material_override)
				if piece.kind!=lod.REEDS:
					assert(piece.node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
				resident += mm.instance_count
				visible_now += mm.visible_instance_count
			assert(lod._spare.size()<=lod.MAX_SPARE)
			for spare in lod._spare:
				assert(not spare.visible and spare.multimesh.instance_count==0)
			peak = maxi(peak,resident)
			peak_visible = maxi(peak_visible,visible_now)
		assert(peak<total and visited.size()>0)
		max_visible.append(peak_visible)
		print("ROS_SECTORS tier=",tier," anchors=",anchors," detail=",total," peak_resident=",peak," peak_enabled=",peak_visible," visited=",visited.size(),"/",lod._parts.size())
	assert(max_visible[0]>max_visible[1] and max_visible[1]>max_visible[2])
	assert(river.world.get_node("TreeAndShrubCrowns").multimesh.mesh is SphereMesh)
	river.crown_batch.mesh = original
	river.update_view(false)
	lod.suspend()
	var unloaded := river.world.get_child_count()
	river.set_quality(3)
	assert(lod._pending.is_empty() and lod._spare.is_empty())
	for piece in lod._parts:
		assert(not piece.node)
	river.update_view(true)
	assert(river.world.get_child_count()>unloaded)
	assert(lod._pending.is_empty())
	print("ROS_SECTOR_RESIDENCY_AND_LOD_PASS")
	quit()
