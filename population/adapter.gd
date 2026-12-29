extends RefCounted
## Offline JSONL catalogue. No scenes, model paths, callbacks or scripts are loaded from data.
const Heritage=preload("res://core/heritage.gd")
const Generator = preload("res://core/generator.gd")
class Gate extends "res://core/scheduler.gd":
	func _proposal(profile:Dictionary,c:Dictionary,slot:int) -> Dictionary:
		var proposal:=super._proposal(profile,c,slot)
		if not profile.combat_active:proposal.combat_class=""
		return proposal

	func _personal(p:Dictionary) -> String:
		if p.species in ["human","sylvan"] and p.life_stage=="child":
			return "play_safe" if p.source_stage=="toddler" else "study_safe"
		return super._personal(p)

const Memory = preload("res://core/knowledge.gd")
const Development = preload("res://population/development.gd")
const STAGES := ["toddler","child","adolescent","young_adult","adult","elder"]
const MAX_BYTES := 32*1024*1024
const MAX_ROWS := 20000
const MAX_LINE := 65536
const VERSION := "nest84.projection/1"
var seed := 84
var boundaries := [6,13,18,26,65]
var species_map:Dictionary = {}
var master_tasks:Dictionary = {}
var climates:Dictionary={}
var verify_indices:=true

func load_climates(path:String)->bool:
	if not path.is_absolute_path():return _bad(0,"Use absolute climate map path")
	var file:=FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()>65536:return _bad(0,"Unreadable climate map")
	var parsed:=JSON.new()
	if parsed.parse(file.get_as_text())!=OK or not parsed.data is Dictionary:return _bad(0,"Climate map format")
	for key in parsed.data:
		if not _text(key) or not parsed.data[key] in Heritage.CLIMATES:return _bad(0,"Unknown climate")
	climates=parsed.data.duplicate()
	return true
var allow_fallback := true
var rows:Array = []
var error := ""
var _lines:Dictionary = {}
var _stats:Dictionary = {}
var _index:Dictionary = {}
var _generator := Generator.new()

func _bad(n:int, why:String) -> bool:
	error = "Line %d / %s" % [n,why]
	return false

func _text(v:Variant) -> bool:
	return v is String and v!="" and Generator.Writer.clean(v)

func _unit(v:Variant) -> bool:
	return (v is float or v is int) and is_finite(v) and v>=0 and v<=1

func _allowed() -> bool:
	if boundaries.size()!=5 or seed< -2147483647 or seed>2147483647:return false
	var last := 0
	for cut in boundaries:
		if not cut is int or cut<=last or cut>1000:return false
		last=cut
	for k in climates:
		if not _text(k) or not climates[k] in Heritage.CLIMATES:return false
	for k in species_map:
		if not _text(k) or not species_map[k] in Generator.HUMAN+Generator.ANIMAL:return false
		if k.to_lower() in Generator.ANIMAL and k.to_lower()!=species_map[k]:return false
	for k in master_tasks:
		if not _text(k) or not _text(master_tasks[k]) or not master_tasks[k].is_valid_identifier():return false
	return true

func _kind(name:String) -> String:
	if species_map.has(name):return species_map[name]
	var code:=Heritage.form(name)
	if code:return Heritage.family(code)
	var alias:=name.to_lower()
	if alias in Generator.HUMAN+Generator.ANIMAL:return alias
	if alias=="mensch":return "human"
	return ""

func _correct_stage(p:Dictionary, kind:String) -> bool:
	if kind in Generator.ANIMAL:
		return p.age<=_generator.cfg.animal_ages[kind][2] and p.life_stage==_generator.species_stage(kind,p.age)
	var i:=0
	while i<boundaries.size() and p.age>=boundaries[i]:i+=1
	return p.life_stage==STAGES[i]

