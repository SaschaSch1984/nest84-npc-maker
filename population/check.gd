extends SceneTree
# Exercise neutral records by default. An optional local catalogue is checked in memory.
const Bridge=preload("res://population/adapter.gd")
const EXAMPLE="res://population/sample.jsonl"
var checks:=0
var failures:=0
var accepted:=[]
var temporary:=""
var bridge:=Bridge.new()

func check(ok:bool,tag:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<=5:print("FAIL ",tag)

func _initialize():
	call_deferred("_test")

func _fixture(records:Array)->bool:
	var io:=FileAccess.open(temporary,FileAccess.WRITE)
	if not io:return false
	for p in records:
		io.store_line(JSON.stringify(p))
	io.close()
	return bridge.load_jsonl(temporary)

func accept(_item:Dictionary)->bool:
	return true

func submit(item:Dictionary)->bool:
	accepted.append(item)
	return true

func context(_id:String,_near:bool)->Dictionary:
	return {}

func _example():
	check(bridge.load_jsonl(EXAMPLE),"bundled sample")
	check(bridge.stats().count==10 and bridge.stats().animals==3 and bridge.stats().fallback_rows==1,"summary")
	var first:=bridge.source("unit00")
	first.id="detached"
	check(bridge.source("unit00").id=="unit00","source copy")
	var old:=bridge.row("unit00")
	check(old.combat_active and old.combat_class=="staff","class")
	check(bridge.rows.is_read_only() and old.is_read_only(),"immutable projections")
	for key in ["unit07","unit08","unit09"]:
		var a:=bridge.row(key)
		check(a.profession_id=="" and a.combat_class=="" and a.master_id=="" and not a.combat_active and a.herd_id==a.household_id,"nonhuman")
	check(bridge.row("unit07").animal_role=="draught" and bridge.row("unit08").animal_role=="flock" and bridge.row("unit09").animal_role=="wild","herd types")
	check(bridge.row("unit02").height<bridge.row("unit03").height and bridge.row("unit03").height<bridge.row("unit04").height,"growth")
	# Poisoned imports must leave the preceding valid projection usable.
	var x:=bridge.source("unit00")
	for change in [{"age":2},{"combat_active":true,"combat_class":null},{"id":"=bad"},{"race":null},{"personality":{}},{"life_stage":"unknown"},{"sex":"?"},{"household_id":""},{"progression":{"role_share":.75,"individual_share":.3}},{"relationships":[{"target_id":"missing","type":"friend"}]}]:
		var broken:=x.duplicate(true)
		broken.merge(change,true)
		check(not _fixture([broken]) and not bridge.error.is_empty() and bridge.row("unit00")==old,"break and rollback")
	check(not _fixture([x,x]),"duplicate")
	var horse:=bridge.source("unit07")
	horse.combat_class="staff"
	check(not _fixture([horse]),"nonhuman class")
	var young:=bridge.source("unit02")
	young.combat_class="staff"
	check(not _fixture([x,young]),"minor class")
	bridge.allow_fallback=false
	check(not bridge.load_jsonl(EXAMPLE),"strict mapping")
	bridge.species_map={"willow":"sylvan"}
	bridge.master_tasks={"sewing":"mend"}
	check(bridge.load_jsonl(EXAMPLE) and bridge.row("unit06").species=="sylvan" and bridge.stats().fallback_rows==0,"mapped")
	check(bridge.row("unit00").task_kind=="mend","task override")
	var reverse=[]
	for q in bridge.rows:reverse.push_front(bridge.source(q.id))
	var before:=bridge.rows
	check(_fixture(reverse),"reorder")
	for q in before:check(q==bridge.row(q.id),"independent of input order")
	var memory:=bridge.memory()
	check(memory.observe("unit00","supplies","low","self",3,2) and memory.recall("unit01","supplies",3).is_empty() and memory.recall("unit00","supplies",5).is_empty(),"memory")
	var scheduler=bridge.scheduler()
	check(scheduler!=null,"queue")
	scheduler.set_near(["unit00","unit02","unit06","unit07","unit08","unit09"])
	var regular:=0
	var personal:=0
	for i in 100:
		scheduler.step(i,context,accept,submit)
		for p in accepted:
			if p.id=="unit00":
				if p.reason=="role" and p.action=="mend":regular+=1
				if p.reason=="individual":personal+=1
			if p.id=="unit06":check(p.combat_class=="","historical class")
			if p.id=="unit02":check(p.action in ["learn","play_safe"],"minor behavior")
		accepted.clear()
	check(regular==75 and personal==25,"role split")
	var ledger=bridge.progression()
	for i in 23:
		check(ledger.accept({"id":"unit00","xp":1,"sequence":i},accept),"accepted")
	var snapshot=JSON.parse_string(JSON.stringify(ledger.snapshot()))
	var restored=bridge.progression()
	check(restored.restore(snapshot),"restore via JSON")
	for j in range(23,100):
		check(restored.accept({"id":"unit00","xp":1,"sequence":j},accept),"continue")
	var total=restored.totals("unit00")
	check(total.role==75 and total.individual==25 and total.carry==0 and restored.totals("unit01").role==0,"75/25 and isolation")
	check(not restored.accept({"id":"unit00","xp":1,"sequence":99},accept),"duplicate receipt")
	check(not restored.accept({"id":"unit07","xp":1,"sequence":100},accept),"no human XP lane for animals")
	check(not restored.accept({"id":"unit00","xp":1,"sequence":100},func(_r):return false),"denied")
	check(not restored.restore(snapshot),"rollback refused")
	snapshot.entries.unit00.role+=1
	check(not bridge.progression().restore(snapshot),"bad sum")
	check(not restored.accept({"id":"unit00","xp":1.5,"sequence":101},accept),"noninteger receipt")
	check(restored.totals("unit00")==total,"refusal atomic")
	var varied:=x.duplicate(true)
	varied.progression={"role_share":.6,"individual_share":.4}
	check(_fixture([varied]),"other split")
	var sixty=bridge.progression()
	check(sixty.accept({"id":"unit00","sequence":0,"xp":5},accept) and sixty.totals("unit00").role==3,"60/40")
	var teen:=x.duplicate(true)
	teen.life_stage="young_adult"
	teen.age=17
	bridge.boundaries=[5,12,17,26,65]
	check(_fixture([teen]) and bridge.row("unit00").life_stage=="adult","custom ages")
	print("Neutral fixture / %d checks / %d failures / accepted decisions %d:%d / credited points %d:%d"%[checks,failures,regular,personal,total.role,total.individual])

func _catalogue(path:String):
	var b:=Bridge.new()
	var start:=Time.get_ticks_usec()
	if not b.load_jsonl(path):
		print("Rejected ",b.error)
		check(false,"external input")
		return
	var elapsed:=Time.get_ticks_usec()-start
	print("External aggregate ",JSON.stringify(b.stats()))
	var f:=FileAccess.open(path,FileAccess.READ)
	var n:=0
	while f.get_position()<f.get_length():
		var line:=f.get_line().trim_prefix("\ufeff")
		if not line.strip_edges():continue
		var p:Dictionary=JSON.parse_string(line)
		var q:Dictionary=b.rows[n]
		n+=1
		check(b.source_line(p.id)==line,"line round trip")
		check(p.id==q.id and q.household_id==p.household_id and p.age==q.age and p.life_stage==q.source_stage and p.race==q.source_lineage,"identity")
		if q.species not in ["ox","sheep","deer"]:
			check(q.master_id==(p.get("master_id") if p.get("master_id")!=null else "") and p.profession_id==q.profession_id,"job")
		check(p.combat_active==q.combat_active and (p.get("combat_class") if p.get("combat_class")!=null else "")==q.combat_class,"class")
		check(q.role_share==roundi(p.progression.role_share*100) and q.individual_share==100-q.role_share,"development")
		for axis in b.Generator.PERSONAL:check(q[axis]==roundi(p.personality[axis]*100),"personality")
	check(n==b.stats().count,"size")
	var queue=b.scheduler()
	if not queue:
		check(false,"queue registration")
		return
	var seen:={}
	for j in ceili(n/32.):
		var r=queue.step(1,context,accept,submit)
		check(r.examined<=32,"bounded")
		for a in accepted:
			check(not seen.has(a.id),"slot")
			seen[a.id]=true
		accepted.clear()
	check(seen.size()==n,"all scheduled")
	print("Loaded %d records in %.3f ms / zero scene instances / %d proposals / no source text logged"%[n,elapsed/1000.,seen.size()])

func _test():
	temporary="user://synthetic-roster-%d-%d.jsonl"%[OS.get_process_id(),Time.get_ticks_usec()]
	if FileAccess.file_exists(temporary):
		quit(2)
		return
	_example()
	if FileAccess.file_exists(temporary):DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
	var args:=OS.get_cmdline_user_args()
	if args:_catalogue(args[0])
	print("Population adapter checks ", checks," / failures ",failures)
	quit(1 if failures>0 else 0)
