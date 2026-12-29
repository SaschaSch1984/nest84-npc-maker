extends SceneTree
# Contact and handover proof on real native skeletons, both detail levels.
const Factory=preload("res://models/factory.gd")
const Generator=preload("res://core/generator.gd")
const Controller=preload("res://motion/controller.gd")
var failures:=0
var builds:=0
var direct:=0
var probes:=0
var anchored:=0
var max_stance:=0.
var max_direct:=0.
var max_sink:=0.
var max_pose_error:=0.
var max_lod_error:=0.
var max_step:=0.
var max_travel_error:=0.
var max_final:=0.
var min_sole:=0.
var transfers:=0
var max_offset:=0.
var sole_sections:={}
var min_raw_sole:=0.
var hull_tests:=0

# Shoes and hooves have rigid skin weights on each foot. Compute each actual
# sole and upper outline from the native vertices in its YZ plane. As rotation
# is about X, this hull gives exactly the lowest transformed foot vertex.
func collect_skinned_points(actor:Node3D)->void:
	var sk:Skeleton3D=actor.get_node("Rig")
	var part:MeshInstance3D=sk.get_node("Surface")
	var ranges:Dictionary=actor.get_meta("joint_ranges")
	var m:Dictionary=actor.get_meta("motion_v2")
	var mesh:=part.mesh.surface_get_arrays(0)
	var joints:PackedInt32Array=mesh[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=mesh[Mesh.ARRAY_WEIGHTS]
	var verts:PackedVector3Array=mesh[Mesh.ARRAY_VERTEX]
	var sections:={}
	for suffix in m.names:
		var name:="Foot"+str(suffix)
		var j:=sk.find_bone(name)
		var span:Vector2i=ranges[name]
		var points:=PackedVector2Array()
		for k in range(span.x,span.y):
			verify(joints[k*4]==j and weights[k*4]>.9999,"rigid boot")
			var v:Vector3=part.skin.get_bind_pose(j)*verts[k]
			points.append(Vector2(v.y,v.z))
		sections[j]=Geometry2D.convex_hull(points)
	sole_sections[sk.get_instance_id()]=sections
func panel_min(sk:Skeleton3D,j:int)->float:
	var xform:=sk.transform*sk.get_bone_global_pose(j)
	var points:PackedVector2Array=sole_sections[sk.get_instance_id()][j]
	var low:=INF
	hull_tests+=1
	for v in points:
		low=minf(low,xform.origin.y+xform.basis.y.y*v.x+xform.basis.z.y*v.y)
	return low

func verify(ok:bool,what:String)->void:
	if ok:return
	if failures<10:printerr(what)
	failures+=1

func anchor(sk:Skeleton3D,id:int,sole:float)->Vector3:
	return sk.transform*sk.get_bone_global_pose(id)*Vector3(0,-sole,0)

func clip_probe(actor:Node3D)->void:
	var sk:Skeleton3D=actor.get_node("Rig")
	var p:AnimationPlayer=actor.get_node("AnimationPlayer")
	p.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var m:Dictionary=actor.get_meta("motion_v2")
	for gait in ["idle","walk","run","graze"]:
		if gait=="graze" and m.person:continue
		p.play(gait)
		var clip:=p.get_animation(gait)
		var cache:={}
		var stride:float=actor.get_meta("run_stride_m" if gait=="run" else "stride_m") if gait in ["walk","run"] else 0.
		for track in clip.get_track_count():
			var first=clip.track_get_key_value(track,0)
			verify(first.is_equal_approx(clip.track_get_key_value(track,clip.track_get_key_count(track)-1)),"loop seam")
		for tick in 193:
			var q:=tick/192.
			p.seek(q*clip.length,true)
			p.advance(0.)
			sk.force_update_all_bone_transforms()
			for i in m.names.size():
				var j:=sk.find_bone("Foot"+m.names[i])
				var a:=anchor(sk,j,m.sole)+Vector3.BACK*stride*q
				direct+=1
				max_sink=maxf(max_sink,-a.y)
				min_raw_sole=minf(min_raw_sole,panel_min(sk,j))
				var fixed:bool=stride==0. or fposmod(q+m[gait+"_offset"][i],1.)<=m[gait+"_duty"]
				if fixed:
					if not cache.has(i):cache[i]=a
					max_direct=maxf(max_direct,a.distance_to(cache[i]))
				else:cache.erase(i)
	p.stop()
	sk.reset_bone_poses()

func pose(actor:Node3D)->Array[Transform3D]:
	var sk:Skeleton3D=actor.get_node("Rig")
	sk.force_update_all_bone_transforms()
	var result:Array[Transform3D]=[]
	for i in sk.get_bone_count():result.append(sk.get_bone_global_pose(i))
	return result

func transition(pair:Array,far:int,scenario:int)->void:
	var actor:Node3D=pair[far]
	var ctrl:=Controller.new()
	verify(ctrl.bind(actor),"bind")
	verify(not ctrl.set_gait("missing"),"unknown clip")
	var m:Dictionary=actor.get_meta("motion_v2")
	var sk:Skeleton3D=actor.get_node("Rig")
	var legs:=[]
	var sole:float=m.sole
	for suffix in m.names:legs.append(sk.find_bone("Foot"+suffix))
	var world:=0.
	var fixed:={}
	var previous:=pose(actor)
	var dt:float=[1./60.,1./50.,1./80.][scenario]
	var itinerary:=[]
	if scenario==0:
		itinerary=[["idle",.24],["walk",1.98],["run",2.3],["walk",1.29],["idle",2.7]]
	elif scenario==1:
		itinerary=[["run",1.3],["idle",.31],["walk",.65],["run",.59],["idle",2.62]]
	else:
		itinerary=[["graze" if not m.person else "idle",2.37],["run",1.94],["walk",.31],["idle",2.25]]
	for entry in itinerary:
		verify(ctrl.set_gait(entry[0]),"set_gait")
		for step in roundi(entry[1]/dt):
			if step==9:
				var memory:=ctrl.capture()
				var before:=pose(actor)
				far=1-far
				actor=pair[far]
				sk=actor.get_node("Rig")
				verify(ctrl.bind(actor) and ctrl.restore(memory),"restore")
				var after:=pose(actor)
				for k in before.size():
					max_lod_error=maxf(max_lod_error,before[k].origin.distance_to(after[k].origin))
					for c in 3:max_lod_error=maxf(max_lod_error,before[k].basis[c].distance_to(after[k].basis[c]))
				transfers+=1
			var dz:=ctrl.step(dt)
			verify(is_finite(dz) and dz>=0.,"distance")
			world+=dz
			var now:=pose(actor)
			for k in now.size():
				var diff:Basis=previous[k].basis.transposed()*now[k].basis
				var angle:=rad_to_deg(absf(diff.get_rotation_quaternion().get_angle()))
				if angle>180.:angle=360.-angle
				if angle>max_step:max_step=angle
			previous=now
			for i in legs.size():
				var j:int=legs[i]
				var a:=anchor(sk,j,sole)+Vector3.BACK*world
				probes+=1
				var point:Vector3=sk.get_bone_global_rest(j).origin+Vector3(0,ctrl.targets[i].y,ctrl.targets[i].x)
				max_pose_error=maxf(max_pose_error,(sk.get_bone_global_pose(j).origin-point).length())
				max_offset=maxf(max_offset,absf(ctrl.targets[i].x))
				min_sole=minf(min_sole,panel_min(sk,j))
				if ctrl.grounded[i]:
					anchored+=1
					if not fixed.has(i):fixed[i]=a
					max_stance=maxf(max_stance,fixed[i].distance_to(a))
				else:fixed.erase(i)
			if step==0:verify(ctrl.get_phase()>=0. and ctrl.get_phase()<1.,"phase")
	for i in legs.size():
		var final:=sk.get_bone_global_pose(legs[i])
		max_final=maxf(max_final,final.origin.distance_to(sk.get_bone_global_rest(legs[i]).origin))
	verify(ctrl.step(0.)==0. and ctrl.step(-1.)==0. and ctrl.step(NAN)==0.,"pause")

func _initialize()->void:
	call_deferred("run")
func run()->void:
	var f=Factory.new()
	var g=Generator.new()
	var heritage=preload("res://core/heritage.gd")
	for mode in ["human","sylvan","ox","sheep","deer"]+heritage.FORMS:
		var kind:String=heritage.family(mode) if mode in heritage.FORMS else mode
		var cfg:Dictionary
		for i in 3:
			var r:Dictionary=g.generate(1,i+141)[0] if kind in ["human","sylvan"] else g.animal(kind,i,45)
			r.species=kind
			if mode in heritage.FORMS:
				r.lineage=mode
				r.aspect=i
				r.climate=heritage.CLIMATES[i+1]
			r.age=[1,41,81][i] if kind in ["human","sylvan"] else [0,5,15][i]
			r.height=[.85,1.,1.15][i]
			r.body=[1.2,1.,.8][i]
			g.sync_role(r)
			var pair:=[]
			for far in [false,true]:
				var actor=f.build_rig(r,far)
				root.add_child(actor)
				pair.append(actor)
				collect_skinned_points(actor)
				clip_probe(actor)
				cfg=actor.get_meta("motion_v2")
				builds+=1
			for gait in ["walk","run"]:
				var ctrl:=Controller.new()
				verify(ctrl.bind(pair[0]) and ctrl.set_gait(gait),"cold")
				ctrl.restore_phase(.437)
				var distance:=0.
				var cycle:float=ctrl.player.get_animation(gait).length
				for tick in 72:distance+=ctrl.step(cycle/72.)
				max_travel_error=maxf(max_travel_error,absf(distance-pair[0].get_meta("stride_m" if gait=="walk" else "run_stride_m")))
			for scenario in 3:transition(pair,scenario%2,scenario)
			for actor in pair:actor.free()
		print(mode," · ",cfg.style," · run duty ",cfg.run_duty," · offsets ",cfg.run_offset)
	print("Native builds ",builds," · raw clip foot samples ",direct," · transition foot samples ",probes," (locked ",anchored,") · LOD changes ",transfers)
	print("Raw stance drift mm ",max_direct*1000," · raw anchor sink mm ",max_sink*1000)
	print("Controlled stance drift mm ",max_stance*1000," · sole min mm ",min_sole*1000," · ankle target error mm ",max_pose_error*1000)
	print("Stride error mm ",max_travel_error*1000," · final residual mm ",max_final*1000," · LOD matrix diff ",max_lod_error," · largest joint frame change ° ",max_step," · offset m ",max_offset)
	print("Actual foot mesh sections ",hull_tests," · raw min mm ",1000*min_raw_sole)
	verify(max_offset<.385,"reach")
	verify(max_direct<.002 and max_sink<.001 and min_raw_sole>-.001,"raw")
	verify(max_stance<.0005 and min_sole>-.0002 and max_pose_error<.0005,"locks")
	verify(max_travel_error<.0001 and max_final<.0001 and max_lod_error<.0005,"rest")
	verify(max_step<29.,"step")
	print("Failures ",failures)
	quit(1 if failures>0 else 0)
