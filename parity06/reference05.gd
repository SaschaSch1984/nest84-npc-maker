extends RefCounted
## Local flat-yard route reservations. No frame steering or physics queries.
const R=[.23,.41,.44,.43,.39,.31,.45,.54,.25,.35,.56,.46,.43,1.15]
const WELL=Vector2(0,-1.05)
const PAD=.105
const PERIOD=6
const STEP=.25
const CAP={"field":1,"wood":2,"well":2,"store":2}
const FAR=999999
var tracks:Dictionary={}
var calls=0
var grid_calls=0
var _native:AStarGrid2D
var _static:Array=[]
var _cached_start:Vector2i
var _have_start:=false
var samples=0
var dynamic_tests=0

func bounds(i:int,p:Vector2)->bool:
	var edge=minf(7.84,8.15-R[i])
	return absf(p.x)<=edge and p.y>=maxf(-4.33,-4.55+R[i]) and p.y<=5.53 and (p.x<6.35 or p.y<=5.86-R[i])

# An action owns its end point until the next accepted assignment. The next
# plan therefore always has the option of waiting at its own current stand.
func _obstacles(i:int,actors:Dictionary)->Array:
	var list=[Vector3(WELL.x,WELL.y,maxf(.949,.61+R[i]))]
	for a in actors.values():
		if a.i!=i:
			var p:Vector2=a.dest
			list.append(Vector3(p.x,p.y,R[i]+R[a.i]+PAD))
	return list

static func _clear(p:Vector2,b:Vector2,obs:Array)->bool:
	for o:Vector3 in obs:
		var c=Vector2(o.x,o.y)
		if Geometry2D.get_closest_point_to_segment(c,p,b).distance_squared_to(c)<o.z*o.z:return false
	return true

func _walkable(i:int,p:Vector2,obs:Array)->bool:
	if not bounds(i,p):return false
	for o:Vector3 in obs:
		if p.distance_squared_to(Vector2(o.x,o.y))<o.z*o.z:return false
	return true

# Most plans are a direct leg or a single passing waypoint.
func _path(i:int,a:Vector2,b:Vector2,obs:Array)->Array:
	if _clear(a,b,obs):return [b]
	var best=INF
	var via:Vector2
	var axis=(b-a).normalized()
	var side=Vector2(-axis.y,axis.x)
	for o:Vector3 in obs:
		var c=Vector2(o.x,o.y)
		if Geometry2D.get_closest_point_to_segment(c,a,b).distance_squared_to(c)>o.z*o.z:continue
		for k in [1.12,-1.12,1.53,-1.53,2.,-2.]:
			var p=c+side*(k*o.z)
			if not bounds(i,p):continue
			var cost=p.distance_to(a)+p.distance_to(b)
			if cost<best and _clear(a,p,obs) and _clear(p,b,obs):
				best=cost
				via=p
	if best<INF:return [via,b]
	return _grid(i,a,b,obs)

# Only for a blocked multi-obstacle corridor. Native A* is a proposal.
# Every resulting straight chord is checked against the actual circles.
func _grid(i:int,a:Vector2,b:Vector2,obs:Array)->Array:
	var main=is_same(_static,obs)
	if main and _native==null:
		_native=_build_grid(obs)
	var grid=_native if main else _build_grid(obs)
	var ends=[]
	for point:Vector2 in [a,b]:
		if main and point==a and _have_start:
			ends.append(_cached_start)
			continue
		var pt=Vector2i((point/STEP).round())
		var pick=Vector2i(99,99)
		var cost=INF
		for j in range(-2,3):
			for k in range(-2,3):
				var u=pt+Vector2i(j,k)
				var v=Vector2(u)*STEP
				if not grid.is_in_boundsv(u) or grid.is_point_solid(u) or not bounds(i,v):continue
				if v.distance_squared_to(point)<cost and _clear(point,v,obs):
					pick=u
					cost=v.distance_squared_to(point)
		if cost==INF:return []
		if main and point==a:
			_have_start=true
			_cached_start=pick
		ends.append(pick)
	var pts=grid.get_point_path(ends[0],ends[1])
	if pts.is_empty():return []
	pts.append(b)
	var out=[]
	var cur=a
	var ptr=0
	while ptr<pts.size() and out.size()<14:
		var next=pts.size()-1
		while next>=ptr and (not bounds(i,pts[next]) or not _clear(cur,pts[next],obs)):next-=1
		if next<ptr:return []
		if cur.distance_squared_to(pts[next])>.0000001:out.append(pts[next])
		cur=pts[next]
		ptr=next+1
	return out if ptr==pts.size() else []

