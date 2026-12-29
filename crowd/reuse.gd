extends SceneTree
# Same camera, same LOD, same actor IDs. Compare first admission with repeat visits.
func _initialize():call_deferred("go")
func go():
	var scene=load("res://crowd/studio.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	var stream=scene.stream
	var seen:={}
	var costs:=[]
	var ok:=true
	for trial in 4:
		var times:=[]
		var count:=0
		for i in 1024:
			var begin:=Time.get_ticks_usec()
			stream.refresh()
			var micros:=Time.get_ticks_usec()-begin
			times.append(micros)
			count+=stream.last_admissions
			if stream.settled():break
		times.sort()
		if count==0 or not stream.settled():
			quit(2)
			return
		costs.append(times)
		print("Visit ",trial+1," · admissions ",count," · ticks ",times.size()," · refresh p50/p95/peak ms ",times[ceili(.5*times.size())-1]*.001," / ",times[ceili(.95*times.size())-1]*.001," / ",times.back()*.001," · cumulative builds/hits ",stream.pool.builds," / ",stream.pool.hits)
		for j in stream.active:
			var entry=stream.active[j]
			var key=entry.node.get_meta("pool_key")
			var handle=entry.node.get_instance_id()
			if trial==0:seen[key]=handle
			elif seen.get(key,-1)!=handle:ok=false
		scene.camera.rotation.y+=PI
		stream.refresh()
		ok=ok and stream.active.size()==0 and stream.pool.cache.size()==count
		scene.set_camera(0.)
		await process_frame
	ok=ok and stream.pool.builds==seen.size() and stream.pool.hits==seen.size()*3
	scene.free()
	print("Same instance IDs after leave and return · ",ok)
	quit(0 if ok else 1)