func _reason(p:Dictionary) -> String:
	for k in ["id","household_id","race","life_stage","sex"]:
		if not _text(p.get(k)):return "Missing or invalid "+k
	var kind := _kind(p.race)
	if verify_indices and p.has("source_race_index") and p.race not in species_map:
		var pos:=(["Mensch"]+Heritage.LABELS).find(p.race)
		if pos>=0 and (not Generator._integer(p.source_race_index,0,7) or pos!=p.source_race_index):return "Label/index conflict"
	if p.has("region_id") and p.region_id!=null and not _text(p.region_id):return "Region format"
	if p.has("climate") and (not p.climate in Heritage.CLIMATES or kind in Generator.ANIMAL):return "Climate"
	if p.has("aspect") and (not Generator._integer(p.aspect,0,2) or not Heritage.form(p.race) or p.race in species_map):return "Variant"
	if not kind and not allow_fallback:return "Unmapped lineage"
	var animal:bool=kind in Generator.ANIMAL
	if not p.sex in ["f","m"]:return "Unsupported form"
	if not Generator._integer(p.get("age"),0,1000) or not _correct_stage(p,kind):return "Inconsistent age or life stage"
	for k in ["master_id","profession_id","combat_class"]:
		if p.get(k)!=null and p[k]!="" and not _text(p[k]):return "Invalid "+k
	if not p.get("combat_active") is bool:return "Missing or invalid combat flag"
	var has_class:=_text(p.get("combat_class"))
	if p.combat_active and not has_class:return "Active class missing"
	if animal:
		if has_class or _text(p.get("profession_id")) or _text(p.get("master_id")):return "Human role on animal"
	else:
		if not _text(p.get("profession_id")):return "Profession missing"
		if p.age<boundaries[2] and has_class:return "Class on a minor"
	if not p.get("personality") is Dictionary:return "Personality missing"
	for k in Generator.PERSONAL:
		if not _unit(p.personality.get(k)):return "Trait outside 0..1"
	if not p.get("progression") is Dictionary:return "Progression missing"
	var r:Variant=p.progression.get("role_share")
	var s:Variant=p.progression.get("individual_share")
	if not _unit(r) or not _unit(s) or absf(r+s-1.)>0.000001 or absf(100*r-roundi(100*r))>.000001:return "Shares must sum to 1 in whole percentages"
	var rel:Variant=p.get("relationships",[])
	if not rel is Array or rel.size()>256:return "Invalid relationship list"
	for edge in rel:
		if not edge is Dictionary or not _text(edge.get("type")) or not _text(edge.get("target_id")) or edge.target_id==p.id:return "Malformed relationship"
	return ""

func _project(p:Dictionary) -> Dictionary:
	var kind := _kind(p.race)
	var fallback := kind==""
	if fallback:kind="human"
	var rng:=_generator._stream(seed,"model/"+p.id)
	var home:=_generator._stream(seed,"home/"+p.household_id)
	var q:=_generator._base(p.id,kind,int(p.age),seed,rng)
	q.schema_version=VERSION
	q.household_id=p.household_id
	q.family_role="member"
	q.sex=p.sex
	q.source_stage=p.life_stage
	q.source_lineage=p.race
	q.fallback=fallback
	q.role_share=roundi(p.progression.role_share*100.)
	q.individual_share=100-q.role_share
	for k in Generator.PERSONAL:q[k]=roundi(p.personality[k]*100.)
	if kind in Generator.ANIMAL:
		q.skin=_generator._pick(rng,Generator.COAT[kind])
		q.hair=_generator._pick(rng,["302927","5c4135","815537","44352e"])
		_generator.sync_role(q)
	else:
		q.life_stage="child" if q.age<boundaries[2] else ("elder" if q.age>=boundaries[4] else "adult")
		var code:=Heritage.form(p.race) if not p.race in species_map else ""
		if code:
			q.lineage=code
			q.aspect=int(p.get("aspect",_generator._stream(seed,"aspect/"+p.id).randi_range(0,2)))
		q.climate=p.get("climate",climates.get(p.get("region_id",""),"temperate"))
		q.profession_id=p.profession_id
		q.master_id=p.get("master_id") if p.get("master_id")!=null else ""
		q.combat_class=p.get("combat_class") if p.get("combat_class")!=null else ""
		q.combat_active=p.combat_active
		q.rig_id="biped.v1"
		q.animation_profile=q.rig_id
		q.task_kind="learn" if q.life_stage=="child" else master_tasks.get(q.master_id,"work")
		# The body rig also applies its own child scale. These intervals never overlap.
		match q.source_stage:
			"toddler":
				q.height=rng.randi_range(85,89)/100.
				q.body=rng.randi_range(92,106)/100.
			"child":
				q.height=rng.randi_range(93,100)/100.
				q.body=rng.randi_range(85,108)/100.
			"adolescent":
				q.height=rng.randi_range(106,115)/100.
				q.body=rng.randi_range(84,108)/100.
			"elder":
				q.hair=_generator._pick(rng,["ded8ca","9c9284","b6b2ac","706d6c"])
		# A shared palette is an optional household motif. It is not a family tree.
		if rng.randi()%3==0:
			q.accent=_generator._pick(home,Generator.CLOTHES)[1]
	return q