static func itinerary(a:Dictionary,points:Array,begin:int,speed:float)->Array:
	var result=[]
	var last:Vector2=a.pos
	var facing:float=a.yaw
	for p:Vector2 in points:
		if last.distance_squared_to(p)<.0000001:continue
		var goal=atan2(p.x-last.x,p.y-last.y)
		var arc=absf(angle_difference(facing,goal))
		var pivot=(.25+arc*(.49 if a.i>=10 else .24)) if arc>.01 else 0.
		var go=begin+ceili(30*pivot)
		var end=go+ceili(30*(.34+last.distance_to(p)/speed))
		result.append({"from":begin,"go":go,"end":end,"to":p})
		last=p
		begin=end
		facing=goal
	return result

static func progress(s:Dictionary,t:float)->float:
	var sec:float=s.end-s.go
	var f=clampf((t-s.go)/sec,0.,1.)
	var r=minf(.42,10./sec)
	if f<r:return f*f/(2.*r*(1.-r))
	if f>1.-r:return 1.-(1.-f)*(1.-f)/(2.*r*(1.-r))
	return (f-.5*r)/(1.-r)

# 6-tick swept line segments, with at most 21.3 mm centre error per
# actor for the yard's velocity/acceleration limits. Pad covers both.
static func trace(start:Vector2,route:Array,origin:int)->PackedVector2Array:
	var pos=start
	var pts=PackedVector2Array([pos])
	var t=origin+PERIOD
	for leg in route:
		while t<=leg.end:
			pts.append(pos.lerp(leg.to,progress(leg,t)))
			t+=PERIOD
		pos=leg.to
	if pts[-1]!=pos:pts.append(pos)
	return pts

func refresh(a:Dictionary):
	if a.route.is_empty():tracks.erase(a.i)
	else:tracks[a.i]={"start":a.from,"path":trace(a.pos,a.route,a.from)}

func rebuild(actors:Dictionary):
	tracks.clear()
	# The first conflicting reservation chooses the detour. Reconstruct
	# admission order rather than relying on roster or hash-table order.
	var ordered=actors.values()
	ordered.sort_custom(func(a,b):return a.ticket<b.ticket)
	for a in ordered:refresh(a)

func _interference(i:int,pts:PackedVector2Array,tick:int,delay:int)->Dictionary:
	# Positive integer delay in 6-tick buckets. Prior routes checked this
	# actor as parked until departure. Endpoints remain protected thereafter.
	var start=tick+delay*PERIOD
	for j in tracks:
		if j==i:continue
		var other=tracks[j]
		var trail:PackedVector2Array=other.path
		var skip=floori(float(start-other.start)/PERIOD)
		if skip>=trail.size()-1:continue
		var threshold=pow(R[i]+R[j]+PAD,2)
		var last=pts[0]-trail[skip]
		dynamic_tests+=1
		for k in range(1,trail.size()-skip):
			var u=trail[skip+k]
			var delta=pts[mini(k,pts.size()-1)]-u
			if Geometry2D.get_closest_point_to_segment(Vector2.ZERO,last,delta).length_squared()<threshold:
				return {"center":u,"who":j}
			last=delta
	return {}

