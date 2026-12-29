extends RefCounted
# Optional view over a pure simulation. Nothing here issues intents or receipts.
const Pool=preload("res://crowd/pool.gd")
var pool=Pool.new()
var host:Node3D
var cam:Camera3D
var active:Dictionary={}
var want:Dictionary={}
var props:Dictionary={}
var bundles:Dictionary={}
var samples:Dictionary={}
var near:=0
var far:=0
var building:=0
var last_us:=0
var last_pose_us:=0
var slice_us:=1900
var unit_limit:=0
var switches:=0
var requests:=0
var poses:=0

func _init(parent:Node3D,camera:Camera3D):
	host=parent
	cam=camera
	for kind in ["grain","wood"]:
		var art=preload("res://life/village.gd").new()
		art.rng.seed=481
		art.mat.vertex_color_use_as_albedo=true
		art.mat.vertex_color_is_srgb=true
		var tmp=Node3D.new()
		for j in 3:
			var p=Vector3(0,.098 if j==2 else .0,.055 if j==0 else (-.055 if j==1 else 0.))
			var size=.061 if kind=="wood" else .069
			art.bud(p,Vector3(.32,size,size),Color("935530") if kind=="wood" else Color("ffc055"),9)
		for s in [-.12,.12]:
			art.bud(Vector3(s,.036,0.),Vector3(.032,.15,.13),Color("654122"),8)
		art.batch(tmp,"Bundle")
		bundles[kind]=tmp.get_child(0).mesh
		tmp.free()

func _detail(i:int,point:Vector3)->int:
	var loc=cam.to_local(point+Vector3.UP*.82)
	var h=-loc.z*tan(deg_to_rad(cam.fov*.5))
	var margin:float=1.18 if active.has(i) else .83
	if loc.z>=-.05 or absf(loc.x)>h*1.6+margin or absf(loc.y)>h+margin:return -1
	var d=loc.length()
	if d>(27. if active.has(i) else 25.):return -1
	var previous:int=active[i].get_meta("lod") if active.has(i) else -1
	if pool.pending() and pool.job.row_index==i:previous=pool.job.lod
	return 0 if d<(18.5 if previous==0 else (16.5 if previous==1 else 17.5)) else 1

func _release(i:int):
	var old=active[i]
	if props.has(i):
		props[i].free()
		props.erase(i)
	pool.store(old)
	active.erase(i)

func sync(sim,partial:=0.0):
	pool.reset_step()
	want.clear()
	samples.clear()
	var candidates=[]
	for i in sim.rows.size():
		var p=sim.sample(sim.rows[i].id,partial)
		var lod=_detail(i,Vector3(p.pos.x,0.,p.pos.y))
		if lod==-1:
			if active.has(i):_release(i)
			continue
		want[i]=lod
		samples[i]=p
		if not active.has(i):candidates.push_front(i)
		elif active[i].get_meta("lod")!=lod:candidates.append(i)
	building=candidates.size()
	var k=pool.next_index(want)
	if k<0 and building>0:k=candidates[0]
	if k>=0:
		requests+=1
		var actor=pool.acquire(sim.rows[k],want[k],k,slice_us,unit_limit)
		if actor!=null:
			if active.has(k):
				switches+=1
				_release(k)
			active[k]=actor
			host.add_child(actor)
			actor.get_node("AnimationPlayer").callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			building-=1
	last_us=pool.last_slice_us
	var ts=Time.get_ticks_usec()
	near=0
	far=0
	for i in active:
		var actor=active[i]
		if actor.get_meta("lod")==0:near+=1
		else:far+=1
		pose(actor,i,samples[i],sim.ledger.cargo[sim.rows[i].id],(sim.tick+partial)/sim.HZ)
		poses+=1
	last_pose_us=Time.get_ticks_usec()-ts

func _bend(sk:Skeleton3D,bone:String,pitch:float,yaw:=0.,roll:=0.):
	var j=sk.find_bone(bone)
	if j>=0:sk.set_bone_pose_rotation(j,sk.get_bone_pose_rotation(j)*Quaternion.from_euler(Vector3(pitch,yaw,roll)))

