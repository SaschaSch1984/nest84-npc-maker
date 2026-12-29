extends RefCounted
## Local fixture only. One owner thread. The world validates completion.
const Development=preload("res://population/development.gd")
const VERSION="nest84.yard.receipts/1"
const INITIAL={"standing":48,"timber":48,"grain":6,"wood":0,"meal":20,"grass":120}
const KEEP=48
const RULES={
	"harvest":["field","farming"],"chop":["wood","forestry"],
	"bake":["store","processor"],"deliver":["store","carrier"],
	"eat":["store","human"],"drink":["well","any"],"rest":["home","any"],
	"sleep":["home","human"],"study":["school","child"],
	"teach":["school","scholar"],"herd":["pasture","animal_husbandry"],
	"track":["wood","hunting"],"apprentice":["school","age15"],
	"visit":["home","human"],"hobby":["well","human"],
	"graze":["pasture","animal"],"follow":["pasture","animal"]
}
const CREDIT=["harvest","chop","bake","deliver","study","apprentice","teach","herd","track"]
const ENTITY_LIMIT=1000000000
var stock:Dictionary=INITIAL.duplicate()
var cargo:Dictionary={}
var seq:Dictionary={}
var counts:Dictionary={}
var history:Array=[]
var xp
var _rows:Array
var _index:Dictionary={}
var _last:Dictionary={}
var _members:Dictionary={}
var _busy:=false
var _valid:=false

func _init(rows:Array):
	_rows=rows
	if rows.is_empty():return
	for p in rows:
		if not p is Dictionary or not p.get("id") is String or p.id=="" or _index.has(p.id):return
		if p.get("species") not in ["human","sylvan","sheep","ox","deer"]:return
		var share:Variant=p.get("role_share",75)
		if not _integer(share,100):return
		if p.species in ["human","sylvan"] and not p.has("role_share"):return
		_members[p.id]=[p.species,int(share)]
		_index[p.id]=p
		cargo[p.id]=""
		seq[p.id]=0
		_last[p.id]=-1
		counts[p.id]={}
	xp=Development.new(rows)
	_valid=true

static func _integer(v:Variant,limit:int=ENTITY_LIMIT)->bool:
	return (v is int or v is float) and v>=0 and v<=limit and int(v)==v

func _role(id:String,action:String)->bool:
	var p:Dictionary=_index[id]
	var human:bool=p.species in ["human","sylvan"]
	var role:String=RULES[action][1]
	var stage:String=p.get("life_stage","")
	var adult:bool=stage in ["adult","elder"]
	match role:
		"any":return true
		"animal":return not human
		"human":return human
		"child":return human and stage=="child"
		"age15":return human and p.get("age",-1)>=15
		"carrier":return human and adult and p.get("master_id") in ["farming","forestry"]
		_:return human and adult and p.get("master_id")==role

static func _station(action:String,station:String)->bool:
	if not RULES.has(action):return false
	var at:String=RULES[action][0]
	return station==at or (at=="pasture" and station=="pasture2")

# Recipe deltas are defined once for live completion and checkpoint audit.
func _effect(action:String,held:String)->Dictionary:
	var next:=held
	var delta:={}
	match action:
		"harvest","chop":
			if held!="":return {}
			delta["standing" if action=="harvest" else "timber"]=-1
			next="grain" if action=="harvest" else "wood"
		"deliver":
			if held not in ["grain","wood"]:return {}
			delta[held]=1
			next=""
		"bake":delta={"grain":-1,"meal":1}
		"eat":delta={"meal":-1}
		"graze":delta={"grass":-1}
	return {"delta":delta,"cargo_before":held,"cargo_after":next,"xp":4 if action in CREDIT else 0}

func _plan(id:String,action:String,station:String)->Dictionary:
	if not _valid or _busy or not _index.has(id) or not _station(action,station) or not _role(id,action):return {}
	var plan:=_effect(action,cargo[id])
	if plan.is_empty():return {}
	for k in plan.delta:
		if stock[k]+plan.delta[k]<0:return {}
	return plan

func can_commit(id:String,action:String,station:String)->bool:
	return not _plan(id,action,station).is_empty()

func commit(id:String,sequence:int,action:String,station:String,tick:int,approved:Callable)->bool:
	if not approved.is_valid() or not _index.has(id) or not _integer(tick) or not _integer(sequence):return false
	if sequence!=seq[id]+1 or tick<=_last[id]:return false
	var plan:=_plan(id,action,station)
	if plan.is_empty():return false
	plan.merge({"id":id,"sequence":sequence,"action":action,"station":station,"tick":tick})
	_busy=true
	var answer:Variant=approved.call(plan.duplicate(true))
	var ok:bool=answer is bool and answer
	if ok and plan.xp>0:
		# The owner already checked the complete plan. Never call it twice.
		ok=xp.accept(plan,func(r):return r==plan)
	if ok:
		for k in plan.delta:stock[k]+=plan.delta[k]
		cargo[id]=plan.cargo_after
		seq[id]=sequence
		_last[id]=tick
		counts[id][action]=counts[id].get(action,0)+1
		history.append(plan)
		if history.size()>KEEP:history.pop_front()
	_busy=false
	return ok