func _positions(kind:String,i:int,preferred:Vector2)->Array:
	var choices=[preferred]
	match kind:
		"well":
			if i==13:choices.append_array([Vector2(0.,1.61),Vector2(1.82,1.1),Vector2(-1.82,1.1)])
			for rad in [1.33,2.13,2.74]:
				for j in 12:
					choices.append(WELL+Vector2.from_angle((j+i)*PI/6.)*rad)
		"home","store":
			var x=6. if kind=="store" else -6.
			for y in [-3.88,-1.65,-.48,-2.67]:
				for dx in [0.,1.,-1.,1.82,-1.82,-2.77 if x>0. else 2.77]:
					choices.append(Vector2(x+dx,y))
		"pasture","pasture2":
			var x=-4.85 if kind=="pasture" else 4.25
			for y in ([5.43,5.22] if i==13 else [3.30,2.11]):
				for dx in [0.,1.43,-1.43,2.5,-2.5]:choices.append(Vector2(x+dx,y))
		"school":
			for x in [0.,1.22,-1.22]:choices.append(Vector2(x,-2.66))
		"field","wood":
			for y in [-1.36,-.4,.62,1.55]:
				choices.append(Vector2(preferred.x-.82*signf(preferred.x),y))
	return choices

func _book(a:Dictionary,kind:String,actors:Dictionary,arrive:int,duration:int)->Array:
	if not CAP.has(kind):return [arrive,-1]
	var best=FAR
	var choice=0
	for bay in CAP[kind]:
		var begin=arrive
		var queue=[]
		for other in actors.values():
			if other.i!=a.i and other.action!="" and other.station==kind and other.bay==bay:
				queue.append(other)
		queue.sort_custom(func(b,c):return b.service<c.service)
		for other in queue:
			if begin+duration<=other.service:break
			begin=maxi(begin,other.due)
		if begin<best:
			best=begin
			choice=bay
	return [best,choice]

func plan(a:Dictionary,kind:String,preferred:Vector2,actors:Dictionary,tick:int,speed:float,duration:int)->Dictionary:
	calls+=1
	var i:int=a.i
	var obs=_obstacles(i,actors)
	_static=obs
	_native=null
	_have_start=false
	var positions=_positions(kind,i,preferred)
	if a.retries>0:positions.sort_custom(func(b,c):return b.distance_squared_to(a.pos)<c.distance_squared_to(a.pos))
	if a.pos in positions:positions.push_front(a.pos)
	var tried=0
	var fallback={}
	var score=INF
	var initial=a.yaw
	for dest:Vector2 in positions:
		if not _walkable(i,dest,obs):continue
		if tried>=4 and not fallback.is_empty():break
		if tried>=(7 if a.retries<3 else 14):break
		tried+=1
		a.yaw=initial
		var path=_path(i,a.pos,dest,obs)
		if path.is_empty():continue
		if tick==0 and a.pos!=dest:a.yaw=atan2(path[0].x-a.pos.x,path[0].y-a.pos.y)
		var legs=itinerary(a,path,tick,speed)
		var pts=trace(a.pos,legs,tick)
		samples+=pts.size()
		var delay=0
		var collision=_interference(i,pts,tick,delay)
		var first=collision
		while not collision.is_empty() and delay<6:
			delay+=2
			collision=_interference(i,pts,tick,delay)
		if not collision.is_empty():
			# Try the free side of the contested cross-section before joining
			# a longer queue. All earlier traffic is checked again.
			var p:Vector2=first.center
			var d:float=R[i]+R[first.who]+PAD
			if p.distance_to(a.pos)>d and p.distance_to(dest)>d:
				var extra=obs+[Vector3(p.x,p.y,d)]
				var pass_by=_path(i,a.pos,dest,extra)
				if not pass_by.is_empty():
					var detour=itinerary(a,pass_by,tick,speed)
					if _interference(i,trace(a.pos,detour,tick),tick,0).is_empty():
						legs=detour
						delay=0
						collision={}
		# After the last prior reservation, all remaining end points
		# have already been checked as static obstacles.
		var limit=0
		if not collision.is_empty():
			for t in tracks.values():limit=maxi(limit,t.path.size())
		while not collision.is_empty() and delay<=limit:
			delay+=3
			collision=_interference(i,pts,tick,delay)
		if not collision.is_empty():continue
		for s in legs:
			s.from+=delay*PERIOD
			s.go+=delay*PERIOD
			s.end+=delay*PERIOD
		var arrive=tick if legs.is_empty() else legs[-1].end
		var booked=_book(a,kind,actors,arrive,duration)
		var planned={"dest":dest,"route":legs,"delay":delay*PERIOD,"arrive":arrive,"service":booked[0],"bay":booked[1],"contested":not first.is_empty(),"alternate":dest!=preferred}
		if delay<=9 and path.size()<=3 and booked[0]-arrive<105:return planned
		var cost=booked[0]+delay*3
		if cost<score:
			fallback=planned
			score=cost
	a.yaw=initial
	if not fallback.is_empty() and a.retries<2 and fallback.delay>150:return {}
	if tick==0 and not fallback.is_empty() and not fallback.route.is_empty():
		var d=fallback.route[0].to-a.pos
		a.yaw=atan2(d.x,d.y)
	return fallback

