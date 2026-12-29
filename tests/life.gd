extends SceneTree
const Sim=preload("res://life/sim.gd")
var checks:=0
var bad:=0
func check(ok:bool,what:String):
	checks+=1
	if not ok:
		if bad<10:printerr("FAIL ",what)
		bad+=1
func _initialize():call_deferred("run")
func run():
	var sim=Sim.new()
	var native=OS.get_cmdline_user_args().has("--native")
	sim.setup(root,native)
	check(sim.masters.size()==32 and sim.rows.size()==14,"catalogue")
	check(not sim.choose("processor"),"before birthday")
	var twins=[]
	var past={}
	var peak=0.
	var clearance=100.
	var events={}
	var complete_log=[]
	var last=0
	var seen={}
	var travel=false
	var working=false
	for i in 5100:
		if i==360:
			check(sim.rows[0].age==15 and sim.offers().size()==3 and sim.offers()[0].job=="processor","interest")
			check(sim.offers()[1].family and sim.offers()[1].points==3,"household")
			for choice in ["forestry",""]:
				var alt=Sim.new()
				alt.setup(root)
				check(alt.load_blob(sim.encode()),"birthday load")
				if choice!="":check(alt.choose(choice),"free choice")
				alt.advance(600)
				check(alt.career==choice and (alt.ledger.counts.p0.get("apprentice",0)>0)==(choice!=""),"deferral")
				alt.close()
			check(sim.choose("farming") and not sim.choose("processor"),"explicit alternative")
		if i in [479,1301,2523,3188]:
			var clone=Sim.new()
			clone.setup(root)
			var blob=sim.encode()
			if clone.load_blob(blob):
				check(clone.snapshot()==sim.snapshot(),"same instant")
				for id in sim.actors:check(sim.sample(id)==clone.sample(id),"no load jump")
				twins.append(clone)
			else:
				check(false,"restore at "+str(i))
				clone.close()
			blob[88]^=16
			var broken=Sim.new()
			broken.setup(root)
			check(not broken.load_blob(blob),"corrupt")
			broken.close()
			for id in sim.actors:
				var p=sim.sample(id)
				if p.moving:travel=true
				if p.work>0.:working=true
		sim.advance()
		for clone in twins:clone.advance()
		for id in sim.actors:
			var p=sim.sample(id)
			if past.has(id):peak=maxf(peak,p.pos.distance_to(past[id]))
			clearance=minf(clearance,p.pos.distance_to(Sim.WELL))
			past[id]=p.pos
		if sim.actions!=last:
			for rec in sim.ledger.history.slice(last-sim.actions):
				complete_log.append(rec)
				var key=rec.id+"/"+str(rec.sequence)
				check(not seen.has(key),"once")
				seen[key]=1
				events[rec.action]=events.get(rec.action,0)+1
			for clone in twins:check(sim.snapshot()==clone.snapshot(),"replay %d"%i)
			last=sim.actions
	for clone in twins:clone.close()
	for kind in ["harvest","chop","bake","deliver","drink","eat","study","apprentice","teach","track","visit","graze","follow","herd","sleep"]:
		check(events.has(kind),kind)
	for id in sim.actors:
		var a=sim.actors[id]
		var xp=sim.ledger.xp.totals(id)
		check(a.role>=3*a.individual and a.role<=3*a.individual+3,"intent carry")
		check((a.i<10 and xp.get("role",-1)==3*xp.get("individual",0)) or (a.i>=10 and xp=={}),"xp")
	check(sim.ledger.counts.p6.has("visit") and sim.ledger.counts.p6.track>1,"memory")
	check(sim.actions==seen.size() and twins.size()==4 and travel and working,"coverage")
	check(peak<.048 and clearance>.90,"continuous path")
	var rec=sim.ledger.history.back()
	check(not sim.ledger.commit(rec.id,rec.sequence,rec.action,rec.station,rec.tick,func(_x):return true),"duplicate")
	var digest=JSON.stringify(sim.ledger.snapshot()).sha256_text()
	print("LIFE_PROBE ",JSON.stringify({"native":sim.provider.native_enabled,"calls":sim.provider.native_calls,"receipts":sim.actions,"signature":digest,"all_events":JSON.stringify(complete_log).sha256_text(),"final_state":JSON.stringify(sim.snapshot()).sha256_text()}))
	print(JSON.stringify({"tests":checks,"failed":bad,"max_step_m":peak,"clearance_m":clearance,"events":events,"rejected":sim.rejected,"stock":sim.ledger.stock,"training":sim.career}))
	sim.close()
	quit(int(bad>0))
