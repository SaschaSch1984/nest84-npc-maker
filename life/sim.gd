extends RefCounted
## A deterministic courtyard host. No Nodes, physics or camera needed to advance time.
const Ledger=preload("res://life/ledger.gd")
const Scheduler=preload("res://core/scheduler.gd")
const Gen=preload("res://core/generator.gd")
const Heritage=preload("res://core/heritage.gd")
const HZ=30
const BIRTH=360
const POINTS={"home":Vector2(-6,-3.6),"school":Vector2(0,-3.6),"store":Vector2(6,-3.6),"field":Vector2(-7,0),"wood":Vector2(7,0),"well":Vector2.ZERO,"pasture":Vector2(-5,4),"pasture2":Vector2(4,4)}
const NAMES=["Linn","Timo","Edda","Kaja","Ben","Jule","Sil","Ivo","Pia","Ari","Flocke","Klee","Mohn","Bork"]
const ROLES=["schoolchild","forestry","processor","farming","forestry","animal_husbandry","hunting","scholar","schoolchild","farming"]
const AGES=[14,43,39,26,32,28,33,69,9,54]
const START=[Vector2(-5,-3.4),Vector2(3.2,0),Vector2(1.5,-3.8),Vector2(-5,2.1),Vector2(6.7,-2.8),Vector2(-3,3.55),Vector2(2.4,-2.6),Vector2(-3.3,-1.7),Vector2(-6.3,-2.4),Vector2(-3.6,.55),Vector2(-4.2,3.8),Vector2(-5.48,4.07),Vector2(-6.4,3.45),Vector2(-6.68,5.48)]
const CHOICE=["processor","forestry","farming"]
const WELL=Vector2(0,-1.05)
const TIME={"graze":108,"follow":30,"herd":166,"chop":105,"harvest":92,"study":142,"teach":167,"sleep":330,"visit":105,"apprentice":134,"rest":129,"bake":148}
class LocalRules:
	extends RefCounted
	func validate_batch(batch:Array,_external:bool)->bool:
		var seen={}
		for r in batch:
			if seen.has(r.id) or r.role_share!=75 or r.combat_active:return false
			seen[r.id]=true
		return seen.size()==14

var rows:Array=[]
var actors:Dictionary={}
var q=Scheduler.new(LocalRules.new())
var memory=preload("res://core/knowledge.gd").new()
var provider=preload("res://life/provider.gd").new()
var masters:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://life/masters.json"))
var ledger
var tick:=0
var career:=""
var interests:Dictionary={"processor":3,"forestry":1,"farming":1}
var meadow:="pasture"
var rejected:=0
var actions:=0
var traffic=preload("res://life/traffic.gd").new()
var retries:=0
var ticket:=0

func setup(parent:Node,native:=false):
	var g=Gen.new()
	for i in 14:
		var r:Dictionary=g.generate(1,9300+i)[0] if i<10 else g.animal("ox" if i==13 else "sheep",i,84)
		r.id="p"+str(i)
		r.first_name=NAMES[i]
		r.last_name=""
		r.parent_a="p1" if i==0 else ("p9" if i==8 else "")
		r.parent_b="p2" if i==0 else ""
		r.family_role="member"
		r.age=AGES[i] if i<10 else (1 if i==11 else 5)
		r.sex="f" if i in [0,2,3,5,8] else "m"
		r.household_id="yard"+str([0,0,0,1,1,2,2,3,4,4,5,5,5,5][i])
		r.combat_class=""
		Heritage.neutral(r,[0,0,1,4,3,5,6,2,1,7,0,0,0,0][i])
		g.sync_role(r)
		if i<10:
			r.master_id=ROLES[i]
			r.profession_id=ROLES[i]
			r.task_kind=masters[r.master_id]
		rows.append(r)
		actors[r.id]={"i":i,"start":START[i],"pos":START[i],"dist":0.0,"yaw":0.0,
			"hunger":.81 if i==4 else i*.031,"thirst":.81 if i==9 else i*.018,"fatigue":i*.012,
			"action":"","station":"","reason":"","from":0,"arrive":0,"due":0,"route":[],"seq":0,
			"role":0,"individual":0,"last":"","where":"pasture" if i>=10 else "",
			"dest":START[i],"service":0,"delay":0,"bay":-1,"contested":false,"alternate":false,
			"ticket":0,"retries":0}
	ledger=Ledger.new(rows)
	_register()
	provider.start(parent,rows,native)
	memory.observe("p0","interest","processor","p0",0)
	memory.observe("p1","trade","forestry","p1",0)
	memory.share("p1","p0","trade",0,_related)
	memory.observe("p6","tracks","wood","p5",0,15*HZ)
	_decide()

