extends RefCounted
# Only visit a moving strip of the regular demonstration grid. A host world would
# substitute its spatial query for _candidates(). All distances are in meters.
const Turn=preload("res://crowd/turn.gd")
const LANES:=6
const GAP:=6.0
const LIMIT:=24
const NEAR_IN:=8.8
const NEAR_OUT:=10.4
const ENTER:=24.0
const EXIT:=26.0
const CONTROLLER="res://motion/controller.gd"
var active:Dictionary={}
var states:Dictionary={}
var pool=preload("res://crowd/pool.gd").new()
var rows:Array
var host:Node3D
var focused:Camera3D
var swaps:=0
var retired:=0
var max_active:=0
var max_inspected:=0
var max_swaps_per_step:=0
var max_restore_error:=0.
var total_steps:=0
var far_steps:=0
var near_steps:=0
var created_walkers:=0
var turns:=0
var tick:=0
var override_gait:=""
var last_admissions:=0
var desired_count:=0
var max_state_count:=64
var loads_per_tick:=1
var budget_us:=3000
var units_per_slice:=0
var missing:=-1
var max_missing:=0
func settled()->bool:
	return missing==0 and not pool.pending()

var control
var cold:=[]
func setup(parent:Node3D,source:Array,camera:Camera3D):
	host=parent
	rows=source
	focused=camera
	control=load(CONTROLLER)
func close():
	for i in active:active[i].node.free()
	active.clear()
	states.clear()
	pool.clear()
func level(previous:int,d:float)->int:
	if d>(EXIT if previous!=-1 else ENTER):return -1
	return 0 if d<(NEAR_OUT if previous==0 else NEAR_IN) else 1
func cell(i:int)->Vector3:
	var band:=floori(i/float(LANES))
	return Vector3((i%LANES-2.5)*1.95+.13*sin(i*93.12),0.,-band*GAP+.31*cos(i*22.38))
func initial_progress(i:int)->float:
	return -.87+.82*sin(i*.783)
func _state(i:int)->Dictionary:
	if not states.has(i):
		states[i]={"progress":initial_progress(i),"dir":1,"duration":2.46 if rows[i].species in ["human","sylvan"] else 3.92,"turn":-1.0,"delay":0.0,"time":0.,"gait":"walk","restore":{}}
	return states[i]
func _point(i:int)->Vector3:
	return cell(i)+Vector3.BACK*float(states[i].progress if states.has(i) else initial_progress(i))
func _candidates()->Array:
	var base:=floori(-focused.global_position.z/GAP)
	var first:=maxi(0,base-1)*LANES
	var last:=mini(rows.size(),(base+7)*LANES)
	var half:=tan(deg_to_rad(focused.fov*.5))
	var vp:=focused.get_viewport().get_visible_rect().size
	var wide:=half*vp.x/maxf(1.,vp.y)
	var inv:=focused.global_transform.affine_inverse()
	var candidates:=[]
	max_inspected=maxi(max_inspected,maxi(0,last-first))
	for i in range(first,last):
		var delta:Vector3=inv*(_point(i)+Vector3.UP*.94)
		# Margin for moving limbs and whole animals around the view edges.
		if delta.z>-.72 or absf(delta.x)>-delta.z*wide+1.15 or absf(delta.y)>-delta.z*half+1.25:continue
		var distance:=delta.length()
		# A partially built target also owns its hysteresis band. Otherwise
		# sub-metre camera jitter could repeatedly cancel the same work.
		var previous:int=active[i].lod if active.has(i) else -1
		if pool.pending() and pool.job.row_index==i:previous=pool.job.lod
		var lod:=level(previous,distance)
		if lod>=0:candidates.append([distance-(.55 if active.has(i) else 0.),i,lod])
	candidates.sort_custom(func(a,b):return a[0]<b[0] if a[0]!=b[0] else a[1]<b[1])
	return candidates.slice(0,LIMIT)
func _release(i:int):
	var entry:Dictionary=active[i]
	var state:Dictionary=states[i]
	state.restore=entry.driver.capture()
	state.delay=entry.acc
	pool.store(entry.node)
	active.erase(i)
	states.erase(i)
	states[i]=state
	retired+=1
