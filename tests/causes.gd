extends SceneTree
# Paired controls. Change a single input before the decision. Verify the effect.
const Sim=preload("res://life/sim.gd")
var bad:=0
var count:=0
func check(ok:bool,what:String):
	count+=1
	if not ok:
		bad+=1
		printerr("Failure ",what)
func _initialize():call_deferred("run")
func run():
	var sim=Sim.new()
	sim.setup(root)
	check(sim.actors.p4.action=="eat" and sim.actors.p9.action=="drink","needs interrupt work")
	check(sim.meadow=="pasture2" and sim.actors.p5.action=="herd","herder leads")
	for i in range(10,14):
		var animal=sim.actors[sim.rows[i].id]
		check(animal.station==sim.meadow and animal.action=="follow","follows called meadow")
		check(sim.rows[i].combat_class=="" and sim.rows[i].profession_id=="","roles")
	var first=sim.actors.p3.due
	var before=sim.ledger.stock.standing
	sim.advance(first-1)
	check(sim.ledger.cargo.p3=="" and sim.ledger.stock.standing==before,"no early harvest")
	check(not sim.ledger.commit("p3",1,"harvest","field",sim.tick,sim._allow),"premature forged receipt")
	sim.advance()
	check(sim.ledger.stock.standing==before-1 and sim.ledger.cargo.p3=="grain","acquisition")
	check(sim.ledger.stock.grain==6,"no remote grain")
	check(sim.ledger.xp.totals("p3").role==3 and sim.ledger.xp.totals("p3").individual==1,"role ratio")
	sim.advance(360-sim.tick)
	var family=sim.offers()
	var alt=Sim.new()
	alt.setup(root)
	check(alt.load_blob(sim.encode()),"birthday copy")
	alt.memory._books.p0.erase("trade")
	var lookup={}
	for o in alt.offers():lookup[o.job]=o.points
	for o in family:
		check(o.points-lookup[o.job]==(2 if o.family else 0),"family affects recommendation only")
	check(not alt.memory.share("p1","p8","trade",alt.tick,alt._related),"unrelated")
	check(sim.choose("forestry") and alt.choose("farming"),"independent choices")
	check(sim.rows[0].household_id==sim.rows[1].household_id and sim.rows[0].parent_a=="p1","family kept")
	check(not sim.ledger.can_commit("p0","chop","wood") and not alt.ledger.can_commit("p0","harvest","field"),"training only")
	sim.advance(600)
	alt.advance(600)
	check(sim.memory.recall("p0","lesson",sim.tick).fact=="forestry" and alt.memory.recall("p0","lesson",alt.tick).fact=="farming","distinct lessons")
	alt.close()
	sim.close()
	# Expiry. Compare two otherwise identical pending hunter turns.
	var left=Sim.new()
	left.setup(root)
	left.advance(449)
	check(not left.memory.recall("p6","tracks",449).is_empty() and left.memory.recall("p6","tracks",450).is_empty(),"ttl")
	var right=Sim.new()
	right.setup(root)
	check(right.load_blob(left.encode()),"hunter copy")
	right.memory.observe("p6","tracks","wood","p5",449,800)
	var diverged=false
	for i in 600:
		left.advance()
		right.advance()
		if left.actors.p6.action=="visit" and right.actors.p6.action=="track":
			diverged=true
			break
	check(diverged,"memory changes route")
	print("Memory control tick ",left.tick," · expired ",left.actors.p6.action," · refreshed ",right.actors.p6.action)
	left.close()
	right.close()
	# Practice advances by one tick per three role XP, with an explicit cap.
	var trained=Sim.new()
	trained.setup(root)
	var initial=trained.actors.p3.due-trained.actors.p3.arrive
	for i in 1800:
		trained.advance()
		if trained.actors.p3.action=="harvest" and trained.ledger.counts.p3.get("deliver",0)>0:break
	var after=trained.actors.p3.due-trained.actors.p3.arrive
	check(trained.actors.p3.action=="harvest" and after<initial and after>=initial-20,"experience improves duration")
	print("Harvest ticks ",initial," -> ",after)
	trained.close()
	print("Paired checks ",count," · failures ",bad)
	quit(int(bad>0))
