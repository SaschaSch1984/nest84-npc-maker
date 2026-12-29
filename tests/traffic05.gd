extends SceneTree
# Diagnostic head-on requests and disk replay of real contention in the F5 host.
const Sim=preload("res://life/sim.gd")
const T=preload("res://life/traffic.gd")
var bad:=0
var checks:=0
var found={}
func _initialize():call_deferred("run")
func check(ok:bool,what:String):
	checks+=1
	if not ok:
		if bad<10:printerr("FAIL ",what)
		bad+=1

func opposed(left:String,right:String,crossing:bool):
	var s=Sim.new()
	s.setup(root)
	var lane=T.new()
	var pair={}
	for id in [left,right]:
		var a=s.actors[id]
		a.pos=Vector2(-4.3 if id==left else 4.3,1.10 if crossing else 2.1)
		a.dest=a.pos
		a.from=0
		a.action=""
		a.route=[]
		a.retries=0
		pair[id]=a
	var end=0
	for id in pair:
		var a=pair[id]
		var goal=Vector2(4.3 if id==left else -4.3,3.50) if crossing else Vector2(1.86 if id==left else -1.86,2.1)
		var req={}
		for second in 12:
			a.from=second*30
			req=lane.plan(a,"pass",goal,pair,a.from,1.3,30)
			if not req.is_empty():break
			a.retries+=1
		check(not req.is_empty(),"admission "+id)
		if req.is_empty():s.close();return
		a.merge(req,true)
		lane.refresh(a)
		end=maxi(end,a.arrive)
	check(pair[right].delay>0 or pair[right].route.size()>1,"yield around reserved stand or trajectory")
	if crossing:check(pair[right].contested,"time overlap")
	var gap=10.
	var prev={}
	for k in range(2*end+1):
		s.tick=k>>1
		var point=[]
		for id in pair:
			var p=s.sample(id,.5*(k%2)).pos
			check(p.distance_to(prev.get(id,p))<.025,"step")
			prev[id]=p
			point.append(p)
		gap=minf(gap,point[0].distance_to(point[1])-T.R[pair[left].i]-T.R[pair[right].i])
	check(end<=600 and gap>0.0,"head-on clearance")
	check(prev[left]==pair[left].dest and prev[right]==pair[right].dest,"arrivals")
	print("Crossing " if crossing else "Opposed ",left," / ",right,"   retries ",pair[right].retries,"   legs ",pair[right].route.size(),"   delay ",pair[right].delay,"   end ",end,"   gap m ",gap)
	s.close()

func step(s):
	if s.tick==360:check(s.choose("farming"),"career")
	s.advance()

func resume(s,what:String,id:String):
	if found.has(what):return
	found[what]=s.tick
	var path="user://qa05_%d_%s.bin"%[OS.get_process_id(),what]
	check(s.save_file(path),"save")
	var payload=FileAccess.get_file_as_bytes(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var loaded=Sim.new()
	loaded.setup(root)
	var ok=loaded.load_blob(payload)
	check(ok,"read "+what)
	if not ok:loaded.close();return
	check(loaded.snapshot()==s.snapshot(),"restore")
	for key in s.actors:check(loaded.sample(key,.5)==s.sample(key,.5),"restore pose")
	# The control continues in memory. Only the comparison arm rehydrates.
	var a=s.actors[id]
	var due=a.due if a.action!="" else -1
	var seq=s.ledger.seq[id]
	var until=maxi(s.tick+540,due+60)
	var original=s.tick
	var bad_data=s.snapshot()
	if due>=0:bad_data.actors[id].service+=1
	else:bad_data.actors[id].retries=-1
	var bytes=var_to_bytes(bad_data)
	var invalid=Sim.new()
	invalid.setup(root)
	check(not invalid.load_blob(invalid._hash(bytes)+bytes),"reject malformed "+what)
	invalid.close()
	while s.tick<until:
		step(s)
		step(loaded)
		check(s.actions==loaded.actions and loaded.sample(id,.25)==s.sample(id,.25),"tick continuity")
		if s.tick%30==0 or s.tick==due or s.tick==until:check(s.snapshot()==loaded.snapshot(),"host divergence")
		if s.tick<due:check(loaded.ledger.seq[id]==seq,"early credit")
		if s.tick==due:check(loaded.ledger.seq[id]==seq+1,"missing or duplicate")
	print("Disk ",what," ",id," at ",original," due ",due," through ",until," actions ",s.actions,"   ",JSON.stringify(s.snapshot()).sha256_text())
	loaded.close()

func run():
	check(T.R==preload("res://tests/body05.gd").EXPECTED,"calibration")
	for p in [["p1","p4"],["p4","p1"],["p10","p13"],["p13","p10"]]:
		for crossing in [false,true]:opposed(p[0],p[1],crossing)
	for what in ["departure","detour","queue","retry"]:
		var s=Sim.new()
		s.setup(root)
		while s.tick<5100 and not found.has(what):
			step(s)
			for id in s.actors:
				var a=s.actors[id]
				var match_state=false
				match what:
					"departure":match_state=a.action!="" and s.tick>a.from and s.tick<a.from+a.delay
					"detour":match_state=a.action!="" and a.contested and a.route.size()>1 and s.sample(id).moving
					"queue":match_state=a.action!="" and a.bay>=0 and s.tick>a.arrive and s.tick<a.service
					"retry":match_state=a.action=="" and a.retries>0
				if match_state:
					resume(s,what,id)
					break
		s.close()
		check(found.has(what),what)
	print("Traffic ",checks," checks, ",bad," failures")
	quit(int(bad>0))
