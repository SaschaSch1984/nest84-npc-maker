extends SceneTree
# Geometry-only check. Deliberately independent of planner routes.
const Sim=preload("res://life/sim.gd")
const Factory=preload("res://models/factory.gd")
const Native=preload("res://models/native.gd")
const EXPECTED=[.23,.41,.44,.43,.39,.31,.45,.54,.25,.35,.56,.46,.43,1.15]
const JOB=["study","chop","bake","harvest","chop","herd","track","teach","study","harvest"]
var rig_view
var max_station:float
var station_poses:=0
var checks:=0
var bad:=0
var points:=0
var poses:=0

func _initialize():call_deferred("run")

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		bad+=1
		if bad<10:printerr(what)

func bounds(verts:PackedVector3Array)->Vector4:
	var out=Vector4(0.,INF,-INF,0.)
	for v in verts:
		out.x=maxf(out.x,absf(v.x))
		out.y=minf(out.y,v.z)
		out.z=maxf(out.z,v.z)
		out.w=maxf(out.w,v.x*v.x+v.z*v.z)
	out.w=sqrt(out.w)
	points+=verts.size()
	return out

func sample(actor:Node3D,bone:int,seam:PackedInt32Array,bind:PackedVector3Array,span:Vector2i,joints:PackedInt32Array,weights:PackedFloat32Array)->Vector4:
	var mats=Native.matrices(actor)
	var posed:PackedVector3Array=mats[bone]*bind
	for point in seam:
		var k=4*point+1
		var idx=point-span.x
		posed[idx]=posed[idx].lerp(mats[joints[k]]*bind[idx],weights[k])
	return bounds(posed)

func measure(row:Dictionary,i:int,far:bool)->Vector4:
	var actor:Node3D=Factory.new().build_rig(row,far)
	root.add_child(actor)
	var sk:Skeleton3D=actor.get_node("Rig")
	var data=sk.get_node("Surface").mesh.surface_get_arrays(0)
	var ranges=actor.get_meta("joint_ranges")
	var key="Chest" if i<10 else "Body"
	var span:Vector2i=ranges[key]
	var bind:PackedVector3Array=data[Mesh.ARRAY_VERTEX].slice(span.x,span.y)
	var bone:=sk.find_bone(key)
	check(bone>=0 and not bind.is_empty(),"Missing torso")
	# Convert the two real skin influences, including the waist seam.
	var joints:PackedInt32Array=data[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
	var seam=PackedInt32Array()
	for j in range(span.x,span.y):
		var k=j*4
		check(joints[k]==bone and absf(weights[k]+weights[k+1]-1.)<.00005 and weights[k+2]==0. and weights[k+3]==0.,"Unexpected torso skin")
		if weights[k+1]>0.:seam.append(j)
	var p:AnimationPlayer=actor.get_node("AnimationPlayer")
	p.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var out=bounds(sk.transform*bind)
	for gait in (["idle","walk","run"] if i<10 else ["idle","walk","run","graze"]):
		p.play(gait)
		for j in 17:
			p.seek((j/16.)*p.current_animation_length,true)
			p.advance(0.)
			var v=sample(actor,bone,seam,bind,span,joints,weights)
			out=Vector4(maxf(out.x,v.x),minf(out.y,v.y),maxf(out.z,v.z),maxf(out.w,v.w))
			poses+=1
			if gait=="graze":max_station=maxf(max_station,v.w)
	check(out.is_finite() and out.w>0.1 and out.w<=EXPECTED[i],"Core exceeds bound at %d LOD %d"%[i,int(far)])
	# Stationary lean is reported separately so the scheduler can choose a margin.
	if i<10:
		for job in [JOB[i],"sleep"]:
			for frame in 49:
				# Sweep a full action, then vary idle phase at maximum forward lean.
				var work=frame/16. if frame<17 else .5
				var time=frame/5. if frame<17 else (frame-17)/32.*p.get_animation("idle").length
				var p0={"pos":Vector2.ZERO,"yaw":0.0,"moving":false,"action":job,"work":work,"turn":0.}
				rig_view.pose(actor,i,p0,"",time)
				var v=sample(actor,bone,seam,bind,span,joints,weights)
				max_station=maxf(max_station,v.w)
				station_poses+=1
	check(max_station>0.1 and max_station<=EXPECTED[i],"Station exceeds bound at %d LOD %d"%[i,int(far)])
	actor.free()
	return out

func run():
	var sim=Sim.new()
	sim.setup(root)
	var host=Node3D.new()
	root.add_child(host)
	var camera=Camera3D.new()
	host.add_child(camera)
	rig_view=preload("res://life/view.gd").new(host,camera)
	check(sim.rows.size()==14,"Roster changed")
	print("metres · ID | near radius | far radius | half width | z min | z max | reference | station")
	for i in 14:
		max_station=0.
		var r=sim.rows[i]
		var a=measure(r,i,false)
		var b=measure(r,i,true)
		print("%s %.5f %.5f %.5f %.5f %.5f %.3f %.5f"%[r.id,a.w,b.w,maxf(a.x,b.x),minf(a.y,b.y),maxf(a.z,b.z),EXPECTED[i],max_station])
	rig_view.close()
	host.free()
	sim.close()
	print("Core poses ",poses," · station poses ",station_poses," · point samples ",points," · checks ",checks," · failures ",bad)
	quit(int(bad>0))