func _register():
	var ok=q.register(rows)
	assert(ok)
	q.set_near(actors.keys())

func _related(a,b,topic)->bool:
	return topic=="trade" and rows[actors[a].i].household_id==rows[actors[b].i].household_id

func hour()->float:
	return fposmod(7.0+tick/(HZ*6.0),24.)

func offers()->Array:
	if tick<BIRTH or career!="":return []
	var ideas=[]
	var family=memory.recall("p0","trade",tick).get("fact","")
	for job in CHOICE:
		ideas.append({"job":job,"points":interests[job]+(2 if job==family else 0),"family":job==family})
	ideas.sort_custom(func(a,b):return a.points>b.points)
	return ideas

func choose(job:String)->bool:
	if job not in CHOICE or offers().is_empty():return false
	career=job
	var r=rows[0]
	r.master_id="apprentice"
	r.task_kind=masters.apprentice
	r.profession_id=job
	q._profiles[r.id]=r.duplicate(true)
	memory.observe(r.id,"training",job,r.id,tick)
	return true

func _context(id:String,_near:bool)->Dictionary:
	var a=actors[id]
	var food=ledger.stock.grass if a.i>=10 else ledger.stock.meal
	return {"hour":hour(),"hunger":a.hunger if food>0 else 0.,"thirst":a.thirst,"fatigue":a.fatigue,"herd_separated":a.i>=10 and a.where!=meadow}

func _decide():
	q._groups[0].sort_custom(func(x,y):
		var a=actors[x]
		var b=actors[y]
		if a.retries==b.retries:return a.i<b.i
		return a.retries>b.retries)
	q.step(tick/HZ,_context,func(p):return actors[p.id].action=="",_submit)

func _submit(p:Dictionary)->bool:
	var a=actors[p.id]
	var r=rows[a.i]
	var animal:bool=a.i>=10
	var action:String=p.action
	var away:bool=a.where!=meadow
	var ready:=true
	for j in range(10,14):
		if actors[rows[j].id].where!=meadow:ready=false
	var key:String={"farming":"standing","forestry":"timber","processor":"grain"}.get(r.master_id,"grass")
	var state={"carrying":ledger.cargo[r.id]!="","known":not memory.recall(r.id,"tracks",tick).is_empty(),
		"supplies":ledger.stock[key]>0,"herd_ready":ready,"animal":animal,"away":away}
	if p.reason in ["role","herd","individual","leisure"]:
		if animal:
			action=provider.choose(r.id,r.master_id,state)
			if p.reason=="individual" and not away:action="follow"
		elif p.reason in ["individual","leisure"]:
			action="visit" if p.action=="socialize" or r.parent_a!="" else "hobby"
		elif r.life_stage=="child":
			action="apprentice" if r.master_id=="apprentice" else "study"
		elif r.master_id=="scholar":
			action="teach"
		else:
			action=provider.choose(r.id,r.master_id,state)
	if not Ledger.RULES.has(action):return false
	var place:String=Ledger.RULES[action][0]
	if place=="pasture":
		place=meadow
		if action=="herd":place="pasture2" if meadow=="pasture" else "pasture"
	if not ledger.can_commit(r.id,action,place):
		# A shortage defers the unmet need. It cannot create a receipt for food.
		if action=="eat" and r.master_id=="processor" and ledger.can_commit(r.id,"bake","store"):
			action="bake"
		elif action=="eat" and state.carrying:
			action="deliver"
		else:return false
	var plan=traffic.plan(a,place,spot(place,a.i),actors,tick,_speed(a.i),_duration(p.id,action))
	if plan.is_empty():
		retries+=1
		a.retries+=1
		return false
	if action=="herd":meadow=place
	if p.reason in ["role","individual"]:a[p.reason]+=1
	a.reason=p.reason
	a.action=action
	a.station=place
	a.from=tick
	a.seq=ledger.seq[p.id]+1
	ticket+=1
	a.ticket=ticket
	a.retries=0
	a.merge(plan,true)
	a.due=a.service+_duration(p.id,action)
	traffic.refresh(a)
	return true

func _duration(id:String,action:String)->int:
	var practice:int=ledger.xp.totals(id).get("role",0)
	var reduction:int=mini(20,practice/3) if action in Ledger.CREDIT else 0
	return TIME.get(action,68)-reduction

func _speed(i:int)->float:
	return 1.42 if i>=10 else (1.04 if rows[i].life_stage!="adult" else 1.32)