func valid(a:Dictionary,kind:String,preferred:Vector2,speed:float)->bool:
	if not a.dest is Vector2 or not a.dest.is_finite() or not bounds(a.i,a.dest):return false
	if not a.dest in _positions(kind,a.i,preferred) or a.delay<0 or a.delay%PERIOD!=0:return false
	var points=[]
	var previous=a.pos
	for leg in a.route:
		if not leg is Dictionary or not leg.get("to") is Vector2:return false
		if not leg.to.is_finite() or not bounds(a.i,leg.to):return false
		if not _clear(previous,leg.to,[Vector3(WELL.x,WELL.y,maxf(.949,.61+R[a.i]))]):return false
		points.append(leg.to)
		previous=leg.to
	if previous!=a.dest or a.route!=itinerary(a,points,a.from+a.delay,speed):return false
	if a.arrive!=(a.from if a.route.is_empty() else a.route[-1].end):return false
	if a.service<a.arrive:return false
	if CAP.has(kind):return a.bay>=0 and a.bay<CAP[kind]
	return a.bay==-1 and a.service==a.arrive

# Recheck future reservations from the last common six-tick boundary.
func safe_snapshot(actors:Dictionary,tick:int)->bool:
	tracks.clear()
	var t0=tick-tick%PERIOD
	var tails=[]
	for a in actors.values():
		if not bounds(a.i,a.pos) or a.from<0 or a.from>tick or a.from%30!=0:return false
		for b in tails:
			if a.dest.distance_to(b.dest)<R[a.i]+R[b.i]+PAD-.0001:return false
			if a.action!="" and b.action!="" and a.station==b.station and a.bay>=0 and a.bay==b.bay:
				if maxi(a.service,b.service)<mini(a.due,b.due):return false
		var pts=trace(a.pos,a.route,a.from)
		pts=pts.slice(mini(pts.size()-1,floori(float(t0-a.from)/PERIOD)))
		for j in tracks:
			var other=tracks[j].path
			var prev=pts[0]-other[0]
			for k in range(1,maxi(pts.size(),other.size())):
				var next=pts[mini(k,pts.size()-1)]-other[mini(k,other.size()-1)]
				if Geometry2D.get_closest_point_to_segment(Vector2.ZERO,prev,next).length()<R[a.i]+R[j]+PAD-.0001:return false
				prev=next
		tracks[a.i]={"start":t0,"path":pts}
		tails.append(a)
	return true

func _build_grid(obs:Array)->AStarGrid2D:
	grid_calls+=1
	var grid=AStarGrid2D.new()
	grid.region=Rect2i(-31,-17,63,40)
	grid.cell_size=Vector2.ONE*STEP
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for o:Vector3 in obs:
		var y0=maxi(-17,ceili((o.y-o.z-.035)/STEP))
		var y1=mini(22,floori((o.y+o.z+.035)/STEP))
		for y in range(y0,y1+1):
			var half=sqrt(maxf(0.,pow(o.z+.035,2)-pow(y*STEP-o.y,2)))
			var lo=maxi(-31,ceili((o.x-half)/STEP))
			var hi=mini(31,floori((o.x+half)/STEP))
			if hi>=lo:grid.fill_solid_region(Rect2i(lo,y,hi-lo+1,1))
	return grid