func pose(actor:Node3D,i:int,p:Dictionary,cargo:String,time:float):
	actor.position=Vector3(p.pos.x,0,p.pos.y)
	actor.rotation.y=p.yaw
	var anim:AnimationPlayer=actor.get_node("AnimationPlayer")
	var sk:Skeleton3D=actor.get_node("Rig")
	sk.reset_bone_poses()
	var rest="graze" if i>=10 and p.action=="graze" and not p.get("waiting",false) else "idle"
	var clip="walk" if p.moving else rest
	if anim.current_animation!=clip:anim.play(clip)
	var stride:float=actor.get_meta("stride_m")
	var phase=fposmod(p.along/stride+.29,1.) if p.moving else fposmod((time+i*.213)/anim.current_animation_length,1.)
	anim.seek(phase*anim.current_animation_length,true)
	if p.moving and p.weight<.99999:
		# Ease toward the same idle pose on both sides of each travel leg.
		var old=sk.get_bone_count()
		var saved=[]
		for j in old:saved.append([sk.get_bone_pose_rotation(j),sk.get_bone_pose_position(j)])
		sk.reset_bone_poses()
		anim.play("idle")
		anim.seek(fposmod(time+i*.213,anim.current_animation_length),true)
		for j in old:
			sk.set_bone_pose_rotation(j,sk.get_bone_pose_rotation(j).slerp(saved[j][0],p.weight))
			sk.set_bone_pose_position(j,sk.get_bone_pose_position(j).lerp(saved[j][1],p.weight))
	if p.moving:_place_feet(actor,sk,p,stride)
	elif p.turn>0. and p.turn<1. and absf(p.arc)>.001:_pivot(actor,sk,p)
	if i>=10:return
	var w=smoothstep(.0,.13,minf(p.work,1.-p.work))
	var reach=(.5-.5*cos(TAU*p.work*3.))*w
	if cargo!="":
		var hands=[]
		for side in ["R","L"]:
			var sign_x=-1. if side=="R" else 1.
			sk.set_bone_pose_rotation(sk.find_bone("Upper"+side),Quaternion.from_euler(Vector3(-.25,-.11*sign_x,-.18*sign_x)))
			sk.set_bone_pose_rotation(sk.find_bone("Lower"+side),Quaternion.from_euler(Vector3(-1.16,-.31*sign_x,-.23*sign_x)))
			var anchor=sk.transform*sk.get_bone_global_pose(sk.find_bone("Hand"+side))
			hands.append(anchor*Vector3(0.,-.052,.016))
		if not props.has(i):
			var parcel=MeshInstance3D.new()
			parcel.mesh=bundles[cargo]
			actor.add_child(parcel)
			props[i]=parcel
		var axis:Vector3=hands[1]-hands[0]
		var side=axis.normalized()
		var forward=side.cross(Vector3.UP).normalized()
		var up=forward.cross(side)
		var rot=Basis(side*clampf(axis.length()/.365,.8,1.56),up,forward)
		props[i].transform=Transform3D(rot,(hands[0]+hands[1])*.5+.071*up)
	elif props.has(i):
		props[i].free()
		props.erase(i)
	if w==0.:return
	match p.action:
		"harvest","bake","track":
			_bend(sk,"Chest",.23*w+.55*reach)
			_bend(sk,"UpperR",-.54*reach)
			_bend(sk,"LowerL",-.78*w)
		"chop":
			_bend(sk,"Chest",.45*reach)
			_bend(sk,"UpperR",-1.73*w+1.3*reach)
			_bend(sk,"LowerR",-.53*w)
		"sleep","rest":
			_bend(sk,"Head",.52*w,.14*w)
			_bend(sk,"Chest",.2*w)
		"eat","drink":
			_bend(sk,"UpperR",-.8*reach)
			_bend(sk,"LowerR",-1.48*reach)
			_bend(sk,"Head",.23*w)
		"study","apprentice":
			_bend(sk,"Head",w*.27+.15*reach)
			_bend(sk,"LowerL",-.98*w)
			_bend(sk,"LowerR",-.6*w-.55*reach)
		"herd","teach","visit":
			_bend(sk,"Head",.03,.44*(reach-.5*w))
			_bend(sk,"UpperL",-.75*w,.0,.95*w)
			_bend(sk,"LowerL",-1.15*w,.33*reach)

func close():
	for i in active.keys():_release(i)
	pool.clear()