func spot(place:String,i:int)->Vector2:
	var offset=Vector2((i%5-2)*1.045+(.46 if place=="home" else -.46),floori(i/5.)*2.19-.30)
	if place=="home" and i>=10:
		return [Vector2(-6.,.2),Vector2(-4.68,.22),Vector2(-3.45,.31),Vector2(-4.80,2.1)][i-10]
	match place:
		"pasture","pasture2":offset=[Vector2(2.15,-1.0),Vector2(.72,-.85),Vector2(-.62,-.69),Vector2(-1.88,-1.1),Vector2(0.,1.43)][i-9 if i>=10 else 0]
		"field","wood":offset=Vector2(0,1.04*([1,4,6].find(i)-1) if place=="wood" else (-.65 if i==3 else .65))
		"school":offset=Vector2({0:-1.,7:0.,8:1.}.get(i,0.),0.)
		"well":offset=Vector2.from_angle((i*5%14)*TAU/14.)*(1.31 if i%2==0 else 2.19)+WELL
	return POINTS[place]+offset

func sample(id:String,partial:=0.0)->Dictionary:
	var a=actors[id]
	var t=tick+clampf(partial,0.,.99999)
	var pos:Vector2=a.pos
	var dist:float=a.dist
	var yaw:float=a.yaw
	var moving:=false
	var along:=0.
	var length_m:=0.
	var weight:=0.0
	var arc:=0.
	var turn:=0.
	for s in a.route:
		if t<s.from:break
		var d:Vector2=s.to-pos
		var next_yaw=atan2(d.x,d.y)
		if t<s.go:
			turn=(t-s.from)/(s.go-s.from)
			arc=angle_difference(yaw,next_yaw)
			yaw+=arc*smoothstep(0.,1.,turn)
			break
		yaw=next_yaw
		var sec:float=s.end-s.go
		var f=clampf((t-s.go)/sec,0.,1.)
		var ramp=minf(.42,10./sec)
		var u:float=traffic.progress(s,t)
		dist+=d.length()*u
		pos=s.to if t>=s.end else pos+d*u
		if t<s.end:
			moving=true
			along=d.length()*u
			length_m=d.length()
			weight=smoothstep(0.,ramp,minf(f,1.-f))
			break
	var work=0. if moving or a.action=="" else clampf((t-a.service)/maxf(1.,a.due-a.service),0.,1.)
	if work>0.:
		var facing:float={"wood":1.55,"field":-1.55,"school":0.6,"store":-.55,"home":.45,"well":PI}.get(a.station,yaw)
		turn=clampf((t-a.service)/23.,0.,1.)
		arc=angle_difference(yaw,facing)
		yaw+=arc*smoothstep(0.,1.,turn)
	var waiting=a.action!="" and (t<a.from+a.delay or (t>=a.arrive and t<a.service))
	return {"waiting":waiting,"arc":arc,"turn":turn,"along":along,"length":length_m,"pos":pos,"distance":dist,"yaw":yaw,"moving":moving,"weight":weight,"work":work,"action":a.action}

func _allow(receipt:Dictionary)->bool:
	var a=actors[receipt.id]
	return a.action==receipt.action and a.station==receipt.station and receipt.tick==tick and tick==a.due and tick>a.service and receipt.sequence==a.seq and sample(receipt.id).pos.distance_to(a.dest)<.002

func _complete(id:String):
	var a=actors[id]
	var pose=sample(id)
	if ledger.commit(id,a.seq,a.action,a.station,tick,_allow):
		actions+=1
		a.last=a.action
		a.where=a.station
		match a.action:
			"drink":a.thirst=.03
			"eat","graze":a.hunger=.04
			"sleep","rest":a.fatigue=.02
			"study","apprentice":
				if id=="p0":
					var fav=career if career!="" else memory.recall(id,"interest",tick).get("fact","farming")
					interests[fav]+=1
					memory.observe(id,"lesson",fav,"p7",tick)
			"visit":
				if rows[a.i].master_id=="hunting":memory.observe(id,"tracks","wood","p5",tick,24*HZ)
				if rows[a.i].parent_a!="":memory.share(rows[a.i].parent_a,id,"trade",tick,_related)
		memory.observe(id,"last",a.action,a.station,tick)
	else:rejected+=1
	a.dist=pose.distance
	a.pos=pose.pos
	a.yaw=pose.yaw
	a.route=[]
	a.action=""
	traffic.refresh(a)

