extends SceneTree
# Owner-side example using real Godot Node3D roots and the Maker's finite ledger.
const Boundary=preload("res://host06/boundary.gd")
const Ledger=preload("res://life/ledger.gd")
const Yard=preload("res://life/sim.gd")
const T=preload("res://life/traffic.gd")
const FARM=3
const SHEEP=10
const ID="p3"
const RADIUS=.40
var count:=0
var bad:=0

func _initialize():
	call_deferred("run")

func check(ok:bool,msg:String):
	count+=1
	if not ok:
		bad+=1
		if bad<10:printerr("FAIL ",msg)

func body(pos:Vector3)->Node3D:
	var n=Node3D.new()
	root.add_child(n)
	n.global_position=pos
	return n

func submit(ledger,h,handle:int,goal:Vector3)->Dictionary:
	if not ledger.can_commit(ID,"harvest","field"):return {}
	return h.prepare(handle,goal,"harvest","field",ledger.seq[ID]+1,Yard.TIME.harvest)

func attempt(ledger,h,token:int)->bool:
	return ledger.commit(ID,1,"harvest","field",h.tick,func(r):return h.matches(token,r))

func exercise()->Dictionary:
	var h=Boundary.new()
	var ledger=Ledger.new([{"id":ID,"species":"human","role_share":75,"master_id":"farming","life_stage":"adult"}])
	var opening=ledger.snapshot()
	var spot=Yard.new().spot("field",FARM)
	var goal=Vector3(spot.x,0,spot.y)
	var actor=body(Vector3(-1.87,0,spot.y))
	var handle=h.spawn(ID,actor,FARM)
	check(handle>0,"spawn farmer")
	check(h.spawn("alias",actor,FARM)==0,"node reuse")
	var draft=submit(ledger,h,handle,goal)
	check(draft.get("legs")==1,"initial direct route")

	# The host seals the destination after prepare but before admission.
	var block=body(goal)
	var closed=h.add_obstacle("barrier",block,RADIUS)
	check(closed>0 and not h.admit(draft.token),"stale draft")
	check(submit(ledger,h,handle,goal).is_empty(),"blocked destination")
	check(h.despawn(closed),"remove barrier")
	block.free()
	var stale=submit(ledger,h,handle,goal)
	check(h.despawn(handle),"remove farmer")
	var prior=handle
	handle=h.spawn(ID,actor,FARM)
	check(handle>prior and not h.despawn(prior) and not h.admit(stale.token),"reused ID, old generation")
	check(submit(ledger,h,prior,goal).is_empty(),"expired handle")
	var direct=submit(ledger,h,handle,goal)
	check(h.admit(direct.token),"reopen")
	var path=PackedVector3Array([actor.global_position])
	for k in 34:
		check(h.step(direct.token),"initial walk")
		path.append(actor.global_position)

	# Insert a real blocker on the remaining line and divert the new proposal.
	var anchor=actor.global_position
	check(anchor!=path[0],"in motion")
	var gate=body(Vector3(-5.20,0.,spot.y))
	var barrier=h.add_obstacle("barrier",gate,RADIUS)
	check(barrier>closed and not h.step(direct.token) and actor.global_position==anchor,"stop on changed geometry")
	var diversion=submit(ledger,h,handle,goal)
	check(diversion.get("legs",0)>1 and h.admit(diversion.token),"first detour")
	for k in 18:
		check(h.step(diversion.token),"walk before push")
		path.append(actor.global_position)

	# A physics owner writes a small, authoritative displacement. The adapter
	# neither applies the impulse nor moves the actor back onto the old track.
	actor.global_position+=Vector3(0.,0.,.032)
	path.append(actor.global_position)
	check(not h.step(diversion.token) and actor.global_position==path[-1],"stale step after physics")
	check(not h.admit(diversion.token) and submit(ledger,h,handle,goal).is_empty(),"unreconciled actor")
	check(h.acknowledge_push(handle),"swept displacement")
	var resumed=submit(ledger,h,handle,goal)
	check(h.admit(resumed.token),"resume at authoritative root")
	var overlapping=body(actor.global_position)
	check(h.spawn("sheep",overlapping,SHEEP)==0,"overlap rejected during staging")
	overlapping.free()
	var sheep=body(Vector3(-3.65,0.,2.55))
	var other=h.spawn("sheep",sheep,SHEEP)
	check(other>0 and not h.step(resumed.token),"live roster change")
	var with_sheep=submit(ledger,h,handle,goal)
	check(h.admit(with_sheep.token),"admit around sheep")
	check(h.despawn(other) and not h.step(with_sheep.token),"despawn invalidates")
	sheep.free()

	# Even an undeclared obstacle movement blocks admission until re-registration.
	var old=submit(ledger,h,handle,goal)
	gate.global_position+=Vector3(.02,0.,0.)
	check(not h.admit(old.token),"observed blocker drift")
	check(h.despawn(barrier),"drop stale blocker")
	barrier=h.add_obstacle("barrier",gate,RADIUS)
	check(barrier>0,"replace blocker")
	var task=submit(ledger,h,handle,goal)
	check(task.get("legs",0)>1 and h.admit(task.token),"safe detour")
	var minimum=INF
	for k in range(h.tick,task.due):
		if not h.step(task.token):
			check(false,"unexpected termination")
			break
		var point=actor.global_position
		var gap=gate.global_position.distance_to(Geometry3D.get_closest_point_to_segment(gate.global_position,path[-1],point))-RADIUS-T.R[FARM]
		minimum=minf(minimum,gap)
		check(gap>=T.PAD-.0001,"swept clearance")
		path.append(point)
		if h.tick==task.arrival:check(not attempt(ledger,h,task.token),"arrival is not work")
	check(h.ready(task.token) and actor.global_position==goal,"at real workstation")
	actor.global_position+=Vector3(.025,0.,0.)
	path.append(actor.global_position)
	check(not attempt(ledger,h,task.token) and not h.ready(task.token),"movement at transaction boundary")
	check(ledger.snapshot()==opening,"all stale work unpaid")
	check(h.acknowledge_push(handle),"acknowledge final displacement")
	var last=submit(ledger,h,handle,goal)
	check(h.admit(last.token) and last.due-last.arrival==Yard.TIME.harvest,"restart service")
	for k in range(h.tick,last.due):
		if not h.step(last.token):
			check(false,"failed to resume")
			break
		path.append(actor.global_position)
	var peak=0.
	for i in range(1,path.size()):peak=maxf(peak,path[i-1].distance_to(path[i]))
	check(peak<=Boundary.STEP_LIMIT and path.size()==h.tick+1,"no snap or lost sample")
	check(h.ready(last.token) and attempt(ledger,h,last.token),"host commit")
	check(h.finish(last.token) and not h.ready(last.token) and not attempt(ledger,h,last.token),"close and no duplicate")
	check(ledger.seq[ID]==1 and ledger.stock.standing==47 and ledger.cargo[ID]=="grain","one crop")
	check(ledger.xp.totals(ID).role==3 and ledger.xp.totals(ID).individual==1,"one credit")
	var digest=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(path.to_byte_array())
	var summary={"ticks":h.tick,"path_sha256":digest.finish().hex_encode(),"detour_legs":task.legs,
		"min_gap_m":minimum,"max_step_m":peak,"bookings":ledger.seq[ID],"stock":ledger.stock.standing,"xp":ledger.xp.totals(ID)}
	actor.free()
	gate.free()
	return summary

