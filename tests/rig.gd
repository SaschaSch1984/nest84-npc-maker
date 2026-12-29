extends SceneTree
# Loaded scene resources must animate without the factory being present.
const Native=preload("res://models/native.gd")
var total:=0
var bad:=0
func check(condition:bool,what:String):
	total+=1
	if not condition:
		bad+=1
		if bad<6:printerr(what)
func _initialize():call_deferred("run")
func run():
	var verts:=0
	var blends:=0
	var actors:=0
	var measurements:=0
	var min_pose:=INF
	var largest_error:=0.
	var rows=JSON.parse_string(FileAccess.get_file_as_string("res://tests/muster.json"))
	var prefix:="user://rig-%d-%d-"%[OS.get_process_id(),Time.get_ticks_usec()]
	for row in rows:
		var signature:=[]
		for level in [0,1]:
			var path:=prefix+str(actors)+".scn"
			if FileAccess.file_exists(path):
				quit(2)
				return
			var actor_model=preload("res://models/factory.gd").new().build_rig(row,level==1)
			actor_model.set_meta("profile_id",row.id) # Same metadata as the workshop exporter.
			var packed=PackedScene.new()
			check(packed.pack(actor_model)==OK,"pack")
			check(ResourceSaver.save(packed,path,ResourceSaver.FLAG_COMPRESS)==OK,"save")
			actor_model.free()
			packed=null
			var scene=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
			var actor=scene.instantiate()
			root.add_child(actor)
			actors+=1
			var sk:Skeleton3D=actor.get_node("Rig")
			var skin:MeshInstance3D=sk.get_node("Surface")
			var ap:AnimationPlayer=actor.get_node("AnimationPlayer")
			var joints:=sk.get_bone_count()
			var person:bool=row.species in ["human","sylvan"]
			check(ResourceLoader.get_dependencies(path).size()==0,"standalone")
			check(DirAccess.remove_absolute(ProjectSettings.globalize_path(path))==OK,"remove fixture")
			check(actor.get_meta("profile_id")==row.id and actor.get_meta("lod")==level,"identity")
			check(joints==(15 if person else 18) and sk.get_parentless_bones().size()==1,"single root")
			check(skin.skin.get_bind_count()==joints and skin.get_node(skin.skeleton)==sk,"bind count")
			check(skin.mesh.get_surface_count()==1 and int(skin.mesh.surface_get_array_index_len(0)/3.)==actor.get_meta("triangles"),"surface")
			for i in joints:
				check(sk.get_bone_parent(i)<i and skin.skin.get_bind_bone(i)==i,"map")
				if level==0:signature.append([sk.get_bone_name(i),sk.get_bone_parent(i)])
				else:check([sk.get_bone_name(i),sk.get_bone_parent(i)]==signature[i],"LOD")
				var m:=sk.get_bone_global_rest(i)*skin.skin.get_bind_pose(i)
				check(m.is_equal_approx(Transform3D.IDENTITY),"inverse bind")
			var mesh=skin.mesh.surface_get_arrays(0)
			var weights:PackedFloat32Array=mesh[Mesh.ARRAY_WEIGHTS]
			var bones:PackedInt32Array=mesh[Mesh.ARRAY_BONES]
			var count:int=mesh[0].size()
			verts+=count
			check(weights.size()==count*4 and weights.size()==bones.size(),"weight length")
			var multi:=0
			for i in count:
				var at:=i*4
				var w:=0.
				for k in 4:
					w+=weights[at+k]
					if bones[at+k]>=joints or bones[at+k]<0 or weights[at+k]<0:check(false,"index")
				largest_error=maxf(largest_error,absf(w-1.))
				if weights[at+1]>.001:multi+=1
			check(multi>0 and largest_error<.00005,"normalized weights")
			blends+=multi
			var clips=ap.get_animation_list()
			check(clips.size()==(3 if person else 4) and ap.has_animation("run"),"clips")
			for label in clips:
				var clip=ap.get_animation(label)
				for k in clip.get_track_count():
					check(sk.find_bone(clip.track_get_path(k).get_subname(0))>=0,"bone track")
				ap.play(label)
				for tick in [0.,.26,.5,.75]:
					ap.seek(clip.length*tick,true)
					ap.advance(0)
					var points:PackedVector3Array=Native.sample(actor)[Mesh.ARRAY_VERTEX]
					for v in points:
						min_pose=minf(min_pose,v.y)
						if not v.is_finite():check(false,"vertices")
					measurements+=points.size()
			actor.free()
	check(actors==32 and min_pose>-.003,"gallery")
	print("Reloaded ",actors," scenes · vertices ",verts," · mixed weights ",blends," · max normalization error ",largest_error," · posed vertex samples ",measurements," · minimum y m ",min_pose)
	print(total," assertions · failures ",bad)
	quit(1 if bad>0 else 0)
