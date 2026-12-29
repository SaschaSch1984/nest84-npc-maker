extends RefCounted

# Per-actor controller. Never edits the shared clips or mesh. A caller supplies
# positive time and applies returned distance along the actor's unit +Z axis.
const Gaits=preload("res://motion/gaits.gd")
var player:AnimationPlayer
var rig:Skeleton3D
var meta:Dictionary
var gait:="idle"
var grounded:=[]
var targets:=[]
var _legs:=[]
var _old:=[]
var _source:=""
var _source_phase:=0.
var _map:={}
var _phase:=0.
var _still:=0.
var _t:=1.
var _duration:=.38
var _speed:=0.
var _run:=0.
var _from:=Vector2.ZERO
var _goal:=Vector2.ZERO
var _bias:=[]
var _foot_phase:=[]
var _ready:=false
var _rest:=Vector3.ZERO
var _walk_sec:float
var _run_sec:float

func bind(actor:Node3D)->bool:
	_ready=false
	rig=actor.get_node_or_null("Rig") as Skeleton3D
	player=actor.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if not rig or not player or not actor.has_meta("motion_v2"):return false
	meta=actor.get_meta("motion_v2")
	for k in ["idle","walk","run"]:
		if not player.has_animation(k):return false
	_map={}
	for name in player.get_animation_list():
		var anim:=player.get_animation(name)
		var orientation:=[]
		for j in anim.get_track_count():
			if anim.track_get_type(j)!=Animation.TYPE_ROTATION_3D:continue
			var key:=str(anim.track_get_path(j).get_subname(0))
			var joint:=rig.find_bone(key)
			if joint<0:return false
			if key.begins_with("Thigh") or key.begins_with("Shin") or key.begins_with("Foot"):continue
			orientation.append(Vector2i(j,joint))
		_map[String(name)]=orientation
	_walk_sec=player.get_animation("walk").length
	_run_sec=player.get_animation("run").length
	_legs=[]
	for k in meta.names:
		var list:=[]
		for prefix in ["Thigh","Shin","Foot"]:
			var n:=rig.find_bone(prefix+k)
			if n<0:return false
			list.append(n)
		_legs.append(list)
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.stop()
	rig.reset_bone_poses()
	_ready=true
	gait="idle"
	restore_phase(0.)
	return true

func get_phase()->float:
	return _phase if gait in ["walk","run"] else _still

func set_gait(name:String)->bool:
	if not _ready or name not in ["idle","walk","run","graze"] or not player.has_animation(name):return false
	if name==gait:return true
	_source=gait if _t>=1. else ""
	_source_phase=get_phase()
	_from=Vector2(_speed,_run)
	_goal=Vector2(1.,1. if name=="run" else 0.) if name in ["walk","run"] else Vector2(0.,_run)
	_duration=.46 if meta.person else (.79 if absf(_from.y-_goal.y)>.15 else .49)
	if _speed==0. and _goal.x==1.:
		_from.y=_goal.y
		_run=_goal.y
		_duration=.42
	_old=[]
	for i in rig.get_bone_count():_old.append(rig.get_bone_pose_rotation(i))
	_rest=rig.get_bone_pose_position(0)
	gait=name
	_t=0.
	_still=0.
	player.play(name)
	return true

func restore_phase(q:float)->void:
	if not _ready:return
	_t=1.
	_source=""
	_still=fposmod(q,1.)
	_phase=_still
	_speed=1. if gait in ["walk","run"] else 0.
	_run=1. if gait=="run" else 0.
	_goal=Vector2(_speed,_run)
	_from=_goal
	_bias=[]
	_foot_phase=[]
	targets=[]
	grounded=[]
	for i in _legs.size():
		_bias.append(0.)
		_foot_phase.append(0.)
		targets.append(Vector3.ZERO)
		grounded.append(false)
	player.play(gait)
	_feet(0.,true)
	_pose()

func capture()->Dictionary:
	return {"species":meta.species,"gait":gait,"q":_phase,"still":_still,"t":_t,"duration":_duration,"speed":_speed,"run":_run,"from":_from,"goal":_goal,
		"source":_source,"source_phase":_source_phase,"foot_phase":_foot_phase.duplicate(),"bias":_bias.duplicate(),"targets":targets.duplicate(),"grounded":grounded.duplicate(),"old":_old.duplicate(),"rest":_rest}

# LOD handover only. This snapshot contains no Nodes or callbacks.
func restore(state:Dictionary)->bool:
	if not _ready or state.get("species","")!=meta.species or not player.has_animation(state.gait):return false
	gait=state.gait
	_phase=state.q
	_still=state.still
	_t=state.t
	_duration=state.duration
	_speed=state.speed
	_run=state.run
	_from=state.from
	_goal=state.goal
	_bias=state.bias.duplicate()
	_foot_phase=state.foot_phase.duplicate()
	_source=state.source
	_source_phase=state.source_phase
	targets=state.targets.duplicate()
	grounded=state.grounded.duplicate()
	_old=state.old.duplicate()
	_rest=state.rest
	player.play(gait)
	_pose()
	return true