func snapshot()->Dictionary:
	if _busy or not _valid:return {}
	return {"version":VERSION,"members":_members,"stock":stock,"cargo":cargo,
		"seq":seq,"last":_last,"counts":counts,"history":history,"xp":xp.snapshot()}.duplicate(true)

# JSON numbers arrive as floats. Restore integers before structural comparisons.
func _normalized(v:Variant,depth:int=0)->Variant:
	if depth>6:return null
	if v is float and is_finite(v) and absf(v)<=ENTITY_LIMIT and int(v)==v:return int(v)
	if v is Dictionary:
		var obj:={}
		for key in v:
			if not key is String:return null
			obj[key]=_normalized(v[key],depth+1)
		return obj
	if v is Array:
		var a:=[]
		for e in v:a.append(_normalized(e,depth+1))
		return a
	return v

func restore(data:Dictionary)->bool:
	if not _valid or _busy or history.size()>0:return false
	# Validate against a separate instance. Do not book, dispatch or replay.
	var candidate=get_script().new(_rows)
	var normalized:Variant=_normalized(data)
	if not normalized is Dictionary or not candidate._read(normalized):return false
	stock=candidate.stock
	seq=candidate.seq
	counts=candidate.counts
	cargo=candidate.cargo
	history=candidate.history
	xp=candidate.xp
	_last=candidate._last
	return true

func _read(data:Dictionary)->bool:
	if data.get("version")!=VERSION or data.get("members")!=_members:return false
	if not data.get("history") is Array or data.history.size()>KEEP:return false
	if not data.get("xp") is Dictionary or not xp.restore(data.xp):return false
	for key in ["counts","seq","last","cargo"]:
		if not data.get(key) is Dictionary or data[key].size()!=_index.size() or not data[key].has_all(_index.keys()):return false
	var events:=0
	var last_xp:={}
	for id in _index:
		var record:Variant=data.counts[id]
		if not record is Dictionary or record.size()>RULES.size():return false
		var credit:=0
		for action in record:
			if not action is String or not RULES.has(action) or not _role(id,action):return false
			if not _integer(record[action]) or record[action]<1:return false
			var n:=int(record[action])
			counts[id][action]=n
			seq[id]+=n
			if action in CREDIT:credit+=n
		if not _integer(data.seq[id]) or data.seq[id]!=seq[id]:return false
		events+=int(seq[id])
		if seq[id]==0:
			if data.last[id]!=-1:return false
		elif not _integer(data.last[id]) or data.last[id]<seq[id]-1:return false
		_last[id]=int(data.last[id])
		var xp_row:Dictionary=xp.totals(id)
		if xp_row.get("role",0)+xp_row.get("individual",0)!=4*credit:return false
		var awarded:int=xp_row.get("sequence",-1)
		if credit>0 and (awarded<credit or awarded>seq[id]):return false
		last_xp[id]=awarded
		var a:Dictionary=counts[id]
		var taken:int=a.get("harvest",0)+a.get("chop",0)
		var shipped:int=a.get("deliver",0)
		if taken-shipped not in [0,1]:return false
		var unit:="grain" if a.has("harvest") else "wood"
		if taken>shipped:cargo[id]=unit
		if cargo[id]!=data.cargo[id]:return false
		stock[unit]+=shipped
		stock.standing-=a.get("harvest",0)
		stock.timber-=a.get("chop",0)
		stock.grain-=a.get("bake",0)
		stock.meal+=a.get("bake",0)-a.get("eat",0)
		stock.grass-=a.get("graze",0)
	if data.get("stock")!=stock or data.history.size()!=mini(events,KEEP):return false
	for value in stock.values():
		if value<0:return false
	return _audit_tail(data.history,last_xp)

func _audit_tail(tail:Array,last_xp:Dictionary)->bool:
	var balance:=stock.duplicate()
	var at:=seq.duplicate()
	var carried:=cargo.duplicate()
	var previous:={}
	var remainder:=counts.duplicate(true)
	for i in range(tail.size()-1,-1,-1):
		var r:Variant=tail[i]
		if not r is Dictionary or not r.get("id") is String or not at.has(r.id):return false
		var id:String=r.id
		if not r.get("action") is String or not r.get("station") is String or not _station(r.action,r.station):return false
		if remainder[id].get(r.action,0)<=0 or r.get("sequence")!=at[id] or not _integer(r.get("tick")):return false
		if id in previous:
			if r.tick>=previous[id]:return false
		elif r.tick!=_last[id]:return false
		if r.tick<at[id]-1:return false
		previous[id]=int(r.tick)
		var held:String=carried[id]
		if r.action=="deliver":held="grain" if counts[id].has("harvest") else "wood"
		elif r.action in ["harvest","chop"]:held=""
		var plan:=_effect(r.action,held)
		if plan.is_empty() or plan.cargo_after!=carried[id]:return false
		plan.merge({"id":id,"sequence":at[id],"action":r.action,"station":r.station,"tick":int(r.tick)})
		if r!=plan:return false
		if last_xp.has(id) and at[id]==last_xp[id] and plan.xp==0:return false
		if last_xp.has(id) and plan.xp>0:
			if last_xp[id]!=at[id]:return false
			last_xp.erase(id)
		for k in plan.delta:
			balance[k]-=plan.delta[k]
			if balance[k]<0:return false
		history.push_front(plan)
		at[id]-=1
		carried[id]=held
		remainder[id][r.action]-=1
	return true
