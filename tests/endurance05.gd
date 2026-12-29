extends SceneTree
# Long deterministic liveness run including times when finite food is gone.
const Sim=preload("res://life/sim.gd")
class Audit:
	extends "res://life/sim.gd"
	var exhausted={}
	var errors=0
	func _complete(id:String):
		var action=actors[id].action
		var stock_key={"eat":"meal","graze":"grass","bake":"grain","harvest":"standing","chop":"timber"}.get(action,"")
		var empty=stock_key!="" and ledger.stock[stock_key]==0
		var old=ledger.snapshot() if empty else {}
		var before=rejected
		var prev=ledger.seq[id]
		super._complete(id)
		if empty:
			exhausted[action]=exhausted.get(action,0)+1
			if rejected!=before+1 or ledger.snapshot()!=old:errors+=1
		elif rejected!=before or ledger.seq[id]!=prev+1:errors+=1

var bad:=0
func _initialize():call_deferred("run")
func run():
	var long_run=OS.get_cmdline_user_args().has("--deplete")
	var seconds=2880 if long_run else 720
	for job in (["farming",""] if long_run else ["farming","forestry","processor",""]):
		var sim=Audit.new()
		sim.setup(root)
		var walk=0
		var queue=0
		var retries=0
		var worst=0

		var max_gap=0

		var failure=0
		var stalled=""

		var last_activity={}
		var actor_wait=0
		var slow=""
		for id in sim.actors:last_activity[id]=0
		var exhausted_at=-1
		var depleted_seq={}
		for sec in seconds:
			if sec==12 and job!="":sim.choose(job)
			var before=sim.actions
			sim.advance(30)
			if before==sim.actions:worst+=1
			else:
				worst=0
				for rec in sim.ledger.history.slice(before-sim.actions):
					if rec.tick-last_activity[rec.id]>actor_wait:
						actor_wait=rec.tick-last_activity[rec.id]
						slow=rec.id
					last_activity[rec.id]=rec.tick
			max_gap=maxi(max_gap,worst)
			for id in sim.actors:
				var a=sim.actors[id]
				if sim.tick-last_activity[id]>actor_wait:
					actor_wait=sim.tick-last_activity[id]
					slow=id
				if a.retries>retries:
					retries=a.retries
					stalled=id+" @"+str(sim.tick)
				if a.action!="" and a.from==sim.tick:
					walk=maxi(walk,a.due-a.from)
					queue=maxi(queue,a.delay+a.service-a.arrive)
			if exhausted_at<0 and sim.ledger.stock.standing==0 and sim.ledger.stock.timber==0 and sim.ledger.stock.grass==0:
				exhausted_at=sec+1
				depleted_seq=sim.ledger.seq.duplicate()
			if sec%7==0:
				var clone=Sim.new()
				clone.setup(root)
				if not clone.load_blob(sim.encode()) or clone.snapshot()!=sim.snapshot():
					failure+=1
					if failure<4:print("Reload failure ",sim.tick)
				clone.close()
		var post=[]
		for id in depleted_seq:post.append(sim.ledger.seq[id]-depleted_seq[id])
		if long_run and (post.is_empty() or post.min()==0):bad+=1
		print(JSON.stringify({"course":job,"seconds":seconds,"all_sources_empty_at_s":exhausted_at,"min_post_depletion":post.min() if post.size() else null,"rejected":sim.rejected,"empty_inputs":sim.exhausted,"invalid_commits":sim.errors,"receipts":sim.actions,"max_reservation_ticks":walk,"max_wait_ticks":queue,"consecutive_retries":retries,"retry_actor":stalled,"global_gap_s":max_gap,"max_individual_ticks":actor_wait,"individual":slow,"remaining":sim.ledger.stock,"min_seq":sim.ledger.seq.values().min(),"reload_failures":failure}))
		if sim.errors or failure or max_gap>=60 or retries>=120 or actor_wait>4320 or sim.ledger.seq.values().min()==0:bad+=1
		sim.close()
	quit(int(bad>0))