func _feet(travel:float,init:bool=false,dq:float=0.)->void:
	var duty:=lerpf(meta.walk_duty,meta.run_duty,_run)
	var stride:=lerpf(meta.walk_stride,meta.run_stride,_run)*_speed
	var lift:=lerpf(meta.walk_lift,meta.run_lift,_run)*_speed
	var roll:=lerpf(meta.walk_roll,meta.run_roll,_run)*_speed
	for i in _legs.size():
		var u:=fposmod(_phase+lerpf(meta.walk_offset[i],meta.run_offset[i],_run),1.)
		# A foot changes its order relative to the other feet only gradually.
		# If the body is about to overrun a planted limb, begin the recovery
		# arc early and flow back to the requested phase over subsequent steps.
		if not init:
			var prev:float=_foot_phase[i]
			var inc:=clampf(fposmod(u-prev+.5,1.)-.5,dq*.79,dq*1.35)
			if prev<=duty and grounded[i] and targets[i].x-travel<-.247:
				inc=maxf(inc,duty+.76*dq-prev)
			u=fposmod(prev+inc,1.)
		_foot_phase[i]=u
		var p:=Gaits.path(u,duty,stride,lift,roll)
		if u<=duty:
			if not init and grounded[i]:
				p.x=targets[i].x-travel
				_bias[i]=p.x-stride*(.5*duty-u)
			else:_bias[i]=0.
		else:
			if grounded[i] and not init:_bias[i]=targets[i].x-travel-p.x
			var alpha:=(u-duty)/(1.-duty)
			var envelope:=sin(PI*alpha)
			p.x+=_bias[i]*(1.-smoothstep(0.,1.,alpha))
			# The final recovery step raises residual offsets before centring.
			p.y=maxf(p.y,minf(.07,absf(_bias[i])*.66)*envelope*envelope)
		targets[i]=p
		grounded[i]=u<=duty or (absf(_bias[i])<.000001 and _speed==0.)

func _pose()->void:
	var q:=get_phase()
	player.seek(q*player.current_animation_length,true)
	player.advance(0.)
	if _t<1.:
		var mix:=smoothstep(0.,1.,_t)
		# The outgoing clip continues at the same gait phase. Interrupted
		# blends start from their current actual pose, never an old rest pose.
		var rest:=_rest
		if _source!="":
			var old:=player.get_animation(_source)
			var time:float=old.length*(_phase if _source in ["walk","run"] else _source_phase)
			rest=old.position_track_interpolate(0,time)
			for idx in _map[_source]:
				var src:=old.rotation_track_interpolate(idx.x,time)
				rig.set_bone_pose_rotation(idx.y,src.slerp(rig.get_bone_pose_rotation(idx.y),mix))
		else:
			for j in rig.get_bone_count():
				rig.set_bone_pose_rotation(j,_old[j].slerp(rig.get_bone_pose_rotation(j),mix))
		rig.set_bone_pose_position(0,rest.lerp(rig.get_bone_pose_position(0),mix))
	var base:=rig.get_bone_pose_position(0)
	var a:float=meta.a
	var b:float=meta.b
	# Drop the root as needed to respect the reach of every locked leg.
	for p in targets:
		var reach:=sqrt(maxf(.0001,(a+b-.00025)*(a+b-.00025)-p.x*p.x))
		base.y=minf(base.y,reach+meta.sole+p.y)
	rig.set_bone_pose_position(0,base)
	for i in _legs.size():
		var p:Vector3=targets[i]
		var v:=Gaits.angles(p.x,base.y-meta.sole-p.y,a,b,-1. if meta.names[i].begins_with("Fore") else 1.,p.z)
		for j in 3:rig.set_bone_pose_rotation(_legs[i][j],Quaternion(Vector3.RIGHT,v[j]))
	rig.force_update_all_bone_transforms()

func step(delta:float)->float:
	if not _ready or not is_finite(delta) or delta<=0.:return 0.
	# Fixed upper bound per internal foot step. The host should pause this
	# controller when its actor is culled rather than catch up entire seconds.
	var frames:=maxi(1,ceili(minf(delta,.25)*60.))
	var dt:=minf(delta,.25)/frames
	var distance:=0.
	for i in frames:
		var s:=_speed
		var r:=_run
		_t=minf(1.,_t+dt/_duration)
		var x:=_from.lerp(_goal,smoothstep(0.,1.,_t))
		_speed=x.x
		_run=x.y
		var blend:=.5*(_run+r)
		var dq:=dt/lerpf(_walk_sec,_run_sec,blend)
		var dz:=lerpf(meta.walk_stride,meta.run_stride,blend)*dq*.5*(s+_speed)
		_phase=fposmod(_phase+dq,1.)
		_still=fposmod(_still+dt/player.current_animation_length,1.)
		if _t<1. and _source in ["idle","graze"]:_source_phase=fposmod(_source_phase+dt/player.get_animation(_source).length,1.)
		distance+=dz
		_feet(dz,false,dq)
	_pose()
	return distance*meta.scale_z
