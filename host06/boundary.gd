extends RefCounted
## Single-mover reference boundary for a host-owned, flat 30 Hz cell.
## Public inputs use live Node3D roots. No physics correction or global saves.
const T=preload("res://life/traffic.gd")
const STEP_LIMIT=.048
const SPEED=1.32

var tick:=0
var revision:=0
var _serial:=0
var _limits=T.new()
var _bodies:Dictionary={}
var _draft:Dictionary={}
var _active:Dictionary={}

func _cancel():
	_draft={}
	_active={}
	revision+=1

static func _present(node:Variant)->bool:
	return is_instance_valid(node) and node is Node3D and node.is_inside_tree() and not node.is_queued_for_deletion() and node.global_position.is_finite() and node.global_position.y==0. and node.global_basis==Basis.IDENTITY and node.global_basis.is_equal_approx(Basis.IDENTITY)

static func _xz(v:Vector3)->Vector2:
	return Vector2(v.x,v.z)

func _unchanged(except_handle:=0)->bool:
	for h in _bodies:
		if h==except_handle:continue
		var b=_bodies[h]
		if not _present(b.node) or b.node.global_position!=b.at:return false
	return true

func _current(except_handle:=0)->bool:
	if _unchanged(except_handle):return true
	_cancel()
	return false

# Occupancy is rebuilt from the coherent snapshot. Static blockers are inflated
# by the mover radius and safety margin, just like parked participants.
func _obstacles(handle:int,r:float)->Array:
	var obs=[Vector3(T.WELL.x,T.WELL.y,maxf(.949,.61+r))]
	for h in _bodies:
		if h==handle:continue
		var b=_bodies[h]
		obs.append(Vector3(b.at.x,b.at.z,b.radius+r+T.PAD))
	return obs

static func _clear(p:Vector2,q:Vector2,obs:Array)->bool:
	for o:Vector3 in obs:
		var c=Vector2(o.x,o.y)
		if Geometry2D.get_closest_point_to_segment(c,p,q).distance_squared_to(c)<o.z*o.z:return false
	return true

func _register(id:String,node:Node3D,slot:int,r:float)->int:
	if not _current() or not _present(node) or id.is_empty() or not is_finite(r) or r<=0.:return 0
	for b in _bodies.values():
		if b.id==id or b.node==node or b.node.is_ancestor_of(node) or node.is_ancestor_of(b.node):return 0
	var p=_xz(node.global_position)
	if slot>=0 and not _limits.bounds(slot,p):return 0
	if not _clear(p,p,_obstacles(0,r)):return 0
	_cancel()
	_serial+=1
	_bodies[_serial]={"id":id,"node":node,"at":node.global_position,"radius":r,"slot":slot,"yaw":0.0}
	return _serial

func spawn(id:String,node:Node3D,body_slot:int)->int:
	if body_slot<0 or body_slot>=T.R.size():return 0
	return _register(id,node,body_slot,T.R[body_slot])

func add_obstacle(id:String,node:Node3D,radius_m:float)->int:
	return _register(id,node,-1,radius_m)

func despawn(handle:int)->bool:
	if not _bodies.erase(handle):return false
	_cancel()
	return true

# The external owner already moved this actor. Acknowledge one small,
# sweep-safe physics tick, or remain blocked until the host resolves it.
func acknowledge_push(handle:int)->bool:
	if not _bodies.has(handle):return false
	_cancel()
	var b=_bodies[handle]
	if b.slot<0 or not _current(handle) or not _present(b.node):return false
	var now:Vector3=b.node.global_position
	if now==b.at or b.at.distance_to(now)>STEP_LIMIT:return false
	if not _limits.bounds(b.slot,_xz(now)):return false
	if not _clear(_xz(b.at),_xz(now),_obstacles(handle,b.radius)):return false
	b.at=now
	tick+=1
	return true

# The owner resolves the station and checks action legality before asking.
# A caller can inspect the summary, never edit the private proposed legs.
func prepare(handle:int,goal:Vector3,action:String,station:String,sequence:int,duration:int)->Dictionary:
	if not _current() or not _active.is_empty():return {}
	_draft={}
	if not _bodies.has(handle) or not goal.is_finite() or goal.y!=0.:return {}
	if sequence<1 or duration<1 or action.is_empty() or station.is_empty():return {}
	var b=_bodies[handle]
	if b.slot<0:return {}
	var planner=T.new()
	var obs=_obstacles(handle,b.radius)
	var start=_xz(b.at)
	var dest=_xz(goal)
	if not planner._walkable(b.slot,dest,obs):return {}
	var path=planner._path(b.slot,start,dest,obs)
	if path.is_empty() or path.back()!=dest:return {}
	var prev=start
	for p in path:
		if not planner.bounds(b.slot,p) or not _clear(prev,p,obs):return {}
		prev=p
	var route=T.itinerary({"pos":start,"i":b.slot,"yaw":b.yaw},path,tick,SPEED)
	if (route.is_empty() and dest!=start) or (not route.is_empty() and route.back().to!=dest):return {}
	var arrival=tick if route.is_empty() else route.back().end
	_serial+=1
	_draft={"token":_serial,"epoch":revision,"handle":handle,"start":start,"dest":dest,"route":route,
		"id":b.id,"action":action,"station":station,"sequence":sequence,"due":arrival+duration}
	return {"token":_serial,"revision":revision,"legs":route.size(),"arrival":arrival,"due":arrival+duration}

func admit(token:int)->bool:
	if not _current() or _draft.is_empty() or _draft.token!=token or _draft.epoch!=revision:return false
	_active=_draft
	_draft={}
	return true

func _live(token:int)->bool:
	return _current() and not _active.is_empty() and _active.token==token and _active.epoch==revision

func step(token:int)->bool:
	if not _live(token) or tick>=_active.due:return false
	var b=_bodies[_active.handle]
	var p:Vector2=_active.start
	for leg in _active.route:
		if tick+1<leg.go:break
		if tick+1<leg.end:
			p=p+(leg.to-p)*T.progress(leg,tick+1)
			break
		p=leg.to
	var last=_xz(b.at)
	if not _limits.bounds(b.slot,p) or last.distance_to(p)>STEP_LIMIT or not _clear(last,p,_obstacles(_active.handle,b.radius)):
		_cancel()
		return false
	if p!=last:b.yaw=atan2(p.x-last.x,p.y-last.y)
	b.at=Vector3(p.x,0.,p.y)
	b.node.global_position=b.at
	tick+=1
	return true

# Called by the host just before opening its synchronous transaction.
func ready(token:int)->bool:
	return _live(token) and tick==_active.due and _xz(_bodies[_active.handle].at)==_active.dest

# Pure ledger approval. The host excludes edits between ready() and finish().
func matches(token:int,receipt:Dictionary)->bool:
	if _active.is_empty() or _active.token!=token or _active.epoch!=revision or tick!=_active.due or not _unchanged():return false
	var b=_bodies[_active.handle]
	if not _present(b.node) or b.node.global_position!=b.at or _xz(b.at)!=_active.dest:return false
	for k in ["id","sequence","action","station"]:
		if receipt.get(k)!=_active[k]:return false
	return receipt.get("tick")==tick

func finish(token:int)->bool:
	if not ready(token):return false
	_active={}
	return true
