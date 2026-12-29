extends RefCounted
# Per-view cache of detached instances. An identity can have two LOD variants.
# Poses and players are never shared between profiles. Data immutable for a session.
const Job=preload("res://crowd/build_job.gd")
var factory=preload("res://models/factory.gd").new()
var cache:Dictionary={}
var capacity:=32
var hits:=0
var builds:=0
var evictions:=0
var last_build_us:=0
var peak_build_us:=0
var last_slice_us:=0
var peak_slice_us:=0
var last_stage:=""
var cancelled:=0
var cancelled_work_us:=0
var slices:=0
var templates:Dictionary={}
var template_hits:=0
var job:Job
var peak_unit_us:Dictionary={}
var work_unit_us:Dictionary={}
var units:Dictionary={}
# Reserve room for the next indivisible unit. Estimates are only a pacing
# heuristic. Never spin, wait, pause or interrupt the running unit.
const GUARD_NEAR=[650,110,130,410,115,600,1250]
const GUARD_FAR=[170,95,115,115,95,155,350]

func pending()->bool:
	return job!=null

func reset_step():
	last_slice_us=0
	last_build_us=0
	last_stage=""

func cancel():
	if job==null:return
	cancelled+=1
	cancelled_work_us+=job.cost_us
	job.cancel()
	job=null

# Re-check every job against this tick's visible priorities before resuming.
func next_index(want:Dictionary)->int:
	if job!=null:
		if want.get(job.row_index,-1)==job.lod:return job.row_index
		cancel()
	return -1

func _ready_actor(result:Node3D,key:String,id:String,cost:int)->Node3D:
	result.set_meta("profile_id",id)
	result.set_meta("pool_key",key)
	last_build_us=cost
	peak_build_us=maxi(peak_build_us,cost)
	builds+=1
	return result

func acquire(row:Dictionary,lod:int,index:int=-1,budget_us:int=0,unit_limit:int=0)->Node3D:
	var key:=str(row.id)+"/"+str(lod)
	last_build_us=0
	if cache.has(key):
		var found:Node3D=cache[key]
		cache.erase(key)
		hits+=1
		last_stage="reuse"
		return found
	var start:=Time.get_ticks_usec()
	if job==null:
		# Trusted overrides have no incremental contract. Time them openly.
		if (budget_us<=0 and unit_limit<=0) or factory.providers.has(row.get("rig_id","")):
			var model:Node3D=factory.build_rig(row,lod==1)
			last_stage="synchronous"
			last_slice_us=Time.get_ticks_usec()-start
			peak_slice_us=maxi(peak_slice_us,last_slice_us)
			slices+=1
			return _ready_actor(model,key,row.id,last_slice_us)
		job=Job.new(index,row,lod,templates)
	assert(job.key==key and job.row_index==index)
	var count:=0
	var result:Node3D
	var deadline:=start+maxi(1,budget_us)
	slices+=1
	while true:
		var step:=job.stage
		last_stage=Job.Stage.keys()[step]
		var ts:=Time.get_ticks_usec()
		result=job.advance()
		var duration:=Time.get_ticks_usec()-ts
		peak_unit_us[step]=maxi(peak_unit_us.get(step,0),duration)
		work_unit_us[step]=work_unit_us.get(step,0)+duration
		units[step]=units.get(step,0)+1
		count+=1
		if result!=null:break
		if unit_limit>0:
			if count>=unit_limit:break
		else:
			var guard:int=(GUARD_NEAR if lod==0 else GUARD_FAR)[job.stage]
			if Time.get_ticks_usec()+guard>=deadline:break
	var cost:=job.cost_us
	if result!=null:
		if job.hit:template_hits+=1
		job=null
	last_slice_us=Time.get_ticks_usec()-start
	peak_slice_us=maxi(peak_slice_us,last_slice_us)
	if result==null:
		job.cost_us+=last_slice_us
		return null
	return _ready_actor(result,key,row.id,cost+last_slice_us)

func store(actor:Node3D):
	if actor.get_parent():actor.get_parent().remove_child(actor)
	var key:String=actor.get_meta("pool_key")
	if cache.has(key):
		cache[key].free()
		cache.erase(key)
	cache[key]=actor
	while cache.size()>capacity:
		var old=cache.keys()[0]
		cache[old].free()
		cache.erase(old)
		evictions+=1

func clear():
	cancel()
	for instance in cache.values():instance.free()
	cache.clear()
	templates.clear()