const Gaits=preload("res://motion/gaits.gd")
# Consecutive stance centres along this finite leg, in actual metres. Truncate
# the first/last step at the station instead of blending a planted shoe sideways.
static func step_target(x:float,length_m:float,s:float,offset:float,lift:float,pitch:float)->Vector3:
	var a=(floorf(x/s+offset)-offset)*s
	var b=a+s
	if b<.255*s:b+=s
	if a>length_m-.255*s:a-=s
	if a<.255*s:a=0.
	if b>length_m-.255*s:b=length_m
	var span=b-a
	if span<.00001:return Vector3.ZERO
	var short_step=clampf(span/s,0.,1.)
	var window=minf(s*.283,span*.33)
	var t0=a+(window*smoothstep(.57,1.,short_step) if a==0. else window)
	var t1=b-(window*smoothstep(.57,1.,short_step) if b==length_m else window)
	var u=clampf((x-t0)/maxf(.0001,t1-t0),0.,1.)
	var h=pow(maxf(0.,sin(PI*u)),1.64)*minf(1.,short_step*1.35)
	return Vector3(lerpf(a,b,smoothstep(0.,1.,u))-x,lift*h,pitch*h*cos(PI*u))

func _place_feet(actor:Node3D,sk:Skeleton3D,p:Dictionary,stride:float):
	var m=actor.get_meta("motion_v2")
	var targets=[]
	var root=sk.get_bone_pose_position(0)
	for n in m.names.size():
		var foot=step_target(p.along,p.length,stride,m.walk_offset[n],m.walk_lift,m.walk_roll)
		foot.x/=m.scale_z
		targets.append(foot)
		var reach=sqrt(maxf(.00001,pow(m.a+m.b-.00001,2)-foot.x*foot.x))
		root.y=minf(root.y,reach+m.sole+foot.y)
	sk.set_bone_pose_position(0,root)
	for n in m.names.size():
		var tag=m.names[n]
		var tip=targets[n]
		var v=Gaits.angles(tip.x,root.y-m.sole-tip.y,m.a,m.b,-1. if tag.begins_with("Fore") else 1.,tip.z)
		for j in 3:
			sk.set_bone_pose_rotation(sk.find_bone(["Thigh","Shin","Foot"][j]+tag),Quaternion(Vector3.RIGHT,v[j]))

# Two alternating supports pivot about a fixed point. Quadrupeds exchange
# diagonal pairs, with shorter sweeps to respect their longer shoulder radius.
func _pivot(actor:Node3D,sk:Skeleton3D,p:Dictionary):
	var m=actor.get_meta("motion_v2")
	var root=sk.get_bone_pose_position(0)
	var turns=ceili(absf(p.arc)/(1.46 if m.person else .59))
	var k=p.turn*turns
	var parts=[]
	for n in m.names.size():
		var second=n==1 or n==2
		var tag=m.names[n]
		var j=sk.find_bone("Thigh"+tag)
		var at=sk.get_bone_pose_position(j)
		var u=clampf((fposmod(k,1.)-(.5 if second else 0.))*2.,0.,1.)
		var t=(floorf(k)+smoothstep(0.,1.,u))/turns
		var offset=p.arc*(smoothstep(0.,1.,t)-smoothstep(0.,1.,p.turn))
		var shift=(sk.scale*at).rotated(Vector3.UP,offset)/sk.scale-at
		var lift=.054*pow(sin(u*PI),2)*minf(1.,absf(p.arc)*2.8)
		var r=sqrt(maxf(.0001,pow(m.a+m.b-.00001,2)-shift.x*shift.x-shift.z*shift.z))
		root.y=minf(root.y,r+m.sole+lift)
		parts.append([tag,shift,lift,offset])
	sk.set_bone_pose_position(0,root)
	for row in parts:
		var tag=row[0]
		var d=row[1]
		var y=root.y-m.sole-row[2]
		var v=Gaits.angles(d.z,sqrt(y*y+d.x*d.x),m.a,m.b,-1. if tag.begins_with("Fore") else 1.)
		var hip=Quaternion(Vector3.BACK,atan2(d.x,y))*Quaternion(Vector3.RIGHT,v.x)
		var knee=Quaternion(Vector3.RIGHT,v.y)
		sk.set_bone_pose_rotation(sk.find_bone("Thigh"+tag),hip)
		sk.set_bone_pose_rotation(sk.find_bone("Shin"+tag),knee)
		sk.set_bone_pose_rotation(sk.find_bone("Foot"+tag),(hip*knee).inverse()*Quaternion(Vector3.UP,row[3]))
