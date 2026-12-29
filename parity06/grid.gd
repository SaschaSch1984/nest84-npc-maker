extends SceneTree
# Static edge cases. Keep both planner objects alive across many independent requests.
const A=preload("res://parity06/reference05.gd")
const B=preload("res://life/traffic.gd")
const RefPins=preload("res://parity06/replay.gd").PINS
const SHIFT=[0.0,-.000001,.000001,-.000099,.000099,-.000101,.000101,-.002,.002]
const STANDS=[Vector2(-2.2,1.025),Vector2(-2.2,2.125),Vector2(-2.2,3.225),
	Vector2(2.2,1.025),Vector2(2.2,2.125),Vector2(2.2,3.225)]
const IDS=[1,2,3,4,7,6]
var old=A.new()
var current=B.new()
var calls=0
var cells=0
var grid_count=0
var tie_count=0
var blocked=0
var direct=0
var invalidated=0
var changed=0
var tangents=0
var rerouted=0
var cases={}

func _initialize():
	call_deferred("_main")

func _fail(reason:String)->bool:
	printerr("GRID_FAIL ",reason," at request ",calls)
	return false

func _main():
	if not _run():
		quit(1)
		return
	print("GRID_PINS ref ",RefPins["parity06/reference05.gd"]," production ",FileAccess.get_sha256("res://life/traffic.gd"))
	print("GRID_OK ",JSON.stringify({"requests":calls,"grid_requests":grid_count,"cells_compared":cells,
		"two_axis_ties":tie_count,"blocked_nearest":blocked,"direct":direct,"tangency_checks":tangents,
		"changed_routes":changed,"old_route_blocked":invalidated,"extra_detours":rerouted}))
	quit(0)

func _run()->bool:
	if FileAccess.get_sha256("res://parity06/reference05.gd")!=RefPins["parity06/reference05.gd"]:
		return _fail("reference pin")
	for eps in SHIFT:
		# Distances .5 m along both axes. Binary-exact tangency must stay legal.
		for axis in [Vector2.RIGHT,Vector2.UP]:
			for side in [-1,1]:
				var c=axis.orthogonal()*side*(.5+eps)
				var obs=[Vector3(c.x,c.y,.5)]
				var clear=A._clear(-axis,axis,obs)
				if clear!=(eps>=0.) or B._clear(-axis,axis,obs)!=clear:return _fail("tangency")
				tangents+=1
		for sign_x in [-1,1]:
			var p=Vector2(sign_x*5.125+eps,2.125-eps)
			var q=Vector2(-sign_x*5.125-eps,2.125+eps)
			if not _request(0,p,q,"initial",eps):return false
			# The nearest start cell is occupied just inside the raster margin.
			# The actor itself still has space between it and the new stand.
			if not _request(0,p,q,"edge",eps):return false
			if not _request(0,p,q,"initial",eps):return false
	for i in [0,5,8,13]:
		for sign_x in [-1,1]:
			var p=Vector2(sign_x*5.125,2.125)
			var q=Vector2(-sign_x*5.125,2.125)
			for layout in ["initial","move","remove","move_both","initial","empty","remove","initial"]:
				if not _request(i,p,q,layout,0.):return false
	return (tie_count>0 and blocked>0 and changed>0 and invalidated>0 and direct==8 and rerouted>0) or _fail("coverage")

func _nearest(p:Vector2,eps:float)->Vector2i:
	var cell=p/A.STEP
	return Vector2i(cell.floor() if eps==0. else cell.round())

func _actors(i:int,p:Vector2,layout:String,eps:float)->Dictionary:
	var group={i:{"pos":p,"dest":p,"i":i,"yaw":0.0,"retries":0,"from":30}}
	if layout=="empty":return group
	for n in STANDS.size():
		var j=IDS[n]
		group[j]={"i":j,"dest":STANDS[n]}
	match layout:
		"move":group[2].dest.y=4.325
		"remove":group.erase(2)
		"move_both":
			group[3].dest.y=-.075
			group[6].dest.y=-.075
		"edge":
			var cell=Vector2(_nearest(p,eps))*A.STEP
			var direction=1. if p.x<cell.x else -1.
			group[9]={"i":9,"dest":cell+Vector2(direction*(A.R[i]+A.R[9]+A.PAD+.035+eps),0)}
	return group

func _same_grid(a,b)->bool:
	if a==null or b==null or a.region!=b.region:return false
	for x in range(a.region.position.x,a.region.end.x):
		for y in range(a.region.position.y,a.region.end.y):
			cells+=1
			if a.is_point_solid(Vector2i(x,y))!=b.is_point_solid(Vector2i(x,y)):return false
	return true

func _clear_legs(p:Vector2,legs:Array,obs:Array)->bool:
	for leg in legs:
		if not A._clear(p,leg.to,obs):return false
		p=leg.to
	return true

func _request(i:int,p:Vector2,q:Vector2,layout:String,eps:float)->bool:
	calls+=1
	var input=_actors(i,p,layout,eps)
	var twin=input.duplicate(true)
	var a=old.plan(input[i],"probe",q,input,30,1.2,68)
	var b=current.plan(twin[i],"probe",q,twin,30,1.2,68)
	if a.is_empty() or var_to_bytes(a)!=var_to_bytes(b) or input!=twin:
		return _fail("route "+layout)
	var obs=old._static
	if not _clear_legs(p,b.route,obs):return _fail("chord")
	if eps==0.:
		var key=str(i)+"/"+str(p.x)
		if cases.has(key):
			var prior=cases[key]
			if prior!=a.route:changed+=1
			if not _clear_legs(p,prior,obs):invalidated+=1
		cases[key]=b.route.duplicate(true)
	if layout=="empty":
		if b.route.size()!=1:return _fail("remove all")
		direct+=1
		return true
	if not old._have_start or not current._have_start or old._cached_start!=current._cached_start:
		return _fail("start cell "+layout)
	grid_count+=1
	if eps==0. and layout!="edge":
		tie_count+=1
		if old._cached_start!=Vector2i((p/A.STEP).floor()):return _fail("two-axis tie order")
	var nearest=_nearest(p,eps)
	if layout=="edge" and old._native.is_point_solid(nearest):
		if old._cached_start==nearest:return _fail("blocked nearest picked")
		blocked+=1
	elif old._cached_start!=nearest:return _fail("free nearest ignored")
	if not _same_grid(old._native,current._native):return _fail("main raster")
	# Adversarial second query with one temporary obstacle, then a different one.
	# Every extra grid must start clean. Neither query may change the main grid.
	for extra in [Vector3(.0,2.125,.76),Vector3(-1.25,4.0,1.01)]:
		var prev=old._static+[extra]
		var next=current._static+[extra]
		if not _same_grid(old._build_grid(prev),current._build_grid(next)):return _fail("detour raster")
		var path=old._grid(i,p,q,prev)
		if path!=current._grid(i,p,q,next):return _fail("detour route")
		if not path.is_empty() and path!=a.route.map(func(leg):return leg.to):rerouted+=1
	if not _same_grid(old._native,current._native):return _fail("main grid after temporary obstacles")
	return true