func load_jsonl(path:String) -> bool:
	error=""
	if not _allowed():return _bad(0,"Configuration")
	if not path.is_absolute_path():return _bad(0,"Use a local absolute path")
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>MAX_BYTES:return _bad(0,"Input missing or too large")
	var lines:={}
	var index:={}
	var batch:Array=[]
	var counters:={}
	var distinct:={}
	const KEYS:=["household_id","source_lineage","master_id","profession_id","combat_class"]
	for key in KEYS:distinct[key]={}
	var summary:={"people":0,"animals":0,"active_classes":0,"inactive_classes":0,"fallback_rows":0,"relationships":0,"minor_rows":0,"default_shares":0}
	var targets:={}
	var n:=0
	while f.get_position()<f.get_length():
		n+=1
		var line:=f.get_line()
		if n==1:line=line.trim_prefix("\ufeff")
		if line.strip_edges()=="":continue
		if batch.size()>=MAX_ROWS or line.length()>MAX_LINE:return _bad(n,"Limit exceeded")
		var parsed:=JSON.new()
		if parsed.parse(line)!=OK or not parsed.data is Dictionary:return _bad(n,"Invalid JSON object")
		var p:Dictionary=parsed.data
		var issue:=_reason(p)
		if issue:return _bad(n,issue)
		if index.has(p.id):return _bad(n,"Repeated ID")
		var q:=_project(p)
		batch.append(q)
		index[p.id]=q
		lines[p.id]=line
		for edge in p.get("relationships",[]):
			targets[edge.target_id]=n
			summary.relationships+=1
		for key in KEYS:
			if q[key]!="":distinct[key][q[key]]=true
		counters[q.source_stage]=int(counters.get(q.source_stage,0))+1
		if q.species in Generator.ANIMAL:summary.animals+=1
		else:
			summary.people+=1
			if q.life_stage=="child":summary.minor_rows+=1
		if q.fallback:summary.fallback_rows+=1
		if q.role_share==75:summary.default_shares+=1
		if q.combat_active:summary.active_classes+=1
		elif q.combat_class!="":summary.inactive_classes+=1
		q.make_read_only()
	if not batch:return _bad(n,"No records")
	for target in targets:
		if not index.has(target):return _bad(targets[target],"Unresolved relationship")
	for key in KEYS:summary["distinct_"+key]=distinct[key].size()
	# Only standard stages can appear in the summary.
	summary.stages=counters
	summary.count=batch.size()
	batch.make_read_only()
	rows=batch
	_index=index
	_lines=lines
	_stats=summary
	return true

func stats() -> Dictionary:
	return _stats.duplicate(true)

func source_line(id:String) -> String:
	return _lines.get(id,"")

func source(id:String) -> Dictionary:
	var line:=source_line(id)
	return JSON.parse_string(line) if line else {}

func row(id:String) -> Dictionary:
	return _index.get(id,{})

func validate_batch(items:Array,_allow_external:bool=false) -> bool:
	var seen:={}
	for q in items:
		if not q is Dictionary or not q.get("id") is String or not _index.has(q.id) or seen.has(q.id) or _index[q.id]!=q:return false
		seen[q.id]=true
	return not seen.is_empty()

func scheduler() -> RefCounted:
	var queue:=Gate.new(self)
	if not queue.register(rows):return null
	return queue

func progression() -> RefCounted:
	return Development.new(rows)

func memory() -> RefCounted:
	return Memory.new()
