extends SceneTree
# Contact audit on the actual yard routes, not an isolated animation clip.
const Sim=preload("res://life/sim.gd")
const View=preload("res://life/view.gd")
const RATE=60
var failures:=0
var old_roots:={}
var old_feet:={}
var sections:={}
var stable:=[0,0]
var walkers:={}
var groups:={}
var max_speed:=0.
var min_sole:=0.
var stable_sole:=0.
var low_at:=""
var poses:=0

func check(ok:bool,label:String):
	if ok:return
	if failures<8:printerr(label)
	failures+=1

# Same rigid foot-section measurement as motion/check.gd. Yaw does not
# affect height, and this rig bends legs in their local YZ plane.
func foot_sections(actor:Node3D,sk:Skeleton3D,m:Dictionary)->Array:
	var key:=sk.get_instance_id()
	if sections.has(key):return sections[key]
	var surface:MeshInstance3D=sk.get_node("Surface")
	var mesh:=surface.mesh.surface_get_arrays(0)
	var joints:PackedInt32Array=mesh[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=mesh[Mesh.ARRAY_WEIGHTS]
	var verts:PackedVector3Array=mesh[Mesh.ARRAY_VERTEX]
	var parts:=[]
	for name in m.names:
		var j:=sk.find_bone("Foot"+name)
		var span:Vector2i=actor.get_meta("joint_ranges")["Foot"+name]
		var yz:=PackedVector2Array()
		for k in range(span.x,span.y):
			check(joints[k*4]==j and weights[k*4]>.9999,"Rigid foot skin")
			var v:Vector3=surface.skin.get_bind_pose(j)*verts[k]
			yz.append(Vector2(v.y,v.z))
		parts.append([j,Geometry2D.convex_hull(yz)])
	sections[key]=parts
	return parts

func segment(a:Dictionary,t:float,p:Dictionary,dyaw:float)->String:
	if p.moving:
		if p.weight>=.99999 and dyaw<.00001:return "walk"
		if a.route.size()>1 and absf(t-a.route[0].end)<=10.:return "corner"
		if a.from==0 and t<10.:return "launch"
		return "blend"
	if dyaw>.00001:return "turn"
	return "still"

# Measure each contiguous stance against its first observed anchor. Include
# single-frame movement across segment boundaries in the destination bucket.
func foot(key:String,frame:int,kind:String,anchor:Vector3,grounded:bool):
	if not grounded:
		old_feet.erase(key)
		return
	if not groups.has(kind):groups[kind]={"samples":0,"pairs":0,"drift":0.,"step":0.,"y":0.,"peak":"","stance":""}
	var g=groups[kind]
	g.samples+=1
	g.y=maxf(g.y,absf(anchor.y))
	var origin=anchor
	if old_feet.has(key):
		var prev=old_feet[key]
		if prev.frame==frame-1:
			if prev.kind==kind:
				origin=prev.origin
				g.pairs+=1
			var step:float=prev.anchor.distance_to(anchor)
			if step>g.step:
				g.step=step
				g.peak="%s frame %d %s -> %s"%[key,frame,prev.kind,kind]
	if origin.distance_to(anchor)>g.drift:
		g.drift=origin.distance_to(anchor)
		g.stance="%s frame %d"%[key,frame]
	old_feet[key]={"frame":frame,"kind":kind,"anchor":anchor,"origin":origin}

func measure(sim,view,frame:int,partial:float):
	for i in sim.rows.size():
		var id:String=sim.rows[i].id
		var p:Dictionary=sim.sample(id,partial)
		var prev:Dictionary=old_roots.get(id,p)
		var step:float=prev.pos.distance_to(p.pos)
		var dyaw:=absf(angle_difference(prev.yaw,p.yaw))
		old_roots[id]=p
		max_speed=maxf(max_speed,step*RATE)
		check(step*RATE<=1.44 and absf(p.distance-prev.distance-step)<.0001,"Path discontinuity "+id)
		if not view.active.has(i):continue
		var actor:Node3D=view.active[i]
		var lod:int=actor.get_meta("lod")
		check(actor.global_position.distance_to(Vector3(p.pos.x,0.,p.pos.y))<.0001,"Root and model disagree")
		var m:Dictionary=actor.get_meta("motion_v2")
		var sk:Skeleton3D=actor.get_node("Rig")
		sk.force_update_all_bone_transforms()
		var kind:=segment(sim.actors[id],sim.tick+partial,p,dyaw)
		var sections_here:=foot_sections(actor,sk,m)
		for n in m.names.size():
			var j:int=sections_here[n][0]
			var xform:=sk.global_transform*sk.get_bone_global_pose(j)
			var anchor:Vector3=xform*Vector3(0,-m.sole,0)
			for yz in sections_here[n][1]:
				var height:float=xform.origin.y+xform.basis.y.y*yz.x+xform.basis.z.y*yz.y
				if kind in ["walk","still"]:stable_sole=minf(stable_sole,height)
				if height<min_sole:
					min_sole=height
					low_at="%s/%s frame %d %s"%[id,m.names[n],frame,kind]
			var grounded:bool=anchor.y<=.001
			if grounded and kind=="walk":
				stable[lod]+=1
				walkers[id]=true
			foot(id+"/"+m.names[n],frame,kind,anchor,grounded)
			poses+=1

func _initialize():
	call_deferred("run")

func run():
	var host=Node3D.new()
	root.add_child(host)
	var camera=Camera3D.new()
	host.add_child(camera)
	camera.fov=65.
	camera.position=Vector3(0,7,13.3)
	camera.look_at(Vector3.ZERO)
	var sim=Sim.new()
	sim.setup(host)
	var view=View.new(host,camera)
	# Fixed work units keep the visible sample count independent of CPU load.
	view.unit_limit=32
	# Complete the initial builds while the simulated clock is paused.
	for k in 200:
		view.sync(sim)
		if view.building==0:break
	check(view.near>0 and view.far>0,"Initial LOD coverage")
	var begin:=0
	var unseen:=0
	var duration=170 if OS.get_cmdline_user_args().has("--long") else 22
	for frame in RATE*duration:
		if sim.tick==360 and frame%2==0:sim.choose("farming")
		if frame==RATE*11:
			begin=sim.actions
			camera.position=Vector3(0,7,55)
		if frame==RATE*17:
			unseen=sim.actions-begin
			camera.position=Vector3(0,7,-13.3)
			camera.look_at(Vector3.ZERO)
		var partial:float=(frame%2)*.5
		view.sync(sim,partial)
		if frame>=RATE*11 and frame<RATE*17:check(view.active.is_empty(),"Models active offscreen")
		measure(sim,view,frame,partial)
		if frame%2==1:sim.advance()
	check(unseen>0 and view.near>0 and view.far>0,"Missing offscreen receipts or failed reactivation")
	check(stable.min()>0 and walkers.size()==sim.rows.size(),"Walking coverage")
	# Test support samples by observed height, including pivots and transitions.
	# The sampled ankle marker is no more than 1 mm above the floor.
	check(stable_sole>-.002,"Steady sole penetration")
	if min_sole<-.002:print("LIMIT · transient foot penetration exceeds 2 mm")
	check(groups.has_all(["walk","turn","blend","corner","still"]),"Motion cases")
	if groups.has("walk"):check(groups.walk.drift<.003 and groups.walk.y<.002,"Steady contact")
	print("Yard 60 Hz samples · feet ",poses," · stable near/far ",stable," · walkers ",walkers.size()," · unseen receipts ",unseen," · switches ",view.switches)
	print("Peak root m/s %.5f · steady lowest sole mm %.4f · all phases mm %.4f (%s)"%[max_speed,stable_sole*1000.,min_sole*1000.,low_at])
	for key in groups:
		check(groups[key].drift<.003,"Support drift "+key)
		var g=groups[key]
		print("%s · grounded samples %d · same-state pairs %d · stance drift %.3f mm (%s) · adjacent peak %.3f mm (%s) · max |y| %.3f mm"%[key,g.samples,g.pairs,g.drift*1000.,g.stance,g.step*1000.,g.peak,g.y*1000.])
	view.close()
	sim.close()
	host.free()
	print("Contact failures ",failures)
	quit(1 if failures else 0)
