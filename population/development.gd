extends RefCounted
## Only the host approves experience and owns durable state.
const VERSION := "nest84.development/1"
const LIMIT := 1000000000
var _members:Dictionary={}
var _state:Dictionary={}
var _busy:=false

func _init(roster:Array):
	for p in roster:
		if p.species in ["human","sylvan"]:
			_members[p.id]=int(p.role_share)

func totals(id:String) -> Dictionary:
	if not _members.has(id):return {}
	var m:Dictionary=_state.get(id,{"role":0,"individual":0,"carry":0,"sequence":-1})
	return m.duplicate(true)

func accept(receipt:Dictionary, approved:Callable) -> bool:
	if _busy or not approved.is_valid():return false
	var id:Variant=receipt.get("id")
	var seq:Variant=receipt.get("sequence")
	var amount:Variant=receipt.get("xp")
	if not id is String or not _members.has(id) or not seq is int or not amount is int:return false
	var old:=totals(id)
	if seq<=old.sequence or seq>LIMIT or amount<1 or amount>10000 or old.role+old.individual+amount>LIMIT:return false
	_busy=true
	var authorized:Variant=approved.call(receipt.duplicate(true))
	_busy=false
	if not authorized is bool or not authorized:return false
	var units:int=amount*_members[id]+old.carry
	@warning_ignore("integer_division")
	var role:=units/100
	_state[id]={"role":old.role+role,"individual":old.individual+amount-role,"carry":units%100,"sequence":seq}
	return true

func snapshot() -> Dictionary:
	var saved:={}
	for id in _state:
		var entry:Dictionary=_state[id].duplicate(true)
		entry["share"]=_members[id]
		saved[id]=entry
	return {"version":VERSION,"entries":saved}

func _bounded(v:Variant,hi:int) -> bool:
	return (v is int or v is float) and v>=0 and v<=hi and int(v)==v

func restore(saved:Dictionary) -> bool:
	if _busy or saved.get("version")!=VERSION or not saved.get("entries") is Dictionary:return false
	var next:={}
	for id in saved.entries:
		var m:Variant=saved.entries[id]
		if not id is String or not _members.has(id) or not m is Dictionary:return false
		for k in ["role","individual","carry","sequence","share"]:
			if not _bounded(m.get(k),LIMIT):return false
		if m.share!=_members[id] or m.carry>=100:return false
		var amount:=int(m.role)+int(m.individual)
		if amount<=0 or amount>LIMIT or amount>10000*(int(m.sequence)+1) or amount*int(m.share)!=100*int(m.role)+int(m.carry):return false
		next[id]={"role":int(m.role),"individual":int(m.individual),"carry":int(m.carry),"sequence":int(m.sequence)}
	for id in _state:
		if not next.has(id) or next[id].sequence<_state[id].sequence or next[id].role<_state[id].role or next[id].individual<_state[id].individual:return false
		if next[id].sequence==_state[id].sequence and next[id]!=_state[id]:return false
	_state=next
	return true
