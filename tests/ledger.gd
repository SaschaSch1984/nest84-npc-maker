extends SceneTree
# Standard library only, tiny in-memory fixture with no side effects.
const Ledger=preload("res://life/ledger.gd")
var checks:=0
var faults:=0
var calls:=0
var ledger
var rows:Array
func verify(ok:bool,what:String):
	checks+=1
	if not ok:
		faults+=1
		if faults<12:printerr(what)

func person(id:String,master:String,age:=32)->Dictionary:
	return {"id":id,"species":"human","role_share":75,"master_id":master,
		"age":age,"life_stage":"child" if age<18 else "adult"}

func approve(r)->bool:
	calls+=1
	return r.tick>=r.sequence-1 and r.station!=""
func deny(_r)->bool:return false
func recursive(r)->bool:
	verify(not ledger.commit(r.id,r.sequence,r.action,r.station,r.tick,approve),"nested booking")
	verify(ledger.snapshot().is_empty(),"partial snapshot")
	r.xp=9999
	r.delta.clear()
	return true
func wrong_type(_r):return 1
func book(id:String,action:String,station:String)->bool:
	var n:int=ledger.seq[id]+1
	return ledger.commit(id,n,action,station,n,approve)
func decode(value:Dictionary)->Dictionary:
	return JSON.parse_string(JSON.stringify(value))
func load_fresh():
	var save=ledger.snapshot()
	var copy=Ledger.new(rows)
	var before:=calls
	verify(copy.restore(decode(save)),"saved state rejected")
	verify(copy.snapshot()==save and calls==before,"round trip")
	ledger=copy
func reject_tamper(save:Dictionary):
	var copy=Ledger.new(rows)
	var before=copy.snapshot()
	verify(not copy.restore(decode(save)) and before==copy.snapshot(),"bad checkpoint accepted")
func _initialize():
	rows=[person("farmer","farming"),person("logger","forestry"),person("baker","processor"),person("pupil","schoolchild",14),
		person("tutor","scholar"),person("keeper","animal_husbandry"),person("tracker","hunting"),
		{"id":"lamb","species":"sheep","role_share":75,"life_stage":"child"}]
	ledger=Ledger.new(rows)
	load_fresh()
	var zero=ledger.snapshot()
	verify(not ledger.commit("farmer",1,"harvest","field",0,deny),"unapproved")
	verify(not ledger.commit("farmer",1,"harvest","field",0,wrong_type),"non-boolean approval")
	verify(not ledger.commit("farmer",1,"harvest","field",0,Callable()),"missing approval")
	verify(not ledger.commit("farmer",2,"harvest","field",0,approve),"sequence gap")
	verify(not book("farmer","harvest","store"),"wrong station")
	verify(not book("tracker","harvest","field"),"wrong master")
	verify(not book("pupil","teach","school"),"child teaching")
	verify(not book("pupil","apprentice","school"),"early training")
	verify(not book("lamb","eat","store") and not book("lamb","study","school"),"animal roles")
	verify(not book("keeper","graze","pasture") and not book("keeper","follow","pasture"),"human grazing")
	verify(ledger.snapshot()==zero,"rejection must preserve state")
	verify(ledger.commit("farmer",1,"harvest","field",1,recursive),"reentrant isolation")
	verify(ledger.stock.standing==47 and ledger.cargo.farmer=="grain" and ledger.xp.totals("farmer").role==3,"receipt mutation")
	verify(not ledger.commit("farmer",2,"deliver","store",1,approve),"same tick")
	verify(not book("farmer","harvest","field"),"second pickup")
	verify(not ledger.restore(zero),"live rollback")
	load_fresh()
	verify(not ledger.commit("farmer",1,"harvest","field",2,approve),"old harvest")
	verify(book("farmer","deliver","store") and ledger.stock.grain==7,"delivered grain")
	verify(not book("farmer","deliver","store"),"empty delivery")
	verify(book("logger","chop","wood") and ledger.cargo.logger=="wood","wood")
	verify(book("logger","deliver","store") and ledger.stock.wood==1,"deliver wood")
	verify(book("pupil","study","school"),"learn")
	rows[3].age=15
	rows[3].master_id="apprentice"
	verify(book("pupil","apprentice","school"),"voluntary training")
	verify(book("tutor","teach","school") and book("tracker","track","wood"),"education and tracking")
	verify(book("keeper","herd","pasture2") and book("lamb","follow","pasture"),"follow")
	verify(book("lamb","drink","well") and book("lamb","rest","home"),"animal needs")
	verify(ledger.xp.totals("lamb").is_empty(),"no animal XP")
	for i in 7:verify(book("baker","bake","store"),"recipe")
	verify(ledger.stock.meal==27 and ledger.stock.grain==0 and not book("baker","bake","store"),"out of grain")
	for i in 27:verify(book("tutor","eat","store"),"eat")
	verify(ledger.stock.meal==0 and not book("tutor","eat","store"),"empty pantry")
	verify(ledger.xp.totals("tutor").role==3,"no consumption XP")
	load_fresh()
	for i in 120:verify(book("lamb","graze","pasture2"),"graze")
	verify(ledger.stock.grass==0 and not book("lamb","graze","pasture"),"finite grass")
	for i in 47:
		verify(book("farmer","harvest","field") and book("farmer","deliver","store"),"field balance")
		verify(book("logger","chop","wood") and book("logger","deliver","store"),"wood balance")
	verify(not book("farmer","harvest","field") and not book("logger","chop","wood"),"depleted")
	verify(ledger.stock.grain==47 and ledger.stock.wood==48,"warehouse conservation")
	verify(ledger.history.size()==48,"bounded history")
	load_fresh()
	var amount=ledger.xp.totals("farmer")
	verify(amount.role==288 and amount.individual==96 and amount.sequence==96,"75/25 exactly")
	for id in ["farmer","logger","lamb","pupil"]:
		verify(not ledger.commit(id,ledger.seq[id],"rest","home",12345,approve),"expired replay")
	for k in ["stock","seq","last","cargo","history","xp","counts","members","version"]:
		var save=ledger.snapshot()
		save.erase(k)
		reject_tamper(save)
	var changed=ledger.snapshot()
	changed.history[-1].delta={"wood":100}
	reject_tamper(changed)
	changed=ledger.snapshot()
	changed.history[0].tick=10000
	reject_tamper(changed)
	changed=ledger.snapshot()
	changed.xp.entries.farmer.role+=3
	changed.xp.entries.farmer.individual+=1
	reject_tamper(changed)
	changed=ledger.snapshot()
	changed.stock.grain+=1
	reject_tamper(changed)
	changed=ledger.snapshot()
	changed.cargo.logger="wood"
	reject_tamper(changed)
	print("Audit · 48 standing, 48 timber, 120 grass · final stock ",ledger.stock," · farmer XP ",amount)
	print("Ledger · ",checks," checks · ",faults," failures")
	quit(1 if faults else 0)