func unsafe_push():
	var h=Boundary.new()
	var a=body(Vector3(-2,0.,2))
	var b=body(Vector3(-3.11,0.,2))
	var ah=h.spawn(ID,a,FARM)
	var bh=h.spawn("sheep",b,SHEEP)
	check(ah>0 and bh>0,"two distinct participants")
	a.global_position+=Vector3(-.03,0.,0.)
	var truth=a.global_position
	check(not h.acknowledge_push(ah) and truth==a.global_position,"reject short push into clearance margin")
	check(h.prepare(ah,Vector3(-2,0,4),"harvest","field",1,92).is_empty(),"block unsafe proposal")
	a.free()
	b.free()

func fail_closed():
	var h=Boundary.new()
	var actor=body(Vector3(-2,0.,2))
	var id=h.spawn(ID,actor,FARM)
	var target=Vector3(-5,0.,2)
	var draft=h.prepare(id,target,"harvest","field",1,92)
	check(h.admit(draft.token),"initial negative case")
	actor.global_position+=Vector3(-.2,0.,0.)
	var truth=actor.global_position
	check(not h.acknowledge_push(id) and not h.step(draft.token) and actor.global_position==truth,"large unsolicited displacement held")
	check(h.prepare(id,target,"harvest","field",1,92).is_empty(),"must resolve externally")
	actor.free()
	check(not h.step(draft.token) and h.despawn(id),"destroyed root fails closed")

func changed_footprint():
	var h=Boundary.new()
	var a=body(Vector3(-2,0.,2))
	var b=body(Vector3(-4,0.,2))
	var ah=h.spawn(ID,a,FARM)
	b.scale=Vector3.ONE*1.1
	check(h.add_obstacle("barrier",b,.24)==0,"reject scaled blocker")
	b.scale=Vector3.ONE
	var bh=h.add_obstacle("barrier",b,.24)
	var d=h.prepare(ah,Vector3(-2,0,4),"harvest","field",1,92)
	check(bh>0 and not d.is_empty() and h.admit(d.token),"initial shape accepted")
	b.scale=Vector3.ONE*2
	check(not h.step(d.token) and not h.ready(d.token),"changed footprint invalidates motion")
	b.scale=Vector3.ONE
	check(not h.admit(d.token) and not h.step(d.token),"restoration cannot revive stale work")
	a.free()
	b.free()

func run():
	var first=exercise()
	var second=exercise()
	check(first==second,"deterministic replay")
	fail_closed()
	unsafe_push()
	changed_footprint()
	print("Host 06 ",JSON.stringify(first))
	print("Two runs plus invalid state · checks ",count," · failures ",bad)
	quit(int(bad>0))
