extends SceneTree
var checks:=0
var failures:=0
var clips:=0
var values:=0
var actors:=0
var maximum:=0.
var total_verts:=0
var pool=preload("res://crowd/pool.gd").new()
func verify(ok:bool,reason:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<=8:printerr(reason)

func compare(a:Node3D,b:Node3D):
	actors+=1
	for k in a.get_meta_list():verify(b.has_meta(k) and a.get_meta(k)==b.get_meta(k),"Metadata drift: "+str(k))
	var aa=a.get_node("Rig/Surface").mesh.surface_get_arrays(0)
	var bb=b.get_node("Rig/Surface").mesh.surface_get_arrays(0)
	total_verts+=aa[Mesh.ARRAY_VERTEX].size()
	verify(aa==bb,"Mesh arrays differ")
	var ax:Skeleton3D=a.get_node("Rig")
	var bx:Skeleton3D=b.get_node("Rig")
	verify(ax.get_bone_count()==bx.get_bone_count() and ax.transform==bx.transform,"Rig drift")
	for j in ax.get_bone_count():
		verify(ax.get_bone_name(j)==bx.get_bone_name(j) and ax.get_bone_rest(j)==bx.get_bone_rest(j) and ax.get_bone_parent(j)==bx.get_bone_parent(j),"Bone drift")
	var ap:AnimationPlayer=a.get_node("AnimationPlayer")
	var bp:AnimationPlayer=b.get_node("AnimationPlayer")
	verify(ap.get_animation_list()==bp.get_animation_list(),"Clip set")
	for id in ap.get_animation_list():
		clips+=1
		var m:=ap.get_animation(id)
		var n:=bp.get_animation(id)
		verify(m.length==n.length and m.loop_mode==n.loop_mode and m.get_track_count()==n.get_track_count(),"Clip duration")
		for t in m.get_track_count():
			verify(m.track_get_key_count(t)==n.track_get_key_count(t) and m.track_get_path(t)==n.track_get_path(t) and m.track_get_type(t)==n.track_get_type(t),"Track")
			for k in m.track_get_key_count(t):
				values+=1
				var x=m.track_get_key_value(t,k)
				var y=n.track_get_key_value(t,k)
				if x!=y and x is Quaternion:maximum=maxf(maximum,(x-y).length())
				verify(m.track_get_key_time(t,k)==n.track_get_key_time(t,k) and x==y,"Keyframe "+id+" "+str(t)+" "+str(k))

func _initialize():call_deferred("run")

func run():
	var gen=preload("res://core/generator.gd").new()
	var fixture=gen.generate(100,84)
	var i:=0
	for kind in ["human","sylvan","cat","fox","woodelf","dwarf","dragon","orc","demon","ox","sheep","deer"]:
		for stage in ["adult","child","elder"]:
			var row:Dictionary
			if kind in ["ox","sheep","deer"]:
				row=gen.animal(kind,i,84)
			else:
				row=fixture[i].duplicate(true)
				row.species="sylvan" if kind in ["sylvan","woodelf"] else "human"
				if not kind in ["human","sylvan"]:row.lineage=kind
			row.life_stage=stage
			row.climate=["cold","wet","hot","temperate"][i%4]
			for level in [1,0]:
				var actor:Node3D
				var steps:=0
				while not actor and steps<256:
					actor=pool.acquire(row,level,i,1,1)
					steps+=1
				verify(steps>20 and actor!=null and not pool.pending(),"Partial slices")
				var direct=pool.factory.build_rig(row,level==1)
				compare(direct,actor)
				# A live edit must not reach cached clip templates or later actors.
				actor.get_node("AnimationPlayer").get_animation("walk").length=4.5
				actor.free()
				direct.free()
			i+=1
			if i%6==0:await process_frame
	verify(pool.templates.size()==36 and pool.template_hits==actors-36,"Bounded template reuse")
	print("Actors ",actors," · vertices ",total_verts," · clips ",clips," · track keys ",values," · maximum quaternion delta ",maximum)
	print("Units ",pool.units," · peak microseconds ",pool.peak_unit_us)
	print("Template keys ",pool.templates.size()," · hits ",pool.template_hits)
	pool.clear()
	var scene=load("res://crowd/studio.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var stream=scene.stream
	stream.units_per_slice=1
	var old_camera=scene.camera.transform
	# Cancel before publication at every stage, including while closures refer
	# to the original temporary factory. No visible actor ever escapes.
	var reached:={}
	for phase in range(7):
		stream.pool.templates.clear()
		for q in 256:
			stream.refresh()
			if stream.pool.pending() and stream.pool.job.stage==phase:
				reached[phase]=true
				break
		verify(stream.pool.pending(),"Stage not reached")
		if not stream.pool.pending():break
		var handle=stream.pool.job.actor.get_instance_id()
		scene.camera.rotation.y+=PI
		stream.refresh()
		verify(not is_instance_id_valid(handle) and stream.active.is_empty() and not stream.pool.pending() and stream.settled(),"Cancelled build")
		scene.camera.transform=old_camera
	verify(reached.size()==7 and stream.pool.cancelled==7,"Cancel coverage")
	stream.close()
	stream.setup(scene.host,[scene.rows[0]],scene.camera)
	var focus:=Vector3(0,.94,0)
	var marker:Vector3=stream._point(0)+focus
	scene.camera.rotation=Vector3.ZERO
	scene.camera.position=marker+Vector3.BACK*8.74
	stream.refresh()
	var first=stream.pool.job.actor.get_instance_id()
	for d in [8.90,8.74,9.34,10.32]:
		scene.camera.position=marker+Vector3.BACK*d
		stream.refresh()
		verify(stream.pool.job.actor.get_instance_id()==first,"New LOD target survives jitter")
	scene.camera.position=marker+Vector3.BACK*10.51
	stream.refresh()
	verify(not is_instance_id_valid(first) and stream.pool.job.lod==1,"Pending detail downgrade")
	var far=stream.pool.job.actor.get_instance_id()
	scene.camera.position=marker+Vector3.BACK*24.6
	stream.refresh()
	verify(stream.pool.job.actor.get_instance_id()==far,"Pending entrance survives jitter")
	scene.camera.position=marker+Vector3.BACK*26.2
	stream.refresh()
	verify(not is_instance_id_valid(far) and stream.settled(),"Pending target outside exit band")
	scene.camera.transform=old_camera
	stream.refresh()
	var last=stream.pool.job.actor.get_instance_id()
	scene.free()
	verify(not is_instance_id_valid(last) and not stream.pool.pending(),"Exit cleanup")
	print("Cancellation stages ",reached.size()," · assertions ",checks," · failures ",failures)
	quit(1 if failures else 0)