func _rotation(s:Dictionary)->float:
	return (0. if s.dir>0 else PI)+Turn.yaw((float(s.turn)-1.4)/s.duration)
func _admit(i:int,lod:int,actor:Node3D):
	var st:=_state(i)
	if pool.last_build_us>0 and cold.size()<2048:cold.append(pool.last_build_us)
	host.add_child(actor)
	actor.position=_point(i)
	actor.rotation.y=_rotation(st)
	var driver=control.new()
	driver.bind(actor)
	if st.restore.is_empty():
		driver.set_gait(st.gait)
		driver.restore_phase(fposmod(.132+i*.612,1.0))
		created_walkers+=1
	else:
		driver.restore(st.restore)
		st.restore={}
	if st.turn>=1.4 and st.turn<1.4+st.duration:Turn.pose(driver,(st.turn-1.4)/st.duration)
	active[i]={"driver":driver,"node":actor,"lod":lod,"acc":float(st.delay)}
func refresh():
	var want:={}
	for a in _candidates():want[a[1]]=a[2]
	desired_count=want.size()
	for i in active.keys():
		if not want.has(i):_release(i)
	missing=0
	var next:int=pool.next_index(want)
	for i in want:
		if active.has(i) and active[i].lod==want[i]:continue
		missing+=1
		if next<0:next=i
	max_missing=maxi(missing,max_missing)
	pool.reset_step()
	last_admissions=0
	var changed:=0
	if next>=0 and loads_per_tick>0:
		var lod:int=want[next]
		var actor:Node3D=pool.acquire(rows[next],lod,next,budget_us,units_per_slice)
		if actor!=null:
			last_admissions=1
			missing-=1
			if active.has(next):
				var phase:float=active[next].driver.get_phase()
				_release(next)
				_admit(next,lod,actor)
				var diff:=absf(phase-float(active[next].driver.get_phase()))
				max_restore_error=maxf(max_restore_error,minf(diff,1.-diff))
				swaps+=1
				changed=1
			else:_admit(next,lod,actor)
	max_active=maxi(max_active,active.size())
	max_swaps_per_step=maxi(max_swaps_per_step,changed)
	if states.size()>max_state_count:
		for i in states.keys():
			if states.size()<=max_state_count:break
			if not active.has(i):states.erase(i)
func advance(delta:float,allow_streaming:bool=true):
	if allow_streaming:refresh()
	tick+=1
	for i in active:
		var entry:Dictionary=active[i]
		var far:bool=entry.lod==1
		entry.acc+=delta
		if far and posmod(tick+int(i),3)!=0:continue
		if far:far_steps+=1
		else:near_steps+=1
		var s:Dictionary=states[i]
		var dt:float=entry.acc
		entry.acc=0.
		# Integrate far characters with the same bounded time steps, sample less often.
		while dt>1e-7:
			var sub:=minf(dt,.05)
			dt-=sub
			s.time+=sub
			if s.turn<0. and s.progress*s.dir>1.17:s.turn=0.
			if s.turn>=0.:
				s.turn+=sub
				if s.turn>1.52+s.duration:
					s.dir=-s.dir
					s.turn=-1.
					turns+=1
			var target:="walk"
			if s.turn>=0.:target="idle"
			elif override_gait!="":target=override_gait
			elif i%4==1 or (i%7==3 and int(s.time/3.)%2==1):target="run"
			elif i%9==4 and fmod(s.time,6.)<1.6:target="idle"
			if s.gait!=target:
				entry.driver.set_gait(target)
				s.gait=target
			s.progress+=s.dir*entry.driver.step(sub)
			total_steps+=1
		entry.node.position=_point(i)
		entry.node.rotation.y=_rotation(s)
		if s.turn>=1.4 and s.turn<1.4+s.duration:
			Turn.pose(entry.driver,(s.turn-1.4)/s.duration)
func counts()->Vector2i:
	var result:=Vector2i.ZERO
	for slot in active.values():
		if slot.lod==0:result.x+=1
		else:result.y+=1
	return result
