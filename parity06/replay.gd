extends SceneTree
# Correctness gate only. No timing data is taken in this instrumented run.
const Sim = preload("res://life/sim.gd")
const Previous = preload("res://parity06/reference05.gd")
const Current = preload("res://life/traffic.gd")
const PINS = {
	"parity06/reference05.gd":"2e5f55e5ba50f3c3c4c7b8d9414d174e1d38d3490ff37d8d7d1e32ed59dae386",
	"life/sim.gd":"ad4eea115d9b59bfcd94b81e70bb6c45df667f02250954be7592e0b09c0e9d46",
	"life/ledger.gd":"e9891ce302d0d69cb474b13b1e21ab0197bced9f85231a827c93598dabe2afd2",
	"life/masters.json":"0e1fabf52c70339e2145a8e25914e35e27c1f8b1576b360571de7e2cd3a3b8cf",
	"life/provider.gd":"0138f9d4dee1f3c1cb17513a42a3f2553f971dd7f04e62c88cd45f7d4eb9656a",
	"core/generator.gd":"bfb6cac6507d857344fcaa0d00ca776023b26d4885f069c7b70684acac8229f5",
	"core/heritage.gd":"21edd3e3ce24abc480454e8041a704ef97d8aff19d71c0d42530f43f84de9572",
	"core/knowledge.gd":"40df808a473cf886e8b99ced62f02317b9c3d7f999c8595475a28cfba9aab526",
	"core/scheduler.gd":"aa2f80fea3b786906a3b421fffe49f926b09dc02a8a750ab451812ceb79da85e",
	"core/writer.gd":"a69f62251409e87f5912a13a6e46b5eee2b576d975162676b0a1a68c53356120",
	"population/development.gd":"4f0a212d7b24789f4c13377eff4f53aa835b24f5c1e42170ecaafec77071831f"
}
# Expected digests for the synthetic yard using JSON.stringify.
const EXPECTED_LEDGER = "4c03633fbd48ffd331b87bc2c626b4c59313c60e06de5eaa092c3fe3384e7e6c"
const EXPECTED_RECEIPTS = "593090277be3c1dc55d7573827d26fbfc4e70f28aebb79b339bf93e77a30ebf7"
const EXPECTED_HOST = "cc0f8613093a6698ad78dfdfe0cb83a1152f10104f4679e4efb752efe87b7b72"
const RESTORES = [427,539,1020,4949,4950]

func _initialize():
	call_deferred("_run")

func _fail(reason:String,k:int=-1)->bool:
	printerr("PARITY_FAIL ",reason," tick ",k)
	return false

func _run():
	for file in PINS:
		if FileAccess.get_sha256("res://"+file)!=PINS[file]:
			_fail("source pin "+file)
			quit(1)
			return
	var before=[Previous.R,Previous.PAD,Previous.PERIOD,Previous.CAP,Previous.STEP,Previous.WELL]
	var after=[Current.R,Current.PAD,Current.PERIOD,Current.CAP,Current.STEP,Current.WELL]
	if before!=after or Previous==Current:
		_fail("traffic constants or isolation")
		quit(1)
		return
	print("PARITY_PINS ",PINS.size()," ref ",PINS["parity06/reference05.gd"]," production ",FileAccess.get_sha256("res://life/traffic.gd"))
	for course in ["farming","forestry","processor",""]:
		var left=_new_host(true)
		var right=_new_host(false)
		var ok=_compare(left,right,course,5100 if course=="farming" else 1200)
		left.close()
		right.close()
		if not ok:
			quit(1)
			return
	print("PARITY_OK")
	quit(0)

func _new_host(use_previous:bool):
	var s=Sim.new()
	if use_previous:
		s.traffic=Previous.new()
	s.setup(root,false)
	return s

func _cross_load(left,right,branches:Array)->bool:
	# Two extra copies branch off. Neither live arm ever gets a reset.
	var a=_new_host(true)
	var b=_new_host(false)
	if not a.load_blob(right.encode()) or not b.load_blob(left.encode()):
		a.close()
		b.close()
		return _fail("cross-load",left.tick)
	branches.append({"old":a,"new":b,"start":left.tick})
	return true

func _branch_check(branches:Array,control,k:int)->bool:
	for branch in branches.duplicate():
		for s in [branch.old,branch.new]:
			if k>branch.start:s.advance()
			if s.snapshot()!=control.snapshot():return _fail("cross-load state",k)
			for row in control.rows:
				if s.sample(row.id,.5)!=control.sample(row.id,.5):
					return _fail("cross-load pose "+row.id,k)
		if k-branch.start==150:
			branch.old.close()
			branch.new.close()
			branches.erase(branch)
	return true

