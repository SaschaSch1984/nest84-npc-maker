extends RefCounted
## A bounded proposal queue. No Node or scene instance per profile.
const Generator = preload("res://core/generator.gd")
var max_attempts_per_frame:=32
var distant_cadence_slots:=4
var role_adapter:=Callable()
var _profiles:={}
var _recent:={}
var _shares:={}
var _groups:=[[],[]]
var _cursor:=[0,0]
var _batch:=0
var _rules: RefCounted
var _busy:=false

func _init(rules: RefCounted=null) -> void:
	_rules=rules if rules!=null else Generator.new()

func register(population: Array) -> bool:
	if _busy or not _rules.validate_batch(population,true):
		return false
	var index:={}
	for row in population:
		index[row.id]=row.duplicate(true)
	_profiles=index
	_recent.clear()
	_shares.clear()
	_cursor=[0,0]
	_batch=0
	set_near([])
	return true

func set_near(nearby: Array) -> void:
	if _busy:return
	var focus:={}
	for id in nearby:
		focus[id]=true
	_groups=[[],[]]
	for id in _profiles:
		_groups[0 if focus.has(id) else 1].append(id)
	for i in 2:
		_cursor[i]%=maxi(1,_groups[i].size())

func _personal(p: Dictionary) -> String:
	if p.species in Generator.ANIMAL:
		return "explore" if p.curiosity>p.sociability else "groom"
	if p.sociability>=70: return "socialize"
	if p.curiosity>=70: return "explore"
	return "hobby"

func _animal(p: Dictionary,c: Dictionary) -> String:
	if c.get("herd_separated",false):return "rejoin_herd"
	if p.life_stage=="child":return "follow_herd"
	if p.animal_role=="draught" and c.get("harnessed",false) and c.get("handler_ready",false):
		return "pull"
	if p.species!="deer" and c.get("shepherd_call",false):return "follow_shepherd"
	return "graze"

func _context_ok(c: Dictionary) -> bool:
	for k in ["hunger","fatigue","thirst","hour"]:
		if not c.has(k):continue
		var v: Variant=c[k]
		if not (v is float or v is int) or not is_finite(v) or v<0:return false
		if (v>=24 if k=="hour" else v>1):return false
	for k in ["danger","injured","severe_weather","herd_separated","harnessed","handler_ready","shepherd_call","role_shift_active"]:
		if c.has(k) and not c[k] is bool:return false
	return true

func _pick(p: Dictionary,c: Dictionary, slot: int) -> Array:
	var animal: bool=p.species in Generator.ANIMAL
	if c.get("danger",false):return ["flee" if animal else "seek_safety","safety"]
	if c.get("injured",false):return ["rest","health"]
	if c.get("severe_weather",false):return ["shelter","weather"]
	if c.get("thirst",0.)>=.8:return ["drink","thirst"]
	if c.get("hunger",0.)>=.8:return ["graze" if animal else "eat","hunger"]
	if c.get("fatigue",0.)>=.8:return ["rest","fatigue"]
	if not animal and c.has("hour") and (c.hour<6 or c.hour>=22):
		return ["sleep","night"]
	if animal:
		var action:=_animal(p,c)
		if action!="graze":return [action,"herd"]
	if not c.get("role_shift_active",true):
		return [_personal(p),"leisure"]
	var carry:int=_shares.get(p.id,99)+int(p.role_share)
	if carry<100:return [_personal(p),"individual"]
	if animal:return [_animal(p,c),"role"]
	if p.life_stage=="child":return ["learn","role"]
	if p.master_id=="":return ["work","role"]
	# Optional hook for a project-owned tree. No adapter can bypass final validation.
	if role_adapter.is_valid():
		var selection: Variant=role_adapter.call(p.duplicate(true),c.duplicate(true),slot)
		if selection is String and selection.is_valid_identifier() and selection.length()<=48:
			return [selection,"role"]
	return [p.task_kind,"role"]

func _proposal(profile: Dictionary,c: Dictionary, slot: int) -> Dictionary:
	var choice:=_pick(profile,c,slot)
	return {"schema_version":"nest84.intent/1","id":profile.id,
		"request_id":profile.id+":"+str(slot),"turn_slot":slot,
		"region_id":str(c.get("region_id","")),"master_id":profile.master_id,
		"profession_id":profile.profession_id,"combat_class":profile.combat_class,
		"task_kind":profile.task_kind,"action":choice[0],"reason":choice[1]}

func step(slot: int, provide_context: Callable, validate: Callable, submit: Callable) -> Dictionary:
	var report:={"examined":0,"near_examined":0,"distant_examined":0,"decisions":0}
	if _busy or slot<0 or not provide_context.is_valid() or not validate.is_valid() or not submit.is_valid():
		return report
	_busy=true
	var total:=maxi(0,max_attempts_per_frame)
	var far:=0
	if _groups[0].is_empty():far=total
	elif not _groups[1].is_empty():
		far=(_batch%2 if total==1 else ceili(total*.25))
	var near:=mini(_groups[0].size(),total-mini(far,_groups[1].size()))
	var quotas:=[near,mini(_groups[1].size(),total-near)]
	for i in 2:
		var cadence:=1 if i==0 else maxi(1,distant_cadence_slots)
		for _attempt in quotas[i]:
			var id:String=_groups[i][_cursor[i]]
			_cursor[i]=(_cursor[i]+1)%_groups[i].size()
			report.examined+=1
			report["near_examined" if i==0 else "distant_examined"]+=1
			if _recent.has(id) and slot-int(_recent[id])<cadence:
				continue
			_recent[id]=slot
			var context: Variant=provide_context.call(id,i==0)
			if not context is Dictionary or not _context_ok(context):continue
			var p: Dictionary=_profiles[id]
			var proposal:=_proposal(p,context,slot)
			var legal: Variant=validate.call(proposal.duplicate(true))
			if not legal is bool or not legal:continue
			var done: Variant=submit.call(proposal.duplicate(true))
			if not done is bool or not done:continue
			report.decisions+=1
			if proposal.reason in ["role","individual"]:
				_shares[id]=(int(_shares.get(id,99))+int(p.role_share))%100
	_batch+=1
	_busy=false
	return report
