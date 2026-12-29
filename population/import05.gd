extends RefCounted
## Opt-in, one-shot JSONL preparation for an offline host. No thread touches the scene.
## The host holds the last accepted Bridge and swaps it only after take() succeeds.
const Bridge=preload("res://population/adapter.gd")
const KEYS=["household_id","source_lineage","master_id","profession_id","combat_class"]
enum Phase {NEW, READING, READY, FAILED, CANCELLED, TAKEN}
var phase:=Phase.NEW
var error:=""
var line_number:=0
var count:=0
var _next:Bridge
var _file:FileAccess
var _length:=0
var _distinct:={}
var _unresolved:={}
var _path:=""
var _stamp:=0

func _close():
	if _file:_file.close()
	_file=null
	_distinct.clear()
	_unresolved.clear()

func _fail(reason:String,n:int=line_number)->bool:
	error="Line %d / %s"%[n,reason]
	_close()
	_next=null
	phase=Phase.FAILED
	return false

func cancel()->void:
	if phase not in [Phase.NEW,Phase.READING,Phase.READY]:return
	_close()
	_next=null
	phase=Phase.CANCELLED

func begin(path:String,config:Bridge=null)->bool:
	if phase!=Phase.NEW:return false
	if not path.is_absolute_path():return _fail("Use a local absolute path")
	_next=Bridge.new()
	if config!=null:
		_next.seed=config.seed
		_next.boundaries=config.boundaries.duplicate(true)
		_next.species_map=config.species_map.duplicate(true)
		_next.master_tasks=config.master_tasks.duplicate(true)
		_next.climates=config.climates.duplicate(true)
		_next.allow_fallback=config.allow_fallback
		_next.verify_indices=config.verify_indices
	if not _next._allowed():return _fail("Configuration")
	_file=FileAccess.open(path,FileAccess.READ)
	if not _file or _file.get_length()>Bridge.MAX_BYTES:return _fail("Input missing or too large")
	_path=path
	_stamp=FileAccess.get_modified_time(path)
	_length=_file.get_length()
	for key in KEYS:_distinct[key]={}
	_next._stats={"people":0,"animals":0,"active_classes":0,"inactive_classes":0,"fallback_rows":0,
		"relationships":0,"minor_rows":0,"default_shares":0,"stages":{}}
	phase=Phase.READING
	return true

func _consume(line:String)->bool:
	if line_number==1:line=line.trim_prefix("\ufeff")
	if line.strip_edges()=="":return true
	if count>=Bridge.MAX_ROWS or line.length()>Bridge.MAX_LINE:return _fail("Limit exceeded")
	var json:=JSON.new()
	if json.parse(line)!=OK or not json.data is Dictionary:return _fail("Invalid JSON object")
	var p:Dictionary=json.data
	var issue:=_next._reason(p)
	if issue!="":return _fail(issue)
	if _next._index.has(p.id):return _fail("Repeated ID")
	var q:=_next._project(p)
	q.make_read_only()
	_next.rows.append(q)
	_next._index[p.id]=q
	_next._lines[p.id]=line
	_unresolved.erase(p.id)
	var stats:=_next._stats
	for edge in p.get("relationships",[]):
		if not _next._index.has(edge.target_id):_unresolved[edge.target_id]=line_number
		stats.relationships+=1
	for key in KEYS:
		if q[key]!="":_distinct[key][q[key]]=true
	stats.stages[q.source_stage]=int(stats.stages.get(q.source_stage,0))+1
	if q.species in Bridge.Generator.ANIMAL:stats.animals+=1
	else:
		stats.people+=1
		if q.life_stage=="child":stats.minor_rows+=1
	if q.fallback:stats.fallback_rows+=1
	if q.role_share==75:stats.default_shares+=1
	if q.combat_active:stats.active_classes+=1
	elif q.combat_class!="":stats.inactive_classes+=1
	count+=1
	return true

func _finish():
	if not count:
		_fail("No records")
		return
	if FileAccess.get_modified_time(_path)!=_stamp:
		_fail("Source changed during preparation")
		return
	for missing in _unresolved:
		_fail("Unresolved relationship",_unresolved[missing])
		return
	for key in KEYS:_next._stats["distinct_"+key]=_distinct[key].size()
	_next._stats.count=count
	_next.rows.make_read_only()
	_close()
	phase=Phase.READY

# Soft deadline. A line, validation, projection or retirement cannot be preempted.
func pump(budget_us:int=3000,line_limit:int=48)->Phase:
	if phase!=Phase.READING:return phase
	var deadline=Time.get_ticks_usec()+maxi(1,budget_us)
	# Reserve a tenth (at most 350 µs) for one non-preemptible line and close.
	var guard=clampi(roundi(budget_us*.1),0,350)
	if _file.get_length()!=_length:
		_fail("Source changed during preparation")
		return phase
	for i in maxi(1,line_limit):
		var pos:=_file.get_position()
		if pos>=_length:break
		line_number+=1
		var text:=_file.get_line()
		if _file.get_position()<=pos or _file.get_position()>_length:
			_fail("Short read or changed source")
			return phase
		if not _consume(text):return phase
		if Time.get_ticks_usec()+guard>=deadline:break
	if _file.get_position()==_length:_finish()
	return phase

func take()->Bridge:
	if phase!=Phase.READY:return null
	var completed:=_next
	_next=null
	phase=Phase.TAKEN
	return completed
