extends SceneTree
# Keep the rest of each design fixed when comparing appearance dials.
const H=preload("res://core/heritage.gd")
const Native=preload("res://models/native.gd")
var fac=preload("res://models/factory.gd").new()
var failures:=0
var checks:=0
func check(ok:bool,what:String):
	checks+=1
	if not ok:
		if failures<8:printerr(what)
		failures+=1
func _initialize():call_deferred("run")
func signature(mesh:Array)->String:
	var h:=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_COLOR,Mesh.ARRAY_INDEX]:
		h.update(mesh[k].to_byte_array())
	return h.finish().hex_encode()
func run():
	var rows=JSON.parse_string(FileAccess.get_file_as_string("res://tests/muster.json"))
	var count:=0
	var pts:=0
	var mind:=0.
	var hi:=[0,0]
	var lo:=[999999,999999]
	var unique:=[{},{}]
	var shape_keys:={}
	var ref_rig:=[]
	for code in H.FORMS:
		var row=rows[9+H.FORMS.find(code)].duplicate(true)
		for aspect in 3:
			for climate in H.CLIMATES:
				row.aspect=aspect
				row.climate=climate
				check(H.valid(row),"Design token")
				var near_tri:=0
				for i in 2:
					var a=fac.build_rig(row,i==1)
					root.add_child(a)
					check(a.get_meta("lineage")==code and a.get_meta("aspect")==aspect,"Variant")
					var sk=a.get_node("Rig")
					var rig:=[]
					for j in sk.get_bone_count():rig.append([sk.get_bone_name(j),sk.get_bone_parent(j)])
					if not ref_rig:ref_rig=rig
					check(sk.get_bone_count()==15 and ref_rig==rig,"Bone map")
					var n:int=a.get_meta("triangles")
					if i==0:near_tri=n
					else:check(n<near_tri/3.,"Far detail")
					hi[i]=maxi(hi[i],n)
					lo[i]=mini(lo[i],n)
					var mesh=sk.get_node("Surface").mesh.surface_get_arrays(0)
					var tag:=signature(mesh)
					check(not unique[i].has(tag),"Repeated appearance "+code+" "+str(aspect)+" "+climate+" "+str(i))
					unique[i][tag]=true
					if i==0 and aspect==0 and climate=="temperate":
						var points:PackedVector3Array=mesh[Mesh.ARRAY_VERTEX]
						shape_keys[hash(points)]=true
					var p=a.get_node("AnimationPlayer")
					for name in ["idle","walk","run"]:
						p.play(name)
						p.seek(.42,true)
						p.advance(0)
						var sampled=Native.sample(a,true)
						for point in sampled[Mesh.ARRAY_VERTEX]:
							if not point.is_finite():check(false,"Bad point")
							mind=minf(mind,point.y)
							pts+=1
						for normal in sampled[Mesh.ARRAY_NORMAL]:
							if not normal.is_finite():check(false,"Bad normal")
					a.free()
					count+=1
		await process_frame
	# All controls but lineage itself held fixed.
	var silhouettes:=[{},{}]
	for code in H.FORMS:
		for i in 2:
			var row=rows[0].duplicate(true)
			row.species=H.family(code)
			row.lineage=code
			row.aspect=0
			var actor=fac.build_rig(row,i==1)
			var mesh=actor.get_node("Rig/Surface").mesh.surface_get_arrays(0)
			silhouettes[i][hash(mesh[Mesh.ARRAY_VERTEX])]=true
			actor.free()
	for i in 2:check(silhouettes[i].size()==7,"Lineage must affect actual geometry")
	check(shape_keys.size()==7 and count==168 and mind>-.001,"Matrix")
	print("Shape matrix ",count," + 14 fixed-design comparisons · unique vertex arrays at fixed design near/far ",silhouettes[0].size(),"/",silhouettes[1].size())
	print("Vertex/colour/index signatures ",unique[0].size()," / ",unique[1].size()," · pose points ",pts,", minimum y m ",mind,", triangles ",lo," to ",hi)
	print("Checks ",checks," · failures ",failures)
	quit(1 if failures>0 else 0)