func _compare(left,right,course:String,end:int)->bool:
	if left.traffic.get_script()!=Previous or right.traffic.get_script()!=Current or left.traffic==right.traffic:
		return _fail("planner selection")
	if left.rows.size()!=14 or left.rows!=right.rows:
		return _fail("fixture")
	var ordered=[]
	var unique={}
	var trace=HashingContext.new()
	trace.start(HashingContext.HASH_SHA256)
	var gaps=0
	var min_gap=INF
	var samples=0
	var loaded=0
	var branches=[]
	var holds=0
	var bays=0
	var reservations=0
	var max_step=0.
	var previous={}
	var snapshots=0
	var input=course if course!="" else "defer"
	for k in range(end+1):
		if k>0:
			left.advance()
			right.advance()
		if k==360 and course!="":
			if not left.choose(course) or not right.choose(course):
				return _fail("choice",k)
		if left.tick!=k or right.tick!=k or left.rows!=right.rows:
			return _fail("clock or profiles",k)
		if left.actors!=right.actors:
			for id in left.actors:
				if left.actors[id]!=right.actors.get(id):
					return _fail("actor or reservation "+id,k)
			return _fail("actor set",k)
		# Compare the entire save projection, including the bounded ledger and memory.
		if left.snapshot()!=right.snapshot():
			return _fail("host state "+input,k)
		snapshots+=1
		if left.actions>ordered.size():
			var n=left.actions-ordered.size()
			if n>left.ledger.history.size():return _fail("lost events",k)
			var events=left.ledger.history.slice(-n)
			if var_to_bytes(events)!=var_to_bytes(right.ledger.history.slice(-n)):
				return _fail("receipt payload or order",k)
			for event in events:
				var key=event.id+"/"+str(event.sequence)
				if unique.has(key) or event.tick!=k:return _fail("duplicate or misdated event",k)
				unique[key]=true
				ordered.append(event.duplicate(true))
		if left.actions!=ordered.size():return _fail("event count",k)
		var slots={}
		for id in right.actors:
			var a=right.actors[id]
			if a.action=="":continue
			if a.from==k:reservations+=1
			if a.bay>=0 and a.service<=k and k<a.due:
				var slot=a.station+"/"+str(a.bay)
				if slots.has(slot) or a.bay>=Previous.CAP.get(a.station,0):
					return _fail("invalid or double service "+slot,k)
				slots[slot]=true
				bays+=1
		# The final whole tick ends the interval. Probe the midpoint of every preceding tick.
		for phase in (1 if k==end else 2):
			var points=PackedVector2Array()
			var frame=[]
			var candidate=[]
			for i in 14:
				var id=left.rows[i].id
				var a=left.sample(id,.5*phase)
				var b=right.sample(id,.5*phase)
				if a!=b:return _fail("pose "+id+" phase "+str(phase),k)
				var pos:Vector2=b.pos
				if not pos.is_finite() or not is_finite(b.yaw):return _fail("non-finite sample",k)
				if b.waiting:
					holds+=1
					if b.moving or b.work!=0.:return _fail("work while waiting",k)
				max_step=maxf(max_step,pos.distance_to(previous.get(id,pos)))
				previous[id]=pos
				for j in i:
					var d=pos.distance_to(points[j])-Previous.R[i]-Previous.R[j]
					if d<0.:return _fail("clearance "+id+" / "+left.rows[j].id,k)
					min_gap=minf(min_gap,d)
					gaps+=1
				points.append(pos)
				frame.append(a)
				candidate.append(b)
				samples+=1
			var bytes=var_to_bytes(candidate)
			if bytes!=var_to_bytes(frame):return _fail("pose bytes",k)
			trace.update(bytes)
		if course=="farming" and k in RESTORES:
			if not _cross_load(left,right,branches):return false
			loaded+=1
		if not branches.is_empty() and not _branch_check(branches,left,k):return false
	if not branches.is_empty():return _fail("unfinished replay",end)
	if max_step>.024 or right.career!=course or holds==0 or bays==0:
		return _fail("continuity or coverage",end)
	var host=JSON.stringify(right.snapshot()).sha256_text()
	var ledger=JSON.stringify(right.ledger.snapshot()).sha256_text()
	var receipts=JSON.stringify(ordered).sha256_text()
	if course=="farming":
		if ledger!=EXPECTED_LEDGER or host!=EXPECTED_HOST or receipts!=EXPECTED_RECEIPTS or ordered.size()!=249:
			return _fail("historical digest",end)
	print("PARITY_CASE ",JSON.stringify({"course":input,"end_tick":end,"snapshots":snapshots,
		"sample_pairs":samples,"pose_sha256":trace.finish().hex_encode(),"pair_clearances":gaps,
		"min_gap_m":min_gap,"max_half_tick_step_m":max_step,"reservation_starts":reservations,
		"waiting_samples":holds,"bay_ticks":bays,"cross_load_pairs":loaded,"receipts":ordered.size(),
		"all_events":receipts,"ledger":ledger,"final_state":host}))
	return true
