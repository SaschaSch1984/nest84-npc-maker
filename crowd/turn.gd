extends RefCounted
# In-place lane reversal. Alternate fixed contacts and short arcs around the
# actor origin. The next planted yaw is sampled at the middle of its stance.
static func yaw(t:float)->float:
	return PI*smoothstep(0.,1.,t)
static func placement(t:float,k:int,person:bool)->Vector2:
	var count:=4. if person else 6.
	var duration:=1./count
	var phase:=0. if k in [0,3] else .5
	var at:=t*count
	# Both feet start and end on the ground, including the first late liftoff.
	var start:=floorf(at-phase)+phase
	if start<0.:return Vector2.ZERO
	var low:=0. if start<1. else yaw((start-.25)*duration)
	var high:=PI if start>=count-1. else yaw((start+.75)*duration)
	var x:=clampf(2.*(at-start),0.,1.)
	return Vector2(lerpf(low,high,smoothstep(0.,1.,x)),(.073 if person else .059)*pow(sin(PI*x),2))
static func pose(driver,t:float):
	var rig:Skeleton3D=driver.rig
	var m:Dictionary=driver.meta
	var scale:=rig.scale
	var root:=rig.get_bone_pose_position(0)
	var a:float=m.a
	var b:float=m.b
	var targets:=[]
	for i in m.names.size():
		var p:=placement(t,i,m.person)
		var d:=p.x-yaw(t)
		var ids:Array=driver._legs[i]
		var ankle:=rig.get_bone_global_rest(ids[2]).origin
		var goal:Vector3=(Basis(Vector3.UP,d)*(scale*ankle))/scale
		var diff:=goal-ankle
		diff.y=m.sole+p.y
		var allowed:=sqrt(maxf(.001,(a+b-.0004)*(a+b-.0004)-diff.x*diff.x-diff.z*diff.z))
		root.y=minf(root.y,allowed+diff.y)
		targets.append([diff,d])
	rig.set_bone_pose_position(0,root)
	for i in m.names.size():
		var ids:Array=driver._legs[i]
		var goal:Vector3=targets[i][0]-root
		var bend:=acos(clampf((goal.length_squared()-a*a-b*b)/(2.*a*b),-1.,1.))
		if m.names[i].begins_with("Fore"):bend=-bend
		var tilt:=-atan2(b*sin(bend),a+b*cos(bend))
		var axis:=Vector3.DOWN.cross(goal)
		var align:=Quaternion(axis.normalized(),atan2(axis.length(),-goal.y)) if axis.length()>1.e-8 else Quaternion.IDENTITY
		var thigh:=align*Quaternion(Vector3.RIGHT,tilt)
		var knee:=Quaternion(Vector3.RIGHT,bend)
		rig.set_bone_pose_rotation(ids[0],thigh)
		rig.set_bone_pose_rotation(ids[1],knee)
		rig.set_bone_pose_rotation(ids[2],(thigh*knee).inverse()*Quaternion(Vector3.UP,targets[i][1]))
	rig.force_update_all_bone_transforms()
