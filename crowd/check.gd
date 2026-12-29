extends SceneTree
# Headless wall time of actual Godot methods, no artificial sleep in measurement.
var failures:=0
var checks:=0
var seen:={}
var mix_frames:=0
var lead_near:=0
var peak_far:=0
var peak_triangles:=0
var peak_slots:=0
var max_loaded:=0
func verify(b:bool,what:String):
	checks+=1
	if not b:
		failures+=1
		if failures<=5:printerr(what)
func stats(values:Array)->Dictionary:
	if values.is_empty():return {}
	values.sort()
	var sum:=0.
	for value in values:sum+=value
	return {"samples":values.size(),"p50_ms":values[ceili(.5*values.size())-1]/1000.,"p95_ms":values[ceili(.95*values.size())-1]/1000.,"max_ms":values[-1]/1000.,"mean_ms":snappedf(sum/values.size()/1000.,.001)}
func inspect(studio):
	var stream=studio.stream
	var n=stream.counts()
	lead_near=maxi(lead_near,n.x)
	peak_far=maxi(peak_far,n.y)
	max_loaded=maxi(max_loaded,stream.active.size()+stream.pool.cache.size()+int(stream.pool.pending()))
	peak_slots=maxi(peak_slots,stream.states.size())
	if n.x>0 and n.y>0:mix_frames+=1
	verify(n.x+n.y==studio.host.get_child_count() and n.x+n.y<=stream.LIMIT,"model cap")
	verify(stream.last_admissions<=1 and stream.states.size()<=64 and stream.pool.cache.size()<=32,"churn")
	var tris:=0
	for i in stream.active:
		seen[i]=true
		var m=stream.active[i].node
		verify(m.is_inside_tree() and m.is_visible_in_tree() and m.position.is_finite(),"visibility")
		verify(m.get_meta("profile_id")==studio.rows[i].id and m.get_meta("lod")==stream.active[i].lod,"identity")
		tris+=m.get_meta("triangles")
	for node in stream.pool.cache.values():verify(not node.is_inside_tree(),"live cache")
	peak_triangles=maxi(peak_triangles,tris)
func _initialize():
	call_deferred("run")
func run():
	var studio=load("res://crowd/studio.tscn").instantiate()
	root.add_child(studio)
	studio.set_process(false)
	var stream=studio.stream
	print("Godot ",Engine.get_version_info().string," · ",DisplayServer.get_name()," · profiles ",studio.rows.size()," · proxy rows ",studio.proxy_count," · data load ms ",studio.loading_us*.001)
	verify(studio.rows.size()==(5000 if studio.imported else 5003),"unexpected catalogue")
	for prev in [0,1]:
		var cur:int=prev
		for i in 180:
			cur=stream.level(cur,9.6+.7*sin(.51*i))
			verify(cur==prev,"threshold flutter")
	verify(stream.level(0,10.5)==1 and stream.level(1,8.7)==0 and stream.level(-1,25.)==-1 and stream.level(1,25.)==1 and stream.level(1,26.01)==-1,"crossing")
	var timings:=[]
	var steady:=[]
	var loads:=[]
	var peak:=0
	var max_off:=0.
	for f in 1140:
		var t:=f/60.
		studio.set_camera(t)
		var prev:int=stream.pool.slices
		var start:=Time.get_ticks_usec()
		stream.advance(1./60.)
		var cost:=Time.get_ticks_usec()-start
		if f>=120:
			timings.append(cost)
			if prev==stream.pool.slices:steady.append(cost)
			else:loads.append(cost)
		if f%3==0:inspect(studio)
		peak=maxi(peak,OS.get_static_memory_usage())
		for state in stream.states.values():max_off=maxf(max_off,absf(state.progress))
		if f%60==0:await process_frame
	verify(stream.max_inspected<=48 and mix_frames>10 and stream.max_active>10,"relevance")
	verify(stream.max_restore_error<.0001 and stream.swaps>1 and stream.pool.hits>1,"reuse")
	verify(stream.total_steps>100 and stream.turns>0 and stream.far_steps>0 and stream.near_steps>0,"live animation")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--raw-stats="):
			var path=arg.trim_prefix("--raw-stats=")
			if not path.is_absolute_path() or FileAccess.file_exists(path):
				quit(2)
				return
			var file=FileAccess.open(path,FileAccess.WRITE)
			if not file:
				quit(2)
				return
			file.store_string(JSON.stringify({"unit":"microseconds","viewport":str(studio.camera.get_viewport().get_visible_rect().size),"stream":timings,"no_slice":steady,"with_slice":loads,"construction_including_warmup":stream.cold}))
			file.close()
	print("120 warmup ticks · fixed dt 1/60 s · CPU wall time for stream.advance, renderer excluded")
	print("All step calls ",JSON.stringify(stats(timings)))
	print("No builder slice ",JSON.stringify(stats(steady)))
	print("Step with any builder slice ",JSON.stringify(stats(loads)))
	print("Completed build work summed across slices, incl. startup ",JSON.stringify(stats(stream.cold)))
	print("Unique active IDs ",seen.size()," · simultaneous max ",stream.max_active," · near peak ",lead_near," · far peak ",peak_far," · mixed samples ",mix_frames," · max triangles ",peak_triangles)
	print("Max inspected/tick ",stream.max_inspected," · max loaded incl. detached and pending ",max_loaded," · max tracked states ",peak_slots," · peak Godot static bytes ",peak)
	print("Builds ",stream.pool.builds," · cache hits ",stream.pool.hits," · evictions ",stream.pool.evictions," · LOD swaps ",stream.swaps," · max phase error ",stream.max_restore_error," · turn count ",stream.turns," · max cell deviation m ",max_off)
	print("Near updates ",stream.near_steps," · far updates ",stream.far_steps)
	print("Builder slices ",stream.pool.slices," · sampled template hits ",stream.pool.template_hits," · cancelled jobs ",stream.pool.cancelled," · abandoned work us ",stream.pool.cancelled_work_us," · missing at end ",stream.missing)
	# Discontinuous camera travel and distant profile addressing.
	for focus in [48,418,802,1]:
		studio.camera.position.z=7.-focus*stream.GAP
		for t in 256:
			stream.advance(1./60.)
			inspect(studio)
			if stream.settled():break
		verify(stream.active.size()>0 and stream.settled(),"long jump settled")
	studio.free()
	verify(stream.pool.cache.is_empty() and stream.active.is_empty(),"cleanup")
	print("Including 4 jumps · unique IDs reached ",seen.size()," · tests ",checks," · failures ",failures)
	quit(1 if failures else 0)