func advance(n:int=1):
	for _k in n:
		tick+=1
		for id in actors:
			var a=actors[id]
			if a.action!="" and a.due==tick:_complete(id)
		if tick%HZ==0:
			if tick==BIRTH:
				rows[0].age=15
				q._profiles.p0.age=15
			for a in actors.values():
				a.hunger=minf(.99,a.hunger+.011)
				a.thirst=minf(.99,a.thirst+.014)
				a.fatigue=minf(.99,a.fatigue+.006)
			_decide()

func close():
	provider.close()

# Neutral fixture. Preserve travel legs, in-flight work, intent phases and receipts together.
const SCHEMA="nest84.courtyard/2"
func snapshot()->Dictionary:
	return {"schema":SCHEMA,"tick":tick,"actors":actors,"career":career,"interests":interests,"memory":memory._books,
		"recent":q._recent,"shares":q._shares,"batch":q._batch,"cursor":q._cursor,"ledger":ledger.snapshot(),
		"meadow":meadow,"actions":actions,"rejected":rejected,"ticket":ticket,"retries":retries}.duplicate(true)

func _hash(data:PackedByteArray)->PackedByteArray:
	var sha=HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(data)
	return sha.finish()

func encode()->PackedByteArray:
	var data=var_to_bytes(snapshot())
	return _hash(data)+data

# Load only local owner-produced snapshots, never remote or untrusted files.
# Called on a new setup() instance. Dispose of the candidate on false.
func load_blob(blob:PackedByteArray)->bool:
	if tick!=0 or blob.size()<36 or blob.size()>1000000:return false
	var data=blob.slice(32)
	if _hash(data)!=blob.slice(0,32):return false
	var s=bytes_to_var(data)
	if not s is Dictionary or s.get("schema")!=SCHEMA or s.keys()!=snapshot().keys():return false
	if not s.tick is int or s.tick<0 or s.tick>=Ledger.ENTITY_LIMIT or s.meadow not in ["pasture","pasture2"]:return false
	if not s.actors is Dictionary or s.actors.keys()!=actors.keys() or not s.ledger is Dictionary:return false
	if s.career!="" and (s.career not in CHOICE or s.tick<BIRTH):return false
	tick=s.tick
	if tick>=BIRTH:rows[0].age=15
	if s.career!="" and not choose(s.career):return false
	_register()
	if not ledger.restore(s.ledger):return false
	var n=0
	var used={}
	var pending_retries=0
	if not s.ticket is int or not s.retries is int or s.retries<0 or s.ticket<0:return false
	for id in actors:
		var a=s.actors[id]
		if not a is Dictionary or a.keys()!=actors[id].keys() or a.i!=actors[id].i:return false
		if not a.pos is Vector2 or not a.pos.is_finite() or not a.route is Array or a.route.size()>14:return false
		if not a.ticket is int or a.ticket<0 or a.ticket>s.ticket or (a.ticket>0 and used.has(a.ticket)):return false
		used[a.ticket]=true
		if not a.retries is int or a.retries<0 or (a.action!="" and a.retries!=0):return false
		pending_retries+=a.retries
		if pending_retries>s.retries:return false
		if not a.dest is Vector2 or not a.dest.is_finite():return false
		if a.action!="":
			if not Ledger._station(a.action,a.station) or a.seq!=ledger.seq[id]+1:return false
			if a.from>tick or a.due<=tick or a.arrive>=a.due:return false
			if not traffic.valid(a,a.station,spot(a.station,a.i),_speed(a.i)):return false
			if a.due-a.service!=_duration(id,a.action):return false
		elif not a.route.is_empty() or a.pos.distance_to(a.dest)>.001:return false
		n+=ledger.seq[id]
	if n!=s.actions or not traffic.safe_snapshot(s.actors,tick):return false
	ticket=s.ticket
	retries=s.retries
	traffic.rebuild(s.actors)
	actors=s.actors
	interests=s.interests
	memory._books=s.memory
	q._recent=s.recent
	q._shares=s.shares
	q._cursor=s.cursor
	q._batch=s.batch
	meadow=s.meadow
	rejected=s.rejected
	actions=n
	return true

func save_file(path:String)->bool:
	var tmp=path+".writing"
	var out=FileAccess.open(tmp,FileAccess.WRITE)
	if not out:return false
	var blob=encode()
	if not out.store_buffer(blob):return false
	out.close()
	if FileAccess.get_file_as_bytes(tmp)!=blob:return false
	var dir=DirAccess.open(path.get_base_dir())
	if not dir:return false
	if dir.file_exists(path) and dir.rename(path,path+".prev")!=OK:return false
	if dir.rename(tmp,path)!=OK:
		if dir.file_exists(path+".prev"):dir.rename(path+".prev",path)
		return false
	return true
